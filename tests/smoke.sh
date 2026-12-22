#!/usr/bin/env bash
# tests/smoke.sh: the smoke route (.t7-needs "smoke": the farm runs it against every new AntiStatic release).
# Builds build/ht2 with the toolkit in third_party/antistatic, then plays the "drive" scene of
# tools/dev/baseline.sh off-screen: boot, intro film, menus, the yard, then driving out (2600 frames).
# Exit 0 only when all of it holds:
#   - the run ended by itself in time (a frozen game is stopped at SMOKE_LIMIT seconds: a FAIL), and the
#     farm's run-check finds no crash or stuck report in its output and log, with at least 8 frame dumps,
#     different pictures among them and the newest one fresh at the end;
#   - every frame was hashed (2600 lines);
#   - it is the game we know: the memory hashes match tests/smoke.hash, frame for frame (SMOKE_RECORD=1
#     writes that file instead).
# A cross-check's scratch copy holds only committed files: the game, gen/ and the Python come from this
# PC's main checkout. SMOKE_BUILD=0: run the program that is there.
# A packaged build (the release packager's clean-machine test): SMOKE_BIN=<user folder>/bin/ht2 SMOKE_BUILD=0
# SMOKE_HASHES=0 GAME=<user folder>/game. The hashes hold only for the same --game path and the same FFmpeg
# build (the game's memory holds both: DESIGN.md 13), so a packaged run is judged without them.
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
out=work/smoke; rm -rf "$out"; mkdir -p "$out/user" "$out/dumps"
frames=2600
HT2_WIDESCREEN=1 HT2_GPU_OFFSCREEN=1 HT2_GPU_OFFSCREEN_SIZE=1280x720 HT2_DUMP_PRESENT=1 \
HT2_DUMP_FRAMES="$out/dumps" HT2_DUMP_LIST=500,700,900,1100,1300,1500,1700,1900,2100,2300,2500,2590 \
HT2_KEYS="200:ESCAPE*4,300:RETURN*4,400:RETURN*4,1500:SPACE*8,1700:UP*250,2100:DELETE*200" \
    timeout -k 5 "${SMOKE_LIMIT:-300}" "$BIN" --game "$G" --test --user "$out/user" --option renderer=original \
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
[ "${SMOKE_HASHES:-1}" = 1 ] || { echo "smoke: PASS ($n frames; hashes not compared)"; exit 0; }
if [ "${SMOKE_RECORD:-0}" = 1 ]; then
    cut -d' ' -f1-3 "$out/hash.txt" > tests/smoke.hash; echo "smoke: recorded tests/smoke.hash ($n frames)"; exit 0
fi
[ -f tests/smoke.hash ] || fail "no tests/smoke.hash (SMOKE_RECORD=1 writes it)"
d=$(cut -d' ' -f1-3 "$out/hash.txt" | diff tests/smoke.hash - | grep -m1 '^[<>]' | cut -c3-)
[ -z "$d" ] || fail "the game's memory differs from tests/smoke.hash from: $d"
echo "smoke: PASS ($n frames, hashes as recorded)"
