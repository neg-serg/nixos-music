# nixos-music

The SuperCollider live-coding and audio-creation stack, as a standalone Nix
flake: UGen plugins, pure-sclang quarks, the sample library, VST hosting and the
three standalone tools the stack needs (audio-to-MIDI transcription, virtual
ALSA MIDI ports, Protoplug).

Extracted from the `trantor` NixOS configuration (`/etc/nixos`), where these
packages used to live under `packages/`. The host consumes this flake as an
input and keeps everything that is machine-specific: PipeWire/JACK routing, RME
HDSPe, CamillaDSP, the music-AI venvs and the licensed Renoise/Redux installers
(they cannot be redistributed). The `renoise-redux` recipe lives here; the host
passes those installers in as the `renoiseSrc` argument.

## Layout

```
flake.nix                  # packages.<system>.<name>, overlays.default
overlay.nix                # namespaced under pkgs.music.*; also overrides supercollider
lib/mkScQuark.nix          # builder for pure-sclang quarks
lib/mkScPlugin.nix         # builder for cmake UGen plugins
lib/mkMeta.nix             # shared meta builder (platforms/maintainers defaults)
build/sc-plugin-farm/      # fake SC source root the plugin cmake modules expect
build/sc-plugin-farm/headers/  # five SC sources the supercollider package does not install
pkgs/<name>/default.nix    # 38 derivations
pkgs/renoise-redux/        # recipe only; the host supplies the licensed renoiseSrc
```

## Usage

As an overlay, which is what the host does:

```nix
{
  inputs.nixos-music = {
    url = "github:neg-serg/nixos-music";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # then, in the pkgs construction:
  pkgs = import nixpkgs {
    overlays = [ inputs.nixos-music.overlays.default ];
  };
}
```

`pkgs.music.<name>` is then available (`packages.<system>.<name>` in the flake output is the same set, flat). Standalone:

```sh
nix build .#flucoma
nix flake check        # builds every package — slow on purpose
nix develop -c nixfmt .
```

## Invariants

- `sc-plugin-farm` must configure against the *same* `supercollider` the plugins
  run under. The overlay passes `final.supercollider` for that reason; do not
  replace it with `prev.supercollider` or a plugin will be built against headers
  the engine does not have.
- Plugin packages install server `.so` files to `lib/SuperCollider/plugins` and
  sclang classes to `share/SuperCollider/extensions/<installDir>` — the layout
  scsynth and sclang actually read. `lib/mkScPlugin.nix` owns that hoisting;
  a package's own `install` body only names what it moves.
- `supercollider` is rebuilt without the QtWebEngine help browser. `scnvim`
  renders help itself, and the dependency costs ~824 MiB of closure. The build
  input has to be filtered out too, not just the cmake flag.

## Scope

In: SuperCollider, its quarks and UGens, Dirt-Samples, VST hosting (VSTPlugin,
Protoplug), Renoise-side tooling, and the `renoise-redux` recipe (the host
supplies the licensed installers).

Out: audio hardware routing (PipeWire graphs, RME HDSPe, CamillaDSP), MPD and
players, the music-AI tagging/embedding stack, and the licensed Renoise/Redux
artifacts themselves.
