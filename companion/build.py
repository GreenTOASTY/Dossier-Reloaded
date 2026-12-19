"""Windows build of the OmniView Companion as a folder (no single-file packer: fewer antivirus false alarms).

Needs PyInstaller in a separate build environment:  python -m pip install pyinstaller
Then:  python -B companion/build.py   ->  dist/OmniViewCompanion/OmniViewCompanion.exe
The add-on's Catalog.lua is bundled so the Companion works without the repository. Unsigned (decision of the
owner, 11.12.2026); publish only through the release gate with checksums.
"""
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
# R4-168 (19.12.2026): the owner's Companion may run straight from dist/OmniViewCompanion; a build there deletes its
# files while it runs. OMNIVIEW_COMPANION_DIST builds (and tools/companion_release.py packs) from another folder.
DIST = Path(os.environ.get("OMNIVIEW_COMPANION_DIST") or ROOT / "dist")


def main():
    sep = ";"
    args = [sys.executable, "-m", "PyInstaller", "--noconfirm", "--clean", "--onedir", "--windowed",
            "--name", "OmniViewCompanion", "--icon", str(ROOT / "companion/OmniView.ico"),
            "--add-data", f"{ROOT / 'companion/OmniView.ico'}{sep}.",
            "--add-data", f"{ROOT / 'companion/Wordmark.png'}{sep}.", "--paths", str(ROOT / "tools"), "--paths", str(ROOT / "companion"),
            "--add-data", f"{ROOT / 'OmniView/Journal/Catalog.lua'}{sep}OmniView/Journal",
            "--add-data", f"{ROOT / 'OmniView/Journal/ClientFields.lua'}{sep}OmniView/Journal",
            "--add-data", f"{ROOT / 'OmniView/Journal/StateTopics.lua'}{sep}OmniView/Journal",
            "--add-data", f"{ROOT / 'OmniView/Journal/EventTopics.lua'}{sep}OmniView/Journal",
            "--distpath", str(DIST), "--workpath", str(ROOT / "build"), str(ROOT / "companion/app.py")]
    code = subprocess.call(args)
    # R4-173: PyInstaller leaves an incomplete exe (without python3xx.dll) here, and Windows search offered it
    (ROOT / "build" / "OmniViewCompanion" / "OmniViewCompanion.exe").unlink(missing_ok=True)
    return code


if __name__ == "__main__":
    raise SystemExit(main())
