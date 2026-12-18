"""Stable originals and byte-verified archive inputs for a SQLite combat export."""
from collections import defaultdict
from dataclasses import dataclass
from hashlib import sha256
import json
import lzma
from pathlib import Path
import re
import shutil

from combatlog_vault import CHUNK, MANIFEST, digest, sources


@dataclass(frozen=True)
class LogCopy:
    name: str
    path: Path
    sha: str
    size: int
    packed: bool = False


def live_inputs(logs, scratch, skipped=None):
    """Stable copies of the combat logs. With `skipped` (a list), a log that changes while it is copied (the
    game is writing it) is left out and named there; otherwise that is an error."""
    for source in sources(logs):
        before = source.stat()
        target = scratch / source.name
        shutil.copyfile(source, target)
        after = source.stat()
        if (before.st_size, before.st_mtime_ns, before.st_ino) != (after.st_size, after.st_mtime_ns, after.st_ino):
            if skipped is None:
                raise ValueError("The combat log changed while it was copied")
            target.unlink()
            skipped.append(source.name)
            continue
        key, size = digest(target)
        yield LogCopy(source.name, target, key, size)


def archive_inputs(vault, report):
    if vault is None:
        return
    vault = Path(vault)
    try:
        index = json.loads((vault / MANIFEST).read_text(encoding="utf-8"))["files"]
        if not isinstance(index, dict):
            raise ValueError("files")
    except FileNotFoundError:
        report["combat_archive_available"] = False
        return
    except (OSError, ValueError, TypeError, KeyError):
        report["combat_archive_failures"] += 1
        return
    report["combat_archive_available"] = True
    for key, entry in index.items():
        name = entry.get("name") if isinstance(entry, dict) else None
        if not isinstance(name, str) or not re.fullmatch(r"WoWCombatLog[^/\\:]*\.txt", name, re.I):
            report["combat_archive_failures"] += 1
            continue
        if not re.fullmatch(r"[a-f0-9]{64}", key):
            report["combat_archive_failures"] += 1
            continue
        packed = f"{Path(name).stem}-{key[:12]}.txt.xz"
        size = entry.get("size")
        if entry.get("packed") != packed or type(size) is not int or size < 0:
            report["combat_archive_failures"] += 1
            continue
        yield LogCopy(name, vault / packed, key, size, True)


def restore_verified(source, target):
    """Expand only into the export's temporary directory and verify both digest and length."""
    if source.path.is_symlink() or source.path.is_junction():
        raise ValueError("The combat log archive is a link")
    key, size = sha256(), 0
    created = False
    try:
        with lzma.open(source.path, "rb") as packed, target.open("xb") as file:
            created = True
            while chunk := packed.read(CHUNK):
                key.update(chunk)
                size += len(chunk)
                if size > source.size:
                    raise ValueError("Combat log size differs")
                file.write(chunk)
        if size != source.size or key.hexdigest() != source.sha:
            raise ValueError("Combat log checksum differs")
    except (OSError, ValueError, EOFError, lzma.LZMAError):
        if created:
            target.unlink(missing_ok=True)
        raise


def prefixes(path, lengths):
    """Hash all requested prefix lengths with one sequential read."""
    key, offset = sha256(), 0
    with path.open("rb") as file:
        for length in lengths:
            while offset < length:
                data = file.read(min(CHUNK, length-offset))
                if not data:
                    raise ValueError("The combat log was cut while it was read")
                key.update(data)
                offset += len(data)
            yield length, key.hexdigest()


def snapshot(logs, scratch, vault=None, *, skip_changing=False):
    """Prefer a verified longer copy only when the shorter copy is an exact byte prefix. skip_changing: the game
    runs (export order after /reload); a log it is writing is left out and counted as combat_live_skipped."""
    report = {"combat_archive_available": False, "combat_archive_files": 0, "combat_archive_failures": 0}
    named = defaultdict(list)
    skipped = [] if skip_changing else None
    if skip_changing:
        report["combat_live_skipped"] = 0
    for source in live_inputs(logs, scratch, skipped):
        named[source.name.casefold()].append(source)
    for source in archive_inputs(vault, report):
        named[source.name.casefold()].append(source)

    accepted = {}
    archived_paths = {}
    for same_name in named.values():
        proven = set()
        sizes = sorted({copy.size for copy in same_name})
        for copy in sorted(same_name, key=lambda copy: (-copy.size, copy.packed, copy.sha)):
            if (copy.size, copy.sha) in proven:
                continue
            path = accepted.get(copy.sha)
            if path is None or (not copy.packed and copy.sha in archived_paths):
                path = copy.path
                if copy.packed:
                    path = scratch / f"Archive-{copy.sha}.txt"
                    try:
                        restore_verified(copy, path)
                    except (OSError, ValueError, EOFError, lzma.LZMAError):
                        report["combat_archive_failures"] += 1
                        continue
                    archived_paths[copy.sha] = path
                accepted[copy.sha] = path
            proven.add((copy.size, copy.sha))
            proven.update(prefixes(path, (size for size in sizes if size < copy.size)))
    report["combat_archive_files"] = sum(path == archived_paths.get(key) for key, path in accepted.items())
    if skipped is not None:
        report["combat_live_skipped"] = len(skipped)
    return list(accepted.values()), report
