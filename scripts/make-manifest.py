#!/usr/bin/env python3
"""Writes plugins.json, the list ChromaZ reads, for the archives in a dist folder.

    scripts/make-manifest.py <dist dir> <release> > plugins.json

ChromaZ takes https://github.com/zajakin/ChromaZ-plugins/releases/latest/download/plugins.json, picks the
package of its system, downloads releases/download/<release>/<file>, checks size and SHA-256 and unpacks
the single top folder <id>/ into its data folder.
"""
import hashlib
import json
import os
import re
import sys

PLUGINS = [
    # id, name, versions.env prefix, licence (SPDX), programs (without .exe)
    ("bowtie2", "Bowtie 2", "BOWTIE2", "GPL-3.0-or-later", ["bowtie2-align-s", "bowtie2-build-s"]),
    ("minimap2", "minimap2", "MINIMAP2", "MIT", ["minimap2"]),
    ("primer3", "Primer3", "PRIMER3", "GPL-2.0-or-later AND GPL-3.0-or-later", ["primer3_core"]),
]
TARGETS = {"windows-x86_64": ".zip", "linux-x86_64": ".tar.gz", "macos-universal": ".tar.gz"}


def read_versions(path):
    values = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^([A-Z0-9_]+)=(.*)$", line.strip())
            if m:
                values[m.group(1)] = m.group(2)
    return values


def describe(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return {"file": os.path.basename(path), "sha256": h.hexdigest(), "size": os.path.getsize(path)}


def main():
    dist, release = sys.argv[1], sys.argv[2]
    versions = read_versions(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "versions.env"))
    names = os.listdir(dist)
    plugins = []
    for pid, name, key, licence, programs in PLUGINS:
        version = versions[key + "_VERSION"]
        packages = {}
        for target, ext in TARGETS.items():
            file = f"{pid}-{version}-{target}{ext}"
            if file not in names:
                sys.exit(f"missing {file}")
            packages[target] = describe(os.path.join(dist, file))
        sources = [n for n in names if n.startswith(f"{pid}-{version}-source.")]
        if len(sources) != 1:
            sys.exit(f"expected one source archive of {pid}, found {sources}")
        plugins.append({
            "id": pid, "name": name, "version": version, "license": licence,
            "programs": programs, "packages": packages,
            "source": describe(os.path.join(dist, sources[0])),
        })
    json.dump({"format": 1, "release": release, "plugins": plugins}, sys.stdout, indent=2)
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
