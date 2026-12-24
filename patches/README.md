# UniFFI 0.33 Go generator compatibility

Base: [kixelated/uniffi-bindgen-go@4f79e52bd8f518e5fa4d7acff9e586aee21e12a0](https://github.com/kixelated/uniffi-bindgen-go/commit/4f79e52bd8f518e5fa4d7acff9e586aee21e12a0).

`uniffi-bindgen-go-0.33.patch` is a local compatibility port, not an upstream
0.33 release. The installer fetches the exact base, checks/applies the patch,
and builds with `--locked`.

Changes:

- Resolve the UniFFI crates to 0.33.0 and update the generator version.
- Keep only the generator workspace member; upstream's fixture workspace is
  tied to a different UniFFI revision and is not part of this release tool.
- Replace removed `BindingGenerator` / `GenerationSettings` APIs with local
  equivalents, use `CargoMetadataOptions`, and pass the source path to `load_cis`.
- Preserve the Go templates, contract-version checks and API checksum checks.

Scope: this port is tested against rgb-lib's UDL API at
`802e443514e42e273044d0ab8e8e30458391916f`; it is not a claim of support for
all new UniFFI 0.33 features. Library-load tests and native calls must pass
on every release platform before publishing. Replace this patch with an
upstream pinned revision when equivalent support is available and verified.

To update it, start from the base commit above, apply the patch, make changes,
regenerate the lock file, and export `git diff --binary`. Verify that the
patch still applies to a clean base and run the real native-load test.

# bdk_electrum: small batches of headers and Merkle proofs

`bdk_electrum-<version>.patch` applies to that release from crates.io.
`scripts/patch-bdk-electrum.sh` reads the version from the bindings'
`Cargo.lock`, checks the crate's checksum, applies the patch and points the
native build to the result. A version with no patch stops the build.

The release asks for all missing block headers in one batch and for all
missing Merkle proofs in another, with a proof repeated for every script its
transaction touches. Electrs answers a batch only when all of it is ready, and
rgb-lib waits at most 10 seconds, so a wallet with a long history cannot go
online.

Changes, all in `batch_fetch_anchors`:

- Ask for headers and proofs in batches of 25.
- Ask for each proof once.

Every proof is still checked against its block header.

`make test-electrum-patch` runs the test against a fake Electrum server. Drop
the patch when rgb-lib resolves a `bdk_electrum` release that does the same.

To port it to a new release: unpack the crate twice, make the changes in one
copy and export `diff -u a/src/bdk_electrum_client.rs b/src/bdk_electrum_client.rs`.
