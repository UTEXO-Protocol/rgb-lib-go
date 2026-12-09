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
