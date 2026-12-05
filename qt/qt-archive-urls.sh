#!/usr/bin/env bash
# List archives selected by aqtinstall for Qt 6.8.3 desktop installations.
# Requires Python 3 and aqtinstall 3.3.0.
# Usage: bash qt/qt-archive-urls.sh [linux|windows|mac|all]
# QT_BASE_URL may be set to a Qt repository mirror.
set -euo pipefail

platform="${1:-all}"
if [ "$#" -gt 1 ]; then
    echo "Usage: $0 [linux|windows|mac|all]" >&2
    exit 2
fi
case "$platform" in
    linux|windows|mac|all) ;;
    *) echo "Invalid platform: $platform" >&2; exit 2 ;;
esac

python="${PYTHON:-python3}"
base="${QT_BASE_URL:-https://download.qt.io}"
version=6.8.3
if ! "$python" -c 'from importlib.metadata import version; import sys; sys.exit(version("aqtinstall") != "3.3.0")' 2>/dev/null; then
    echo "Requires aqtinstall 3.3.0 for $python. Install with: $python -m pip install 'aqtinstall==3.3.0'" >&2
    exit 1
fi

workdir="$(mktemp -d)"
trap 'rm -rf -- "$workdir"' EXIT

resolve() {
    local host="$1" arch="$2" log="$workdir/$1.log"
    if ! (cd "$workdir" && "$python" -m aqt install-qt "$host" desktop "$version" "$arch" \
        --modules qtmultimedia qtimageformats --base "$base" --dry-run) >"$log" 2>&1; then
        cat "$log" >&2
        return 1
    fi
    "$python" - "$host" "$base" "$log" <<'PY'
import re
import sys
from urllib.parse import urljoin, urlsplit

host, base, path = sys.argv[1:]
with open(path, encoding="utf-8") as file:
    lines = file.read().splitlines()
archives = []
totals = []
for line in lines:
    match = re.search(r"(?:^|:\s+)\s*-\s+[^:]+:\s+(\S+)", line)
    if match:
        archives.append(match.group(1))
    match = re.search(r"Total packages:\s*(\d+)", line)
    if match:
        totals.append(int(match.group(1)))
if len(totals) != 1 or totals[0] == 0 or totals[0] != len(archives):
    print(f"{host}: could not parse complete aqt dry-run output", file=sys.stderr)
    print("\n".join(lines), file=sys.stderr)
    sys.exit(1)
if urlsplit(base).scheme not in ("http", "https") or not urlsplit(base).netloc:
    sys.exit("QT_BASE_URL must be an HTTP(S) URL")
print(f"{host}:")
for archive in archives:
    url = urljoin(base.rstrip("/") + "/", archive)
    if urlsplit(url).scheme not in ("http", "https") or not urlsplit(url).netloc:
        sys.exit(f"Invalid archive URL: {url}")
    print(url)
print()
PY
}

case "$platform" in
    linux) resolve linux linux_gcc_64 ;;
    windows) resolve windows win64_msvc2022_64 ;;
    mac) resolve mac clang_64 ;;
    all)
        resolve linux linux_gcc_64 >"$workdir/results"
        resolve windows win64_msvc2022_64 >>"$workdir/results"
        resolve mac clang_64 >>"$workdir/results"
        cat "$workdir/results"
        ;;
esac
