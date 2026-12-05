#!/usr/bin/env bash
set -euo pipefail

platform="${1:-}"
case "$platform" in
    linux) repository="linux_x64" ;;
    windows) repository="windows_x86" ;;
    mac) repository="mac_x64" ;;
    *) echo "Usage: $0 [linux|windows|mac]" >&2; exit 2 ;;
esac

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
manifest="$script_dir/qt-archives-$platform.txt"
output="qt-6.8.3-$platform"
mkdir -- "$output"
archive_count=0
checksum_count=0

while IFS= read -r url || [[ -n "$url" ]]; do
    [[ -z "$url" || "$url" == \#* ]] && continue
    prefix="https://download.qt.io/online/qtsdkrepository/$repository/desktop/qt6_683/qt6_683/"
    if [[ "$url" == "$prefix"*".7z" ]]; then
        kind="archive"
    elif [[ "$url" == "$prefix"*".7z.sha1" ]]; then
        kind="checksum"
    else
        echo "Unexpected Qt archive URL for $platform: $url" >&2
        exit 1
    fi

    filename="${url##*/}"
    [[ ! -e "$output/$filename" ]] || {
        echo "Duplicate Qt download filename: $filename" >&2
        exit 1
    }
    echo "Downloading $filename"
    curl --fail --show-error --location --retry 4 --proto '=https' --proto-redir '=https' \
        --output "$output/$filename" "$url"
    if [[ "$kind" == "archive" ]]; then
        archive_count=$((archive_count + 1))
    else
        checksum_count=$((checksum_count + 1))
    fi
done < "$manifest"

if [[ "$archive_count" -eq 0 || "$checksum_count" -ne "$archive_count" ]]; then
    echo "Expected a SHA-1 sidecar for every archive in $manifest" >&2
    exit 1
fi

for archive in "$output"/*.7z; do
    checksum="$archive.sha1"
    [[ -f "$checksum" ]] || {
        echo "Missing SHA-1 sidecar: $checksum" >&2
        exit 1
    }

    expected="$(awk 'NR == 1 { print $1; exit }' "$checksum")"
    [[ "$expected" =~ ^[[:xdigit:]]{40}$ ]] || {
        echo "Invalid SHA-1 sidecar: $checksum" >&2
        exit 1
    }
    actual="$(sha1sum -- "$archive" | awk '{ print $1 }')"
    [[ "${expected,,}" == "$actual" ]] || {
        echo "SHA-1 mismatch for $archive" >&2
        exit 1
    }
    echo "Verified SHA-1 for ${archive##*/}"
done

(cd "$output" && sha256sum -- ./*.7z ./*.7z.sha1 > SHA256SUMS)
echo "Downloaded and verified $archive_count archives to $output"
