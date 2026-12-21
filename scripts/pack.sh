#!/usr/bin/env bash
# Packs the built programs of a target, one archive per program, with the licences and a readme.
#   scripts/pack.sh <target> <work dir> <release>
# <target>: linux-x86_64, windows-x86_64 or macos-universal. Archives go to <work dir>/dist:
# <id>-<version>-<target>.zip (Windows) or .tar.gz, each with a single top folder <id>/.
set -euo pipefail
target="$1"
work="$(cd "$2" && pwd)"
release="$3"
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../versions.env
. "$here/versions.env"
src="$work/src"
stage="$work/stage/$target"
pack="$work/pack/$target"
dist="$work/dist"
rm -rf "$pack"
mkdir -p "$pack" "$dist"

readme() {   # id name version licence homepage
  cat <<TXT
$2 $3 for ChromaZ ($target)

Built from the unmodified upstream sources by https://github.com/zajakin/ChromaZ-plugins,
release $release. The source code of exactly this build is the file
$1-$3-source.* of the same release:
https://github.com/zajakin/ChromaZ-plugins/releases/tag/$release

Upstream project: $5
Licence: $4. The licence texts are in this folder.

ChromaZ downloads and unpacks this folder by itself (Tools > External Tools). By hand: put the
folder "$1" into ChromaZ's data folder (in the portable version: the Data folder next to the
program) or next to the ChromaZ program.
TXT
}

# minimap2
mkdir -p "$pack/minimap2"
cp -R "$stage/minimap2/." "$pack/minimap2/"
cp "$src/minimap2/LICENSE.txt" "$pack/minimap2/LICENSE.txt"
readme minimap2 minimap2 "$MINIMAP2_VERSION" "MIT" "https://github.com/lh3/minimap2" > "$pack/minimap2/README.txt"

# Primer3
mkdir -p "$pack/primer3"
cp -R "$stage/primer3/." "$pack/primer3/"
cp "$src/primer3/LICENSE" "$pack/primer3/LICENSE.txt"
cp "$src/primer3/src/LICENSE_GPL3_for_Amplicon3" "$pack/primer3/LICENSE_GPL3_for_Amplicon3.txt"
readme primer3 Primer3 "$PRIMER3_VERSION" "GPL-2.0-or-later (its Amplicon3 part: GPL-3.0-or-later)" \
  "https://github.com/primer3-org/primer3" > "$pack/primer3/README.txt"

# Bowtie 2
mkdir -p "$pack/bowtie2"
cp -R "$stage/bowtie2/." "$pack/bowtie2/"
cp "$src/bowtie2/LICENSE" "$pack/bowtie2/LICENSE.txt"
readme bowtie2 "Bowtie 2" "$BOWTIE2_VERSION" "GPL-3.0-or-later" "https://github.com/BenLangmead/bowtie2" > "$pack/bowtie2/README.txt"

# The Windows programs carry the MinGW-w64 runtime (winpthreads and others) inside: its notices, from
# the Debian package the build used.
if [ "$target" = windows-x86_64 ]; then
  mingw="${MINGW_COPYRIGHT:-/usr/share/doc/mingw-w64-x86-64-dev/copyright}"
  [ -f "$mingw" ] || { echo "no MinGW-w64 copyright file at $mingw" >&2; exit 1; }
  for id in minimap2 primer3 bowtie2; do
    cp "$mingw" "$pack/$id/MinGW-w64-runtime-copyright.txt"
  done
fi

# Licences and readme files are plain data (some upstream licence files carry an executable bit).
find "$pack" -type f -name '*.txt' -exec chmod 644 {} +

for id in minimap2 primer3 bowtie2; do
  case "$id" in minimap2) v=$MINIMAP2_VERSION ;; primer3) v=$PRIMER3_VERSION ;; bowtie2) v=$BOWTIE2_VERSION ;; esac
  base="$id-$v-$target"
  rm -f "$dist/$base.zip" "$dist/$base.tar.gz"
  if [ "$target" = windows-x86_64 ]; then
    (cd "$pack" && find "$id" -exec touch -h -d '2000-01-01 00:00:00Z' {} + && zip -qrX "$dist/$base.zip" "$id")
  elif tar --version 2>/dev/null | grep -q 'GNU tar'; then
    (cd "$pack" && tar --sort=name --owner=0 --group=0 --numeric-owner --mtime='2000-01-01 00:00:00Z' -cf - "$id") | gzip -n9 > "$dist/$base.tar.gz"
  else
    (cd "$pack" && tar --uid 0 --gid 0 -cf - "$id") | gzip -n9 > "$dist/$base.tar.gz"
  fi
done
ls -l "$dist"
