#!/bin/bash
# tools/release/build.sh TARGET STAGE: Hard Truck 2's hook for the AntTools packager (release/README.md).
# Builds the runtime (AntiStatic's plus runtime/) and the launcher with the release kit's Zig for glibc
# 2.31, into STAGE/bundle (lib/, include/, builds/, tools/, FUNCS_SHA256) and STAGE/launcher. The
# packager adds Python, Capstone, Zig, innoextract, the stand-ins and the licences, then checks it all.
# It needs the game's own king.exe once (ANT_REL_GAME_FILES): the runtime is compiled against the
# declarations the translator writes (gen/funcs.h), and the players' translation must give the same
# (FUNCS_SHA256, which the launcher checks). It translates with the kit's Python and Capstone: the
# ones the download carries.
set -euo pipefail
export LC_ALL=C
[ "$1" = linux ] || { echo "build.sh: only linux so far"; exit 2; }
STAGE=$2
K=$ANT_RELKIT
Z=$ANT_REL_ZIG
T=x86_64-linux-gnu.$ANT_REL_GLIBC
SDL=$K/sdl3-rel
FF=$ANT_REL_FFMPEG
LIBDIR=/usr/lib/x86_64-linux-gnu
PREFIX=$ANT_REL_PREFIX_MAP
GAME=$ANT_REL_GAME_FILES
[ -e "$GAME/king.exe" ] || { echo "no king.exe in $GAME"; exit 1; }
[ -f "$FF/lib/libavcodec.a" ] || { echo "no FFmpeg from the packager (release.toml ffmpeg)"; exit 1; }

TOOLS=$PWD/build/rel-tools
mkdir -p "$TOOLS"
printf '#!/bin/sh\nexec %s cc -target %s "$@"\n' "$Z" "$T" > "$TOOLS/zcc"
chmod +x "$TOOLS/zcc"
SYSINC="-idirafter /usr/include -idirafter /usr/include/x86_64-linux-gnu"
TK=third_party/antistatic
RT_INC="-Iruntime -I$TK/runtime/cpu -I$TK/runtime/win32 -I$TK/runtime/d3d7"
COMMON="-std=gnu11 -g $PREFIX -fno-strict-aliasing -fno-omit-frame-pointer $RT_INC -Igen -I$SDL/include -I$FF/include $SYSINC"
FFLIBS="$FF/lib/libavformat.a $FF/lib/libavcodec.a $FF/lib/libswscale.a $FF/lib/libswresample.a $FF/lib/libavutil.a"
PY="$K/python/bin/python3.14 -B"
export PYTHONPATH=$K/capstone-whl PYTHONDONTWRITEBYTECODE=1

echo "== the game built with Zig (the runtime is what the download carries; the rest checks it)"
make JOBS="$ANT_REL_JOBS" GAME="$GAME" PY="$PY" CC="$TOOLS/zcc -fPIE -pie -L$LIBDIR -Wl,--allow-shlib-undefined" SDL3="$SDL" \
     CFLAGS_COMMON="$COMMON" CFLAGS_GEN="$COMMON -O2 -w -DCPU_FAST_MEM -fno-slp-vectorize" \
     FFMPEG_CFLAGS="-I$FF/include" FFMPEG_LIBS="$FFLIBS"

B=$STAGE/bundle
mkdir -p "$B/lib" "$B/include" "$B/builds" "$B/tools"
"$Z" ar rcs "$B/lib/libruntime.a" $(ls build/obj/tk_*.o build/obj/rt_*.o | grep -v _main_nomain)
cp "$SDL/lib/libSDL3.a" $FFLIBS "$B/lib/"
cp $TK/runtime/cpu/cpu.h $TK/runtime/cpu/sse_portable.h $TK/runtime/cpu/tables.h $TK/runtime/win32/runtime.h runtime/port.h "$B/include/"
cp builds/ht2_gog13.py builds/ht2_gog13.manifest.sha256 "$B/builds/"
cp $TK/translator/*.py tools/install.py "$B/tools/"
sha256sum gen/funcs.h | cut -c1-64 > "$B/FUNCS_SHA256"

echo "== the launcher"
"$TOOLS/zcc" -O2 $PREFIX -fPIE -pie -I"$SDL/include" $SYSINC -o "$STAGE/launcher" launcher/launcher.c \
    "$SDL/lib/libSDL3.a" -lm -ldl -pthread
