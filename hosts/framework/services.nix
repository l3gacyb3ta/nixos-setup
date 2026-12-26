# Home Assistant, matter and music assistant, as root podman containers.
#
# Each one waits until its data directory has something in it, so a rebuild
# before the data is copied over doesn't start a blank install.
#
# `podman pull <image>` and a unit restart updates one. Rolling back a NixOS
# generation does not roll these back.
{ lib, ... }:

let
  dataDir = {
    homeassistant = "/var/lib/homeassistant";
    matter-server = "/var/lib/matter-server";
    music-assistant = "/var/lib/music-assistant";
  };
in
{
  virtualisation.podman = {
    enable = true;
    autoPrune.enable = true;
  };

  virtualisation.oci-containers = {
    backend = "podman";
    containers = {
      homeassistant = {
        image = "ghcr.io/home-assistant/home-assistant:stable";
        volumes = [
          "${dataDir.homeassistant}:/config"
          "/etc/localtime:/etc/localtime:ro"
        ];
        # models go before home assistant if memory runs out
        extraOptions = [ "--network=host" "--oom-score-adj=-500" ];
      };

      # The image runs unprivileged by default and then can't write to a
      # root-owned data dir, hence the user.
      matter-server = {
        image = "ghcr.io/matter-js/matterjs-server:stable";
        user = "0:0";
        volumes = [ "${dataDir.matter-server}:/data" ];
        extraOptions = [ "--network=host" ];
      };

      music-assistant = {
        image = "ghcr.io/music-assistant/server:latest";
        volumes = [ "${dataDir.music-assistant}:/data" ];
        extraOptions = [ "--network=host" ];
      };
    };
  };

  systemd.services = lib.mapAttrs' (name: dir:
    lib.nameValuePair "podman-${name}" {
      unitConfig.ConditionDirectoryNotEmpty = dir;
    }) dataDir;

  # Announce framework.local over mDNS and resolve .local hosts on the LAN.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  networking.firewall = {
    allowedTCPPorts = [
      8123 # home assistant
      8095 # music assistant web UI
      8097 # music assistant streams
      8927 # sendspin
    ];
    allowedUDPPorts = [ 5353 ]; # mDNS
    # airplay and spotify connect both use random high ports
    allowedTCPPortRanges = [ { from = 32768; to = 65535; } ];
    allowedUDPPortRanges = [ { from = 32768; to = 65535; } ];
  };
}
