#!/usr/bin/env python3
"""Extract the pinned Windows installer and package its complete payload."""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path


class HTTPSRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith("https://"):
            raise RuntimeError("Installer redirect did not use HTTPS")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    manifest_path = Path("manifests/exiftool-windows-x64.json")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    work = Path("exiftool-build")
    if work.exists():
        raise RuntimeError(f"Refusing to overwrite {work}")
    work.mkdir()
    installer = work / "installer.exe"
    if not manifest["installer_url"].startswith("https://"):
        raise RuntimeError("Installer URL must use HTTPS")
    request = urllib.request.Request(manifest["installer_url"], headers={"User-Agent": "pimio-deps"})
    opener = urllib.request.build_opener(HTTPSRedirectHandler())
    with opener.open(request, timeout=120) as response:
        if not response.url.startswith("https://"):
            raise RuntimeError("Installer redirect did not use HTTPS")
        with installer.open("wb") as target:
            shutil.copyfileobj(response, target)
    if digest(installer) != manifest["installer_sha256"]:
        raise RuntimeError("Installer SHA256 mismatch; refusing to extract")

    extracted = work / "extracted"
    subprocess.run(
        ["innoextract", "--extract", "--test", "--no-extract-unknown",
         "--output-dir", str(extracted), str(installer)],
        check=True,
    )
    app = extracted / "app"
    if not (app / "exiftool.exe").is_file() or not (app / "exiftool_files").is_dir():
        raise RuntimeError("Unexpected installer layout: exiftool.exe or exiftool_files missing")
    if not any(p.name.lower() == "perl.exe" for p in (app / "exiftool_files").rglob("*")):
        raise RuntimeError("Bundled Perl executable missing")

    license_files = [p for p in extracted.rglob("*") if p.is_file() and p.name.lower() == "license"]
    strawberry = [p for p in extracted.rglob("*") if p.is_file() and p.name.lower() == "licenses_strawberry_perl.zip"]
    if not license_files or not all(p.stat().st_size for p in license_files) or len(strawberry) != 1:
        raise RuntimeError("Missing ExifTool LICENSE or Strawberry Perl license archive")
    with zipfile.ZipFile(strawberry[0]) as licenses:
        license_members = [p.filename for p in licenses.infolist() if not p.is_dir()]
        if not license_members or licenses.testzip():
            raise RuntimeError("Strawberry Perl license archive is empty or corrupt")

    extractor_commit = os.environ.get("INNOEXTRACT_SOURCE_COMMIT")
    if not extractor_commit:
        raise RuntimeError("INNOEXTRACT_SOURCE_COMMIT must identify the pinned extractor source")
    output = Path("dist")
    output.mkdir(exist_ok=False)
    archive = output / manifest["archive"]
    extractor_version = subprocess.check_output(["innoextract", "--version"], text=True).splitlines()[0]
    provenance = {
        **manifest,
        "extraction": extractor_version,
        "extraction_source_commit": extractor_commit,
        "source": "Files extracted from the checksum-verified upstream Inno Setup installer; app contents are at ZIP root. Other extracted installer files are under upstream-installer-extra.",
        "strawberry_license_archive_members": license_members,
        "extracted_files": {
            p.relative_to(extracted).as_posix(): digest(p)
            for p in sorted(extracted.rglob("*")) if p.is_file() and not p.is_symlink()
        },
    }
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
        for path in sorted(extracted.rglob("*")):
            if path.is_symlink():
                raise RuntimeError(f"Unexpected symlink in installer payload: {path}")
            if not path.is_file():
                continue
            relative = path.relative_to(extracted)
            name = Path(*relative.parts[1:]) if relative.parts[0] == "app" else Path("upstream-installer-extra") / relative
            if name.as_posix().lower() == "pimio-provenance.json":
                raise RuntimeError("Installer payload conflicts with provenance file")
            bundle.write(path, name.as_posix())
        bundle.writestr("PIMIO-PROVENANCE.json", json.dumps(provenance, indent=2) + "\n")
    (output / (archive.name + ".sha256")).write_text(
        f"{digest(archive)}  {archive.name}\n", encoding="ascii"
    )
    print(f"Created {archive}")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"Build failed: {error}", file=sys.stderr)
        sys.exit(1)
