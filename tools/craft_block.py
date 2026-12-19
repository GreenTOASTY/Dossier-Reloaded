"""R4-171 step 32.4: crafting lines of other players, several in one row (craft.others@1, written by
OmniView/Journal/Notices.lua). lines() gives every line back as craft.seen@3 held it."""
import re

SEEN = {"craft.seen@1", "craft.seen@2", "craft.seen@3"}
LINE = re.compile(r"(\d+)\.(\d+)\.(\d+)([+-]\d+)?(?:;|$)")


def lines(kind, at, f):
    """(second, {player, guid, item, ms, anchor}) of every line; fields without a value are left out."""
    if kind in SEEN:
        yield at, {k: f[k] for k in ("player", "guid", "item", "ms", "anchor") if f.get(k) is not None}
        return
    ms = f["start"]
    for dt, p, i, off in LINE.findall(f["data"]):
        ms += int(dt)
        line = {"player": f["players"][int(p) - 1], "guid": f["guids"][int(p) - 1] or None, "item": f["items"][int(i) - 1],
                "ms": ms, "anchor": f.get("anchor")}
        yield at + (ms - f["start"]) // 1000 + int(off or 0), {k: v for k, v in line.items() if v is not None}
