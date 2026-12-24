#!/usr/bin/env bash
# tests/install_check.sh GAME_FOLDER...: tools/install.py on installed copies (Steam's, GOG's), each only read.
# For every folder: it installs, and king.exe is the known release's; a damaged map file is refused, a missing
# one too, a changed king.exe too; for Steam's copy a text or film changed by a later update is fine, for GOG's not.
set -uo pipefail
cd "$(dirname "$0")/.."
t=work/install_check; rm -rf $t; mkdir -p $t; bad=0
want=$(grep "  king.exe$" builds/ht2_gog13.manifest.sha256 | cut -d' ' -f1)
try() {   # what, expected exit, source
    rm -rf $t/out; python3 -B tools/install.py "$3" --to $t/out > $t/log.txt 2>&1; local r=$?
    if [ $r = "$2" ]; then echo "ok    $1 (exit $r)"; else echo "FAIL  $1: exit $r, wanted $2"; tail -3 $t/log.txt; bad=1; fi
}
ci() { find "$1" -maxdepth 2 -ipath "$1/$2" | head -1; }
change() {   # a copy of the folder made of links, with one file of its own, a byte changed
    rm -rf $t/src; cp -rs "$(realpath "$1")" $t/src; local f; f=$(ci $t/src "$2"); local o; o=$(realpath "$f"); rm "$f"
    [ "$3" = gone ] || { cp "$o" "$f"; chmod u+w "$f"; printf '\x5a' | dd of="$f" bs=1 seek="$3" conv=notrunc status=none; }
}
for g in "$@"; do
    steam=0; [ -n "$(ci "$g" steam_api.dll)" ] && steam=1
    echo "== $g ($([ $steam = 1 ] && echo Steam || echo GOG))"
    try "installs" 0 "$g"
    [ "$(sha256sum $t/out/king.exe | cut -d' ' -f1)" = "$want" ] && echo "ok    king.exe is the known release" || { echo "FAIL  king.exe"; bad=1; }
    change "$g" COMMON/CABINES1.RES 5000; try "a damaged map file" 1 $t/src
    change "$g" COMMON/CABINES1.RES gone; try "a missing map file" 1 $t/src
    change "$g" king.exe 200000; try "a changed program" 2 $t/src
    change "$g" MESS.TXT 40; try "a changed text file" $((1 - steam)) $t/src
done
rm -rf $t; [ $bad = 0 ] && echo "install check: PASS" || { echo "install check: FAIL"; exit 1; }
