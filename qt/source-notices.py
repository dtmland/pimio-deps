#!/usr/bin/env python3
"""Copy license and attribution files from the verified Qt source archive."""
from pathlib import Path, PurePosixPath
import shutil
import sys
import tarfile

destination = Path(sys.argv[2])
count = 0
with tarfile.open(sys.argv[1], "r|xz") as archive:
    for member in archive:
        path = PurePosixPath(member.name)
        if not member.isfile() or path.is_absolute() or ".." in path.parts:
            continue
        name = path.name.lower()
        if (name.startswith(("license", "copying", "copyright"))
                or name == "qt_attribution.json"):
            target = destination.joinpath(*path.parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.extractfile(member) as source, target.open("wb") as output:
                shutil.copyfileobj(source, output)
            count += 1
if not count:
    raise SystemExit("Qt source archive contained no license or attribution files")
