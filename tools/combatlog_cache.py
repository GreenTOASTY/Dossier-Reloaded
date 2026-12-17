"""Private, content-addressed cache of parsed combat log files."""

from contextlib import closing
import hashlib
import os
from pathlib import Path
import sqlite3
import time
from uuid import uuid4

from combatlog_history import records, unit_states
from journal_sqlite import COMBAT_FIELDS, UNIT_FIELDS, combat_values, unit_values


# Increment when the parser or cache schema changes.
VERSION = 2
SHARDS = (("fights", COMBAT_FIELDS, records, combat_values), ("units", UNIT_FIELDS, unit_states, unit_values))


class CacheUnreadable(Exception):
    """The export can be retried from its original snapshots."""


def parse(paths, parser, cutoff, until=None, *, offset=0):
    for path in paths:
        encoding = "utf-8" if offset else "utf-8-sig"
        with path.open(encoding=encoding, errors="replace") as log:
            if offset:
                log.seek(offset)
            for row in parser(log):
                stamp = row["t_ms"]
                if (cutoff is None or stamp >= cutoff) and (until is None or stamp < until):
                    yield row


def snapshot(source, zone):
    with source.open("rb") as file:
        raw = hashlib.file_digest(file, "sha256").hexdigest()
        size = os.fstat(file.fileno()).st_size
        if size:
            file.seek(size - 1)
        complete_line = bool(size and file.read(1) == b"\n")
    return f"{VERSION}:{zone}:{raw}", size, complete_line


def verified_prefix(source, size, expected):
    digest = hashlib.sha256()
    remaining = size
    with source.open("rb") as file:
        while remaining:
            chunk = file.read(min(remaining, 1024 * 1024))
            if not chunk:
                return False
            digest.update(chunk)
            remaining -= len(chunk)
    return digest.hexdigest() == expected


def extension(db, source, key, size, current_keys):
    old = db.execute("SELECT key,size,complete FROM inputs WHERE name=?", (source.name,)).fetchone()
    if old is None:
        return None, 0
    old_key, old_size, complete = old
    # Another file may still need the old snapshot. Only advance a shard with no
    # consumer for its former digest in the new batch.
    if not complete or not 0 < old_size < size or old_key in current_keys:
        return None, 0
    old_context, digest = old_key.rsplit(":", 1)
    if old_context != key.rsplit(":", 1)[0]:
        return None, 0
    shard = db.execute("SELECT shard FROM files WHERE key=?", (old_key,)).fetchone()
    if shard is None or not verified_prefix(source, old_size, digest):
        return None, 0
    db.execute("DELETE FROM files WHERE key=?", (old_key,))
    return shard[0], old_size


def own_files(folder):
    """Cache databases of this module. A folder the owner chose may hold other SQLite files: those stay."""
    for path in sorted(Path(folder).glob("*.sqlite")):
        try:
            with closing(sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)) as db:
                tables = {r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        except sqlite3.Error:
            continue
        if {"files", "inputs"} <= tables and {s[0] for s in SHARDS} <= tables:
            yield path


def cached(path, sources, cutoff, until=None):
    """Prepare a stream loader for the exact ordered inputs, including duplicate files."""
    path = Path(path).resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    zone = (time.tzname, time.timezone, time.altzone, time.daylight)
    snapshots = [snapshot(source, zone) for source in sources]
    keys = [key for key, _, _ in snapshots]
    current_keys = set(keys)
    with closing(sqlite3.connect(path, timeout=5)) as db, db:
        db.execute("PRAGMA trusted_schema=OFF")
        db.execute("BEGIN IMMEDIATE")
        db.execute("CREATE TABLE IF NOT EXISTS files (key TEXT PRIMARY KEY, shard TEXT NOT NULL UNIQUE)")
        db.execute("CREATE TABLE IF NOT EXISTS inputs (name TEXT PRIMARY KEY,key TEXT,size INTEGER,complete INTEGER)")
        db.execute("CREATE TEMP TABLE current_files (key TEXT PRIMARY KEY)")
        db.executemany("INSERT INTO current_files VALUES(?)", ((key,) for key in current_keys))
        for table, fields, _, _ in SHARDS:
            cols = ", ".join(fields)
            db.execute(f"""CREATE TABLE IF NOT EXISTS {table} (
                      file TEXT, n INTEGER, {cols}, PRIMARY KEY (file, n)
                      ) WITHOUT ROWID""")
        for (key, size, complete), source in zip(snapshots, sources):
            if db.execute("SELECT 1 FROM files WHERE key=?", (key,)).fetchone():
                continue
            shard, offset = extension(db, source, key, size, current_keys)
            if shard is None:
                shard = uuid4().hex
            for table, fields, parser, values in SHARDS:
                placeholders = ",".join("?" for _ in range(len(fields) + 2))
                start = 0
                if offset:
                    start = db.execute(f"SELECT coalesce(max(n)+1,0) FROM {table} WHERE file=?", (shard,)).fetchone()[0]
                db.executemany(f"INSERT INTO {table} VALUES({placeholders})",
                               ((shard, index, *values(row)) for index, row in
                                enumerate(parse((source,), parser, None, offset=offset), start)))
            db.execute("INSERT INTO files VALUES(?,?)", (key, shard))
        for table, _, _, _ in SHARDS:
            db.execute(f"DELETE FROM {table} WHERE file IN (SELECT shard FROM files WHERE key NOT IN (SELECT key FROM current_files))")
        db.execute("DELETE FROM files WHERE key NOT IN (SELECT key FROM current_files)")
        db.execute("DELETE FROM inputs")
        db.executemany("INSERT INTO inputs VALUES(?,?,?,?)",
                       ((source.name, key, size, complete)
                        for source, (key, size, complete) in zip(sources, snapshots)))
    return lambda output, sessions: load(output, sessions, path, keys, cutoff, until)


def load(output, sessions, path, keys, cutoff, until):
    try:
        # Keep parsed facts local. Session matching still uses this export's current journal.
        output.execute("ATTACH DATABASE ? AS normalized_logs", (path.as_uri() + "?mode=ro",))
        output.create_function("log_session", 1, sessions.at, deterministic=True)
        for key in keys:
            match = output.execute("SELECT shard FROM normalized_logs.files WHERE key=?", (key,)).fetchone()
            if match is None:
                raise CacheUnreadable("Cache snapshot changed")
            where, args = "WHERE file=?", match
            if cutoff is not None:
                where += " AND t_ms>=?"
                args += (cutoff,)
            if until is not None:
                where += " AND t_ms<?"
                args += (until,)
            fights = ", ".join(COMBAT_FIELDS[:-1])
            units = ", ".join(UNIT_FIELDS)
            output.execute(f"""INSERT INTO combatlog SELECT {fights}, log_session(t_ms), detail
                            FROM normalized_logs.fights {where} ORDER BY n""", args)
            output.execute(f"INSERT INTO unit_states SELECT {units} FROM normalized_logs.units {where} ORDER BY n", args)
    except sqlite3.Error as exc:
        raise CacheUnreadable("Combat log cache could not be read") from exc

