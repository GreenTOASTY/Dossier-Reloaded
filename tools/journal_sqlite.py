"""Private query base: the journal as an SQLite database with time axes for free aggregation.

Every fact table carries the absolute time; the views money_ctx, kills_ctx and loot_ctx join each
row with the state at that moment: position (last movement row within 30 s), map, level, zone and
local weekday/hour. Any filter combination is then plain SQL, e.g. gold looted on Tuesdays in one
map inside a corridor between two points (function corridor()). Values derived by a model carry
quality='model'; observed or reconciled values carry their projection status. The database is a
private local file (it contains other characters' public names) and is never published.
"""
import argparse
import csv
from datetime import datetime
import json
import math
from pathlib import Path
from backup_paths import backup_folder, game_folder
import sqlite3
import shutil
import tempfile

from economy_audit import stable_copies
from economy_projection import events, project
from journal_archive import json_text, require, root_journal, safe_output
from addon_data import collect
from combatlog_history import records, unit_states
from kill_history import kill_history
from history_views import beyond, combat_kills, derive, groups_file
from journal_source_views import SourceViews
from meter_format import Meter
from movement_history import decode
from savedvariables import read
from session_windows import SessionWindows, extend
import event_topics
from craft_block import SEEN as CRAFT_SEEN, lines as craft_lines
import state_topics

SCHEMA = """
CREATE TABLE events(seq INTEGER PRIMARY KEY, type TEXT, time INTEGER, session INTEGER, actor INTEGER, fields TEXT);
CREATE TABLE anchors(session INTEGER, seq INTEGER, epoch INTEGER, clock REAL);
CREATE TABLE positions(session INTEGER, t_ms INTEGER, map INTEGER, instance INTEGER, mx REAL, my REAL, wx REAL, wy REAL,
    facing REAL, speed REAL, flags INTEGER, block INTEGER, z REAL);
CREATE INDEX positions_t ON positions(t_ms);
CREATE TABLE airborne(session INTEGER, start_ms INTEGER, end_ms INTEGER, ms INTEGER, map INTEGER,
    mx REAL, my REAL, end_mx REAL, end_my REAL, yards REAL, mounted INTEGER, swimming INTEGER);
CREATE TABLE addon_waypoints(source TEXT, profile TEXT, map INTEGER, x REAL, y REAL, title TEXT, origin TEXT);
CREATE TABLE addon_nodes(source TEXT, kind TEXT, map INTEGER, x REAL, y REAL, node TEXT);
CREATE TABLE addon_vendor_prices(source TEXT, key TEXT, item INTEGER, price INTEGER);
CREATE TABLE places(t_ms INTEGER, session INTEGER, map INTEGER, mx REAL, my REAL, source TEXT);
CREATE INDEX places_t ON places(t_ms);
CREATE TABLE xp(time INTEGER, session INTEGER, level INTEGER, delta INTEGER, cause TEXT, quality TEXT, kill_guid TEXT,
    rested_bonus INTEGER);
CREATE TABLE combatlog(t_ms INTEGER, event TEXT, src_role TEXT, src_name TEXT, dst_role TEXT, dst_guid TEXT,
    dst_npc INTEGER, dst_name TEXT, spell TEXT, spell_name TEXT, amount INTEGER, overkill INTEGER, crit INTEGER,
    miss TEXT, info_map INTEGER, info_x REAL, info_y REAL, src_guid TEXT, extra_spell TEXT, extra_name TEXT, session INTEGER, detail TEXT);
CREATE INDEX combatlog_t ON combatlog(t_ms);
CREATE INDEX combatlog_src ON combatlog(session,src_guid,t_ms);
CREATE INDEX combatlog_dst ON combatlog(session,dst_guid,t_ms);
CREATE VIEW mob_engagement AS SELECT k.session,k.guid,k.npc,k.name,k.credit,k.time AS journal_death_second,
    (SELECT min(c.t_ms) FROM combatlog c WHERE c.session=k.session AND c.dst_guid=k.guid
     AND c.src_role IN ('me','pet','group-player','group-pet') AND (c.event LIKE '%DAMAGE' OR c.event LIKE '%MISSED')
     AND c.t_ms<(k.time+1)*1000) AS first_observed_attack_ms,
    (SELECT min(c.t_ms) FROM combatlog c WHERE c.session=k.session AND c.dst_guid=k.guid AND c.event='UNIT_DIED'
     AND c.t_ms BETWEEN (k.time-2)*1000 AND (k.time+3)*1000-1) AS death_ms FROM kills k;
CREATE TABLE unit_states(t_ms INTEGER, guid TEXT, role TEXT, hp INTEGER, max_hp INTEGER, attack_power INTEGER,
    armor INTEGER, power_type INTEGER, power INTEGER, max_power INTEGER, x REAL, y REAL, map INTEGER, facing REAL,
    level INTEGER);
CREATE INDEX unit_states_t ON unit_states(t_ms);
CREATE VIEW my_health AS SELECT t_ms, hp, max_hp, round(100.0*hp/max_hp,1) AS pct, power, max_power, level
    FROM unit_states WHERE role='me';
CREATE TABLE levels(time INTEGER, session INTEGER, level INTEGER, xp INTEGER, max INTEGER);
CREATE TABLE zones(time INTEGER, session INTEGER, map INTEGER, zone TEXT, subzone TEXT, instance_type TEXT);
CREATE TABLE money(seq INTEGER, time INTEGER, session INTEGER, actor INTEGER, delta INTEGER, cause TEXT,
    status TEXT, quality TEXT, evidence INTEGER);
CREATE TABLE kills(seq INTEGER, time INTEGER, session INTEGER, guid TEXT, npc INTEGER, name TEXT, credit TEXT,
    xp INTEGER, looted INTEGER, source TEXT DEFAULT 'journal');
-- loot: what the loot windows showed, per source (kill_guid is the GUID of the corpse, herb, vein or chest;
-- source_kind tells which). Shown is not received. received_loot: the client's own receipt messages,
-- including items won by a roll; via looted = loot, pushed = handed over (e.g. quests), created = made.
CREATE TABLE loot(kill_guid TEXT, time INTEGER, session INTEGER, item INTEGER, quantity INTEGER, source_kind TEXT);
CREATE TABLE received_loot(time INTEGER, session INTEGER, actor INTEGER, variant INTEGER, item INTEGER,
    quantity INTEGER, via TEXT);
CREATE VIEW loot_sources AS
    SELECT e.seq,e.time,e.session,e.actor,json_extract(e.fields,'$.context') AS context,
           json_extract(e.fields,'$.action') AS action,json_extract(e.fields,'$.slot') AS slot,
           j.value AS source_guid,json_extract(a.fields,'$.variant') AS variant,
           json_extract(v.fields,'$.itemID') AS item,
           nullif(json_extract(e.fields,'$.counts[' || j.key || ']'),0) AS quantity
    FROM events e JOIN json_each(e.fields,'$.guids') j
    LEFT JOIN events a ON a.seq=json_extract(e.fields,'$.action') AND a.session=e.session
    LEFT JOIN events v ON v.seq=json_extract(a.fields,'$.variant')
    WHERE e.type='item.lootsource@1';
CREATE VIEW loot_closes AS
    SELECT o.session,o.seq AS open_seq,c.seq,c.time,o.seq AS parent FROM events o
    LEFT JOIN events c ON c.type='economy.interaction@1' AND c.session=o.session
      AND json_extract(c.fields,'$.parent')=o.seq AND json_extract(c.fields,'$.state')='close'
    WHERE o.type='economy.interaction@1' AND json_extract(o.fields,'$.kind')='loot' AND json_extract(o.fields,'$.state')='open';
CREATE VIEW loot_receipts AS
    WITH actions AS (
      -- The loot message often arrives just after the window closed and then carries no context.
      -- Assign it to the loot window that closed last before it, only if no other window opened
      -- in between and at most 10 s passed; the amount checks below stay strict.
      SELECT e.session,e.fields,COALESCE(json_extract(e.fields,'$.context'),(
               SELECT c.parent FROM loot_closes c WHERE c.session=e.session AND c.seq<e.seq
                 AND e.time-c.time BETWEEN 0 AND 10
                 AND NOT EXISTS (SELECT 1 FROM loot_closes o WHERE o.session=e.session AND o.open_seq>c.open_seq AND o.open_seq<e.seq)
               ORDER BY c.seq DESC LIMIT 1)) AS context
      FROM events e WHERE e.type='item.action@1' AND json_extract(e.fields,'$.kind')='loot'
    ), amounts AS (
      SELECT session,context,json_extract(fields,'$.variant') AS variant,
             json_extract(fields,'$.state') AS state,sum(json_extract(fields,'$.quantity')) AS amount,
             count(*) AS observations,count(json_extract(fields,'$.quantity')) AS measured
      FROM actions GROUP BY session,context,variant,state
    ), allocated AS (
      SELECT session,context,variant,sum(quantity) AS total,count(*) AS sources,count(quantity) AS measured
      FROM loot_sources WHERE variant IS NOT NULL GROUP BY session,context,variant
    )
    SELECT s.*, CASE WHEN v.amount=r.amount AND a.total=r.amount AND a.sources=a.measured
                       AND v.observations=v.measured AND r.observations=r.measured
                     THEN s.quantity END AS received,
           CASE WHEN v.amount=r.amount AND a.total=r.amount AND a.sources=a.measured
                       AND v.observations=v.measured AND r.observations=r.measured
                     THEN 'self-receipt-matched' ELSE 'visible-only' END AS evidence
    FROM loot_sources s
    LEFT JOIN amounts v ON v.session=s.session AND v.context=s.context AND v.variant=s.variant AND v.state='visible'
    LEFT JOIN amounts r ON r.session=s.session AND r.context=s.context AND r.variant=s.variant AND r.state='message-looted'
    LEFT JOIN allocated a ON a.session=s.session AND a.context=s.context AND a.variant=s.variant
    WHERE s.item IS NOT NULL;
CREATE VIEW npc_received AS
    SELECT k.npc,r.item,count(DISTINCT r.source_guid) AS individuals,sum(r.received) AS quantity
    FROM loot_receipts r JOIN kills k ON k.guid=r.source_guid AND k.session=r.session
    WHERE r.received IS NOT NULL GROUP BY k.npc,r.item;
CREATE VIEW movement_edges AS SELECT e.seq,e.session,a.epoch*1000+json_extract(e.fields,'$.ms') AS t_ms,
    json_extract(e.fields,'$.state') AS state,e.fields FROM events e JOIN anchors a ON a.seq=json_extract(e.fields,'$.anchor')
    WHERE e.type='movement.edge@1';
CREATE VIEW movement_pauses AS
    WITH transitions AS (SELECT session,seq,t_ms,state,lead(t_ms) OVER w AS end_ms,lead(state) OVER w AS next_state,
      lead(seq) OVER w AS next_seq FROM movement_edges WINDOW w AS (PARTITION BY session ORDER BY seq))
    SELECT session,t_ms AS start_ms,end_ms,end_ms-t_ms AS duration_ms,seq,next_seq FROM transitions
    WHERE state='stop' AND next_state='start' AND end_ms>=t_ms AND NOT EXISTS
    (SELECT 1 FROM events e WHERE e.session=transitions.session AND e.seq>transitions.seq AND e.seq<transitions.next_seq
     AND e.type='world.loading@1');
-- What other players crafted, by the system line: one row per line, from single lines and from 5-minute blocks alike.
CREATE TABLE crafts_others(seq INTEGER, n INTEGER, time INTEGER, session INTEGER, actor INTEGER, player TEXT, guid TEXT, item TEXT);
-- The game's own damage meter, one row per amount that is new (R4-171). scope: 'fight' = one fight (fight = its number),
-- 'running' = the running totals (fight = session type of the game: 0 overall, 1 current, 2 expired). meter = kind of
-- amount (game enumeration DamageMeterType, 0 = damage done, 2 = healing done). Without spell: total of a participant.
CREATE TABLE damage_meter(seq INTEGER, time INTEGER, session INTEGER, actor INTEGER, scope TEXT, fight INTEGER,
    meter INTEGER, source TEXT, rank INTEGER, name TEXT, spell INTEGER, creature TEXT, target TEXT, total NUMERIC,
    per_second REAL, overkill NUMERIC, seconds REAL, avoidable INTEGER, deadly INTEGER, pet INTEGER);
CREATE TABLE casts(time INTEGER, session INTEGER, ms INTEGER, spell INTEGER, state TEXT);
-- Cooldowns are not in the combat log. Evidence per spell: the client's own cooldown API for own spells
-- (cooldown.start), a reference file the user maintains, and the shortest observed gap between two casts
-- of the same unit (an upper bound, never the cooldown itself).
CREATE TABLE cooldown_reference(spell TEXT, duration_ms INTEGER, source TEXT, note TEXT);
CREATE VIEW spell_uses AS SELECT session, t_ms, src_guid, src_name, src_role, dst_guid, dst_name, spell, spell_name
    FROM combatlog WHERE event='SPELL_CAST_SUCCESS';
CREATE VIEW cooldown_bounds AS
    WITH g AS (SELECT spell, spell_name, t_ms - lag(t_ms) OVER (PARTITION BY src_guid, spell ORDER BY t_ms) AS gap
               FROM spell_uses WHERE src_guid LIKE 'Player-%' OR src_guid LIKE 'Pet-%')
    SELECT spell, max(spell_name) AS spell_name, min(gap) AS max_cooldown_ms, count(gap) AS repeats
    FROM g WHERE gap > 1500 GROUP BY spell;
CREATE VIEW spell_cooldowns AS
    SELECT spell, duration_ms, source FROM cooldown_reference
    UNION ALL SELECT spell, max_cooldown_ms, 'upper-bound-observed-gap' FROM cooldown_bounds;
"""

PLACE = """(SELECT p.{col} FROM places p WHERE p.t_ms BETWEEN {t}-600000 AND {t}+999
    AND p.session IS f.session AND (p.source='interaction' OR p.t_ms>={t}-30000) ORDER BY p.source='movement' DESC, p.t_ms DESC LIMIT 1) AS {alias}"""


def place_columns(t):
    """Position at time t (ms): movement within 30 s, otherwise the last vendor/mailbox/AH spot within 10 min."""
    return ",\n  ".join(PLACE.format(col=c, t=t, alias=a) for c, a in
                         (("map", "map"), ("mx", "mx"), ("my", "my"), ("source", "place_source"))) + ","


CONTEXT = """
CREATE VIEW {name} AS SELECT f.*,
  {place}
  (SELECT l.level FROM levels l WHERE l.session IS f.session AND l.time<=f.time ORDER BY l.time DESC LIMIT 1) AS level,
  (SELECT z.zone FROM zones z WHERE z.session IS f.session AND z.time<=f.time ORDER BY z.time DESC LIMIT 1) AS zone,
  (SELECT z.subzone FROM zones z WHERE z.session IS f.session AND z.time<=f.time ORDER BY z.time DESC LIMIT 1) AS subzone,
  CAST(strftime('%w', f.time, 'unixepoch', 'localtime') AS INTEGER) AS weekday,
  CAST(strftime('%H', f.time, 'unixepoch', 'localtime') AS INTEGER) AS hour,
  date(f.time, 'unixepoch', 'localtime') AS day
FROM {table} f;
"""


def corridor(mx, my, ax, ay, bx, by, width):
    """1 when (mx,my) lies within width of the segment A-B (map coordinates 0..1), else 0."""
    if None in (mx, my):
        return 0
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((mx - ax) * dx + (my - ay) * dy) / (dx * dx + dy * dy or 1)))
    return int(math.hypot(mx - (ax + t * dx), my - (ay + t * dy)) <= width)


def compass(facing):
    """Facing in radians (0 = north, counter-clockwise, as the client reports) to N/NW/W/.../NE."""
    if facing is None:
        return None
    return ["N", "NW", "W", "SW", "S", "SO", "O", "NO"][int(((facing % (2 * math.pi)) + math.pi / 8) // (math.pi / 4)) % 8]


def connect(path):
    db = sqlite3.connect(path, uri=True)
    db.create_function("corridor", 7, corridor, deterministic=True)
    db.create_function("compass", 1, compass, deterministic=True)
    return db


def xp_history(ev, db):
    """Experience deltas from player.xp rows; a gain within 2 s after an own or group kill counts as
    kill experience (quality model), within 3 s of a quest turn-in as quest experience."""
    kills = db.execute("SELECT session, time, guid FROM kills WHERE credit IN ('own','group')").fetchall()
    turnins = [(e.session,e.time) for e in ev if e.kind == "quest.state@1" and e.f.get("state") == "turned-in"]
    previous, rested = {}, {}
    for e in ev:
        if e.kind != "player.xp@1" or e.f.get("xp") is None or e.f.get("level") is None:
            continue
        before = previous.get(e.session)
        previous[e.session] = (e.f["level"], e.f["xp"], e.f.get("max"))
        pool_before, pool = rested.get(e.session), e.f.get("rested") or 0
        rested[e.session] = pool
        if not before or e.f["trigger"] == "session-start":
            continue
        level, xp, top = before
        delta = e.f["xp"] - xp if e.f["level"] == level else (top or 0) - xp + e.f["xp"]
        if delta <= 0:
            continue
        cause, quality, guid = None, "unknown", None
        if any(sid == e.session and abs(e.time - t) <= 3 for sid,t in turnins):
            cause, quality = "quest", "model"
        else:
            near = [(e.time - t, g) for sid, t, g in kills if sid == e.session and 0 <= e.time - t <= 2]
            if near:
                cause, quality, guid = "kill", "model", min(near)[1]
        # Rested experience doubles kill experience and drains the pool by the bonus (L10).
        bonus = max(0, min(delta // 2, pool_before - pool)) if pool_before is not None else None
        db.execute("INSERT INTO xp VALUES(?,?,?,?,?,?,?,?)", (e.time, e.session, e.f["level"], delta, cause, quality, guid,
                                                              bonus))


def airborne(db):
    """Airborne phases from the client's falling flag (bit 0): jumps and falls alike. A real jump key
    is not observed (no input hooks, see COMPLIANCE); short phases (< 1.5 s) are mostly jumps."""
    rows = db.execute("SELECT session, t_ms, map, mx, my, wx, wy, flags FROM positions ORDER BY session, t_ms")
    start = None
    last = None
    for session, t, m, mx, my, wx, wy, flags in rows:
        flags = flags or 0
        if last and last[0] != session:
            start = None
        if flags & 1 and start is None:
            start = (session, t, m, mx, my, wx, wy, flags)
        elif not flags & 1 and start is not None:
            yards = None
            if None not in (start[5], start[6], wx, wy):
                yards = round(math.hypot(wx - start[5], wy - start[6]), 2)
            db.execute("INSERT INTO airborne VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
                       (session, start[1], t, t - start[1], start[2], start[3], start[4], mx, my, yards,
                        int(bool(start[7] & 16)), int(bool(start[7] & 4))))
            start = None
        last = (session,)


def unlocks(ev, db):
    """When something was unlocked: exact client announcements, achievement dates, and for collection
    snapshots the first snapshot that contains an ID (precision 'before' for the very first snapshot,
    'between' when it appeared across sessions, 'observed' inside a session)."""
    db.execute("CREATE TABLE unlocks(kind TEXT, id INTEGER, time INTEGER, earliest INTEGER, session INTEGER, precision TEXT, source TEXT)")
    known, last = {}, {}
    snaps = []
    for e in ev:
        f = e.f
        if e.kind == "character.collection@1":
            if f.get("part") == 1 or not snaps or snaps[-1][1] != f.get("kind") or snaps[-1][0] != e.session:
                snaps.append([e.session, f.get("kind"), e.time, set()])
            snaps[-1][3].update(f.get("ids") or [])
        elif e.kind == "collection.unlock@1" and not f.get("removed"):
            key = f.get("appearance") if f.get("kind") == "appearance" and f.get("appearance") else f.get("id")
            db.execute("INSERT INTO unlocks VALUES(?,?,?,?,?,?,?)", (f.get("kind"), key, e.time, e.time, e.session, "exact", "event"))
        elif e.kind == "achievement.list@1":
            for aid, done, date in zip(f.get("ids") or [], f.get("done") or [], f.get("dates") or []):
                if done and date:
                    t = int(datetime.strptime(date, "%Y-%m-%d").timestamp())
                    db.execute("INSERT INTO unlocks VALUES(?,?,?,?,?,?,?)", ("achievement", aid, t, t, e.session, "date", "achievement"))
    for session, kind, t, ids in snaps:
        seen = known.setdefault(kind, set())
        prev = last.get(kind)
        for i in sorted(ids - seen):
            if prev is None:
                row = (kind, i, t, None, session, "before", "snapshot")
            elif prev[0] != session:
                row = (kind, i, t, prev[1], session, "between", "snapshot")
            else:
                row = (kind, i, t, prev[1], session, "observed", "snapshot")
            db.execute("INSERT INTO unlocks VALUES(?,?,?,?,?,?,?)", row)
        seen |= ids
        last[kind] = (session, t)
    db.execute("CREATE VIEW unlock_first AS SELECT kind, id, min(time) AS time, (SELECT u2.precision FROM unlocks u2 "
               "WHERE u2.kind=u.kind AND u2.id=u.id ORDER BY CASE u2.precision WHEN 'exact' THEN 0 WHEN 'date' THEN 1 "
               "WHEN 'observed' THEN 2 WHEN 'between' THEN 3 ELSE 4 END, u2.time LIMIT 1) AS best_precision "
               "FROM unlocks u GROUP BY kind, id")


def addon_tables(db, data):
    """Offline add-on data (tools/addon_data.py) next to the journal: waypoints, gathering nodes, vendor prices."""
    db.execute("CREATE VIEW IF NOT EXISTS loot_value AS SELECT l.*, p.price AS vendor_price, l.quantity * p.price AS "
               "vendor_value FROM loot l LEFT JOIN addon_vendor_prices p ON p.item = l.item")
    addons = (data or {}).get("addons", {})
    for w in addons.get("tomtom", {}).get("waypoints", []):
        db.execute("INSERT INTO addon_waypoints VALUES('tomtom',?,?,?,?,?,?)",
                   (w.get("profile"), w.get("map"), w.get("x"), w.get("y"), w.get("title"), w.get("from")))
    for kind, nodes in addons.get("gathermate2", {}).items():
        for n in nodes:
            db.execute("INSERT INTO addon_nodes VALUES('gathermate2',?,?,?,?,?)",
                       (kind, n.get("map"), n.get("x"), n.get("y"), str(n.get("node"))))
    for key, price in addons.get("auctionator", {}).get("vendor_prices", {}).items():
        db.execute("INSERT INTO addon_vendor_prices VALUES('auctionator',?,?,?)",
                   (key, int(key) if str(key).isdigit() else None, int(price)))


COMBAT_FIELDS = ("t_ms", "event", "src_role", "src_name", "dst_role", "dst_guid", "dst_npc", "dst_name", "spell",
                 "spell_name", "amount", "overkill", "crit", "miss", "info_map", "info_x", "info_y", "src_guid",
                 "extra_spell", "extra_name", "detail")
UNIT_FIELDS = ("t_ms", "guid", "role", "hp", "max_hp", "attack_power", "armor", "power_type", "power", "max_power",
               "x", "y", "map", "facing", "level")


def source_kind(guid):
    kind = (guid or "").split("-")[0]
    return {"Creature": "creature", "Vehicle": "creature", "Pet": "creature", "GameObject": "object",
            "Item": "item"}.get(kind, "other")


def combat_values(row):
    return (*(row[field] for field in COMBAT_FIELDS[:-1]), json.dumps(row["detail"]))


def unit_values(row):
    return tuple(row[field] for field in UNIT_FIELDS)


# Types that only go into the events table and its views. No evaluation below reads them, so they need not stay in
# memory: they are by far the most rows of a long history (PLAN block 3). Waypoints and casts are written to their
# own tables in the same pass. test_journal_sqlite checks that the evaluation modules do not name one of them.
STREAMED = {"state.raw@1", "state.block@1", "event.raw@1", "event.block@1", "craft.seen@1", "craft.seen@2", "craft.seen@3", "craft.others@1",
            "chat.message@1", "combat.presence@1", "combat.player@1", "combat.player@2", "player.aura@1", "player.cast@1", "player.cast@2", "movement.edge@1",
            "movement.block@1", "movement.block@2", "achievement.criteria@1", "client.settings@1", "statistic.list@1",
            "addon.integration@1", "game.notice@1", "game.notice@2",
            # Block 30: event families in the event.block format
            "combat.damagemeter@1", "combat.damagemeter@2",
            *event_topics.KINDS, *state_topics.KINDS}


def meter_rows(meter, e):
    """Single amounts of the game's damage meter: one row per participant or spell whose amount is new."""
    for scope, fight, kind, source, rank, facts, n, seconds in meter.amounts(e.seq, e.kind, e.f):
        def flag(name):
            return {"true": 1, "false": 0}.get(facts.get(name))
        yield (e.seq, e.time, e.session, e.actor, scope, fight, kind, source or facts.get("sourceGUID") or facts.get("sourceCreatureID"),
               rank, facts.get("name"), int(facts["spellID"]) if facts.get("spellID", "").isdigit() else None,
               facts.get("creatureName") or None, facts.get("unitName") or None, n.get("totalAmount"), n.get("amountPerSecond"),
               n.get("overkillAmount"), seconds, flag("isAvoidable"), flag("isDeadly"), flag("isPet"))


class Kept(list):
    """The rows the evaluations need, with what they ask about all rows."""

    def __init__(self):
        super().__init__()
        self.spans, self.full, self.texts = {}, set(), {}

    def text(self, value):
        return self.texts.setdefault(value, value) if len(value) <= 80 else value

    def stream(self, events):
        for event in events:
            extend(self.spans, event)
            if beyond(event.kind):
                self.full.add((event.actor, event.session))
            if event.kind not in STREAMED:
                # the same names and ids come back in many rows: one copy of each text is enough
                event.f = {k: self.text(v) if type(v) is str else v for k, v in event.f.items()}
                self.append(event)
            yield event


def build(ev, db, combatlog_lines=None, cooldowns=(), price_source="auto", groups=(), *,
          combat_rows=None, combat_loader=None, session_windows=None, opening=None, time_window=None, catalog=None):
    """ev: every event once, in journal order; a generator is enough."""
    db.executescript(SCHEMA)
    views, kept, batch = SourceViews(db, catalog), Kept(), []
    anchors, meter = {}, Meter()
    for e in kept.stream(ev):
        f = e.f
        batch.append((e.seq, e.kind, e.time, e.session, e.actor, json_text(f)))
        if len(batch) >= 5000:
            db.executemany("INSERT INTO events VALUES(?,?,?,?,?,?)", batch)
            batch.clear()
        views.add(e)
        # before 0.2.66 the damage meter was recorded among the other state answers
        if e.kind in ("combat.damagemeter@1", "combat.damagemeter@2") or (
                e.kind == "state.raw@1" and str(f.get("name")).startswith("C_DamageMeter.")):
            db.executemany("INSERT INTO damage_meter VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", meter_rows(meter, e))
        elif e.kind == "craft.others@1" or e.kind in CRAFT_SEEN and f.get("player"):
            db.executemany("INSERT INTO crafts_others VALUES(?,?,?,?,?,?,?,?)", (
                (e.seq, n, at, e.session, e.actor, line["player"], line.get("guid"), line["item"])
                for n, (at, line) in enumerate(craft_lines(e.kind, e.time, f), 1)))
        elif e.kind == "time.anchor@1":
            anchors[e.seq] = (f.get("epoch") or e.time, f["clock"])
            db.execute("INSERT INTO anchors VALUES(?,?,?,?)", (e.session, e.seq, anchors[e.seq][0], f["clock"]))
        elif e.kind in ("movement.block@1", "movement.block@2") and f.get("anchor") in anchors:
            epoch = anchors[f["anchor"]][0]
            rows = decode(f)
            db.executemany("INSERT INTO positions VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)", (
                (e.session, epoch * 1000 + r["ms"], f.get("map"), f.get("instance"),
                 r["mx"] / 1e6 if r["mx"] is not None else None, r["my"] / 1e6 if r["my"] is not None else None,
                 r["wx"] / 100 if r["wx"] is not None else None, r["wy"] / 100 if r["wy"] is not None else None,
                 r["facing"] / 1000 if r["facing"] is not None else None,
                 r["speed"] / 100 if r["speed"] is not None else None, r["flags"], e.seq,
                 r["z"] / 100 if r.get("z") is not None else None) for r in rows))
            db.executemany("INSERT INTO places VALUES(?,?,?,?,?,?)", (
                (epoch * 1000 + r["ms"], e.session, f.get("map"), r["mx"] / 1e6, r["my"] / 1e6, "movement")
                for r in rows if r["mx"] is not None and r["my"] is not None))
        elif e.kind == "economy.interaction@1" and e.f.get("state") == "open" and e.time is not None:
            db.execute("INSERT INTO places VALUES(?,?,?,?,?,?)",
                       (e.time * 1000, e.session, e.f.get("map"), e.f.get("x"), e.f.get("y"), "interaction"))
            if e.f.get("zone"):
                db.execute("INSERT INTO zones VALUES(?,?,?,?,?,?)", (e.time, e.session, e.f.get("map"), e.f["zone"], None, None))
        elif e.kind == "player.xp@1":
            db.execute("INSERT INTO levels VALUES(?,?,?,?,?)", (e.time, e.session, f.get("level"), f.get("xp"), f.get("max")))
        elif e.kind == "world.zone@1":
            db.execute("INSERT INTO zones VALUES(?,?,?,?,?,?)",
                       (e.time, e.session, f.get("map"), f.get("zone"), f.get("subzone"), f.get("instanceType")))
        elif e.kind in ("player.cast@1", "player.cast@2"):
            db.execute("INSERT INTO casts VALUES(?,?,?,?,?)", (e.time, e.session, f.get("ms"), f.get("spell"), f["state"]))
    db.executemany("INSERT INTO events VALUES(?,?,?,?,?,?)", batch)
    ev = kept
    by = {e.seq: e for e in ev}
    economy = project(ev, opening=opening)
    windows = SessionWindows(spans=kept.spans) if session_windows is None else session_windows
    if combatlog_lines is not None:
        combat_rows = records(combatlog_lines), unit_states(combatlog_lines)
    if combat_loader is not None:
        combat_loader(db, windows)
    elif combat_rows is not None:
        fights, units = combat_rows
        values = (combat_values(row) for row in fights)
        db.executemany("INSERT INTO combatlog VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                       ((*row[:-1], windows.at(row[0]), row[-1]) for row in values))
        db.executemany("INSERT INTO unit_states VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", map(unit_values, units))
    for w in economy["wallet"]:
        d = by[w["seq"]]
        causes = [a for a in w.get("allocations", [])]
        if causes:
            for a in causes:
                db.execute("INSERT INTO money VALUES(?,?,?,?,?,?,?,?,?)",
                           (d.seq, d.time, d.session, d.actor, a["amount"], a["cause"], w["status"], "reconciled",
                            a.get("evidence")))
            continue
        db.execute("INSERT INTO money VALUES(?,?,?,?,?,?,?,?,?)",
                   (d.seq, d.time, d.session, d.actor, w["net"], None, w["status"], "unknown", None))
    k = kill_history(ev)
    for kill in k["kills"]:
        seq = kill["seq"]
        db.execute("INSERT INTO kills VALUES(?,?,?,?,?,?,?,?,?,?)", (seq, kill["time"], kill["session"], kill["guid"],
                   kill["npc"], kill["name"], kill["credit"], kill["xp"], 1 if kill["looted"] else None, "journal"))
    db.executemany("INSERT INTO loot VALUES(?,?,?,?,?,?)", (
        (x["guid"], x["time"], x["session"], x["itemID"], x["quantity"], source_kind(x["guid"])) for x in k["contents"]))
    db.executemany("INSERT INTO received_loot VALUES(?,?,?,?,?,?,?)", (
        (x["time"], x["session"], x["actor"], x["variant"], x["itemID"], x["quantity"], x["via"]) for x in k["received"]))
    combat_kills(db)
    xp_history(ev, db)
    airborne(db)
    unlocks(ev, db)
    own = {}
    for e in ev:
        if e.kind == "cooldown.start@1" and e.f.get("kind") == "spell" and e.f.get("duration"):
            own[str(e.f["id"])] = e.f["duration"]
    db.executemany("INSERT INTO cooldown_reference VALUES(?,?,?,?)",
                   [(k, v, "own-cooldown-api", None) for k, v in sorted(own.items())] +
                   [(str(c["spell"]), int(c["duration_ms"]), "reference-file", c.get("note")) for c in cooldowns])
    db.execute("CREATE INDEX events_type_session ON events(type,session,seq)")
    views.finish()
    derive(ev, db, economy, price_source, groups, time_window=time_window,
           observed=session_windows.bounds if time_window is not None and session_windows is not None else None)
    db.execute("""CREATE VIEW combat_ctx_base AS
        SELECT c.*, c.t_ms/1000 AS time, j.actor AS session_actor
        FROM combatlog c LEFT JOIN events j ON j.seq=c.session AND j.type='session.started@1'""")
    for name, table in (("money_ctx", "money"), ("kills_ctx", "kills"), ("loot_ctx", "loot"),
                        ("received_loot_ctx", "received_loot"), ("xp_ctx", "xp"),
                        ("combat_ctx", "combat_ctx_base")):
        db.executescript(CONTEXT.format(name=name, table=table, place=place_columns("f.time*1000")))
    db.commit()


def reference(path):
    """Optional CSV with the columns spell,duration_ms[,note]; spell is the combat log spell ID."""
    if not path:
        return []
    with Path(path).open(encoding="utf-8", newline="") as f:
        return [r for r in csv.DictReader(f) if (r.get("spell") or "").strip() and (r.get("duration_ms") or "").strip().isdigit()]


def main(wtf, output, logs=None, cooldowns=None, price_source="auto", npc_groups=None):
    output = safe_output(output)
    require(not output.resolve().is_relative_to(wtf.resolve()), "The target is inside the data source")
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".omniview-sql-") as tmp:
        for path, (copy, _) in stable_copies(wtf, Path(tmp)).items():
            roots = read(copy)
            if not (isinstance(roots.get("OmniViewDB"), dict) and "reloaded" in roots["OmniViewDB"]):
                continue
            stream, catalog, rows = root_journal(roots)
            target = output / f"omniview-{datetime.now():%Y%m%d-%H%M%S}.sqlite"
            db = connect(target)
            lines = []
            for log in sorted(logs.glob("WoWCombatLog*.txt")) if logs and logs.is_dir() else ():
                copy_log = Path(tmp) / log.name
                shutil.copyfile(log, copy_log)
                lines.extend(copy_log.read_text(encoding="utf-8", errors="replace").splitlines())
            build(events(catalog, rows), db, lines, reference(cooldowns), price_source,
                  groups_file(npc_groups), catalog=catalog)
            saved = next((wtf / "Account").glob("*/SavedVariables"), None)
            addon_tables(db, collect(saved) if saved else None)
            db.commit()
            db.close()
            return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wtf", type=Path, default=game_folder() / "WTF")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--logs", type=Path, default=game_folder() / "Logs")
    parser.add_argument("--cooldowns", type=Path, help="CSV spell,duration_ms[,note] als Referenz fremder Abklingzeiten")
    parser.add_argument("--price-source", default="auto",
                        help="Marktpreisquelle: auto, auctionator, tsm-dbmarket, own-auction-view oder vendor (Standard ohne Preis-Add-on)")
    parser.add_argument("--npc-groups", type=Path, help="CSV npc,group[,source], z. B. 285,Murloc; gleiche Modelle erben die Gruppe")
    args = parser.parse_args()
    if args.output is None:
        args.output = backup_folder() / "Datenbank"
    print(main(**vars(args)))
