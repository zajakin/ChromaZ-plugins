# ChromaZ plugins

Ready-to-run builds of the external programs that [ChromaZ](https://github.com/zajakin/ChromaZ) can use:

| Plugin | Version | Licence | Used in ChromaZ for |
|---|---|---|---|
| [Bowtie 2](https://github.com/BenLangmead/bowtie2) | 2.5.5 | GPL-3.0-or-later | aligning reads to a reference |
| [minimap2](https://github.com/lh3/minimap2) | 2.31 | MIT | aligning long reads and contigs to a reference |
| [Primer3](https://github.com/primer3-org/primer3) | 2.6.1 | GPL-2.0-or-later (Amplicon3: GPL-3.0-or-later) | primer design |

Each release has every plugin for Windows (x86_64), Linux (x86_64, glibc 2.35 or newer) and macOS
(universal: Apple silicon and Intel, macOS 11 or newer).

## Installing

In ChromaZ: **Tools → External Tools → Download**. ChromaZ takes the package for your system from the
latest release, checks its SHA-256 and unpacks it into its data folder (in the portable version: the
`Data` folder next to the program). Nothing is installed into the system and no administrator rights
are needed.

By hand: download `<plugin>-<version>-<system>.zip` / `.tar.gz` from
[Releases](https://github.com/zajakin/ChromaZ-plugins/releases) and unpack it into ChromaZ's data folder
or next to the ChromaZ program, so that the plugin folder (`bowtie2`, `minimap2` or `primer3`) lies
there.

## How the packages are made

All programs are built by GitHub Actions ([build.yml](.github/workflows/build.yml)) from the unmodified
upstream sources, whose versions and SHA-256 checksums are pinned in [versions.env](versions.env):

- Linux: native build on Ubuntu 22.04; libstdc++, libgcc and zlib are linked in, glibc stays dynamic;
- Windows: cross build with mingw-w64 on Debian, linked statically, then tested on Windows;
- macOS: native builds on Apple silicon and Intel runners, joined with `lipo`, signed ad hoc.

Every build runs a small alignment and a primer design ([smoke-test.sh](scripts/smoke-test.sh)) before
it is packed. Each release also contains the source archives of exactly the built versions
(`<plugin>-<version>-source.*`; Bowtie 2 with its git submodules) and `plugins.json`, the list with the
checksums that ChromaZ reads.

To build locally (Linux example):

```bash
scripts/fetch-sources.sh work
scripts/build.sh linux-x86_64 work
scripts/smoke-test.sh work/stage/linux-x86_64
scripts/pack.sh linux-x86_64 work local
```

## Making a release

1. Change the versions and checksums in `versions.env` if a program has a new version.
2. Push a tag named after the date, for example `2026.12`. When all builds pass their smoke tests, the
   workflow publishes the release. ChromaZ reads `releases/latest/download/plugins.json`, so it offers
   the new packages at once.

## Licences

The scripts of this repository are under the [MIT licence](LICENSE). The programs keep their own
licences; each package contains their texts, and the Windows packages also contain the copyright notices
of the MinGW-w64 runtime linked into the programs.
