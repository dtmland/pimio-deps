#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work="$root/qt-linux-work"
out="$root/qt-linux-dist"
manifest="$root/qt/linux-6.8.3-archives.tsv"
base=https://download.qt.io/online/qtsdkrepository
if [[ -e "$work" || -e "$out" ]]; then
    echo "Remove the previous qt-linux-work and qt-linux-dist directories first." >&2
    exit 1
fi
mkdir -p "$work/downloads" "$work/tree" "$out"

# Download and authenticate the complete set before extracting any archive.
while IFS=$'\t' read -r sha path; do
    [[ -z "$sha" || "$sha" == \#* ]] && continue
    [[ "$sha" =~ ^[0-9a-f]{64}$ && "$path" =~ ^linux_x64/[a-zA-Z0-9_./-]+\.7z$ && "$path" != *..* ]]
    file="$work/downloads/${path##*/}"
    [[ ! -e "$file" ]]
    curl --fail --location --retry 4 --proto '=https' --proto-redir '=https' \
        --output "$file" "$base/$path"
    printf '%s  %s\n' "$sha" "$file" | sha256sum --check --status
done < "$manifest"

source_file=qt-everywhere-src-6.8.3.tar.xz
curl --fail --location --retry 4 --proto '=https' --proto-redir '=https' \
    --output "$work/downloads/$source_file" \
    "https://download.qt.io/official_releases/qt/6.8/6.8.3/single/$source_file"
(cd "$work/downloads" && sha256sum --check "$root/qt/linux-source-6.8.3.sha256")

curl --fail --location --retry 4 --proto '=https' --proto-redir '=https' \
    --output "$work/downloads/ICU-LICENSE-73.2.txt" \
    "https://raw.githubusercontent.com/unicode-org/icu/680f521746a3bd6a86f25f25ee50a62d88b489cf/icu4c/LICENSE"
(cd "$work/downloads" && sha256sum --check "$root/qt/linux-icu-73.2-license.sha256")

prefix="$work/tree/6.8.3/gcc_64"
mkdir -p "$prefix/lib"
while IFS=$'\t' read -r sha path; do
    [[ -z "$sha" || "$sha" == \#* ]] && continue
    target="$prefix"
    [[ "${path##*/}" == *icu-linux-* ]] && target="$prefix/lib"
    7z x -y "-o$target" "$work/downloads/${path##*/}" >/dev/null
done < "$manifest"

test -x "$prefix/bin/qmake"
test -x "$prefix/bin/qtpaths"
# Qt resolves these paths relative to bin, so the bundle can be moved again.
printf '[Paths]\nPrefix=..\n' > "$prefix/bin/qt.conf"
python3 "$root/qt/relocate-linux.py" "$prefix"
mkdir -p "$work/tree/provenance"
cp "$manifest" "$work/tree/provenance/"
cp "$root/qt/linux-source-6.8.3.sha256" "$work/tree/provenance/"
cp "$root/qt/linux-icu-73.2-license.sha256" "$work/tree/provenance/"
cp "$root/qt/linux-NOTICE.txt" "$work/tree/provenance/NOTICE.txt"
python3 "$root/qt/source-notices.py" "$work/downloads/$source_file" "$work/tree/provenance/qt-source-notices"
find "$prefix/lib" -maxdepth 1 -name 'libicu*.so*' -printf '%f\n' | sort > "$work/tree/provenance/icu-libraries.txt"
for component in icudata icuuc icui18n; do
    file="$prefix/lib/lib${component}.so.73.2"
    if [[ ! -f "$file" || -L "$file" ]]; then
        echo "Unrecognized ICU binary version; audit its license and source before publishing: $file" >&2
        exit 1
    fi
done
cp "$work/downloads/ICU-LICENSE-73.2.txt" "$work/tree/provenance/ICU-LICENSE.txt"
printf 'ICU version inferred from versioned library filenames: 73.2\nSource: https://github.com/unicode-org/icu/tree/680f521746a3bd6a86f25f25ee50a62d88b489cf\n' \
    > "$work/tree/provenance/icu-source.txt"
printf 'builder-commit=%s\npimio-smoke-commit=%s\n' \
    "${GITHUB_SHA:-unknown}" f1cb7968791c524cbb4e8b40bdef9b00564edea2 \
    > "$work/tree/provenance/build.txt"

asset=qt-6.8.3-linux-x86_64-gcc_64.tar.gz
tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
    -C "$work/tree" -cf - . | gzip -n > "$out/$asset"
cp "$work/downloads/$source_file" "$out/"
(cd "$out" && sha256sum "$asset" "$source_file" > SHA256SUMS)
