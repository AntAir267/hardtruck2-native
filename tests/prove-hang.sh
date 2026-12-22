#!/usr/bin/env bash
# tests/prove-hang.sh: proves tests/smoke.sh fails on a freeze:
# one build, a normal smoke (must PASS), then the game thread stopped early (frame 1200, in the
# yard) and late (frame 2550, 50 frames before the end): both must FAIL. Writes work/prove-hang.txt.
# As a farm job: <farm> run hardtruck2-native --share-gpu --wait --back work/prove-hang.txt -- tests/prove-hang.sh
cd "$(dirname "$0")/.."
out=work/prove-hang.txt; : > $out
tests/smoke.sh > work/prove-normal.log 2>&1; n=$?
echo "normal run: exit $n: $(tail -1 work/prove-normal.log)" >> $out
for f in 1200 2550; do
    s=$(date +%s)
    HT2_TEST_HANG=$f SMOKE_BUILD=0 SMOKE_LIMIT=${PROVE_LIMIT:-120} tests/smoke.sh > work/prove-$f.log 2>&1; r=$?
    echo "frozen at frame $f: exit $r after $(( $(date +%s) - s )) s: $(tail -1 work/prove-$f.log)" >> $out
    grep -a "HT2_TEST_HANG\|turn is stuck" work/smoke/checked.txt work/smoke/run.out 2>/dev/null | head -2 | sed 's/^/    /' >> $out
done
cat $out
ok=1; [ $n = 0 ] || ok=0
grep -q "frozen at frame 1200: exit 1" $out || ok=0
grep -q "frozen at frame 2550: exit 1" $out || ok=0
[ $ok = 1 ] && echo "prove-hang: PROVEN" | tee -a $out || { echo "prove-hang: NOT proven" | tee -a $out; exit 1; }
