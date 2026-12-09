#!/usr/bin/env bash
set -euo pipefail

# Always execute a test binary. `go build` and packages with no test files do
# not exercise UniFFI's package initialization/checksum validation.
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_dir"
export CGO_ENABLED=1
export GOWORK=off
export CGO_LDFLAGS="-L${repo_dir}/lib -lrgblibuniffi"
export LD_LIBRARY_PATH="${repo_dir}/lib"
export DYLD_LIBRARY_PATH="${repo_dir}/lib"
go test -count=1 -v -run '^TestNativeLibraryLoad$' .
