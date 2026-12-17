"""P5.10 - Summarise the client's official combat log (Logs/WoWCombatLog*.txt) from a copy.

Line format (Forever 1.60.1, COMBAT_LOG_VERSION 22): "M/D/YYYY HH:MM:SS.ffff  EVENT,<8 base fields>,
<prefix>,<19 advanced fields when present>,<suffix>". Prefix: SWING 0, SPELL/RANGE/SPELL_PERIODIC/
SPELL_BUILDING/DAMAGE_SHIELD 3 (spellId, name, school), ENVIRONMENTAL 1. SWING_DAMAGE_LANDED repeats
SWING_DAMAGE for the receiving side and is not counted twice. Ownership comes from the unit flags:
AFFILIATION_MINE (0x1) with TYPE_PLAYER (0x400) is the player, with TYPE_PET/GUARDIAN the own pet.
The output is private (it contains other characters' public names) and is never published.
"""
import argparse
import csv
from collections import Counter, defaultdict
from datetime import datetime
import json
from pathlib import Path
from backup_paths import backup_folder, game_folder
import shutil
import tempfile

MINE, PARTY, RAID = 0x1, 0x2, 0x4
T_PLAYER, T_NPC, T_PET, T_GUARDIAN = 0x400, 0x800, 0x1000, 0x2000
ADVANCED = 19
PREFIX = {"SWING": 0, "RANGE": 3, "SPELL_PERIODIC": 3, "SPELL_BUILDING": 3, "SPELL": 3, "DAMAGE_SHIELD": 3,
          "DAMAGE_SPLIT": 3, "ENVIRONMENTAL": 1}
DAMAGE_SUFFIX, HEAL_SUFFIX = 10, 5


def split_event(event):
    for prefix in ("SPELL_PERIODIC", "SPELL_BUILDING", "DAMAGE_SHIELD", "DAMAGE_SPLIT", "ENVIRONMENTAL",
                   "RANGE", "SWING", "SPELL"):
        if event.startswith(prefix + "_"):
            return prefix, event[len(prefix) + 1:]
    return None, event


def flags(value):
    try:
        return int(value, 16)
    except (TypeError, ValueError):
        return 0


def role(f):
    if f & MINE and f & T_PLAYER:
        return "me"
    if f & MINE and f & (T_PET | T_GUARDIAN):
        return "pet"
    if f & T_PLAYER:
        return "group-player" if f & (PARTY | RAID) else "other-player"
    if f & (PARTY | RAID) and f & (T_PET | T_GUARDIAN):
        return "group-pet"
    return "npc" if f & T_NPC else "other"


def npc(guid):
    parts = guid.split("-")
    return int(parts[5]) if len(parts) > 6 and parts[0] in ("Creature", "Vehicle") and parts[5].isdigit() else None


def parse_time(stamp):
    return datetime.strptime(stamp, "%m/%d/%Y %H:%M:%S.%f")


_MINUTES = {}


def epoch_ms(stamp):
    """int(parse_time(stamp).timestamp() * 1000), with the minute resolved once (BL-15: strptime per line
    dominated long histories). Same float arithmetic as datetime.timestamp(); unusual forms take the slow path."""
    head, _, tail = stamp.rpartition(":")
    sec, dot, frac = tail.partition(".")
    if not (dot and 1 <= len(sec) <= 2 and sec.isdigit() and int(sec) < 60 and 1 <= len(frac) <= 6
            and frac.isdigit() and head):
        return int(parse_time(stamp).timestamp() * 1000)
    base = _MINUTES.get(head)
    if base is None:
        if len(_MINUTES) > 4096:
            _MINUTES.clear()
        base = _MINUTES[head] = int(datetime.strptime(head, "%m/%d/%Y %H:%M").timestamp())
    return int((base + int(sec) + int(frac.ljust(6, "0")) / 1e6) * 1000)


def records(lines):
    """One row per damage, heal, miss, kill and death line, with epoch milliseconds (local log time)
    and the position the client attaches to the info unit (advanced logging: world x/y, uiMapID)."""
    for raw in lines:
        stamp, _, rest = raw.rstrip("\r\n").partition("  ")
        if not rest:
            continue
        try:
            row = next(csv.reader([rest]))
            t_ms = epoch_ms(stamp)
        except (ValueError, StopIteration, csv.Error, OSError):
            continue
        if not row:
            continue
        event = row[0]
        if len(row) < 9 or event == "SWING_DAMAGE_LANDED":
            continue
        sflags, dflags = flags(row[3]), flags(row[7])
        out = dict(t_ms=t_ms, event=event, src_role=role(sflags), src_name=row[2], src_guid=row[1], dst_role=role(dflags),
                   dst_guid=row[5], dst_npc=npc(row[5]), dst_name=row[6], spell=None, spell_name=None, amount=None,
                   overkill=None, crit=None, miss=None, extra_spell=None, extra_name=None, detail={}, info_guid=None, info_owner=None, info_map=None, info_x=None, info_y=None)
        if event in ("PARTY_KILL", "UNIT_DIED", "UNIT_DESTROYED"):
            yield out
            continue
        if event == "SPELL_ABSORBED" and len(row) in (19, 22):
            offset = 12 if len(row) == 22 else 9
            out["spell"], out["spell_name"] = (row[9], row[10]) if offset == 12 else ("swing", None)
            out["extra_spell"], out["extra_name"] = row[offset + 4:offset + 6]
            out["detail"] = {"shield_caster_guid": row[offset], "absorbed": row[offset + 7]}
            yield out
            continue
        if event in ("DAMAGE_SHIELD", "DAMAGE_SPLIT"):
            prefix, suffix = event, "DAMAGE"
        else:
            prefix, suffix = split_event(event)
        if prefix is None or len(row) < 9 + PREFIX[prefix]:
            continue
        base = 9 + PREFIX[prefix]
        if PREFIX[prefix] == 3:
            out["spell"], out["spell_name"] = row[9], row[10]
        elif prefix == "SWING":
            out["spell"] = "swing"
        if suffix not in ("DAMAGE", "HEAL", "MISSED"):
            if suffix.startswith("AURA_") and len(row) > base:
                if row[base] in ("BUFF", "DEBUFF"):
                    out["detail"]["aura"] = row[base]
                    if suffix.endswith("_DOSE") and len(row) > base + 1 and row[base + 1].isdigit():
                        out["detail"]["stacks"] = int(row[base + 1])
            if suffix in ("INTERRUPT", "DISPEL", "DISPEL_FAILED", "STOLEN", "AURA_BROKEN_SPELL") and len(row) >= base + 3:
                out["extra_spell"], out["extra_name"] = row[base:base + 2]
            yield out
            continue
        if suffix == "MISSED":
            out["miss"] = row[base] if len(row) > base else None
            yield out
            continue
        need = DAMAGE_SUFFIX if suffix == "DAMAGE" else HEAL_SUFFIX
        adv = ADVANCED if len(row) >= base + ADVANCED + need else 0
        if adv:
            a = row[base:base + ADVANCED]
            out["info_guid"], out["info_owner"] = a[0], a[1]
            try:
                out["info_x"], out["info_y"], out["info_map"] = float(a[14]), float(a[15]), int(a[16])
            except (ValueError, IndexError):
                pass
        tail = row[base + adv:]
        try:
            out["amount"], out["overkill"] = int(tail[0]), max(0, int(tail[2]))
        except (ValueError, IndexError):
            continue
        out["crit"] = int(len(tail) > 7 and tail[7] == "1") if suffix == "DAMAGE" else int(len(tail) > 4 and tail[4] == "1")
        yield out


def unit_states(lines):
    """Every advanced-logging block as a state sample of its info unit (the player when hit, healed or
    casting; the target for own damage): health, power, attack power, armor, position, facing, level.
    Forever 1.60.1 layout of the 19 fields: info, owner, hp, maxHp, ap, sp, armor, absorb, ?, ?,
    powerType, power, maxPower, cost, x, y, uiMapID, facing, level."""
    for raw in lines:
        stamp, _, rest = raw.rstrip("\r\n").partition("  ")
        if not rest or "," not in rest:
            continue
        try:
            row = next(csv.reader([rest]))
            t_ms = epoch_ms(stamp)
        except (ValueError, StopIteration, csv.Error, OSError):
            continue
        prefix, _ = split_event(row[0])
        if prefix is None or len(row) < 9 + PREFIX[prefix] + ADVANCED:
            continue
        a = row[9 + PREFIX[prefix]:9 + PREFIX[prefix] + ADVANCED]
        guid = a[0]
        if guid in ("0000000000000000", "nil") or "-" not in guid:
            continue
        try:
            values = [int(a[i]) for i in (2, 3, 4, 6, 10, 11, 12)]
            x, y, m, facing, level = float(a[14]), float(a[15]), int(a[16]), float(a[17]), int(a[18])
        except (ValueError, IndexError):
            continue
        f = flags(row[3]) if guid == row[1] else flags(row[7]) if guid == row[5] else 0
        yield dict(t_ms=t_ms, guid=guid, role=role(f) if f else "other", hp=values[0], max_hp=values[1],
                   attack_power=values[2], armor=values[3], power_type=values[4], power=values[5],
                   max_power=values[6], x=x, y=y, map=m, facing=facing, level=level)


def summarise(lines):
    events, players = Counter(), {}
    dealt = defaultdict(lambda: defaultdict(lambda: dict(amount=0, hits=0, crits=0, overkill=0)))
    taken = defaultdict(lambda: defaultdict(lambda: dict(amount=0, hits=0)))
    healed = defaultdict(lambda: dict(amount=0, overheal=0, hits=0))
    kills, deaths, misses = Counter(), Counter(), Counter()
    first = last = None
    errors = 0
    for raw in lines:
        stamp, _, rest = raw.rstrip("\r\n").partition("  ")
        if not rest:
            continue
        try:
            row = next(csv.reader([rest]))
            at = parse_time(stamp)
        except (ValueError, StopIteration, csv.Error):
            errors += 1
            continue
        first, last = first or at, at
        event = row[0]
        events[event] += 1
        if len(row) < 9:
            continue
        src, sflags, dst, dflags = row[1], flags(row[3]), row[5], flags(row[7])
        for guid, name, f in ((src, row[2], sflags), (dst, row[6], dflags)):
            if guid.startswith("Player-") and not f & MINE:
                p = players.setdefault(guid, dict(name=name, roles=[], events=0))
                p["events"] += 1
                if role(f) not in p["roles"]:
                    p["roles"].append(role(f))
        if event == "PARTY_KILL":
            kills[(role(sflags), npc(dst))] += 1
            continue
        if event in ("UNIT_DIED", "UNIT_DESTROYED"):
            r = role(dflags)
            deaths[r if r in ("me", "pet", "group-player", "group-pet") else ("npc:" + str(npc(dst)))] += 1
            continue
        if event == "SWING_DAMAGE_LANDED":
            continue
        prefix, suffix = split_event(event)
        if prefix is None:
            continue
        base = 9 + PREFIX[prefix]
        spell = (row[9], row[10]) if PREFIX[prefix] == 3 else ("swing" if prefix == "SWING" else prefix.lower(), "")
        if suffix == "DAMAGE":
            adv = ADVANCED if len(row) >= base + ADVANCED + DAMAGE_SUFFIX else 0
            s = row[base + adv:]
            try:
                amount, overkill = int(s[0]), int(s[2])
            except (ValueError, IndexError):
                errors += 1
                continue
            crit = len(s) > 7 and s[7] == "1"
            sr, dr = role(sflags), role(dflags)
            if sr in ("me", "pet"):
                d = dealt[sr][spell]
                d["amount"] += amount; d["hits"] += 1; d["crits"] += crit; d["overkill"] += max(0, overkill)
            if dr in ("me", "pet"):
                t = taken[dr][str(npc(src)) if npc(src) else role(sflags)]
                t["amount"] += amount; t["hits"] += 1
        elif suffix == "MISSED" and role(sflags) in ("me", "pet"):
            miss = row[base] if len(row) > base else "?"
            misses[(role(sflags), miss)] += 1
        elif suffix == "HEAL":
            adv = ADVANCED if len(row) >= base + ADVANCED + HEAL_SUFFIX else 0
            s = row[base + adv:]
            try:
                amount, over = int(s[0]), int(s[2])
            except (ValueError, IndexError):
                errors += 1
                continue
            if role(sflags) in ("me", "pet") or role(dflags) in ("me", "pet"):
                h = healed[(role(sflags), role(dflags))]
                h["amount"] += amount; h["overheal"] += over; h["hits"] += 1
    span = (last - first).total_seconds() if first and last else 0

    def table(d):
        return {who: sorted(({"spell": k[0], "name": k[1], **v} for k, v in spells.items()),
                            key=lambda x: -x["amount"]) for who, spells in d.items()}
    total = {who: sum(v["amount"] for v in spells.values()) for who, spells in dealt.items()}
    return dict(rules=1, first=first.isoformat() if first else None, last=last.isoformat() if last else None,
                seconds=span, events=dict(events.most_common()), parse_errors=errors,
                damage_done=total, dps_over_span={k: round(v / span, 1) for k, v in total.items()} if span else {},
                damage_by_spell=table(dealt),
                damage_taken={who: dict(src) for who, src in taken.items()},
                healing={f"{a}->{b}": v for (a, b), v in healed.items()},
                misses={f"{a}:{b}": n for (a, b), n in misses.items()},
                kills={f"{a}:{b}": n for (a, b), n in kills.items()}, deaths=dict(deaths),
                players_seen=players)


def main(logs, output):
    output.mkdir(parents=True, exist_ok=True)
    results = []
    with tempfile.TemporaryDirectory(prefix=".omniview-combatlog-") as tmp:
        for path in sorted(logs.glob("WoWCombatLog*.txt")):
            copy = Path(tmp) / path.name
            shutil.copyfile(path, copy)
            with copy.open(encoding="utf-8", errors="replace") as f:
                summary = summarise(f)
            summary["source"] = path.name
            target = output / ("Kampflog-" + path.stem + ".json")
            target.write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")
            results.append((path.name, summary))
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--logs", type=Path, default=game_folder() / "Logs")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.output is None:
        args.output = backup_folder() / "Auswertungen"
    for name, s in main(args.logs, args.output):
        print(f"{name}: {s['seconds']:.0f} s, {sum(s['events'].values())} Zeilen, Schaden {s['damage_done']}, "
              f"Kills {s['kills']}, Tode {s['deaths']}, Fehler {s['parse_errors']}")
