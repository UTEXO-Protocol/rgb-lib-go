# RGB Go Bindings — Build Instructions

This branch builds native libraries from the public
[RGB-Tools/rgb-lib](https://github.com/RGB-Tools/rgb-lib) submodule.

## Prerequisites

- Rust stable (the 0.33 source requires Rust 1.94+), Cargo, C compiler
- Go 1.22+, Python 3.11+, Git
- Access to the public Git dependencies pinned in the source lock file

## Local build and load test

```bash
git clone --branch release/upstream --recurse-submodules https://github.com/UTEXO-Protocol/rgb-lib-go.git
cd rgb-lib-go
git -C rgb-lib fetch origin 802e443514e42e273044d0ab8e8e30458391916f
git -C rgb-lib checkout 802e443514e42e273044d0ab8e8e30458391916f
make build-lib   # patches bdk_electrum, then cargo build --release --locked
make generate    # selects the generator from the resolved UniFFI version
make build       # compile Go package
make test-load   # execute initialization/checksums and native calls
```

`go build` alone does not execute UniFFI checksum checks. `make test-load`
uses fresh test execution (`-count=1`), local native libraries, regtest keys,
and no wallet or network services. Never use a load failure as a reason to
turn off checksum validation.

The installer supports UniFFI 0.32.0 and 0.33.0; unknown versions fail.
See [patch provenance](patches/README.md) for the maintained 0.33 port.

## Release

Pushing this preparation branch does not publish a release. Merge it into
`release/upstream`, then manually dispatch `release.yml` from that branch
with `source_sha` and an unused `tag`. See [RUNBOOK.md](RUNBOOK.md).

The workflow builds all three native libraries, runs load tests on matching
Linux amd64, Linux arm64 and macOS arm64 runners, and only then commits and
tags the result. A final job tests the exact published tag and its assets.
