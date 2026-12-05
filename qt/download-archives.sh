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
count=0

while IFS= read -r url || [[ -n "$url" ]]; do
    [[ -z "$url" || "$url" == \#* ]] && continue
    prefix="https://download.qt.io/online/qtsdkrepository/$repository/desktop/qt6_683/qt6_683/"
    [[ "$url" == "$prefix"* && "$url" == *.7z ]] || {
        echo "Unexpected Qt archive URL for $platform: $url" >&2
        exit 1
    }

    archive="${url##*/}"
    [[ ! -e "$output/$archive" ]] || {
        echo "Duplicate Qt archive filename: $archive" >&2
        exit 1
    }
    echo "Downloading $archive"
    curl --fail --show-error --location --retry 4 --proto '=https' --proto-redir '=https' \
        --output "$output/$archive" "$url"
    count=$((count + 1))
done < "$manifest"

if [[ "$count" -eq 0 ]]; then
    echo "No archive URLs found in $manifest" >&2
    exit 1
fi

(cd "$output" && sha256sum -- ./*.7z > SHA256SUMS)
echo "Downloaded $count archives to $output"
