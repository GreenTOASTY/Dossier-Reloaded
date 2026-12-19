local _,ns=...
-- P6.3 Storage guard. The client loads each SavedVariables file as one Lua 5.1 chunk; every distinct
-- string and number in it takes one constant slot, at most 262143 (measurement V1, 11.12.2026). Beyond
-- that the client rejects the whole file ("constant table overflow"), the add-on starts empty and the
-- next save overwrites the history. This module counts the distinct values of OmniViewDB in small steps,
-- estimates the growth in between and pauses recording before the limit: from 90 % on only the compact
-- profile keeps recording, from 97 % on only technically necessary types, from 99 % on nothing at all
-- (R3-21: a session that is never reloaded must not fill the last slots with necessary rows). Nothing
-- is ever deleted; a /reload or logout writes the file, the Companion's archive and offload bring it
-- down again and recording resumes by itself.
local G={LIMIT=262143,STEP=2500,PAUSE=0.02,PER_EVENT=2,FIRST=30,EVERY=900,TICK=60,RESCAN=0.03}
G.STAGES={{id="ok",share=0},{id="notice",share=0.6},{id="warning",share=0.75},{id="protect",share=0.9},
    {id="emergency",share=0.97},{id="pause",share=0.99}}
G.GUARD={protect=1,emergency=0,pause=-1}
-- R3-21: from this share on a fresh count follows already after a small estimated growth
G.CLOSE=0.9
G.CLOSE_RESCAN=0.005
ns.StorageGuard=G
local J=ns.ReloadedJournal

local running
local function now() return type(time)=="function" and time() or 0 end
local function size() return J.store and J.store.size or 0 end

local function saved()
    if type(OmniViewDB)~="table" then return nil end
    local s=ns.Forecast and ns.Forecast.settings()
    return s
end

-- Last count: {count, at, size}; kept in OmniViewDB.storage.unique so the storage page shows it at once.
function G.last()
    local s=saved()
    local u=s and s.unique
    if type(u)=="table" and tonumber(u.count) then return u end
    return nil
end

-- Distinct strings and numbers of OmniViewDB, walked in steps of STEP entries. Array parts are written
-- without keys by the client, so their indices take no slot; every other key does.
function G.scan(done)
    if running or type(OmniViewDB)~="table" then return false end
    running=true
    local seen,n,stack,visited={},0,{},{}
    local function add(v)
        local t=type(v)
        if (t=="string" or t=="number") and not seen[v] then seen[v]=true; n=n+1 end
    end
    local function push(t)
        if visited[t] then return end
        visited[t]=true
        local keys={}
        for k in pairs(t) do keys[#keys+1]=k end
        stack[#stack+1]={t=t,keys=keys,i=0,len=#t}
    end
    add("OmniViewDB")
    push(OmniViewDB)
    local startSize=size()
    local function step()
        local budget=G.STEP
        while budget>0 and #stack>0 do
            local top=stack[#stack]
            top.i=top.i+1
            local k=top.keys[top.i]
            if k==nil then
                stack[#stack]=nil
            else
                budget=budget-1
                if not (type(k)=="number" and k>=1 and k<=top.len and k==math.floor(k)) then add(k) end
                local v=top.t[k]
                if type(v)=="table" then push(v) else add(v) end
            end
        end
        if #stack>0 then
            if C_Timer and C_Timer.After then C_Timer.After(G.PAUSE,step) else return step() end
            return
        end
        running=nil
        local s=saved()
        if s then s.unique={count=n,at=now(),size=startSize} end
        G.evaluate()
        if done then done(n) end
    end
    step()
    return true
end
G.running=function() return running~=nil end

-- Count now: last scan plus the events written since (PER_EVENT each, measured 1.75 on 11.12.2026).
function G.estimate()
    local u=G.last()
    if not u then return nil end
    local grown=math.max(size()-(tonumber(u.size) or 0),0)
    return u.count+grown*G.PER_EVENT,u
end

function G.stageOf(share)
    local current=G.STAGES[1]
    for _,st in ipairs(G.STAGES) do if share>=st.share then current=st end end
    return current.id
end

-- {count, share, stage, scanned, at, slotShare, sizeShare} or nil before the first count.
-- R4-04/R4-159: share = the share of the client's load limit (distinct values). The size share is the same
-- limit expressed through the file's values per byte and is kept for the forecast.
function G.status()
    local count,u=G.estimate()
    if not count then return nil end
    local F=ns.Forecast
    local slot=count/G.LIMIT
    local size=F and F.sizeShare and F.sizeShare() or 0
    -- R4-159: the load limit alone counts; the size is shown as a note
    local share=slot
    local trimming=F and F.trim and F.trim()=="oldest" and not F.companion()
    return {count=count,share=share,stage=G.stageOf(trimming and slot or share),scanned=u.count,at=u.at,limit=G.LIMIT,
        slotShare=slot,sizeShare=size}
end

local function chat(text)
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage)=="function" then
        pcall(DEFAULT_CHAT_FRAME.AddMessage,DEFAULT_CHAT_FRAME,"|cffff8800OmniView:|r "..text)
    end
end
local function de()
    if ns.Locale and ns.Locale.lang then return ns.Locale.lang()=="de" end
    return type(GetLocale)=="function" and GetLocale()=="deDE"
end
G.MESSAGES={
    warning={"Die Speicherdatei ist zu %d %% gefüllt. Bitte bald den Companion ausführen (Archivieren und Entlasten).",
        "The save file is %d %% full. Please run the Companion soon (archive and relieve)."},
    protect={"Die Speicherdatei ist zu %d %% gefüllt. Zum Schutz zeichnet OmniView nur noch das Wichtigste auf (Beute, Gold, Quests, Kills), bis der Companion entlastet hat.",
        "The save file is %d %% full. To protect it OmniView records only the basics (loot, gold, quests, kills) until the Companion has relieved it."},
    emergency={"Die Speicherdatei ist zu %d %% gefüllt. OmniView zeichnet nur noch technisch Notwendiges auf. Bitte jetzt den Companion ausführen.",
        "The save file is %d %% full. OmniView records only what is technically necessary. Please run the Companion now."},
    pause={"Die Speicherdatei ist zu %d %% gefüllt. OmniView hat die Aufzeichnung angehalten, damit das Spiel die Datei weiter laden kann. Bitte /reload oder ausloggen und den Companion ausführen, oder auf der Speicherseite älteste Daten löschen; danach zeichnet OmniView von selbst weiter auf.",
        "The save file is %d %% full. OmniView has paused recording so the game can still load the file. Please /reload or log out and run the Companion, or delete the oldest data on the storage page; recording then resumes by itself."},
    lost={"Das Kontojournal wurde neu angelegt, dieser Charakter kannte ein anderes. Das Spiel hat die Speicherdatei vermutlich nicht laden können. Vor dem nächsten Ausloggen WTF\\Account\\<Konto>\\SavedVariables\\OmniView.lua sichern oder den Companion ausführen.",
        "The account journal was created anew, this character knew another one. The game probably could not load the save file. Before logging out back up WTF\\Account\\<account>\\SavedVariables\\OmniView.lua or run the Companion."},
}
function G.message(id,share)
    local m=G.MESSAGES[id]
    if not m then return nil end
    return string.format(de() and m[1] or m[2],math.floor((share or 0)*100))
end

local shown
-- Applies the stage: guard level for ns.Recording, one chat line per stage increase in a session.
function G.evaluate()
    local st=G.status()
    if not st then return nil end
    if ns.Forecast and ns.Forecast.sample then ns.Forecast.sample(st.share,now()) end
    local R=ns.Recording
    local level=G.GUARD[st.stage]
    if R and R.setGuard then R.setGuard(level,st.stage) end
    if ns.Diag and G.loggedStage~=st.stage then
        G.loggedStage=st.stage
        ns.Diag.log(st.stage=="ok" and "info" or "warn","guard","stage %s, %.1f%% of the load limit",st.stage,st.share*100)
    end
    -- R4-04: the moment of the pause for the storage page ("paused since ...")
    local s=saved()
    if s then
        if st.stage=="pause" then s.pausedAt=s.pausedAt or now() else s.pausedAt=nil end
    end
    G.trimIfDue(st)
    local rank={ok=0,notice=1,warning=2,protect=3,emergency=4,pause=5}
    if rank[st.stage]>=2 and (not shown or rank[st.stage]>rank[shown]) then
        shown=st.stage
        chat(G.message(st.stage,st.share))
    end
    -- a strongly grown estimate is confirmed by a fresh count
    local margin=st.share>=G.CLOSE and math.min(G.RESCAN,G.CLOSE_RESCAN) or G.RESCAN
    if not running and st.count-st.scanned>G.LIMIT*margin then G.scan() end
    return st
end

-- R4-04: mode "oldest" without Companion keeps the occupied space around the chosen threshold by
-- removing the oldest segments (never in combat).
function G.trimIfDue(st)
    local F,O=ns.Forecast,ns.JournalOffload
    if not (F and O and O.trim and st) or F.companion() then return nil end
    local mode,at=F.trim()
    if mode~="oldest" or st.slotShare<at then return nil end
    if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil end
    local perByte=F.valuesPerByte()
    local plan=O.trimPlan(F.bytesForShare(st.slotShare-(at-F.TRIM_MARGIN)))
    if not plan then return nil end
    local removed=O.trim(plan.through,"auto")
    -- R4-159: the count is only refreshed by a scan; until then take off the removed share, so the next
    -- check does not remove again what is already gone
    local u=G.last()
    if removed and u then
        u.count=math.max(0,math.floor(u.count-plan.bytes*perByte))
        G.scan()
    end
    return removed
end

-- The character file remembers the account journal's stream (Runtime:Start). A different stream in
-- a fresh account journal means the account file was not loaded.
function G.checkLost(previous)
    if previous and J.store and previous~=J.store.data.stream and size()<5000 then
        G.lostStream=previous
        chat(G.message("lost"))
        return true
    end
    return false
end

local ticker
local function tick()
    if J.loggingOut then return end
    -- R4-04: full segments are packed during play too, not only after login (one value each)
    if ns.JournalPacking and ns.JournalPacking.schedule then pcall(ns.JournalPacking.schedule) end
    G.evaluate()
end
if ns.Economy and ns.Economy.on then
    ns.Economy.on("OMNIVIEW_SESSION_STARTED",function()
        G.checkLost(J.previousStream)
        G.evaluate()
        if C_Timer and C_Timer.After then
            C_Timer.After(G.FIRST,function() G.scan() end)
            if not ticker and C_Timer.NewTicker then
                ticker=C_Timer.NewTicker(G.TICK,tick)
                C_Timer.NewTicker(G.EVERY,function() if not J.loggingOut then G.scan() end end)
            end
        end
    end)
end
