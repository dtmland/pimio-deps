#!/usr/bin/env python3
"""Make Qt's text metadata independent of its original build prefix."""
from pathlib import Path
import sys

prefix = Path(sys.argv[1])
old = "/home/qt/work/install"
for path in (prefix / "lib" / "pkgconfig").glob("*.pc"):
    text = path.read_text()
    text = text.replace(f"prefix={old}", "prefix=${pcfiledir}/../..")
    path.write_text(text)
for path in (prefix / "lib").glob("*.prl"):
    text = path.read_text()
    text = text.replace(f"{old}/lib", "$$[QT_INSTALL_LIBS]")
    path.write_text(text)
for path in (prefix / "lib").glob("*.la"):
    if old in path.read_text():
        raise SystemExit(f"Non-relocatable libtool metadata requires review: {path}")
