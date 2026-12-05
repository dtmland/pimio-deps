#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work="$root/qt-linux-work"
out="$root/qt-linux-dist"
manifest="$root/qt/linux-6.8.3-archives.tsv"
base=https://download.qt.io/online/qtsdkrepository
rm -rf "$work" "$out"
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

while IFS=$'\t' read -r sha path; do
    [[ -z "$sha" || "$sha" == \#* ]] && continue
    7z x -y "-o$work/tree" "$work/downloads/${path##*/}" >/dev/null
done < "$manifest"

prefix="$work/tree/6.8.3/gcc_64"
test -x "$prefix/bin/qmake"
test -x "$prefix/bin/qtpaths"
# Qt resolves these paths relative to bin, so the bundle can be moved again.
printf '[Paths]\nPrefix=..\n' > "$prefix/bin/qt.conf"
python3 "$root/qt/relocate-linux.py" "$prefix"
mkdir -p "$work/tree/provenance"
cp "$manifest" "$work/tree/provenance/"
cp "$root/qt/linux-NOTICE.txt" "$work/tree/provenance/NOTICE.txt"
printf 'builder-commit=%s\npimio-smoke-commit=%s\n' \
    "${GITHUB_SHA:-unknown}" f1cb7968791c524cbb4e8b40bdef9b00564edea2 \
    > "$work/tree/provenance/build.txt"

asset=qt-6.8.3-linux-x86_64-gcc_64.tar.gz
tar --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner \
    -C "$work/tree" -cf - . | gzip -n > "$out/$asset"
(cd "$out" && sha256sum "$asset" > SHA256SUMS)
