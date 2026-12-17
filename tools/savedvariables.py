"""Data-only subset of the WoW SavedVariables format. No Lua evaluation."""
from backup_paths import OLD_NAME
import math
import os
import re
from pathlib import Path

# Years of Full journal: the reader holds the whole file in memory (about ten times its size as objects).
FILE_LIMIT = 4 * 1024 * 1024 * 1024
NUMBER = r"-?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?"
TOKEN = re.compile(
    r"(?P<space>\s+|--\[(?P<eq>=*)\[[\s\S]*?\](?P=eq)\]|--[^\n\r]*)|(?P<number>" + NUMBER + r")|"
    r"(?P<word>[A-Za-z_][A-Za-z_0-9]*)|(?P<quote>[\"'])|(?P<symbol>[{}\[\]=,;])"
)
PLAIN = {q: re.compile("[^" + q + "\\\\\\n\\r]*") for q in "\"'"}
ESCAPES = {"a":7, "b":8, "f":12, "n":10, "r":13, "t":9, "v":11,
           '"':34, "'":39, "\\":92}


class Invalid(ValueError):
    """Report a reason without including potentially personal source contents."""


def bounded(path, limit=FILE_LIMIT):
    with Path(path).open("rb") as handle:
        size = os.fstat(handle.fileno()).st_size
        if size > limit:
            raise Invalid("File too large")
        # A large fixed read can commit gigabytes on Windows even for a small file.
        raw = handle.read(size + 1)
        if len(raw) <= size:
            return raw
        grown = bytearray(raw)
        while len(grown) <= limit:
            chunk = handle.read(min(1024 * 1024, limit - len(grown) + 1))
            if not chunk:
                return bytes(grown)
            grown.extend(chunk)
        raise Invalid("File too large")


class Reader:
    def __init__(self, source):
        self.source = source
        self.pos = self.cells = 0
        self.journal_bytes = None
        self.advance()

    def string(self, quote):
        result = bytearray()
        src = self.source
        plain = PLAIN[quote]
        while self.pos < len(src):
            start = self.pos
            # Regex skip instead of a per-character loop: the reader's former hot spot (BL-15).
            self.pos = plain.match(src, start).end()
            result.extend(src[start:self.pos].encode("utf-8", "surrogateescape"))
            if self.pos >= len(src):
                break
            c = src[self.pos]
            self.pos += 1
            if c == quote:
                return result.decode("utf-8", "surrogateescape")
            if c != "\\" or self.pos >= len(src):
                break
            c = src[self.pos]
            self.pos += 1
            if c in ESCAPES:
                result.append(ESCAPES[c])
            elif c in "\r\n":
                if c == "\r" and src[self.pos:self.pos + 1] == "\n":
                    self.pos += 1
                result.append(10)
            elif c in "0123456789":
                digits = c
                while len(digits) < 3 and self.pos < len(src) and src[self.pos] in "0123456789":
                    digits += src[self.pos]
                    self.pos += 1
                if int(digits) > 255:
                    break
                result.append(int(digits))
            else:
                break
        raise Invalid("Invalid string")

    def advance(self):
        self.previous_end = self.pos
        src = self.source
        while self.pos < len(src):
            match = TOKEN.match(src, self.pos)
            if not match:
                raise Invalid("Unsupported SavedVariables syntax")
            self.pos = match.end()
            kind = match.lastgroup
            if kind == "space":
                continue
            self.start = match.start()
            value = match.group()
            if kind == "quote":
                kind, value = "string", self.string(value)
            self.kind, self.value = kind, value
            return
        self.kind, self.value = "end", None

    def symbol(self, value):
        return self.kind == "symbol" and self.value == value

    def expect(self, value):
        if not self.symbol(value):
            raise Invalid("Unerwartetes Trennzeichen")
        self.advance()

    def value_at(self, depth, account_root=False):
        if depth > 64:
            raise Invalid("Verschachtelungslimit")
        kind, value = self.kind, self.value
        if self.symbol("{"):
            self.advance()
            result, next_index = {}, 1
            while not self.symbol("}"):
                self.cells += 1
                if self.cells > 10_000_000:
                    raise Invalid("Elementlimit")
                if self.symbol("["):
                    self.advance()
                    if self.kind not in ("string", "number"):
                        raise Invalid("Invalid table key")
                    key = self.value_at(depth + 1)
                    self.expect("]")
                    self.expect("=")
                elif self.kind == "word" and self.value not in ("true", "false", "nil"):
                    key = self.value
                    self.advance()
                    self.expect("=")
                else:
                    key = next_index
                    next_index += 1
                if key in result:
                    raise Invalid("Duplicate table key")
                start = self.start
                item = self.value_at(depth + 1)
                if account_root and key == "reloaded":
                    self.journal_bytes = len(self.source[start:self.previous_end].encode("utf-8", "surrogateescape"))
                if item is not None:
                    result[key] = item
                if self.symbol(",") or self.symbol(";"):
                    self.advance()
                elif not self.symbol("}"):
                    raise Invalid("Tabellensyntax")
            self.advance()
            return result
        self.advance()
        if kind == "string":
            return value
        if kind == "word" and value in ("true", "false", "nil"):
            return {"true":True, "false":False, "nil":None}[value]
        if kind == "number":
            n = float(value) if re.search(r"[.eE]", value) else int(value)
            if not math.isfinite(n):
                raise Invalid("Nicht endliche Zahl")
            if type(n) is float and n.is_integer() and abs(n) <= 9007199254740991:
                return int(n)
            return n
        raise Invalid("Nur Datenliterale zugelassen")

    def roots(self):
        result = {}
        while self.kind != "end":
            if self.kind != "word" or self.value in result:
                raise Invalid("Invalid or duplicate root")
            key = self.value
            self.advance()
            self.expect("=")
            result[key] = self.value_at(0, account_root=(key in ("OmniViewDB", LEGACY_ACCOUNT)))
            if self.symbol(";"):
                self.advance()
        return result


# R4-05: before the rename the add-on saved under its old name. A file of the
# old name is read as if it were the new one, unless the add-on already moved the data (marker movedTo).
LEGACY_ACCOUNT, LEGACY_CHARACTER = OLD_NAME + "DB", OLD_NAME + "DBChar"
LEGACY_FILE, CURRENT_FILE = OLD_NAME + ".lua", "OmniView.lua"


def adopt_legacy(roots):
    for new, old in (("OmniViewDB", LEGACY_ACCOUNT), ("OmniViewDBChar", LEGACY_CHARACTER)):
        value = roots.get(old)
        if new not in roots and isinstance(value, dict) and "movedTo" not in value:
            roots[new] = value
    return roots


def save_files(folders):
    """One save file per SavedVariables folder: OmniView.lua, or the one of the old name while only that exists."""
    folders = list(folders)
    found = {}
    for name in (LEGACY_FILE, CURRENT_FILE):
        for folder in folders:
            path = Path(folder) / name
            if path.is_file():
                found[Path(folder)] = path
    return sorted(found.values())


def display_text(text):
    """Render an arbitrary Lua string as valid text without changing its stored value."""
    return re.sub(r"[\udc80-\udcff]", "�", text) if isinstance(text, str) else text


def read(path, stats=None):
    # Lua strings can contain arbitrary client bytes, including inside packed journal segments.
    reader = Reader(bounded(path).decode("utf-8-sig", "surrogateescape"))
    roots = adopt_legacy(reader.roots())
    if stats is not None:
        stats["journal_bytes"] = reader.journal_bytes
    return roots


def lua(value):
    if isinstance(value, dict):
        return "{" + ",".join("[" + lua(k) + "]=" + lua(v) for k,v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ",".join(lua(v) for v in value) + "}"
    if isinstance(value, str):
        def escape_byte(match):
            code = ord(match[0])
            return "\\%03d" % (code - 0xDC00 if code >= 0xDC80 else code)
        return '"' + re.sub(r'["\\\x00-\x1f\x7f\udc80-\udcff]', escape_byte, value) + '"'
    if value is None:
        return "nil"
    if type(value) is bool:
        return "true" if value else "false"
    if type(value) in (float, int) and math.isfinite(value):
        return repr(value)
    raise Invalid("Unknown data type")


def write(path, roots):
    with Path(path).open("x", encoding="utf-8", newline="\n") as out:
        for name, value in roots.items():
            if not re.fullmatch(r"[A-Za-z_][A-Za-z_0-9]*", name):
                raise Invalid("Invalid root name")
            out.write(name + " = " + lua(value) + "\n")
