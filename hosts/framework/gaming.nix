# Boots into steam's game mode. "Switch to Desktop" goes to niri, and quitting
# niri comes back here. Jovian brings its own SDDM, so no GDM, and
# autoStart logs in without a password.
{ pkgs, ... }:

{
  jovian.steam = {
    enable = true;
    autoStart = true;
    user = "arcade";
    desktopSession = "niri";
  };

  programs.niri.enable = true;

  # By default waybar starts with any graphical session, game mode included.
  home-manager.users.arcade.programs.waybar.systemd.targets = [ "niri.service" ];

  environment.systemPackages = with pkgs; [
    fuzzel
    xwayland-satellite # niri starts it on demand, it just has to be in PATH
  ];

  fonts.packages = [ pkgs.go-font ];

  programs.steam.remotePlay.openFirewall = true;
}
