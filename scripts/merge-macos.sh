#!/usr/bin/env bash
# Joins the arm64 and x86_64 builds into universal programs and signs them ad hoc (Apple silicon runs
# only signed code; ad hoc is what the linker gives, lipo drops it).
#   scripts/merge-macos.sh <work dir>   (needs stage/macos-arm64 and stage/macos-x86_64)
set -euo pipefail
work="$(cd "$1" && pwd)"
a="$work/stage/macos-arm64"
x="$work/stage/macos-x86_64"
u="$work/stage/macos-universal"
rm -rf "$u"
cp -R "$a" "$u"
for f in minimap2/minimap2 primer3/primer3_core bowtie2/bowtie2-align-s bowtie2/bowtie2-build-s; do
  lipo -create "$a/$f" "$x/$f" -output "$u/$f"
  codesign --sign - --force "$u/$f"
done
"$(dirname "$0")/check-binaries.sh" macos-universal "$u"
