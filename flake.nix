{
	description = "arcade's systems";

	inputs = {
		nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
		nixos-hardware.url = "github:NixOS/nixos-hardware";
		home-manager = {
			url = "github:nix-community/home-manager/release-26.05";
			inputs.nixpkgs.follows = "nixpkgs";
		};

		# Upstream helium-linux ships per-arch tarballs; this flake picks the right
		# one (AlvaroParker/helium-nix hardcoded the x86_64 AppImage, so the
		# aarch64 build was an unrunnable amd64 binary).
		helium = {
			url = "github:schembriaiden/helium-browser-nix-flake";
			inputs.nixpkgs.follows = "nixpkgs";
		};
		# Asahi kernel, firmware and boot glue for the M1 Pro. Pinned to a release
		# tag: main already wants nixpkgs-unstable (pkgs.avd-fw). No upstream
		# binary cache, so the first build compiles the kernel on the mac.
		apple-silicon.url = "github:nix-community/nixos-apple-silicon/release-2026-07-30";

		# The framework box follows unstable because that's all Jovian supports.
		# cascades stays on the release branch.
		nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
		home-manager-unstable = {
			url = "github:nix-community/home-manager";
			inputs.nixpkgs.follows = "nixpkgs-unstable";
		};
		jovian = {
			url = "github:Jovian-Experiments/Jovian-NixOS";
			inputs.nixpkgs.follows = "nixpkgs-unstable";
		};

		#affinity-nix.url = "github:mrshmllow/affinity-nix";
	};

	outputs = { self, nixpkgs, nixos-hardware, home-manager, apple-silicon, ... }@inputs: {
		nixosConfigurations.framework = inputs.nixpkgs-unstable.lib.nixosSystem {
			specialArgs = { inherit inputs; };
			modules = [
				nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
				inputs.jovian.nixosModules.default
				./hosts/framework/default.nix
				inputs.home-manager-unstable.nixosModules.home-manager
				{
					home-manager.useGlobalPkgs = true;
					home-manager.useUserPackages = true;
					home-manager.extraSpecialArgs = { inherit inputs; };
					home-manager.users.arcade.imports = [
						./home/arcade
						./home/arcade/bell-labs.nix
					];
				}

			 ({ pkgs, ... }: {
          #nixpkgs.overlays = [ affinity-nix.overlays.default ];
          #environment.systemPackages = [ pkgs.affinity-v3 ];
        })
			];
		};

		# M1 Pro MacBook. Rebuild with --impure (asahi firmware lives on the ESP).
		nixosConfigurations.cascades = nixpkgs.lib.nixosSystem {
			specialArgs = { inherit inputs; };
			modules = [
				apple-silicon.nixosModules.apple-silicon-support
				./hosts/cascades/default.nix
				home-manager.nixosModules.home-manager
				{
					home-manager.useGlobalPkgs = true;
					home-manager.useUserPackages = true;
					home-manager.extraSpecialArgs = { inherit inputs; };
					home-manager.users.arcade.imports = [
						./home/arcade
						./home/arcade/bell-labs.nix
					];
				}
			];
		};

		packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux"] (system:  {
			gram = (import nixpkgs { inherit system; overlays = [ (import ./overlays) ]; }).callPackage ./pkgs/gram.nix { };
			thoth = (import nixpkgs { inherit system; overlays = [ (import ./overlays) ]; }).callPackage ./pkgs/thoth.nix { };
			go-mono-psf = nixpkgs.legacyPackages.${system}.callPackage ./pkgs/go-mono-psf.nix { };
		});
	};
}
