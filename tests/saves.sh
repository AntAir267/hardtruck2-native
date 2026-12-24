#!/usr/bin/env bash
# tests/saves.sh: saves across the Modern Patch options. Two games take a load and save (Escape, Enter, Enter),
# one with both options off and one with both on; then each save is loaded with them off and on (four
# runs at once) and driven on. Uses the program that is there (build/ht2). Pictures in work/saves; exit 0 when
# every run ends well, both saves were written, and each load shows the load's clock and then drives off.
cd "$(dirname "$0")/.."; o=work/saves; rm -rf $o; mkdir -p $o
P="--option modern_patch=on --option modern_patch_driving=on"; M=200:ESCAPE*4,300:RETURN*4,400:RETURN*4
S=$M,1700:UP*60,1800:NUMPADPLUS*6,1850:ESCAPE*5,1900:RETURN*5,1960:RETURN*5
tests/route.sh $o/save_off 2150 2100 "$S" "" "" & tests/route.sh $o/save_on 2150 2100 "$S" "" "$P" & wait
L=$M,1700:ESCAPE*5,1750:DOWN*4,1790:RETURN*5,1840:RIGHT*4,1870:RETURN*5,2350:UP*500; bad=0   # (Right picks the save)
for s in off on; do
    [ "$(stat -c %s $o/save_$s/user/DRIVER.pl1)" -gt 100000 ] || { echo "FAIL: no save written with the options $s"; bad=1; }
    mkdir -p $o/seed_$s; cp $o/save_$s/user/DRIVER.pl1 $o/seed_$s/
    SEED=$o/seed_$s tests/route.sh $o/${s}_to_off 2900 1690,1840,2330,2890 "$L" "" "" &
    SEED=$o/seed_$s tests/route.sh $o/${s}_to_on 2900 1690,1840,2330,2890 "$L" "" "$P" &
done; wait
python3 -I - $o <<'PY' || bad=1
import sys
o = sys.argv[1]; bad = 0
def pic(k, n): return open(f'{o}/{k}/present_{n}.ppm', 'rb').read()[-1280 * 720 * 3:]
def diff(a, b, x0, x1, y0, y1):
    px = [3 * (1280 * y + x) + c for y in range(y0, y1, 3) for x in range(x0, x1, 3) for c in range(3)]
    return sum(abs(a[i] - b[i]) for i in px) // len(px)
for k in ('off_to_off', 'off_to_on', 'on_to_off', 'on_to_on'):
    try:
        clock = diff(pic(k, '01690'), pic(k, '02330'), 300, 490, 15, 65)      # 00:00 before, the load's time after
        drove = diff(pic(k, '02330'), pic(k, '02890'), 200, 640, 100, 400)
    except OSError as e:
        print('FAIL', k, e); bad = 1; continue
    ok = clock >= 3 and drove >= 15; bad |= not ok
    print('ok  ' if ok else 'FAIL', k, 'clock changed by', clock, 'view by', drove)
sys.exit(bad)
PY
[ $bad = 0 ] && echo "saves: PASS" || { echo "saves: FAIL"; exit 1; }
