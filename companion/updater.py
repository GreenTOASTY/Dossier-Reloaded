"""Updates of the Companion and the add-on from the public GitHub releases (R4-162, owner 18.12.2026).

"der companion soll die update funktion bekommen und es soll auf kompatibilität zwischen addon version und companion
version geachtet werden."

Only on the owner's click. Nothing of the owner is sent: anonymous HTTPS requests to GitHub only.
- Companion: the release asset is checked against the SHA-256 GitHub reports for it, unpacked into a temporary
  folder and started there with --finish-update; that copy waits until this program has closed, swaps the program
  folder (the old one is kept until the new one works) and starts the new program. Settings and data live elsewhere.
- Add-on: the source archive of the release tag; every file of the add-on folder is checked against the Git tree
  GitHub reports for that tag. The installed folder is packed into the backups first, then swapped.
Compatibility (compat.py) decides what is offered: a Companion that cannot read the installed add-on, or an add-on
this Companion cannot read, is named instead of installed.
"""
from hashlib import sha1, sha256
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import time
from urllib.request import Request, build_opener
import zipfile

import applog
import compat

REPO = "GreenTOASTY/OmniView"
API = "https://api.github.com/repos/" + REPO
RAW = "https://raw.githubusercontent.com/" + REPO
CODELOAD = "https://codeload.github.com/" + REPO
ASSET = "OmniViewCompanion-windows.zip"
EXE = "OmniViewCompanion.exe"
ADDON = "OmniView"
MAX_ASSET = 200 * 1024 * 1024
MAX_SOURCE = 64 * 1024 * 1024
STAGE_PREFIX = "OmniView-Update-"


class UpdateError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise UpdateError(message)


# versions ---------------------------------------------------------------------------------------------------
def companion_build(version):
    """73 from "0.1.0+companion.73" or "companion-73"; None if there is none."""
    match = re.search(r"companion[.-](\d+)$", version or "")
    return int(match[1]) if match else None


def addon_key(version):
    """Sortable add-on version: a release sorts after its dev builds ("0.2.67-dev3" < "0.2.67")."""
    match = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)(?:-dev(\d+))?", version or "")
    if not match:
        return None
    major, minor, patch, dev = match.groups()
    return int(major), int(minor), int(patch), 0 if dev else 1, int(dev or 0)


# network ----------------------------------------------------------------------------------------------------
def _get(url, opener=None, limit=4 * 1024 * 1024, accept="application/vnd.github+json"):
    require(url.startswith(("https://api.github.com/", "https://raw.githubusercontent.com/",
                            "https://codeload.github.com/", "https://github.com/",
                            "https://objects.githubusercontent.com/", "https://release-assets.githubusercontent.com/")),
            "Unexpected address")
    request = Request(url, headers={"Accept": accept, "User-Agent": "OmniView-Companion/" + applog.VERSION})
    with (opener or build_opener()).open(request, timeout=30) as response:
        require(response.geturl().startswith("https://"), "Unexpected address")
        data = response.read(limit + 1)
    require(len(data) <= limit, "Download too large")
    return data


def _json(url, opener=None):
    return json.loads(_get(url, opener).decode("utf-8"))


def check(addon=None, *, opener=None, current=None):
    """What can be updated. addon: (version, level) of the installed add-on or None."""
    current = current or applog.VERSION
    releases = _json(API + "/releases?per_page=50", opener)
    require(isinstance(releases, list), "Unexpected answer from GitHub")
    out = dict(current=current, addon=None, companion=None, installed_addon=None)
    if addon:
        out["installed_addon"] = dict(version=addon[0], level=addon[1], verdict=compat.verdict(addon[1]))
    newest_companion = newest_addon = None
    for release in releases:
        if not isinstance(release, dict) or release.get("draft"):
            continue
        tag = release.get("tag_name") or ""
        build = companion_build(tag)
        if build is not None and (newest_companion is None or build > newest_companion[0]):
            newest_companion = (build, release)
        key = addon_key(tag) if tag.startswith("v") else None
        if key is not None and (newest_addon is None or key > newest_addon[0]):
            newest_addon = (key, release)
    mine = companion_build(current)
    if newest_companion and mine is not None and newest_companion[0] > mine:
        build, release = newest_companion
        asset = next((a for a in release.get("assets") or [] if a.get("name") == ASSET), None)
        levels = compat.levels_from_notes(release.get("body"))
        digest = (asset or {}).get("digest") or ""
        out["companion"] = dict(build=build, tag=release["tag_name"], levels=levels,
                                url=(asset or {}).get("browser_download_url"), size=(asset or {}).get("size"),
                                sha256=digest[7:] if digest.startswith("sha256:") else None,
                                reads_addon=addon is None or compat.verdict(addon[1], levels) == "ok")
    if newest_addon and addon and addon_key(addon[0]) is not None and newest_addon[0] > addon_key(addon[0]):
        tag = newest_addon[1]["tag_name"]
        version, level = compat.toc_info(_get(f"{RAW}/{tag}/{ADDON}/{ADDON}.toc", opener, 64 * 1024,
                                              "text/plain").decode("utf-8", "replace"))
        out["addon"] = dict(version=version, tag=tag, level=level, readable=compat.verdict(level) == "ok")
    return out


# Companion --------------------------------------------------------------------------------------------------
def _safe_extract(archive, target):
    target = Path(target).resolve()
    for info in archive.infolist():
        name = PurePosixPath(info.filename)
        require(not name.is_absolute() and ".." not in name.parts and ":" not in info.filename, "Unsafe archive")
        dest = (target / Path(*name.parts)).resolve()
        require(dest.is_relative_to(target), "Unsafe archive")
        if info.is_dir():
            dest.mkdir(parents=True, exist_ok=True)
        else:
            dest.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(info) as src, open(dest, "wb") as out:
                shutil.copyfileobj(src, out)


def stage_companion(offer, *, opener=None, temp=None):
    """Downloads and checks the new Companion; returns the folder that holds the new program."""
    require(offer and offer.get("url") and offer.get("sha256"), "The release names no checksum")
    require(offer.get("reads_addon"), "The new Companion cannot read the installed add-on")
    data = _get(offer["url"], opener, MAX_ASSET, "application/octet-stream")
    require(offer.get("size") in (None, len(data)), "Download incomplete")
    require(sha256(data).hexdigest() == offer["sha256"].lower(), "Checksum does not match")
    stage = Path(tempfile.mkdtemp(prefix=STAGE_PREFIX, dir=temp))
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        require(archive.testzip() is None, "Archive damaged")
        _safe_extract(archive, stage)
    found = [p.parent for p in stage.rglob(EXE)]
    require(len(found) == 1, "The program is missing in the download")
    return found[0]


def start_finish(staged, target, pid=None):
    """Starts the checked new program, which takes over once this one has closed."""
    flags = 0x00000008 | 0x00000200 if os.name == "nt" else 0  # DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP
    subprocess.Popen([str(Path(staged) / EXE), "--finish-update", str(target), str(pid or os.getpid())],
                     cwd=str(staged), close_fds=True, creationflags=flags)


def _wait_for(pid, seconds=90):
    if not pid:
        return
    if os.name == "nt":
        import ctypes
        handle = ctypes.windll.kernel32.OpenProcess(0x00100000, False, int(pid))  # SYNCHRONIZE
        if handle:
            try:
                ctypes.windll.kernel32.WaitForSingleObject(handle, int(seconds * 1000))
            finally:
                ctypes.windll.kernel32.CloseHandle(handle)
        return
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        try:
            os.kill(int(pid), 0)
        except OSError:
            return
        time.sleep(0.2)


def finish_update(target, pid=None, source=None, *, start=True):
    """Runs in the new program from its temporary folder: replaces the program folder `target`.
    The previous folder is kept as "<name>.old" and removed at the next start of the new program."""
    source = Path(source or Path(sys.executable).parent).resolve()
    target = Path(target).resolve()
    require((target / EXE).is_file() and (source / EXE).is_file(), "Program folder not recognized")
    require(source != target and not source.is_relative_to(target), "Program folder not recognized")
    _wait_for(pid)
    fresh = target.with_name(target.name + ".new")
    old = target.with_name(target.name + ".old")
    for leftover in (fresh, old):
        if leftover.exists():
            shutil.rmtree(leftover)
    shutil.copytree(source, fresh)
    for attempt in range(20):
        try:
            target.rename(old)
            break
        except OSError:
            if attempt == 19:
                # the folder is held open (Explorer): copy over the files in place, nothing is lost
                shutil.copytree(fresh, target, dirs_exist_ok=True)
                shutil.rmtree(fresh, ignore_errors=True)
                fresh = None
                break
            time.sleep(0.5)
    if fresh is not None:
        try:
            fresh.rename(target)
        except OSError:
            old.rename(target)  # back to the working program
            raise
    if start:
        subprocess.Popen([str(target / EXE)], cwd=str(target), close_fds=True)
    return target


def clean_after_update(program=None, temp=None):
    """At start: remove the kept previous program folder and finished temporary update folders."""
    program = Path(program or Path(sys.executable).parent)
    removed = 0
    old = program.with_name(program.name + ".old")
    if old.is_dir() and (old / EXE).is_file():
        shutil.rmtree(old, ignore_errors=True)
        removed += 1
    base = Path(temp or tempfile.gettempdir())
    for stage in base.glob(STAGE_PREFIX + "*"):
        if stage.is_dir() and not program.resolve().is_relative_to(stage.resolve()) \
                and time.time() - stage.stat().st_mtime > 3600:
            shutil.rmtree(stage, ignore_errors=True)
            removed += 1
    return removed


# add-on -----------------------------------------------------------------------------------------------------
def git_blob(data):
    return sha1(b"blob %d\0" % len(data) + data).hexdigest()


def addon_files(offer, *, opener=None):
    """{relative path: bytes} of the add-on folder of the release, each file checked against GitHub's Git tree."""
    require(offer and re.fullmatch(r"v\d+\.\d+\.\d+", offer.get("tag") or ""), "Unknown add-on release")
    require(offer.get("readable"), "This Companion cannot read the new add-on")
    tag = offer["tag"]
    tree = _json(f"{API}/git/trees/{tag}?recursive=1", opener)
    require(isinstance(tree, dict) and not tree.get("truncated"), "Unexpected answer from GitHub")
    expected = {e["path"][len(ADDON) + 1:]: e["sha"] for e in tree.get("tree", [])
                if e.get("type") == "blob" and str(e.get("path", "")).startswith(ADDON + "/")}
    require(f"{ADDON}.toc" in expected, "The release holds no add-on")
    data = _get(f"{CODELOAD}/zip/refs/tags/{tag}", opener, MAX_SOURCE, "application/zip")
    files = {}
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for info in archive.infolist():
            parts = PurePosixPath(info.filename).parts
            if info.is_dir() or len(parts) < 3 or parts[1] != ADDON:
                continue
            name = "/".join(parts[2:])
            require(".." not in parts and ":" not in name, "Unsafe archive")
            files[name] = archive.read(info)
    require(set(files) == set(expected), "The add-on files do not match the release")
    for name, content in files.items():
        require(git_blob(content) == expected[name], "An add-on file does not match the release")
    version, level = compat.toc_info(files[f"{ADDON}.toc"].decode("utf-8", "replace"))
    require(version == tag[1:] and level == offer.get("level"), "The add-on version does not match the release")
    return files


def install_addon(game, files, backups):
    """Packs the installed add-on into `backups`, then swaps in `files`. The save files are never touched."""
    addons = Path(game) / "Interface" / "AddOns"
    require(addons.is_dir(), "No add-on folder in this WoW installation")
    target = addons / ADDON
    backups = Path(backups)
    backups.mkdir(parents=True, exist_ok=True)
    saved = None
    if target.is_dir():
        before = compat.installed_addon(game)
        stamp = time.strftime("%Y%m%d-%H%M%S")
        saved = backups / f"OmniView-{(before or ('unknown',))[0] or 'unknown'}-{stamp}.zip"
        with zipfile.ZipFile(saved, "w", zipfile.ZIP_DEFLATED) as archive:
            for path in sorted(target.rglob("*")):
                if path.is_file():
                    archive.write(path, path.relative_to(addons).as_posix())
        with zipfile.ZipFile(saved) as archive:
            require(archive.testzip() is None, "The backup of the add-on could not be checked")
    fresh, old = addons / ".OmniView-update", addons / ".OmniView-previous"
    for leftover in (fresh, old):
        if leftover.exists():
            shutil.rmtree(leftover)
    for name, content in files.items():
        dest = fresh / Path(*PurePosixPath(name).parts)
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(content)
    if target.exists():
        target.rename(old)
    try:
        fresh.rename(target)
    except OSError:
        if old.exists():
            old.rename(target)
        raise
    shutil.rmtree(old, ignore_errors=True)
    return dict(files=len(files), backup=str(saved) if saved else None)
