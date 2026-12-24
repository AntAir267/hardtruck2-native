/* The fixes of KoTR Modern Patch 1.05 as two options in MORE OPTIONS, both off by default: Patch repairs
   (modern_patch: things that were broken) and Patch driving (modern_patch_driving: how trucks,
   trailers and traffic behave). With both off every hook here returns at once and the game runs as
   shipped.

   KoTR Modern Patch is by aleko2144, with the queue sorting and cabin camera fixes by Silent
   (CookiePLMonster): https://github.com/aleko2144/KoTR_Modern_Patch (commit 52cb0451). What each fix changes
   and its values come from there; it is written anew here for the translated game (hooks at
   function entries, told apart by the caller's return address, and operands and constants the
   translator lets the runtime change: builds/ht2_gog13.py). Its licence:

   MIT License. Copyright (c) 2026 aleko2144

   Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
   associated documentation files (the "Software"), to deal in the Software without restriction,
   including without limitation the rights to use, copy, modify, merge, publish, distribute,
   sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
   furnished to do so, subject to the following conditions:

   The above copyright notice and this permission notice shall be included in all copies or
   substantial portions of the Software.

   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
   NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
   NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
   DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT
   OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

   Not taken: its default for TRUCK.INI's collision_coeff (the shipped TRUCK.INI sets the key, so
   the default is never used), and its edited game files (maps, vehicles): those are the game's. */
#include <string.h>
#include <strings.h>
#include "runtime.h"
#include "options.h"
#include "funcs.h"

static int on, driving;            /* the repairs; the driving */

/* the first time each fix does something, for the log */
#define SEEN(what) do { static int seen; if (!seen) { seen = 1; LOG(LOG_ALWAYS, "modern patch: %s", what); } } while (0)
#define CALLER(c) R32((c)->esp)

/* ---- repairs ---- */

/* QueueSortingFix (Silent): entering Greystone froze for a second. The terrain's and the sea's nodes
   are sorted again by distance: each is taken out of the queue's sorted list (+0) and put into its
   incoming one (+4). The loop went on into the incoming list and so round and round until its
   one-second limit. Now the lists are merged first and the loop ends with the sorted one. */
static uint32_t merge_queue(CPU *c, uint32_t q)
{
    uint32_t ecx = c->ecx;
    c->ecx = q;
    uint32_t r = guest_call(c, 0x60ea70, 0);
    c->ecx = ecx;
    return r;
}
static int terrain_sort(CPU *c)
{
    if (on) { SEEN("terrain queue"); merge_queue(c, R32(c->ecx + 0x24)); }
    return 0;
}
static int marine_sort(CPU *c)
{
    if (on) { SEEN("sea queue"); merge_queue(c, R32(c->ecx + 0x20)); }
    return 0;
}
/* a node put into the incoming list (this = queue, node, distance). The two sorts hold the next node to do in
   EDI, which this function keeps for them. The nodes are linked through +4 (next) and +8 (previous),
   which point at the other node's +4; the list's head's previous is its last. */
static int queue_put(CPU *c, void (*orig)(CPU *), uint32_t sort_ret)
{
    if (!on) return 0;
    uint32_t q = c->ecx, node = ARG(0);
    if (CALLER(c) == sort_ret) {
        uint32_t head = R32(q), next = 0;
        if (head && R32(head + 8) != node + 4)
            next = R32(node + 4);
        c->edi = next ? next - 4 : 0;
    }
    orig(c);
    W32(q + 8, R32(q + 8) - 2);          /* the count of changes, which it had counted twice */
    return 1;
}
static int put_marine(CPU *c) { return queue_put(c, F_0060ebd0_orig, 0x60cbb6); }
static int put_terrain(CPU *c) { return queue_put(c, F_006129d0_orig, 0x60bf60); }
static int put_other1(CPU *c) { return queue_put(c, F_0060efb0_orig, 0); }
static int put_other2(CPU *c) { return queue_put(c, F_00612cb0_orig, 0); }

/* TechSystemFix: buying, loading and changing drivers fitted the vehicle's upgrades again, which left
   an extra fuel tank half empty and could hide fitted parts. */
static int set_upgrades(CPU *c)
{
    if (!on || CALLER(c) != 0x56ee84) return 0;
    SEEN("upgrades kept");
    c->ret = R32(c->esp);
    c->esp += 4;
    return 1;
}

/* InfoPanelFix: the panel's gear is one character ('0' + gear), so gears 10 to 14 showed as signs */
static int gear_text(CPU *c)
{
    if (!on || CALLER(c) != 0x56989a) return 0;
    int gear = (int)ARG(2) - '0';
    if (gear < 10 || gear > 14) return 0;
    SEEN("gear above 9");
    uint32_t buf = ARG(0);
    W32(c->esp + 12, '1');
    F_0061c369_orig(c);
    W8(buf + c->eax, (uint8_t)('0' + gear - 10));
    W8(buf + c->eax + 1, 0);
    c->eax++;
    return 1;
}

/* DustParticlesFix: the dust under the wheels flies with the vehicle, not off to a side (particle,
   direction, amount, 1); ESI is the vehicle, +0x5460 its physics, +0x40 there its velocity */
static int dust(CPU *c)
{
    if (!on || CALLER(c) != 0x55151e) return 0;
    SEEN("dust");
    uint32_t v = R32(c->esi + 0x5460), dir = ARG(1);
    WF32(dir, RF32(v + 0x44));
    WF32(dir + 4, -RF32(v + 0x40));
    WF32(dir + 8, RF32(v + 0x48));
    return 0;
}

/* ExtCameraFix: the outside camera follows closely instead of flying off (this, matrix, double) */
static int ext_camera(CPU *c)
{
    if (!on || CALLER(c) != 0x535f01) return 0;
    SEEN("outside camera");
    WF64(c->esp + 8, 1.0 - 0.35);
    return 0;
}

/* ---- driving ---- */

/* the numbers the game reads elsewhere while an option is on (made then: with both off the game's own
   memory is laid out as always) */
static uint32_t nums;
enum { N_CABIN = 0, N_REPULSE = 8, N_AI_DIST = 16, N_AI_STEP = 24, N_AI_SEE = 32, N_SIZE = 40 };

/* AICarFix: on a two-lane road the traffic looked for obstacles so far ahead and so wide that it braked for
   the cars coming the other way. The look-ahead is set for each driver before its loop: short on a
   road under 10 m. */
static int ai_look(CPU *c)
{
    if (!driving || CALLER(c) != 0x4d4ea7) return 0;
    uint32_t player = ARG(0);
    F_004cfc30_orig(c);
    if (!(c->eax & 0xff)) return 1;
    uint32_t esp = c->esp, pos = esp - 0x100, road = esp - 0x80, args[9];
    c->esp = esp - 0x140;
    guest_call(c, 0x437600, 2, pos, player);                 /* the driver's place on the roads */
    for (int i = 0; i < 8; i++) args[i] = R32(pos + 4 * (uint32_t)i);
    args[8] = road;
    guest_callv(c, 0x438e50, 9, args);                      /* that road's measures */
    c->esp = esp;
    int narrow = RF64(road + 8) < 10.0;
    if (narrow) SEEN("narrow road");
    WF64(nums + N_AI_DIST, narrow ? 25.0 : 150.0);
    WF64(nums + N_AI_STEP, narrow ? 5.0 : 30.0);
    return 1;
}

/* STrailersPhysFix: a semi-trailer slides out less and steers better. The pushes at the hitch (this,
   force, place) are scaled, the player's truck drives a road train with the arcade steering in the
   simulator too, at less help, and a bad road no longer unhitches the trailer. */
#define PLAYER_VEHICLE 0x6f5870u
#define STEERING_HELP 0x67337cu
static int hitch_push(CPU *c)
{
    if (!driving) return 0;
    uint32_t from = CALLER(c), f = ARG(0);
    float k = from == 0x55a784 ? 0.8f : from == 0x55a79f ? 4.5f : 1.0f;
    if (k == 1.0f) return 0;
    SEEN("trailer hitch");
    for (uint32_t i = 0; i < 12; i += 4)
        WF32(f + i, RF32(f + i) * k);
    return 0;
}
static int road_train(CPU *c)
{
    if (!driving || CALLER(c) != 0x55d0a1 || c->ecx != R32(PLAYER_VEHICLE)) return 0;
    uint32_t sim = R32(c->ecx + 0x5460) + 0x2768;           /* the physics' "simulator" flag */
    if (!R32(sim)) return 0;
    SEEN("road train in the simulator");
    float help = RF32(STEERING_HELP);
    W32(sim, 0);
    WF32(STEERING_HELP, 1.7f);
    F_00558630_orig(c);
    WF32(STEERING_HELP, help);
    W32(sim, 1);
    return 1;
}

/* ---- the option ---- */

/* constants only these fixes' places read; the game's own values back when it is off */
#define DUST_LIFE 0x64b1b0u     /* float 3.0 s */
#define CAMERA_TURN 0x64fae0u   /* double 1.0472 */
void modernpatch_options(void)
{
    static double turn;
    static float life;
    int fix = !strcasecmp(option_str("modern_patch", "off"), "on");
    int drive = !strcasecmp(option_str("modern_patch_driving", "off"), "on");
    if (fix == on && drive == driving) return;
    on = fix;
    driving = drive;
    LOG(LOG_ALWAYS, "modern patch: repairs %s, driving %s", on ? "on" : "off", driving ? "on" : "off");
    if (!nums) {
        nums = galloc(N_SIZE);
        WF64(nums + N_CABIN, 1e30);       /* CabinCamFix (Silent): the cab was lowered twice; never the second time */
        WF64(nums + N_REPULSE, 1.0);      /* CollisionsFix: things that touch part properly (was 0.2) */
        WF64(nums + N_AI_DIST, 150.0);
        WF64(nums + N_AI_STEP, 30.0);
        WF64(nums + N_AI_SEE, 150.0);     /* (was 80) */
        turn = RF64(CAMERA_TURN);
        life = RF32(DUST_LIFE);
    }
    rm_mp_cabin = on ? nums + N_CABIN : 0x64a658u;
    rm_mp_repulse = driving ? nums + N_REPULSE : 0x64a830u;
    rm_mp_ai_dist = driving ? nums + N_AI_DIST : 0x64a718u;
    rm_mp_ai_step = driving ? nums + N_AI_STEP : 0x64c0b0u;
    rm_mp_ai_see = driving ? nums + N_AI_SEE : 0x64ba70u;
    rc_mp_unhitch = driving ? 0 : 1;
    WF64(CAMERA_TURN, on ? 0.70 : turn);
    WF32(DUST_LIFE, on ? 0.35f : life);
}

void modernpatch_init(void)
{
    hook_mp_terrain_sort = terrain_sort;
    hook_mp_marine_sort = marine_sort;
    hook_mp_put_marine = put_marine;
    hook_mp_put_terrain = put_terrain;
    hook_mp_put_other1 = put_other1;
    hook_mp_put_other2 = put_other2;
    hook_mp_set_upgrades = set_upgrades;
    hook_mp_gear_text = gear_text;
    hook_mp_dust = dust;
    hook_mp_ext_camera = ext_camera;
    hook_mp_ai_look = ai_look;
    hook_mp_hitch_push = hitch_push;
    hook_mp_road_train = road_train;
    modernpatch_options();
}
