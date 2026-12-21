#!/usr/bin/env bash
# Builds the three programs from the sources unpacked by fetch-sources.sh.
#   scripts/build.sh <target> <work dir>
# <target>: linux-x86_64 (glibc, run on the oldest supported Ubuntu), windows-x86_64 (cross build with
# mingw-w64 on Debian), macos-arm64 / macos-x86_64 (native, on the matching runner).
# Result: <work dir>/stage/<target>/{minimap2,bowtie2,primer3}/ — programs only; pack.sh adds the
# licences and readme files.
set -euo pipefail
target="$1"
work="$(cd "$2" && pwd)"
src="$work/src"
out="$work/stage/$target"
build="$work/build/$target"
jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2)"
rm -rf "$out" "$build"
mkdir -p "$out"/{minimap2,bowtie2,primer3} "$build"
# Every program is built in its own copy of the tree, so targets never share object files.
for p in minimap2 primer3 bowtie2; do
  cp -R "$src/$p" "$build/$p"
  rm -rf "$build/$p/.git"
done

case "$target" in
linux-x86_64)
  # glibc stays dynamic (the build runs on an old Ubuntu, so the programs run on newer ones);
  # libstdc++, libgcc and zlib are linked in.
  zlib_static='-Wl,-Bstatic -lz -Wl,-Bdynamic'
  make -C "$build/minimap2" -j"$jobs" LIBS="-lm $zlib_static -lpthread" minimap2
  # Primer3 declares "double strtod();", which C23 (the default of GCC 15 and newer) reads as no arguments.
  make -C "$build/primer3/src" -j"$jobs" CC="gcc -std=gnu17" LIBOPTS="-static-libgcc -static-libstdc++" primer3_core
  LDFLAGS="-static-libstdc++ -static-libgcc" make -C "$build/bowtie2" -j"$jobs" \
    SSE_AVX2=0 LDLIBS="-lpthread $zlib_static -lrt" bowtie2-align-s bowtie2-build-s
  exe=""
  ;;
windows-x86_64)
  # Cross build: Debian packages mingw-w64 and libz-mingw-w64-dev. Everything is linked statically,
  # the programs import only Windows system DLLs.
  h=x86_64-w64-mingw32
  make -C "$build/minimap2" -j"$jobs" CC=$h-gcc AR=$h-ar LIBS="-static -lm -lz -lpthread" minimap2
  mv "$build/minimap2/minimap2" "$build/minimap2/minimap2.exe" 2>/dev/null || true
  make -C "$build/primer3/src" -j"$jobs" TESTOPTS=--windows CC="$h-gcc -std=gnu17" CXX=$h-g++ AR=$h-ar RANLIB=$h-ranlib \
    LIBOPTS="-static -static-libgcc -static-libstdc++" primer3_core.exe
  # Bowtie 2 needs std::thread: the posix flavour of the mingw compilers. Its Makefile sees MinGW in
  # "$(CXX) --version" and links statically on its own.
  make -C "$build/bowtie2" -j"$jobs" CXX=$h-g++-posix CC=$h-gcc-posix bowtie2-align-s bowtie2-build-s
  for f in bowtie2-align-s bowtie2-build-s; do
    [ -f "$build/bowtie2/$f.exe" ] || mv "$build/bowtie2/$f" "$build/bowtie2/$f.exe"
  done
  exe=".exe"
  ;;
macos-arm64|macos-x86_64)
  export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
  if [ "$target" = macos-arm64 ]; then
    make -C "$build/minimap2" -j"$jobs" arm_neon=1 aarch64=1 minimap2
  else
    make -C "$build/minimap2" -j"$jobs" minimap2
  fi
  make -C "$build/primer3/src" -j"$jobs" primer3_core
  make -C "$build/bowtie2" -j"$jobs" SSE_AVX2=0 bowtie2-align-s bowtie2-build-s
  exe=""
  ;;
*)
  echo "unknown target $target" >&2
  exit 2
  ;;
esac

cp "$build/minimap2/minimap2$exe" "$out/minimap2/"
cp "$build/primer3/src/primer3_core$exe" "$out/primer3/"
cp -R "$build/primer3/src/primer3_config" "$out/primer3/"
cp "$build/bowtie2/bowtie2-align-s$exe" "$build/bowtie2/bowtie2-build-s$exe" "$out/bowtie2/"
case "$target" in
  windows-*) h=x86_64-w64-mingw32; for f in "$out"/*/*.exe; do $h-strip "$f"; done ;;
  macos-*) for f in "$out"/minimap2/minimap2 "$out"/primer3/primer3_core "$out"/bowtie2/bowtie2-*; do strip "$f"; done ;;
  *) for f in "$out"/minimap2/minimap2 "$out"/primer3/primer3_core "$out"/bowtie2/bowtie2-*; do strip "$f"; done ;;
esac
"$(dirname "$0")/check-binaries.sh" "$target" "$out"
