import unittest
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[3]
BUILD_YML = ROOT / ".github/workflows/build.yml"
SCRIPT = ROOT / ".github/scripts/check_release_artifacts.py"


def job_run_text(job):
    return "\n".join(
        step.get("run", "") for step in job.get("steps", []) if step.get("run")
    )


class ReleaseArtifactWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workflow = yaml.safe_load(BUILD_YML.read_text(encoding="utf-8"))

    def test_scanner_script_exists(self):
        self.assertTrue(SCRIPT.is_file())

    def test_macos_scans_the_app_bundle(self):
        text = job_run_text(self.workflow["jobs"]["Build_MacOS"])
        self.assertIn("check_release_artifacts.py", text)
        self.assertIn(
            "--app build/macos/Build/Products/Release/VeneraPC.app", text
        )

    def test_windows_scans_the_portable_zip(self):
        text = job_run_text(self.workflow["jobs"]["Build_Windows"])
        self.assertIn("check_release_artifacts.py", text)
        self.assertIn("--zip", text)
        self.assertIn("windows.zip", text)

    def test_linux_scans_extracted_appimage_for_both_architectures(self):
        for name in ("Build_Linux_x64", "Build_Linux_ARM64"):
            with self.subTest(job=name):
                text = job_run_text(self.workflow["jobs"][name])
                self.assertIn("check_release_artifacts.py", text)
                self.assertIn("--appimage-extract", text)
                self.assertIn("--dir", text)
                self.assertIn("squashfs-root", text)

    def test_linux_scans_deb_and_rpm_payloads_for_both_architectures(self):
        for name in ("Build_Linux_x64", "Build_Linux_ARM64"):
            with self.subTest(job=name):
                text = job_run_text(self.workflow["jobs"][name])
                self.assertIn("dpkg-deb -x", text)
                self.assertIn("rpm2cpio", text)
                self.assertIn("--dir", text)
                self.assertIn("check_release_artifacts.py", text)
                self.assertIn("::error::", text)


if __name__ == "__main__":
    unittest.main()
