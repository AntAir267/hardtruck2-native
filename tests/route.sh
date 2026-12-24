#!/usr/bin/env bash
# tests/route.sh OUT FRAMES DUMPS KEYS [PAD] [OPTIONS]: one off-screen run with scripted keys and controller, pictures
# at DUMPS (a comma list); for trying routes out. Uses the program that is there (build/ht2).
cd "$(dirname "$0")/.."; o=$1; rm -rf "$o"; mkdir -p "$o/user"
[ -n "${SEED:-}" ] && cp -r "$SEED"/. "$o/user/"
HT2_GPU_OFFSCREEN=1 HT2_GPU_OFFSCREEN_SIZE=1280x720 HT2_DUMP_PRESENT=1 HT2_DUMP_FRAMES="$o" HT2_DUMP_LIST=$3 \
HT2_KEYS="$4" HT2_PAD="${5:-}" timeout ${LIMIT:-280} ${BIN:-build/ht2} --game "${GAME:-$HOME/.local/share/hardtruck2-native/game}" ${TESTFLAG---test} \
    --user "$o/user" ${6:-} --frames $2 --logfile "$o/run.log" --hash "$o/hash.txt" > "$o/run.out" 2>&1
echo "$o: exit $?"
