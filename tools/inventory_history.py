"""Replay the committed slot samples of a private OmniView stream, in journal order."""
from collections import defaultdict
from dataclasses import dataclass, replace
import re


def item_string(link):
    match = re.search(r"\|H(item:[^|]+)\|h", link or "") or re.fullmatch(r"(item:[^\s|]+)", link or "")
    return match[1] if match else None


def canonical(records):
    """One number per item variant.

    After an archive run the add-on no longer holds the earlier registry rows and registers a known
    item again. Later rows with the same item string are the same variant: they are dropped here and
    every reference points to the first one. Invalid rows stay, so the replay still reports them.
    """
    first, alias, last, chains, out = {}, {}, {}, set(), []
    for r in records:
        f, kind = r.f, r.kind
        if not kind.startswith("item."):
            out.append(r)
            continue
        if kind == "item.variant@1":
            key = item_string(f.get("link"))
            if key and key == f.get("string"):
                if key in first:
                    alias[r.seq] = first[key]
                    continue
                first[key] = r.seq
        ref = f.get("variant")
        if kind == "item.detail@1":
            owner = alias.get(ref, ref)
            changed = dict(f, variant=owner)
            if ref in alias and ref not in chains and "previous" not in f and owner in last:
                changed["previous"] = last[owner]
            chains.add(ref)
            last[owner] = r.seq
            if changed != f:
                r = replace(r, f=changed)
        elif ref in alias:
            r = replace(r, f=dict(f, variant=alias[ref]))
        elif kind == "item.sample@1" and any(v in alias for v in f["variants"]):
            r = replace(r, f=dict(f, variants=[alias.get(v, v) for v in f["variants"]]))
        out.append(r)
    return out


@dataclass
class Leg:
    location: tuple
    variant: int
    qty: int
    guid: str
    gap: bool
    previous: int | None
    stack: bool


def build_inventory(records):
    by_id = {r.seq: r for r in records}
    registry, keys, details = {}, {}, {}
    samples, committed, latest, stale = {}, set(), {}, set()
    plans, revisions, issues, coverage, values = [], [], [], [], []
    def expect(ok, error):
        if not ok:
            raise ValueError(error)
    def parent(row, ref, kinds, same=True):
        other = by_id.get(ref)
        expect(other and other.seq < row.seq and other.kind in kinds, "invalid reference")
        if same:
            expect(other.actor == row.actor and other.session == row.session, "cross-session evidence")
        return other
    for row in records:
        f, kind = row.f, row.kind
        if not kind.startswith("item."):
            continue
        try:
            session = by_id.get(row.session)
            expect(session and session.seq < row.seq and session.kind == "session.started@1" and
                   session.actor == row.actor and row.actor > 0, "missing session")
            if kind == "item.variant@1":
                key = item_string(f["link"])
                expect(key == f["string"] and key not in keys and
                       int(key.split(":")[1]) == f["itemID"] > 0, "invalid or duplicate variant")
                registry[row.seq] = {**f, "seq": row.seq, "details": []}
                keys[key] = row.seq
            elif kind == "item.detail@1":
                ref = f["variant"]
                expect(ref in registry and f.get("previous") == details.get(ref), "metadata chain")
                details[ref] = row.seq
                registry[ref]["details"].append(dict(f, seq=row.seq, time=row.time))
                if "sell" in f:
                    values.append(dict(seq=row.seq, time=row.time, variant=ref, kind="vendor-sell-unit", copper=f["sell"]))
            elif kind == "item.coverage@1":
                scope, container = f["scope"], f.get("container")
                for key in latest:
                    owner, loc, bag = key
                    if owner in (0, row.actor) and (scope in (loc, "world") or scope == "bank" and loc.endswith("-bank")):
                        if container is None or container == bag:
                            stale.add(key)
                coverage.append(dict(f, seq=row.seq, time=row.time, actor=row.actor))
            elif kind == "item.reagent@1":
                p = parent(row, f["action"], {"item.action@1"})
                expect((p.f["kind"], p.f["state"]) == ("craft", "begin"), "invalid recipe source")
            elif kind == "item.action@1":
                if "basis" in f:
                    parent(row, f["basis"], {"item.action@1", "item.sample@1"})
                if "context" in f:
                    parent(row, f["context"], {"economy.interaction@1"})
            if kind in ("item.action@1", "item.ammo@1") and "variant" in f:
                expect(f["variant"] in registry, "unknown variant")
            if kind == "item.sample@1":
                samples[row.seq] = row
            if kind != "item.batch@1":
                continue
            refs = f["samples"]
            expect(bool(refs) and len(refs) == len(set(refs)), "duplicate or empty batch")
            for ctx in f.get("contexts", []):
                parent(row, ctx, {"economy.interaction@1"})
            if "action" in f:
                parent(row, f["action"], {"item.action@1"})
            staged, changes, ins, outs = {}, [], [], []
            for seq in refs:
                sample = parent(row, seq, {"item.sample@1"})
                expect(seq not in committed, "reused sample")
                s = sample.f
                scope, bag, size = s["scope"], s["container"], s["size"]
                expect(scope in {"carried","equipment","bag-equipment","personal-bank","account-bank"} and
                       0 <= size <= 128 and s["mode"] in ("changes","full"), "invalid container")
                key = (0 if scope == "account-bank" else row.actor, scope, bag)
                expect(key not in staged, "two samples for one location")
                old = latest.get(key)
                previous = s.get("previous")
                if previous is not None or s["mode"] == "changes":
                    expect(old and old[0] == previous and old[1] == sample.session and key not in stale, "broken slot chain")
                if s["mode"] == "changes":
                    expect(old[2] == size, "changed size without full sample")
                before = old[3] if old else {}
                after = {} if s["mode"] == "full" else dict(before)
                slots = s["slots"]
                expect(len(slots) == len(set(slots)) and all(len(s[n]) == len(slots) for n in
                       ("variants","counts","guids","bound")), "slot arrays")
                for slot,v,q,g,b in zip(slots,s["variants"],s["counts"],s["guids"],s["bound"]):
                    expect(1 <= slot <= size and b in (-1,0,1) and isinstance(g,str), "invalid slot")
                    if v == 0:
                        expect(q == 0 and not g and s["mode"] == "changes", "invalid removal")
                        after.pop(slot, None)
                    else:
                        expect(v in registry and v < seq and q > 0, "invalid holding")
                        # An equipped bag is one item. Forever reports the contents of an
                        # equipped ammo pouch as its count; the raw value stays in the journal.
                        after[slot] = (v,1 if scope == "bag-equipment" else q,g,b)
                gap = previous is None
                def stackable(value):
                    history = registry[value[0]]["details"]
                    return value[1] > 1 or bool(history and history[-1].get("stack", 1) > 1)
                for slot in sorted(set(before) | set(after)):
                    a, b = before.get(slot), after.get(slot)
                    if a == b:
                        continue
                    loc = (*key, slot)
                    changes.append([list(loc),a,b])
                    shared = 0
                    if a and b and a[0] == b[0] and (not a[2] or not b[2] or a[2] == b[2]):
                        shared = min(a[1],b[1])
                    if a and a[1] > shared:
                        outs.append(Leg(loc,a[0],a[1]-shared,a[2],gap,old[0],stackable(a)))
                    if b and b[1] > shared:
                        ins.append(Leg(loc,b[0],b[1]-shared,b[2],gap,old[0] if old else None,stackable(b)))
                staged[key] = (seq, sample.session, size, after)
            latest.update(staged)
            stale.difference_update(staged)
            committed.update(refs)
            revisions.append(dict(batch=row.seq,time=row.time,actor=row.actor,samples=refs,changes=changes))
            plans.append((row, outs, ins))
        except (ValueError, KeyError, TypeError, IndexError) as err:
            issues.append([row.seq, str(err)])
    holdings = [dict(owner=k[0],scope=k[1],container=k[2],sample=v[0],session=v[1],size=v[2],
                     last_observed=True,coverage_gap=k in stale,slots=sorted(v[3].items())) for k,v in latest.items()]
    return dict(registry=registry,keys=keys,values=values,plans=plans,holdings=holdings,revisions=revisions,
                integrity_errors=issues,coverage=coverage,uncommitted_samples=sorted(set(samples)-committed))


def residual_groups(inventory):
    """Pair slot movements once per batch and sum what is left per batch, direction and variant.

    The remaining quantities are measured stock changes whose cause must come from
    other evidence. Quantities crossing a coverage gap are reconciliations, not flows.
    """
    groups, moves = {}, []
    for row, outs, ins in inventory["plans"]:
        for src, dest, n, method in pair_moves(outs, ins):
            moves.append(dict(batch=row.seq, time=row.time, actor=row.actor, variant=src.variant,
                              quantity=n, method=method, source=list(src.location), target=list(dest.location)))
        for sign, legs in ((-1, outs), (1, ins)):
            for leg in legs:
                if leg.qty:
                    g = groups.setdefault((row.seq, sign, leg.variant),
                                          {"row": row, "quantity": 0, "gap": False, "locations": []})
                    g["quantity"] += leg.qty
                    g["gap"] = g["gap"] or leg.gap
                    g["locations"].append(list(leg.location))
    return groups, moves


def pair_moves(outs, ins):
    """Match within an atomic batch. Model same-variant flow only inside continuous coverage."""
    pairs = []
    for identity in (True, False):
        sources = defaultdict(list)
        for out in outs:
            if out.qty and (out.guid if identity else not out.gap):
                sources[out.guid if identity else out.variant].append(out)
        for dest in ins:
            if not dest.qty or (not dest.guid if identity else dest.gap):
                continue
            for src in sources[dest.guid if identity else dest.variant]:
                if not src.qty or not dest.qty:
                    continue
                if not identity and src.guid and dest.guid and src.guid != dest.guid and not (src.stack or dest.stack):
                    continue
                n = min(src.qty,dest.qty)
                method = "observed-stack-guid" if identity and (src.stack or dest.stack) else "observed-guid"
                pairs.append((src,dest,n,method if identity else "fifo-model"))
                dest.qty -= n
                src.qty -= n
    return pairs
