"""P4.5 · FIFO stock lots and acquisition cost, projected from the private item history.

Lots are an accounting model on top of measured stock changes: the quantities come from
observed slot samples, the assignment of a consumption to a lot is always "fifo-model".
Every lot carries field-level quality for quantity, acquisition and unit cost. Unknown
costs stay unknown; nothing is estimated to make a report look complete.
"""
from collections import defaultdict, deque

ZERO_COST = {"loot", "loot-message", "quest"}
PURCHASE = {"vendor-purchase-request", "vendor-buyback-request"}
PRODUCED = {"crafted", "disenchant-output"}
PROCESS_INPUT = {"craft-input", "disenchant-input"}
SAME_AS_FIFO = object()


def _owner(locations):
    return locations[0][0] if locations else None


def _primary(residual):
    """The evidence that decides the lot source; confirmations do not add a second cause."""
    evidence = [e for e in residual["evidence"] if e["kind"] != "loot-message-confirmation"]
    if residual["status"] in ("explained", "tentative", "partial") and evidence:
        return evidence[0]
    return None


def build_lots(history, *, auction_sales=()):
    pools = defaultdict(deque)            # (owner, variant) -> open lots, oldest first
    transit = defaultdict(list)           # mail transit id -> consumed portions
    averages = {}                         # (owner, variant) -> (quantity, rolling unit cost)
    auction_keys = {(sale["actor"], sale["variant"]) for sale in auction_sales}
    posted = defaultdict(int)             # observed quantities currently away from carried stock
    possible_returns = set()              # mail gains overlapping an outstanding posted quantity
    processes = defaultdict(lambda: {"copper": 0.0, "unknown": False, "inputs": 0,
                                     "average_copper": 0.0, "average_unknown": False, "slots": set()})
    recipes = history.get("recipes", {})
    crafted_outputs = defaultdict(int)
    for residual in history["residuals"]:
        evidence = _primary(residual)
        if residual["sign"] > 0 and evidence and evidence["kind"] == "crafted":
            crafted_outputs[evidence.get("process")] += 1
    lots, consumptions, shortfalls = [], [], []

    def new_lot(owner, variant, qty, time, batch, source, unit, quality, origin=None, *,
                average_unit=SAME_AS_FIFO, acquisition_evidence=None):
        if average_unit is SAME_AS_FIFO:
            average_unit = unit
        previous_qty, previous_unit = averages.get((owner, variant), (0, 0.0))
        new_qty = previous_qty + qty
        pooled_unit = None
        if previous_unit is not None and average_unit is not None:
            pooled_unit = (previous_unit * previous_qty + average_unit * qty) / new_qty
        averages[owner, variant] = new_qty, pooled_unit
        lot = dict(id=len(lots) + 1, owner=owner, variant=variant, quantity=qty, remaining=qty,
                   acquired=time, batch=batch, source=source, unit_cost=unit, origin=origin or len(lots) + 1,
                   acquisition_evidence=acquisition_evidence,
                   quality=dict(quantity="observed", acquired="observed-batch-time" if origin is None else "carried",
                                unit_cost=quality))
        lots.append(lot)
        pools[owner, variant].append(lot)
        return lot

    def take(owner, variant, qty, time, batch, reason, *, actor=None, evidence_status=None, evidence=None):
        """Allocate origin by FIFO and record both historical costs for each covered unit."""
        portions, pool = [], pools[owner, variant]
        stock_qty, average_unit = averages.get((owner, variant), (0, None))
        if qty < stock_qty:
            averages[owner, variant] = stock_qty - qty, average_unit
        else:
            averages.pop((owner, variant), None)
        context = dict(owner=owner, actor=actor, variant=variant, batch=batch, time=time,
                       reason=reason, evidence_status=evidence_status, evidence=evidence,
                       assumed_auction_return=(owner, variant) in possible_returns)
        while qty and pool:
            lot = pool[0]
            n = min(qty, lot["remaining"])
            lot["remaining"] -= n
            qty -= n
            portions.append((lot, n))
            consumptions.append(dict(context, lot=lot["id"], quantity=n,
                                     unit_cost=lot["unit_cost"], average_unit_cost=average_unit,
                                     method="fifo-model"))
            if not lot["remaining"]:
                pool.popleft()
        if qty:
            shortfalls.append(dict(owner=owner, variant=variant, quantity=qty, batch=batch, time=time, reason=reason))
            consumptions.append(dict(context, lot=None, quantity=qty, unit_cost=None, average_unit_cost=None,
                                     method="unobserved-stock"))
        return portions, qty, average_unit

    steps = []
    for m in history["moves"]:
        if m["source"][0] != m["target"][0]:
            steps.append(((m["time"] or 0, m["batch"], 0), "move", m))
    for r in history["residuals"]:
        steps.append(((r["time"] or 0, r["batch"], 1 if r["sign"] < 0 else 2), "residual", r))
    for sale in auction_sales:
        steps.append(((sale["time"], sale["invoice"], 1), "auction-sale", sale))
    steps.sort(key=lambda s: s[0])

    for _, kind, x in steps:
        if kind == "auction-sale":
            key = x["actor"], x["variant"]
            take(*key, x["quantity"], x["time"], x["invoice"], kind, actor=x["actor"],
                 evidence_status="confirmed-sale", evidence=x["invoice"])
            posted[key] = max(0, posted[key] - x["quantity"])
            continue
        if kind == "move":
            portions, missing, average_unit = take(x["source"][0], x["variant"], x["quantity"], x["time"],
                                                   x["batch"], "owner-move")
            for lot, n in portions:
                new_lot(x["target"][0], x["variant"], n, lot["acquired"], x["batch"], lot["source"],
                        lot["unit_cost"], lot["quality"]["unit_cost"], origin=lot["origin"],
                        average_unit=average_unit)
            if missing:
                new_lot(x["target"][0], x["variant"], missing, x["time"], x["batch"], "unobserved", None, "unknown")
            continue
        r, ev = x, _primary(x)
        owner, variant, qty = _owner(r["locations"]), r["variant"], r["quantity"]
        cause = ev["kind"] if ev else r["status"]
        if (owner, variant) in auction_keys:
            key = owner, variant
            if (r["sign"] < 0 and r["evidence"]
                    and all(claim["kind"] == "auction-post-request" for claim in r["evidence"])):
                posted[key] += qty
                continue
            if r["sign"] > 0 and ev and cause == "mail-received" and not ev.get("transit"):
                # The journal may lack an auction-return ID. Avoid adding possible returns a second time.
                possible_return = min(posted[key], qty)
                if possible_return:
                    possible_returns.add(key)
                    posted[key] -= possible_return
                    qty -= possible_return
                if not qty:
                    continue
        if r["sign"] < 0:
            portions, missing, average_unit = take(owner, variant, qty, r["time"], r["batch"], cause,
                                                   actor=r["actor"], evidence_status=r["status"],
                                                   evidence=ev["source"] if ev else None)
            if ev and ev["kind"] in PROCESS_INPUT and ev.get("process"):
                p = processes[ev["process"]]
                p["inputs"] += qty
                for lot, n in portions:
                    if lot["unit_cost"] is None:
                        p["unknown"] = True
                    else:
                        p["copper"] += lot["unit_cost"] * n
                p["unknown"] = p["unknown"] or bool(missing)
                slot = ev.get("recipeSlot")
                if r["status"] != "explained" or slot is None or slot in p["slots"] or missing or average_unit is None:
                    p["average_unknown"] = True
                else:
                    p["average_copper"] += average_unit * qty
                    p["slots"].add(slot)
            if ev and ev["kind"] == "mail-sent" and ev.get("transit"):
                transit[ev["transit"]].extend((lot, n, average_unit) for lot, n in portions)
            continue
        if r["status"] == "reconciled":
            new_lot(owner, variant, qty, r["time"], r["batch"], "reconciliation", None, "unknown-acquisition")
        elif ev and ev["kind"] in PURCHASE:
            copper = ev.get("copper")
            if copper is not None and qty:
                new_lot(owner, variant, qty, r["time"], r["batch"], ev["kind"], copper / qty, "allocated-wallet")
            else:
                new_lot(owner, variant, qty, r["time"], r["batch"], ev["kind"], None, "unknown")
        elif ev and ev["kind"] in ZERO_COST:
            new_lot(owner, variant, qty, r["time"], r["batch"], ev["kind"], 0.0, "zero-cost-acquisition",
                    acquisition_evidence=ev["source"] if r["status"] == "explained" else None)
        elif ev and ev["kind"] in PRODUCED:
            process = ev.get("process")
            p = processes.get(process)
            known = p is not None and p["inputs"] and not p["unknown"]
            recipe = recipes.get(str(process), {})
            required_slots = {slot["seq"] for slot in recipe.get("slots", []) if slot.get("required") is True}
            average_known = (p is not None and not p["average_unknown"] and r["status"] == "explained"
                             and ev["kind"] == "crafted" and len(recipe.get("outputs", ())) == 1
                             and crafted_outputs[process] == 1 and len(required_slots) == recipe.get("expected")
                             and required_slots <= p["slots"])
            new_lot(owner, variant, qty, r["time"], r["batch"], ev["kind"], p["copper"] / qty if known else None,
                    "derived-process" if known else "unknown",
                    average_unit=p["average_copper"] / qty if average_known else None)
        elif ev and ev["kind"] == "mail-received" and ev.get("transit") in transit:
            carried = transit.pop(ev["transit"])
            left = qty
            for lot, n, average_unit in carried:
                n = min(n, left)
                if n:
                    new_lot(owner, variant, n, lot["acquired"], r["batch"], lot["source"], lot["unit_cost"],
                            lot["quality"]["unit_cost"], origin=lot["origin"], average_unit=average_unit)
                    left -= n
            if left:
                new_lot(owner, variant, left, r["time"], r["batch"], "mail-received", None, "unknown")
        else:
            new_lot(owner, variant, qty, r["time"], r["batch"], cause, None, "unknown")

    open_stock = defaultdict(lambda: {"quantity": 0, "known_cost_copper": 0.0, "unknown_cost_quantity": 0})
    quality = defaultdict(int)
    for lot in lots:
        quality[lot["quality"]["unit_cost"]] += lot["quantity"]
        if lot["remaining"]:
            s = open_stock[f'{lot["owner"]}:{lot["variant"]}']
            s["quantity"] += lot["remaining"]
            if lot["unit_cost"] is None:
                s["unknown_cost_quantity"] += lot["remaining"]
            else:
                s["known_cost_copper"] += lot["unit_cost"] * lot["remaining"]
    average_stock = [dict(owner=owner, variant=variant, quantity=qty, average_unit_cost=unit)
                     for (owner, variant), (qty, unit) in averages.items()]
    return dict(rules=2, method="fifo-per-owner-and-variant", lots=lots, consumptions=consumptions,
                shortfalls=shortfalls, open_stock=dict(open_stock), average_stock=average_stock,
                cost_quality_units=dict(quality),
                open_transit=sorted(transit))
