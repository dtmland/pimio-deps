import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


QT_DIR = Path(__file__).parent
SCRIPT = QT_DIR / "download-archives.sh"
EXPECTED_COUNTS = {"linux": 9, "windows": 9, "mac": 7}


class DownloadArchivesTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        fake_bin = self.root / "bin"
        fake_bin.mkdir()
        curl = fake_bin / "curl"
        curl.write_text(
            """#!/usr/bin/env python3
import hashlib
import os
from pathlib import Path
import sys

args = sys.argv[1:]
url = args[-1]
output = Path(args[args.index("--output") + 1])
if os.environ.get("FAIL_URL") and os.environ["FAIL_URL"] in url:
    sys.exit(22)
archive_url = url.removesuffix(".sha1")
payload = ("fixture:" + archive_url).encode()
if url.endswith(".sha1"):
    digest = hashlib.sha1(payload).hexdigest()
    if os.environ.get("BAD_CHECKSUM"):
        digest = "0" * 40
    output.write_text(f"{digest}  {archive_url.rsplit('/', 1)[-1]}\\n")
else:
    output.write_bytes(payload)
"""
        )
        curl.chmod(0o755)
        self.env = os.environ.copy()
        self.env["PATH"] = os.pathsep.join([str(fake_bin), self.env["PATH"]])

    def run_script(self, platform, cwd, env=None):
        return subprocess.run(
            ["bash", str(SCRIPT), platform],
            cwd=cwd,
            env=env or self.env,
            text=True,
            capture_output=True,
        )

    def test_downloads_each_pinned_platform_list_and_writes_checksums(self):
        for platform, expected_count in EXPECTED_COUNTS.items():
            with self.subTest(platform=platform):
                urls = (QT_DIR / f"qt-archives-{platform}.txt").read_text().splitlines()
                self.assertEqual(len(urls), expected_count * 2)
                self.assertTrue(all(url.startswith("https://download.qt.io/") for url in urls))
                for archive_url, checksum_url in zip(urls[::2], urls[1::2]):
                    self.assertFalse(archive_url.endswith(".sha1"))
                    self.assertEqual(checksum_url, archive_url + ".sha1")

                cwd = self.root / platform
                cwd.mkdir()
                result = self.run_script(platform, cwd)
                self.assertEqual(result.returncode, 0, result.stderr)

                output = cwd / f"qt-6.8.3-{platform}"
                files = {path.name for path in output.glob("*.7z")}
                sidecars = {path.name for path in output.glob("*.7z.sha1")}
                expected_files = {url.rsplit("/", 1)[-1] for url in urls[::2]}
                expected_sidecars = {url.rsplit("/", 1)[-1] for url in urls[1::2]}
                self.assertEqual(files, expected_files)
                self.assertEqual(sidecars, expected_sidecars)
                self.assertEqual(len(files), expected_count)
                self.assertEqual(
                    len((output / "SHA256SUMS").read_text().splitlines()),
                    expected_count * 2,
                )

                for url in urls[::2]:
                    name = url.rsplit("/", 1)[-1]
                    payload = ("fixture:" + url).encode()
                    expected = hashlib.sha256(payload).hexdigest()
                    self.assertEqual(hashlib.sha256((output / name).read_bytes()).hexdigest(), expected)
                    checksum = (output / f"{name}.sha1").read_text().split()[0]
                    self.assertEqual(checksum, hashlib.sha1(payload).hexdigest())

                for line in (output / "SHA256SUMS").read_text().splitlines():
                    digest, filename = line.split(maxsplit=1)
                    path = output / filename.removeprefix("./")
                    self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), digest)

    def test_failed_download_fails_without_checksum_manifest(self):
        platform = "linux"
        urls = (QT_DIR / "qt-archives-linux.txt").read_text().splitlines()
        cwd = self.root / platform
        cwd.mkdir()
        env = self.env.copy()
        env["FAIL_URL"] = urls[1].rsplit("/", 1)[-1]

        result = self.run_script(platform, cwd, env)

        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((cwd / "qt-6.8.3-linux" / "SHA256SUMS").exists())

    def test_checksum_mismatch_fails_without_checksum_manifest(self):
        cwd = self.root / "linux-mismatch"
        cwd.mkdir()
        env = self.env.copy()
        env["BAD_CHECKSUM"] = "1"

        result = self.run_script("linux", cwd, env)

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("SHA-1 mismatch", result.stderr)
        self.assertFalse((cwd / "qt-6.8.3-linux" / "SHA256SUMS").exists())

    def test_unknown_platform_is_rejected(self):
        result = self.run_script("all", self.root)
        self.assertEqual(result.returncode, 2)
        self.assertIn("Usage:", result.stderr)


if __name__ == "__main__":
    unittest.main()
