"""R4-171: rows of combat.damagemeter@2 (format: OmniView/Journal/MeterFormat.lua) and the single amounts in them."""
import re

NUMBERS = {"amountPerSecond", "amount", "overkillAmount", "totalAmount", "deathTimeSeconds", "deathRecapID", "maxAmount", "durationSeconds"}
NUMBER = re.compile(r"([A-Za-z]+)=(-?\d[\d.eE+-]*)(?=[,}]|$)")
MARK, POINT, MAX_LIST = "\2", "\4", 60
NAME = re.compile(r"C_DamageMeter\.GetCombatSession(Source)?From(ID|Type)\[(-?\d+),(-?\d+)(?:,(.+))?\]$")


def number(value):
    return f"{value:.14g}"


def numeric(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


def apart(text):
    """Fixed part, names and texts of the numbers."""
    names, values = [], []

    def take(m):
        if m[1] not in NUMBERS or numeric(m[2]) is None:
            return m[0]
        names.append(m[1])
        values.append(m[2])
        return m[1] + "=" + MARK
    return NUMBER.sub(take, text), names, values


def names_in(fixed):
    return re.findall("([A-Za-z]+)=" + MARK, fixed)


def braces(text, at):
    depth = 0
    for i in range(at, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if not depth:
                return i + 1
    return None


def parse(text):
    """Answer text -> (text before the list, entries in order, text behind it); None for another shape."""
    m = re.match(r"\{[A-Za-z]+\.(?=\{)", text)
    end = m and braces(text, m.end())
    if not end:
        return None
    inner, entries = text[m.end():end], {}
    long = inner.startswith("{n=")
    at = (inner.find(",") + 1 or len(inner) - 1) if long else 1
    while at < len(inner) - 1:
        head = re.compile(r"(\d*)\.?").match(inner, at)
        stop = braces(inner, head.end()) if inner[head.end():head.end() + 1] == "{" else None
        if not stop:
            return None
        entries[len(entries) + 1 if long else int(head[1])] = inner[head.end():stop]
        at = stop + 1
    return text[:m.end()], [entries[i] for i in sorted(entries)], text[end:]


def list_text(entries):
    if len(entries) > MAX_LIST:
        return "{n=%d,%s}" % (len(entries), ",".join(entries))
    return "{" + ",".join(f"{i}.{entries[int(i) - 1]}" for i in sorted(str(n + 1) for n in range(len(entries)))) + "}"


class State:
    __slots__ = ("head", "head_values", "keys", "values", "order", "seconds")


def read(f, old=None, get=None):
    """State of a row; old: state of its base row, get(seq): the fields of another row. None when a row is missing."""
    if not f.get("head") and old is None:
        return None
    s = State()
    s.head, s.seconds, s.head_values = f.get("head") or old.head, f.get("seconds"), ""
    s.keys = [] if f.get("head") else list(old.keys)
    s.values = {} if f.get("head") else dict(old.values)
    for key in f.get("keys") or ():
        m = re.fullmatch(POINT + r"(\d+)\.(\d+)", key)
        if m:
            row = get and get((f.get("from") or ())[int(m[1]) - 1])
            if not row or len(row.get("keys") or ()) < int(m[2]):
                return None
            key = row["keys"][int(m[2]) - 1]
        s.keys.append(key)
    for part in (f.get("data") or "").split(";"):
        i, colon, value = part.partition(":")
        if colon:
            if i == "0":
                s.head_values = value
            else:
                s.values[int(i)] = value
    if any(i not in s.values for i in range(1, len(s.keys) + 1)):
        return None
    if f.get("order"):
        s.order = [int(i) for i in re.findall(r"\d+", f["order"])]
    else:
        s.order = sorted(range(1, len(s.keys) + 1), key=lambda i: (-(numeric(s.values[i].split(",")[0]) or 0), i))
    return s


def entry_values(names, text, seconds):
    stored, out, n = text.split(","), [], 0
    whole = stored[0]
    for name in names:
        if name == "totalAmount":
            out.append(whole)
            continue
        n += 1
        value = stored[n] if n < len(stored) else ""
        if not value:
            if name == "amountPerSecond":
                amount = numeric(whole) or 0
                value = number(amount / (numeric(seconds) or 1)) if amount else "0"
            else:
                value = whole if name == "amount" else "0"
        out.append(value)
    return out


def filled(fixed, values):
    it = iter(values)
    return re.sub(MARK, lambda m: next(it), fixed)


def text_of(s):
    """The client's answer again, in the text form of Journal/StateStream.lua."""
    totals = [numeric(s.values[i].split(",")[0]) or 0 for i in s.order]
    default = {"maxAmount": number(max([0, *totals])), "totalAmount": number(sum(totals)),
               "durationSeconds": number(numeric(s.seconds) // 1) if s.seconds else "0"}
    entries = [filled(s.keys[i - 1], entry_values(names_in(s.keys[i - 1]), s.values[i], s.seconds)) for i in s.order]
    plain = s.head.replace(MARK + "L", "\3")
    stored = s.head_values.split(",")
    values = [(stored[n] if n < len(stored) and stored[n] else default.get(name, "0")) for n, name in enumerate(names_in(plain))]
    return filled(plain, values).replace("\3", list_text(entries))


class Meter:
    """Takes the rows of both versions in journal order; gives every answer as text and what was new in it."""

    def __init__(self):
        self.states, self.rows, self.answers, self.known = {}, {}, {}, {}

    def answer(self, seq, kind, f):
        """(query, answer text), None when the row is not about a fight or one it needs is missing."""
        name = f.get("name")
        if not isinstance(name, str) or not NAME.match(name):
            return None
        if kind == "combat.damagemeter@2":
            if f.get("keys"):
                self.rows[seq] = f
            state = read(f, self.states.get(f.get("base")), self.rows.get)
            if state is None:
                return None
            self.states[seq] = state
            if len(self.states) > 4000:  # a base lies in the same store segment of 2000 rows
                for old in [k for k in self.states if k < seq - 4000]:
                    del self.states[old]
                for old in [k for k in self.rows if k < seq - 4000]:
                    del self.rows[old]
            text = text_of(state)
        else:
            values = f.get("values")
            if values:
                text = values[0]
            else:
                # "same:<query>@<row>": the latest earlier answer of that query (the row number is not used, a merge
                # of two journals before 19.12.2026 did not move it)
                m = re.match(r"same:(.+)@\d+$", f.get("reason") or "")
                text = m and self.answers.get(m[1])
                if not text:
                    return None
        self.answers[name] = text
        return name, text

    def amounts(self, seq, kind, f):
        """The entries that are new or have other amounts than in the previous answer of the same query, as
        (scope, fight, type, source, rank, fixed part as dict, numbers as dict, seconds)."""
        found = self.answer(seq, kind, f)
        parts = found and parse(found[1])
        if not parts:
            return
        name, _ = found
        m = NAME.match(name)
        before, now = self.known.get(name, {}), {}
        seconds = f.get("seconds")
        count = {}
        for rank, body in enumerate(parts[1], 1):
            fixed, names, values = apart(body)
            count[fixed] = count.get(fixed, 0) + 1
            numbers = dict(zip(names, map(numeric, values)))
            if not seconds and numbers.get("amountPerSecond") and numbers.get("totalAmount"):
                seconds = numbers["totalAmount"] / numbers["amountPerSecond"]
            same = tuple((k, v) for k, v in numbers.items() if k != "amountPerSecond")
            now[fixed, count[fixed]] = same
            if before.get((fixed, count[fixed])) != same:
                facts = dict(re.findall(r"([A-Za-z]+)=([^,{}\2]*)", fixed))
                yield ("fight" if m[2] == "ID" else "running", int(m[3]), int(m[4]), m[5], rank, facts, numbers, numeric(seconds))
        self.known[name] = now
