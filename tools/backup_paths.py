"""Shared private backup location. Never migrate data during import."""
import json
from pathlib import Path
import stat

OLD_NAME = "Dos" + "sier"     # what the add-on was called before 13.12.2026; its files are still found and moved


def game_folder():
    """Default of the command line tools; the Companion asks its own search and the owner's choice instead."""
    places = [Path(f"{drive}:") / "/" / base / "_forever_" for drive in "CDEFG"
              for base in ("World of Warcraft", "Program Files (x86)/World of Warcraft", "Games/World of Warcraft")]
    return next((p for p in places if p.is_dir()), places[1])


def closed():
    """Stops while the game runs."""
    import subprocess
    result = subprocess.run(["tasklist.exe", "/FI", "IMAGENAME eq Wow.exe", "/FO", "CSV", "/NH"],
                            capture_output=True, check=True)
    if b'"wow.exe"' in result.stdout.lower():
        raise RuntimeError("WoW läuft. Regulären Spielabschluss abwarten.")


def backup_root(parent):
    old, new = parent / (OLD_NAME + "-Reloaded"), parent / "OmniView"
    found = []
    for path in (old, new):
        try:
            info = path.lstat()
        except FileNotFoundError:
            continue
        if not stat.S_ISDIR(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
            raise OSError("Invalid backup folder: " + path.name)
        found.append(path)
    if len(found) > 1:
        raise FileExistsError("Two backup folders: Backups/OmniView + Backups/" + old.name)
    return found[0] if found else new


# R4-61: the owner may move the backups (Companion, Speicherorte). The choice lives in the Companion state;
# unavailable archives must not silently fall back to an older copy.
STATE = Path.home() / "Documents" / "OmniView Companion" / "companion-state.json"


def chosen(kind="backups", state=None):
    try:
        data = state if state is not None else json.loads(STATE.read_text(encoding="utf-8"))
        value = data.get("data_folders", {}).get(kind)
    except (OSError, ValueError, AttributeError):
        return None
    if isinstance(value, str) and value and Path(value).is_absolute():
        return Path(value)
    return None


DEFAULT_BACKUPS = backup_root(Path.home() / "Backups")
def require_folder(path):
    if not path.is_dir():
        raise FileNotFoundError("The selected archive folder is unavailable")
    return path


def backup_folder(state=None, *, available=True):
    path = chosen(state=state)
    if path is None:
        if available:
            # a fresh install has no backup folder yet (bug report 18.12.2026: relief failed)
            DEFAULT_BACKUPS.mkdir(parents=True, exist_ok=True)
        return DEFAULT_BACKUPS
    return require_folder(path) if available else path


def journal_archive(folder):
    """The journal archive inside the backups. Until its checked move (Companion, QA-014) the old German
    name stays in use, so nothing is ever read from a half-filled folder."""
    new, old = Path(folder) / "Journal archive", Path(folder) / "Journalarchiv"
    return old if old.is_dir() and not new.exists() else new


# CLI tools resolve this when they start. Long-running Companion tasks use backup_folder().
BACKUPS = backup_folder(available=False)
