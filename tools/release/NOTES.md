# Hard Truck 2: Recompiled 0.1.0-alpha

The first release: Hard Truck 2: King of the Road as a native Linux game, with Vulkan graphics,
controller support and widescreen. You need your own copy of the game, from Steam or GOG (version 1.3);
nothing of the game is in this download.

## Setting it up
Make the AppImage executable and run it. The first time, it finds your Steam or GOG copy or asks where it is,
checks the files, and builds the game on your computer (a few minutes, once). It needs a 64-bit PC, a
graphics driver with Vulkan 1.3, and Linux from 2020 or later. There is no Windows download yet.

## What works
Menus, driving, music and movies, keyboard and controller with rumble, native resolution and
widescreen. The port's settings are in the game: GRAPHICS, then More.
Two of them, both off by default, add the code fixes of aleko2144's KoTR Modern Patch: Patch repairs (outside
camera, cab height, fuel, pauses) and Patch driving (semi-trailers, collisions, traffic).

The engine is already running when you start a new game: Space (X on a controller) turns it off.

## Known gaps
- It has not been played from start to finish yet: expect bugs, and please report them.
- In widescreen the instrument bar stays 4:3.
- No multiplayer, no Steam achievements, no Workshop mods.
- The controller has been tested with scripted input only.
- Modern Patch's fixes for trailers, high gears and dust haven't been tried in play yet.

Settings and saves are in ~/.local/share/hardtruck2-native.
