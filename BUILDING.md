# Building

Developers build from source; players use the AppImage (README.md), which does all of this for
them on first run.

Clone with the toolkit: `git clone --recursive https://github.com/AntAir267/hardtruck2-native`
(or `git submodule update --init` in an existing clone). The translator and most of the runtime
are the AntiStatic Recomp Toolkit's (third_party/antistatic, pinned to a release tag); runtime/
holds what is Hard Truck 2's own.

You need gcc, make, Python 3 with Capstone (`pip install capstone`), the Vulkan loader and
headers, FFmpeg's development libraries (libavformat, libavcodec, libswscale, libswresample,
libavutil), zlib, and SDL3 3.4.18 or later built as a static library in third_party/sdl3
(third_party/README.md says how). glslangValidator is needed only after a
shader in the toolkit changes.

1. Put the game's files in ~/.local/share/hardtruck2-native/game from your own copy, Steam's or
   GOG's installed folder or GOG's installer:

       python3 tools/install.py "$HOME/.local/share/Steam/steamapps/common/Hard Truck 2 King of the Road"
       python3 tools/install.py setup_hard_truck_2_king_of_the_road_1.3_amd_rdna_fix_(52932).exe

   The source is only read. Version 1.3 is supported: every file is checked against
   builds/ht2_gog13.manifest.sha256 (GOG's). Steam's king.exe is the same program with a loader for its
   achievements added; install.py takes that off, and the result must be GOG's file to the byte.
   Steam's own versions of the films, texts, controller profiles and settings are accepted as
   they are. tests/install_check.sh FOLDER... tries all this on installed copies.
2. `make` translates king.exe into gen/ and builds build/ht2. `make install` adds it to the
   applications menu.
3. `build/ht2` runs the game in a window. `--test` makes a run deterministic (for --hash and
   frame dumps); DESIGN.md describes the checks (fncheck, the Unicorn reference build and
   lockstep).

The Linux player download is made by the AntTools release packager from tools/release/release.toml
and its hook build.sh; it checks the result for private names, licences and a clean set-up on Ubuntu
20.04 (the packager isn't in AntTools' public repository yet). tools/release/windows.sh OUT_DIR makes
a Windows zip for testing, cross-built with Zig (no Windows needed; third_party/win).
tools/dev/wine_lowfree.c says how to test it under Wine.
