#!/usr/bin/env bash
# Checks that the built programs need nothing but the system libraries of their target.
#   scripts/check-binaries.sh <target> <stage dir of the target>
set -euo pipefail
target="$1"
dir="$2"
bad=0
case "$target" in
linux-*)
  for f in "$dir"/minimap2/minimap2 "$dir"/primer3/primer3_core "$dir"/bowtie2/bowtie2-*; do
    libs="$(readelf -d "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')"
    echo "$(basename "$f"): $(echo $libs)"
    for l in $libs; do
      case "$l" in
        libc.so.*|libm.so.*|libpthread.so.*|librt.so.*|libdl.so.*|ld-linux*) ;;
        *) echo "  not allowed: $l" >&2; bad=1 ;;
      esac
    done
    glibc="$(objdump -T "$f" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1)"
    echo "  newest glibc symbol: $glibc"
  done
  ;;
windows-*)
  for f in "$dir"/*/*.exe; do
    dlls="$(x86_64-w64-mingw32-objdump -p "$f" | sed -n 's/.*DLL Name: //p' | tr 'A-Z' 'a-z' | sort -u)"
    echo "$(basename "$f"): $(echo $dlls)"
    for l in $dlls; do
      case "$l" in
        kernel32.dll|msvcrt.dll|advapi32.dll|ws2_32.dll|user32.dll|shell32.dll|api-ms-win-*) ;;
        *) echo "  not allowed: $l" >&2; bad=1 ;;
      esac
    done
  done
  ;;
macos-*)
  for f in "$dir"/minimap2/minimap2 "$dir"/primer3/primer3_core "$dir"/bowtie2/bowtie2-*; do
    echo "$(basename "$f"): $(lipo -archs "$f")"
    # otool -L: a header line per architecture ("<file> (architecture arm64):" for a universal file),
    # the libraries on the lines that start with a tab.
    for l in $(otool -L "$f" | awk '/^\t/ {print $1}'); do
      case "$l" in
        /usr/lib/*|/System/Library/*) ;;
        *) echo "  not allowed: $l" >&2; bad=1 ;;
      esac
    done
  done
  ;;
esac
exit $bad
