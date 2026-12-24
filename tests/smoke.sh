#!/usr/bin/env bash
# tests/smoke.sh: the smoke route (.t7-needs "smoke": the farm runs it against every new AntiStatic release).
# Builds build/ht2 with the toolkit in third_party/antistatic, then plays off-screen with a scripted controller: boot,
# intro film, menus, the yard, out onto the road with the right trigger, steering, braking with the left
# one, off again (2600 frames; the engine is running at the start, and its key turns it off).
# Exit 0 only when all of it holds:
#   - the run ended by itself in time (a frozen game is stopped at SMOKE_LIMIT seconds: a FAIL), and the
#     farm's run-check finds no crash or stuck report in its output and log, with at least 8 frame dumps,
#     different pictures among them and the newest one fresh at the end;
#   - every frame was hashed (2600 lines);
#   - the truck drove off (its triggers once did nothing for a month, and no check had ever driven);
#   - it is the game we know: the memory hashes match tests/smoke.hash, frame for frame (SMOKE_RECORD=1
#     writes that file instead).
# A cross-check's scratch copy holds only committed files: the game, gen/ and the Python come from this
# PC's main checkout. SMOKE_BUILD=0: run the program that is there.
# A packaged build (the release packager's clean-machine test): SMOKE_BIN=<user folder>/bin/ht2 SMOKE_BUILD=0
# SMOKE_HASHES=0 GAME=<user folder>/game. The hashes hold only for the same --game path and the same FFmpeg
# build (the game's memory holds both: DESIGN.md 13), so a packaged run is judged without them.
# SMOKE_OUT: another folder than work/smoke (several at once); SMOKE_OPTIONS="--option KEY=VALUE ...": more settings.
# Proving it: HT2_TEST_HANG=N stops the game thread at frame N (runtime/port.c); tests/prove-hang.sh.
set -uo pipefail
cd "$(dirname "$0")/.."
main=$HOME/DevWork/hardtruck2-native
G=${GAME:-$HOME/.local/share/hardtruck2-native/game}
fail() { echo "smoke: FAIL: $*"; exit 1; }
BIN=${SMOKE_BIN:-build/ht2}
[ -e "$G/king.exe" ] || fail "no game at $G"
for l in .venv third_party/sdl3; do
    [ -e "$l" ] || [ ! -e "$main/$l" ] || ln -s "$main/$l" "$l"
done
check=$HOME/DevWork/Games/tools/run-check
[ -x "$check" ] || fail "no $check on this PC, so a freeze can't be ruled out"
mkdir -p work
if [ "${SMOKE_BUILD:-1}" = 1 ]; then
    make JOBS="${T7_JOBS:-8}" GAME="$G" build/ht2 > work/smoke-build.log 2>&1 ||
        { tail -5 work/smoke-build.log; fail "the build (work/smoke-build.log)"; }
fi
out=${SMOKE_OUT:-work/smoke}; rm -rf "$out"; mkdir -p "$out/user" "$out/dumps"
frames=2600
HT2_WIDESCREEN=1 HT2_GPU_OFFSCREEN=1 HT2_GPU_OFFSCREEN_SIZE=1280x720 HT2_DUMP_PRESENT=1 \
HT2_DUMP_FRAMES="$out/dumps" HT2_DUMP_LIST=500,700,900,1100,1300,1500,1690,1900,2090,2300,2500,2590 \
HT2_PAD="200:START*4,300:A*4,400:A*4,1700:RT=32767*380,1900:LX=9000*60,2100:LT=32767*160,2300:RT=32767*290" \
    timeout -k 5 "${SMOKE_LIMIT:-300}" "$BIN" --game "$G" --test --user "$out/user" --option renderer=original ${SMOKE_OPTIONS:-} \
    --frames $frames --logfile "$out/run.log" --hash "$out/hash.txt" > "$out/run.out" 2>&1
rc=$?
echo "run ended $(date +%s)" >> "$out/run.out"          # (so --fresh has the end of the run to compare with)
last=$(tail -1 "$out/hash.txt" 2>/dev/null | cut -d' ' -f1)
case $rc in 0) ;; 124|137) fail "frozen or far too slow: stopped after ${SMOKE_LIMIT:-300} s, last hash at frame ${last:-none}" ;;
*) fail "the game ended with $rc, last hash at frame ${last:-none} ($out/run.out)" ;; esac
cat "$out/run.log" "$out/run.out" > "$out/checked.txt"
"$check" "$out/checked.txt" --dumps "$out/dumps" --min-dumps 8 --fresh 30 > "$out/check.txt" 2>&1 ||
    { cat "$out/check.txt"; fail "run-check"; }
n=$(wc -l < "$out/hash.txt")
[ "$n" -ge $frames ] || fail "only $n of $frames frames hashed"
# the truck drove: the view (its left half between the bars) at 2090 is another than parked at 1690
moved=$(python3 -I - "$out/dumps/present_01690.ppm" "$out/dumps/present_02090.ppm" <<'PY'
import sys
a, b = (open(f, 'rb').read()[-1280 * 720 * 3:] for f in sys.argv[1:])
px = [3 * (1280 * y + x) + c for y in range(100, 400, 5) for x in range(200, 640, 5) for c in range(3)]
print(sum(abs(a[i] - b[i]) for i in px) // len(px))
PY
)
[ "${moved:-0}" -ge 15 ] || fail "the truck didn't drive off (the view changed by ${moved:-nothing}, wanted 15 of 255)"
[ "${SMOKE_HASHES:-1}" = 1 ] || { echo "smoke: PASS ($n frames, drove; hashes not compared)"; exit 0; }
if [ "${SMOKE_RECORD:-0}" = 1 ]; then
    cut -d' ' -f1-3 "$out/hash.txt" > tests/smoke.hash; echo "smoke: recorded tests/smoke.hash ($n frames)"; exit 0
fi
[ -f tests/smoke.hash ] || fail "no tests/smoke.hash (SMOKE_RECORD=1 writes it)"
d=$(cut -d' ' -f1-3 "$out/hash.txt" | diff tests/smoke.hash - | grep -m1 '^[<>]' | cut -c3-)
[ -z "$d" ] || fail "the game's memory differs from tests/smoke.hash from: $d"
echo "smoke: PASS ($n frames, drove, hashes as recorded)"
