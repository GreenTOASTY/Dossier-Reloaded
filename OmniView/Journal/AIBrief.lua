local _,ns=...
-- P6.5 AI export in the game: the journal as compact text for language models (format OMNIVIEW-AI/1).
-- Export filter and profiles are separate from the recording filter. The text is built in small
-- steps across frames, so the game never stalls. Optional pseudonymization (off by default) replaces
-- names of players and guilds and player GUIDs by stable labels; own free texts are left out then.
-- Data that the Companion has archived is not in the game any more; the header says so.
local X={FORMAT="OMNIVIEW-AI/1",VERSION=2,BATCH=250,FRAME_MS=6}
ns.AIBrief=X
local K=ns.Catalog

-- Settings ------------------------------------------------------------------------------------------
X.PROFILES={"compact","detailed","complete"}
X.TOPICS={"gold","loot","progress","combat","world","social","messages","addons","technical"}
-- Core sources answer the topic's main questions. Extras follow the selected detail level.
local TOPICS={
    gold={
        core={"economy.baseline","economy.delta","economy.receipt","economy.auction","economy.invoice","economy.mail"},
        extra={"economy.gap","economy.trade","economy.item","economy.stock","price.external","auction.seen"},
    },
    loot={
        core={"item.lootsource","item.lootposition","item.batch","item.detail","combat.kill"},
        extra={"item.variant","item.sample","item.lootkind","item.action","craft.seen","price.external","loot.message"},
    },
    progress={
        core={"player.xp","quest.state","progress.change","achievement.earned"},
        extra={"quest.objective","quest.removal","progress.list","achievement.summary","player.played","npc.gossip"},
    },
    combat={
        core={"combat.kill","combat.state","player.life","encounter.state","pvp.match","player.cast"},
        extra={"player.aura","cooldown.start","combat.killer","combat.meter","pvp.stats","pvp.queue","pvp.objective","item.ammo"},
    },
    world={
        core={"world.zone","movement.edge"},
        extra={"movement.block","world.explored","world.vignette","rare.seen","travel.taxinodes","world.poi"},
    },
    social={
        core={"chat.message","group.member"},
        extra={"combat.player","combat.presence","group.roster","guild.event","who.result","inspect.gear"},
    },
    messages={core={"game.notice"},extra={"loot.message"}},
    addons={core={"addon.integration","integration.status"},extra={"price.external","combat.meter"},category="addons"},
    technical={
        core={"coverage.gap","journal.recording","session.started","session.ended"},
        extra={},category="system",
    },
}
for _,topic in pairs(TOPICS) do
    if topic.category then
        for kind,entry in pairs(K.types) do
            local category=entry.category
            while category and category~=topic.category do category=K.categories[category].parent end
            if category then topic.extra[#topic.extra+1]=kind end
        end
    end
end
local PROFILE={compact=true,detailed=true,complete=true}
X.BYTE_LIMIT=20000
-- Stored bytes per hour are a proxy for the cost of the source in the text export.
-- The final period still uses the size of the encoded text.
local RATE_LIMIT={compact=20000,detailed=150000,complete=math.huge}
local CONTEXT={
    ["session.started"]=true,["session.ended"]=true,["identity.actor"]=true,["journal.recording"]=true,
}
local selectionRevision=0
local multipartSerial=0

function X.allTopicsSelected(topics)
    if type(topics)~="table" then return false end
    for _,id in ipairs(X.TOPICS) do
        if topics[id]~=true then return false end
    end
    return true
end

function X.settings()
    OmniViewDB=OmniViewDB or {}
    local s=OmniViewDB.aiBrief
    if type(s)~="table" then
        s={profile="compact",pseudonymize=false}
        OmniViewDB.aiBrief=s
    end
    if s.version~=X.VERSION then
        s.version=X.VERSION
        s.target,s.custom,s.range,s.from,s.to,s.fit,s.ratio,s.copyLimit=nil,nil,nil,nil,nil,nil,nil,nil
    end
    if not PROFILE[s.profile] then s.profile="compact" end
    return s
end

function X.selection(profile,now)
    local s=X.settings()
    profile=profile or s.profile
    local limit=RATE_LIMIT[profile]
    local topics=type(s.topics)=="table" and s.topics or nil
    local sourceOverrides=topics and s.topicSources or not topics and s.sources
    local overrides=type(sourceOverrides)=="table" and sourceOverrides[profile]
    if type(overrides)~="table" then overrides={} end
    local stats=ns.JournalStats
    local seconds,byKind=0
    if limit<math.huge and stats and stats.ready then
        now=now or time()
        local from,to=stats.day(now-6*86400),stats.day(now)
        seconds=stats.played(from,to)
        if seconds>=1800 then byKind=stats.byKind(from,to) end
    end
    local selected,core,extra={},{},{}
    local allTopics=X.allTopicsSelected(topics)
    if topics then
        for id,topic in pairs(TOPICS) do
            if topics[id]==true then
                for _,kind in ipairs(topic.core) do core[kind]=true end
                for _,kind in ipairs(topic.extra) do extra[kind]=true end
            end
        end
    end
    for kind,t in pairs(K.types) do
        local observed=byKind and byKind[kind]
        local rate=observed and observed[2]*3600/seconds or K.rate(kind)
        if not rate then rate=t.volume and RATE_LIMIT.compact or 0 end
        local enabled=overrides[kind]
        local suggested
        if topics then suggested=core[kind] or ((allTopics or extra[kind]) and rate<limit)
        else suggested=CONTEXT[kind] or rate<limit end
        if enabled==true or (enabled~=false and suggested) then selected[kind]=true end
    end
    return selected
end

function X.setSources(kinds,on)
    local s=X.settings()
    local key=type(s.topics)=="table" and "topicSources" or "sources"
    if type(s[key])~="table" then s[key]={} end
    local overrides=s[key][s.profile]
    if type(overrides)~="table" then overrides={}; s[key][s.profile]=overrides end
    for _,kind in ipairs(kinds) do
        if K.types[kind] then overrides[kind]=on==true end
    end
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.customSources()
    local s=X.settings()
    if type(s.topics)=="table" then return true end
    local overrides=type(s.sources)=="table" and s.sources[s.profile]
    return type(overrides)=="table" and next(overrides)~=nil
end

function X.resetSources()
    local s=X.settings()
    if X.customSources() then
        s.topics,s.topicSources=nil,nil
        if type(s.sources)=="table" then s.sources[s.profile]=nil end
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

function X.setTopic(id,on)
    if not TOPICS[id] then return end
    local s=X.settings()
    if type(s.topics)~="table" then s.topics={} end
    s.topics[id]=on==true or nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.setAllTopics(on)
    local s=X.settings()
    s.topics={}
    if on then
        for _,id in ipairs(X.TOPICS) do s.topics[id]=true end
    end
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.period()
    local period=X.settings().period
    if type(period)=="table" and type(period.from)=="number" and type(period.to)=="number" and
        period.from>=0 and period.from<=period.to and period.to<4102444800 then
        return period.from,period.to
    end
end

function X.setPeriod(from,to)
    if from~=nil and not (type(from)=="number" and type(to)=="number" and
        from>=0 and from<=to and to<4102444800) then return false end
    X.settings().period=from and {from=from,to=to} or nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
    return true
end

function X.setProfile(id)
    local s=X.settings()
    if PROFILE[id] and id~=s.profile then
        s.profile=id
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

function X.setPseudonymize(on)
    local s=X.settings()
    on=on==true
    if (s.pseudonymize==true)~=on then
        s.pseudonymize=on
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

function X.previewKey()
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    local stats=ns.JournalStats
    return table.concat({tostring(store),store and store.size or 0,store and store.base or 0,
        selectionRevision,tostring(stats and stats.ready),ns.Locale and ns.Locale.lang() or "de"},":")
end

function X.setMultipart(on)
    local s=X.settings()
    on=on==true
    if (s.multipart==true)~=on then
        s.multipart=on
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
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
        "@coverage nennt deaktivierte Datentypen oder Chatkanäle ab diesem Zeitpunkt. optional=off heißt, dass nur Pflichtdaten aufgezeichnet wurden. Ziehe aus fehlenden Ereignissen keine Schlüsse.",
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
        "@coverage lists disabled event types or chat channels from that time. optional=off means only essential events were recorded. Do not draw conclusions from missing events.",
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

local function lineLimit(profile,limit)
    return math.floor(limit*(profile=="complete" and 0.5 or 0.1))
end

local function rowSize(store,row,pseudo)
    local drop=pseudo and X.DROP_FIELDS[row.type]
    local bytes=0
    for _,field in ipairs(store.schemas[row.type].fields) do
        local name=field.name
        if not (drop and drop[name]) and not (row.type=="journal.recording@1" and name=="off") then
            bytes=bytes+X.rawSize(row.fields[name])
        end
    end
    return bytes
end

local function inTimeOrder(a,b)
    return a.at<b.at or (a.at==b.at and a.seq<b.seq)
end

local function coverageLine(row,selected)
    local off={}
    for _,id in ipairs(type(row.fields.off)=="table" and row.fields.off or {}) do
        local kind=type(id)=="string" and id:match("^chat%.message:.+$") and "chat.message" or id
        if selected[kind] then off[#off+1]=id end
    end
    return (row.fields.all==false and " optional=off" or "").." off="..table.concat(off,",")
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

-- Uses the same encoder for measuring a candidate and writing the final export.
-- Without sync the work is spread over frames with C_Timer.
function X.run(options)
    options=options or {}
    local J=ns.ReloadedJournal
    local store=J and J.store
    if not store then return nil,"journal" end
    if X.running or (X.fitting and not options.window) then return nil,"running" end
    local s=X.settings()
    local lang=options.lang or (ns.Locale and ns.Locale.lang()) or "de"
    local fit=options.window
    local from,to=X.period()
    local now=options.now or time()
    local lo,hi=fit and fit.lo or from,fit and fit.hi or math.min(to or now,now)
    local fromSeq,toSeq=fit and fit.fromSeq,fit and fit.toSeq
    local limit=options.limit or X.BYTE_LIMIT
    local profile=s.profile
    local maxLine=options.maxLine or lineLimit(profile,limit)
    local selected=options.selected or X.selection(profile,options.now)
    local omitted,counts={},{}
    local pseudo=s.pseudonymize==true
    local p=options.names or (pseudo and newPseudonyms(lang) or nil)
    if options.names and not options.keepAliases then
        p.guids,p.targets,p.realms={},{},{}
        p.count.guid,p.count.target,p.count.realm=0,0,0
    end
    local w=newWriter()
    local body={}
    local aliases,aliasCount,typeLines={},0,{}
    local rows,lastAt,session,actor=0,nil,nil,nil
    local coverage,people={},{}
    local priorCoverage
    local first,last
    local candidates=options.candidates
    local seq,stop=0,candidates and #candidates or store.size
    local phase=pseudo and not candidates and "names" or "rows"
    local bodyBytes=0
    X.running=true

    local function visible(n) return n>store.base or store.pinned[n] end
    local function inRange(at,index)
        if not at or at>hi or (at==hi and toSeq and index>toSeq) then return false end
        return not lo or at>lo or (at==lo and (not fromSeq or index>=fromSeq))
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
            local meta=profile~="compact" and K.field(key,f.name)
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
        if rowSize(store,row,pseudo)>maxLine then
            local kind=K.kind(key)
            omitted[kind]=(omitted[kind] or 0)+1
            return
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
                if key=="journal.recording@1" and f.name=="off" then v=nil end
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
        local kind=K.kind(key)
        counts[kind]=(counts[kind] or 0)+1
        first=first or at
        last=at
    end

    local function finish()
        if bodyBytes>limit+(options.slack or 0) then return nil,"too-large" end
        local head={X.FORMAT}
        -- the last two lines explain the look of group members and are only useful with such rows
        local help=HELP[lang] or HELP.en
        local looks=false
        for key in pairs(aliases) do looks=looks or X.LOOK_TYPES[K.kind(key)]==true end
        for i,line in ipairs(help) do if looks or i<=#help-2 then head[#head+1]="# "..line end end
        local version=ns.constants and ns.constants.VERSION or "?"
        head[#head+1]="@meta addon="..tostring(version).." created="..iso(options.now or time())
            .." profile="..profile.." period="..iso(lo or first or hi).."…"..iso(hi)
            .." rows="..rows.." types="..aliasCount.." pseudonymized="..(pseudo and "yes" or "no")
        if fit and fit.cut then
            head[#head+1]="@shortened "..(lang=="de" and "Der Export wurde auf einen passenden Teil des gewählten Zeitraums begrenzt (siehe period)."
                or "The export was fitted to part of the selected period (see period).")
        end
        if store.base>0 then
            head[#head+1]="@archived "..store.base.." "..(lang=="de"
                and "ältere Ereignisse sind vom Companion archiviert und nur über dessen Export enthalten"
                or "older events are archived by the Companion and only included in its export")
        end
        local left,skipped={},0
        for kind,n in pairs(omitted) do
            left[#left+1]=kind.."="..n
            skipped=skipped+n
        end
        table.sort(left)
        if #left>0 then
            head[#head+1]="@omitted "..table.concat(left,",").." "..(lang=="de" and "(Größenlimit pro Datensatz im Textexport)"
                or "(text export size limit per record)")
        end
        table.sort(coverage,inTimeOrder)
        if priorCoverage then table.insert(coverage,1,priorCoverage) end
        local said
        for _,c in ipairs(coverage) do
            if c.line~=said then head[#head+1]="@coverage "..iso(c.at)..c.line; said=c.line end
        end
        local players=playerLines(people,p)
        if #players>0 then
            head[#head+1]=lang=="de" and "# @player: Spieler-ID, beobachteter Name, beobachtetes Volk (bei mehreren Werten mit /)."
                or "# @player: player GUID, observed name, observed race (multiple observations separated by /)."
            for _,line in ipairs(players) do head[#head+1]=line end
        end
        local top=table.concat(head,"\n").."\n"..table.concat(typeLines,"\n").."\n@data\n"
        if options.measureOnly then
            -- only the size counts here; joining up to 4 MB for every try cost a 45 ms frame
            local size=#top+math.max(0,lineBytes-1)+6
            if size>limit then return nil,"too-large",size end
            local info={rows=rows,bytes=size,types=aliasCount,from=first,to=last,pseudonymized=pseudo,dictionary=w.dictCount}
            return nil,info
        end
        local text=top..table.concat(body,"\n").."\n@end\n"
        if #text>limit then return nil,"too-large",#text end
        local info={rows=rows,bytes=#text,types=aliasCount,from=first,to=last,pseudonymized=pseudo,
            dictionary=w.dictCount,skipped=skipped,omitted=omitted,counts=counts}
        if ns.Diag and not options.quiet then
            ns.Diag.info("export","AI export rows=%d bytes=%d profile=%s pseudonymized=%s",rows,#text,profile,tostring(pseudo))
        end
        return text,info
    end

    local function fail(reason,bytes)
        X.running=false
        if options.onError then options.onError(reason,bytes) end
        return nil,reason
    end
    local function complete()
        local ok,output,info,bytes=pcall(finish)
        if not ok then return fail(output) end
        if type(info)=="string" then return fail(info,bytes) end
        X.running=false
        if options.onDone then options.onDone(output,info) end
        return output,info
    end

    local ready=segmentGate(store,not options.sync)
    local function step()
        if options.cancelled and options.cancelled() then return true,"changed" end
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
                        local inside=inRange(row.observedAt,index)
                        if row.type=="journal.recording@1" and row.observedAt then
                            local at=row.observedAt
                            if inside or (lo and at<=lo) then
                                local setting={at=at,seq=index,line=coverageLine(row,selected)}
                                if inside then coverage[#coverage+1]=setting
                                elseif not priorCoverage or inTimeOrder(priorCoverage,setting) then priorCoverage=setting end
                            end
                        end
                        local kind=K.kind(row.type)
                        if inside and selected[kind] then
                            emitRow(row)
                            if bodyBytes>limit+(options.slack or 0) then return true end
                        end
                    end
                end
            end
        end
        return false
    end

    if options.sync or not (C_Timer and C_Timer.After) then
        local ok,err=pcall(function()
            local done,reason=step()
            while not done do done,reason=step() end
            return reason
        end)
        if not ok or err then return fail(err) end
        return complete()
    end
    local function tick()
        local ok,done,reason=pcall(step)
        if not ok then fail(done)
        elseif reason then fail(reason)
        elseif done then complete()
        else C_Timer.After(0,tick) end
    end
    C_Timer.After(0,tick)
    return true
end

-- Check the whole selection first. Only the explicit optimize action searches subperiods.
function X.prepare(now,onDone,limit,optimize,multipart)
    if X.running or X.fitting then return nil,"running" end
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    if not store then return nil,"journal" end
    now=now or time()
    local s=X.settings()
    X.lastFit=nil
    local profile,pseudo=s.profile,s.pseudonymize
    local selected=X.selection(profile,now)
    local statsReady=ns.JournalStats and ns.JournalStats.ready
    local revision=selectionRevision
    local from,to=X.period()
    local explicit=to~=nil
    to=math.min(to or now,now)
    local lang=ns.Locale and ns.Locale.lang() or "de"
    limit=limit or X.BYTE_LIMIT
    local maxLine=lineLimit(profile,limit)
    local partNote=lang=="de"
        and "# Mehrteiliger Export. Zähle jeden Teil nur einmal. Nutze pro Teil dieselbe Auswertung und führe die Zwischenergebnisse nach dem letzten Teil zusammen. Fehlt @end, bitte um erneutes Einfügen."
        or "# Multipart export. Count each part once. Use the same analysis for each part and combine the intermediate results after the last part. If @end is missing, ask for that part again."
    local partLimit=limit-#partNote-100
    local names=pseudo and newPseudonyms(lang) or nil
    local estimate=newWriter()
    local timeline,settings={},{}
    local seq,stop,base=0,store.size,store.base
    local async=onDone and C_Timer and C_Timer.After
    local ready=segmentGate(store,async)
    local result,reason
    X.fitting=true

    local function done(window,err)
        X.fitting=false
        X.lastFit=window
        result,reason=window,err
        if onDone then onDone(window,err) end
    end
    local function changed()
        return not ns.ReloadedJournal or ns.ReloadedJournal.store~=store or store.base~=base or store.size<stop
            or (ns.JournalStats and ns.JournalStats.ready)~=statsReady
            or selectionRevision~=revision or s.profile~=profile or s.pseudonymize~=pseudo or (ns.Locale and ns.Locale.lang()~=lang)
    end
    local function weight(row)
        if rowSize(store,row,pseudo)>maxLine then return 0 end
        local drop=pseudo and X.DROP_FIELDS[row.type]
        local bytes,tail=8,0
        for _,field in ipairs(store.schemas[row.type].fields) do
            local name=field.name
            if not (drop and drop[name]) then
                local value=row.fields[name]
                if row.type=="journal.recording@1" and name=="off" then value=nil end
                local size=#estimate.value(value)
                if size==0 then tail=tail+1 else bytes,tail=bytes+tail+size+1,0 end
            end
        end
        return bytes
    end
    local function firstAtOrAfter(list,at,seq)
        local a,b=1,#list+1
        while a<b do
            local m=math.floor((a+b)/2)
            local item=list[m]
            if item.at<at or (item.at==at and seq and item.seq<seq) then a=m+1 else b=m end
        end
        return a
    end
    local function encode(window,callback)
        if changed() then done(nil,"changed"); return end
        local candidates={}
        local first=firstAtOrAfter(timeline,window.lo,window.fromSeq)
        local after=window.toSeq and firstAtOrAfter(timeline,window.hi,window.toSeq+1) or firstAtOrAfter(timeline,window.hi+1)
        for i=first,after-1 do
            candidates[#candidates+1]=timeline[i]
        end
        local start=firstAtOrAfter(settings,window.lo,window.fromSeq)
        local stop=window.toSeq and firstAtOrAfter(settings,window.hi,window.toSeq+1) or firstAtOrAfter(settings,window.hi+1)
        -- Only recording changes can supply context from before the chosen period.
        for i=math.max(1,start-1),stop-1 do
            local item=settings[i]
            if i<start or not selected["journal.recording"] then
                candidates[#candidates+1]=item
            end
        end
        table.sort(candidates,function(a,b) return a.seq<b.seq end)
        X.run({now=now,lang=lang,sync=not async,window=window,limit=multipart and partLimit or limit,
            maxLine=maxLine,names=names,keepAliases=multipart,quiet=multipart,candidates=candidates,selected=selected,cancelled=changed,
            onDone=function(output,info)
                if changed() then done(nil,"changed"); return end
                if info.rows==0 and not multipart then callback(nil,info.skipped>0 and "too-large" or "empty"); return end
                window.rows,window.bytes,window.skipped,window.counts=info.rows,info.bytes,info.skipped,info.counts
                window.omitted=info.omitted
                window.output=output
                callback(window)
            end,
            onError=function(err) if changed() then done(nil,"changed") else callback(nil,err) end end})
    end
    local function split(whole)
        local parts,counts,omitted={},{},{}
        local left,rows,skipped,bytes=1,0,0,0
        local budget=math.max(1,partLimit-1600)
        local weights={[0]=0}
        for i,event in ipairs(timeline) do weights[i]=weights[i-1]+event.bytes end
        local function finishParts()
            if rows==0 then done(nil,skipped>0 and "too-large" or "empty"); return end
            multipartSerial=multipartSerial+1
            for i,part in ipairs(parts) do
                if #parts>1 then
                    local insert=string.format("@part %d/%d batch=%d-%d\n",i,#parts,now,multipartSerial)..partNote.."\n"
                    local start=assert(part.output:find("\n",1,true))
                    part.output=part.output:sub(1,start)..insert..part.output:sub(start+1)
                end
                part.bytes=#part.output
                bytes=bytes+part.bytes
            end
            whole.parts,whole.rows,whole.skipped,whole.bytes,whole.counts=parts,rows,skipped,bytes,counts
            whole.omitted=omitted
            if ns.Diag then ns.Diag.info("export","AI export parts=%d rows=%d bytes=%d profile=%s",#parts,rows,bytes,profile) end
            done(whole)
        end
        local nextPart
        local function try(last)
            local first,tail=timeline[left],timeline[last]
            local window={lo=first.at,hi=tail.at,fromSeq=first.seq,toSeq=tail.seq}
            encode(window,function(part,err)
                if not part then
                    if err=="too-large" and last>left then
                        budget=math.max(1,math.min(budget,(weights[last]-weights[left-1])*0.8))
                        try(math.floor((left+last)/2))
                        return
                    end
                    done(nil,err)
                    return
                end
                parts[#parts+1]=part
                rows,skipped=rows+part.rows,skipped+part.skipped
                for kind,n in pairs(part.counts) do counts[kind]=(counts[kind] or 0)+n end
                for kind,n in pairs(part.omitted) do omitted[kind]=(omitted[kind] or 0)+n end
                -- Calibrate the next guess from the bytes that actually reached the encoder.
                local measured=weights[last]-weights[left-1]
                if measured>0 and last<#timeline then
                    local target=measured*(partLimit*0.94)/part.bytes
                    budget=math.floor((budget+math.max(budget*0.6,math.min(budget*2,target)))/2)
                end
                left=last+1
                if async then async(0,nextPart) end
            end)
        end
        nextPart=function()
            if left>#timeline then finishParts(); return end
            local right=left
            while right<#timeline and weights[right+1]-weights[left-1]<=budget do right=right+1 end
            try(right)
        end
        if async then nextPart()
        else while X.fitting do nextPart() end end
    end
    local function better(a,b)
        return not b or a.hi-a.lo>b.hi-b.lo or (a.hi-a.lo==b.hi-b.lo and a.hi>b.hi)
    end
    local function search()
        local buckets={}
        -- Aggregate each timestamp so a suggested time never hides records from the same second.
        for _,event in ipairs(timeline) do
            if event.bytes>0 then
                local last=buckets[#buckets]
                if not last or last.at~=event.at then
                    last={at=event.at,bytes=0}
                    buckets[#buckets+1]=last
                end
                last.bytes=last.bytes+event.bytes
            end
        end
        local n=#buckets
        if n==0 then done(nil,"too-large"); return end
        local exhaustive=n<=24
        local choices,seen={},{}
        local function add(i,j)
            local key=i..":"..j
            if not seen[key] then
                seen[key]=true
                choices[#choices+1]={lo=buckets[i].at,hi=buckets[j].at,cut=true,i=i,j=j}
            end
        end
        -- A linear sweep at several budget estimates nominates windows throughout the selected time.
        -- Compression and headers depend on the window, so only the real encoder can approve one.
        if exhaustive then
            for i=1,n do for j=i,n do add(i,j) end end
        else
            for _,factor in ipairs({0.52,0.68,0.83,1,1.19,1.48}) do
                local best,left,bytes={},1,0
                local budget=math.max(limit*0.16,(limit-1300)*factor)
                for right,bucket in ipairs(buckets) do
                    bytes=bytes+bucket.bytes
                    while left<right and bytes>budget do bytes=bytes-buckets[left].bytes; left=left+1 end
                    local part=math.min(8,math.floor((right-1)*8/n)+1)
                    local prior=best[part]
                    if not prior or bucket.at-buckets[left].at>=buckets[prior[2]].at-buckets[prior[1]].at then
                        best[part]={left,right}
                    end
                end
                for _,pair in pairs(best) do add(pair[1],pair[2]) end
            end
            add(n,n)
        end
        table.sort(choices,better)
        local best,index=nil,0
        local function refine(side,low,high)
            if low>high then
                if side=="left" then refine("right",best.j+1,n) else done(best) end
                return
            end
            local index=math.floor((low+high)/2)
            local i,j=best.i,best.j
            if side=="left" then i=index else j=index end
            encode({lo=buckets[i].at,hi=buckets[j].at,cut=true,i=i,j=j},function(fit,err)
                if err and err~="too-large" and err~="empty" then done(nil,err); return end
                if fit then best=fit end
                if (fit~=nil)==(side=="left") then refine(side,low,index-1)
                else refine(side,index+1,high) end
            end)
        end
        local function trial()
            index=index+1
            local candidate=choices[index]
            if not candidate then
                if best then refine("left",1,best.i-1) else done(nil,"too-large") end
                return
            end
            encode(candidate,function(fit,err)
                if err and err~="too-large" and err~="empty" then done(nil,err); return end
                if fit and exhaustive then done(fit); return end
                if fit and better(fit,best) then best=fit end
                trial()
            end)
        end
        trial()
    end
    local function finish()
        if #timeline==0 then done(nil,"empty"); return end
        table.sort(timeline,inTimeOrder)
        table.sort(settings,inTimeOrder)
        local whole={lo=from or timeline[1].at,hi=explicit and to or timeline[#timeline].at}
        if multipart then split(whole); return end
        encode(whole,function(fit,err)
            if fit or err~="too-large" or not optimize then done(fit,err); return end
            search()
        end)
    end
    local function collectBatch()
        if changed() then done(nil,"changed"); return true end
        local more=frameBudget(async)
        while seq<stop and more() do
            local i=seq+1
            if i>base or store.pinned[i] then
                if not ready(i) then return false end
                local row=store:Get(i)
                if row then
                    if names then collect(names,row) end
                    local at=row.observedAt
                    if at and at<=to then
                        local isSetting=row.type=="journal.recording@1"
                        local event={at=at,seq=i,coverage=isSetting}
                        if isSetting then settings[#settings+1]=event end
                        if (not from or at>=from) and selected[K.kind(row.type)] then
                            if optimize or multipart then event.bytes=weight(row) end
                            timeline[#timeline+1]=event
                        end
                    end
                end
            end
            seq=i
        end
        if seq<stop then return false end
        finish()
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

function X.optimize(now,onDone,limit)
    local callback=onDone and function(fit,err) onDone(fit,err,fit and fit.output) end
    return X.prepare(now,callback,limit,true)
end

-- Extended export through the Companion: the order is kept in SavedVariables (written by the game
-- at the next reload or logout) and read by the Companion. Nothing leaves the game otherwise.
X.DOWNLOAD="https://github.com/GreenTOASTY/OmniView/releases"
function X.queueJob(now)
    now=now or time()
    local s=X.settings()
    OmniViewDB.exportJobs=type(OmniViewDB.exportJobs)=="table" and OmniViewDB.exportJobs or {}
    local include={}
    for kind in pairs(X.selection(s.profile,now)) do include[#include+1]=kind end
    table.sort(include)
    local from,to=X.period()
    local job={id=tostring(now),created=now,format=X.FORMAT,profile=s.profile,
        types=include,fromAt=from,toAt=to or now,pseudonymize=s.pseudonymize==true,state="open"}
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
