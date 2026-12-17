"""Link measured item movements to passive receipts without changing any source balance."""
from collections import Counter, defaultdict
from inventory_history import item_string


def item_evidence(records, inventory, economy, groups):
    by_id = {r.seq:r for r in records}
    registry, keys = inventory["registry"], inventory["keys"]
    parts, reagents, results, notices = (defaultdict(list) for _ in range(4))
    claims, snapshots, recipes = [], [], {}
    prices = inventory["values"]
    paid = {a["evidence"]:(w["seq"],-a["amount"]) for w in economy["wallet"]
            for a in w["allocations"] if a["cause"] in {"vendor-purchase-request","vendor-buyback-request"}}
    def add(row, kind, v, qty, sign, *, item_id=None, context=None, refs=(), **extra):
        if not v and not item_id and not extra.get("anyAmmo") or row.time is None:
            return
        claims.append(dict(kind=kind,variant=v,itemID=item_id,quantity=qty,sign=sign,time=row.time,
                           session=row.session,actor=row.actor,source=row.seq,context=context,
                           evidence=list(dict.fromkeys([row.seq,*refs])),**extra))
    def variant(link):
        return keys.get(item_string(link))
    for r in records:
        f=r.f
        if r.kind=="economy.item@1":
            parts[f["parent"]].append(r)
        elif r.kind=="item.reagent@1":
            reagents[f["action"]].append(r)
        elif r.kind=="item.action@1" and (f["kind"],f["state"])==("craft","result"):
            results[f.get("basis")].append(r)
        elif r.kind=="economy.mail@1" and f["state"]=="operation-success":
            notices[f.get("basis")].append(r)
    incoming=defaultdict(list)
    for route in economy["internal_transfers"]:
        candidates=route["inbox_candidates"]
        for mail in candidates:
            incoming[mail].append((route["sent"],len(candidates)==1))
    for r in records:
        f,k=r.f,r.kind
        ctx=f.get("context")
        if k=="item.action@1":
            kind,state=f["kind"],f["state"]
            v=f.get("variant"); n=f.get("quantity")
            if kind=="craft" and state=="begin":
                rs=results.get(r.seq,[])
                recipes[r.seq]={"expected":f.get("requiredSlots"),"slots":[dict(q.f,seq=q.seq) for q in reagents[r.seq]],
                                "outputs":[o.seq for o in rs]}
                if not rs:
                    continue
                for slot in reagents[r.seq]:
                    for opt in set(slot.f["options"]):
                        add(rs[0],"craft-input",None,slot.f.get("quantity"),-1,item_id=opt,refs=[r.seq,slot.seq],
                            process=r.seq,recipeSlot=slot.seq)
            elif kind=="craft" and state=="result":
                begin=f.get("basis")
                add(r,"crafted",v,n,1,item_id=f.get("itemID"),refs=[begin] if begin else [],process=begin)
            elif kind=="loot" and state.startswith("message-"):
                add(r,"loot-message",v,n,1,context=ctx,via=state[8:])
            elif (kind,state) in {("quest","received"),("loot","cleared")}:
                add(r,kind,v,n,1,context=ctx,refs=[f["basis"]] if "basis" in f else [])
            elif (kind,state)==("use","cast-succeeded"):
                add(r,"consumed",v,1,-1,refs=[f["basis"]] if "basis" in f else [])
            elif (kind,state)==("ammo","auto-shot"):
                # Without a readable ammo slot the shot still proves one unit of some ammunition.
                add(r,"ammunition",v,1,-1,item_id=f.get("itemID"),anyAmmo=not v and not f.get("itemID"))
            elif kind=="destroy":
                add(r,"destroy-request",v,1,-1,item_id=f.get("itemID"),tentative=True)
        elif k=="economy.receipt@1":
            kind=f["kind"]; v=variant(f.get("item"))
            if kind.startswith("vendor-") and f.get("amount") is not None:
                prices.append(dict(seq=r.seq,time=r.time,variant=v,item=item_string(f.get("item")),
                                   kind=kind,copper=f["amount"],quantity=f.get("quantity"),bundle=f.get("stack")))
            if kind in {"vendor-purchase-request","vendor-buyback-request","vendor-buyback-added"}:
                wallet,cost=paid.get(r.seq,(None,None))
                add(r,kind,v,f.get("quantity"),-1 if kind=="vendor-buyback-added" else 1,context=ctx,
                    refs=[wallet] if wallet else [],copper=cost,tentative=kind.endswith("request") and wallet is None)
        elif k=="economy.auction@1":
            v=variant(f.get("link"))
            snapshots.append(dict(seq=r.seq,time=r.time,actor=r.actor,scope="auction",**f))
            for field in ("bid","buyout","unitPrice"):
                if field in f:
                    prices.append(dict(seq=r.seq,time=r.time,variant=v,item=item_string(f.get("link")),
                                       kind="auction-"+field,copper=f[field],quantity=f.get("quantity")))
            if f["state"]=="post-request":
                add(r,"auction-post-request",v,f.get("quantity"),-1,item_id=f.get("itemID"),context=ctx,tentative=True)
        elif k=="economy.mail@1":
            state=f["state"]
            if state in ("visible","slot-empty","draft","sent"):
                snapshots.append(dict(seq=r.seq,time=r.time,actor=r.actor,scope="mail",**f,
                                      items=[dict(p.f,seq=p.seq) for p in parts[r.seq]]))
            if state=="sent":
                req=by_id.get(f.get("basis"))
                draft=by_id.get(req.f.get("basis")) if req else None
                if draft and draft.f.get("itemsComplete") is True:
                    totals=Counter()
                    for p in parts[draft.seq]:
                        if p.f.get("quantity"):
                            totals[variant(p.f.get("link"))]+=p.f["quantity"]
                    for v,n in totals.items():
                        add(r,"mail-sent",v,n,-1,context=ctx,refs=[req.seq,draft.seq],transit=r.seq)
            elif state in ("take-item-request","take-all-request") and len(notices[r.seq])==1:
                mail=f.get("basis")
                if mail is None: continue
                matches=incoming[mail]
                route=matches[0][0] if len(matches)==1 and matches[0][1] else None
                totals=Counter()
                for p in parts[mail]:
                    if state=="take-all-request" or p.f["slot"]==f.get("attachment"):
                        if p.f.get("quantity"):
                            totals[variant(p.f.get("link"))]+=p.f["quantity"]
                for v,n in totals.items():
                    add(r,"mail-received",v,n,1,context=ctx,refs=[mail,notices[r.seq][0].seq],transit=route,
                        alternativeSends=[m[0] for m in matches])
        elif k=="economy.trade@1" and f["state"]=="completed":
            offer=f.get("offer")
            totals=Counter()
            for p in parts[offer]:
                side=p.f["side"]
                if side in ("offered","requested") and p.f.get("quantity"):
                    totals[side,variant(p.f.get("link"))]+=p.f["quantity"]
            for (side,v),n in totals.items():
                add(r,"trade-"+side,v,n,-1 if side=="offered" else 1,refs=[offer],context=ctx)
    # Index measured residual quantities by time, after slot-to-slot movements.
    windows=defaultdict(list)
    for key,group in groups.items():
        row,sign,v=group["row"],key[1],key[2]
        if row.time is not None and not group["gap"]:
            idents=[("variant",v),("id",registry[v]["itemID"])]
            history=registry[v]["details"]
            if history and history[-1].get("equip")=="INVTYPE_AMMO":
                idents.append(("ammo",))
            for ident in idents:
                windows[row.actor,row.session,sign,ident,row.time].append(key)
    matches=defaultdict(list)
    shots=[c for c in claims if c["kind"]=="ammunition"]
    for c in claims:
        if c["kind"]=="ammunition":
            continue
        ident=(("variant",c["variant"]) if c["variant"] else ("id",c["itemID"]) if c["itemID"] else ("ammo",))
        eligible=[key for t in range(c["time"]-3,c["time"]+4)
                  for key in windows.get((c["actor"],c["session"],c["sign"],ident,t),())
                  if groups[key]["quantity"]==c["quantity"] and
                  (not c["context"] or not groups[key]["row"].f.get("contexts") or
                   c["context"] in groups[key]["row"].f["contexts"])]
        c["matching_batches"]=[key[0] for key in eligible]
        for key in eligible:
            matches[key].append(c)
    # Ammunition is fungible and shots can be a second apart: pair each shot in time order
    # with the earliest free single-unit loss up to two seconds later. Modelled, not observed.
    taken=set()
    for c in sorted(shots,key=lambda c:(c["time"],c["source"])):
        ident=(("variant",c["variant"]) if c["variant"] else ("id",c["itemID"]) if c["itemID"] else ("ammo",))
        free=[key for t in range(c["time"],c["time"]+3)
              for key in windows.get((c["actor"],c["session"],-1,ident,t),())
              if key not in taken and groups[key]["quantity"]>=1]
        free.sort(key=lambda key:(groups[key]["row"].time,key[0]))
        c["matching_batches"]=[free[0][0]] if free else []
        c["method"]="ordered-ammo-model"
        if free:
            key=free[0]
            if groups[key]["quantity"]==1 or sum(1 for m in matches[key] if m["kind"]=="ammunition")+1>=groups[key]["quantity"]:
                taken.add(key)
            matches[key].append(c)
    # The disenchant cast identifies the operation, never its target on its own.
    # A unique loss and cleared loot in one short window permit a modelled conversion.
    casts=defaultdict(list)
    for r in records:
        if r.kind=="item.action@1" and r.f["kind"]=="disenchant" and r.f["state"]=="cast-succeeded" and r.time is not None:
            casts[r.actor,r.session,r.time].append(r)
    conversions=defaultdict(lambda: {"inputs":[],"outputs":[]})
    for key,g in groups.items():
        row=g["row"]
        if g["gap"] or row.time is None: continue
        near=[r for t in range(row.time-3,row.time+4) for r in casts.get((row.actor,row.session,t),())]
        if len(near)!=1: continue
        if key[1]<0 and g["quantity"]==1 and not matches[key]:
            conversions[near[0].seq]["inputs"].append(key)
        elif key[1]>0 and len(matches[key])==1 and matches[key][0]["kind"]=="loot" and len(matches[key][0]["matching_batches"])==1:
            conversions[near[0].seq]["outputs"].append(key)
    for ref,conv in conversions.items():
        if len(conv["inputs"])!=1 or not conv["outputs"]: continue
        c=by_id[ref]
        key=conv["inputs"][0]
        matches[key].append(dict(kind="disenchant-input",process=ref,source=ref,quantity=1,
                                 evidence=[ref],matching_batches=[key[0]]))
        for key in conv["outputs"]:
            claim=matches[key][0]
            claim.update(kind="disenchant-output",process=ref,evidence=claim["evidence"]+[ref])
    return matches,recipes,snapshots,claims


def item_history(records, economy):
    """Private projection of item stock, internal moves and the evidence for every residual change.

    Status per measured residual: explained (one claim for exactly this batch, or one ammunition shot per unit), partial, tentative
    (one request-only claim), ambiguous (several claims or a claim fitting several batches),
    reconciled (quantity across an observation gap) or unexplained. Nothing is invented.
    """
    from inventory_history import build_inventory, canonical, residual_groups
    records = canonical(records)
    inventory = build_inventory(records)
    groups, moves = residual_groups(inventory)
    matches, recipes, snapshots, claims = item_evidence(records, inventory, economy, groups)
    residuals, status = [], Counter()
    for key, g in sorted(groups.items(), key=lambda item: item[0]):
        found = matches.get(key, [])
        # A loot message confirms a loot-window receipt for the same gain; count it once.
        if any(c["kind"] == "loot" for c in found):
            found = [c for c in found if c["kind"] != "loot-message"] + [
                dict(c, kind="loot-message-confirmation") for c in found if c["kind"] == "loot-message"]
            primary = [c for c in found if c["kind"] != "loot-message-confirmation"]
        else:
            primary = found
        if g["gap"]:
            state = "reconciled"
        elif not primary:
            state = "unexplained"
        elif all(c["kind"] == "ammunition" for c in primary):
            state = "explained" if len(primary) == g["quantity"] else "partial"
        elif len(primary) > 1 or len(primary[0].get("matching_batches", [])) > 1:
            state = "ambiguous"
        elif primary[0].get("tentative"):
            state = "tentative"
        else:
            state = "explained"
        status[state] += 1
        row = g["row"]
        residuals.append(dict(batch=key[0], sign=key[1], variant=key[2], quantity=g["quantity"], time=row.time,
                              actor=row.actor, session=row.session, status=state, locations=g["locations"],
                              evidence=[dict(kind=c["kind"], source=c.get("source"), process=c.get("process"),
                                             refs=c.get("evidence", []), copper=c.get("copper"),
                                             transit=c.get("transit"), recipeSlot=c.get("recipeSlot"),
                                             tentative=bool(c.get("tentative")),
                                             method=c.get("method", "receipt"))
                                        for c in found]))
    result = dict(rules=1, variants=len(inventory["registry"]), holdings=inventory["holdings"],
                moves=moves, residuals=residuals, residual_status=dict(status),
                claims=len(claims), unmatched_claims=sum(1 for c in claims if not c.get("matching_batches")),
                recipes={str(k): v for k, v in recipes.items()}, snapshots=len(snapshots),
                prices=len(inventory["values"]), coverage=len(inventory["coverage"]),
                integrity_errors=inventory["integrity_errors"],
                uncommitted_samples=inventory["uncommitted_samples"])
    from stock_lots import build_lots
    result["lots"] = build_lots(result)
    return result
