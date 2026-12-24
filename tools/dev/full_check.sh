#!/bin/bash
# The full check, in one farm job that uses its threads (started from the working copy; the farm
# PC needs the game files and this project's Python, .t7-needs): the function check over every
# function in SHARDS processes at once (--shard K/N), the 2100-frame lockstep out of the yard beside
# them, then the frame dumps of tools/dev/baseline.sh (lavapipe). Writes work/full_check.txt: FAIL
# functions against tests/fncheck_baseline.txt, lockstep, the dumps against BASE (default work/baseline_1224:
# the dumps and hashes recorded on 2026-12-24, when the drive and race scenes first drove, DESIGN.md 17; work/baseline_t7 has the ones from
# before the toolkit move).
#   tools/dev/full_check.sh [SHARDS]
[ -f work/farm.env ] && . work/farm.env   # (FARM: the farm's job runner; FARM_OPTS: e.g. which PC. Not committed)
FARM=${FARM:-$HOME/DevWork/Games/tools/t7}
N=${1:-6}; BASE=${BASE:-work/baseline_1224}; OUT=work/full_check.txt; mkdir -p work; : > $OUT
start=$(date +%s)
"$FARM" run hardtruck2-native $FARM_OPTS --wait --timeout 240 --share-gpu --vk-software \
    --back work/fc_full --back work/full_gpu --back work/lockstep_full.txt -- bash -c "
    G=\$HOME/.local/share/hardtruck2-native/game; mkdir -p work/seed work/fc_full
    make JOBS=\$T7_JOBS build/ht2 build/ht2_ref build/fncheck > work/full_build.log 2>&1 || exit 1
    sed -e 's/^fullscreen=off/fullscreen=on/' -e 's/^d3d=off/d3d=on/' \$G/TRUCK.INI > work/seed/TRUCK.INI; rm -f work/seed/options.txt
    for k in \$(seq 0 $((N - 1))); do HT2_NATIVE=0 build/fncheck --game \$G --user work/fc_full/u\$k --shard \$k/$N > work/fc_full/shard_\$k.log 2>&1 & done
    .venv/bin/python tools/lockstep.py --game \$G --seed work/seed --frames 2100 --no-bisect \
        --keys '200:ESCAPE*4,300:RETURN*4,400:RETURN*4,1560:UP*540' 2>&1 | tail -1 > work/lockstep_full.txt &
    wait
    tools/dev/baseline.sh work/full_gpu build/ht2" > work/full_check.out 2>&1
d=$(grep -o "work/t7/[0-9-]*" work/full_check.out | tail -1)
pass=0; fail=0
for f in $d/work/fc_full/shard_*.log; do
    p=$(grep -o "^runs: [0-9]* pass" $f | grep -o "[0-9]*"); x=$(grep -o "[0-9]* FAIL$" $f | grep -o "[0-9]*")
    pass=$((pass + ${p:-0})); fail=$((fail + ${x:-0}))
done
echo "fncheck: $pass pass, $fail FAIL in $(ls $d/work/fc_full/shard_*.log 2>/dev/null | wc -l) shards" >> $OUT
cat $d/work/fc_full/shard_*.log 2>/dev/null | grep "^FAIL" | cut -c1-14 | sort -u > work/fc_full_fails.txt
grep "^FAIL" tests/fncheck_baseline.txt | cut -c1-14 | sort > work/fc_base.txt
echo "fncheck FAIL functions not in the baseline: $(comm -23 work/fc_full_fails.txt work/fc_base.txt | tr '\n' ' ')" >> $OUT
echo "lockstep 2100 (driving from 1560): $(cat $d/work/lockstep_full.txt 2>/dev/null)" >> $OUT
same=0; diff=0
for f in $(cd $BASE && ls */present_*.ppm); do
    if cmp -s $BASE/$f $d/work/full_gpu/$f; then same=$((same+1)); else diff=$((diff+1)); echo "  dump differs: $f" >> $OUT; fi
done
echo "frame dumps: $same identical to $BASE, $diff not" >> $OUT
cmp -s $BASE/race.hash $d/work/full_gpu/race.hash && echo "race hashes: identical to $BASE" >> $OUT || echo "race hashes: differ from $BASE" >> $OUT
echo "total: $(( $(date +%s) - start )) s (results: $d)" >> $OUT
cat $OUT
