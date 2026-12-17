local _,ns=...
-- P6.5 AI export in the game: the journal as compact text for language models (format OMNIVIEW-AI/1).
-- Export filter and profiles are separate from the recording filter. The text is built in small
-- steps across frames, so the game never stalls. Optional pseudonymization (off by default) replaces
-- names of players and guilds and player GUIDs by stable labels; own free texts are left out then.
-- Data that the Companion has archived is not in the game any more; the header says so.
local X={FORMAT="OMNIVIEW-AI/1",VERSION=1,BATCH=250,FRAME_MS=6}
ns.AIBrief=X
local K=ns.Catalog

-- Settings ------------------------------------------------------------------------------------------
X.PROFILES={"compact","detailed","complete","custom"}
X.PROFILE_LEVEL={compact=1,detailed=2,complete=3}
X.RANGES={"session","today","7","30","90","all","custom"}
-- Size targets. Tokens are an estimate (about 2.4 characters per token, numbers are dense). The copy
-- limit is preliminary until the measurement V2 (OmniViewLab) confirms it.
-- Conservative UTF-8 byte budgets leave room for the player's question.
X.TARGETS={
    {id="chat",bytes=20000},
    {id="short",bytes=8000},
    {id="copy"},
}
X.CHARS_PER_TOKEN=2.4
-- Measurement V3 (11.12.2026): copying worked up to 5 MB, 10 MB froze the client; the edit box shows
-- only about the first 160 KB, Ctrl+C still copies everything.
X.COPY_LIMIT=4000000
X.RATIO=0.55 -- export bytes per stored byte (real copy 11.12.2026: 6.46 MB / 11.66 MB), refined after every export

function X.settings()
    OmniViewDB=OmniViewDB or {}
    local s=OmniViewDB.aiBrief
    if type(s)~="table" or s.version~=X.VERSION then
        s={version=X.VERSION,profile="compact",custom={},range="7",pseudonymize=false,target="chat"}
        OmniViewDB.aiBrief=s
    end
    -- Upgrade earlier provider presets without resetting profiles, dates or privacy settings.
    if s.target=="chatgpt_short" then s.target="short"
    elseif s.target~="chat" and s.target~="short" and s.target~="copy" then s.target="chat" end
    if type(s.custom)~="table" then s.custom={} end
    return s
end

-- R4-148 e (owner 17.12.2026: "alles, was das Spiel kopieren kann" ended with "0 Byte von 2,9 MB"): what the
-- game's text box takes varies with the memory of the session. When it refuses a text, OmniView keeps a lower
-- limit and makes the export again; it never goes below MIN_COPY.
X.MIN_COPY=100000
function X.learnCopyLimit(offered,held)
    local s=X.settings()
    local base=(type(held)=="number" and held>0) and held or math.floor((tonumber(offered) or X.COPY_LIMIT)*0.6)
    local limit=math.max(X.MIN_COPY,math.floor(base*0.9))
    if limit>=(tonumber(offered) or 0) then return nil end
    s.copyLimit=math.min(limit,X.copyLimit())
    if ns.Diag then ns.Diag.info("copy","limit learned offered=%s held=%s limit=%d",tostring(offered),tostring(held),s.copyLimit) end
    return s.copyLimit
end
function X.copyLimit()
    local s=X.settings()
    return tonumber(s.copyLimit) or X.COPY_LIMIT
end
function X.ratio()
    local s=X.settings()
    local r=tonumber(s.ratio)
    if r and r>0.05 and r<5 then return r end
    return X.RATIO
end

-- Is the type part of the export with the current profile?
function X.included(kind)
    local s=X.settings()
    local t=K.types[kind]
    if not t then return false end
    if s.profile=="custom" then return s.custom[kind]==true end
    return t.level<=(X.PROFILE_LEVEL[s.profile] or 1)
end
local function includeFn()
    return function(key) return X.included(K.kind(key) or key) end
end

-- Recover the period the player chose before optimizing for one specific selection.
local function clearFit(s)
    local fit=s.fit
    if not fit then return end
    local base=fit.base
    if type(base)=="table" and type(base.range)=="string" then
        s.range,s.from,s.to=base.range,base.from,base.to
    end
    s.fit=nil
end

-- Back to the period the player chose, after an export that shortened it by itself.
function X.restorePeriod() clearFit(X.settings()) end

-- Choosing a profile; changing single types turns the current selection into "custom".
function X.setProfile(id)
    local s=X.settings()
    if (X.PROFILE_LEVEL[id] or id=="custom") and id~=s.profile then
        clearFit(s)
        s.profile=id
    end
end
function X.setPseudonymize(on)
    local s=X.settings()
    on=on==true
    if (s.pseudonymize==true)~=on then clearFit(s); s.pseudonymize=on end
end
function X.set(kinds,on)
    local s=X.settings()
    if s.profile~="custom" then
        local custom={}
        for kind in pairs(K.types) do if X.included(kind) then custom[kind]=true end end
        s.custom=custom
        s.profile="custom"
    end
    for _,kind in ipairs(kinds) do
        if K.types[kind] and X.included(kind)~=(on==true) then
            clearFit(s)
            s.custom[kind]=on and true or nil
        end
    end
end
function X.categoryState(category)
    local on,total=0,0
    for _,kind in ipairs(ns.Recording.typesOf(category)) do
        total=total+1
        if X.included(kind) then on=on+1 end
    end
    if total==0 or on==0 then return "off" end
    return on==total and "on" or "some"
end

-- Period as "YYYY-MM-DD" days, inclusive; nil = open.
local function day(at) return ns.JournalStats.day(at) end
-- R1-06: the running session as export period, exact to the second: time and sequence number of
-- its session.started row. nil without a running session.
function X.sessionStart()
    local J=ns.ReloadedJournal
    local seq=J and J.active
    local row=type(seq)=="number" and J.store and J.store:Get(seq)
    if row and type(row.observedAt)=="number" then return row.observedAt,seq end
end
function X.period(now)
    local s=X.settings()
    now=now or time()
    if s.range=="custom" then return s.from,s.to end
    if s.range=="session" then
        local start=X.sessionStart()
        return day(start or now),day(now)
    end
    if s.range=="all" then return nil,nil end
    if s.range=="today" then return day(now),day(now) end
    local n=tonumber(s.range) or 7
    return day(now-(n-1)*86400),day(now)
end
function X.setRange(id,from,to)
    local s=X.settings()
    s.range=id
    s.fit=nil
    if id=="custom" then s.from,s.to=from,to end
end

local function selection()
    local s=X.settings()
    local types={}
    for kind in pairs(K.types) do if X.included(kind) then types[#types+1]=kind end end
    table.sort(types)
    return table.concat(types,",").."|"..s.profile.."|"..tostring(s.pseudonymize).."|"..(ns.Locale and ns.Locale.lang() or "de")
end

local function targetBudget(id)
    for _,target in ipairs(X.TARGETS) do
        if target.id==id then
            return target.bytes
        end
    end
end

function X.fit()
    local s=X.settings()
    local fit=s.fit
    local budget=fit and targetBudget(s.target)
    if fit and fit.signature and (fit.signature~=selection() or (budget and fit.limit and fit.limit>budget)) then
        clearFit(s)
    end
    return s.fit
end

-- Estimate of the export for the current settings: rows, bytes, tokens (all approximate).
function X.estimate(now)
    local fit=X.fit()
    local from,to=X.period(now)
    if fit then
        return {rows=fit.rows,bytes=fit.bytes,tokens=math.floor(fit.bytes/X.CHARS_PER_TOKEN+0.5),from=from,to=to}
    end
    local rows,stored
    if X.settings().range=="session" then
        local _,session=X.sessionStart()
        if session then rows,stored=ns.JournalStats.sessionTotal(session,includeFn()) end
    end
    if not rows then rows,stored=ns.JournalStats.total(includeFn(),from,to) end
    local bytes=math.floor(stored*X.ratio()+0.5)+1500
    return {rows=rows,stored=stored,bytes=bytes,tokens=math.floor(bytes/X.CHARS_PER_TOKEN+0.5),from=from,to=to}
end
function X.targetBytes(id)
    local copyLimit=X.copyLimit()
    return math.min(targetBudget(id) or copyLimit,copyLimit)
end
-- QA-135: one event of 52 KB (a list of client answers) left no room for anything else. With a size target no
-- single event takes more than a tenth of it; nil = everything is taken.
function X.lineLimit()
    local s=X.settings()
    if s.target=="copy" then return nil end
    return math.floor(X.targetBytes(s.target)*0.1)
end
-- Why export is not possible now (nil = possible).
function X.blocked(now)
    local J=ns.ReloadedJournal
    if not (J and J.store) then return "journal" end
    if X.running or X.fitting then return "running" end
    local e=X.estimate(now)
    local fit=X.fit()
    if e.rows==0 and not (fit and fit.empty) then return "empty" end
    if e.bytes>X.copyLimit() then return "too-large" end
    return nil
end

-- Pseudonymization -----------------------------------------------------------------------------------
-- Fields holding names of other players, per type (same list as tools/session_export.py).
X.NAME_FIELDS={["combat.player@1"]={"name"},["combat.killer@1"]={"name"},["group.member@1"]={"name"},
    ["combat.meter@1"]={"names"},["guild.member@1"]={"name"},["friend.member@1"]={"name"},
    ["loot.message@1"]={"player"},["craft.seen@1"]={"player"},["who.result@1"]={"names"},
    ["inspect.gear@1"]={"name"},["ignore.list@1"]={"names"},["auction.seen@1"]={"sellers"},
    ["loot.rollresult@1"]={"winner","players"},["group.listing@1"]={"leaders"},
    ["loot.rollresult@2"]={"winner","players"},["loot.message@2"]={"player"},["craft.seen@2"]={"player"},["craft.seen@3"]={"player"},
    ["group.readycheck@1"]={"name"},["duel.state@1"]={"opponent"},
    ["economy.mail@1"]={"sender","recipient"},["economy.trade@1"]={"partner"},
    ["identity.observed@1"]={"name"},["pvp.match@1"]={"names"},
    -- R4-49 (0.2.16)
    ["chat.message@1"]={"sender","target"},["social.request@1"]={"name"},["mail.pending@1"]={"senders"},
    ["guild.event@1"]={"player","target"},["hardcore.death@1"]={"name"}}
X.DROP_FIELDS={["character.macros@1"]={bodies=true},["friend.member@1"]={note=true},["event.raw@1"]={args=true},["event.block@1"]={dict=true},["state.block@1"]={dict=true},["state.raw@1"]={values=true}}
X.NOTICE_NAMES={RANDOM_ROLL_RESULT={1},DUEL_WINNER={1,2},DUEL_WINNER_RETREAT={1,2},DUEL_WINNER_KNOCKOUT={1,2},
    ERR_JOINED_GROUP_S={1},ERR_LEFT_GROUP_S={1},ERR_ALREADY_IN_GROUP_S={1},ERR_INVITE_PLAYER_S={1},
    ERR_DECLINE_GROUP_S={1},ERR_NEW_LEADER_S={1},ERR_INVITED_TO_GROUP_SS={1,2},ERR_RAID_MEMBER_ADDED_S={1},
    ERR_RAID_MEMBER_REMOVED_S={1},ERR_INITIATE_TRADE_S={1},ERR_PLAYER_DIED_S={1},ERR_FRIEND_ADDED_S={1},
    ERR_FRIEND_REMOVED_S={1},ERR_FRIEND_ONLINE_SS={1,2},ERR_FRIEND_OFFLINE_S={1},ERR_IGNORE_ADDED_S={1},
    ERR_IGNORE_REMOVED_S={1},ERR_DUEL_REQUESTED_S={1},ERR_TRADE_REQUEST_S={1},READY_CHECK_MESSAGE={1},
    -- finding 11.12.2026 (export enhanced.46): names of strangers in these lines stayed readable
    ERR_INVITED_ALREADY_IN_GROUP_SS={1,2},OPEN_LOCK_OTHER={1},SPELLDISMISSPETOTHER={1,2},
    FEEDPET_LOG_THIRDPERSON={1,2},ERR_PLAYER_BUSY_S={1},ERR_SUGGEST_INVITE_PLAYER_S={1},
    ERR_CHAT_PLAYER_NOT_FOUND_S={1},DRUNK_MESSAGE_OTHER1={1},DRUNK_MESSAGE_OTHER2={1},
    DRUNK_MESSAGE_OTHER3={1},DRUNK_MESSAGE_OTHER4={1}}
-- Targets of own casts are players, creatures or objects: known players become their label, known
-- creatures stay, anything else becomes "Ziel-N". They never feed the free-text replacement, which
-- turned creature names inside NPC lines into "Spieler-N" (finding 11.12.2026).
X.TARGET_FIELDS={["player.casttarget@1"]="target"}
-- Words of the game world that are never replaced inside texts, even if a unit carried that name.
X.WORLD_WORDS={Horde=1,Allianz=1,Alliance=1}
-- Fields that describe the game world; an exact coincidence with a player name stays there.
X.STRUCTURAL={race=1,races=1,realm=1,realms=1,faction=1,class=1,classes=1,zone=1,zones=1,subzone=1,instanceName=1,
    creatureType=1,family=1,spell_name=1,extra_name=1,item=1,items=1,atlas=1,format=1,channel=1,kind=1,
    state=1,event=1,type=1,src_role=1,dst_role=1,miss=1}
X.GUILD_FIELDS={guild=1,guilds=1}
-- Game content written by the game: only own names are replaced there (finding 11.12.2026: quest titles
-- became "Spieler-N" because a player's name equalled a common word).
X.CONTENT_TEXT={title=1,questTitles=1,text=1,objective=1,objectives=1,itemName=1}
-- In rows about other players the second name part of UnitName is personal on Forever (51 different
-- values for 53 group members, 11.12.2026): replaced like a name.
X.PERSON_REALM={realm=1,realms=1}

-- QA-014: replacement names in the language of the text they stand in. "Player-" is taken by GUIDs.
X.LABELS={de={own="Charakter-",player="Spieler-",guid="Spieler-GUID-",guild="Gilde-",target="Ziel-"},
    en={own="Character-",player="Person-",guid="Person-GUID-",guild="Guild-",target="Target-"}}
local function newPseudonyms(lang)
    local word=X.LABELS[lang=="de" and "de" or "en"]
    local p={names={},guilds={},guids={},realms={},npcs={},targets={},
        count={player=0,own=0,guild=0,guid=0,realm=0,target=0}}
    function p.own(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            p.count.own=p.count.own+1
            p.names[name]=word.own..p.count.own
        end
    end
    function p.player(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            -- "Name-Realm", "Name Surname" (Forever) and "Name" are the same person
            local base=name:match("^([^%-%s]+)[%-%s]")
            if base and p.names[base] then p.names[name]=p.names[base]; return end
            p.count.player=p.count.player+1
            p.names[name]=word.player..p.count.player
            if base and not p.names[base] then p.names[base]=p.names[name] end
        end
    end
    function p.guild(name)
        if type(name)=="string" and name~="" and not p.guilds[name] then
            p.count.guild=p.count.guild+1
            p.guilds[name]=word.guild..p.count.guild
        end
    end
    local function guid(g)
        if not p.guids[g] then p.count.guid=p.count.guid+1; p.guids[g]=word.guid..p.count.guid end
        return p.guids[g]
    end
    local function wordChar(c) return c~="" and (c:find("[%w_]")~=nil or c:byte()>=128) end
    function p.alias(name,label)
        if type(name)=="string" and name~="" and not p.names[name] then p.names[name]=label end
    end
    function p.target(value)
        if p.names[value] then return p.names[value] end
        if p.npcs[value] then return value end
        if not p.targets[value] then p.count.target=p.count.target+1; p.targets[value]=word.target..p.count.target end
        return p.targets[value]
    end
    function p.realm(value)
        if not p.realms[value] then p.count.realm=p.count.realm+1; p.realms[value]="Realm-"..p.count.realm end
        return p.realms[value]
    end
    -- whole names inside a text, longest first; ownOnly limits it to own character names
    local function replaceNames(value,ownOnly)
        local word="[%w_\128-\255]+"
        if not p.first then
            local first,other={},{}
            for name,label in pairs(p.names) do
                if #name>=3 and not X.WORLD_WORDS[name] and not (p.npcs[name] and label:find(word.player,1,true)==1) then
                    local token=name:match("^"..word)
                    local bucket
                    if token then
                        first[token]=first[token] or {}
                        bucket=first[token]
                    else
                        bucket=other
                    end
                    bucket[#bucket+1]=name
                end
            end
            for _,bucket in pairs(first) do table.sort(bucket,function(a,b) return #a>#b end) end
            table.sort(other,function(a,b) return #a>#b end)
            p.first,p.other=first,other
        end
        local parts,pos,scan={},1,1
        while scan<=#value do
            local a,b=value:find(word,scan)
            if not a then break end
            local bucket=p.first[value:sub(a,b)]
            scan=b+1
            if bucket then
                for _,name in ipairs(bucket) do
                    local last=a+#name-1
                    local label=p.names[name]
                    if (not ownOnly or label:find("^Charakter%-")) and value:sub(a,last)==name
                        and not wordChar(value:sub(last+1,last+1)) then
                        parts[#parts+1]=value:sub(pos,a-1)
                        parts[#parts+1]=label
                        scan,pos=last+1,last+1
                        break
                    end
                end
            end
        end
        if #parts>0 then parts[#parts+1]=value:sub(pos); value=table.concat(parts) end
        -- Older observations may contain an unusual initial punctuation character.
        for _,name in ipairs(p.other) do
            local label=p.names[name]
            if not ownOnly or label:find("^Charakter%-") then
                local at=1
                while true do
                    local a,b=value:find(name,at,true)
                    if not a then break end
                    if not wordChar(value:sub(a-1,a-1)) and not wordChar(value:sub(b+1,b+1)) then
                        value=value:sub(1,a-1)..label..value:sub(b+1)
                        at=a+#label
                    else at=b+1 end
                end
            end
        end
        return value
    end
    function p.text(value,ownOnly)
        value=value:gsub("Player%-%d+%-%x+",guid)
        if not value:find("|Hitem:",1,true) then return replaceNames(value,ownOnly) end
        local parts,pos={},1
        while true do
            local a,b,display=value:find("|Hitem:%d+[^|]*|h(%[[^|%]]*%])|h",pos)
            if not a then break end
            local label=b-#display-1
            parts[#parts+1]=replaceNames(value:sub(pos,label-1),ownOnly)
            parts[#parts+1]=display.."|h"
            pos=b+1
        end
        parts[#parts+1]=replaceNames(value:sub(pos),ownOnly)
        return table.concat(parts)
    end
    function p.value(field,value,kind)
        if type(value)=="table" then
            local out={}
            for i=1,#value do out[i]=p.value(field,value[i],kind) end
            return out
        end
        if type(value)~="string" or value=="" then return value end
        if kind and X.TARGET_FIELDS[kind]==field then return p.target(value) end
        if kind and X.NAME_FIELDS[kind] and X.PERSON_REALM[field] then return p.realm(value) end
        if X.GUILD_FIELDS[field] and p.guilds[value] then return p.guilds[value] end
        if X.CONTENT_TEXT[field] then return p.text(value,true) end
        if not X.STRUCTURAL[field] and p.names[value] then return p.names[value] end
        if X.STRUCTURAL[field] then return (value:gsub("Player%-%d+%-%x+",guid)) end
        return p.text(value)
    end
    return p
end

local function collect(p,row)
    local f=row.fields
    if row.type=="identity.actor@1" then p.own(f.name); return end
    for _,field in ipairs(X.NAME_FIELDS[row.type] or {}) do
        local v=f[field]
        if type(v)=="table" then for i=1,#v do p.player(v[i]) end else p.player(v) end
    end
    -- Forever shows "Name Surname" in client lines; the surname arrives as `realm`
    if X.NAME_FIELDS[row.type] and type(f.name)=="string" and type(f.realm)=="string" and f.realm~="" then
        p.alias(f.name.." "..f.realm,p.names[f.name])
    end
    if row.type=="combat.kill@1" and type(f.name)=="string" then p.npcs[f.name]=true end
    if (row.type=="game.notice@2" or row.type=="game.notice@1") and type(f.channel)=="string"
        and f.channel:find("^monster") and type(f.sender)=="string" then p.npcs[f.sender]=true end
    if row.type=="game.notice@2" and type(f.values)=="table" then
        for _,i in ipairs(X.NOTICE_NAMES[f.format] or {}) do p.player(f.values[i]) end
    end
    for field in pairs(X.GUILD_FIELDS) do
        local v=f[field]
        if type(v)=="table" then for i=1,#v do p.guild(v[i]) end elseif v then p.guild(v) end
    end
end

-- Text encoding ---------------------------------------------------------------------------------------
-- WoW markup is reduced: colors removed, links as [Name]<item:123> (type and first ID only).
-- QA-133: what is left of it, and control characters from raw messages of other add-ons, would reach the edit box
-- and the clipboard: the separator of raw values and a lone "|" become "¦", the rest is dropped.
local function markup(s)
    s=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[%w_]+:",""):gsub("|r","")
    s=s:gsub("|H(%a+):(%-?%d*)[^|]*|h(.-)|h",function(kind,id,text)
        if id~="" then return text.."<"..kind..":"..id..">" end
        return text
    end)
    s=s:gsub("|T[^|]*|t",""):gsub("|A[^|]*|a","")
    if s:find("[|%z\1-\8\11\12\14-\31\127]") then s=s:gsub("[|\31]","¦"):gsub("[%z\1-\8\11\12\14-\31\127]","") end
    return s
end
-- A Lua string can contain bytes from the client that are not valid UTF-8.
-- Repair only the copy sent to the clipboard. The recorded event stays byte-for-byte intact.
local function continuation(v) return v and v>=128 and v<=191 end
local function utf8Text(s)
    local parts,last,pos={},1,1
    while true do
        local first=s:find("[\128-\255]",pos)
        if not first then break end
        local lead,b,c,d=s:byte(first,first+3)
        local n
        if lead>=194 and lead<=223 and continuation(b) then n=2
        elseif lead>=224 and lead<=239 and continuation(b) and continuation(c)
            and (lead~=224 or b>=160) and (lead~=237 or b<=159) then n=3
        elseif lead>=240 and lead<=244 and continuation(b) and continuation(c) and continuation(d)
            and (lead~=240 or b>=144) and (lead~=244 or b<=143) then n=4 end
        if n then
            pos=first+n
        else
            parts[#parts+1]=s:sub(last,first-1)
            parts[#parts+1]="�"
            pos,last=first+1,first+1
        end
    end
    if last==1 then return s end
    parts[#parts+1]=s:sub(last)
    return table.concat(parts)
end

local function escape(s,inList)
    s=utf8Text(s):gsub("\\","\\\\"):gsub("\t","\\t"):gsub("\r",""):gsub("\n","\\n")
    if inList then s=s:gsub(",","\\,"):gsub("%]","\\]") end
    if s:sub(1,1)=="$" or s:sub(1,1)=="[" then s="\\"..s end
    return s
end
local function number(v)
    if v==math.floor(v) and v>-1e15 and v<1e15 then return string.format("%d",v) end
    local s=string.format("%.6g",v)
    if tonumber(s)~=v then s=string.format("%.17g",v) end
    return s
end

local function newWriter()
    local w={parts={},bytes=0,dict={},dictCount=0,seen={}}
    function w.add(s) w.parts[#w.parts+1]=s; w.bytes=w.bytes+#s end
    -- Repeated longer strings are defined once ($n=text) and referenced afterwards ($n).
    function w.str(s,inList)
        s=markup(s)
        if #s>=8 then
            local id=w.dict[s]
            if id then return "$"..id end
            if w.seen[s] then
                w.dictCount=w.dictCount+1
                w.dict[s]=w.dictCount
                return "$"..w.dictCount.."="..escape(s,inList)
            end
            w.seen[s]=true
        end
        return escape(s,inList)
    end
    function w.value(v,inList)
        local t=type(v)
        if v==nil then return "" end
        if t=="boolean" then return v and "T" or "F" end
        if t=="number" then return number(v) end
        if t=="string" then return w.str(v,inList) end
        if t=="table" then
            local out={}
            for i=1,#v do out[i]=w.value(v[i],true) end
            return "["..table.concat(out,",").."]"
        end
        return ""
    end
    return w
end

local function iso(at) return (date or os.date)("%Y-%m-%d %H:%M:%S",at) end

local HELP={
    de={"OmniView-Export für KI-Auswertung. Aufbau: Kopfzeilen mit @, danach eine Zeile je Ereignis.",
        "@type <Kürzel> <Typ> <Name> : <Feld>(<Einheit>) … beschreibt die Spalten eines Kürzels.",
        "Ereigniszeile: <Kürzel> TAB <+Sekunden seit dem vorigen Ereignis> TAB <Feld 1> TAB <Feld 2> …",
        "@time setzt die absolute Zeit, @session und @actor wechseln Sitzung und Charakter.",
        "Werte: leer = nicht vorhanden, T/F = ja/nein, [a,b] = Liste, $n=Text definiert eine Abkürzung, $n verwendet sie, ¦ trennt Werte in Rohmeldungen.",
        "Kupferbeträge: 10000 Kupfer = 1 Gold. <item:123> = Item-ID, <spell:123> = Zauber-ID.",
        "@coverage nennt ab dieser Zeit gewählte Datentypen, die der Spieler nicht aufzeichnet (off leer = alle aufgezeichnet): fehlende Ereignisse dieser Typen bedeuten nichts.",
        "Ordne Name und Volk nur über dieselbe Spieler-ID (guid) zu. Bei verschiedenen Volknamen zur selben ID nenne die Abweichung. Wenn kein Volk erfasst ist, sage „unbekannt“. Namen, Klasse, Ausrüstung und benachbarte Zeilen sind kein Nachweis für das Volk.",
        "Die letzte Zeile ist @end. Fehlt sie, wurde der Text beim Einfügen abgeschnitten: sag das dem Nutzer, bevor du auswertest.",
        "Aussehen: inspect.look und group.look nennen Volk und Geschlecht je guid. combat.player kann das Volk ebenfalls enthalten. inspect.gear und chat.message verknüpfen die guid mit dem beobachteten Namen.",
        "Ausrüstung: inspect.gear ordnet slots[i] den getragenen Itemlinks links[i] zu. In inspect.look stehen gegebenenfalls eigene Quellen-IDs für die Erscheinung. Behandle sie getrennt von den Item-IDs der Ausrüstung."},
    en={"OmniView export for AI analysis. Layout: header lines start with @, then one line per event.",
        "@type <alias> <type> <name> : <field>(<unit>) … describes the columns of an alias.",
        "Event line: <alias> TAB <+seconds since the previous event> TAB <field 1> TAB <field 2> …",
        "@time sets the absolute time, @session and @actor switch session and character.",
        "Values: empty = not present, T/F = yes/no, [a,b] = list, $n=text defines an abbreviation, $n uses it, ¦ separates values in raw messages.",
        "Copper amounts: 10000 copper = 1 gold. <item:123> = item ID, <spell:123> = spell ID.",
        "@coverage names, from that time on, selected data types the player does not record (off empty = all recorded): missing events of those types mean nothing.",
        "Match names and races by the same player GUID. If race values disagree for that GUID, report the discrepancy. If no race was recorded, say unknown. Names, classes, gear and adjacent rows do not establish race.",
        "The last line is @end. If it is missing, the text was cut off when pasted: tell the user before you analyse.",
        "Appearance: inspect.look and group.look give race and sex per GUID. combat.player can also report race. inspect.gear and chat.message link that GUID to an observed name.",
        "Gear: inspect.gear pairs slots[i] with the worn item links in links[i]. inspect.look can record separate appearance source IDs. Keep them separate from worn item IDs."},
}

function X.rawSize(v)
    if type(v)=="string" then return #v end
    if type(v)~="table" then return v==nil and 0 or 4 end
    local n=2
    for _,x in pairs(v) do n=n+1+X.rawSize(x) end
    return n
end
X.LOOK_TYPES={["group.member"]=true,["group.look"]=true,["inspect.gear"]=true,["inspect.look"]=true}

-- Only emitted events contribute. Names and race observations are joined by GUID, never by row position.
local IDENTITY_ROWS={
    ["inspect.gear@1"]="name",["inspect.look@1"]="race",["group.member@1"]="name",
    ["group.look@1"]="race",["combat.player@1"]="name",["chat.message@1"]="sender",
}
local function noteIdentity(people,row)
    local field=IDENTITY_ROWS[row.type]
    if not field then return end
    local f=row.fields
    local guid,value=f.guid,f[field]
    if type(guid)~="string" or not guid:match("^Player%-%d+%-%x+$") or type(value)~="string" or value=="" then return end
    local person=people[guid]
    if not person then
        person={guid=guid}
        people[guid]=person
    end
    if f.race and f.race~="" then
        person.races=person.races or {}
        person.races[f.race]=true
        person.observed=row.observedAt
    end
    if field~="race" and (field=="sender" or not person.fromChat) then
        person.name,person.fromChat=value,field=="sender"
    end
end

local function playerLines(people,p)
    local ranked={}
    for _,person in pairs(people) do
        if person.name and person.races and (not p or p.names[person.name]) then ranked[#ranked+1]=person end
    end
    table.sort(ranked,function(a,b)
        if a.observed~=b.observed then return a.observed>b.observed end
        return a.guid<b.guid
    end)
    local lines={}
    for i=1,math.min(12,#ranked) do
        local person=ranked[i]
        local races={}
        for race in pairs(person.races) do races[#races+1]=race end
        table.sort(races)
        local guid,name=person.guid,person.name
        if p then
            guid=p.value("guid",guid,"inspect.look@1")
            name=p.names[name]
        end
        local line=table.concat({"@player",escape(markup(guid)),escape(markup(name)),
            escape(markup(table.concat(races," / ")))}, "\t")
        lines[#lines+1]=line
    end
    return lines
end

-- One frame of background work: with a clock until FRAME_MS is used up, otherwise a fixed row count.
local function frameBudget(async)
    local clock=async and type(debugprofilestop)=="function" and debugprofilestop
    if not clock then
        local left=X.BATCH
        return function() left=left-1; return left>=0 end
    end
    local begin,n=clock(),0
    return function()
        n=n+1
        return n%16~=0 or clock()-begin<X.FRAME_MS
    end
end

-- Packed journal segments cost 30 ms and more to open. Opens them over several frames instead:
-- ready(seq) is false while the segment of this row is still being opened.
local function segmentGate(store,async)
    local clock=async and store.NeedsDecode and type(debugprofilestop)=="function" and debugprofilestop
    local opener,deadline
    return function(seq)
        if not clock then return true end
        if not opener then
            if not store:NeedsDecode(seq) then return true end
            opener=coroutine.create(function()
                store:Prefetch(seq,function() if clock()>=deadline then coroutine.yield() end end)
            end)
        end
        deadline=clock()+X.FRAME_MS
        local ok,err=coroutine.resume(opener)
        if not ok then opener=nil; error(err,0) end
        if coroutine.status(opener)~="dead" then return false end
        opener=nil
        return true
    end
end

-- Runs the export. options: {now, onProgress(done,total), onDone(text, info), lang, sync}
-- Without sync the work is spread over frames with C_Timer.
function X.run(options)
    options=options or {}
    local J=ns.ReloadedJournal
    local store=J and J.store
    if not store then return nil,"journal" end
    if X.running or (X.fitting and not options.trial) then return nil,"running" end
    local s=X.settings()
    local lang=options.lang or (ns.Locale and ns.Locale.lang()) or "de"
    local fit=options.trial or X.fit()
    local from,to=X.period(options.now)
    local lo,hi=fit and fit.lo,fit and fit.hi
    local fromSeq=fit and fit.fromSeq
    if not fit and s.range=="session" then
        local start,seq=X.sessionStart()
        if start then lo,hi,fromSeq=start,options.now or time(),seq end
    end
    local limit=options.limit or X.copyLimit()
    local maxLine=X.lineLimit()
    local omitted={}
    local pseudo=s.pseudonymize==true
    local p=options.names or (pseudo and newPseudonyms(lang) or nil)
    if options.names then
        p.guids,p.targets,p.realms={},{},{}
        p.count.guid,p.count.target,p.count.realm=0,0,0
    end
    local w=newWriter()
    local body={}
    local aliases,aliasCount,typeLines={},0,{}
    local rows,lastAt,session,actor=0,nil,nil,nil
    local coverage,people={},{}
    local first,last
    local candidates=options.candidates
    local seq,stop=0,candidates and #candidates or math.min(store.size,fit and fit.throughSeq or store.size)
    local phase=pseudo and not candidates and "names" or "rows"
    local bodyBytes=0
    local labels=ns.Locale and ns.Locale.label or function(e) return e.de end
    X.running=true

    local function visible(n) return n>store.base or store.pinned[n] end
    local function inRange(at,index)
        if not at or (fit and fit.empty) then return false end
        if lo then return at<=hi and (at>lo or (at==lo and (not fromSeq or index>=fromSeq))) end
        local d=day(at)
        return (not from or d>=from) and (not to or d<=to)
    end
    local function alias(key)
        local a=aliases[key]
        if a then return a end
        aliasCount=aliasCount+1
        a="t"..aliasCount
        aliases[key]=a
        local entry=K.entry(key)
        local cols={}
        for _,f in ipairs(store.schemas[key].fields) do
            local meta=K.field(key,f.name)
            if not (pseudo and X.DROP_FIELDS[key] and X.DROP_FIELDS[key][f.name]) then
                cols[#cols+1]=f.name..(meta and "("..(lang=="de" and meta[1] or meta[2])..")" or "")
            end
        end
        typeLines[#typeLines+1]="@type "..a.." "..key.." "..(entry and (lang=="de" and entry.de or entry.en) or key).." : "..table.concat(cols," ")
        return a
    end
    local lineBytes=0
    local function put(line) body[#body+1]=line; lineBytes=lineBytes+#line+1 end
    local function emitRow(row)
        local key=row.type
        local at=row.observedAt
        if maxLine then
            local n=0
            for _,f in ipairs(store.schemas[key].fields) do
                local v=row.fields[f.name]
                if not (key=="journal.recording@1" and f.name=="off") then n=n+X.rawSize(v) end
            end
            if n>maxLine then local kind=K.kind(key); omitted[kind]=(omitted[kind] or 0)+1; return end
        end
        if row.session~=session then
            session=row.session
            put("@session "..tostring(session))
        end
        if row.actor~=actor then
            actor=row.actor
            put("@actor "..tostring(actor))
        end
        if not lastAt or at<lastAt or at-lastAt>3600 then
            put("@time "..iso(at))
            lastAt=at
        end
        local out={alias(key),"+"..number(at-lastAt)}
        lastAt=at
        local drop=pseudo and X.DROP_FIELDS[key]
        for _,f in ipairs(store.schemas[key].fields) do
            if not (drop and drop[f.name]) then
                local v=row.fields[f.name]
                -- @coverage already says this
                if maxLine and key=="journal.recording@1" and f.name=="off" then v=nil end
                if p and f.name=="sender" and type(row.fields.channel)=="string" and row.fields.channel:find("^monster") then
                    -- speakers of creature lines are creatures, even if a player carries the same name
                elseif p then
                    v=p.value(f.name,v,key)
                    if key=="game.notice@2" and f.name=="values" and type(v)=="table" then
                        for _,i in ipairs(X.NOTICE_NAMES[row.fields.format] or {}) do
                            if type(v[i])=="string" then v[i]=p.names[v[i]] or v[i] end
                        end
                    end
                end
                out[#out+1]=w.value(v)
            end
        end
        while #out>2 and out[#out]=="" do out[#out]=nil end
        local line=table.concat(out,"\t")
        put(line)
        noteIdentity(people,row)
        bodyBytes=bodyBytes+#line+1
        rows=rows+1
        first=first or at
        last=at
    end

    local function finish()
        X.running=false
        local function tooLarge(bytes)
            if options.onError then options.onError("too-large",bytes) end
            return nil,"too-large"
        end
        if bodyBytes>limit+(options.slack or 0) then return tooLarge() end
        local head={X.FORMAT}
        -- the last two lines explain the look of group members and are only useful with such rows
        local help=HELP[lang] or HELP.en
        local looks=false
        for key in pairs(aliases) do looks=looks or X.LOOK_TYPES[K.kind(key)]==true end
        for i,line in ipairs(help) do if looks or i<=#help-2 then head[#head+1]="# "..line end end
        local version=ns.constants and ns.constants.VERSION or "?"
        head[#head+1]="@meta addon="..tostring(version).." created="..iso(options.now or time())
            .." profile="..s.profile.." period="..(lo and iso(lo) or from or "start").."…"..(hi and iso(hi) or to or "today")
            .." rows="..rows.." types="..aliasCount.." pseudonymized="..(pseudo and "yes" or "no")
        if fit and fit.cut then
            head[#head+1]="@shortened "..(lang=="de" and "Der Spieler hat einen längeren Zeitraum gewählt. Enthalten ist nur der jüngste Teil davon (siehe period)."
                or "The player chose a longer period. Only its most recent part is included (see period).")
        end
        if store.base>0 then
            head[#head+1]="@archived "..store.base.." "..(lang=="de"
                and "ältere Ereignisse sind vom Companion archiviert und nur über dessen Export enthalten"
                or "older events are archived by the Companion and only included in its export")
        end
        local left={}
        for kind,n in pairs(omitted) do left[#left+1]=kind.."="..n end
        table.sort(left)
        if #left>0 then
            head[#head+1]="@omitted "..table.concat(left,",").." "..(lang=="de" and "(einzelne Ereignisse, die für dieses Größenziel zu lang sind)"
                or "(single events that are too long for this size target)")
        end
        local said
        for _,c in ipairs(coverage) do
            if c[2]~=said then head[#head+1]="@coverage "..c[1]..c[2]; said=c[2] end
        end
        local players=playerLines(people,p)
        if #players>0 then
            head[#head+1]=lang=="de" and "# @player: Spieler-ID, beobachteter Name, beobachtetes Volk (bei mehreren Werten mit /)."
                or "# @player: player GUID, observed name, observed race (multiple observations separated by /)."
            for _,line in ipairs(players) do head[#head+1]=line end
        end
        local top=table.concat(head,"\n").."\n"..table.concat(typeLines,"\n").."\n@data\n"
        if options.trial then
            -- only the size counts here; joining up to 4 MB for every try cost a 45 ms frame
            local size=#top+math.max(0,lineBytes-1)+6
            if size>limit then return tooLarge(size) end
            local info={rows=rows,bytes=size,types=aliasCount,from=first,to=last,pseudonymized=pseudo,dictionary=w.dictCount}
            if options.onDone then options.onDone(nil,info) end
            return nil,info
        end
        local text=top..table.concat(body,"\n").."\n@end\n"
        if #text>limit then return tooLarge(#text) end
        -- refine the size model with what this export really produced
        local stored=options.trial==nil and X.estimate(options.now).stored
        if not fit and stored and stored>20000 then
            local measured=(#text-1500)/stored
            s.ratio=math.floor(((s.ratio or X.RATIO)*0.5+measured*0.5)*1000+0.5)/1000
        end
        local info={rows=rows,bytes=#text,types=aliasCount,from=first,to=last,pseudonymized=pseudo,dictionary=w.dictCount}
        if ns.Diag then ns.Diag.info("export","AI export rows=%d bytes=%d profile=%s pseudonymized=%s",rows,#text,s.profile,tostring(pseudo)) end
        if options.onDone then options.onDone(text,info) end
        return text,info
    end

    local ready=segmentGate(store,not options.sync)
    local function step()
        local more=frameBudget(not options.sync)
        while more() do
            seq=seq+1
            if seq>stop then
                if phase=="names" then phase="rows"; seq=0
                else return true end
            elseif candidates or visible(seq) then
                local c=candidates and candidates[seq]
                local row
                local index=c and c.seq or seq
                if not c or (c.at>=lo and c.at<=hi) or c.coverage then
                    if not ready(index) then seq=seq-1; return false end
                    row=store:Get(index)
                end
                if row then
                    if phase=="names" then
                        collect(p,row)
                    else
                        if row.type=="journal.recording@1" then
                            local off=row.fields.off
                            -- only types this export would contain, and only when the choice changes: the full
                            -- lists took half of a short export
                            local own={}
                            if type(off)=="table" then for _,id in ipairs(off) do if X.included(id) then own[#own+1]=id end end end
                            if row.observedAt and (inRange(row.observedAt,index) or (not first and
                                ((lo and row.observedAt<lo) or (not lo and (not from or day(row.observedAt)<=from))))) then
                                local line={iso(row.observedAt)," off="..table.concat(own,",")}
                                if not inRange(row.observedAt,index) then coverage[1]=line else coverage[#coverage+1]=line end
                            end
                        end
                        local kind=K.kind(row.type)
                        if inRange(row.observedAt,index) and X.included(kind) then
                            emitRow(row)
                            if bodyBytes>limit+(options.slack or 0) then return true end
                        end
                    end
                end
            end
        end
        if options.onProgress then options.onProgress(phase=="names" and seq/2 or (pseudo and stop/2+seq/2 or seq),stop) end
        return false
    end

    if options.sync or not (C_Timer and C_Timer.After) then
        local ok,err=pcall(function() while not step() do end end)
        if not ok then
            X.running=false
            if options.onError then options.onError(err) end
            return nil,err
        end
        return finish()
    end
    local function tick()
        local ok,done=pcall(step)
        if not ok then
            X.running=false
            if options.onError then options.onError(done) end
            return
        end
        if done then finish() else C_Timer.After(0,tick) end
    end
    C_Timer.After(0,tick)
    return true
end

-- Measure candidate suffixes with the actual encoder. When events share a second, the first
-- event's sequence distinguishes candidate windows. Output stays in original journal order.
-- M4e: the search always covers the period the player chose (kept as fit.base), not the period of an
-- earlier fit, so optimizing again after changing profile or target finds the largest fitting period
-- again instead of only shrinking it (ingame wish 11.12.2026: "immer ... größtmöglicher Export").
local function basePeriod(base,now)
    local s=X.settings()
    local range,from,to=s.range,s.from,s.to
    s.range,s.from,s.to=base.range,base.from,base.to
    local a,b=X.period(now)
    s.range,s.from,s.to=range,from,to
    return a,b
end
function X.optimize(now,onDone)
    if X.running or X.fitting then return nil,"running" end
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    if not store then return nil,"journal" end
    now=now or time()
    local signature=selection()
    local s=X.settings()
    local prior=X.fit()
    local range,target=s.range,s.target
    local base=prior and prior.base or {range=s.range,from=s.from,to=s.to}
    local from,to=basePeriod(base,now)
    local sinceAt,sinceSeq
    if base.range=="session" then sinceAt,sinceSeq=X.sessionStart() end
    local lang=ns.Locale and ns.Locale.lang() or "de"
    local limit=X.targetBytes(target)
    local maxLine=X.lineLimit()
    local names=s.pseudonymize and newPseudonyms(lang) or nil
    local events,candidates={},{}
    local seq,stop=0,store.size
    local async=onDone and C_Timer and C_Timer.After
    local result,reason
    X.fitting=true
    local function done(value,err)
        X.fitting=false
        result,reason=value,err
        if onDone then onDone(value,err) end
    end
    local function changed()
        return s.target~=target or s.range~=range or s.fit~=prior or signature~=selection()
    end
    local low,high,best,measured
    -- QA-025: halving alone needs about 17 complete exports. size[i] estimates events i..newest; every
    -- measured export corrects it, so the next try lands near the border. The bracket low..high and the
    -- exact check on both sides of the border are the same as before, and so is the result.
    local size,reach,trials={},nil,0
    local slope,side,same,lastAt,lastBytes=1,nil,0,nil,nil
    local estimate=newWriter()
    local function weigh(row)
        if maxLine then
            local raw=0
            for _,f in ipairs(store.schemas[row.type].fields) do
                if not (row.type=="journal.recording@1" and f.name=="off") then raw=raw+X.rawSize(row.fields[f.name]) end
            end
            if raw>maxLine then return 0 end
        end
        local n,tail=7,0
        for _,f in ipairs(store.schemas[row.type].fields) do
            local text=#estimate.value(row.fields[f.name])
            if text==0 then tail=tail+1 else n=n+tail+text+1; tail=0 end
        end
        return n
    end
    local function nearest(wanted)
        local a,b=math.max(low,reach or low),high
        if a>b then return math.floor((low+high)/2) end
        while a<b do
            local m=math.floor((a+b)/2)
            if size[m]<=wanted then b=m else a=m+1 end
        end
        return a
    end
    local function nextTry(i,bytes)
        trials=trials+1
        local middle=math.floor((low+high)/2)
        if not bytes or not size[i] or trials>14 then return middle end
        if lastAt and size[lastAt]~=size[i] and lastBytes~=bytes then
            slope=math.max(0.2,math.min(5,(bytes-lastBytes)/(size[i]-size[lastAt])))
        end
        lastAt,lastBytes=i,bytes
        local now=bytes>limit and "over" or "fits"
        same=now==side and same+1 or 0
        side=now
        local guess=nearest(size[i]+(limit-bytes)/slope)
        -- twice on the same side: step past the border so the bracket closes from both ends
        local push=same>0 and 2^same-1 or 0
        return math.max(low,math.min(high,now=="over" and guess+push or guess-push))
    end
    local function save(window,info)
        if changed() then done(nil,"changed"); return end
        X.setRange("custom",day(window.lo),day(window.hi))
        window.rows,window.bytes=info.rows,info.bytes
        window.signature,window.base,window.limit,window.throughSeq=signature,base,limit,stop
        s.fit=window
        done(s.from)
    end
    local function attempt(i)
        if changed() then done(nil,"changed"); return end
        local first,last=events[i],events[#events]
        local hi=last and last.at or now
        local window={lo=first and first.at or hi,hi=hi,fromSeq=first and first.seq,empty=not first or nil,cut=i>1 or nil}
        local function verdict(info,err,bytes)
            if err and err~="too-large" then done(nil,err); return end
            if window.empty then
                if info then save(window,info) else done(nil,"too-large") end
                return
            end
            if info then best,measured=window,info; high=i-1 else low=i+1 end
            if low<=high then
                attempt(nextTry(i,info and info.bytes or bytes))
            elseif best then
                save(best,measured)
            else
                attempt(#events+1)
            end
        end
        X.run({now=now,lang=lang,sync=not async,trial=window,limit=limit,names=names,candidates=candidates,
            slack=limit*0.1+1000,onDone=function(_,info) verdict(info) end,
            onError=function(err,bytes) verdict(nil,err,bytes) end})
    end
    local weighed,phase,unordered=0,"collect",false
    local ready=segmentGate(store,async)
    local function weighBatch()
        local more=frameBudget(async)
        local i=reach or #events+1
        while more() do
            if i<=1 or weighed>limit*1.3+20000 then
                low,high=1,#events
                attempt(reach and nearest(limit*0.97) or 1)
                return true
            end
            if not ready(events[i-1].seq) then return false end
            i=i-1
            local row=store:Get(events[i].seq)
            weighed=weighed+(row and weigh(row) or 0)
            size[i],reach=weighed,i
        end
        return false
    end
    local function collectBatch()
        if phase=="weigh" then return weighBatch() end
        local more=frameBudget(async)
        while seq<stop and more() do
            local i=seq+1
            if i>store.base or store.pinned[i] then
                if not ready(i) then return false end
                local row=store:Get(i)
                if row then
                    if names then collect(names,row) end
                    local at=row.observedAt
                    if at then
                        local d=day(at)
                        local inside=(not from or d>=from) and (not to or d<=to) and at<=now
                            and (not sinceAt or at>sinceAt or (at==sinceAt and i>=sinceSeq))
                        local coverage=row.type=="journal.recording@1"
                        if inside or coverage then
                            local kind=K.kind(row.type)
                            local candidate={seq=i,at=at,kind=kind,coverage=coverage}
                            candidates[#candidates+1]=candidate
                            if inside and X.included(kind) then
                                local prior=events[#events]
                                if prior and prior.at>at then unordered=true end
                                events[#events+1]=candidate
                            end
                        end
                    end
                end
            end
            seq=i
        end
        if seq<stop then return false end
        if unordered then table.sort(events,function(a,b) return a.at<b.at or (a.at==b.at and a.seq<b.seq) end) end
        phase="weigh"
        return false
    end
    local function tick()
        local ok,finished=pcall(collectBatch)
        if not ok then done(nil,finished)
        elseif not finished then async(0,tick) end
    end
    if async then async(0,tick); return true end
    while not collectBatch() do end
    return result,reason
end

-- Extended export through the Companion: the order is kept in SavedVariables (written by the game
-- at the next reload or logout) and read by the Companion. Nothing leaves the game otherwise.
X.DOWNLOAD="https://github.com/GreenTOASTY/OmniView/releases"
function X.queueJob(now)
    local s=X.settings()
    OmniViewDB.exportJobs=type(OmniViewDB.exportJobs)=="table" and OmniViewDB.exportJobs or {}
    local include={}
    for kind in pairs(K.types) do if X.included(kind) then include[#include+1]=kind end end
    table.sort(include)
    local fit=X.fit()
    local from,to=X.period(now)
    local fromAt,toAt=fit and fit.lo,fit and fit.hi
    -- R1-06: a session export covers the session from its start up to the moment of the order
    if not fit and s.range=="session" then
        local start=X.sessionStart()
        if start then fromAt,toAt=start,math.max(start,now or time()) end
    end
    local job={id=tostring(now or time()),created=now or time(),format=X.FORMAT,profile=s.profile,
        types=include,from=from,to=to,fromAt=fromAt,toAt=toAt,pseudonymize=s.pseudonymize==true,state="open"}
    local jobs=OmniViewDB.exportJobs
    local ids={}
    for _,old in ipairs(jobs) do ids[old.id]=true end
    local n=1
    while ids[job.id] do n=n+1; job.id=tostring(job.created).."-"..n end
    jobs[#jobs+1]=job
    while #jobs>10 do table.remove(jobs,1) end
    if ns.Diag then ns.Diag.info("export","companion order %s queued (%d types)",job.id,#include) end
    return job
end
