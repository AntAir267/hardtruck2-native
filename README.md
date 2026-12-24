# Hard Truck 2: Recompiled

Hard Truck 2: King of the Road (SoftLab-NSK), translated from its Windows program into C and
rebuilt as a native game for Linux and Windows: Vulkan graphics, SDL3 input and sound, controller
support with rumble, and a MORE OPTIONS page inside the game's own options menu (resolution,
widescreen, anti-aliasing, texture filtering, vsync, frame limit, dead zone, renderer, and the
Modern Patch fixes in two switches). The original look is always one option away.

**None of the game is in this repository.** You need your own copy, from Steam or GOG (Hard
Truck 2 - King of the Road, version 1.3). The translation of its king.exe is made on your own computer.

## State

Playable: menus, driving, keyboard and controller, music and movies work, and the translated
code gives the same results as the original in the project's checks (lockstep: the game's memory
compared frame by frame with the original code run in an emulator; and per-function tests). It has **not
yet been played start to finish**, so expect bugs; reports are welcome.

Known gaps: the instrument bar stays 4:3 in widescreen; no multiplayer; the game's own control
profiles are keyboard-only (the controller has its own layout). A Windows build has set the game up and run on a
Windows 11 PC; a download comes later. The controller has been tested with scripted input only, and the
Modern Patch fixes for trailers, high gears and dust haven't been tried in play yet.

## Playing

Linux: get the AppImage from the [releases page](https://github.com/AntAir267/hardtruck2-native/releases). It needs a
64-bit PC, Linux from 2020 or later and a graphics driver with Vulkan 1.3. There is no Windows download yet.

1. Make the AppImage executable (in its properties, or `chmod +x`) and run it.
2. The first time, it offers the copy of the game it finds in Steam's libraries, Downloads or the usual games
   folders, or asks for the folder where the game is installed (Steam or GOG) or the GOG installer
   (setup_hard_truck_2_...exe). It checks the files against the 1.3 release, then translates and compiles
   the game on your computer (a few minutes, once). The installer is only unpacked, never run.
3. After that it starts the game straight away.

The engine is already running when you start a new game: Space (X on a controller) turns it off.

Steam's copy plays the same: its king.exe is GOG's with a loader for Steam's achievements added, which
the setup leaves out. Achievements and Workshop mods don't work here. Your Steam folder is only read.

**Modern Patch**: the code fixes of aleko2144's [KoTR Modern Patch](https://github.com/aleko2144/KoTR_Modern_Patch)
are in, as two switches in the game (GRAPHICS, More), both off unless you turn them on:
- *Patch repairs*: an outside camera that stays close, the cab at its right height, no pause on the way into
  Greystone, fuel and fitted parts kept when you change trucks, gears above 9 on the panel, dust that flies the
  right way.
- *Patch driving*: steadier semi-trailers, collisions that don't lock trucks together, traffic that copes with
  narrow roads.

Its edited maps and vehicles aren't included.

Settings and saves: ~/.local/share/hardtruck2-native.

## Building from source

BUILDING.md: put the game's files in place from your own copy (Steam or GOG), then `make`. DESIGN.md is the
project's full record: how the translator and runtime work, every decision, and the checks. The
translator and most of the runtime come from the [AntiStatic Recomp Toolkit](https://github.com/AntAir267/AntiStatic-Recomp-Toolkit),
a submodule: clone with `git clone --recursive`.

## Helping

CONTRIBUTING.md has the rules (the main one: no game files, ever). Bug reports from playing are
the most useful thing right now.

## Licence

The Unlicense: public domain (LICENSE). Take anything you like. CREDITS.md lists the libraries
and their licences.
