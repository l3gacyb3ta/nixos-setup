# Framework Desktop (Ryzen AI Max): always-on services, local models, and
# game mode on the TV. Shared desktop bits live in
# ../../modules/common.nix.
{ config, pkgs, inputs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/common.nix
    ./gaming.nix
    ./services.nix
    ./llm.nix
  ];

  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    kernelPackages = pkgs.linuxPackages_latest;

    # Does nothing until the TPM is enrolled with systemd-cryptenroll; until
    # then boot asks for the passphrase. Enrolling brings services back after
    # a reboot unattended, but login has no password, so anyone who can power
    # the box on would be in.
    initrd.luks.devices."luks-e872d443-53c0-4ed1-bb59-96ce27d6cc5b".crypttabExtraOpts = [
      "tpm2-device=auto"
    ];
  };

  networking.hostName = "framework";

  # The big drive: steam library and models.
  fileSystems."/data" = {
    device = "/dev/disk/by-label/data";
    fsType = "ext4";
    options = [ "nofail" "noatime" "x-systemd.device-timeout=10s" ];
  };

  # Always on, whatever steam or a power button asks for.
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  services.printing.enable = true;

  environment.systemPackages = with pkgs; [
    vulkan-tools
  ];

  # Unstable regressions (devenv-nix 2.35 vs libgit2 2.0, deluge-gtk failing
  # pythonMetadataCheckPhase). Drop once nixpkgs-unstable fixes both.
  nixpkgs.overlays = [
    (_: prev:
      let
        stable = inputs.nixpkgs.legacyPackages.${prev.stdenv.hostPlatform.system};
      in
      {
        inherit (stable) devenv deluge;
      })
  ];

  services.tailscale.extraSetFlags = [ "--ssh" ];

  system.stateVersion = "26.05"; # Did you read the comment?
}
