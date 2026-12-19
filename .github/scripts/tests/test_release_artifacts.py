import contextlib
import importlib.util
import io
import tempfile
import unittest
import zipfile
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[1] / "check_release_artifacts.py"
spec = importlib.util.spec_from_file_location("check_release_artifacts", SCRIPT)
artifacts = importlib.util.module_from_spec(spec)
spec.loader.exec_module(artifacts)


class CheckReleaseArtifactsTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)

    def run_main(self, args):
        # Expected-failure cases still emit GitHub workflow commands; keep them
        # inside the test so the Actions runner does not read them as annotations.
        with (
            contextlib.redirect_stdout(io.StringIO()),
            contextlib.redirect_stderr(io.StringIO()),
        ):
            return artifacts.main(args)

    def make_app(self):
        bundle = self.root / "VeneraPC.app"
        (bundle / "Contents/MacOS").mkdir(parents=True)
        (bundle / "Contents/MacOS/VeneraPC").write_bytes(b"binary")
        (bundle / "Contents/Frameworks/App.framework/Resources").mkdir(
            parents=True
        )
        (
            bundle / "Contents/Frameworks/App.framework/Resources/flutter_assets"
        ).mkdir(parents=True)
        return bundle

    def test_clean_app_bundle_passes(self):
        bundle = self.make_app()

        self.assertEqual(artifacts.scan_directory(bundle), [])
        self.assertEqual(self.run_main(["--app", str(bundle)]), 0)

    def test_empty_directory_passes(self):
        empty = self.root / "empty"
        empty.mkdir()

        self.assertEqual(artifacts.scan_directory(empty), [])
        self.assertEqual(self.run_main(["--dir", str(empty)]), 0)

    def test_injected_user_data_file_fails(self):
        bundle = self.make_app()
        planted = bundle / "Contents/Frameworks/App.framework/appdata.json"
        planted.write_text("{}", encoding="utf-8")

        self.assertEqual(artifacts.scan_directory(bundle), [str(planted)])
        self.assertEqual(self.run_main(["--app", str(bundle)]), 1)

    def test_every_forbidden_file_name_is_rejected(self):
        for name in sorted(artifacts.FORBIDDEN_FILES):
            with self.subTest(name=name):
                bundle = self.root / f"app-{name}"
                bundle.mkdir()
                (bundle / name).write_text("{}", encoding="utf-8")

                self.assertEqual(self.run_main(["--app", str(bundle)]), 1)

    def test_every_forbidden_directory_name_is_rejected(self):
        for name in sorted(artifacts.FORBIDDEN_DIRECTORIES):
            with self.subTest(name=name):
                bundle = self.root / f"app-dir-{name}"
                (bundle / "Contents" / name).mkdir(parents=True)
                (bundle / "Contents" / name / "entry.txt").write_text(
                    "x", encoding="utf-8"
                )

                self.assertEqual(self.run_main(["--app", str(bundle)]), 1)

    def test_real_user_data_snapshot_is_rejected(self):
        bundle = self.root / "VeneraPC.app"
        data = bundle / "Contents/Frameworks/App.framework"
        data.mkdir(parents=True)
        for name in (
            "cache.db",
            "cookie.db",
            "local_favorite.db",
            "logs.txt",
        ):
            (data / name).write_text("x", encoding="utf-8")
        for name in ("comic_source", "local", "window_placement"):
            (data / name).mkdir()
            (data / name / "x").write_text("x", encoding="utf-8")

        violations = artifacts.scan_directory(bundle)
        expected = {str(data / name) for name in (
            "cache.db",
            "cookie.db",
            "local_favorite.db",
            "logs.txt",
            "comic_source",
            "local",
            "window_placement",
        )}
        self.assertEqual(set(violations), expected)
        self.assertEqual(self.run_main(["--app", str(bundle)]), 1)

    def test_clean_app_resource_directory_passes(self):
        bundle = self.root / "VeneraPC.app"
        (bundle / "Contents/Resources").mkdir(parents=True)
        (bundle / "Contents/Resources/Assets.car").write_bytes(b"car")
        (bundle / "Contents/Resources/AppIcon.icns").write_bytes(b"icns")
        framework = bundle / "Contents/Frameworks/App.framework/Versions/A"
        framework.mkdir(parents=True)
        (framework / "App").write_bytes(b"binary")
        assets = framework / "Resources/flutter_assets/assets"
        assets.mkdir(parents=True)
        (assets / "logo.png").write_bytes(b"png")
        (bundle / "Contents/MacOS").mkdir(parents=True)
        (bundle / "Contents/MacOS/VeneraPC").write_bytes(b"binary")

        self.assertEqual(artifacts.scan_directory(bundle), [])
        self.assertEqual(self.run_main(["--app", str(bundle)]), 0)

    def test_injected_sources_directory_fails(self):
        bundle = self.make_app()
        sources = bundle / "Contents/Resources/sources"
        sources.mkdir(parents=True)
        (sources / "source.js").write_text("//", encoding="utf-8")

        self.assertEqual(artifacts.scan_directory(bundle), [str(sources)])
        self.assertEqual(self.run_main(["--app", str(bundle)]), 1)

    def test_clean_zip_passes(self):
        archive_path = self.root / "VeneraPC-windows.zip"
        with zipfile.ZipFile(archive_path, "w") as archive:
            archive.writestr("VeneraPC/VeneraPC.exe", b"binary")
            archive.writestr(
                "VeneraPC/data/flutter_assets/AssetManifest.json", b"{}"
            )

        self.assertEqual(artifacts.scan_zip(archive_path), [])
        self.assertEqual(self.run_main(["--zip", str(archive_path)]), 0)

    def test_zip_with_user_data_fails(self):
        archive_path = self.root / "VeneraPC-windows.zip"
        with zipfile.ZipFile(archive_path, "w") as archive:
            archive.writestr("VeneraPC/VeneraPC.exe", b"binary")
            archive.writestr("VeneraPC/appdata.json", b"{}")

        violations = artifacts.scan_zip(archive_path)
        self.assertEqual(len(violations), 1)
        self.assertIn("appdata.json", violations[0])
        self.assertEqual(self.run_main(["--zip", str(archive_path)]), 1)

    def test_zip_with_sources_directory_fails_without_directory_entry(self):
        archive_path = self.root / "VeneraPC-windows.zip"
        with zipfile.ZipFile(archive_path, "w") as archive:
            archive.writestr("VeneraPC/sources/example.js", b"//")

        self.assertEqual(self.run_main(["--zip", str(archive_path)]), 1)

    def test_zip_with_new_user_data_names_fails(self):
        archive_path = self.root / "VeneraPC-windows.zip"
        with zipfile.ZipFile(archive_path, "w") as archive:
            archive.writestr("VeneraPC/VeneraPC.exe", b"binary")
            archive.writestr("VeneraPC/logs.txt", b"log")
            archive.writestr("VeneraPC/comic_source/example.js", b"//")

        self.assertEqual(self.run_main(["--zip", str(archive_path)]), 1)

    def test_missing_artifact_fails(self):
        self.assertEqual(
            self.run_main(["--app", str(self.root / "missing.app")]), 1
        )


if __name__ == "__main__":
    unittest.main()
