# Hard Truck 2: Recompiled: design notes

A native Linux port of Hard Truck 2: King of the Road (SoftLab-NSK / Buka, 1998-2002; "Дальнобойщики
2"), GOG 1.3, by static recompilation of the original king.exe: the game's own x86 code is
translated into C and built against a stand-in for Windows and DirectX 7 on SDL3 + Vulkan. The
same method as 1NSANE: Recompiled and the TD6 port, whose translator and runtime this project forks.
Bring your own game: the repository holds only our tools and runtime, never the game's code, data
or the generated C.

## Decisions

### 1. Goal (2026-10-26)
"Decompile this to run on Linux with Vulkan and add native controller support." As the other
ports: faithful by default (physics, AI, timing, look; original bugs kept except crashes), extras
as options.

### 2. Translation and runtime: fork of the TD6 port (2026-10-26)
Why: king.exe is the same kind of program as TD6.exe (32-bit MSVC, statically linked CRT,
DirectX 7 through DirectDrawCreateEx). tools/ is the TD6 port's translator unchanged at the fork;
runtime/ is its runtime minus the TD6-only parts (bink.c, wma.c; widescreen.c and padgame.c are
empty stand-ins until the game's own hooks are found). builds/ht2_gog13.py holds this build's
knowledge (addresses only).

### 3. The game and its files
- Source: the maintainer's GOG installer setup_hard_truck_2_king_of_the_road_1.3_amd_rdna_fix_(52932).exe in
  the downloads folder, unpacked with innoextract (never run) into
  the game folder (554 MB; the installer's tmp/, app/, commonappdata/ and
  __redist/ left out). GOG's ddraw.dll there is its "DirectX 1-7 wrapper" (dxcfg.exe/ini
  configure it): not used, our runtime is DDRAW.dll.
- king.exe: 2,908,160 bytes, sha256 4412a5f6..., linked 2002-03-19, base 0x400000, no
  relocations, entry 0x61f57a. .text 0x401000 (2.3 MB), .rdata 0x64a000, .data 0x66b000,
  .rsrc 0x77f000. MSVC with a static CRT and MFC-style classes (CTempGdiObject); many debug
  strings with C++ function signatures (AI, players, orders, police, mafia).
- Imports: KERNEL32 124, USER32 114, GDI32 36, DDRAW (DirectDrawCreateEx, DirectDrawEnumerateA),
  DINPUT (DirectInputCreateA), DSOUND #1, WINMM (timeGetTime, mmio*), MSVFW32 (ICOpen,
  ICDecompress, ICSendMessage, ICClose: the movies), WSOCK32 (8 by ordinal: network play),
  ADVAPI32 (registry writes), ole32 (CoCreateInstance, structured storage), OLEAUT32 #4 #6,
  WINSPOOL (printer), SHELL32 (drag and drop), COMCTL32 #17. DirectPlay error strings: network
  play through DirectPlay (CoCreateInstance) [guess].
- Settings: TRUCK.INI ([ENV] xres/yres/fullscreen/d3d, [RENDER] fog, xpyramid/ypyramid = the
  view's half-angles [guess], [EFFECTS], [JOYSTICK], [DRVn] per display driver), kmjin.ini (keys
  [guess]), WEATHER.INI.
- Movies: kotr.avi, kotrDemo.avi (and KotrNewgame.avi named in the exe), Indeo Video 5 (IV50),
  decoded by the game through Video for Windows (ICDecompress): FFmpeg has an Indeo 5 decoder.
- Music: MUSIC\track01l.mp3..track12, found with "?*.mp3"; how the game decodes MP3 is not known
  yet (no ACM or DirectShow import; maybe loaded at run time) [guess].
- Data: COMMON\, ENV\ (maps: *.b3d models, *.res resources, *.way roads), MENV, MTB, MTR, *.sch
  schemes, *.bne, *.fon fonts, LOAD.RES, MENU.SFT.

### 4. What the runtime adds for this game (2026-10-26)
- Translator: `enter`, `xlatb`, 16-bit `shld/shrd`, `bt/bts/btr/btc` (memory with a register
  offset: the CRT's charset bitmaps), moves from/to `ds`/`es` (flat, 0x23), and the MMX of the one
  routine that has it (0x5fe182, a colour fade: movd, punpcklbw, pmullw, paddusw, psraw,
  packsswb, emms; registers in CPU.mm[]). The 8-bit `div` had a `%%` bug (fixed here, also in
  the TD6 port's copy [guess: same bug there, not checked]). Result: 12,271 functions, no
  untranslated instruction. Jump tables in builds/ht2_gog13.py [verified: disassembly].
- Windows: king.exe is an MFC 4.2 application (AfxFrameOrView42s windows, CBT-hook subclassing,
  OnIdle game loop). USER32/GDI32 and kernel32x.c come from the LEGO Island 2 port (LA Rush's multi-window
  layer); inifile.c (the LEGO Island 2 port's, plus section/key listing: kmjin.ini's joystick sections are
  read by listing their keys); winmisc.c (string resources, OLE BSTRs, file mappings in files.c,
  and failing stand-ins for WSOCK32, WINSPOOL, drag and drop); LoadLibrary/GetProcAddress find
  any runtime function by name (the LEGO Island 2 port's approach): the game loads dsound.dll itself.
- dplay.c: an IDirectPlay4A with no connections. The game stops with a fatal error without one
  (D1gate.cpp) [verified: run]. No network play.
- storage.c: OLE structured storage (real compound files, read and written): player profiles
  (DRIVER.pl1: streams settings, ver, $dev_000, storage listofgames) and the shipped movie.mvp.
  Checked: our files' directories read back correctly with an independent script.
- mmio: opening by a file handle (adwInfo[0]) as well as by name and from memory.
- ddraw: SetCooperativeLevel accepts NORMAL with EXCLUSIVE|FULLSCREEN (the game asks for both).
- game.c: hooks for this game. image_ready (0x5b9ec0): see the comment there (an on-demand,
  non-square image drawn as a surface had no pixels in Direct3D mode).
- Renderer: the shipped TRUCK.INI has d3d=off (the 8-bit software renderer, which draws through
  GDI in a window here: nothing shown yet); d3d=on uses DirectDraw 7 + Direct3D 7 (HAL device,
  640x480x16 for the menus) on the Vulkan renderer. Tests use a TRUCK.INI with d3d=on in the
  test user folder.

### Open (see the handoff)
- Movies: the game reads kotr.avi itself (mmio) and decodes through MSVFW32 (Indeo 5), and asks
  GetAVIInfo.dll (an ATL COM server shipped with the game, CLSID {568df44f-...}, interface
  {5f3b918f-...} through IID 0x67e348 [guess: which is the class and which the interface]) for the
  file's layout. Both missing: the game skips the movies with "avi subsystem error".
- C++ exceptions: handled by AntiStatic (translator/eh.py); since v0.2.67 the static C runtime's own
  handlers are named in builds/ht2_gog13.py, so all 1,305 C++ and 20 SEH tables are read (section 16).
- Reference: run the original under Proton to compare (no Wine or virtual display installed;
  GE-Proton and gamescope are).

### 5. Renderer and settings (2026-10-26)
- The game as GOG ships it (TRUCK.INI d3d=off, cres=1) is the port's: menus are 8-bit
  palettized DirectDraw at 800x600 (mode search 0x5d4240: 1 byte per pixel =
  DDPF_PALETTEINDEXED8), presented each frame by Blt(primary <- an 800x600 P8 system-memory back
  buffer); the loading screen too; the 3D world is Direct3D 7 (640x480x16, DrawPrimitive /
  DrawIndexedPrimitive[Strided]) even with d3d=off [verified: run logs, frame dumps]. The runtime
  offers 8-bit modes and the Vulkan upload turns indexes into colours (ddraw_palette_argb;
  SetEntries marks 8-bit surfaces dirty). The software rasterizer (swrast, used when Vulkan is
  off, e.g. a plain --test run) has no palettes: test runs that look at frames set
  HT2_GPU_OFFSCREEN=1.
- d3d=on: the loading screen becomes a Direct3D session (640x480x16, or 800x600x16 with cres=2)
  and its first overlay image crashes at 0x5d6f45 (a non-square on-demand 16-bit image copied
  from NULL). The original does the same under Wine (GE-Proton 10-32, gamescope headless,
  work/ref-wine: its logs; the game copy and Proton prefix were deleted - to redo, copy the game folder there with the test TRUCK.INI, drop GOG's ddraw.dll, and run GE-Proton's proton script with STEAM_COMPAT_DATA_PATH in that folder under gamescope --backend headless) [verified]: GOG ships d3d=off probably for this. game.c's image_ready hook
  avoids the crash, but the menus then show the loading screen's 16-bit surfaces in their 8-bit
  screens (black). Not pursued: d3d=off already gives Direct3D for the 3D world.
- fullscreen must be on: the game's windowed mode draws through GDI (nothing shown). game.c makes
  the user folder's TRUCK.INI from the game's at the first start and keeps fullscreen=on; the
  port's own window (or full screen) shows the game's picture scaled.
- The test clock: the game calibrates its clock over Sleep(2000) at start-up (0x6035f0, against
  timeGetTime); --test runs' Sleep on the main thread moves the virtual clock (other threads'
  Sleep is real time: the music thread retries DirectShow every 0.4 s).

### 6. Controllers (2026-10-26, padgame.c)
- The game reads joysticks with DirectInput (c_dfDIJoystick, listed once at start-up; dead zone
  20 % except X) and maps them with kmjin.ini (section = DirectInput product name; "J A2+",
  "J B1", "J povB1"). The keyboard comes through window messages.
- Every controller is shown as "Xbox Controller"; the user folder's kmjin.ini is the game's with
  our section first (written when missing). Layout: left stick steers, RT accelerates, LT brakes
  (the triggers are one axis: the profile says ACCEL = J A2+, which the game's screen shows as
  A2-), RB/LB gear up/down, A parking brake, B horn, X start engine, Y hook trailer, Back map, L3
  headlights, D-pad up pager / down wipers / right load cargo / left unload. The camera actions
  take buttons only (axes 4/5 and button 10 are not accepted there), so while driving the right
  stick and R3 are keys: look left/right (Del/PgDn), camera closer/further (Home/End), outside
  view (V). Start is Escape while driving; in the 8-bit menus D-pad/left stick are the arrow
  keys, A/Start Return, B Escape (leaves a sub-screen, menu.c), RB Tab (next group of buttons).
- A new player profile's device is the controller when one is connected (hook on 0x5275c0: as
  the CONTROLLERS screen's arrow, 0x530730(1) and 0x512ce0 on the game object, then [EFFECTS]
  control=1). An existing profile keeps its choice.
- Verified headless with the scripted controller: menus, a fresh install driving with RT and
  the left stick, look right, outside view. Not yet tried with a real pad by the maintainer.
- Rumble (options.txt rumble = on|off, default on): the controller is a force-feedback joystick.
  The game's effects [verified: its log strings and CreateEffect calls]: cFFBEF_offRoad (sine,
  rough ground: the big motor, up to full on grass), cFFBEF_bounce (short constant forces: bumps),
  a square wave, cFFBEF_Constant (endless constant force: a wheel's steering torque, left off the
  motors), ToCenter / ResistOnMove (spring, damper: not offered, the game goes on without them).

### 7. Resolution and widescreen (2026-10-26)
- resolution = native (the default here): the renderer draws render targets at the size the
  picture has in the window (vk.c, from the TD6 port); the game keeps its own 640x480 / 800x600
  coordinates. Its GRAPHICS screen still offers 640x480 to 1600x1200 at 16 bits.
- widescreen = on (default; off, or an aspect such as 16:9): Hor+ (widescreen.c). The world
  camera's projection is made by the game from a fixed horizontal view ([EFFECTS] xpyramid,
  camera +0x58; y scale = x scale * viewport width/height: 1.02152 / 1.52041 for the 640x430
  driving viewport) [verified: run log]. d3d.c keeps the program's x scale and, for a
  perspective projection with a full-width viewport, uses it divided by the widening
  (widescreen_projection_x); vk.c spreads draws made with such a projection across the wider
  picture (proj_widened) and keeps everything else 4:3 in the middle: the instrument bar, the
  pager, messages, menus (8-bit screens), the small 101x76 view (its own projection). GetTransform
  gives the program its own matrix back.
- Culling (corrected 2026-10-27): the game draws only what is inside its [RENDER] view pyramid
  (TRUCK.INI xpyramid/ypyramid 1.2/0.9, render object +0xbe8/+0xbf0), separate from the
  projection's [EFFECTS] xpyramid. With only the projection widened, objects outside the 4:3 view
  were dropped or cut along its edge: dead strips at the sides and pop-in there (real full
  screen). widescreen.c hooks 0x5df9a0 (to the camera +0x58/+0x54) and 0x4e04c0 (to +0x24a0) and
  widens xpyramid by the same factor while they run [verified: frames at 2560x1440 identical to a
  TRUCK.INI xpyramid of 1.6]. Whether the game also uses +0x24a0 for traffic placement is not
  known [guess: render only]. The earlier "same draw counts" check was wrong: dead end, do not
  rely on draw counts for culling. Off in --test runs unless HT2_WIDESCREEN=1.

### 9. Options in the game's own menu (2026-10-26)
GAME-GOALS.md asks for every setting a port adds to be in the game's own
options menu, in its style; options.txt stays for testing and power users. The maintainer chose the
game's own menu over an overlay. Defaults: native resolution and widescreen on (the maintainer's choice; GAME-GOALS allows enhancements
on at launch as long as the original look stays reachable in the options). Everything else
starts original.
Done (menu.c, 2026-10-26): MORE OPTIONS, a second page of the GRAPHICS screen, built only from
the game's own parts (toolkit map: work/decomp/menu/MENU.md). An "aright" arrow + "More" right of
AUTODETECT opens it (keyboard/pad: Up from AUTODETECT, then Return/A). The page is the
CONTROLLERS screen's panel (c\backCtrlOpt.txr at 200,153, its rows made with 0x512eb0 on the
same 20-px grid, DEFAULT c\def, CANCEL c\canc); the device box at the top holds "More Options"
(LARGE.FON) between the arrows, the left one goes back, the right one is disabled. Rows: Display,
Resolution, Widescreen, Anti-aliasing, Textures, Colours, Vsync, Frame limit | Rumble, Dead zone.
Each row's two small cells are merged on the menu surface after the screen's draw (the divider
covered with the cell's own pixels; surface +0x18 = pixels [verified: probe]) and the value is
drawn there (MENU.FON; y given to 0x5e97a0 is the text's bottom [verified: 0x5e995c]).
Return, a click or Right = next value, Left = previous (a copy of the text row's vtable with its
key slot replaced), Escape = back to the first page (same for the page container). Every change
applies at once (options_changed: widescreen, vk_options, win_options, frame limit, dead zone)
and is written to options.txt; CANCEL (cmd 2, which also closes the screen as the game's does)
puts back the values the page had when first opened. render_thread stays file-only (needs a
restart). Hooks: 0x515460 (ctor), 0x515ac0 (OnCommand; the original runs first, it ignores ids
above 0x8a), 0x5162e0 (draw; the card name is blanked while the page shows). Command ids 0x11c..
with tooltips in mess slots 310+.
Findings: the game's panels have art in the focused state only (T_FOCUSED 0x6cd368 has no image),
so with the focus outside a panel it is not drawn and old pixels show; our panel gets the art in
all four states. Arrows move inside a group only; Tab (pad: RB, added) goes to the next group:
from the rows Tab reaches CANCEL, then DEFAULT [verified: runs 78-81].
Escape (pad B) now leaves a main-menu sub-screen (2026-10-26: before, only the mouse could,
by clicking another round button): hook on 0x5d8260 (a screen's input). An Escape nothing on the
screen takes comes back from the root as 0x801b (0x5bf520), i.e. OnCommand(0x1b), which no
screen uses (switch tables checked); instead the screen is closed as the main menu's switch does
(0x527130): GRAPHICS/CONTROLLERS/CHANGE DRIVER get OnCommand(1) first (save, may veto via
0x674a28), then hide (vt+0x20), main +0x174 = 0, main vt+0x24. Escape on the MORE OPTIONS page
is taken by the page (back to the first page). Verified headless: GRAPHICS (both pages),
CONTROLLERS, SINGLE PLAYER, EXIT ("no"); Start while driving still opens ON THE ROAD.

### 8. options.txt (2026-10-26)
Written at the first start (outside test runs) listing every option at its default, commented
out (options.c): display, resolution (native default), widescreen (on), antialiasing (off | 4x),
textures (original | smooth), colour_precision (original | high), vsync, frame_limit,
render_thread, rumble, controller_deadzone. Checked in driving frames: 4x (drawn at 2x each way),
smooth and high change the picture and run. Not listed: antialiasing taa / fsr / dlss (the TD6 port's
temporal anti-aliasing follows TD6's scene; not checked here, FSR 2 and DLSS absent on the 890M),
menu_fps (no menu/driving test for this game: it does nothing), render_scale (temporal only).

### 10. Roadmap after the options page (GAME-GOALS.md, 2026-10-26)
- Fully functional first: a play-through start to finish with no known crashes (playtesting),
  then the project's checks (lockstep with --seed, fncheck) passing on a race.
- Lockstep (2026-10-26): translated and reference builds match memory exactly through frame 408
  of "skip the movie, single player, new game" (start-up, menus, the options page's
  construction, the start of loading); tools/lockstep.py --seed work/seed --keys
  "200:ESCAPE*4,300:RETURN*4,400:RETURN*4,1500:SPACE*4,1560:UP*200" --frames 1800. Made possible
  by: (1) the reference build runs hooked functions as the translated build does (gen/table.c
  hooked_table; Unicorn code hook -> HOOK_TRAMP -> the wrapper), and calls from that translated
  code back into the program run in Unicorn until they return to the pushed return address at
  that stack depth (or above: "ret n"); the stack is not touched (a swapped-in sentinel showed in
  memory); Unicorn only honours `until` in blocks translated afterwards, so the block at the
  return address is dropped first (uc_ctl_remove_cache) - without that the original code ran on
  past the return [verified: runs lockstep2-8]; (2) the --test clock moves only on the main
  thread's readings (other threads see it plus their own), which made two translated runs
  identical. HT2_CALLS_ONLY=1 with --hash-calls lists call sites without hashing (fast).
  Frame 409 (sound thread 1 waking every 191 ms in real time against the main thread) fixed
  2026-10-28: --test runs schedule the game's threads one at a time (sync.c, the LEGO Island 2 port's
  scheduler: turns pass at waits, sleeps, thread ends and the main thread's frame ends; timed
  waits time out at frame ends) and the sound clock moves at frame ends only. Lockstep now
  IDENTICAL on all 1800 frames of that run (menus, new game, engine start, driving) [verified:
  build PC, job 20261028-004106]. tools/dev/bisect_frame.sh N KEYS finds the first differing call
  in frame N (HT2_CALLS_ONLY for the fast pass).
- fncheck (make check; on the build PC ~2 min): 12040 pass, 16 functions FAIL, all classified harmless
  in tests/fncheck_baseline.txt (x87 status bits, NaN payloads, clock reads, MMX/x87 TOP).
  Compare new runs against that file.
- Overhead, first numbers (2026-10-28, the laptop, NOT quiet: load ~4.5 from other sessions, so
  approximate): off-screen real time at 2560x1440, 4x anti-aliasing, widescreen, HT2_PACE=60,
  parked in the yard: GPU ~8 ms a frame, game thread CPU 5.3-6 ms a frame (HT2_CPU_FROM), the
  process ~0.4 of a core, frames 16.7 ms (slowest ~19). HT2_PROFILE (perf is not allowed here:
  perf_event_paranoid 4; tools/profile.py names nothing, use nm: work/nm.txt): 21.6% of all CPU
  is render_main spinning (2000 pauses each time its queue runs dry, ~550 times a frame), then
  game code (0x5b4670, 0x5af090, 0x5db5c0...), tnl_vertex 2.8%, fpu_fcos/fsin 3.5%.
  Dead end: waking the sleeping render thread only every 32 commands (and spinning 200) starved
  it: 1747 frame-ahead waits, 24 ms frames - because the frame-ahead wait did not wake it (fixed
  2026-10-29, section 11). Next try, on a quiet machine: a shorter spin with
  the per-draw wake kept, measured against this baseline; or handing work over in bigger blocks
  without the thread falling a frame behind.
- Overhead (older note): no measurements yet. To take before any change: frame time, game-thread CPU, GPU
  time and load time (start to menu, menu to driving) on the 890M at the maintainer's resolution, with the
  render thread on. Likely simple wins: the 8-bit menus upload the whole 800x600 back buffer
  through the palette every frame (only on change would do), per-call lookups in d3d.c.
  Big restructures (direct Vulkan for the game's draws) wait until the game is fully functional.
- Big enhancements (ray tracing, AO, volumetrics) wait for the same; renderer from the TD6 port
  already has the depth/motion data and toggled passes.

### 11. Native Vulkan renderer (plan, 2026-10-29; the maintainer's exception in GAME-GOALS.md)
The maintainer approved building it now: switchable in MORE OPTIONS, the current path the default until the maintainer
has played the new one, verified without the maintainer on the build PC (same scenes through both paths,
frame-by-frame image comparisons, lockstep, fncheck).

What is there now: the game already draws through our own Vulkan renderer (vk.c, the TD6 port's),
behind stand-ins for Direct3D 7 (d3d.c: COM methods, state tracking, the fixed-function transform
for CPU-path draws) and DirectDraw (ddraw.c: surfaces, Lock/Unlock copies, 8-bit menus converted
through the palette and uploaded whole every frame), with a command queue to the render thread
(vkthread.c). No DXVK or Wine. So "native" here means removing that D3D/DirectDraw layer and the
per-draw copying, with the game's own engine feeding Vulkan directly.

Inventory [verified: HT2_DRAW_SITES and HT2_PROFILE runs, 2026-10-28/29]:
- CPU while driving: game code 55%, vkthread.c 24% (the render thread's spin, section 10),
  d3d.c 4.6%, fpu.c 4.3% (sin/cos), vk.c 2.3%, Vulkan driver 1.9%. The D3D layer itself is small;
  the queue and its spin are not.
- Draws come from 10 call sites. 0x5b14a0 (DrawIndexedPrimitiveStrided, ~60% of draws, most
  vertices) and 0x5b1000 (DrawPrimitiveStrided, ~35%) are the engine's mesh submitters: strided
  model-space XYZ|NORMAL|TEX1/TEX2 arrays from a vertex record (param +4/+8), Direct3D's transform
  and lighting from matrices set before, clip status (vt+0x6c) and a render state (0x88 =
  CLIPPING) per call, and an optional "global intensity map" (lightmap) stage written per call by
  0x5b0ea0/0x5b0f20/0x5b0f90 into the engine's buffers +0x21f0/+0x41f0 (dynamic). The rest:
  0x5b2000, 0x5b26c0, 0x5c6190 (2 sites), 0x5cd650, 0x5c5c50 (big batches, ~170 vertices),
  0x4cc940, 0x579100 [guess: sky, sun/flares, road marks, HUD-like 3D; to identify].

Design:
1. Option "Renderer: Original / Native" (MORE OPTIONS row, options.txt renderer=original|native,
   default original). Applies at the next level load.
2. Native path, step 1: hooks on 0x5b14a0 and 0x5b1000. They read the game's vertex record and
   index list directly and hand vk.c a compact draw: a GPU-resident mesh (cache keyed by array
   address, count and stride; content hashed when first seen and when the engine's change marks
   say so [guess: to find]; dynamic arrays such as the lightmap stage streamed per draw), the index
   range, the current world/view/projection and the few states that draw changes. No COM calls,
   no D3DState copy into the queue, no per-draw vertex copy. The engine's material and state
   setup (SetRenderState/SetTexture from its own code) still goes through d3d.c at first, and the
   native draw reads the current state; reading the engine's materials directly comes later.
   Same pipelines and shaders as now (tnl.vert/draw.frag), so pictures can match pixel for pixel.
3. Step 2: the other draw sites; the 8-bit menus uploaded only when they change; textures
   uploaded straight from the cluster images; the render thread fed whole frames of compact
   draws (woken per frame, no spin).
4. Step 3: profile both paths on a quiet laptop; record the numbers here.
Verification for every step (build PC, a farm job): scripted scenes (menus, GRAPHICS and MORE
OPTIONS, the yard, a drive on keys, look left/right) through both paths with --vk-software
(lavapipe: identical pixels run to run), presents compared frame by frame (identical, or each
difference explained); lockstep on the race run with the native path on (the renderer only
reads game memory); fncheck against tests/fncheck_baseline.txt; --vk-validate on NVIDIA; then
one look on the laptop (Radeon 890M, RADV). Risks: dynamic vertex arrays the cache must notice (fall back to
streaming when unsure), state set inside the submitters (clip status, CLIPPING) applied the
same way, and lockstep memory: the hooks must not write game memory.

Step 1 done (2026-10-29): renderer = native (MORE OPTIONS > Renderer; d3d.c native_layout):
draws in the game's own layouts (XYZ, optional normal and colours, at most one 2D texture
coordinate, no blend weights) are packed into tnl.vert's 40-byte record and transformed and lit
on the GPU, any size (vk_tnl_min is TD6's rule); a colour source naming a colour the vertices do
not have takes the material (as mat_source). The existing GPU path only took TD6's exact 0x1d2
layout, so before this every Hard Truck 2 mesh went through the CPU transform. Results [verified:
build PC]: 99.2% of draws native (526950 of 531154; the rest TEX2, the lightmapped ones); presents vs
the original path on lavapipe (tools/dev/compare_render.sh): menus identical except the Renderer
row itself, 3D frames differ in ~10% of pixels by under 3% (GPU vs CPU lighting rounding) and in
at most 12 pixels per frame by more (triangle edges); lockstep IDENTICAL on the 1800-frame race
run with renderer = native (work/seed/options.txt); CPU (build PC, paced 60, tools/dev/perf_ab.sh):
vertex processing 0.55 -> 0.33 ms a frame, game thread 2.63 -> 2.47 ms, process CPU -3%, GPU the
same. Next: the TEX2 (lightmap) layout; then the queue and its spin (the real cost).
Lightmapped meshes (2026-10-29): XYZ|NORMAL|TEX2 without colours carry their second coordinate
set in the record's colour slots; tnl.vert (flags.x bit 64) reads them back bit for bit
(packUnorm4x8) and gives each stage the set its TEXCOORDINDEX names. Now 100% of draws native
(531154, 0 on the CPU transform) [verified: build PC]: presents vs original on lavapipe differ in
13-16% of pixels by under 3% and in at most 13 pixels a frame by more; lockstep IDENTICAL (1800
frames, renderer = native); validation layer loaded, 0 messages over 2200 frames (HT2_VK_VALIDATE
on the RTX 4070); the laptop (Radeon 890M, RADV) 2560x1440: 682 of 3.7M pixels differ by more than 3% (edges).
Not done: GPU-resident meshes (the draws are small: ~26 vertices on average, so the per-draw
vertex copy is a few KB a frame; the per-draw state snapshot, ~2.4 KB a draw, is the bigger copy).

Where the CPU goes now (2026-10-29, the laptop, renderer = native, render thread on, profile with
other sessions running so shares only): game code 71%, libc 6.3% (copies ~3.3%, the wake's
mutex/cond ~1.7%), vkthread.c 5.1%, fpu.c 4.9% (fsin/fcos 4.2%), vk.c 2.9%, Vulkan driver 2.6%,
d3d.c 2.5%. The state snapshot now goes over only when it changed (HT2_STATE_ALL=1 the old way):
presents identical (11 of 11, lavapipe), game thread 0.98 -> 0.81 ms a frame, process CPU -0.7%
[verified: build PC]. So the layers between the game and Vulkan are ~12% of the CPU in all; the rest is
the game's own translated code (x87-heavy: the next big lever is the translator's x87 and flags
code, or hand-written native versions of the hottest game functions 0x5b4670, 0x5db5c0,
0x5af090, 0x5f1190, 0x5f1770...). GPU-resident meshes would save little (small draws).

Queue and spin (2026-10-29, both renderers, it is the default path's render thread): the sleeping
render thread is woken per 32 commands, at present and by every wait for it (vk_sync, the
frame-ahead wait - leaving that one out was the 2026-10-28 dead end's starvation), its spin 100
pauses. Build PC, paced 60, 2560x1440: process CPU 25.9 -> 22.1 s (thread off: 21.6 s), game thread
2.7 -> 0.9 ms a frame, 10 frame-ahead waits in 3300 frames, frames 16.66 ms; thread on vs off
presents identical on lavapipe (11 of 11); the laptop (Radeon 890M, RADV) the same picture: 16.65 ms frames,
game thread 0.68 ms, 9 frame-ahead waits [verified: tools/dev/perf_ab.sh, compare_render.sh].

### 12. Native code: the game rewritten function by function (2026-10-29: "the whole thing native")
Goal: the translated game code (king.exe's 12271 functions as generated C) replaced by
hand-written native C, working on the same memory and structures, until nothing translated is
left on the paths that run. Every function not yet rewritten stays translated, so the game plays
throughout; HT2_NATIVE=0 turns every native function off (A/B and bisecting).
Order: by CPU cost (HT2_PROFILE; the 40 hottest are 46% of all CPU on 2026-10-29: 0x5b4670,
0x5db5c0, 0x5af090, 0x5f1190, 0x5f1770, 0x5aad50, 0x5f1850, 0x5aabc0, 0x5ab130, 0x5f7f40, ...),
then by subsystem (the engine's renderer feeding Vulkan directly, physics, AI, the menus), so
whole call trees go native and the calls between them become plain C calls.
Rules for a native function:
- Same results bit for bit: x87 arithmetic in f80 (the host's 80-bit long double under the game's
  control word, as the translation does), floats rounded where the original stores them; the
  same memory written; eax (and edx, st(0)) returned as the original returns them; the stack
  popped by the callee's convention. Scratch registers (ecx, edx unless returned) and the dead
  stack below esp need not match.
- Registered as a hook (builds/ht2_gog13.py HOOKS, name n_<what>) in runtime/native_*.c; the
  translated original stays as the fallback.
- Proven before it counts: fncheck --only ADDR with many seeds (original in Unicorn vs native;
  scratch registers and the dead stack left out for native functions), lockstep on the race run
  (memory hashes leave out each thread's stack below its esp, which no code can read), the
  renderer A/B harness (presents identical: native code changes no pixel), and the profile.
Verification infrastructure first: (1) memory hashes without the dead stack; (2) fncheck's
native mode; (3) runtime/native.h (arguments, returns, x87 pushes); then the functions.
Done 2026-10-29: mem_hash leaves out [stack_lo, esp) of every thread (cpu_dead_stacks); fncheck
--native; runtime/native.h (NARG, nret, nret_st0, ncall/ncall_this/ncall_virt into game code);
tools/dev/native_check.sh ADDR... (fncheck --native per function, the lockstep race run, presents
with HT2_NATIVE=0 vs on). Batch 1 (native_math.c: vec_div 0x5aad50, vec_len 0x5aabc0, vec_set
0x41ce10, vec_dot 0x4e1080, list_at 0x4b9bb0): fncheck 0 FAIL each (200 seeds; vec_len first failed
on eax, which the original leaves = its argument: scratch registers that hold a value on purpose
must match), lockstep IDENTICAL, presents identical [verified: build PC]. Batch 2 (native_lists.c: the
object table walkers 0x5f1190, 0x5f16f0, 0x5f1770) and batch 3 (vec_zero 0x4042a0, plane_set
0x5b4d90, mat_vec 0x4cb300 - it stores a float into its own argument slot, live memory - and
mat_transpose 0x5abd60): fncheck 0 FAIL each except 0x5f1190 seed 63 of 64, where the random
callback argument is a heap address: Unicorn runs the data as code, the runtime refuses ("not
code"; the translation would too) - a random-input artefact, not a difference; lockstep IDENTICAL
and presents identical with batches 1-2 [verified: build PC, local fncheck]; batch 3 on the build PC: fncheck 0
FAIL each, lockstep IDENTICAL, presents identical (11 of 11).
Finding: the small helpers gain little alone (the translation is already tight); the gain is in
whole functions whose temporaries live on the stack, e.g. 0x5b4670 (the view-frustum test of a
bounding sphere, 517 instructions, 4.2% of the CPU): native, its 40-odd stack floats become host
variables and its helper calls direct. Hand-transcribing such functions means tracking every esp
offset through pushes - what the translator already does mechanically. So two tracks: (a) the
translator emits native-quality C for every function: stack slots whose address does not escape
promoted to host variables, calls to native helpers made direct, flags computed only where read
(fncheck and lockstep prove each step for all 12271 functions at once); (b) hand-written native
code for subsystems where rewriting adds something (the engine's renderer feeding Vulkan, then
physics, AI), function by function as above.

### 13. Release: the download (2026-10-29: "start on packaging"; native rewrite parked)
The maintainer judged the native rewrite (section 12) overkill: the game uses under half a core; track 1
stops with the fnstsw change. Next is a release, as TD6's and 1NSANE's are:
- The download holds no part of the game. Like the TD6 port (tools/release/linux.sh, launcher/,
  tools/install.py, the closest relative: same runtime family, FFmpeg) with 1NSANE's innoextract:
  an AppImage whose launcher, the first time, takes the player's GOG installer
  (setup_hard_truck_2_king_of_the_road_1.3_amd_rdna_fix_(52932).exe, unpacked by innoextract
  without running it) or an installed GOG folder, checks the files against the release's hashes
  (builds/ht2_gog13.manifest.sha256), copies them to the game folder,
  translates king.exe (bundled Python 3.14 + Capstone, tools/recomp.py), compiles it with the
  bundled Zig against the prebuilt runtime (lib/libruntime.a, SDL3, FFmpeg) and starts it; later
  runs start the game at once until a new download (another VERSION).
- Built with Zig 0.17.0 for glibc 2.31 (runs on Linux from 2020 on); third_party from the TD6 port
  and the 1NSANE port (zig, sdl3-rel, python-standalone, pack-venv, appimagetool, innoextract) and an
  FFmpeg 8.0.1 of our own: decoders indeo5, mp3float, mp3; demuxer mp3; parser mpegaudio; file
  protocol; swscale, swresample (the 12 MP3 tracks, the two Indeo 5 movies).
- Docs: README.md (getting it, what works, what does not: no network play), CREDITS.md and the
  licences the download carries (SDL3, FFmpeg LGPL with its source, Zig/LLVM, Capstone, Python,
  innoextract), BUILDING.md. A public mirror like 1NSANE's needs the maintainer's yes.
- Checks before it ships: a clean user folder set up from the GOG installer by the AppImage alone
  (--setup-from, no network), the --test runs and lockstep against that build, then a
  playthrough on the release build.
A Windows build: 2026-10-30 "let's make a windows version"; the name "Hard Truck 2: Recompiled" stays.

Results (2026-10-30) [verified]:
- tools/release/linux.sh builds Hard_Truck_2_Recompiled-0.1.0-alpha-x86_64.AppImage, 124 MB
  (Zig 410 MB and Python 53 MB unpacked are most of it). Run it in a git worktree
  (work/relwt, third_party/* symlinked from the main checkout, PY= the .venv python).
- A clean user folder set up by the AppImage alone (--setup-from the GOG installer,
  --no-launch, HT2_JOBS=6): 341 files checked, translated, compiled and linked in 2m32s. Its
  game folder is byte-identical to the usual one (diff -r).
- The race-start --test run (1800 frames, the translator check's keys) hashes identically every
  frame for: the gcc build linked with the download's FFmpeg (-frounding-math), the release
  build (Zig/clang, no -frounding-math) and the clean-setup build. So -frounding-math is dropped
  from the players' compile, as in TD6 (the game never changes the rounding mode: no fesetround
  in the runtime or translator). The gcc build passes lockstep, so the release build does too by
  equal hashes.
- Two differences that are not bugs: the system FFmpeg (7.x, with asm) and the download's
  (8.0.1, --disable-x86asm) decode the intro movie a shade apart (ICDecompress at 0x5c1193,
  frame 66), and the game folder's path is in the game's memory, so --hash runs only compare
  with the same FFmpeg and the same --game path.
- The launcher's first page, off-screen (SDL_VIDEO_DRIVER=offscreen, HT2_LAUNCHER_SHOT), finds
  the installer in the downloads folder by itself.
- The icon (assets/icon.png) is drawn lettering like TD6's: the game's own icon is GOG's file
  and can't ship.

The fnstsw change's translator check (build PC, 2026-10-30) [verified]: lockstep identical on all 1800
frames, also with HT2_SWCC_POISON=1. Plain fncheck listed 73 FAIL against the baseline's 28, because
the runtime turns the native functions on at start-up even without --native: they and their
callers differ in ecx/edx and below esp, as section 12 allows. With HT2_NATIVE=0: 12040 pass, 28
FAIL, exactly the baseline's functions. tools/dev/translator_check.sh now runs it that way.

Windows zip (2026-10-30) [verified under Wine (Proton 10) only]: tools/release/windows.sh after
linux.sh in the same checkout, 148 MB, cross-built with the Linux Zig; third_party/win is links to
the TD6 port's toolchain plus our own FFmpeg (same decoders). runtime/win came with the fork; added
localtime_r/timegm stand-ins, tz offset without tm_gmtoff, HOSTFN exported so dlsym(RTLD_DEFAULT) ->
GetProcAddress finds the API stand-ins, the test watchdog Linux-only. All 42 files compile with
-Wpointer-to-int-cast -Wint-to-pointer-cast -Wshift-count-overflow clean (long is 32 bits there).
- Under Wine with tools/dev/wine_lowfree.c: the race-start --test run hashes identically to the
  Linux release build on all 1800 frames (same relative --game and --user on both, since paths
  are in memory), and a frame dump (HT2_GPU_OFFSCREEN) draws correctly on the Radeon via Vulkan.
- The launcher's --setup-from under Wine: unpacks with innoextract.exe, checks the files,
  translates; the C matches Linux's exactly (diff of gen/). Compiling stops: Zig's cache locking
  (NtLockFile) fails under Wine, as in TD6. So the compile step, the launcher's window and the
  real window are UNCHECKED until run on real Windows.
- Both .exe were console programs (zig cc ignores -mwindows: subsystem 3, a console window beside
  the game; TD6's and 1NSANE's scripts have the same flag [guess: same result there, not checked]). Now --subsystem,windows
  -e mainCRTStartup (subsystem 2 verified); the launcher's tools share a windowless console from a
  helper (windowless_console; SDL's background processes lose exit codes). That helper is [guess]
  until run on real Windows.

### 15. Checks in tiers (2026-11-18)
The checking, not the game, made the farm jobs long: ~45 min each (12 in a week, the longest 55),
mostly the function check over ~12,500 functions against Unicorn and the 1800-frame lockstep, both
single-threaded and emulator-bound. The smallest test that answers (the project's testing rules):
- **Per change**: tools/dev/quick_check.sh ADDR,ADDR (run on the build PC:
  `tools/dev/quick_check.sh ADDRS`): the builds, the function
  check on just the functions the change touches (fncheck --only), lockstep over the boot, film and
  menus (600 frames). 143 s on the build PC (68 s of it the build) [verified 2026-11-18].
- **Full**: tools/dev/full_check.sh (from the laptop): every function in parallel shards (fncheck
  --shard K/N) beside the 1800-frame lockstep in one job on the build PC, then the frame dumps against
  work/baseline_t7. Before a merge, an install, a toolkit pin move, or at a milestone only. 723 s
  with 6 shards on the build PC's 8 shared threads, sync included (was 45-55 min) [verified 2026-11-18,
  job 20261118-172448: 12867 pass, no FAIL beyond the baseline, lockstep identical, dumps 16 + 6].
- One job on the build PC rather than shards across the farm: another farm PC (where shared jobs without --on can
  land) has neither the game files nor this project's Python with Capstone/Unicorn [verified
  2026-11-18: recomp.py stopped there on "No module named 'capstone'"].
- PORT_X87_PORTABLE (the maintainer's call, 2026-11-18, so results match across PCs): on by default since
  AntiStatic v0.2.46, with PORT_SSE_PORTABLE; HT2 moved to v0.2.46 on 2026-11-23 [verified, job
  20261123-105712]: lockstep identical (1800 frames); fncheck 12868 pass, nothing beyond the
  baseline (0x5a9410 passes now and left it); all 22 frame dumps exactly v0.2.38's; the race's
  memory hash differs from v0.2.38's from frame 952 (the maths' last bits). New baselines from that
  job in work/baseline_v0246 (full_check.sh compares against them; BASE= picks another);
  work/baseline_t7 keeps the pre-move ones.

### 16. AntiStatic v0.2.67, the smoke test and the first release (2026-12-21)
The maintainer resumed Hard Truck 2 on 2026-12-21 as the first game for a shared release packager (one tool
for every port's downloads, with privacy, licence and clean-machine checks).
- The move to v0.2.67 (from v0.2.46): king.exe links the C runtime in, so
  its own __CxxFrameHandler (0x61c50b) and _except_handler3 (0x623924) are named (CXX_FRAME_HANDLERS,
  SEH_HANDLERS); before, their 1,305 C++ and 20 SEH tables were skipped, and an exception caught
  there could have stopped the game [guess: no such stop was ever seen]. Reading them found three
  catch funclets (0x4630ac, 0x604091, 0x61f663). One ran on past its throw into a jump table
  ("unexpected instruction salc"): _CxxThrowException (0x61c84e) is now NORETURN_ADDRS.
- Ghidra comparison (a full Ghidra analysis of king.exe, 9,900 functions; ours 12,482):
  291 of Ghidra's are not our functions, 183 of those are labels inside ours, and of the other 108
  only 0x448270 is stored anywhere as a pointer: slot 0 of the class table at 0x64a950, a deleting
  destructor, now EXTRA_ENTRIES. The 107 left are called from nowhere we reach (the block at
  0x4e2099-0x4eaaa0, the C runtime's spare maths entries, import thunks) [verified: no 4-byte
  pointer to any of them in the file].
- Smoke (the toolkit's release checks run it against every new AntiStatic release): tests/smoke.sh builds, plays
  the drive scene off-screen (2600 frames) and fails on a timeout, a crash, the shared run checker's
  verdict (stuck turn, too few or frozen frame dumps), a missing frame hash or memory hashes other
  than tests/smoke.hash. HT2_TEST_HANG=N (--test only, runtime/port.c) stops the game thread at
  frame N; tests/prove-hang.sh shows the smoke failing on an early and a late freeze. The hashes hold
  only with the same game path and the same FFmpeg build (section 13), so a packaged build runs it
  with SMOKE_HASHES=0.
- v0.2.69 (2026-12-22): the packager's clean Ubuntu 20.04 test set the game up but it died at start
  ("undefined symbol: vkCmdEndRendering"): the runtime linked Vulkan 1.3 functions that an older
  loader lacks. The toolkit now fetches every Vulkan function by name, so -lvulkan left the Makefile,
  the launcher's Linux link and linux.sh's link stand-ins (Windows still names vulkan-1). [verified:
  the program's needed libraries no longer list libvulkan; full check as on v0.2.67 (fncheck 12876
  pass, nothing beyond the baseline; lockstep identical, 1800 frames; 22 dumps and the race hashes
  identical); smoke on a Radeon 880M and an RTX 5070 (validation on, no messages)]. The launcher's
  changed link line passed in the packager's trial the same day.
- v0.2.70 (2026-12-22): a caught C++ exception no longer loses the handlers outside it (before, a
  later exception could go round for ever, frozen with nothing in the log; the game has 136 functions
  with try blocks). Rebuild only. [verified: full check and both smokes exactly as on v0.2.69; no
  route here is known to throw, so the fix itself is covered by the toolkit's own test]
- Released: 0.1.0-alpha for Linux, 2026-12-24 (tag v0.1.0-alpha), all of the packager's checks passed, set up from
  GOG's and Steam's copies. What a first release needed, and what is still open after it (0.1.0-alpha, Linux only, went ahead of 1 and 3 by the
  maintainer's choice; its notes say the game hasn't been played through):
  1. A play test of the toolkit build (installed 2026-11-24, not yet played), with a real
     controller (never tried by the maintainer), on the laptop and the Deck.
  2. Known gaps: the instrument bar stays 4:3 in widescreen; the Windows build never ran on real
     Windows; no network play (out of scope); the native renderer is optional and not
     yet played by the maintainer. Original-game bugs other players fixed (KoTR_Modern_Patch: Greystone's
     1 s freeze at a sector boundary, side-collision locks, the info panel past gear 9, fuel lost
     when swapping trucks) and D2GI's known defects (rain direction, North Harbor bridge lighting,
     minimap) are unchecked here (behaviour only: their code isn't used).
  3. A scripted run covering several jobs: today's routes stop shortly after driving out of the yard
     (frame 2600). Needed: take a cargo order, drive it to another town, deliver and get paid, refuel,
     cross a sector boundary, save and load; and a second region. Not built. Plan (2026-12-22): a
     --test-only driver in the port that uses the game's own order and route code and steers through
     the normal controls, so the physics and rules stay the game's. What it can stand on:
     - [verified: the functions' own trace strings] loadOrder(player, town VrIndex, slot, ...) 0x443d20;
       playerCanUnload(player, town VrIndex) 0x443a90; dropOrders 0x445290.
     - [verified: read in those functions] a player's orders are a vector at +0x1c of its trailer
       (player +0x208) or else its truck (+0x204), 0x90 bytes each, the destination town at +0xc;
       the towns' table is at 0x68be20.
     - [guess: names only] 0x417dd0 traces a computer driver's route to its order's town; 0x445af0 is
       the game's cheat codes (money). Whether the route code accepts the human player is the first
       thing to try; if not, follow the road points (0x4060c0 builds the roads).
     - The game also has replays ("This version is incompatible with saved replay files"): whether one
       can drive the truck again, and not just show it, is unchecked.
     A run that takes the order through the functions above doesn't test the menus where a player
     takes it: those need their own keys in the route.
  4. README.md: the release's download section, what works and what doesn't, the name.
  5. The name. Done: "Hard Truck 2: Recompiled" stays (2026-12-23), now also the game's window title.
  6. The package. Done for Linux: the shared packager passes every gate (2026-12-22:
     privacy, licences, glibc 2.31, setup on a clean Ubuntu 20.04, the smoke on 24.04, a second
     launch, an old Vulkan loader). tools/release/ has its release.toml, build.sh and NOTES.md, and
     linux.sh is gone: the shared packager makes the Linux download. windows.sh ships
     sse_portable.h, which the players' compile needs since v0.2.46, and is for testing only until
     the packager makes the Windows zip.
  7. .recomp.json's version and status at the release.

### 17. Steam's copy, the Modern Patch option, and tests that drive (2026-12-24)
- **The triggers did nothing from the toolkit move (2026-11-24) until now.** The toolkit's joystick has the left stick on
  Y and the triggers together on Z; this port's layout (padgame.c, every kmjin.ini and profile made
  since) has the triggers on Y. port_pad_send swaps them back, so old profiles keep working.
  [verified: a scripted controller: RT to 64 km/h, LT to a stop; before, 0 km/h]
- **No check had ever driven.** The engine runs at the start and Space, its key, turns it off: every scene pressed it
  first and then sat at 0 km/h (section 10's "engine start, driving" too). Now: tests/smoke.sh drives with
  a controller, brakes and drives off again, and fails when the view hasn't changed; full_check.sh's
  lockstep drives with the keyboard from frame 1560 to 2100. [verified: IDENTICAL, 2100 frames]
  Baselines of the drive and race scenes from before this show the parked truck; the new ones are
  work/baseline_1224.
- **Steam's copy** (build 27061657): king.exe's code, data and resources are GOG's to the byte. Header
  fields differ (12 dwords), and a 4 KB .idata section adds one import, ht2ach.dll (achievements).
  tools/install.py steam_exe() takes that off; the result must have GOG's SHA-256. 329 of the
  release's 341 files are the same; kotr.avi and kotrDemo.avi are Cinepak instead of Indeo 5 (vfw.c takes
  both), and LOAD.RES, MESS.TXT, kmjin.ini and dxcfg.ini are Steam's own: accepted as they are, so
  a Steam update to them doesn't stop a set-up. Any other changed file is refused. The launcher
  looks in every library Steam's libraryfolders.vdf lists (--find prints what it finds). No
  achievements, no Workshop. [verified: tests/install_check.sh on both copies (whole, damaged,
  missing, changed); the drive's pictures identical to GOG's; the films within 3 levels of 255 on
  average] [guess: Windows paths, not run]
- **Set-up only deletes its own files.** The launcher copies the game into game.new, checks it, then puts it in game/'s
  place; a set-up that fails leaves the old game/ as it was, and a link is removed as a link, never what it leads
  to (a player's game/ may be a link to their own copy). [verified: tests/launcher_folders.sh, 14
  cases on throwaway copies; tests/launcher_folders.py does it with a made-up game, for Windows too, where it hasn't run
  yet]
- **Modern Patch** (two options, both off by default: modern_patch, the repairs, and modern_patch_driving;
  runtime/modernpatch.c): the nine code fixes of aleko2144's KoTR
  Modern Patch 1.05 (MIT), with no change to the translator: hooks at function entries that look at the
  caller, and operands and constants the translator lets the runtime move (MEM_OVERRIDES, CONSTS).
  Repairs: Greystone's pause, the cab's height, fitted parts and fuel on changing trucks, gears above 9,
  the dust's direction, the outside camera. Driving: semi-trailers, collisions, traffic on narrow
  roads. Nothing is allocated until one is turned on, so with both off the game's memory is as shipped.
  Its default for collision_coeff has no effect here (TRUCK.INI sets the key); its edited maps and
  vehicles are the game's files and aren't taken.
- Checks: tests/variants.sh runs one build's variants side by side (GOG, Steam, patch on, lockstep, both films, the
  launcher's compile); tests/route.sh tries a scripted route; tests/saves.sh takes a load, saves,
  and opens the save with the patch options off and on, both ways [verified: all four]. The options page's new rows move the
  game's allocations, so tests/smoke.hash was recorded again.

## Handoff (2026-10-26)
State: playable headless and in a window: menus, loading, driving, keyboard and controller.
Installed with make install (applications menu "Hard Truck 2: King of the Road",
the per-user opt folder). GitHub repository AntAir267/hardtruck2-native (branch master), made 2026-10-26 (public since 2026-11-06) at
the maintainer's request.
Music: dshow.c (DirectShow filter graph: RenderFile decodes the MP3 whole with FFmpeg, played as
a runtime voice; Run/Stop/GetState, EC_COMPLETE for the next track, IBasicAudio volume); the
game plays music in the world only. Movies: getaviinfo.c (IGetAVIInfo natively, after
work/decomp/avi/SPEC.md) + vfw.c (Indeo 5 by FFmpeg behind ICOpen/ICSendMessage/ICDecompress,
24-bit output as the game asks); the intro movie plays with its sound; Start (Escape) skips it.
The BSTR helper 0x5c1090 relies on MultiByteToWideChar writing what fits before failing.
Missing: a test with a real controller; the instrument bar stays 4:3 (black at its sides in widescreen).
Tests: build/ht2 --test --user work/testuser (fresh folder: TRUCK.INI and kmjin.ini are made);
HT2_PAD="frame:BUTTON*hold,frame:AXIS=value*hold" (no PLUG: connected from start-up), HT2_KEYS,
HT2_GPU_OFFSCREEN=1 HT2_DUMP_FRAMES=<dir> HT2_DUMP_EVERY=<n> [HT2_DUMP_FROM=<frame>]. Main menu:
A A starts a new game (driving from about frame 1400 at the virtual 60 fps). Ghidra snapshots in
work/rea (king.exe, GetAVIInfo.dll). Lockstep: tools/lockstep.py --seed <folder with TRUCK.INI>.

## Progress

- 2026-10-26: project made, installer unpacked, translator and runtime forked from the TD6 port.
  Headless --test runs go: MFC start-up, TRUCK.INI and kmjin.ini, LOAD.RES, DirectPlay, the
  player profile, DirectDraw/Direct3D 7 at 640x480x16, menu fonts, the loading screen's overlay.
- 2026-10-26 (night): native resolution and Hor+ widescreen by default.
- 2026-10-27: fog checked: the game uses vertex fog (linear, start ~13.4, end 60 eye units, colour ffffe6; not from TRUCK.INI [RENDER] fog=, which changed nothing) and the port draws it (fog distances scaled by 0.1 for a test fogged the scene white) [verified: runs 107-108]. So remaining pop-in in the distance is the game's own draw distance ending before its fog is full; TD6's answer (vk_fog_end: fog full at the draw distance, drawdist.c) is not in this port yet [roadmap: draw distance / fog-at-edge option]. Off-screen real-time runs get no input focus: DirectInput driving keys/pad do nothing there (menus work); drive in --test. The maintainer's profile has [EFFECTS] control=0 (keyboard only): made before a pad was connected, so the pad does not drive until chosen on CONTROLLERS (padgame.c only sets it for new profiles). The build PC set up for this project 2026-10-27 (venv, SDL3, game files).
- 2026-10-27: widescreen with the render thread showed the 4:3 view in the middle and other frames at the sides (a screenshot, flicker): vk.c read ws_world_aspect live, but the game sets two widened cameras per frame (world, cockpit), so a frame behind the world's draws failed proj_widened. Now carried in CtxSnap (vkr.ws_world_aspect). HT2_RENDER_THREAD=1 with --test reproduces such bugs; thread on/off presents pixel-identical after the fix. Rule: anything vk.c reads from the game side goes through the snapshot.
- 2026-10-27: the maintainer's first real full-screen run: the host window kept the first frame window's 100x200 (hidden/shown on Wayland lost the full screen; now handed over before hiding), the mouse in window points not game pixels (now mapped through the picture's place), side culling (pyramid hooks). HT2_DUMP_PRESENT works in a window (swapchain read back).
- 2026-10-26 (night, later): MORE OPTIONS page in the GRAPHICS screen (menu.c); RB = Tab in menus; Escape/B leaves a sub-screen. Lockstep identical on an 1800-frame race run (reference build runs hooks; --test threads take turns).
- 2026-10-26 (evening): music (DirectShow) and movies (IGetAVIInfo + Indeo 5).
- 2026-10-26 (later): menus on Vulkan (8-bit palettes); the keyboard reaches the game (the
  window layer lost its main window when the first frame window was destroyed); loading screen
  and driving; the test clock fix; controllers; make install.

### 14. Moving onto AntiStatic (2026-11-12 to 2026-11-18)
(Done on a local branch while the toolkit was private; merged into master once it went public on
2026-11-18, pinned to its public v0.2.38. The notes below are the move as it happened.)
2026-11-12: move every relevant game fully onto the AntiStatic toolkit; for Hard Truck 2
(public repo, private toolkit) "move privately, publish later". Worktree work/as, branch
`antistatic` (push guarded: its pushRemote is a dead remote). Toolkit pinned at v0.2.0 in
third_party/antistatic; runtime/ keeps port.h, port.c (hooks), and the game's own files (game,
menu, widescreen, padgame, dplay, dshow, vfw, getaviinfo, inifile, native_*); the translator and
the rest of the runtime are deleted. Baselines of master from before the move recorded on the build PC with
tools/dev/baseline.sh (lavapipe): work/baseline_t7 (race.hash; menus/yard/drive through both
renderers: hashes and presents, sums.txt), and master's translation in work/baseline_gen.
State: builds; stops at start-up on toolkit gaps. The list sent to the toolkit's maintainers is
work/antistatic-gaps.md (13 items: SetCooperativeLevel, 8-bit modes, window hand-over, the
widescreen flicker, 14 imports, INI listing, music streams, the native renderer's draw hook,
three --test clock behaviours). runtime/tk_gaps.c and the Makefile's --allow-multiple-definition
are temporary stand-ins until a fixed toolkit tag. Expected differences in the comparison: 12479
functions found (ours 12271), ARENA_END, CPUID/RDTSC, the hash file's draw-hash column.
Progress 2026-11-13 [verified, build PC, lavapipe, job 20261113-004013]: on v0.2.3 (no stand-ins left)
lockstep is identical on all 1800 frames of the race-start run; Windows call counts match master's
on all 1800 frames on v0.2.2 (v0.2.3 adds 24 calls in frame 1: TITLEBMP now loads as Windows
does). fncheck: 12867 pass, 63 FAIL; the 11 not in tests/fncheck_baseline.txt are checker effects
(10: the x87 control word's bit 6, read back as hardware keeps it, 7f vs Unicorn's 3f; 0x61f2a4:
the CRT fprem loop, the translated side giving master's values, the Unicorn side ending
differently). Frame dumps: the menus are pixel-identical to master through both renderers; the
yard and drive scenes show the same game state but the 3D view at 4:3, because the toolkit's d3d.c
doesn't widen the projection (gap 18, sent). Waiting for a tag with it; then the dumps again, and
the baseline list (tests/fncheck_baseline.txt) rewritten for the new translator (12479 functions).
Progress 2026-11-13, v0.2.7 [verified, build PC, lavapipe]: lockstep identical (1800 frames); fncheck
unchanged (12867 pass, the same 11 checker effects); all 8 menu dumps pixel-identical to master;
widescreen right. Left: the 3D scenes' picture differs from master's renderer (edges slightly
everywhere, a darker sky toward the horizon, the instrument bar 2-3 levels brighter; same scene
and game state): gap 20, sent to the toolkit's maintainers with probes and frame paths. Next: a tag with
it, the dumps again, then tests/fncheck_baseline.txt rewritten for the toolkit's translator, then
a play test; the public repo switches over only once the toolkit is public.
Progress 2026-11-13, v0.2.8 / v0.2.9 [verified, build PC, lavapipe, jobs 20261113-082515 and -091546]:
gap 20 was two option defaults (fog off, resolution original in the toolkit); v0.2.8 turns fog on
by default and port.h sets PORT_DEFAULT_RESOLUTION "native". Lockstep identical (1800 frames); 16 of
the 22 baseline frames pixel-identical to master through both renderers, the other 6 differ in one
spot around a distant object (at most 19 pixels, at most 3 levels of 255: the renderer's float
rounding); v0.2.9 gives exactly v0.2.8's frames. tests/fncheck_baseline.txt rewritten for the
toolkit's translator (12867 pass, 26 functions, two new kinds: cw and fprem). The move is done
but for a play test; the public repo switches over once the toolkit is public.
2026-11-18: AntiStatic is public (github.com/AntAir267/AntiStatic-Recomp-Toolkit); the submodule
points there at v0.2.38 (same code as the private v0.2.38). On v0.2.38 the race-start run's Windows
call counts are v0.2.3's on all 1800 frames. The branch was squash-merged into master; the release
scripts build from the toolkit (its translator into the bundle's tools/, its headers into
include/, its runtime into lib/libruntime.a); runtime/win is the toolkit's (the port keeps ht2.rc
and ht2.manifest); .recomp.json's toolchain is "AntiStatic".
[verified 2026-11-18, build PC, lavapipe, job 20261118-103517] On v0.2.38: lockstep identical (1800
frames), fncheck with no failures beyond tests/fncheck_baseline.txt, frame dumps exactly v0.2.9's
(16 of 22 pixel-identical to the pre-move master, the other 6 within 3 levels in one spot). The
AppImage built from this master set up a clean copy from the GOG installer (3m44s) and its race
start made the same calls as the development build on all 1800 frames.

