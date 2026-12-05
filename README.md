# pimio-deps

This repository makes dependency downloads available as GitHub release assets
or temporary Actions artifacts. The workflows download upstream files or
archive source; they do not build or test them.

| Workflow | Published artifacts | Reviewed pins |
| --- | --- | --- |
| Linux Qt 6.8.3 | Nine original `.7z` archives, upstream `.sha1` sidecars and `SHA256SUMS` as release assets and a 30-day Actions artifact | [URL list](qt/qt-archives-linux.txt), [workflow](.github/workflows/qt-linux-download.yml) |
| Windows Qt 6.8.3 | Nine original `.7z` archives, upstream `.sha1` sidecars and `SHA256SUMS` as release assets and a 30-day Actions artifact | [URL list](qt/qt-archives-windows.txt), [workflow](.github/workflows/qt-windows-download.yml) |
| macOS Qt 6.8.3 | Seven original `.7z` archives, upstream `.sha1` sidecars and `SHA256SUMS` as release assets and a 30-day Actions artifact | [URL list](qt/qt-archives-mac.txt), [workflow](.github/workflows/qt-mac-download.yml) |
| Qt archive URL list | Resolved URLs as a 30-day Actions artifact | [workflow](.github/workflows/qt-archive-urls.yml) |
| Windows ExifTool | Original 13.64 x64 installer, portable 13.65 x64 ZIP and their `.sha256` files | [workflow](.github/workflows/exiftool-windows-x64.yml); installer checked against the [winget manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/o/OliverBetz/ExifTool/13.64/OliverBetz.ExifTool.installer.yaml), ZIP checksum generated at download time |
| Windows NASM 2.16.03 | Original x64 ZIP and its `.sha256` file | [workflow](.github/workflows/nasm-windows-x64.yml) |
| Visual Studio 17 Build Tools | Bootstrapper and its `.sha256` file | [workflow](.github/workflows/vs-build-tools.yml); upstream URL is not version-pinned |
| AOM v3.14.1 | Source tarball and its `.sha256` file | [workflow](.github/workflows/aom-source.yml); upstream tag checked against a pinned commit |

Qt's archives are installer components, not a ready-to-use SDK. Each Qt
download workflow publishes a platform-specific GitHub release and a temporary
Actions artifact. It downloads and checks each archive against Qt's adjacent
`.sha1` sidecar.
The SHA-1 sidecars come from the same server and do not independently
authenticate the downloads; generated `SHA256SUMS` files identify the archives
and sidecars for later comparisons. Previously published releases remain
available for consumers that depend on those formats. The Windows ExifTool
workflow publishes the 13.64 installer and `exiftool-13.65_64.zip` from
SourceForge for portable use after extraction. The ZIP's integrity is checked
and its generated SHA-256 is recorded in a `.sha256` sidecar, but that checksum
is not independently reviewed.
The Visual Studio bootstrapper is not an offline layout: installation downloads
additional components from Microsoft. Its URL can change between runs, and its
generated checksum identifies the downloaded bytes but does not independently
authenticate them. Review Microsoft's redistribution terms before publishing.

## Publishing

Review the upstream URLs, available independently reviewed checksums, source
and redistribution requirements before running a workflow from the Actions tab.
Release-publishing workflows should be run from `main`. A checksum mismatch
stops release publication; do not replace a failed checksum with one calculated
from the failed download. Each Qt platform workflow creates a new tag using the
platform, run ID and attempt. Never replace assets under an existing tag; if a
tag was created before a failure, leave it alone and use a new run.

Automated checks do not establish license compliance. Review and preserve
applicable notices and provide corresponding source as required. The Qt
[notice](qt/linux-NOTICE.txt) records unresolved source and license questions.
The ExifTool installer includes ExifTool and Strawberry Perl components; review
the [upstream distribution](https://oliverbetz.de/pages/Artikel/ExifTool-for-Windows),
[ExifTool source](https://downloads.sourceforge.net/project/exiftool/Image-ExifTool-13.64.tar.gz),
[Perl source](https://www.cpan.org/src/5.0/perl-5.32.1.tar.gz),
[Strawberry Perl components](https://strawberryperl.com/release-notes/5.32.1.1-64bit.html)
and [launcher source](https://oliverbetz.de/pages/Artikel/Portable-Perl-Applications)
and their licenses before redistribution.

## Inspecting Qt archive URLs

Run **List Qt archive URLs** from the Actions tab and select a desktop platform
or `all`. The run summary and downloadable `qt-archive-urls` workflow artifact
list URLs selected by aqtinstall 3.3.0 for Qt 6.8.3. To download and publish
the fixed platform URL lists, run **Download and publish Linux Qt archives**,
**Download and publish Windows Qt archives**, or **Download and publish macOS
Qt archives** from Actions. Each produces a GitHub release and 30-day artifact
with the archives, Qt `.sha1` sidecars, and a generated `SHA256SUMS` file. The
workflow verifies the `.sha1` values, which are fetched from the same server as
the archives and are not independent authenticity checks.

The URL list script can also be run locally with Python 3 and
`aqtinstall==3.3.0`:

```sh
bash qt/qt-archive-urls.sh [linux|windows|mac|all]
```

Set `QT_BASE_URL` to use a Qt repository mirror. The list is resolved from
upstream metadata at run time and can differ from the fixed lists used by the
download workflows. The downloader checks files against Qt's `.sha1` sidecars,
but those are fetched from the same server and do not independently establish
authenticity, source provenance, or license compliance.

## Consuming

For release assets, pin the release tag, exact asset name and SHA-256 together.
For example:

```sh
tag='<reviewed-release-tag>'
asset='<reviewed-asset-name>'
sha256='<reviewed-sha256>'
curl --fail --show-error --location --output "$asset" \
  "https://github.com/dtmland/pimio-deps/releases/download/$tag/$asset"
printf '%s  %s\n' "$sha256" "$asset" | sha256sum --check
```

Consumers are responsible for installing or assembling the downloaded
artifacts. Roll back by changing the tag, asset name and checksum together to
the previous release.
