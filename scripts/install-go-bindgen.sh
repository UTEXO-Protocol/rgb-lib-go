#!/usr/bin/env bash
set -euo pipefail

source_dir="${1:?usage: install-go-bindgen.sh SOURCE_UNIFFI_DIR [INSTALL_ROOT]}"
install_root="${2:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/rgb-go-bindgen}"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
generator_repo=https://github.com/kixelated/uniffi-bindgen-go.git
generator_rev=4f79e52bd8f518e5fa4d7acff9e586aee21e12a0

# Select from the resolved library dependency, not from the workflow input or
# a moving upstream branch. An unknown version must fail before generation.
uniffi_version=$(python3 - "$source_dir/Cargo.lock" <<'PY'
import sys, tomllib
with open(sys.argv[1], 'rb') as f:
    lock = tomllib.load(f)
versions = {p['version'] for p in lock['package'] if p['name'] == 'uniffi'}
if len(versions) != 1:
    raise SystemExit(f'Expected one resolved UniFFI version, found {sorted(versions)}')
print(versions.pop())
PY
)

echo "Library UniFFI: $uniffi_version; generator base: $generator_rev"
case "$uniffi_version" in
  0.32.0)
    cargo install --git "$generator_repo" --rev "$generator_rev" \
      --locked --root "$install_root" --force uniffi-bindgen-go
    ;;
  0.33.0)
    generator_dir=$(mktemp -d)
    trap 'rm -rf "$generator_dir"' EXIT
    git -C "$generator_dir" init --quiet
    git -C "$generator_dir" remote add origin "$generator_repo"
    git -C "$generator_dir" fetch --depth 1 origin "$generator_rev"
    git -C "$generator_dir" checkout --detach FETCH_HEAD
    git -C "$generator_dir" apply --check "$repo_dir/patches/uniffi-bindgen-go-0.33.patch"
    git -C "$generator_dir" apply "$repo_dir/patches/uniffi-bindgen-go-0.33.patch"
    # Ignore upstream's 1.91 toolchain file; use the same installed toolchain
    # as the native library build. All generator dependencies are locked.
    RUSTUP_TOOLCHAIN="${RUSTUP_TOOLCHAIN:-stable}" cargo install \
      --path "$generator_dir/bindgen" --locked --root "$install_root" --force
    ;;
  *)
    echo "Unsupported UniFFI version: $uniffi_version. Add and test a matching generator first." >&2
    exit 1
    ;;
esac

"$install_root/bin/uniffi-bindgen-go" --version
if [ -n "${GITHUB_PATH:-}" ]; then
  echo "$install_root/bin" >> "$GITHUB_PATH"
fi
