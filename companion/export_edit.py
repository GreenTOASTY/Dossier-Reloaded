"""QA-011: removes chosen kinds of data from a finished SQLite export. The result is a new file; the
export itself and the history it came from stay untouched."""
from contextlib import closing
import os
from pathlib import Path
import sqlite3
import tempfile

from data_removal import TYPES

# group -> (event types: exact name or prefix ending in ".", tables holding the same data)
GROUPS = dict(
    raw=(TYPES["raw"], ("journal_raw_index", "journal_raw_rows")),
    combatlog=((), ("combatlog", "unit_states", "encounters")),
    movement=(TYPES["movement"], ("positions", "airborne", "places")),
    chat=(TYPES["chat"], ()),
    players=(TYPES["players"], ()),
    collection=(TYPES["collection"], ("unlocks",)),
    addons=(TYPES["addons"], ("addon_nodes", "addon_vendor_prices", "addon_waypoints", "item_prices")),
)


def _condition(names):
    parts = []
    for name in names:
        if name.endswith("."):
            parts.append(f"substr(type,1,{len(name)})='{name}'")
        else:
            parts.append(f"substr(type,1,{len(name) + 1})='{name}@'")
    return " OR ".join(parts)


def _open(path):
    path = Path(path).resolve(strict=True)
    with path.open("rb") as file:
        if file.read(16) != b"SQLite format 3\0":
            raise ValueError("Invalid SQLite file header")
    db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)
    tables = {r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    if "events" not in tables:
        db.close()
        raise ValueError("Not an OmniView export")
    return path, db, tables


def contents(source):
    """Rows per group: what is in this export and could be left out."""
    path, db, tables = _open(source)
    with closing(db):
        counts = {}
        for group, (types, names) in GROUPS.items():
            n = db.execute(f"SELECT count(*) FROM events WHERE {_condition(types)}").fetchone()[0] if types else 0
            counts[group] = n + sum(db.execute(f'SELECT count(*) FROM "{t}"').fetchone()[0]
                                    for t in names if t in tables and t != "journal_raw_index")
    return dict(path=str(path), name=path.name, bytes=path.stat().st_size, groups=counts)


def target_name(path, lang):
    """The digest in the name stays, so the Companion still recognises its own file."""
    word = "reduziert" if lang == "de" else "reduced"
    n = 1
    while True:
        target = path.with_name(f"{path.stem} {word}{'' if n == 1 else ' ' + str(n)}.sqlite")
        if not target.exists():
            return target
        n += 1


def trim(source, remove, lang="de"):
    """Copies the export without the chosen groups and checks the copy before it gets its name."""
    remove = [g for g in GROUPS if g in set(remove)]
    if not remove:
        raise ValueError("Nothing chosen")
    path, db, tables = _open(source)
    with closing(db), tempfile.TemporaryDirectory(prefix=".omniview-trim-", dir=path.parent) as folder:
        work, staged = Path(folder) / "work.sqlite", Path(folder) / "done.sqlite"
        with closing(sqlite3.connect(work)) as copy:
            db.backup(copy)
            copy.execute("PRAGMA journal_mode=OFF")
            before = dict(copy.execute("SELECT type,count(*) FROM events GROUP BY type"))
            kept = {t: copy.execute(f'SELECT count(*) FROM "{t}"').fetchone()[0] for t in tables if t != "events"}
            gone = 0
            for group in remove:
                types, names = GROUPS[group]
                if types:
                    gone += copy.execute(f"DELETE FROM events WHERE {_condition(types)}").rowcount
                for table in names:
                    if table in tables:
                        gone += copy.execute(f'DELETE FROM "{table}"').rowcount
                        kept[table] = 0
            if "settings" in tables:
                copy.execute("INSERT OR REPLACE INTO settings VALUES('removed_groups',?)", (",".join(remove),))
                kept["settings"] = copy.execute("SELECT count(*) FROM settings").fetchone()[0]
            copy.commit()
            copy.execute("VACUUM INTO ?", (str(staged),))
        with closing(sqlite3.connect(staged)) as check:
            if check.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
                raise ValueError("The new file could not be verified")
            after = dict(check.execute("SELECT type,count(*) FROM events GROUP BY type"))
            if any(before[t] != n for t, n in after.items()):
                raise ValueError("The new file lacks other data")
            for group in remove:
                types = GROUPS[group][0]
                if types and check.execute(f"SELECT count(*) FROM events WHERE {_condition(types)}").fetchone()[0]:
                    raise ValueError("The chosen data is still in the new file")
            for table, n in kept.items():
                if check.execute(f'SELECT count(*) FROM "{table}"').fetchone()[0] != n:
                    raise ValueError("The new file lacks other data")
        target = target_name(path, lang)
        os.link(staged, target) if os.name != "nt" else staged.rename(target)
    return target, dict(rows=gone, bytes=target.stat().st_size, before=path.stat().st_size)
