#!/usr/bin/env bash
# tests/films.sh GAME_FOLDER OUT: the intro film off-screen, untouched (1300 frames, about 20 s of it), with the
# picture saved at six places: GOG's copy has it in Indeo 5, Steam's in Cinepak; the pictures must match closely.
cd "$(dirname "$0")/.."; o=$2; rm -rf "$o"; mkdir -p "$o/user"
HT2_GPU_OFFSCREEN=1 HT2_GPU_OFFSCREEN_SIZE=1280x720 HT2_DUMP_PRESENT=1 HT2_DUMP_FRAMES="$o" \
HT2_DUMP_LIST=100,300,500,700,900,1200 timeout 200 build/ht2 --game "$1" --test --user "$o/user" \
    --frames 1300 --logfile "$o/run.log" > "$o/run.out" 2>&1
r=$?; echo "exit $r"; grep -a -i "indeo\|cinepak\|avi\|ICOpen\|FATAL" "$o/run.log" "$o/run.out" | head -8; [ $r = 0 ] && [ "$(ls "$o" | grep -c present_)" = 6 ]
