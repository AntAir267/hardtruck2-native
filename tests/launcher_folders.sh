#!/usr/bin/env bash
# tests/launcher_folders.sh GAME_FOLDER: the launcher's set-up only ever deletes its own files. Builds the launcher, gives it
# a small bundle (this PC's Python, tools/install.py, a translator that stops at once) and throwaway
# copies of the game, and checks what is left after each set-up. GAME_FOLDER is only read. LAUNCHER_SRC: another
# launcher.c to try (one from before 2026-12-24 must fail).
set -uo pipefail
cd "$(dirname "$0")/.."; root=$PWD; t=$root/work/launcher_folders; rm -rf "$t"; mkdir -p "$t/b/tools" "$t/b/python/bin" "$t/b/builds"
gcc -O1 -Wall -Wextra -o "$t/launcher" "${LAUNCHER_SRC:-launcher/launcher.c}" -Ithird_party/sdl3/include third_party/sdl3/lib/libSDL3.a -lm -ldl -pthread || exit 1
cp tools/install.py "$t/b/tools/"; cp builds/ht2_gog13.* "$t/b/builds/"; echo "test 1|test" > "$t/b/VERSION"
printf 'import sys\nsys.exit("translator stand-in")\n' > "$t/b/tools/recomp.py"; ln -s "$(command -v python3)" "$t/b/python/bin/python3.14"
bad=0; list() { (cd "$1" && find . -type f -printf '%P %s\n' | sort | sha256sum | cut -c1-16); }
ok() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1 ($2, wanted $3)"; bad=1; fi; }
setup() { HT2_USER="$u" HT2_BUNDLE="$t/b" SDL_VIDEODRIVER=dummy timeout 120 "$t/launcher" --setup-from "$1" --no-launch > "$t/log.txt" 2>&1; }
new() { u=$t/user; rm -rf "$u"; mkdir -p "$u"; }                    # (u is this script's own folder)
cp -r "$1" "$t/own"; cp -r "$1" "$t/other"; whole=$(list "$t/own"); chmod -R u+w "$t/own" "$t/other"
mkdir "$t/keep"; echo mine > "$t/keep/file"
cp -r "$t/other" "$t/broken"; rm "$(find "$t/broken" -iname cabines1.res | head -1)"

new; ln -s "$t/own" "$u/game"; setup "$t/other"
ok "game/ a link: the linked folder is untouched" "$(list "$t/own")" "$whole"
ok "game/ a link: a real folder took its place" "$([ -L "$u/game" ] && echo link || echo folder)" folder
new; ln -s "$t/own" "$u/game"; setup "$t/own"
ok "set-up from the linked folder itself: untouched" "$(list "$t/own")" "$whole"
ok "set-up from the linked folder itself: installed" "$([ -f "$u/game/king.exe" ] && echo yes)" yes
new; cp -r "$t/own" "$u/game"; setup "$u/game"
ok "set-up from game/ itself: still there" "$([ -f "$u/game/king.exe" ] && echo yes)" yes
new; cp -r "$t/own" "$u/game"; setup "$t/broken"
ok "a source that fails: the old game/ is kept" "$(list "$u/game")" "$whole"
ok "a source that fails: nothing half copied is left" "$([ -e "$u/game.new" ] && echo left)" ""
f=$(find "$t/broken" -iname mess.txt | head -1); chmod 000 "$f"                  # (can't be read: the copy stops in the middle)
new; cp -r "$t/own" "$u/game"; setup "$t/broken"
ok "a copy that stops halfway: the old game/ is kept" "$(list "$u/game")" "$whole"
ok "a copy that stops halfway: nothing half copied is left" "$([ -e "$u/game.new" ] && echo left)" ""
chmod u+rw "$f"
new; cp -r "$t/own" "$u/game"; mkdir -p "$u/game.new/COMMON"; echo half > "$u/game.new/king.exe"; setup "$t/other"
ok "after a set-up that was cut off: installs" "$([ "$(stat -c %s "$u/game/king.exe")" -gt 1000000 ] && echo yes)" yes
new; ln -s "$t/own" "$u/game"; setup "$t/broken"
ok "a source that fails, game/ a link: both kept" "$([ -L "$u/game" ] && list "$t/own")" "$whole"
new; cp -r "$t/own" "$u/game"; ln -s "$t/keep" "$u/game/COMMON/link"; ln -s "$t/keep/file" "$u/game/filelink"; setup "$t/other"
ok "links inside the old game/: what they lead to is untouched" "$(cat "$t/keep/file" 2>/dev/null)" mine
new; ln -s "$t/keep" "$u/game.new"; setup "$t/other"
ok "game.new a link: what it leads to is untouched" "$(cat "$t/keep/file" 2>/dev/null)" mine
ok "the source is untouched" "$(list "$t/other")" "$whole"
rm -rf "$t"; [ $bad = 0 ] && echo "launcher folders: PASS" || { echo "launcher folders: FAIL"; exit 1; }
