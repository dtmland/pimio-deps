import hashlib
import os
from pathlib import Path
import subprocess
import sys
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
import os
from pathlib import Path
import sys

args = sys.argv[1:]
url = args[-1]
output = Path(args[args.index("--output") + 1])
if os.environ.get("FAIL_URL") and os.environ["FAIL_URL"] in url:
    sys.exit(22)
output.write_bytes(("fixture:" + url).encode())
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
                self.assertEqual(len(urls), expected_count)
                self.assertTrue(all(url.startswith("https://download.qt.io/") for url in urls))

                cwd = self.root / platform
                cwd.mkdir()
                result = self.run_script(platform, cwd)
                self.assertEqual(result.returncode, 0, result.stderr)

                output = cwd / f"qt-6.8.3-{platform}"
                files = {path.name for path in output.glob("*.7z")}
                expected_files = {url.rsplit("/", 1)[-1] for url in urls}
                self.assertEqual(files, expected_files)
                self.assertEqual(len(files), expected_count)
                self.assertEqual(len((output / "SHA256SUMS").read_text().splitlines()), expected_count)

                for url in urls:
                    name = url.rsplit("/", 1)[-1]
                    expected = hashlib.sha256(("fixture:" + url).encode()).hexdigest()
                    self.assertEqual(hashlib.sha256((output / name).read_bytes()).hexdigest(), expected)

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

    def test_unknown_platform_is_rejected(self):
        result = self.run_script("all", self.root)
        self.assertEqual(result.returncode, 2)
        self.assertIn("Usage:", result.stderr)


if __name__ == "__main__":
    unittest.main()
