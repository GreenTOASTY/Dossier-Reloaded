"""P5.2 - Decode movement.block@1 (format m1) and summarise own movement.

Decoding is lossless: every row comes back with absolute values. The summary is derived and
labelled as such; an airborne phase is the client's falling state, not an observed key press.
"""
import math
from collections import Counter, defaultdict

FLAGS = ["falling", "flying", "swimming", "submerged", "mounted", "indoors", "taxi", "combat",
         "dead", "resting", "stealthed", "afk"]
# Column order of format m1 after dt; flags and powerType are absolute, all others are deltas.
COLUMNS = ["mx", "my", "wx", "wy", "facing", "speed", "flags", "health", "healthMax", "power", "powerMax",
           "powerType"]
ABSOLUTE = {"flags", "powerType"}


def decode(block, anchor_clock=0.0):
    """Rows as dicts with absolute ms since the anchor and absolute column values (None = absent)."""
    rows, base, at = [], {}, block["start"]
    for n, raw in enumerate(block["data"].split(";")):
        values = raw.split(",")
        columns = COLUMNS + ["z"] if len(values) == len(COLUMNS) + 2 else COLUMNS
        if len(values) != len(columns) + 1:
            raise ValueError(f"movement row {n}: {len(values)} values")
        at = (block["start"] if n == 0 else at) + (int(values[0]) if n else 0)
        row = {"ms": at}
        for i, name in enumerate(columns, 1):
            if values[i] == "":
                row[name] = None
            elif name in ABSOLUTE:
                row[name] = int(values[i])
            else:
                base[name] = base.get(name, 0) + int(values[i])
                row[name] = base[name]
        rows.append(row)
    if len(rows) != block["samples"]:
        raise ValueError("movement sample count mismatch")
    return rows


def movement_history(records):
    blocks, errors = [], []
    per_map = defaultdict(lambda: dict(samples=0, distance_yards=0.0, moving_ms=0, mounted_ms=0,
                                       airborne=0, swimming_ms=0))
    reasons, chars = Counter(), 0
    first = last = None
    for r in records:
        if r.kind not in ("movement.block@1", "movement.block@2"):
            continue
        f = r.f
        try:
            rows = decode(f)
        except (ValueError, KeyError) as err:
            errors.append(dict(seq=r.seq, error=str(err)))
            continue
        reasons[f["reason"]] += 1
        chars += len(f["data"])
        m = per_map[str(f.get("map"))]
        m["samples"] += len(rows)
        prev = None
        for row in rows:
            if prev is not None:
                dt = row["ms"] - prev["ms"]
                if None not in (row["wx"], row["wy"], prev["wx"], prev["wy"]):
                    step = math.hypot(row["wx"] - prev["wx"], row["wy"] - prev["wy"]) / 100
                    m["distance_yards"] += step
                if prev["speed"]:
                    m["moving_ms"] += dt
                pf = prev["flags"] or 0
                if pf & 16:
                    m["mounted_ms"] += dt
                if pf & 4:
                    m["swimming_ms"] += dt
                if (row["flags"] or 0) & 1 and not pf & 1:
                    m["airborne"] += 1
            elif (row["flags"] or 0) & 1:
                m["airborne"] += 1
            prev = row
        first = r.time if first is None else first
        last = r.time
        blocks.append(r.seq)
    for m in per_map.values():
        m["distance_yards"] = round(m["distance_yards"], 1)
    span = (last - first) if first is not None and last is not None else 0
    return dict(rules=1, format="m1", blocks=len(blocks), close_reasons=dict(reasons), data_chars=chars,
                chars_per_hour=round(chars * 3600 / span) if span > 0 else None, per_map=dict(per_map),
                decode_errors=errors, airborne_method="client-falling-state")


def player_summary(records):
    """P5.3 counts: own casts by state, notices, experience gained and runtime diagnostics."""
    casts, notices, spells = Counter(), Counter(), Counter()
    xp, diag = [], []
    for r in records:
        f = r.f
        if r.kind in ("player.cast@1", "player.cast@2"):
            casts[f["state"]] += 1
            if f["state"] == "succeeded" and f.get("spell"):
                spells[f["spell"]] += 1
        elif r.kind == "player.message@1":
            notices[f["kind"]] += 1
        elif r.kind == "player.xp@1":
            xp.append(f)
        elif r.kind == "diag.frame@1":
            diag.append(f)
    gained = 0
    for a, b in zip(xp, xp[1:]):
        if None not in (a.get("xp"), b.get("xp")) and a.get("level") == b.get("level"):
            gained += max(0, b["xp"] - a["xp"])
    fps = sorted(d["fps"] / 100 for d in diag if d.get("fps") is not None)
    world = sorted(d["world"] for d in diag if d.get("world") is not None)
    last = diag[-1] if diag else {}
    calls = last.get("samplerCalls") or 0
    return dict(rules=1, casts=dict(casts), top_spells=dict(spells.most_common(10)), notices=dict(notices),
                xp_gained_same_level=gained, levels=sorted({x["level"] for x in xp if x.get("level")}),
                diag_samples=len(diag), fps_min=fps[0] if fps else None, fps_median=fps[len(fps) // 2] if fps else None,
                world_latency_median=world[len(world) // 2] if world else None,
                addon_kb_last=next((d["addonKB"] for d in reversed(diag) if d.get("addonKB") is not None), None),
                sampler_avg_us=round(last.get("samplerUs", 0) / calls, 1) if calls else None,
                sampler_max_us=last.get("samplerMaxUs"))
