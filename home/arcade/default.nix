{ pkgs, lib, inputs, osConfig, ... }:

let
	helium = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;

	# Chromium multiplies wayland touchpad scrolling by 12. This feature, still
	# off by default, brings that down to 2.5 and leaves scroll wheels alone.
	# Only the last --enable-features counts, so repeat the one the flake sets.
	helium-scroll-fix = pkgs.symlinkJoin {
		name = "helium-scroll-fix";
		paths = [ helium ];
		nativeBuildInputs = [ pkgs.makeWrapper ];
		postBuild = ''
			wrapProgram $out/bin/helium \
				--add-flags "--enable-features=WaylandWindowDecorations,WaylandUnscaledTouchpadScrolling"
		'';
	};
in
{
	home.stateVersion = "26.05";

	imports = [
		./wallpaper.nix
	];

	programs = {
		direnv = {
			enable = true;
			nix-direnv.enable = true;
		};
	
		git = {
			enable = true;
			settings.user = {
				name = "Arcade";
				email = "l3gacy.b3ta@gmail.com";
			};
			settings.init.defaultBranch = "main";
		};

		fish = {
			enable = true;

			interactiveShellInit = ''
			# Autoactivate devenv
			${pkgs.devenv}/bin/devenv hook fish | source
			'';
		};
	};

  services.darkman = {
    enable = true;

    settings = {
      lat = 44.47;
      lng = -73.21;
    };

    lightModeScripts.gnome-light = ''
      ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'
    '';

    darkModeScripts.gnome-dark = ''
      ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
    '';
  };

	home.packages = with pkgs; [
		# dev
		claude-code
		(if pkgs.stdenv.hostPlatform.isx86_64 then btop-rocm else btop)
		devenv

		# thingy
		pkgs.gram
		helium-scroll-fix
		deluge
		pkgs.thoth

		# fonts
		go-font
		comic-relief
		garamond-libre
		eb-garamond

		# communication
		python313Packages.nomadnet
	] ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
		# x86-only: slack is a prebuilt amd64 binary
		slack
	] ++ lib.optionals (osConfig.networking.hostName != "framework") [
		# unstable marks it insecure (bundles the EOL firefox esr 140)
		zotero
	];
}
