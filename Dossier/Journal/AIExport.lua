local _,ns=...
-- P6.5 AI export in the game: the journal as compact text for language models (format DOSSIER-AI/1).
-- Export filter and profiles are separate from the recording filter. The text is built in small
-- steps across frames, so the game never stalls. Optional pseudonymization (off by default) replaces
-- names of players and guilds and player GUIDs by stable labels; own free texts are left out then.
-- Data that the Companion has archived is not in the game any more; the header says so.
local X={FORMAT="DOSSIER-AI/1",VERSION=1,BATCH=250}
ns.AIExport=X
local K=ns.Catalog

-- Settings ------------------------------------------------------------------------------------------
X.PROFILES={"compact","detailed","complete","custom"}
X.PROFILE_LEVEL={compact=1,detailed=2,complete=3}
X.RANGES={"today","7","30","90","all","custom"}
-- Size targets. Tokens are an estimate (about 3.6 characters per token for this text). The copy
-- limit is preliminary until the measurement V2 (DossierLab) confirms it.
X.TARGETS={
    {id="small",tokens=32000},
    {id="medium",tokens=128000},
    {id="large",tokens=200000},
    {id="copy"},
}
X.CHARS_PER_TOKEN=3.6
-- Measurement V3 (11.12.2026): copying worked up to 5 MB, 10 MB froze the client; the edit box shows
-- only about the first 160 KB, Ctrl+C still copies everything.
X.COPY_LIMIT=4000000
X.SHOW_LIMIT=150000
X.RATIO=0.55 -- export bytes per stored byte (real copy 11.12.2026: 6.46 MB / 11.66 MB), refined after every export

function X.settings()
    DossierDB=DossierDB or {}
    local s=DossierDB.aiExport
    if type(s)~="table" or s.version~=X.VERSION then
        s={version=X.VERSION,profile="compact",custom={},range="7",pseudonymize=false,target="medium"}
        DossierDB.aiExport=s
    end
    if type(s.custom)~="table" then s.custom={} end
    return s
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

-- Choosing a profile; changing single types turns the current selection into "custom".
function X.setProfile(id)
    local s=X.settings()
    if X.PROFILE_LEVEL[id] or id=="custom" then s.profile=id end
end
function X.set(kinds,on)
    local s=X.settings()
    if s.profile~="custom" then
        local custom={}
        for kind in pairs(K.types) do if X.included(kind) then custom[kind]=true end end
        s.custom=custom
        s.profile="custom"
    end
    for _,kind in ipairs(kinds) do if K.types[kind] then s.custom[kind]=on and true or nil end end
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
function X.period(now)
    local s=X.settings()
    now=now or time()
    if s.range=="custom" then return s.from,s.to end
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

-- Estimate of the export for the current settings: rows, bytes, tokens (all approximate).
function X.estimate(now)
    local from,to=X.period(now)
    local fit=X.settings().fit
    if fit and fit.signature==selection() then
        return {rows=fit.rows,bytes=fit.bytes,tokens=math.floor(fit.bytes/X.CHARS_PER_TOKEN+0.5),from=from,to=to}
    end
    local rows,stored=ns.JournalStats.total(includeFn(),from,to)
    if fit then
        -- A changed type selection keeps the chosen seconds. Estimate from the per-type day averages.
        rows,stored=0,0
        local totals=ns.JournalStats.byKind(from,to)
        for kind,n in pairs(fit.counts) do
            local t=totals[kind]
            if X.included(kind) then rows=rows+n; stored=stored+n*(t and t[2]/t[1] or 0) end
        end
    end
    local bytes=math.floor(stored*X.ratio()+0.5)+1500
    return {rows=rows,stored=stored,bytes=bytes,tokens=math.floor(bytes/X.CHARS_PER_TOKEN+0.5),from=from,to=to}
end
function X.targetBytes(id)
    for _,t in ipairs(X.TARGETS) do
        if t.id==id then
            if t.tokens then return math.min(math.floor(t.tokens*X.CHARS_PER_TOKEN),X.copyLimit()) end
            return X.copyLimit()
        end
    end
    return X.copyLimit()
end
-- Why export is not possible now (nil = possible).
function X.blocked(now)
    local J=ns.ReloadedJournal
    if not (J and J.store) then return "journal" end
    if X.running or X.fitting then return "running" end
    local e=X.estimate(now)
    local fit=X.settings().fit
    if e.rows==0 and not (fit and fit.empty and fit.signature==selection()) then return "empty" end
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
    ["loot.rollresult@2"]={"winner","players"},["loot.message@2"]={"player"},["craft.seen@2"]={"player"},
    ["group.readycheck@1"]={"name"},["duel.state@1"]={"opponent"},
    ["economy.mail@1"]={"sender","recipient"},["economy.trade@1"]={"partner"},
    ["identity.observed@1"]={"name"},["pvp.match@1"]={"names"}}
X.DROP_FIELDS={["character.macros@1"]={bodies=true},["friend.member@1"]={note=true}}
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

local function newPseudonyms()
    local p={names={},guilds={},guids={},realms={},npcs={},targets={},
        count={player=0,own=0,guild=0,guid=0,realm=0,target=0}}
    function p.own(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            p.count.own=p.count.own+1
            p.names[name]="Charakter-"..p.count.own
        end
    end
    function p.player(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            -- "Name-Realm", "Name Surname" (Forever) and "Name" are the same person
            local base=name:match("^([^%-%s]+)[%-%s]")
            if base and p.names[base] then p.names[name]=p.names[base]; return end
            p.count.player=p.count.player+1
            p.names[name]="Spieler-"..p.count.player
            if base and not p.names[base] then p.names[base]=p.names[name] end
        end
    end
    function p.guild(name)
        if type(name)=="string" and name~="" and not p.guilds[name] then
            p.count.guild=p.count.guild+1
            p.guilds[name]="Gilde-"..p.count.guild
        end
    end
    local function guid(g)
        if not p.guids[g] then p.count.guid=p.count.guid+1; p.guids[g]="Spieler-GUID-"..p.count.guid end
        return p.guids[g]
    end
    local function wordChar(c) return c~="" and (c:find("[%w_]")~=nil or c:byte()>=128) end
    function p.alias(name,label)
        if type(name)=="string" and name~="" and not p.names[name] then p.names[name]=label end
    end
    function p.target(value)
        if p.names[value] then return p.names[value] end
        if p.npcs[value] then return value end
        if not p.targets[value] then p.count.target=p.count.target+1; p.targets[value]="Ziel-"..p.count.target end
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
                if #name>=3 and not X.WORLD_WORDS[name] and not (p.npcs[name] and label:find("^Spieler%-")) then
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
-- WoW markup is reduced: colors removed, links as [Name|item:123] (type and first ID only).
local function markup(s)
    s=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    s=s:gsub("|H(%a+):(%-?%d*)[^|]*|h(.-)|h",function(kind,id,text)
        if id~="" then return text.."<"..kind..":"..id..">" end
        return text
    end)
    s=s:gsub("|T[^|]*|t","")
    return s
end
local function escape(s,inList)
    s=s:gsub("\\","\\\\"):gsub("\t","\\t"):gsub("\r",""):gsub("\n","\\n")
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
    de={"Dossier-Export für KI-Auswertung. Aufbau: Kopfzeilen mit @, danach eine Zeile je Ereignis.",
        "@type <Kürzel> <Typ> <Name> : <Feld>(<Einheit>) … beschreibt die Spalten eines Kürzels.",
        "Ereigniszeile: <Kürzel> TAB <+Sekunden seit dem vorigen Ereignis> TAB <Feld 1> TAB <Feld 2> …",
        "@time setzt die absolute Zeit, @session und @actor wechseln Sitzung und Charakter.",
        "Werte: leer = nicht vorhanden, T/F = ja/nein, [a,b] = Liste, $n=Text definiert eine Abkürzung, $n verwendet sie.",
        "Kupferbeträge: 10000 Kupfer = 1 Gold. <item:123> = Item-ID, <spell:123> = Zauber-ID.",
        "@coverage nennt Datentypen, die der Spieler bewusst nicht aufgezeichnet hat: fehlende Ereignisse dieser Typen bedeuten nichts."},
    en={"Dossier export for AI analysis. Layout: header lines start with @, then one line per event.",
        "@type <alias> <type> <name> : <field>(<unit>) … describes the columns of an alias.",
        "Event line: <alias> TAB <+seconds since the previous event> TAB <field 1> TAB <field 2> …",
        "@time sets the absolute time, @session and @actor switch session and character.",
        "Values: empty = not present, T/F = yes/no, [a,b] = list, $n=text defines an abbreviation, $n uses it.",
        "Copper amounts: 10000 copper = 1 gold. <item:123> = item ID, <spell:123> = spell ID.",
        "@coverage names data types the player chose not to record: missing events of those types mean nothing."},
}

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
    local from,to=X.period(options.now)
    local fit=options.trial or s.fit
    local lo,hi=fit and fit.lo,fit and fit.hi
    local limit=options.limit or X.copyLimit()
    local pseudo=s.pseudonymize==true
    local p=options.names or (pseudo and newPseudonyms() or nil)
    if options.names then
        p.guids,p.targets,p.realms={},{},{}
        p.count.guid,p.count.target,p.count.realm=0,0,0
    end
    local w=newWriter()
    local body={}
    local aliases,aliasCount,typeLines={},0,{}
    local rows,lastAt,session,actor=0,nil,nil,nil
    local coverage={}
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
        if lo then return at<=hi and (at>lo or (at==lo and (not fit.fromSeq or index>=fit.fromSeq))) end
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
    local function emitRow(row)
        local key=row.type
        local at=row.observedAt
        if row.session~=session then
            session=row.session
            body[#body+1]="@session "..tostring(session)
        end
        if row.actor~=actor then
            actor=row.actor
            body[#body+1]="@actor "..tostring(actor)
        end
        if not lastAt or at<lastAt or at-lastAt>3600 then
            body[#body+1]="@time "..iso(at)
            lastAt=at
        end
        local out={alias(key),"+"..number(at-lastAt)}
        lastAt=at
        local drop=pseudo and X.DROP_FIELDS[key]
        for _,f in ipairs(store.schemas[key].fields) do
            if not (drop and drop[f.name]) then
                local v=row.fields[f.name]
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
        body[#body+1]=line
        bodyBytes=bodyBytes+#line+1
        rows=rows+1
        first=first or at
        last=at
    end

    local function finish()
        X.running=false
        local function tooLarge()
            if options.onError then options.onError("too-large") end
            return nil,"too-large"
        end
        if bodyBytes>limit then return tooLarge() end
        local head={X.FORMAT}
        for _,line in ipairs(HELP[lang] or HELP.en) do head[#head+1]="# "..line end
        local version=ns.constants and ns.constants.VERSION or "?"
        head[#head+1]="@meta addon="..tostring(version).." created="..iso(options.now or time())
            .." profile="..s.profile.." period="..(lo and iso(lo) or from or "start").."…"..(hi and iso(hi) or to or "today")
            .." rows="..rows.." types="..aliasCount.." pseudonymized="..(pseudo and "yes" or "no")
        if store.base>0 then
            head[#head+1]="@archived "..store.base.." "..(lang=="de"
                and "ältere Ereignisse sind vom Companion archiviert und nur über dessen Export enthalten"
                or "older events are archived by the Companion and only included in its export")
        end
        for _,c in ipairs(coverage) do head[#head+1]=c end
        local text=table.concat(head,"\n").."\n"..table.concat(typeLines,"\n").."\n@data\n"..table.concat(body,"\n").."\n@end\n"
        if #text>limit then return tooLarge() end
        -- refine the size model with what this export really produced
        local _,stored=ns.JournalStats.total(includeFn(),from,to)
        if not fit and stored and stored>20000 then
            local measured=(#text-1500)/stored
            s.ratio=math.floor(((s.ratio or X.RATIO)*0.5+measured*0.5)*1000+0.5)/1000
        end
        local info={rows=rows,bytes=#text,types=aliasCount,from=first,to=last,pseudonymized=pseudo,dictionary=w.dictCount}
        if not options.trial and ns.Diag then ns.Diag.info("export","AI export rows=%d bytes=%d profile=%s pseudonymized=%s",rows,#text,s.profile,tostring(pseudo)) end
        if options.onDone then options.onDone(text,info) end
        return text,info
    end

    local function step()
        local budget=X.BATCH
        while budget>0 do
            seq=seq+1
            if seq>stop then
                if phase=="names" then phase="rows"; seq=0
                else return true end
            elseif candidates or visible(seq) then
                local c=candidates and candidates[seq]
                local row
                local index=c and c.seq or seq
                if not c or (c.at>=lo and c.at<=hi) or c.coverage then row=store:Get(index) end
                if row then
                    if phase=="names" then
                        collect(p,row)
                    else
                        if row.type=="journal.recording@1" then
                            local off=row.fields.off
                            local list=type(off)=="table" and table.concat(off,",") or ""
                            if row.observedAt and (inRange(row.observedAt,index) or (not first and
                                ((lo and row.observedAt<lo) or (not lo and (not from or day(row.observedAt)<=from))))) then
                                local line="@coverage "..iso(row.observedAt).." all="..(row.fields.all and "on" or "off").." off="..list
                                if not inRange(row.observedAt,index) then coverage[1]=line else coverage[#coverage+1]=line end
                            end
                        end
                        local kind=K.kind(row.type)
                        if inRange(row.observedAt,index) and X.included(kind) then
                            emitRow(row)
                            if bodyBytes>limit then return true end
                        end
                    end
                end
            end
            budget=budget-1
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
    local prior,range,target=s.fit,s.range,s.target
    local base=prior and prior.base or {range=s.range,from=s.from,to=s.to}
    local from,to=basePeriod(base,now)
    local lang=ns.Locale and ns.Locale.lang() or "de"
    local limit=X.targetBytes(target)
    local names=s.pseudonymize and newPseudonyms() or nil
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
    local function save(window,info)
        if changed() then done(nil,"changed"); return end
        local counts={}
        if not window.empty then
            for _,c in ipairs(candidates) do
                if c.kind and c.at<=window.hi and (c.at>window.lo or (c.at==window.lo and c.seq>=window.fromSeq)) then
                    counts[c.kind]=(counts[c.kind] or 0)+1
                end
            end
        end
        X.setRange("custom",day(window.lo),day(window.hi))
        window.rows,window.bytes,window.counts=info.rows,info.bytes,counts
        window.signature,window.base,window.limit,window.throughSeq=signature,base,limit,stop
        s.fit=window
        done(s.from)
    end
    local function attempt(i)
        if changed() then done(nil,"changed"); return end
        local first,last=events[i],events[#events]
        local hi=last and last.at or now
        local window={lo=first and first.at or hi,hi=hi,fromSeq=first and first.seq,empty=not first or nil}
        local function verdict(info,err)
            if err and err~="too-large" then done(nil,err); return end
            if window.empty then
                if info then save(window,info) else done(nil,"too-large") end
                return
            end
            if info then best,measured=window,info; high=i-1 else low=i+1 end
            if low<=high then
                attempt(math.floor((low+high)/2))
            elseif best then
                save(best,measured)
            else
                attempt(#events+1)
            end
        end
        X.run({now=now,lang=lang,sync=not async,trial=window,limit=limit,names=names,candidates=candidates,
            onDone=function(_,info) verdict(info) end,onError=function(err) verdict(nil,err) end})
    end
    local function collectBatch()
        for i=seq+1,math.min(seq+X.BATCH,stop) do
            if i>store.base or store.pinned[i] then
                local row=store:Get(i)
                if row then
                    if names then collect(names,row) end
                    local at=row.observedAt
                    if at then
                        local d=day(at)
                        local inside=(not from or d>=from) and (not to or d<=to) and at<=now
                        local coverage=row.type=="journal.recording@1"
                        if inside or coverage then
                            local kind=K.kind(row.type)
                            local candidate={seq=i,at=at,kind=kind,coverage=coverage}
                            candidates[#candidates+1]=candidate
                            if inside and X.included(kind) then events[#events+1]=candidate end
                        end
                    end
                end
            end
            seq=i
        end
        if seq<stop then return false end
        table.sort(events,function(a,b) return a.at<b.at or (a.at==b.at and a.seq<b.seq) end)
        low,high=1,#events
        attempt(1)
        return true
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
X.DOWNLOAD="https://github.com/GreenTOASTY/Dossier-Reloaded/releases"
function X.queueJob(now)
    local s=X.settings()
    DossierDB.exportJobs=type(DossierDB.exportJobs)=="table" and DossierDB.exportJobs or {}
    local include={}
    for kind in pairs(K.types) do if X.included(kind) then include[#include+1]=kind end end
    table.sort(include)
    local from,to=X.period(now)
    local job={id=tostring(now or time()),created=now or time(),format=X.FORMAT,profile=s.profile,
        types=include,from=from,to=to,fromAt=s.fit and s.fit.lo,toAt=s.fit and s.fit.hi,pseudonymize=s.pseudonymize==true,state="open"}
    local jobs=DossierDB.exportJobs
    local ids={}
    for _,old in ipairs(jobs) do ids[old.id]=true end
    local n=1
    while ids[job.id] do n=n+1; job.id=tostring(job.created).."-"..n end
    jobs[#jobs+1]=job
    while #jobs>10 do table.remove(jobs,1) end
    if ns.Diag then ns.Diag.info("export","companion order %s queued (%d types)",job.id,#include) end
    return job
end
