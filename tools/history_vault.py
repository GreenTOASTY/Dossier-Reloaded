"""Local byte-exact archive of regular WoW saves and official combat logs. No Lua evaluation."""
import argparse
from contextlib import closing
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path, PurePosixPath
from backup_paths import OLD_NAME, backup_folder, game_folder
import re
import shutil
import sqlite3
import zlib

from journal_archive import publish_new, safe_output

GAME = game_folder()
BLOCK = 4 * 1024**2
RESERVE = 256 * 1024**2

SCHEMA = """
CREATE TABLE IF NOT EXISTS chunks(hash TEXT PRIMARY KEY, payload BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS files(hash TEXT PRIMARY KEY, size INTEGER NOT NULL, blocks TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS snapshots(id INTEGER PRIMARY KEY, created TEXT NOT NULL, signature TEXT UNIQUE NOT NULL);
CREATE TABLE IF NOT EXISTS entries(snapshot INTEGER, path TEXT, hash TEXT,
                                 PRIMARY KEY(snapshot,path));
"""


def allowed(relative):
    p = PurePosixPath(relative)
    if p.as_posix() != relative or chr(92) in relative or any(part in ('..','.') or ':' in part for part in p.parts):
        return False
    if len(p.parts) == 2 and p.parts[0] == 'Logs':
        return re.fullmatch(r'WoWCombatLog[^/]*\.txt', p.name) is not None
    return (len(p.parts) in (5, 7) and p.parts[:2] == ('WTF','Account')
            and p.parts[-2] == 'SavedVariables'
            and p.name in ('OmniView.lua','OmniView.lua.bak',OLD_NAME+'.lua',OLD_NAME+'.lua.bak'))


def sources(game):
    paths = {}
    # R4-05: the vault also keeps the save file of the old name as long as it exists
    for pattern in ('Logs/WoWCombatLog*.txt', 'WTF/Account/*/SavedVariables/OmniView.lua*',
                    'WTF/Account/*/*/*/SavedVariables/OmniView.lua*', f'WTF/Account/*/SavedVariables/{OLD_NAME}.lua*',
                    f'WTF/Account/*/*/*/SavedVariables/{OLD_NAME}.lua*'):
        for p in game.glob(pattern):
            rel = p.relative_to(game).as_posix()
            if allowed(rel) and p.is_file() and p.resolve().is_relative_to(game.resolve()):
                paths[rel] = p
    if not any(k.startswith('WTF/') for k in paths):
        raise ValueError('No OmniView save file found')
    return paths


def stamp(path):
    s = path.stat()
    return s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns


def room(directory, needed):
    if shutil.disk_usage(directory).free < needed + RESERVE:
        raise OSError('Speicherreserve erreicht. Vorherige Sicherungen bleiben erhalten.')


def backup(game, destination, *, progress=None):
    destination = safe_output(destination)
    if destination.is_relative_to(game.resolve()):
        raise ValueError('The archive target is inside the game folder')
    paths = sources(game)
    before = {name: stamp(p) for name, p in paths.items()}
    manifest = {}
    total = sum(st[2] for st in before.values())
    transferred, last_percent = 0, 0
    if progress is not None:
        progress(0, total)
    with closing(sqlite3.connect(destination, timeout=30)) as db, db:
        db.executescript(SCHEMA)
        db.execute('BEGIN IMMEDIATE')
        for name, path in sorted(paths.items()):
            digest, blocks, size = hashlib.sha256(), [], 0
            with path.open('rb') as src:
                while data := src.read(BLOCK):
                    digest.update(data)
                    key = hashlib.sha256(data).hexdigest()
                    blocks.append(key)
                    size += len(data)
                    if not db.execute('SELECT 1 FROM chunks WHERE hash=?',(key,)).fetchone():
                        packed = zlib.compress(data, 3)
                        room(destination.parent, len(packed) + BLOCK)
                        db.execute('INSERT INTO chunks VALUES(?,?)',(key,packed))
                    if progress is not None and total:
                        transferred = min(total, transferred + len(data))
                        percent = transferred * 100 // total
                        if percent < 100 and percent - last_percent >= 5:
                            progress(transferred, total)
                            last_percent = percent
            file_hash = digest.hexdigest()
            manifest[name] = file_hash
            db.execute('INSERT OR IGNORE INTO files VALUES(?,?,?)',(file_hash,size,json.dumps(blocks)))
        if before != {k: stamp(p) for k,p in sources(game).items()}:
            raise OSError('Source files changed. No new backup was made.')
        if progress is not None and total:
            progress(total, total)
        signature = hashlib.sha256(json.dumps(manifest,sort_keys=True).encode()).hexdigest()
        prior = db.execute('SELECT id FROM snapshots WHERE signature=?',(signature,)).fetchone()
        if prior:
            return prior[0]
        sid = db.execute('INSERT INTO snapshots(created,signature) VALUES(?,?)',
                         (datetime.now(timezone.utc).isoformat(),signature)).lastrowid
        db.executemany('INSERT INTO entries VALUES(?,?,?)',((sid,k,v) for k,v in manifest.items()))
        return sid


def restore(vault, sid, dest):
    with closing(sqlite3.connect(vault.resolve().as_uri()+'?mode=ro', uri=True)) as db:
        rows = db.execute('SELECT path,hash,size,blocks FROM entries JOIN files USING(hash) WHERE snapshot=? ORDER BY path',
                          (sid,)).fetchall()
        expected = db.execute('SELECT signature FROM snapshots WHERE id=?',(sid,)).fetchone()
        signature = hashlib.sha256(json.dumps({row[0]:row[1] for row in rows},sort_keys=True).encode()).hexdigest()
        if not rows or expected != (signature,):
            raise ValueError('Backup manifest missing or damaged')
        def write(stage):
            room(stage, sum(row[2] for row in rows))
            for name, file_hash, expected_size, blocks in rows:
                if not allowed(name):
                    raise ValueError('Unerwarteter Archivpfad')
                p = stage / name
                p.parent.mkdir(parents=True,exist_ok=True)
                digest = hashlib.sha256()
                with p.open('xb') as out:
                    for key in json.loads(blocks):
                        blob = db.execute('SELECT payload FROM chunks WHERE hash=?',(key,)).fetchone()
                        if not blob:
                            raise ValueError('Archive block missing')
                        data = zlib.decompress(blob[0])
                        if hashlib.sha256(data).hexdigest() != key:
                            raise ValueError('Archive block damaged')
                        out.write(data)
                        digest.update(data)
                if digest.hexdigest() != file_hash or p.stat().st_size != expected_size:
                    raise ValueError('Restore incomplete')
            return len(rows)
        return publish_new(dest,write)


def account_journals(vault):
    """R4-166: (snapshot id, path) of every account save file in the vault, newest snapshot first."""
    with closing(sqlite3.connect(Path(vault).resolve().as_uri()+'?mode=ro', uri=True)) as db:
        rows = db.execute("SELECT snapshot,path FROM entries WHERE path LIKE 'WTF/Account/%/SavedVariables/OmniView.lua' "
                          "ORDER BY snapshot DESC, path").fetchall()
    return [(sid, path) for sid, path in rows if allowed(path) and len(PurePosixPath(path).parts) == 5]


def restore_file(vault, sid, name, dest):
    """One file of a snapshot, checked block by block and as a whole, written to dest (must not exist)."""
    with closing(sqlite3.connect(Path(vault).resolve().as_uri()+'?mode=ro', uri=True)) as db:
        row = db.execute('SELECT hash,size,blocks FROM entries JOIN files USING(hash) WHERE snapshot=? AND path=?',
                         (sid, name)).fetchone()
        if not row or not allowed(name):
            raise ValueError('File not in this backup')
        file_hash, expected_size, blocks = row
        digest = hashlib.sha256()
        with Path(dest).open('xb') as out:
            for key in json.loads(blocks):
                blob = db.execute('SELECT payload FROM chunks WHERE hash=?',(key,)).fetchone()
                if not blob:
                    raise ValueError('Archive block missing')
                data = zlib.decompress(blob[0])
                if hashlib.sha256(data).hexdigest() != key:
                    raise ValueError('Archive block damaged')
                out.write(data)
                digest.update(data)
        if digest.hexdigest() != file_hash or Path(dest).stat().st_size != expected_size:
            raise ValueError('Restore incomplete')
    return Path(dest)


def forget(vault, at, logs=()):
    """QA-010: drop every state saved before `at` (seconds) except the newest one, and the named combat logs (content
    checksums) from the rest. Blocks nobody uses any more leave the file. Returns the bytes freed."""
    before = vault.stat().st_size
    limit = datetime.fromtimestamp(at, timezone.utc).isoformat()
    with closing(sqlite3.connect(vault, timeout=30)) as db:
        with db:
            db.execute('BEGIN IMMEDIATE')
            states = db.execute('SELECT id,created FROM snapshots ORDER BY id').fetchall()
            old = [sid for sid, created in states[:-1] if created < limit]
            db.executemany('DELETE FROM entries WHERE snapshot=?', ((sid,) for sid in old))
            db.executemany('DELETE FROM snapshots WHERE id=?', ((sid,) for sid in old))
            for key in logs:
                touched = [r[0] for r in db.execute("SELECT DISTINCT snapshot FROM entries WHERE hash=? AND path LIKE 'Logs/%'", (key,))]
                db.execute("DELETE FROM entries WHERE hash=? AND path LIKE 'Logs/%'", (key,))
                for sid in touched:
                    manifest = dict(db.execute('SELECT path,hash FROM entries WHERE snapshot=?', (sid,)).fetchall())
                    signature = hashlib.sha256(json.dumps(manifest, sort_keys=True).encode()).hexdigest()
                    if not manifest or db.execute('SELECT 1 FROM snapshots WHERE signature=? AND id<>?', (signature, sid)).fetchone():
                        db.execute('DELETE FROM entries WHERE snapshot=?', (sid,))
                        db.execute('DELETE FROM snapshots WHERE id=?', (sid,))
                    else:
                        db.execute('UPDATE snapshots SET signature=? WHERE id=?', (signature, sid))
            db.execute('DELETE FROM files WHERE hash NOT IN (SELECT hash FROM entries)')
            used = {key for (blocks,) in db.execute('SELECT blocks FROM files') for key in json.loads(blocks)}
            unused = [(key,) for (key,) in db.execute('SELECT hash FROM chunks') if key not in used]
            db.executemany('DELETE FROM chunks WHERE hash=?', unused)
        if shutil.disk_usage(vault.parent).free > before + RESERVE:  # without room the file only stops growing
            db.execute('VACUUM')
    return max(0, before - vault.stat().st_size)


def status(vault):
    with closing(sqlite3.connect(vault.resolve().as_uri()+'?mode=ro', uri=True)) as db:
        return dict(snapshots=db.execute('SELECT count(*) FROM snapshots').fetchone()[0],
                    files=db.execute('SELECT count(*) FROM files').fetchone()[0],
                    archive_bytes=vault.stat().st_size,
                    latest_source_bytes=db.execute('SELECT sum(size) FROM entries JOIN files USING(hash) '
                        'WHERE snapshot=(SELECT max(id) FROM snapshots)').fetchone()[0])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vault',type=Path)
    sub = parser.add_subparsers(dest='operation',required=True)
    b = sub.add_parser('backup')
    b.add_argument('--game',type=Path,default=GAME)
    r = sub.add_parser('restore')
    r.add_argument('snapshot',type=int)
    r.add_argument('destination',type=Path)
    sub.add_parser('status')
    args=parser.parse_args()
    if args.vault is None:
        args.vault = backup_folder() / "history.sqlite"
    if args.operation=='backup':
        print('Sicherungsstand',backup(args.game,args.vault))
    elif args.operation=='restore':
        print('Dateien hashgeprüft wiederhergestellt',restore(args.vault,args.snapshot,args.destination))
    else:
        print(json.dumps(status(args.vault)))
