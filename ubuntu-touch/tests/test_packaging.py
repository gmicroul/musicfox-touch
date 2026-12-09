import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
PACKAGING = ROOT / "ubuntu-touch/packaging"


class UbuntuTouchGenerationTests(unittest.TestCase):
    def test_shared_qml_is_generated_for_ubuntu_touch(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            subprocess.run(
                [sys.executable, str(ROOT / "luneos/generate-sources.py"), "--platform", "ubuntu-touch",
                 str(ROOT / "app"), str(output)],
                check=True,
            )
            qml = (output / "qml/main.qml").read_text(encoding="utf-8")
            self.assertIn("for Ubuntu Touch", qml)
            self.assertNotIn("Sailfish.Silica", qml)
            self.assertNotIn("org.nemomobile.mpris", qml)
            self.assertNotIn("MprisPlayer", qml)
            self.assertIn("Item {", qml)
            self.assertIn("api.getSongUrl", qml)
            self.assertIn("showPlaybackNotice", qml)
            self.assertIn("externalAudioTest", qml)
            self.assertIn("property var pageHistory", qml)
            self.assertIn('objectName: "toplistModel"', qml)
            pulse = (output / "pulselevels.cpp").read_text(encoding="utf-8")
            self.assertIn("MUSICFOX_PULSE_MONITOR", pulse)
            self.assertIn('endsWith(".monitor")', pulse)
            api = (output / "neteaseapi.cpp").read_text(encoding="utf-8")
            self.assertIn('applicationDirPath() + "/musicfox-daemon"', api)
            self.assertNotIn('applicationDirPath() + "/../libexec/musicfox-daemon"', api)
            self.assertNotIn("/usr/local/bin", api)
            main = (ROOT / "ubuntu-touch/src/main.cpp").read_text(encoding="utf-8")
            self.assertIn("--test-song-url", main)
            self.assertIn("--test-audio", main)
            self.assertIn("externalAudioTest", main)

    def test_manifest_and_apparmor_are_click_compatible(self):
        manifest = json.loads((PACKAGING / "manifest.json.in").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "musicfox.gmicroul")
        self.assertEqual(manifest["version"], "0.5.2")
        self.assertEqual(manifest["architecture"], "$ENV{ARCH}")
        self.assertEqual(manifest["framework"], "$ENV{CLICK_FRAMEWORK}")
        hook = manifest["hooks"]["musicfox"]
        self.assertTrue((PACKAGING / hook["apparmor"]).is_file())
        self.assertTrue((PACKAGING / hook["desktop"]).is_file())
        apparmor = json.loads((PACKAGING / hook["apparmor"]).read_text(encoding="utf-8"))
        self.assertIn("networking", apparmor["policy_groups"])
        self.assertIn("audio", apparmor["policy_groups"])
        self.assertEqual(apparmor["policy_version"], "$ENV{APPARMOR_POLICY}")
        desktop = (PACKAGING / hook["desktop"]).read_text(encoding="utf-8")
        self.assertIn("Exec=musicfox-touch", desktop)
        self.assertIn("Icon=musicfox-touch.png", desktop)


if __name__ == "__main__":
    unittest.main()
