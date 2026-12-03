# Overlay for the SuperCollider live-coding and audio-creation stack.
#
# Every derivation this overlay adds is namespaced under `pkgs.music.*`, so the
# consuming configuration keeps its own `pkgs.neg`/top-level set untouched (the
# host in /etc/nixos re-exports the few names its modules still spell as
# `pkgs.neg.*`). The one exception is `supercollider` itself: the stack owns
# that build because its UGen plugins compile against exactly this package.
#
# Three shared helpers are handed to each package explicitly instead of being
# looked up from the package set, so this overlay never mutates `pkgs.lib`
# globally and works whether it is applied standalone or after the host's own
# overlays:
#   scPluginFarm  — fake SC source root the cmake UGen builds configure against
#   mkScQuark     — builder for pure-sclang quarks (lib/mkScQuark.nix)
#   mkScPlugin    — builder for cmake UGen plugins (lib/mkScPlugin.nix)
#   lib           — prev.lib extended with `mkMeta`, the meta builder that
#                   eighteen package files use for platforms/maintainers defaults
final: prev:
let
  mkMeta = prev.callPackage ./lib/mkMeta.nix { };
  lib = prev.lib.extend (_: _: { inherit mkMeta; });
  mkScQuark = prev.callPackage ./lib/mkScQuark.nix { };
  mkScPlugin = prev.callPackage ./lib/mkScPlugin.nix { };
  scPluginFarm = prev.callPackage ./build/sc-plugin-farm {
    supercollider = final.supercollider;
  };

  # One call shape for every package. callPackage rejects extra arguments a
  # function does not declare, so the shared helpers are filtered through the
  # package's own formals first — a quark gets mkScQuark, a plugin gets
  # scPluginFarm, and neither sees the other.
  helpers = {
    inherit
      lib
      mkScQuark
      mkScPlugin
      scPluginFarm
      ;
  };
  call =
    name: extra:
    let
      path = ./pkgs/${name};
      formals = builtins.functionArgs (import path);
    in
    prev.callPackage path ((builtins.intersectAttrs formals helpers) // extra);

  midiTranscribe = call "midi-transcribe" { };
  # Payload-only build: mido is the only python dependency the vendored writer
  # needs, so this avoids the CPU torch/triton closure entirely.
  midiTranscribePayloadSource = call "midi-transcribe" {
    pythonEnv = prev.python313.withPackages (ps: [ ps.mido ]);
    installWrapper = false;
  };
in
{
  # scide's QtWebEngine help browser is unused here (scnvim renders help
  # itself) and costs ~824 MiB of closure. nixpkgs only sets
  # -DSC_USE_QTWEBENGINE, so the build input has to be filtered out as well:
  # wrapQtAppsHook otherwise bakes it into bin/scide.
  supercollider = (prev.supercollider.override { useQtWebEngine = false; }).overrideAttrs (old: {
    buildInputs = builtins.filter (p: (p.pname or "") != "qtwebengine") old.buildInputs;
  });

  music = {
    # -- build infrastructure --
    scPluginFarm = scPluginFarm;

    # -- UGen plugins (scsynth server plugins + their sclang classes) --
    f0plugins = call "f0plugins" { }; # redFrik plugins: sound chips, euclidean rhythms, wavesets
    steroids-ugens = call "steroids-ugens" { }; # Steroids UGens (SSinOscFB, TDemand)
    super-bufrd = call "super-bufrd" { }; # subsample-accurate buffer reading (SuperBufRd & co)
    xplaybuf = call "xplaybuf" { }; # granular playback with crossfade
    mi-ugens = call "mi-ugens" { }; # Mutable Instruments eurorack modules (Clouds, Rings, …)
    guttersynth-sc = call "guttersynth-sc" { }; # coupled duffing oscillators, modal synthesis
    my-ugens = call "my-ugens" { }; # DWG instruments, Karplus-Strong, pitch tracking
    mdugens = call "mdugens" { }; # TPT SVF filters, SOSBank, PlateReverb/Phaser/Chorus
    portedplugins = call "portedplugins" { }; # VA filters, drum synths, Fverb reverb
    dwg-reverb = call "dwg-reverb" { }; # virtual room reverb (early reflections + FDN tail)
    softcut-sc = call "softcut-sc" { }; # monome Softcut multi-voice looper
    vstplugin = call "vstplugin" { }; # host VST2/VST3 plugins inside scsynth
    flucoma = call "flucoma" { }; # FluCoMa corpus manipulation (57 plugins)
    sc-faust = call "sc-faust" { }; # JIT-compile Faust DSP in scsynth (Faust UGen, jpverb)

    # -- pure sclang quarks --
    superdirt = call "superdirt" { }; # SuperDirt — sample-based SC engine (TidalCycles / raw SC)
    superdirt-mixer = call "superdirt-mixer" { }; # graphical mixer UI for SuperDirt orbits
    vowel = call "vowel" { }; # formant tables (SuperDirt initVowels)
    equi = call "equi" { }; # parametric EQ quark (SuperDirtMixer dependency)
    jsonlib = call "jsonlib" { }; # JSON en/decoder (SuperDirtMixer dependency)
    timestretch = call "timestretch" { }; # Ness Stretch extreme time stretch
    pitchshiftpa = call "pitchshiftpa" { }; # phase-aligned pitch/formant shifter (PSOLA)
    signalbox = call "signalbox" { }; # time/frequency-domain analysis tools
    crucial-library = call "crucial-library" { }; # AbstractPlayer live-coding system
    atk-sc3 = call "atk-sc3" { }; # Ambisonic Toolkit (first order ambisonics)
    hilbert = call "hilbert" { }; # Hilbert transform utilities (ATK dependency)
    pointview = call "pointview" { }; # spherical point visualisation (ATK dependency)
    sphericaldesign = call "sphericaldesign" { }; # spherical design point sets (ATK dependency)
    filelog = call "filelog" { }; # file logging/player classes (ATK dependency)
    mathlib = call "mathlib" { }; # math classes, matrices (ATK dependency)
    safetynet = call "safetynet" { }; # protect against dangerous audio signals
    ddwplug = call "ddwplug" { }; # dynamic per-note synth patching
    miscellaneous-lib = call "miscellaneous-lib" { }; # patterns, granulation, live-coding utilities
    ixiquarks = call "ixiquarks" { }; # GUI instruments/effects toolset

    # -- analysis --
    scmir = call "scmir" { }; # SCMIR music IR analysis library + CLI executables

    # -- content --
    dirt-samples = call "dirt-samples" { }; # sample library SuperDirt loads

    # -- standalone tools --
    midi-transcribe = midiTranscribe; # audio-to-MIDI transcription
    # Payload only: the host runs it with its ROCm torch interpreter. Discarding
    # references keeps the package's CPU torch/triton closure out of the system.
    midi-transcribe-payload =
      prev.runCommand "midi-transcribe-payload"
        {
          unsafeDiscardReferences = true;
        }
        ''
          mkdir -p $out/lib
          cp -r ${midiTranscribePayloadSource}/lib/midi-transcribe $out/lib/
        '';
    virtual-midi = call "virtual-midi" { }; # user-space virtual ALSA sequencer MIDI ports
    protoplug = call "protoplug" { }; # Lua live-coding VST2 plugins (Fx + Gen)
  };
}
