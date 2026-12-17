"""Lossless, seekable private day files for the in-game combat log reader.

A block never crosses a source file or calendar day. Its dictionary stores original bytes,
including delimiters, timestamps, unknown records and line endings. There is no CSV rewrite.
"""
from collections import Counter
from datetime import datetime
from contextlib import suppress
import hashlib
import json
import lzma
import os
from pathlib import Path
import re
import shutil
import tempfile

from journal_archive import require
from journal_history import lua_bytes, own_part, pack_bytes, publish, retire_legacy

BLOCK = 256
PACKED_BLOCK = 1024                   # 30 % smaller than 256, still one step of a frame
SPAN, VOLUMES = 16, 2                 # days per add-on, add-ons
VOLUME_BYTES = 120 * 1024 * 1024
CACHE_VERSION = 1
PREFIX = "OmniView_Log_"
SIGN = b"-- OmniView private combat events v1\n"
PACKED_SIGN = b"-- OmniView private packed combat events v1\n"
STAMP = re.compile(rb"^(\d{1,2})/(\d{1,2})/(\d{4}) (\d{1,2}):(\d{2}):(\d{2})\.(\d{1,6})  ")
TOKENS = re.compile(rb"[^,]*,|[^,]+$")


def timestamp(raw):
    match = STAMP.match(raw)
    if not match:
        return None
    month, day, year, hour, minute, second = map(int, match.groups()[:6])
    try:
        date = datetime(year, month, day, hour, minute, second)
    except ValueError:
        return None
    return f"{year:04d}{month:02d}{day:02d}", hour * 3600 + minute * 60 + second, int(match[7].ljust(6, b"0"))


def code(n):
    if n < 64:
        return bytes([35 + n])
    n -= 64
    if n < 26 * 90:
        return bytes((99 + n // 90, 35 + n % 90))
    return bytes((125, 35 + n // 8100, 35 + n // 90 % 90, 35 + n % 90))


def pack(lines):
    pieces = []
    for line in lines:
        # Split the repeated timestamp prefix and the timestamp/event boundary.
        head, sep, body = line.partition(b"  ")
        if sep:
            chunks = [head[:-7], head[-7:] + sep]
            chunks.extend(TOKENS.findall(body))
        else:
            chunks = [line]
        pieces.append(chunks)
    freq = Counter(token for row in pieces for token in row)
    tokens = sorted(freq, key=freq.get, reverse=True)
    require(len(tokens) < 729000, "Dictionary too large")
    codes = {word: code(i) for i, word in enumerate(tokens)}
    dictionary = b"".join(str(len(w)).encode() + b":" + w for w in tokens)
    rows = b"".join(b"".join(codes[w] for w in row) + b"\n" for row in pieces)
    return dictionary, rows


def unpack(dictionary, rows):
    words = []
    p = 0
    while p < len(dictionary):
        colon = dictionary.index(b":", p)
        end = colon + 1 + int(dictionary[p:colon])
        words.append(dictionary[colon + 1:end])
        p = end
    for row in rows.split(b"\n")[:-1]:
        out = []
        it = iter(row)
        for value in it:
            n = value - 35
            if n == 90:
                n = 64 + (next(it)-35)*8100 + (next(it)-35)*90 + next(it)-35
            elif n >= 64:
                n = 64 + (n-64)*90 + next(it)-35
            out.append(words[n])
        yield b"".join(out)


def blocks_of(path, expected):
    """Blocks of one packed log: (day, first line, start, low, high, lines). Checks the whole file."""
    batch, day, first, start, origin = [], "00000000", 1, -1, None
    digest = hashlib.sha256()

    def block():
        times = [t[1] for line in batch if (t := timestamp(line))]
        low, high = (min(times), max(times)) if times else (-1, -1)
        return day, first, start, low, high, batch
    with lzma.open(path, "rb") as f:
        for line_no, raw in enumerate(f, 1):
            digest.update(raw)
            stamp = timestamp(raw)
            target = stamp[0] if stamp else day
            if target != day or len(batch) == PACKED_BLOCK:
                if batch:
                    yield block()
                batch, day, first = [], target, line_no
            if stamp and origin is None:
                origin = datetime.strptime(day, '%Y%m%d').toordinal(), stamp[1] * 1000000 + stamp[2]
            if stamp and not batch:
                start = origin[1] - (datetime.strptime(day, '%Y%m%d').toordinal() - origin[0]) * 86400000000
            batch.append(raw)
        if batch:
            yield block()
    require(digest.hexdigest() == expected, "Combat log checksum")


def prepared(path, expected, cache, body=False):
    """File with the packed blocks of one log, made once per log. Each entry is a head line (day, lines, original
    bytes, size) and the block without the number of its log. The first line lists the days."""
    target = Path(cache) / (path.name + ".days")
    with suppress(OSError, ValueError):
        with target.open("rb") as file:
            head = json.loads(file.readline())
            if head["v"] == CACHE_VERSION and head["sha"] == expected and not (body and head.get("short")):
                return target, head["days"]
    work, days = target.with_name("." + target.name + ".tmp"), set()
    target.parent.mkdir(parents=True, exist_ok=True)
    try:
        with work.open("w+b") as body, tempfile.TemporaryFile(dir=target.parent) as parts:
            for day, first, start, low, high, batch in blocks_of(path, expected):
                dictionary, rows = pack(batch)
                require(list(unpack(dictionary, rows)) == batch, "Combat log comparison failed")
                part = (b"%d,%d,%d,%d,%d," % (first, start, low, high, len(batch))
                        + pack_bytes(dictionary) + b"," + pack_bytes(rows) + b"},\n")
                days.add(day)
                parts.write(b"%s %d %d %d\n" % (day.encode(), len(batch), sum(map(len, batch)), len(part)) + part)
            body.write(json.dumps(dict(v=CACHE_VERSION, sha=expected, days=sorted(days))).encode() + b"\n")
            parts.seek(0)
            shutil.copyfileobj(parts, body)
        os.replace(work, target)
    finally:
        work.unlink(missing_ok=True)
    return target, sorted(days)


def span(day):
    return datetime.strptime(day, "%Y%m%d").toordinal() // SPAN if day != "00000000" else None


def write_volumes(addons, paths, expected, cache):
    """Single events of the newest days in VOLUMES add-ons of SPAN days each; a new span replaces the oldest one.
    Earlier days stay in the Companion, their results per session and minute stay in the game."""
    logs = [(number, *prepared(path, expected[path.name], cache)) for number, path in enumerate(paths, 1)]
    spans = {span(day) for _, _, days in logs for day in days} - {None}
    newest = max(spans, default=0)
    for old in Path(cache).glob("*.days"):
        if old.name not in {file.name for _, file, _ in logs}:
            old.unlink()
    for at, (number, file, held) in enumerate(logs):
        old = all(span(day) is None or span(day) <= newest - VOLUMES for day in held) and spans
        if old:         # the game no longer gets this log: only its list of days is kept
            with file.open("rb") as source:
                head = json.loads(source.readline())
            if not head.get("short"):
                file.write_bytes(json.dumps(dict(head, short=True)).encode() + b"\n")
        else:
            logs[at] = (number, *prepared(paths[number - 1], expected[paths[number - 1].name], cache, True))
    index = []
    for group in range(newest - VOLUMES + 1, newest + 1):
        slot = group % VOLUMES + 1
        with tempfile.TemporaryDirectory(dir=cache, prefix=".volume-") as work:
            work, days = Path(work), {}
            for number, file, held in logs:
                wanted = {day for day in held if span(day) == group}
                # lines without a time before the first dated one belong to the day after them
                if "00000000" in held and min((span(d) for d in held if span(d) is not None), default=newest) == group:
                    wanted.add("00000000")
                if not wanted:
                    continue
                with file.open("rb") as source:
                    source.readline()
                    while head := source.readline():
                        day, count, raw, size = head.split()
                        part = source.read(int(size))
                        if (day := day.decode()) in wanted:
                            part = b"{%d," % number + part
                            info = days.setdefault(day, [0, hashlib.sha256(), 0, 0])
                            info[0] += int(count)
                            info[1].update(part)
                            info[2] += int(raw)
                            info[3] += len(part)
                            with (work / day).open("ab") as out:
                                out.write(part)
            total = 0
            for day in sorted(days, reverse=True):      # an unusually full span keeps its newest days
                total += days[day][3]
                if total > VOLUME_BYTES and day != max(days):
                    del days[day]
            name = PREFIX + f"Packed{slot}"
            folder = addons / name
            title = b"\n## Title: OmniView - Combat log events"
            own_part(folder, "Events.lua", PACKED_SIGN, title)
            if not days:
                retire_legacy(addons, name, ("Events.lua", name + ".toc"))
                continue
            entries = [(day, i[0], i[3], i[1].hexdigest(), slot, i[2]) for day, i in sorted(days.items())]
            mark = b"-- " + hashlib.sha256(repr(entries).encode()).hexdigest().encode() + b"\n"
            data = folder / "Events.lua"
            current = b""
            if data.is_file():
                with data.open("rb") as file:
                    file.readline()
                    current = file.readline()
            if current != mark:
                publish(folder, "Events.lua", name + ".toc", volume_text(work, entries, slot, mark), manifest=volume_toc(slot))
            index += entries
    return sorted(index)


def volume_text(work, entries, slot, mark):
    yield PACKED_SIGN + mark + b"OmniViewPackedCombatLog%d={bank=%d,days={\n" % (slot, slot)
    for day, _, _, token, _, _ in entries:
        yield b'["' + day.encode() + b'"]={token="' + token.encode() + b'",blocks={\n'
        with (work / day).open("rb") as file:
            while chunk := file.read(1048576):
                yield chunk
        yield b"}},\n"
    yield b"}}\n"


def volume_toc(slot):
    return (f"## Interface: 16001\n## Title: OmniView - Combat log events {slot}\n## Title-deDE: OmniView - Kampflog einzeln {slot}\n"
            "## Group: OmniView\n## Notes: Data only, created by the Companion, read on demand\n"
            "## Notes-deDE: Nur Daten, vom Companion erzeugt, bei Bedarf gelesen\n"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\nEvents.lua\n").encode()


def write_days(addons, vault, paths, cache=None):
    import combatlog_vault as V
    expected = {v["packed"]: k for k, v in V.load(vault)["files"].items()}
    days = {}
    addons = Path(addons).resolve()
    require(addons.name.lower() == "addons" and addons.is_dir(), "AddOns folder missing")
    reader = addons / "OmniView" / "Workspace" / "LogEvents.lua"
    if reader.is_file() and "E.PACKED=2" in reader.read_text(encoding="utf-8"):
        if cache is not None:
            return write_volumes(addons, paths, expected, Path(cache) / "Combat events")
        with tempfile.TemporaryDirectory() as work:
            return write_volumes(addons, paths, expected, Path(work))
    with tempfile.TemporaryDirectory(dir=addons, prefix=".ovlog-") as work:
        def flush(day, batch, number, first, start):
            if not batch:
                return
            dictionary, rows = pack(batch)
            require(list(unpack(dictionary, rows)) == batch, "Combat log comparison failed")
            times = [t[1] for line in batch if (t := timestamp(line))]
            low, high = (min(times), max(times)) if times else (-1, -1)
            part = (b"{%d,%d,%d,%d,%d,%d," % (number, first, start, low, high, len(batch))
                    + lua_bytes(dictionary) + b"," + lua_bytes(rows) + b"},\n")
            info = days.setdefault(day, [0, hashlib.sha256()])
            info[0] += len(batch)
            info[1].update(part)
            with (Path(work) / day).open("ab") as f:
                f.write(part)

        for number, path in enumerate(paths, 1):
            batch, day, first, start, origin = [], "00000000", 1, -1, None
            digest = hashlib.sha256()
            with lzma.open(path, "rb") as f:
                for line_no, raw in enumerate(f, 1):
                    digest.update(raw)
                    stamp = timestamp(raw)
                    target = stamp[0] if stamp else day
                    if target != day or len(batch) == BLOCK:
                        flush(day, batch, number, first, start)
                        batch, day, first = [], target, line_no
                    if stamp and origin is None:
                        origin = datetime.strptime(day, '%Y%m%d').toordinal(), stamp[1] * 1000000 + stamp[2]
                    if stamp and not batch:
                        start = origin[1] - (datetime.strptime(day, '%Y%m%d').toordinal() - origin[0]) * 86400000000
                    batch.append(raw)
                flush(day, batch, number, first, start)
            require(digest.hexdigest() == expected[path.name], "Combat log checksum")

        index = []
        for day, (count, digest) in sorted(days.items()):
            token = digest.hexdigest()
            name = PREFIX + day
            folder = addons / name
            require(not folder.is_symlink() and not folder.is_junction(), "The combat log folder is a link")
            folder.mkdir(exist_ok=True)
            data = folder / "Events.lua"
            toc = folder / (name + ".toc")
            manifest = ("## Interface: 16001\n## Title: OmniView - Combat log %s\n"
                        "## Dependencies: OmniView\n## LoadOnDemand: 1\nEvents.lua\n" % day).encode()
            for target, marker in ((data, SIGN), (toc, b"## Interface: 16001\n## Title: OmniView - Combat log ")):
                require(not target.is_symlink(), "The file is a link")
                if target.exists():
                    with target.open("rb") as f:
                        require(f.read(len(marker)) == marker, "Unknown combat log file")
            new = Path(work) / "Events.lua"
            with new.open("wb") as out, (Path(work) / day).open("rb") as src:
                out.write(SIGN + b'OmniViewLog' + day.encode() + b'={token="' + token.encode() + b'",blocks={\n')
                while chunk := src.read(1048576):
                    out.write(chunk)
                out.write(b"}}\n")
            size = new.stat().st_size
            if not data.exists() or data.stat().st_size != size or file_hash(new) != file_hash(data):
                os.replace(new, data)
            if not toc.exists() or toc.read_bytes() != manifest:
                tmp = Path(work) / "day.toc"
                tmp.write_bytes(manifest)
                os.replace(tmp, toc)
            index.append((day, count, size, token))
    return index


def retire_daily_logs(addons):
    addons = Path(addons).resolve()
    for folder in addons.glob(PREFIX + "????????"):
        day = folder.name.removeprefix(PREFIX)
        if re.fullmatch(r"\d{8}", day):
            own_part(folder, "Events.lua", SIGN, b"\n## Title: OmniView - Combat log " + day.encode() + b"\n")
            retire_legacy(addons, folder.name, ("Events.lua", folder.name + ".toc"))


def file_hash(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").digest()
