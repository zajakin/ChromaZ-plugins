#!/usr/bin/env bash
# Downloads the sources pinned in versions.env, checks them and unpacks them.
#   scripts/fetch-sources.sh <work dir>
# <work dir>/sources — the archives published with the plugins (exactly the built sources);
# <work dir>/src/<program> — the unpacked trees for the build.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../versions.env
. "$here/versions.env"
work="$(mkdir -p "$1" && cd "$1" && pwd)"
mkdir -p "$work/sources" "$work/src"

fetch() {   # url file sha256
  local url="$1" file="$2" sha="$3"
  if [ ! -f "$file" ]; then
    curl --fail --location --proto =https --proto-redir =https --retry 3 -o "$file.part" "$url"
    mv "$file.part" "$file"
  fi
  if ! echo "$sha  $file" | sha256sum -c - >/dev/null 2>&1 && ! echo "$sha  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
    echo "SHA-256 of $(basename "$file") is not the pinned one. It is now:" >&2
    (sha256sum "$file" 2>/dev/null || shasum -a 256 "$file") >&2
    exit 1
  fi
}

# minimap2
mm="$work/sources/minimap2-$MINIMAP2_VERSION-source.tar.bz2"
fetch "$MINIMAP2_URL" "$mm" "$MINIMAP2_SHA256"
rm -rf "$work/src/minimap2" && mkdir -p "$work/src/minimap2"
tar -xjf "$mm" -C "$work/src/minimap2" --strip-components=1

# Primer3
p3="$work/sources/primer3-$PRIMER3_VERSION-source.tar.gz"
fetch "$PRIMER3_URL" "$p3" "$PRIMER3_SHA256"
rm -rf "$work/src/primer3" && mkdir -p "$work/src/primer3"
tar -xzf "$p3" -C "$work/src/primer3" --strip-components=1

# Bowtie 2: the pinned commit with its submodules.
bt="$work/src/bowtie2"
if [ ! -d "$bt/.git" ]; then
  rm -rf "$bt"
  git -c advice.detachedHead=false clone --quiet --recurse-submodules --shallow-submodules \
    --branch "v$BOWTIE2_VERSION" --depth 1 "$BOWTIE2_GIT" "$bt"
fi
head="$(git -C "$bt" rev-parse HEAD)"
if [ "$head" != "$BOWTIE2_COMMIT" ]; then
  echo "Bowtie 2 v$BOWTIE2_VERSION is commit $head, not the pinned $BOWTIE2_COMMIT" >&2
  exit 1
fi
git -C "$bt" submodule status --recursive
for sub in third_party/simde third_party/libsais; do
  [ -n "$(ls -A "$bt/$sub" 2>/dev/null)" ] || { echo "Bowtie 2 submodule $sub is empty" >&2; exit 1; }
done
# The source archive: the tree with the submodules, without .git; fixed order, owner and time, so the
# same commit gives the same archive.
bts="$work/sources/bowtie2-$BOWTIE2_VERSION-source.tar.gz"
if tar --version 2>/dev/null | grep -q 'GNU tar'; then
  (cd "$work/src" && tar --exclude-vcs --sort=name --owner=0 --group=0 --numeric-owner \
      --mtime='2000-01-01 00:00:00Z' --transform "s,^bowtie2,bowtie2-$BOWTIE2_VERSION," -cf - bowtie2) | gzip -n9 > "$bts"
else   # bsdtar (macOS): the order follows the file system
  (cd "$work/src" && tar --exclude .git -s ",^bowtie2,bowtie2-$BOWTIE2_VERSION," -cf - bowtie2) | gzip -n9 > "$bts"
fi
ls -l "$work/sources"
