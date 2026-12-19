"""P5.6 - Simple, self-describing per-session export of the private journal (local only).

Reads a stable copy of the account SavedVariables, never the live file in place, and writes a new
folder: manifest.json (format, type catalog with field definitions, time base, quality notes and
one entry per session) and per session one JSONL file with every journal row in sequence order.
Movement blocks are additionally decoded into session-<n>-movement.jsonl; lines of the client's
combat log (copies of Logs/WoWCombatLog*.txt) that fall into a session go to session-<n>-combatlog.jsonl
and session-<n>-unitstates.jsonl. --pseudonymize replaces other players' names and player GUIDs by
stable tokens (Spieler-1, ...) in all files, for handing an export to third parties. Nothing is uploaded;
the output stays a private file for local analysis and must never be committed or published.
"""
import argparse
from datetime import datetime
import hashlib
import json
from pathlib import Path
from backup_paths import backup_folder, game_folder
import tempfile

import re
import shutil

from combatlog_history import records, unit_states
from economy_audit import stable_copies
from economy_projection import events
from journal_archive import json_text, publish_new, require, root_journal, safe_output
from movement_history import decode
from savedvariables import read
from session_windows import SessionWindows
import event_topics
import state_topics

FORMAT = "omniview-session-export/1"
QUALITY = {
    "time": "Journal rows carry whole seconds (client time()). Movement, casts and messages carry ms relative "
            "to the session's time.anchor (client GetTime).",
    "models": "Values with method *-model or status tentative/partial are models, not observations.",
    "missing": "An absent field means the client did not provide it or returned a protected value.",
    "privacy": "Other players' public character data (name, realm, GUID, class, level, guild) is stored locally by "
               "the owner's decision (10.12.2026). Chat written by players is never stored. With pseudonymized=true "
               "names and player GUIDs are replaced by stable tokens.",
}


NAME_TYPES = {"combat.player@1": ("name",), "combat.player@2": ("name",), "combat.killer@1": ("name",), "group.member@1": ("name",),
              "combat.meter@1": ("names",), "guild.member@1": ("name",), "friend.member@1": ("name",),
              "loot.message@1": ("player",), "craft.seen@1": ("player",), "who.result@1": ("names",),
              "inspect.gear@1": ("name",), "ignore.list@1": ("names",), "auction.seen@1": ("sellers",),
              "loot.rollresult@1": ("winner", "players"), "group.listing@1": ("leaders",),
              "loot.rollresult@2": ("winner", "players"), "loot.message@2": ("player",), "loot.message@3": ("player",), "craft.seen@2": ("player",), "craft.seen@3": ("player",), "craft.others@1": ("players",),
              "group.readycheck@1": ("name",), "duel.state@1": ("opponent",),
              "economy.mail@1": ("sender", "recipient"), "economy.trade@1": ("partner",),
              "identity.observed@1": ("name",), "pvp.match@1": ("names",),
              # R4-49 (0.2.16)
              "chat.message@1": ("sender", "target"), "social.request@1": ("name",), "mail.pending@1": ("senders",),
              "guild.event@1": ("player", "target"), "hardcore.death@1": ("name",)}
# Own free text that a pseudonymized export leaves out entirely
# R4-79: raw event values may hold any player name in any position; the pseudonymized export leaves them out
DROP_PSEUDONYMIZED = {"character.macros@1": ("bodies",), "friend.member@1": ("note",), "event.raw@1": ("args",), "event.block@1": ("dict",), "state.block@1": ("dict",), "state.raw@1": ("values",),
                      # 19.12.2026: the sources split off from them hold the same kind of values
                      "combat.damagemeter@1": ("values",), "combat.damagemeter@2": ("keys",),
                      **{kind: ("args", "dict") for kind in event_topics.KINDS},
                      **{kind: ("values", "dict") for kind in state_topics.KINDS}}
# game.notice@2 format -> positions of player names in its values (client format strings)
NOTICE_NAMES = {"RANDOM_ROLL_RESULT": (0,), "DUEL_WINNER": (0, 1), "DUEL_WINNER_RETREAT": (0, 1),
                "ERR_JOINED_GROUP_S": (0,), "ERR_LEFT_GROUP_S": (0,), "ERR_ALREADY_IN_GROUP_S": (0,),
                "ERR_INVITE_PLAYER_S": (0,), "ERR_DECLINE_GROUP_S": (0,), "ERR_NEW_LEADER_S": (0,),
                "ERR_INVITED_TO_GROUP_SS": (0, 1), "ERR_RAID_MEMBER_ADDED_S": (0,), "ERR_RAID_MEMBER_REMOVED_S": (0,),
                "DUEL_WINNER_KNOCKOUT": (0, 1), "ERR_INITIATE_TRADE_S": (0,), "ERR_PLAYER_DIED_S": (0,),
                "ERR_FRIEND_ADDED_S": (0,), "ERR_FRIEND_REMOVED_S": (0,), "ERR_FRIEND_ONLINE_SS": (0, 1),
                "ERR_FRIEND_OFFLINE_S": (0,), "ERR_IGNORE_ADDED_S": (0,), "ERR_IGNORE_REMOVED_S": (0,),
                "ERR_DUEL_REQUESTED_S": (0,), "ERR_TRADE_REQUEST_S": (0,), "READY_CHECK_MESSAGE": (0,),
                # finding 11.12.2026 (export enhanced.46): names of strangers in these lines stayed readable
                "ERR_INVITED_ALREADY_IN_GROUP_SS": (0, 1), "OPEN_LOCK_OTHER": (0,), "SPELLDISMISSPETOTHER": (0, 1),
                "FEEDPET_LOG_THIRDPERSON": (0, 1), "ERR_PLAYER_BUSY_S": (0,), "ERR_SUGGEST_INVITE_PLAYER_S": (0,),
                "ERR_CHAT_PLAYER_NOT_FOUND_S": (0,), "DRUNK_MESSAGE_OTHER1": (0,), "DRUNK_MESSAGE_OTHER2": (0,),
                "DRUNK_MESSAGE_OTHER3": (0,), "DRUNK_MESSAGE_OTHER4": (0,)}
# Targets of own casts are players, creatures or objects: known players become their label, known creatures
# stay, anything else becomes "Ziel-N"; they never feed the free-text replacement (finding 11.12.2026)
TARGET_TYPES = {"player.casttarget@1": "target"}
# Words of the game world that are never replaced inside texts, even if a unit carried that name
WORLD_WORDS = {"Horde", "Allianz", "Alliance"}
PLAYER_LINK = re.compile(r"\|Hplayer:([^|:\]]+)")


GUID = re.compile(r"Player-\d+-[0-9A-Fa-f]{8}")
WORD = re.compile(r"[^\W_]+")
# Crafting lines stored as plain game.notice@1 before craft.seen existed (deDE and enUS client texts)
CRAFT_LINE = re.compile(r"^(.+?) (?:erschafft|creates) (.+)\.$")
# Fields that describe the game world, never a person: exact coincidences with a player name stay
STRUCTURAL = {"race", "races", "realm", "realms", "faction", "class", "classes", "zone", "zones", "subzone", "instanceName",
              "creatureType", "family", "spell_name", "extra_name", "item", "items", "atlas", "format", "channel",
              "kind", "state", "event", "type", "src_role", "dst_role", "miss"}
# Game content written by the game (quest titles, NPC texts): only own names are replaced there, so that a
# player whose name equals a common word cannot garble it (finding 11.12.2026: quest titles became "Spieler-N")
CONTENT_TEXT = {"title", "questTitles", "text", "objective", "objectives", "itemName"}
# In rows about other players the second name part of UnitName is personal on Forever (51 different values
# for 53 group members, 11.12.2026), so it is replaced like a name in pseudonymized exports
PERSON_REALM = {"realm", "realms"}
GUILD_FIELDS = {"guild", "guilds"}


ITEM_LABEL = re.compile(r"\|Hitem:\d+[^|]*\|h(\[[^|\]]*\])\|h")


def redact_around_items(value, matcher):
    if "|Hitem:" not in value:
        return matcher(value)
    parts, pos = [], 0
    for link in ITEM_LABEL.finditer(value):
        parts.extend((matcher(value[pos:link.start(1)]), link[1]))
        pos = link.end(1)
    parts.append(matcher(value[pos:]))
    return "".join(parts)


class Matcher:
    """Whole-name replacement inside texts: a name matches only at word boundaries, longest name first."""
    def __init__(self, labels):
        self.labels, self.first = labels, {}
        for name in labels:
            m = WORD.match(name)
            if m:
                self.first.setdefault(m.group(0), []).append(name)
        for names in self.first.values():
            names.sort(key=len, reverse=True)

    def __call__(self, value):
        out, pos = [], 0
        for m in WORD.finditer(value):
            if m.start() < pos:
                continue
            for name in self.first.get(m.group(0), ()):
                end = m.start() + len(name)
                if value.startswith(name, m.start()) and (end == len(value) or not value[end].isalnum()):
                    out.append(value[pos:m.start()])
                    out.append(self.labels[name])
                    pos = end
                    break
        if not out:
            return value
        out.append(value[pos:])
        return "".join(out)


class Pseudonyms:
    """Stable replacement of player names, guild names and Player- GUIDs. Exact names are replaced in
    every field that does not describe the game world, whole names inside free texts, own character
    names everywhere. Substrings of other words are never touched."""
    def __init__(self, decoded, own=(), players=(), lang="de"):
        # English: "Person-", because "Player-" already marks the replaced player GUIDs
        self.word, self.own_word, self.guild_word, self.target_word, self.pet_word = (
            ("Spieler-", "Charakter-", "Gilde-", "Ziel-", "Tier-") if lang == "de" else
            ("Person-", "Character-", "Guild-", "Target-", "Pet-"))
        self.names, self.guids, self.guilds, self.pets, self.realms, self.others = {}, {}, {}, {}, {}, 0
        self.npcs, self.targets = set(), {}
        for name, label in own:
            if name and name not in self.names:
                self.names[name] = label
        chars = 0
        own_names = {}
        for e in decoded:
            # own characters (identity.actor) become Charakter-N
            if e.kind == "identity.actor@1" and isinstance(e.f.get("name"), str) and e.f["name"] not in self.names:
                chars += 1
                self.names[e.f["name"]] = own_names[e.f["name"]] = f"{self.own_word}{chars}"
        for name, label in own:
            own_names.setdefault(name, label)
        for e in decoded:
            found = []
            for field in NAME_TYPES.get(e.kind, ()):
                values = e.f.get(field)
                found.extend(values if isinstance(values, list) else [values])
            if e.kind == "raid.marker@1" and str(e.f.get("guid") or "").startswith("Player-"):
                found.append(e.f.get("name"))
            if e.kind.startswith("game.notice@"):
                values = e.f.get("values") or []
                found.extend(values[i] for i in NOTICE_NAMES.get(e.f.get("format"), ()) if i < len(values))
                found.extend(PLAYER_LINK.findall(e.f.get("message") or ""))
                if e.f.get("channel") == "tradeskills":
                    m = CRAFT_LINE.match(e.f.get("message") or "")
                    if m:
                        found.append(m.group(1))
            for v in found:
                self.add(v)
            # Forever shows "Name Surname" in client lines; the surname arrives as `realm`
            name, realm = e.f.get("name"), e.f.get("realm")
            if e.kind in NAME_TYPES and isinstance(name, str) and isinstance(realm, str) and realm and name in self.names:
                self.names.setdefault(f"{name} {realm}", self.names[name])
            if e.kind == "combat.kill@1" and isinstance(e.f.get("name"), str):
                self.npcs.add(e.f["name"])
            if e.kind.startswith("game.notice@") and str(e.f.get("channel") or "").startswith("monster") \
                    and isinstance(e.f.get("sender"), str):
                self.npcs.add(e.f["sender"])
        for name in sorted(players):
            self.add(name)
        # "Name-Realm" and "Name Surname" (Forever) are also written as "Name" in many client lines
        for name, label in list(self.names.items()):
            base = re.split(r"[-\s]", name, maxsplit=1)[0]
            if base != name and base and base not in self.names:
                self.names[base] = label
        self.text = Matcher({n: l for n, l in self.names.items()
                             if n not in WORLD_WORDS and not (n in self.npcs and l.startswith(self.word))})
        self.own = Matcher(own_names)

    def add(self, name):
        if isinstance(name, str) and name and name not in self.names:
            self.others += 1
            self.names[name] = f"{self.word}{self.others}"
            return self.names[name]
        return self.names.get(name)

    def guid(self, value):
        if value not in self.guids:
            self.guids[value] = f"Player-{len(self.guids) + 1}"
        return self.guids[value]

    def guild(self, value):
        if value not in self.guilds:
            self.guilds[value] = f"{self.guild_word}{len(self.guilds) + 1}"
        return self.guilds[value]

    def __call__(self, value, key=None):
        if isinstance(value, dict):
            return {k: self(v, k) for k, v in value.items()}
        if isinstance(value, list):
            return [self(v, key) for v in value]
        if not isinstance(value, str) or not value:
            return value
        if value.startswith("Player-"):
            return self.guid(value)
        if key in GUILD_FIELDS:
            return self.guild(value)
        # player GUIDs inside texts, e.g. the crafter in an item link
        value = GUID.sub(lambda m: self.guid(m.group(0)), value)
        if key in CONTENT_TEXT:
            return redact_around_items(value, self.own)
        if key not in STRUCTURAL and value in self.names:
            return self.names[value]
        if key in STRUCTURAL:
            return redact_around_items(value, self.own)
        # any other text: whole names at word boundaries (system lines, crafter in tooltips, triggers)
        return redact_around_items(value, self.text)

    def realm(self, value):
        if isinstance(value, list):
            return [self.realm(v) for v in value]
        if not isinstance(value, str) or not value:
            return value
        if value not in self.realms:
            self.realms[value] = f"Realm-{len(self.realms) + 1}"
        return self.realms[value]

    def target(self, value):
        if not isinstance(value, str) or not value:
            return value
        if value in self.names:
            return self.names[value]
        if value in self.npcs:
            return value
        return self.targets.setdefault(value, f"{self.target_word}{len(self.targets) + 1}")

    def row(self, fields, kind):
        """Fields of one journal row; in rows about other players the realm part is replaced too."""
        out = self(fields)
        # speakers of creature lines are creatures, even if a player carries the same name
        if kind.startswith("game.notice@") and str(fields.get("channel") or "").startswith("monster") \
                and "sender" in fields:
            out["sender"] = fields["sender"]
        if kind in TARGET_TYPES and TARGET_TYPES[kind] in fields:
            out[TARGET_TYPES[kind]] = self.target(fields[TARGET_TYPES[kind]])
        if kind in NAME_TYPES:
            for key in PERSON_REALM & set(out):
                out[key] = self.realm(fields[key])
        return out

    def combat(self, row):
        """Combat log rows: names by the unit's GUID type, other players' pets included."""
        out = dict(row)
        for side in ("src", "dst"):
            guid, name = row.get(side + "_guid") or "", row.get(side + "_name")
            if guid.startswith("Player-"):
                out[side + "_guid"] = self.guid(guid)
                if name not in ("", "nil", None):
                    out[side + "_name"] = self.names.get(name) or self.add(name)
            elif guid.startswith("Pet-") and name in self.names:
                out[side + "_name"] = self.names[name]
            elif guid.startswith("Pet-") and name not in ("", "nil", None):
                out[side + "_name"] = self.pet(name)
        return {k: (v if k in ("src_guid", "dst_guid", "src_name", "dst_name") else self(v, k)) for k, v in out.items()}

    def pet(self, name):
        if name not in self.pets:
            self.pets[name] = f"{self.pet_word}{len(self.pets) + 1}"
        return self.pets[name]


def export(stream, catalog, rows, dest, combatlog_lines=None, pseudonymize=False):
    decoded = list(events(catalog, rows))
    logs = list(records(combatlog_lines or ()))
    own = {(x[side + "_name"], "Ich" if x[side + "_role"] == "me" else "Mein-Pet") for x in logs for side in ("src", "dst")
           if x[side + "_role"] in ("me", "pet") and x[side + "_name"] not in ("", "nil")}
    players = {x[side + "_name"] for x in logs for side in ("src", "dst")
               if (x[side + "_role"] in ("group-player", "other-player") or
                   x[side + "_guid"].startswith("Player-")) and x[side + "_name"] not in ("", "nil")}
    clean = Pseudonyms(decoded, sorted(own), players) if pseudonymize else (lambda v: v)
    windows = SessionWindows(decoded)
    states = list(unit_states(combatlog_lines or ()))
    # each official log row belongs to the one journal session whose observed interval contains it
    by_session, unassigned = {}, 0
    for suffix, items in (("combatlog", logs), ("unitstates", states)):
        for x in items:
            sid = windows.at(x["t_ms"])
            if sid is None:
                unassigned += suffix == "combatlog"
                continue
            row = (clean.combat(x) if suffix == "combatlog" else clean(x)) if pseudonymize else x
            by_session.setdefault((sid, suffix), []).append(row)
    sessions = {}
    for e in decoded:
        sid = e.seq if e.kind == "session.started@1" else e.session
        s = sessions.setdefault(sid, dict(session=sid, first_seq=e.seq, events=0, first_time=e.time,
                                                last_time=e.time, types={}))
        s["events"] += 1
        s["last_seq"] = e.seq
        if e.time is not None:
            s["first_time"] = e.time if s["first_time"] is None else s["first_time"]
            s["last_time"] = e.time
        s["types"][e.kind] = s["types"].get(e.kind, 0) + 1

    def build(stage):
        files = {}
        for sid, s in sessions.items():
            name = f"session-{sid}.jsonl"
            moves = f"session-{sid}-movement.jsonl"
            with (stage / name).open("w", encoding="utf-8", newline="\n") as out, \
                    (stage / moves).open("w", encoding="utf-8", newline="\n") as mv:
                n_moves = 0
                for e in decoded:
                    if (e.seq if e.kind == "session.started@1" else e.session) != sid:
                        continue
                    fields = e.f
                    if pseudonymize and e.kind in DROP_PSEUDONYMIZED:
                        fields = {k: v for k, v in fields.items() if k not in DROP_PSEUDONYMIZED[e.kind]}
                    out.write(json_text(dict(seq=e.seq, type=e.kind, time=e.time, actor=e.actor,
                                             fields=clean.row(fields, e.kind) if pseudonymize else fields),
                                        separators=(",", ":")) + "\n")
                    if e.kind in ("movement.block@1", "movement.block@2"):
                        for row in decode(e.f):
                            mv.write(json.dumps(dict(block=e.seq, map=e.f.get("map"), instance=e.f.get("instance"),
                                                     **row), separators=(",", ":")) + "\n")
                            n_moves += 1
            s["file"], s["movement_file"], s["movement_rows"] = name, moves, n_moves
            names = [name, moves]
            if sid and (logs or states):
                for suffix in ("combatlog", "unitstates"):
                    target = f"session-{sid}-{suffix}.jsonl"
                    items = by_session.get((sid, suffix), ())
                    with (stage / target).open("w", encoding="utf-8", newline="\n") as f:
                        for x in items:
                            f.write(json.dumps(x, ensure_ascii=False, separators=(",", ":")) + "\n")
                    s[suffix + "_file"], s[suffix + "_rows"] = target, len(items)
                    names.append(target)
            for f in names:
                files[f] = hashlib.sha256((stage / f).read_bytes()).hexdigest()
        manifest = dict(format=FORMAT, generated=datetime.now().astimezone().isoformat(timespec="seconds"),
                        stream=stream, events=len(decoded),
                        unassigned_combat_rows=unassigned,
                        catalog={k: dict(source=v["source"], fields=v["fields"]) for k, v in catalog.items()},
                        movement_columns="movement.block formats m1/m2 (m2 adds z in centi-yards), decoded rows: ms since anchor, mx/my map*1e6, "
                                         "wx/wy centi-yards, facing mrad, speed yd/s*100, flags bits, vitals",
                        pseudonymized=bool(pseudonymize), quality=QUALITY, sessions=sorted(sessions.values(), key=lambda s: s["first_seq"]),
                        sha256=files)
        (stage / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
        return manifest
    return publish_new(dest, build)


def main(wtf, output, logs=None, pseudonymize=False):
    output = safe_output(output)
    require(not output.resolve().is_relative_to(wtf.resolve()), "The target is inside the data source")
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".omniview-export-") as tmp:
        copies = stable_copies(wtf, Path(tmp))
        results = []
        for path, (copy, _) in copies.items():
            roots = read(copy)
            if not (isinstance(roots.get("OmniViewDB"), dict) and "reloaded" in roots["OmniViewDB"]):
                continue
            stream, catalog, rows = root_journal(roots)
            dest = output / f"{datetime.now():%Y%m%d-%H%M%S}-{str(stream)[:12]}"
            lines = []
            for log in sorted(logs.glob("WoWCombatLog*.txt")) if logs and logs.is_dir() else ():
                copy_log = Path(tmp) / log.name
                shutil.copyfile(log, copy_log)
                lines.extend(copy_log.read_text(encoding="utf-8", errors="replace").splitlines())
            m = export(stream, catalog, rows, dest, lines, pseudonymize)
            results.append((dest, m["events"], len(m["sessions"])))
        return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wtf", type=Path, default=game_folder() / "WTF")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--logs", type=Path, default=game_folder() / "Logs")
    parser.add_argument("--pseudonymize", action="store_true", help="Spielernamen und Spieler-GUIDs ersetzen")
    args = parser.parse_args()
    if args.output is None:
        args.output = backup_folder() / "Exporte"
    for dest, n, s in main(args.wtf, args.output, args.logs, args.pseudonymize):
        print(f"Export: {n} Ereignisse, {s} Sitzungen -> {dest.name}")
