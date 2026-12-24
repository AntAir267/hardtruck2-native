"""Per-build knowledge for Hard Truck 2: King of the Road 1.3 (GOG, "1.3 AMD RDNA fix" installer
52932; king.exe 2,908,160 bytes, linked 2002-03-19).

Addresses only: no code or data from the game lives in this repository.
"""
NAME = 'ht2-gog-1.3'
SHA256 = '4412a5f695dd016c9f92185b7d2d0be8ad3be787bfe2d77908f5b4d171eedd86'

# Functions reached only in ways discovery cannot see (found at run time, added here).
# 0x448270: slot 0 of the class table at 0x64a950 (.rdata, referenced 4 times; its slots 1-3,
# 0x61d81a 0x448250 0x462a80, were translated), a scalar deleting destructor (mov esi, ecx; call the
# destructor 0x448240). Found comparing with a full Ghidra analysis of king.exe
# (2026-12-21): its other 107 functions not translated are stored nowhere as pointers. [verified]
EXTRA_ENTRIES = [0x448270]

# Addresses that look like code pointers but are not function entries.
NOT_ENTRIES = []

# Jump tables discovery cannot bound: jmp address -> (table address, entries)
JUMP_TABLES = {
    # bounds discovery cannot see [verified: disassembly, 2026-10-26]
    0x4e3d2a: (0x4e3e6b, 12),   # cmp [ebp-0x20], 0xb
    0x4eed8b: (0x4eee84, 7),    # cmp edx, 6 (flags kept across x87 code)
    0x5243da: (0x524a18, 4),    # cmp eax, edx with edx = 3
    0x552d0d: (0x553d6c, 4),    # cmp edx, 3 (the index reloaded from [esp+0x28])
    0x5954cc: (0x59557c, 6),    # cmp eax, edi with edi = 5
    # CRT memcpy (0x61c980) and its second copy (0x61f900): byte tails with negative indexes,
    # read from their true starts (sub ecx, 4 / jb: -4..-1; neg ecx: -7..0), as in the TD6 port
    0x61c9d4: (0x61cac8, 4),
    0x61cb42: (0x61cbf4, 8),
    0x61f954: (0x61fa48, 4),
    0x61fac2: (0x61fb74, 8),
}

# Jumps into the middle of another function (exception handling, longjmp).
NONLOCAL_JUMPS = []

# Imports that never return.
NORETURN_IMPORTS = ['ExitProcess', 'ExitThread', 'TerminateProcess']

# The statically linked C runtime's own exception handlers, so their tables are read (AntiStatic
# v0.2.67, FIXES.md 2026-12-21: 1,305 C++ and 20 SEH tables). [verified: disassembly of king.exe 1.3:
# 0x61c50b saves the FuncInfo from eax as __CxxFrameHandler does; 0x623924 tests the record's
# unwinding flags (6) first, as _except_handler3 does]
CXX_FRAME_HANDLERS = [0x61c50b]
SEH_HANDLERS = [0x623924]

# The program's own functions that never return. [verified: disassembly] 0x61c84e is the static
# C runtime's _CxxThrowException (copies the 8-dword exception record template at 0x6536d8 and calls
# RaiseException). Without it, the catch funclet 0x4630ac (found once the tables above are read) ran
# on past its throw at 0x463236 into the jump table at 0x46324c ("unexpected instruction salc").
NORETURN_ADDRS = [0x61c84e]

TABLES = []
# Functions the runtime may hook (as in the 1NSANE and TD6 ports): hook_<name>, run at entry.
HOOKS = {
    # an image of a cluster being made ready (ECX = the image record): game.c loads the pixels of
    # on-demand 16/32-bit images that are drawn as surfaces, which the game would copy from NULL
    0x5b9ec0: 'image_ready',
    # the player's profile opened at start-up (0x5275c0: a new one sets [EFFECTS] control = 0,
    # keyboard only): padgame.c makes a new profile's device the controller when one is connected
    0x5275c0: 'profile_open',
    # the GRAPHICS screen (menu.c: the port's options as its second page): constructor, OnCommand
    # (this = screen+0x40) and draw (this = screen+0x40)
    0x515460: 'graphics_ctor',
    0x515ac0: 'graphics_command',
    0x5162e0: 'graphics_draw',
    # a screen's input (menu.c: an Escape nothing takes closes a main-menu sub-screen)
    0x5d8260: 'screen_input',
    # the render object giving its [RENDER] view pyramid to the camera (0x5df9a0) and to the world
    # (0x4e04c0): widescreen.c widens the horizontal one as the projection is widened
    0x5df9a0: 'camera_pyramid',
    0x4e04c0: 'world_pyramid',
    # native functions (runtime/native_*.c, DESIGN.md section 12): the whole call, as the original
    0x5aad50: 'n_vec_div',
    0x5aabc0: 'n_vec_len',
    0x41ce10: 'n_vec_set',
    0x4e1080: 'n_vec_dot',
    0x4b9bb0: 'n_list_at',
    0x5f1190: 'n_table_each',
    0x5f16f0: 'n_bucket_each2',
    0x5f1770: 'n_bucket_each4',
    0x4042a0: 'n_vec_zero',
    0x5b4d90: 'n_plane_set',
    0x4cb300: 'n_mat_vec',
    0x5abd60: 'n_mat_transpose',
    # the optional fixes of KoTR Modern Patch (runtime/modernpatch.c says what each does)
    0x60bd70: 'mp_terrain_sort',
    0x60cb20: 'mp_marine_sort',
    0x60ebd0: 'mp_put_marine',
    0x6129d0: 'mp_put_terrain',
    0x60efb0: 'mp_put_other1',
    0x612cb0: 'mp_put_other2',
    0x51f7e0: 'mp_set_upgrades',
    0x61c369: 'mp_gear_text',       # (the C runtime's sprintf)
    0x4bb0a0: 'mp_dust',
    0x599720: 'mp_ext_camera',
    0x4cfc30: 'mp_ai_look',
    0x4fa3a0: 'mp_hitch_push',
    0x558630: 'mp_road_train',
}
CONSTS = {
    'mp_unhitch': dict(value=1, insns=[0x559fb2]),
}
# doubles those fixes read from elsewhere while they are on
MEM_OVERRIDES = {
    'mp_cabin': (0x53171c, 0x64a658),
    'mp_repulse': (0x57f666, 0x64a830),
    'mp_ai_dist': ([0x4d4d8d, 0x4d516c], 0x64a718),
    'mp_ai_step': (0x4d5162, 0x64c0b0),
    'mp_ai_see': (0x4cee76, 0x64ba70),
}
INLINE = {}
# Game data the runtime reads: emitted as GAME_<NAME> in gen/image.h.
DATA = {}
