#!/usr/bin/env bash
# tests/variants.sh: one build, then side by side (about a minute): the smoke as recorded (GOG's files, every
# option as shipped), the same drive on Steam's files, with Modern Patch on (both renderers' game code is the same),
# lockstep against the original over the boot and menus, the intro film from both copies, and the launcher's
# compile. LOCK=2100 takes lockstep out of the yard and onto the road (driving from frame 1560; some minutes).
# SMOKE_RECORD=1 records tests/smoke.hash first. Steam's files: ~/.local/share/hardtruck2-native/game-steam (tools/install.py on Steam's folder).
#   Writes work/variants/summary.txt; exit 0 only when all pass.
cd "$(dirname "$0")/.."
D=${GAME_DIR:-$HOME/.local/share/hardtruck2-native}; o=work/variants; rm -rf $o; mkdir -p $o work/seed
t=$(date +%s); make JOBS="${T7_JOBS:-8}" GAME="$D/game" build/ht2 build/ht2_ref > $o/build.log 2>&1 || { grep -m8 "error" $o/build.log; echo "build FAILED"; exit 1; }
grep -a "warning" $o/build.log | head -5; echo "build $(( $(date +%s) - t )) s"
export SMOKE_BUILD=0
sed -e "s/^fullscreen=off/fullscreen=on/" -e "s/^d3d=off/d3d=on/" "$D/game/TRUCK.INI" > work/seed/TRUCK.INI; rm -f work/seed/options.txt
p() { local n=$1; shift; ( "$@" > $o/$n.txt 2>&1; echo $? > $o/$n.exit ) & }
p smoke tests/smoke.sh            # (in work/smoke: the folder names are in the game's memory, so in its hashes)
p steam env SMOKE_RECORD=0 SMOKE_OUT=$o/steam SMOKE_HASHES=0 GAME="$D/game-steam" tests/smoke.sh
p patch env SMOKE_RECORD=0 SMOKE_OUT=$o/patch SMOKE_HASHES=0 SMOKE_OPTIONS="--option modern_patch=on --option modern_patch_driving=on" tests/smoke.sh
p repairs env SMOKE_RECORD=0 SMOKE_OUT=$o/repairs SMOKE_HASHES=0 SMOKE_OPTIONS="--option modern_patch=on" tests/smoke.sh
p driving env SMOKE_RECORD=0 SMOKE_OUT=$o/driving SMOKE_HASHES=0 SMOKE_OPTIONS="--option modern_patch_driving=on" tests/smoke.sh
p film_gog tests/films.sh "$D/game" $o/film_gog
p film_steam tests/films.sh "$D/game-steam" $o/film_steam
p lockstep bash -c ".venv/bin/python tools/lockstep.py --game $D/game --seed work/seed --frames ${LOCK:-600} --no-bisect --keys '200:ESCAPE*4,300:RETURN*4,400:RETURN*4,1560:UP*540' 2>&1 | tail -1 | tee /dev/stderr | grep -q IDENTICAL"
p launcher gcc -O1 -Wall -o $o/launcher launcher/launcher.c -Ithird_party/sdl3/include third_party/sdl3/lib/libSDL3.a -lm -ldl -pthread
wait; bad=0
for f in $o/*.exit; do n=$(basename $f .exit); r=$(cat $f); [ $r = 0 ] || bad=1; echo "$n: exit $r: $(tail -1 $o/$n.txt | cut -c1-160)"; done | tee $o/summary.txt
grep -vq "exit 0" $o/summary.txt && bad=1
for k in patch repairs driving; do echo "$k: $(grep -a -h "modern patch:" $o/$k/run.log | sed "s/.*patch: //" | tr "\n" ";")"; done; echo "total $(( $(date +%s) - t )) s"; exit $bad
