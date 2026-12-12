local _,ns=...
-- Nexus M2 - Data provider. Turns journal rows into semantic sources the query engine reads:
-- kills, money, experience, zones, movement and active time. The journal stays the only truth;
-- the indexes here live in memory only and are rebuilt from it (lazily, a batch per frame).
-- Coverage: every answer says how far back the data reaches and whether older rows were archived
-- out of the game file ("archived") or the type is not recorded ("off"). Missing data is never 0.
local P={BATCH=400,IDLE=300,DEDUPE=60}
ns.NexusProvider=P

local function num(v) if type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end end

-- Source definitions. fields: name -> {type, unit}. types lists the journal kinds a source reads,
-- for coverage (recording state) only.
P.sources={
    kills={types={"combat.kill@1"},label={"Kills","Kills"},unit="count",
        fields={npc={"int"},name={"text"},map={"int"},x={"number"},y={"number"},killer={"text"},signal={"text"},credit={"text"},actor={"int"}}},
    money={types={"economy.delta@1"},label={"Goldänderungen","Money changes"},unit="count",
        fields={amount={"int","copper"},income={"int","copper"},expense={"int","copper"},trigger={"text"},cause={"text"},actor={"int"},session={"int"}}},
    xp={types={"player.xp@1"},label={"Erfahrung","Experience"},unit="count",
        fields={amount={"int","xp"},level={"int"},actor={"int"}}},
    zones={types={"world.zone@1"},label={"Gebietswechsel","Zone changes"},unit="count",
        fields={map={"int"},zone={"text"},subzone={"text"},instance={"text"},actor={"int"}}},
    movement={types={"movement.block@1","movement.block@2"},label={"Bewegung","Movement"},unit="count",
        fields={map={"int"},samples={"int"},actor={"int"}}},
    pvp_week={types={"pvp.week@1"},label={"PvP-Wochenstände","Weekly PvP snapshots"},unit="count",
        fields={thisHonor={"int"},thisHK={"int"},lastHonor={"int"},lastHK={"int"},lastDK={"int"},lastStanding={"int"},
            rank={"int"},progress={"int"},actor={"int"}}},
    pvp_queue={types={"pvp.queue@1"},label={"Schlachtfeld-Warteschlange","Battleground queue"},unit="count",
        fields={status={"text"},name={"text"},slot={"int"},waited={"int","seconds"},estimate={"int","seconds"},
            expires={"int","seconds"},actor={"int"}}},
    pvp_match={types={"pvp.match@1"},label={"Schlachtfeldergebnisse","Battleground results"},unit="count",
        fields={name={"text"},map={"int"},winner={"int"},seconds={"int","seconds"},honor={"int"},
            killingBlows={"int"},honorableKills={"int"},deaths={"int"},damage={"int"},healing={"int"},actor={"int"}}},
    -- ANFORDERUNGSKATALOG A39: duel course and the client's own result line (local only)
    duels={types={"duel.state@1","game.notice@2"},label={"Duelle","Duels"},unit="count",
        fields={stage={"text"},opponent={"text"},result={"text"},actor={"int"}}},
    -- A17.01/A19.02: one record per nameplate sighting of another player, with the last seen details (local only)
    players={types={"combat.presence@1","combat.player@1"},label={"Spielerbegegnungen","Player encounters"},unit="count",
        fields={name={"text"},guid={"text"},faction={"text"},class={"int"},level={"int"},guild={"text"},map={"int"},actor={"int"}}},
    -- A07.01: own deaths, ghost and revival with place; A21.01: group members joining (local only)
    life={types={"player.life@1"},label={"Tode und Wiederbelebungen","Deaths and revivals"},unit="count",
        fields={state={"text"},map={"int"},actor={"int"}}},
    groupmates={types={"group.member@1"},label={"Gruppenmitglieder","Group members"},unit="count",
        fields={name={"text"},class={"int"},level={"int"},role={"text"},actor={"int"}}},
    -- A40 pet state, A29.01 own auras, K005/A16/A30 equipment history (one record per slot and snapshot)
    pets={types={"pet.state@1"},label={"Begleiter","Pet"},unit="count",
        fields={trigger={"text"},name={"text"},family={"text"},level={"int"},happiness={"int"},actor={"int"}}},
    auras={types={"player.aura@1"},label={"Eigene Auren","Own auras"},unit="count",
        fields={state={"text"},spell={"int"},harmful={"text"},duration={"int","seconds"},actor={"int"}}},
    gear={types={"character.equipment@1"},label={"Ausrüstung","Equipment"},unit="count",
        fields={slot={"int"},item={"int"},actor={"int"}}},
    -- A04: fishing loot windows with the map of the loot position of the same window
    fishing={types={"item.lootkind@1","item.lootposition@1"},label={"Angeln","Fishing"},unit="count",
        fields={map={"int"},actor={"int"}}},
    -- A10: own crafting from the client's "you create" line
    crafts={types={"craft.seen@1","craft.seen@2"},label={"Hergestellt","Crafted"},unit="count",fields={item={"text"},actor={"int"}}},
    -- A18.02: battleground objective states shown on screen (enhanced.60 pvp.objective@1)
    pvp_objective={types={"pvp.objective@1"},label={"Schlachtfeldziele","Battleground objectives"},unit="count",
        fields={text={"text"},value={"int"},max={"int"},left={"int"},right={"int"},map={"int"},actor={"int"}}},
    activity={types={},label={"Aktive Spielzeit","Active play time"},unit="seconds",fields={}},
}

local function fresh()
    local s={upto=0,first=nil,last=nil,version=0,records={},seen={},npcNames={},sessions={},spans={},
        xp={},own={},players={},lootAt={},interactions={},windows={},claims={},pending={},offers={},mails={},evidence={},signals={},building=false,ready=false}
    for id in pairs(P.sources) do s.records[id]={} end
    return s
end
P.state=fresh()

local function store()
    local J=ns.ReloadedJournal
    return J and J.store
end

-- M11: rows 1..base left the game file; Dossier_History (Nexus/History.lua) may still hold them. The
-- readers get a view whose Get answers those rows from the history and every other row from the store.
local function rows(st)
    local H=ns.NexusHistory
    local covered=st.base>0 and H and H.through(st.data.stream) or 0
    if covered<=0 then return st,0 end
    local view=setmetatable({},{__index=st})
    function view:Get(seq)
        if type(seq)=="number" and seq<=st.base and seq<=covered then
            local row=H.Get(seq)
            if row then return row end
        end
        return st:Get(seq)
    end
    return view,math.min(covered,st.base)
end
P.rows=rows

-- evidence: the session recorded loot money messages; signals: loot windows and kills per session
local function evidence(session)
    if session then P.state.evidence[session]=true end
end
local function signal(session,at)
    if not session then return end
    local list=P.state.signals[session]
    if not list then list={}; P.state.signals[session]=list end
    list[#list+1]=at
end

local function push(id,rec)
    rec.actor=P.state.actor
    local list=P.state.records[id]
    list[#list+1]=rec
end

-- Active time: consecutive journal rows of a session no further apart than IDLE seconds form one
-- span. Longer silences (AFK, loading, closed game) do not count.
local function activity(at,session)
    local s=P.state
    local spans=s.spans
    local last=spans[#spans]
    local actor=s.actor
    if last and last.session==session and last.actor==actor and at>=last.stop and at-last.stop<=P.IDLE then
        last.stop=at
    elseif not last or at>last.stop or last.session~=session or last.actor~=actor then
        spans[#spans+1]={start=at,stop=at,session=session,actor=actor}
    end
end

local function unitName(st,ref)
    if type(ref)~="number" or not st then return nil end
    local ok,row=pcall(st.Get,st,ref)
    if ok and row and row.fields then return row.fields.name end
end

local readers={}
-- Ü1.65: a kill counts only with the player's part in it. PARTY_KILL credit (player, pet, own
-- flags, group) or loot rights on the dead unit (UnitIsTapDenied false). A death nearby without
-- that (unit-died near a city, a tapped creature) is not the player's kill.
local function credit(f)
    local k=f.killer
    -- same order as tools/kill_history.py: someone else's tap wins over a killing blow
    if f.tapDenied==true then return "foreign" end
    if k=="player" or k=="pet" or k=="mine" then return "own" end
    if k=="group" then return "group" end
    if f.tapDenied==false then return "tapped" end
    if k=="other" then return "foreign" end
    return "unknown"
end
P.credit=credit
readers["combat.kill@1"]=function(seq,f,at,st,session)
    local s=P.state
    local c=credit(f)
    local guid=f.guid
    if guid then
        -- several signals for the same unit within DEDUPE seconds are one death; it counts once
        -- as soon as one of them shows the player's part
        local prev=s.seen[guid]
        if prev and at-prev.at<=P.DEDUPE and (prev.counted or c=="foreign" or c=="unknown") then return end
        s.seen[guid]={at=prev and at-prev.at<=P.DEDUPE and prev.at or at,counted=c~="foreign" and c~="unknown"}
    end
    if c=="foreign" or c=="unknown" then return end
    signal(session,at)
    local name=f.name
    if f.npc then
        name=name or s.npcNames[f.npc]
        if not name then
            name=unitName(st,f.unit)
            if name then s.npcNames[f.npc]=name end
        end
    end
    push("kills",{t=at,seq=seq,npc=f.npc,name=name,map=f.map,x=num(f.x),y=num(f.y),killer=f.killer,signal=f.signal,credit=c})
end
-- Cause of a money change (rule of the owner, 11.12.2026: no gain may stay unknown). Evidence in
-- this order, as in tools/history_views.py:
--  1. the interaction open while the client reported the change (contexts of the delta row),
--  2. a receipt with the same signed amount within CLAIM seconds before or after (loot money message,
--     quest reward, repair, flight, trainer, buyback, vendor purchase, trade, mail money, auction),
--  3. an interaction window closed at most GRACE seconds before (loot money arriving after the window).
-- What is still open waits CLAIM seconds for a later receipt. Sessions recorded before Dossier wrote the
-- client's loot money messages (no such receipt in the whole session) are closed when the next session
-- starts: a gain within MODEL seconds of a loot window or kill becomes "loot-model" (inferred from the
-- pattern, labelled as such), any other change "early" (no evidence was recorded). Only a change in a
-- session with full evidence and without any match stays "unknown".
P.CAUSES={"merchant","auction","mail","trade","trainer","taxi","quest","loot"}
P.CLAIM,P.GRACE,P.MODEL=5,3,10
local CAUSE_RANK={}
for i,c in ipairs(P.CAUSES) do CAUSE_RANK[c]=i end
local RECEIPTS={["loot-money-message"]={1,"loot"},["loot-money-share"]={1,"loot"},["quest-reward"]={1,"quest"},
    ["repair-request"]={-1,"merchant"},["taxi-request"]={-1,"taxi"},["trainer-request"]={-1,"trainer"},
    ["vendor-buyback-added"]={1,"merchant"},["vendor-buyback-request"]={-1,"merchant"}}

local function trim(list,keep) while #list>keep do table.remove(list,1) end end

-- A receipt or completed transfer claims a money change of exactly this signed amount.
local function claim(at,amount,cause,session)
    local s=P.state
    if type(amount)~="number" or amount==0 then return end
    for _,rec in ipairs(s.pending) do
        if rec.cause=="unknown" and rec.session==session and rec.amount==amount and math.abs(rec.t-at)<=P.CLAIM then
            rec.cause=cause
            s.version=s.version+1
            return
        end
    end
    local list=s.claims
    list[#list+1]={t=at,amount=amount,cause=cause,session=session}
    trim(list,64)
end

readers["economy.interaction@1"]=function(seq,f,at,_,session)
    local s=P.state
    if f.state=="open" and f.kind=="loot" then signal(session,at) end
    if f.state=="open" and type(f.kind)=="string" then
        s.interactions[seq]={kind=f.kind,open=at,session=session}
    elseif f.state=="close" and f.parent and s.interactions[f.parent] then
        local w=s.interactions[f.parent]
        w.close=at
        s.windows[#s.windows+1]=w
        trim(s.windows,16)
        -- changes reported shortly before the window closed but after it opened
        for _,rec in ipairs(s.pending) do
            if rec.session==w.session and (w.kind~="loot" or rec.amount>0) and rec.cause=="unknown" and rec.t>=w.open-1 and rec.t<=at then rec.cause=w.kind; s.version=s.version+1 end
        end
    end
end
readers["economy.receipt@1"]=function(seq,f,at,_,session)
    if f.kind=="loot-money-message" or f.kind=="loot-money-share" then evidence(session) end
    local spec=RECEIPTS[f.kind]
    if spec and type(f.amount)=="number" then
        claim(at,spec[1]*f.amount,spec[2],session)
    elseif f.kind=="vendor-purchase-request" and type(f.amount)=="number" then
        claim(at,-f.amount*(tonumber(f.quantity) or 1),"merchant",session)
    end
end
readers["economy.trade@1"]=function(seq,f,at,_,session)
    local s=P.state
    if type(f.incoming)=="number" or type(f.outgoing)=="number" then
        s.offers[seq]=(tonumber(f.incoming) or 0)-(tonumber(f.outgoing) or 0)
    end
    if f.state=="completed" and f.offer and s.offers[f.offer] then claim(at,s.offers[f.offer],"trade",session) end
end
readers["economy.mail@1"]=function(seq,f,at,_,session)
    local s=P.state
    if type(f.amount)=="number" and f.amount>0 then s.mails[seq]=f.amount end
    if (f.state=="take-money-request" or f.state=="take-all-request") and f.basis and s.mails[f.basis] then
        claim(at,s.mails[f.basis],"mail",session)
    elseif f.state=="draft" and type(f.amount)=="number" and type(f.postage)=="number" and f.postage>=f.amount then
        P.state.mailDraft={seq=seq,context=f.context,session=session,total=f.postage}
    elseif f.state=="send-request" then
        local draft=P.state.mailDraft
        P.state.mailRequest=draft and draft.seq==f.basis and draft.context==f.context and draft.session==session
            and {seq=seq,context=f.context,session=session,total=draft.total} or nil
    elseif f.state=="sent" then
        local req=P.state.mailRequest
        if req and req.seq==f.basis and req.context==f.context and req.session==session then
            claim(at,-req.total,"mail",session)
        end
        P.state.mailRequest=nil
    end
end
readers["economy.auction@1"]=function(seq,f,at,_,session)
    local amount=(f.state=="post-request" and f.depositQuote) or (f.state=="bid-request" and f.bid)
        or (f.state=="commodity-quote" and f.buyout)
    if type(amount)=="number" then claim(at,-amount,"auction",session) end
end
readers["economy.delta@1"]=function(seq,f,at,_,session)
    local s=P.state
    local d=num(f.delta)
    if not d then return end
    local cause,best
    if type(f.contexts)=="table" then
        for _,ref in ipairs(f.contexts) do
            local w=s.interactions[ref]
            local kind=w and w.kind
            local rank=kind and (CAUSE_RANK[kind] or #P.CAUSES+1)
            -- a loot window cannot explain a loss (repair while looting is the merchant)
            if rank and not (kind=="loot" and d<0) and (not best or rank<best) then cause,best=kind,rank end
        end
    end
    if not cause then
        for i,c in ipairs(s.claims) do
            if c.session==session and c.amount==d and math.abs(c.t-at)<=P.CLAIM then cause=c.cause; table.remove(s.claims,i); break end
        end
    end
    if not cause then
        for i=#s.windows,1,-1 do
            local w=s.windows[i]
            if w.session==session and w.close and at>=w.close and at-w.close<=P.GRACE and not (w.kind=="loot" and d<0) then cause=w.kind; break end
        end
    end
    local rec={t=at,seq=seq,amount=d,income=d>0 and d or 0,expense=d<0 and -d or 0,trigger=f.trigger,
        cause=cause or "unknown",session=session}
    push("money",rec)
    if not cause then
        local pending=s.pending
        pending[#pending+1]=rec
        while pending[1] and at-pending[1].t>P.CLAIM do table.remove(pending,1) end
    end
end
-- A new session closes the previous one (see above: loot-model and early).
local function closeSession(previous)
    local s=P.state
    if not previous or s.evidence[previous] then return end
    local signals=s.signals[previous] or {}
    for _,rec in ipairs(s.records.money) do
        if rec.session==previous and rec.cause=="unknown" then
            local near=false
            if rec.amount>0 then
                for _,at in ipairs(signals) do if math.abs(at-rec.t)<=P.MODEL then near=true; break end end
            end
            rec.cause=near and "loot-model" or "early"
            s.version=s.version+1
        end
    end
    s.signals[previous]=nil
end
readers["pvp.week@1"]=function(seq,f,at)
    push("pvp_week",{t=at,seq=seq,thisHonor=f.thisHonor,thisHK=f.thisHK,lastHonor=f.lastHonor,
        lastHK=f.lastHK,lastDK=f.lastDK,lastStanding=f.lastStanding,rank=f.rank,progress=f.progress})
end
readers["pvp.queue@1"]=function(seq,f,at)
    push("pvp_queue",{t=at,seq=seq,status=f.status,name=f.map,slot=f.slot,waited=f.waited,
        estimate=f.estimate,expires=f.expires})
end
readers["pvp.match@1"]=function(seq,f,at)
    local rec={t=at,seq=seq,name=f.instance,map=f.map,winner=f.winner,seconds=f.seconds}
    if f.own and f.own>=1 then
        for _,field in ipairs({"honor","killingBlows","honorableKills","deaths","damage","healing"}) do
            local scores=f[field]
            if type(scores)=="table" then rec[field]=scores[f.own] end
        end
    end
    push("pvp_match",rec)
end
readers["identity.actor@1"]=function(seq,f)
    if type(f.name)=="string" then P.state.own[seq]=f.name end
end
readers["combat.player@1"]=function(seq,f)
    if type(f.guid)~="string" then return end
    local known=P.state.players[f.guid] or {}
    for _,k in ipairs({"name","faction","class","level","guild"}) do if f[k]~=nil then known[k]=f[k] end end
    P.state.players[f.guid]=known
end
readers["combat.presence@1"]=function(seq,f,at)
    if f.stage~="appeared" or type(f.guid)~="string" then return end
    local known=P.state.players[f.guid] or {}
    push("players",{t=at,seq=seq,guid=f.guid,name=known.name,faction=known.faction,class=known.class,
        level=known.level,guild=known.guild,map=f.map})
end
readers["player.life@1"]=function(seq,f,at)
    push("life",{t=at,seq=seq,state=f.state,map=f.map})
end
readers["group.member@1"]=function(seq,f,at)
    if f.state~="joined" then return end
    push("groupmates",{t=at,seq=seq,name=f.name,class=f.class,level=f.level,role=f.role})
end
readers["pet.state@1"]=function(seq,f,at)
    if not f.present then return end
    push("pets",{t=at,seq=seq,trigger=f.trigger,name=f.name,family=f.family,level=f.level,happiness=f.happiness})
end
readers["player.aura@1"]=function(seq,f,at)
    push("auras",{t=at,seq=seq,state=f.state,spell=f.spell,harmful=f.harmful and "harmful" or "helpful",duration=f.duration})
end
readers["character.equipment@1"]=function(seq,f,at)
    local slots,links=f.slots,f.links
    if type(slots)~="table" or type(links)~="table" then return end
    for i,slot in ipairs(slots) do
        local id=type(links[i])=="string" and tonumber(links[i]:match("item:(%d+)"))
        if id then push("gear",{t=at,seq=seq,slot=slot,item=id}) end
    end
end
readers["item.lootposition@1"]=function(seq,f)
    if f.context then P.state.lootAt[f.context]=f.map end
end
readers["item.lootkind@1"]=function(seq,f,at)
    if f.fishing~=true then return end
    push("fishing",{t=at,seq=seq,map=f.context and P.state.lootAt[f.context] or nil})
end
readers["craft.seen@1"]=function(seq,f,at)
    if f.self~=true or type(f.item)~="string" then return end
    push("crafts",{t=at,seq=seq,item=f.item})
end
readers["craft.seen@2"]=readers["craft.seen@1"]
readers["pvp.objective@1"]=function(seq,f,at)
    push("pvp_objective",{t=at,seq=seq,text=f.text,value=f.value,max=f.max,left=f.left,right=f.right,map=f.map})
end
readers["duel.state@1"]=function(seq,f,at)
    push("duels",{t=at,seq=seq,stage=f.stage,opponent=f.opponent})
end
-- DUEL_WINNER, DUEL_WINNER_KNOCKOUT, DUEL_WINNER_RETREAT: values = winner, loser
local DUEL_FORMATS={DUEL_WINNER="win",DUEL_WINNER_KNOCKOUT="knockout",DUEL_WINNER_RETREAT="retreat"}
readers["game.notice@2"]=function(seq,f,at)
    local how=DUEL_FORMATS[f.format]
    local v=f.values
    if not how or type(v)~="table" then return end
    local me=P.state.own[P.state.actor]
    local result,opponent="unknown",nil
    if me and v[1]==me then result,opponent="won",v[2]
    elseif me and v[2]==me then result,opponent=how=="retreat" and "fled" or "lost",v[1] end
    if result=="unknown" then return end -- someone else's duel nearby
    push("duels",{t=at,seq=seq,stage="result",opponent=opponent,result=result})
end
readers["player.xp@1"]=function(seq,f,at)
    local s=P.state
    local level,xp,max=num(f.level),num(f.xp),num(f.max)
    -- per character: snapshots of two characters must not be compared
    local who=s.actor or 0
    local prev=s.xp[who]
    if level and xp then s.xp[who]={level=level,xp=xp,max=max} end
    if not (prev and level and xp) then return end
    local gain
    if level==prev.level then
        if xp>prev.xp then gain=xp-prev.xp end
    elseif level==prev.level+1 and prev.max then
        gain=math.max(prev.max-prev.xp,0)+xp
    end
    if gain and gain>0 then push("xp",{t=at,seq=seq,amount=gain,level=level}) end
end
readers["world.zone@1"]=function(seq,f,at)
    push("zones",{t=at,seq=seq,map=f.map,zone=f.zone,subzone=f.subzone,instance=f.instanceType})
end
local function block(seq,f,at,_,session)
    push("movement",{t=at,seq=seq,map=f.map,samples=f.samples or 0,session=session})
end
readers["movement.block@1"]=block
readers["movement.block@2"]=block
readers["session.started@1"]=function(seq,f,at)
    local list=P.state.sessions
    if list[#list] then closeSession(list[#list].seq) end
    list[#list+1]={seq=seq,start=at}
end

local function index(seq,kind,fields,at,session,st,actor)
    local s=P.state
    s.actor=actor
    if seq<=s.upto then return end
    s.upto=seq
    if type(at)~="number" then return end
    if not s.first or at<s.first then s.first=at end
    if not s.last or at>s.last then s.last=at end
    if session and kind~="session.ended@1" then activity(at,session) end
    local reader=readers[kind]
    if reader then reader(seq,fields or {},at,st,session) end
    s.version=s.version+1
end

-- Live rows from Runtime:Emit. Ignored until the first build ran (it then catches up).
function P.add(seq,kind,fields,at,session,actor)
    local s=P.state
    if not s.ready or seq~=s.upto+1 then return end
    index(seq,kind,fields,at,session,store(),actor)
end

-- Build or continue the index. Lazy: the first query or the Nexus window starts it.
-- With C_Timer a batch per frame, else synchronously (tests, logout).
function P.ensure()
    local s=P.state
    local st=store()
    if not st then return false end
    if s.stream~=st.data.stream then P.state=fresh(); s=P.state; s.stream=st.data.stream end
    if s.ready and s.upto>=st.size then return true end
    if s.building then return false end
    s.building=true
    local started=type(debugprofilestop)=="function" and debugprofilestop() or nil
    local src,covered=rows(st)
    s.view=src
    if s.upto<st.base and s.upto>=covered then s.upto=st.base end
    s.archived=st.base>covered or nil
    local timer=C_Timer and C_Timer.After
    local function step()
        local cur=store()
        if cur~=st or P.state~=s then return end
        local stop=math.min(st.size,s.upto+P.BATCH)
        for seq=s.upto+1,stop do
            -- after the history the indexing continues behind the base
            if seq>covered and seq<=st.base then s.upto=st.base; break end
            local row=src:Get(seq)
            if row then index(seq,row.type,row.fields,row.observedAt,row.session,src,row.actor) else s.upto=seq end
        end
        if s.upto<st.size then
            if timer then timer(0,step) else step() end
        else
            s.building=false; s.ready=true
            if covered>0 and ns.NexusHistory then ns.NexusHistory.forget() end
            if started then P.buildMs=math.floor(debugprofilestop()-started) end
            if ns.Diag then ns.Diag.info("provider","index ready upto=%d kills=%d money=%d ms=%s",s.upto,
                #s.records.kills,#s.records.money,tostring(P.buildMs)) end
        end
    end
    step()
    return s.ready
end

function P.reset() P.state=fresh() end

-- Coverage of a source for [from,to]: status ok | partial | archived | off | empty | indexing
function P.coverage(id,from,to)
    local s=P.state
    local src=P.sources[id]
    if not src then return {status="unknown"} end
    local out={first=s.first,last=s.last}
    if not s.ready then out.status="indexing"; return out end
    local off=#src.types>0
    local R=ns.Recording
    for _,kind in ipairs(src.types) do
        if not R or R.enabled(kind) then off=false end
    end
    local archived=s.archived
    out.recordingOff=off or nil
    if s.first and from and from<s.first and archived then
        out.historyMissing=true
        out.status=(to and to<s.first) and "archived" or "partial"
    elseif #s.records[id]==0 and id~="activity" then
        out.status=off and "off" or "empty"
    else
        out.status=off and "partial" or "ok"
    end
    out.archived=archived or nil
    return out
end

function P.records(id) return P.state.records[id] end

-- Active seconds inside [from,to] (both epoch seconds, inclusive), optionally of one character.
function P.activeSeconds(from,to,actor)
    local total=0
    for _,sp in ipairs(P.state.spans) do
        local a,b=math.max(sp.start,from or sp.start),math.min(sp.stop,to or sp.stop)
        if b>a and (actor==nil or sp.actor==actor) then total=total+(b-a) end
    end
    return total
end

function P.sessionStart()
    local list=P.state.sessions
    local last=list[#list]
    return last and last.start
end

-- Movement samples of one block row as map points {t,x,y} (map coordinates 0..1), decoded on demand.
function P.points(rec,out)
    out=out or {}
    local st=P.state.view or store()
    local row=st and st:Get(rec.seq)
    local data=row and row.fields and row.fields.data
    if type(data)~="string" then return out end
    local base={}
    local ms,rows,gap=0,{},false
    for line in data:gmatch("[^;]+") do
        local col,i=line..",",0
        local vals={}
        for v in col:gmatch("([^,]*),") do
            i=i+1
            vals[i]=v
        end
        ms=ms+(tonumber(vals[1]) or 0)
        local x,y=tonumber(vals[2]),tonumber(vals[3])
        if x then base[1]=(base[1] or 0)+x end
        if y then base[2]=(base[2] or 0)+y end
        if x and y and base[1] and base[2] then
            rows[#rows+1]={ms=ms,x=base[1]/1e6,y=base[2]/1e6,gap=gap}
            gap=false
        else
            gap=true
        end
    end
    local f=row.fields
    local anchor=type(f.anchor)=="number" and st:Get(f.anchor)
    local epoch=anchor and anchor.type=="time.anchor@1" and anchor.fields and anchor.fields.epoch
    local starts=type(epoch)=="number" and type(f.start)=="number" and epoch+f.start/1000
    for _,r in ipairs(rows) do
        out[#out+1]={t=starts and starts+r.ms/1000 or rec.t-(ms-r.ms)/1000,x=r.x,y=r.y,map=rec.map,gap=r.gap}
    end
    return out
end
