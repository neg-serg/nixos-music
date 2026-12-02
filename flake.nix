{
  description = "SuperCollider live-coding and audio-creation stack: UGen plugins, quarks, samples and VST hosting";

  # Pinned to the revision /etc/nixos runs, so a standalone build here and the
  # host build resolve to the same derivations. A consumer overrides it with
  # `inputs.nixos-music.inputs.nixpkgs.follows = "nixpkgs"`.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/113c61690ba6e41a3ad5d24e97c0e34f87667543";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      pkgsFor = system: nixpkgs.legacyPackages.${system}.extend self.overlays.default;
      forAll = f: nixpkgs.lib.genAttrs systems (system: f (pkgsFor system));
    in
    {
      overlays.default = import ./overlay.nix;

      # The flake schema puts packages directly under the system, so this is
      # `nix build .#<name>` — the same set the overlay exposes as pkgs.music.*.
      packages = forAll (pkgs: pkgs.music);

      # The point of a package flake is that every package still builds, so the
      # checks are the packages themselves: `nix flake check` is the gate.
      # Expect it to be slow (SuperCollider rebuild + fourteen cmake plugins).
      checks = forAll (pkgs: pkgs.music);

      formatter = forAll (pkgs: pkgs.nixfmt-rfc-style);
    };
}
