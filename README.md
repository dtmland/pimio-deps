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
