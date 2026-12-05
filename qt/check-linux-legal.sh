#!/usr/bin/env bash
set -euo pipefail
archive=$1
source_archive=$2
(cd "$(dirname "$source_archive")" && sha256sum --check "$GITHUB_WORKSPACE/qt/linux-source-6.8.3.sha256")
python3 - "$archive" <<'PY'
import sys
import tarfile

with tarfile.open(sys.argv[1], "r:gz") as bundle:
    files = {member.name.removeprefix("./") for member in bundle
             if member.isfile() and member.size > 0}
required = {"provenance/ICU-LICENSE.txt", "provenance/icu-libraries.txt",
            "provenance/icu-source.txt", "provenance/NOTICE.txt",
            "provenance/linux-source-6.8.3.sha256",
            "provenance/linux-icu-73.2-license.sha256"}
missing = sorted(required - files)
if not any(p.startswith("provenance/qt-source-notices/") and
           p.rsplit("/", 1)[-1].lower().startswith("license") for p in files):
    missing.append("Qt source licenses")
if not any(p.startswith("provenance/qt-source-notices/") and
           p.endswith("/qt_attribution.json") for p in files):
    missing.append("Qt source attributions")
if missing:
    print("Missing license/source files: " + ", ".join(missing), file=sys.stderr)
    sys.exit(1)
PY
# The protected environment's reviewer must separately approve source identity,
# ICU version and notice coverage; these checks only establish file presence.
