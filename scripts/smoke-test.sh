#!/usr/bin/env bash
# Runs every built program on a small task, the way ChromaZ runs it.
#   scripts/smoke-test.sh <dir with minimap2/ bowtie2/ primer3/>
# Works in bash on Linux, macOS and Git Bash on Windows.
set -euo pipefail
dir="$(cd "$1" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
exe=""
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) exe=".exe" ;; esac

# A random reference of 3000 bases and three reads: forward, reverse complement, one with a substitution.
awk -v t="$tmp" 'BEGIN { srand(7); s = ""; for (i = 0; i < 3000; i++) s = s substr("ACGT", int(rand() * 4) + 1, 1);
             print ">ref" > (t "/ref.fa"); for (i = 1; i <= 3000; i += 60) print substr(s, i, 60) > (t "/ref.fa");
             r1 = substr(s, 101, 400); r2 = substr(s, 1201, 400); r3 = substr(s, 2201, 400);
             rc = ""; for (i = 400; i >= 1; i--) { c = substr(r2, i, 1); rc = rc (c == "A" ? "T" : c == "C" ? "G" : c == "G" ? "C" : "A") }
             r3 = substr(r3, 1, 199) (substr(r3, 200, 1) == "A" ? "C" : "A") substr(r3, 201);
             printf ">fwd\n%s\n>rev\n%s\n>sub\n%s\n", r1, rc, r3 > (t "/reads.fa");
             print substr(s, 1001, 600) > (t "/template.txt") }'

check_sam() {   # sam name
  local ok
  ok="$(awk -F'\t' '!/^@/ && $3 == "ref" { n[$1] = $2 " " $4 } END {
          print (n["fwd"] == "0 101" && n["rev"] == "16 1201" && n["sub"] == "0 2201") ? "yes" : "no" }' "$1")"
  if [ "$ok" != yes ]; then
    echo "$2 gave unexpected alignments:" >&2
    grep -v '^@' "$1" | cut -f1-6 >&2
    exit 1
  fi
  echo "$2: OK"
}

# minimap2
"$dir/minimap2/minimap2$exe" --version
"$dir/minimap2/minimap2$exe" -a -x sr "$tmp/ref.fa" "$tmp/reads.fa" > "$tmp/mm.sam" 2> "$tmp/mm.log" || { cat "$tmp/mm.log" >&2; exit 1; }
check_sam "$tmp/mm.sam" minimap2

# Bowtie 2
"$dir/bowtie2/bowtie2-align-s$exe" --version | head -1
(cd "$tmp" && "$dir/bowtie2/bowtie2-build-s$exe" -q ref.fa idx) || exit 1
(cd "$tmp" && "$dir/bowtie2/bowtie2-align-s$exe" --no-unal -f -x idx -U reads.fa -S bt.sam 2> bt.log) || { cat "$tmp/bt.log" >&2; exit 1; }
check_sam "$tmp/bt.sam" "Bowtie 2"

# Primer3: a pair on a 600-base template, with the bundled thermodynamic parameters.
config="$dir/primer3/primer3_config/"
command -v cygpath >/dev/null 2>&1 && config="$(cygpath -w "$dir/primer3/primer3_config")\\"
printf 'SEQUENCE_ID=test\nSEQUENCE_TEMPLATE=%s\nPRIMER_TASK=generic\nPRIMER_PICK_LEFT_PRIMER=1\nPRIMER_PICK_RIGHT_PRIMER=1\nPRIMER_PRODUCT_SIZE_RANGE=150-400\nPRIMER_THERMODYNAMIC_PARAMETERS_PATH=%s\n=\n' \
  "$(cat "$tmp/template.txt")" "$config" > "$tmp/p3.in"
"$dir/primer3/primer3_core$exe" < "$tmp/p3.in" > "$tmp/p3.out"
if grep -q '^PRIMER_ERROR' "$tmp/p3.out" || ! grep -q '^PRIMER_PAIR_NUM_RETURNED=[1-9]' "$tmp/p3.out"; then
  echo "Primer3 found no primer pair:" >&2
  cat "$tmp/p3.out" >&2
  exit 1
fi
echo "Primer3: OK ($(grep '^PRIMER_LEFT_0_SEQUENCE=' "$tmp/p3.out"))"
