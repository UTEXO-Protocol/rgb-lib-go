#!/usr/bin/env bash
set -euo pipefail

# Makes the native build use bdk_electrum with our patch. It changes two files next to the bindings'
# manifest, Cargo.lock and .cargo/config.toml, so `cargo build --locked` fails if the patch is not used.
uniffi_dir="$(cd "${1:?usage: patch-bdk-electrum.sh SOURCE_UNIFFI_DIR}" && pwd)"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
crate_dir="$repo_dir/.build/bdk_electrum"
lock="$uniffi_dir/Cargo.lock"

lock_field() {
  awk -v field="$1" '
    /^\[\[package\]\]/ { found = 0 }
    $0 == "name = \"bdk_electrum\"" { found = 1 }
    found && $1 == field { gsub(/"/, "", $3); print $3 }' "$lock"
}

version="$(lock_field version)"
checksum="$(lock_field checksum)"
if [ -z "$checksum" ] && [ -d "$crate_dir" ] && [ -f "$uniffi_dir/.cargo/config.toml" ]; then
  echo "bdk_electrum $version is already patched"
  exit 0
fi

patch_file="$repo_dir/patches/bdk_electrum-$version.patch"
if [ -z "$checksum" ] || [ ! -f "$patch_file" ]; then
  echo "No patch for bdk_electrum '$version' (checksum '$checksum'): port patches/bdk_electrum-*.patch, or drop it if the release splits its batches. See patches/README.md." >&2
  exit 1
fi

download="$(mktemp -d)"
trap 'rm -rf "$download"' EXIT
curl -fsSL --retry 3 -o "$download/crate.tar.gz" \
  "https://static.crates.io/crates/bdk_electrum/bdk_electrum-$version.crate"
echo "$checksum  $download/crate.tar.gz" | shasum -a 256 -c -

rm -rf "$crate_dir"
mkdir -p "$crate_dir" "$uniffi_dir/.cargo"
tar -xzf "$download/crate.tar.gz" -C "$crate_dir" --strip-components 1
patch -d "$crate_dir" -p1 -F 0 < "$patch_file"

# A path dependency has no source and no checksum in the lock file.
awk '
  /^\[\[package\]\]/ { found = 0 }
  $0 == "name = \"bdk_electrum\"" { found = 1 }
  found && ($1 == "source" || $1 == "checksum") { next }
  { print }' "$lock" > "$download/Cargo.lock"
cp "$download/Cargo.lock" "$lock"
printf '[patch.crates-io]\nbdk_electrum = { path = "%s" }\n' "$crate_dir" > "$uniffi_dir/.cargo/config.toml"
echo "bdk_electrum $version patched in $crate_dir"
