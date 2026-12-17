"""Lossless vault for the game's own combat log files (BACKLOG 12.12.2026 "Kampflog-Übernahme", stage 1).

Every finished WoWCombatLog*.txt is packed with xz (LZMA2), read back and compared by SHA-256 before the
packed file is kept. The manifest lists each original by content hash, so a file that grew later is stored
again as a new version and an unchanged file is never packed twice. restore() writes the original bytes back
and refuses to overwrite anything. Originals are never changed or deleted here (deletion is a separate,
user-chosen stage). Offline tool: reads files the game wrote, touches no game process.
"""
from __future__ import annotations

import hashlib
import json
import lzma
import os
from datetime import datetime
from pathlib import Path

CHUNK = 1 << 20
MANIFEST = "manifest.json"


def digest(path):
    h, size = hashlib.sha256(), 0
    with open(path, "rb") as fh:
        while True:
            block = fh.read(CHUNK)
            if not block:
                return h.hexdigest(), size
            h.update(block)
            size += len(block)


def unpacked_digest(packed):
    h, size = hashlib.sha256(), 0
    with lzma.open(packed, "rb") as fh:
        while True:
            block = fh.read(CHUNK)
            if not block:
                return h.hexdigest(), size
            h.update(block)
            size += len(block)


def load(vault):
    try:
        data = json.loads((Path(vault) / MANIFEST).read_text(encoding="utf-8"))
        return data if isinstance(data, dict) and isinstance(data.get("files"), dict) else {"files": {}}
    except (OSError, ValueError):
        return {"files": {}}


def save(vault, manifest):
    path = Path(vault) / MANIFEST
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(manifest, ensure_ascii=False, indent=1, sort_keys=True), encoding="utf-8")
    os.replace(tmp, path)


def sources(logs):
    return sorted(p for p in Path(logs).glob("WoWCombatLog*.txt") if p.is_file())


def store(logs, vault, *, skip=None, progress=None):
    """Pack every combat log not yet in the vault. skip: names to leave out (e.g. a file still being
    written). Returns counts; a file that fails verification is reported and not kept."""
    vault = Path(vault)
    vault.mkdir(parents=True, exist_ok=True)
    manifest = load(vault)
    files = manifest["files"]
    out = dict(checked=0, stored=0, already=0, failed=0, bytes=0, packed=0)
    todo = [p for p in sources(logs) if not skip or p.name not in skip]
    for i, src in enumerate(todo):
        if progress:
            progress(i, len(todo))
        out["checked"] += 1
        sha, size = digest(src)
        if sha in files or sha in manifest.get("removed", {}):  # QA-010: removed by the owner
            out["already"] += 1
            continue
        name = f"{src.stem}-{sha[:12]}.txt.xz"
        final, tmp = vault / name, vault / (name + ".tmp")
        with open(src, "rb") as fin, lzma.open(tmp, "wb", preset=6) as fout:
            while True:
                block = fin.read(CHUNK)
                if not block:
                    break
                fout.write(block)
        if unpacked_digest(tmp) != (sha, size) or digest(src) != (sha, size):
            tmp.unlink(missing_ok=True)
            out["failed"] += 1
            continue
        os.replace(tmp, final)
        stat = src.stat()
        files[sha] = dict(name=src.name, size=size, packed=name, packed_size=final.stat().st_size,
                          modified=datetime.fromtimestamp(stat.st_mtime).isoformat(timespec="seconds"),
                          archived=datetime.now().isoformat(timespec="seconds"))
        save(vault, manifest)
        out["stored"] += 1
        out["bytes"] += size
        out["packed"] += files[sha]["packed_size"]
    return out


def covered(path, vault):
    """True when exactly these bytes are in the vault and the packed copy still verifies."""
    sha, size = digest(path)
    entry = load(vault)["files"].get(sha)
    if not entry:
        return False
    try:
        return unpacked_digest(Path(vault) / entry["packed"]) == (sha, size)
    except (lzma.LZMAError, EOFError, OSError):
        return False


def restore(vault, sha, dest):
    """Write the original bytes of one archived log into folder dest; never overwrites."""
    entry = load(vault)["files"].get(sha)
    if not entry:
        raise ValueError("Not in the combat log archive")
    target = Path(dest) / entry["name"]
    if target.exists():
        raise FileExistsError(f"Target already exists: {target.name}")
    tmp = target.with_suffix(".restore.tmp")
    with lzma.open(Path(vault) / entry["packed"], "rb") as fin, open(tmp, "wb") as fout:
        while True:
            block = fin.read(CHUNK)
            if not block:
                break
            fout.write(block)
    if digest(tmp) != (sha, entry["size"]):
        tmp.unlink(missing_ok=True)
        raise ValueError("The restored file differs")
    os.replace(tmp, target)
    return target


DELETE_DAYS = (1, 7, 14, 21, 28)


def prune(logs, vault, days, *, now=None):
    """Stage 2 (owner's choice): delete an original combat log only when it is older than `days`, its exact
    bytes are in the vault and the packed copy verifies. The newest log is always kept (the game may write
    to it next). days=None deletes nothing. The vault keeps every original restorable."""
    import time
    out = dict(deleted=0, kept_recent=0, kept_unverified=0, kept_newest=0, freed=0)
    if days is None:
        return out
    if days not in DELETE_DAYS:
        raise ValueError("Invalid period")
    files = sources(logs)
    if not files:
        return out
    newest = max(files, key=lambda p: p.stat().st_mtime)
    limit = (now if now is not None else time.time()) - days * 86400
    manifest = load(vault)
    for src in files:
        if src == newest:
            out["kept_newest"] += 1
            continue
        stat = src.stat()
        if stat.st_mtime > limit:
            out["kept_recent"] += 1
            continue
        sha, size = digest(src)
        if not covered(src, vault) or digest(src) != (sha, size):
            out["kept_unverified"] += 1
            continue
        src.unlink()
        manifest["files"][sha]["original_deleted"] = datetime.now().isoformat(timespec="seconds")
        save(vault, manifest)
        out["deleted"] += 1
        out["freed"] += size
    return out


def restore_deleted(logs, vault):
    """Bring every original deleted by prune() back into the Logs folder (byte-identical, never overwrites)."""
    out = dict(restored=0, present=0)
    for sha, entry in load(vault)["files"].items():
        if not entry.get("original_deleted"):
            continue
        if (Path(logs) / entry["name"]).exists():
            out["present"] += 1
            continue
        restore(vault, sha, logs)
        out["restored"] += 1
    return out


def summary(vault):
    files = load(vault)["files"].values()
    return dict(files=len(files), bytes=sum(f["size"] for f in files), packed=sum(f["packed_size"] for f in files))
