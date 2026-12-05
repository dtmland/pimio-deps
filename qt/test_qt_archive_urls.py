import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("qt-archive-urls.sh")

# Exercise the real aqt CLI and its metadata parser without network access.
SITE_CUSTOMIZE = """
import os
from aqt.archives import QtArchives
from aqt.exceptions import ArchiveDownloadError

def fixture(self, path, silent=False):
    if silent:
        return None
    if self.os_name == os.environ.get("FAIL_HOST"):
        raise ArchiveDownloadError("fixture failure")
    names = [
        (f"qt.qt6.683.{self.arch}", "qtbase.7z,qtdeclarative.7z"),
        (f"qt.qt6.683.addons.qtmultimedia.{self.arch}", "qtmultimedia.7z"),
        (f"qt.qt6.683.addons.qtimageformats.{self.arch}", "qtimageformats.7z"),
    ]
    return "<Updates>" + "".join(
        f"<PackageUpdate><Name>{name}</Name><Version>6.8.3-0-</Version>"
        f"<DownloadableArchives>{archives}</DownloadableArchives></PackageUpdate>"
        for name, archives in names
    ) + "</Updates>"

QtArchives._download_update_xml = fixture
"""


class ArchiveUrlsTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        Path(self.temp.name, "sitecustomize.py").write_text(SITE_CUSTOMIZE)
        self.env = os.environ.copy()
        self.env["PYTHON"] = sys.executable
        self.env["PYTHONPATH"] = os.pathsep.join(
            [self.temp.name, *filter(None, [self.env.get("PYTHONPATH", "")])]
        )
        self.env["QT_BASE_URL"] = "https://mirror.example/qt"

    def run_script(self, *args):
        return subprocess.run(
            ["bash", str(SCRIPT), *args], env=self.env, text=True, capture_output=True
        )

    def test_all_platforms_use_expected_archives(self):
        result = self.run_script("all")
        self.assertEqual(result.returncode, 0, result.stderr)
        sections = result.stdout.strip().split("\n\n")
        expected = [
            ("linux", "linux_x64", "linux_gcc_64"),
            ("windows", "windows_x86", "win64_msvc2022_64"),
            ("mac", "mac_x64", "clang_64"),
        ]
        self.assertEqual(len(sections), len(expected))
        for section, (host, repo, arch) in zip(sections, expected):
            lines = section.splitlines()
            self.assertEqual(lines[0], f"{host}:")
            self.assertEqual(len(lines), 5)
            for url in lines[1:]:
                self.assertTrue(url.startswith(f"https://mirror.example/qt/online/qtsdkrepository/{repo}/"))
                self.assertIn(arch, url)
            for archive in ("qtbase", "qtdeclarative", "qtmultimedia", "qtimageformats"):
                self.assertTrue(any(url.endswith(f"{archive}.7z") for url in lines[1:]))

    def test_failure_does_not_publish_partial_results(self):
        self.env["FAIL_HOST"] = "windows"
        result = self.run_script("all")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
        self.assertIn("Failed to locate XML data", result.stderr)

    def test_single_platform(self):
        result = self.run_script("windows")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(result.stdout.startswith("windows:\n"))
        self.assertNotIn("linux:", result.stdout)
        self.assertNotIn("mac:", result.stdout)

    def test_invalid_platform_is_rejected(self):
        result = self.run_script("invalid")
        self.assertEqual(result.returncode, 2)
        self.assertIn("Invalid platform", result.stderr)


if __name__ == "__main__":
    unittest.main()
