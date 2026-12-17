"""P5.1 - Kills per unit and NPC, joined with loot by the client's loot source GUIDs.

Input are decoded journal events (economy_projection.Event). Every kill keeps the signals
that reported it; credit is derived from those signals, never from missing data:
  own         a client signal names the player, the player's pet or a unit the player controls
  group       the client names a group member as killer
  observed    the client reported only the death (UNIT_DIED or the combat log death)
  foreign-tap the unit was tapped by someone else when it died
A slain message without GUID is joined by unit name to the nearest kill within 5 seconds.
"""
from collections import Counter, defaultdict

OWN = {"player", "pet", "mine"}
WINDOW = 5


def npc_of(guid):
    parts = (guid or "").split("-")
    if len(parts) >= 7 and parts[0] in ("Creature", "Vehicle") and parts[5].isdigit():
        return int(parts[5])


def kill_history(records):
    units, variants, actions = {}, {}, {}
    kills, order, messages, sources = {}, [], [], []
    signals, unavailable = Counter(), []
    cleared, received = set(), []
    for r in records:
        k, f = r.kind, r.f
        if k == "combat.unit@1":
            units.setdefault(f["guid"], {})
            units[f["guid"]].update({x: f[x] for x in ("name", "level", "classification", "creatureType",
                                                         "family", "npc", "map") if x in f})
        elif k == "item.variant@1":
            variants[r.seq] = f.get("itemID")
        elif k == "item.action@1" and f.get("kind") == "loot" and f.get("state") == "visible":
            actions[r.seq] = (f.get("variant"), f.get("quantity") or 0)
        elif k == "item.action@1" and f.get("kind") == "loot" and f.get("state") == "cleared":
            cleared.add(f.get("basis"))
        elif k == "item.action@1" and f.get("kind") == "loot" and str(f.get("state")).startswith("message-"):
            # The client's own receipt message; the only proof for items won by a roll.
            received.append(dict(time=r.time, session=r.session, actor=r.actor, variant=f.get("variant"),
                                 itemID=variants.get(f.get("variant")), quantity=f.get("quantity"),
                                 via=f["state"][8:]))
        elif k == "item.lootsource@1":
            sources.append(r)
        elif k == "economy.diagnostic@1" and f.get("reason") == "unavailable-event":
            unavailable.append(f.get("source"))
        elif k == "combat.message@1":
            messages.append(r)
        elif k == "combat.kill@1":
            signals[f["signal"]] += 1
            guid = f.get("guid")
            if not guid:
                messages.append(r)
                continue
            key = (r.session, guid)
            kill = kills.get(key)
            if kill is None:
                kill = kills[key] = dict(seq=r.seq, guid=guid, npc=f.get("npc") or npc_of(guid), time=r.time,
                                          session=r.session, actor=r.actor, map=f.get("map"), x=f.get("x"),
                                          y=f.get("y"), signals=[], killers=set(), tapDenied=None,
                                          xp=None, messages=[], loot=[], money_slots=0, looted=False)
                order.append(kill)
            kill["signals"].append(f["signal"])
            kill["signal_name"] = kill.get("signal_name") or f.get("name")
            kill["killers"].add(f["killer"])
            if f.get("tapDenied") is not None:
                kill["tapDenied"] = f["tapDenied"]

    def name_of(kill):
        return units.get(kill["guid"], {}).get("name") or kill.get("signal_name")

    unmatched = []
    for m in messages:
        f = m.f
        kind = f.get("signal") or f.get("kind")
        if kind not in ("self-slain-message", "xp-kill"):
            continue
        hit = None
        if f.get("name") and m.time is not None:
            near = [k for k in order if k["session"] == m.session and k["time"] is not None
                    and abs(k["time"] - m.time) <= WINDOW and name_of(k) == f["name"]
                    and kind not in k["messages"]]
            hit = min(near, key=lambda k: abs(k["time"] - m.time), default=None)
        if hit is None:
            unmatched.append(dict(kind=kind, name=f.get("name"), time=m.time, amount=f.get("amount")))
            continue
        hit["messages"].append(kind)
        if kind == "self-slain-message":
            hit["killers"].add("player")
        else:
            hit["xp"] = f.get("amount")

    # Every loot source counts, with or without a kill in the journal (group kills, herbs, chests).
    # A source opened again shows what was left behind before; only the surplus is new.
    contents, windows = [], {}
    for s in sources:
        f = s.f
        item = actions.get(f.get("action"))
        for guid, count in zip(f.get("guids", []), f.get("counts", [])):
            kill = kills.get((s.session, guid))
            if kill is not None:
                kill["looted"] = True
            if item:
                number = variants.get(item[0])
                key = (s.session, guid, number)
                window = windows.get(key)
                if window is None or window["context"] != f.get("context"):
                    window = windows[key] = dict(context=f.get("context"), old=window["left"] if window else 0, left=0)
                amount = max(count, 0)
                repeated = min(amount, window["old"]) if amount else min(1, window["old"])
                window["old"] -= repeated
                if f.get("action") not in cleared:
                    window["left"] += amount or 1
                if repeated and repeated >= amount:
                    continue
                entry = dict(itemID=number, variant=item[0], quantity=amount - repeated if amount else None,
                             slot=f["slot"])
                contents.append(dict(entry, guid=guid, time=s.time, session=s.session))
                if kill is not None:
                    kill["loot"].append(entry)
            elif kill is None:
                continue
            elif f.get("slotType") != 1:
                kill["money_slots"] += 1

    by_npc = defaultdict(lambda: dict(name=None, kills=0, own=0, looted=0, xp=0, items=defaultdict(
        lambda: dict(drops=0, quantity=0))))
    for kill in order:
        killers = kill.pop("killers")
        if kill["tapDenied"]:
            credit = "foreign-tap"
        elif killers & OWN:
            credit = "own"
        elif "group" in killers:
            credit = "group"
        else:
            credit = "observed"
        kill["credit"], kill["killers"], kill["name"] = credit, sorted(killers), name_of(kill)
        n = by_npc[kill["npc"]]
        n["name"] = n["name"] or kill["name"]
        n["kills"] += 1
        n["own"] += credit == "own"
        n["looted"] += kill["looted"]
        n["xp"] += kill["xp"] or 0
        for item in {x["itemID"] for x in kill["loot"]}:
            n["items"][item]["drops"] += 1
        for x in kill["loot"]:
            if x["quantity"] is not None:
                n["items"][x["itemID"]]["quantity"] += x["quantity"]
            else:
                n["items"][x["itemID"]]["unknown_quantity_slots"] = n["items"][x["itemID"]].get("unknown_quantity_slots", 0) + 1
    npc = {str(k): dict(v, items={str(i): dict(d) for i, d in v["items"].items()}) for k, v in by_npc.items()}
    return dict(rules=1, kills=order, contents=contents, received=received, by_npc=npc, signals=dict(signals),
                credit=dict(Counter(k["credit"] for k in order)), unmatched_messages=unmatched,
                units_seen=len(units), unavailable_events=sorted(set(unavailable)))
