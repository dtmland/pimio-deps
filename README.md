# pimio-deps

This repository publishes pinned dependency bundles for environments that can
reach GitHub but not the original download hosts. It does not choose dependency
versions for downstream projects: pimio owns its Qt pins and libumm owns its
ExifTool pin. Publishing a bundle and adopting it downstream are separate
changes.

## Publishing principles

- Mirror only the artifacts needed by consumers. If the required platform
  binary is already available from a GitHub release, pin that release directly
  instead. A source repository alone is not a substitute for a required binary.
- Review the manifest and redistribution requirements before publishing.
  Downloads must match reviewed SHA-256 values before they are unpacked. Do not
  replace a failed checksum with one calculated from the failed download.
- Test the final bundle, not just its upstream inputs. Publication must be
  blocked if integrity checks or platform smoke tests fail.
- Release assets are immutable: never replace an asset under an existing tag.
  Changes in bytes require a new tag or bundle revision. Keep previous releases
  available for consumers that have pinned them.
- Legal review is a release gate; automated checks cannot establish license
  compliance. Preserve applicable notices and provide corresponding source as
  required by the licenses of the packaged binaries and their dependencies.

## Initial bundles

| Bundle | Upstream selection | Reviewed inputs | Release asset |
| --- | --- | --- | --- |
| Linux x86-64 Qt SDK | Qt 6.8.3, `gcc_64`, `qtmultimedia` and `qtimageformats` | `qt/linux-6.8.3-archives.tsv` | `qt-6.8.3-linux-x86_64-gcc_64.tar.gz` |
| Windows x64 ExifTool | Oliver Betz ExifTool 13.64 installer as pinned by winget | `manifests/exiftool-windows-x64.json` | `exiftool-13.64-windows-x64.zip` |

The Qt workflow checks the archived SDK in a clean Linux container by building
a pinned pimio revision with Qt download hosts blocked. The Windows workflow
checks the final ZIP in a separate Windows job, restricting `PATH` to Windows
system directories and reading metadata with the bundled runtime. Both
workflows generate a SHA-256 file for the release asset; the upstream hashes
authenticate inputs, not the resulting repackaged bundle.

## Publish a revision

After merging the reviewed manifest and workflow changes into `main`, run the
appropriate workflow from the GitHub Actions tab on `main`. For the Qt
workflow, configure the `qt-linux-release` environment with required
reviewers, supply a new tag such as `qt-linux-6.8.3-1`, and confirm the legal
review. For ExifTool, configure the `exiftool-release` environment with required
reviewers; its workflow generates a unique tag containing its run ID and
attempt. Environment reviewers must check the corresponding source and
notices; the automated file checks do not replace this review. The workflows
verify their inputs and test the packaged output before creating a release. A
failure must be investigated rather than bypassed; if a tag was created before
a later failure, leave it alone and use a new revision.

The Qt container blocks known Qt download hosts during the build but does not
enforce GitHub-only egress. The workflow verifies a public GitHub release
download on a runner after publication; cloud-agent access should also be
checked from the intended environment.

Record the release tag, exact asset name, and published SHA-256 when proposing
downstream adoption. The checksum is for the bytes produced by that specific
run, so it must not be guessed from an upstream installer or archive checksum.

## Consume a pinned bundle

For Linux, replace the placeholders below with values from a reviewed release
and its checksum file. `curl --location` is required because GitHub redirects
release downloads to its asset host.

```sh
tag='qt-linux-6.8.3-1'
asset='qt-6.8.3-linux-x86_64-gcc_64.tar.gz'
sha256='<reviewed-sha256>'
curl --fail --location --output "$asset" \
  "https://github.com/dtmland/pimio-deps/releases/download/$tag/$asset"
printf '%s  %s\n' "$sha256" "$asset" | sha256sum --check
mkdir -p Qt
tar -xzf "$asset" -C Qt
export CMAKE_PREFIX_PATH="$PWD/Qt/6.8.3/gcc_64"
```

For Windows, pin the corresponding ExifTool release tag, ZIP name and digest
in the consumer's configuration. Verify the SHA-256 with `Get-FileHash` before
extracting, and keep `exiftool.exe` together with its `exiftool_files`
directory. The bundle contains its own runtime; do not install Perl separately.

## Adding or updating a dependency

1. Establish which consumer owns the version and the precise platform,
   architecture and features it needs. First check whether that exact binary
   can be pinned from an existing GitHub release.
2. In a reviewed change, record upstream URLs, versions, architecture, expected
   SHA-256 digests, provenance, licenses, notices and corresponding source.
   Verify digests independently against a trustworthy upstream or reviewed
   reference; a digest obtained only from the same untrusted download is not
   an integrity check.
3. Add a workflow that verifies every input before use, packages the necessary
   files and notices, and tests the resulting bundle on the target platform.
   Exercise it in a clean environment with no dependency on the original host.
4. Publish a new revision only after review and successful checks. Record the
   generated bundle SHA-256 and provenance with the release.
5. In a separate consumer change, pin the explicit release tag, asset name and
   SHA-256. Verify the digest before extracting or executing the download.

## Rollback

Roll back by changing the consumer's tag, asset name and SHA-256 together to
the last known-good release. Do not mutate or republish the old asset. If a
bundle must be withdrawn, coordinate with consumers before removing it and
publish a replacement under a new revision.
