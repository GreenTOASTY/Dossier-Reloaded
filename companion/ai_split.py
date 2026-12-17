"""Owner 16.12.2026: cut a finished export into parts an AI chat accepts. The export itself stays untouched.

Text exports (OMNIVIEW-AI/1) are cut between two rows. Every part is complete on its own: the whole explanation,
all data types and the session, character and time that apply at its start. SQLite files and archives are cut by
size into ZIP files; they only work together, the note beside them says how. Before the parts get their name they
are put together once and compared with the original."""
from hashlib import sha256
import os
from pathlib import Path
import shutil
import tempfile
import zipfile

MB = 1024 * 1024
# Upload limits from the providers' own help pages, read on 16.12.2026, with some room below them:
# OpenAI 512 MB per file and 2 million tokens per text file; Google 100 MB per file, 10 files per message;
# Anthropic 20 files per chat, its pages name both 30 MB and 500 MB per file, the smaller one counts here.
PROVIDERS = {
    "chatgpt": dict(text=5 * MB, file=480 * MB, files=10),
    "claude": dict(text=28 * MB, file=28 * MB, files=20),
    "gemini": dict(text=95 * MB, file=95 * MB, files=10),
    "other": dict(text=5 * MB, file=20 * MB, files=10),
}
LEAST = 64 * 1024
ROWS, END = "@part-rows", "@part-end"


def is_text(source):
    with Path(source).open("rb") as file:
        return file.read(12) == b"OMNIVIEW-AI/"


def digest(path):
    checksum = sha256()
    with Path(path).open("rb") as file:
        while block := file.read(MB):
            checksum.update(block)
    return checksum.hexdigest()


def _note(kind, name, count, checksum, lang):
    german = lang == "de"
    if kind == "text":
        return (f"{name}: {count} Teile. Jeder Teil ist für sich lesbar und enthält die Erklärung, die Datenarten und den "
                f"Stand an seinem Anfang. Lade so viele Teile hoch, wie du für deine Frage brauchst, und sage der KI, "
                f"dass sie zusammengehören.\n" if german else
                f"{name}: {count} parts. Every part can be read on its own and contains the explanation, the data types "
                f"and the state at its start. Upload as many parts as your question needs and tell the AI that they "
                f"belong together.\n")
    code = (f"import glob, zipfile\n"
            f"with open({name!r}, 'wb') as out:\n"
            f"    for part in sorted(glob.glob('*-of-{count:03d}.zip')):\n"
            f"        z = zipfile.ZipFile(part)\n"
            f"        out.write(z.read(z.namelist()[0]))\n")
    intro = (f"{name}: {count} Teile. Sie funktionieren nur zusammen. Lade alle Teile und diesen Text hoch. Die KI muss "
             f"Dateien mit Python bearbeiten können und setzt sie so zusammen:\n\n" if german else
             f"{name}: {count} parts. They only work together. Upload all parts and this text. The AI must be able to work "
             f"on files with Python and puts them together like this:\n\n")
    return f"{intro}{code}\nSHA-256: {checksum}\n"


def _split_text(source, folder, limit):
    """Cuts between rows; returns the paths of the parts."""
    parts, head = [], []
    out, size, state = None, 0, {}
    clock = None
    with source.open("rb") as file:
        for line in file:
            head.append(line)
            if line == b"@data\n":
                break
        else:
            raise ValueError("Not a complete OmniView text export")
        head = b"".join(head)
        reserve = len(head) + 1024
        if reserve + LEAST > limit:
            raise ValueError("The parts would be too small for the explanation")

        def begin():
            nonlocal out, size
            parts.append(folder / f"{len(parts) + 1:03d}")
            out = parts[-1].open("wb")
            context = [state[k] for k in ("@session", "@actor") if k in state]
            if clock is not None:
                context.append(b"@time " + _iso(clock) + b"\n")
            out.write(head + b"".join(context) + ROWS.encode() + b"\n")
            size = out.tell()

        begin()
        for line in file:
            if len(line) + reserve > limit:
                raise ValueError("One row alone is larger than a part")
            if size + len(line) + 64 > limit:
                out.write(END.encode() + b"\n")
                out.close()
                begin()
            out.write(line)
            size += len(line)
            if line.startswith(b"@"):
                key = line.split(b" ", 1)[0].decode("ascii", "replace")
                if key == "@time":
                    clock = _seconds(line[6:].strip())
                else:
                    state[key] = line
            elif clock is not None:
                cells = line.split(b"\t", 2)
                if len(cells) > 1 and cells[1].startswith(b"+"):
                    clock += float(cells[1].strip())
        out.write(END.encode() + b"\n")
        out.close()
    return parts


def _iso(at):
    """Whole seconds and, where needed, their fraction: the next row counts from this very moment."""
    from datetime import datetime, timedelta
    moment = datetime(1970, 1, 1) + timedelta(seconds=round(at, 3))
    text = moment.strftime("%Y-%m-%d %H:%M:%S")
    return (text + (f".{moment.microsecond // 1000:03d}" if moment.microsecond else "")).encode()


def _seconds(text):
    from datetime import datetime
    return (datetime.fromisoformat(text.decode("ascii")) - datetime(1970, 1, 1)).total_seconds()


def _split_file(source, folder, limit):
    parts = []
    margin = max(LEAST // 4, min(2 * MB, limit // 10))
    block = min(MB, max(4096, margin // 2))
    with source.open("rb") as file:
        data = file.read(block)
        while data:
            parts.append(folder / f"{len(parts) + 1:03d}")
            with zipfile.ZipFile(parts[-1], "w", compression=zipfile.ZIP_DEFLATED) as package:
                with package.open(f"{source.name}.{len(parts):03d}", "w", force_zip64=True) as member:
                    while data:
                        member.write(data)
                        data = file.read(block)
                        if package.fp.tell() + margin > limit:
                            break
    return parts


def _joined(parts, text):
    """The original again, block by block."""
    first = True
    for part in parts:
        if text:
            with part.open("rb") as file:
                if first:
                    for line in file:
                        if line == ROWS.encode() + b"\n":
                            break
                        yield line
                    first = False
                else:
                    for line in file:
                        if line == ROWS.encode() + b"\n":
                            break
                held = None
                for line in file:
                    if held is not None:
                        yield held
                    held = line
                if held != END.encode() + b"\n":
                    raise ValueError("A part is incomplete")
        else:
            with zipfile.ZipFile(part) as package, package.open(package.namelist()[0]) as member:
                while block := member.read(MB):
                    yield block


def join(parts, target):
    """Puts parts together again; used by the check and the tests."""
    parts = sorted(Path(p) for p in parts)
    text = is_text(parts[0])
    with Path(target).open("wb") as out:
        for block in _joined(parts, text):
            out.write(block)
    return Path(target)


def split(source, limit, lang="de"):
    """Returns the folder with the checked parts and their numbers; None when the file already fits."""
    source = Path(source).resolve(strict=True)
    if "\n" in source.name or "\r" in source.name:
        raise ValueError("Unusable file name")
    limit = int(limit)
    if limit < LEAST * 2:
        raise ValueError("The parts would be too small")
    if source.stat().st_size <= limit:
        return None
    text = is_text(source)
    if shutil.disk_usage(source.parent).free < source.stat().st_size * 2 + 64 * MB:
        raise OSError("Not enough free space for the parts")
    checksum = digest(source)
    word = "Teile" if lang == "de" else "parts"
    with tempfile.TemporaryDirectory(prefix=".omniview-split-", dir=source.parent) as staging:
        work = Path(staging) / "parts"
        work.mkdir()
        parts = (_split_text if text else _split_file)(source, work, limit)
        if max(p.stat().st_size for p in parts) > limit:
            raise ValueError("A part became larger than allowed")
        again = sha256()
        for block in _joined(parts, text):
            again.update(block)
        if again.hexdigest() != checksum or digest(source) != checksum:
            raise ValueError("The parts do not add up to the original")
        for n, part in enumerate(parts, 1):
            part.rename(work / f"{source.stem} {n:03d}-of-{len(parts):03d}{'.txt' if text else '.zip'}")
        (work / ("LIESMICH.txt" if lang == "de" else "README.txt")).write_text(
            _note("text" if text else "file", source.name, len(parts), checksum, lang), encoding="utf-8", newline="\n")
        n = 1
        while (folder := source.with_name(f"{source.stem} {word}{'' if n == 1 else ' ' + str(n)}")).exists():
            n += 1
        os.rename(work, folder)
    return folder, dict(parts=len(parts), text=text, bytes=source.stat().st_size)
