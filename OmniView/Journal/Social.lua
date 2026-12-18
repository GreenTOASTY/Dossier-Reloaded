local _,ns=...
-- P5.21 - Social context, kept locally by decision of the owner (10.12.2026, PRIVACY.md): own guild
-- and rank, the guild roster and the character friend list as change journals, and the client's
-- loot system lines (who received which item, need/greed/pass and roll values). Excluded: Battle.net
-- friends (real names, BattleTags, account IDs), guild notes, officer notes, guild message and info
-- text, and every line written by players. Read-only: no roster or friend list is requested.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local S={DELAY=1,MAX_MEMBERS=1000}
ns.SocialJournal=S

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.social",fields)) end
local function emit(kind,f)
    if not kind:find("@") then kind=kind.."@1" end
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind,f,int(read(time))) end
end
define("guild.self",{"guild:text?","rank:text?","rankIndex:int?","realm:text?"})
define("guild.member",{"state:text","name:text","rank:text?","rankIndex:int?","level:int?","class:text?",
    "zone:text?","online:bool?","guid:text?"})
define("friend.member",{"state:text","name:text","level:int?","class:text?","area:text?","online:bool?",
    "note:text?","guid:text?"})
define("loot.message",{"kind:text","player:text?","item:text?","itemID:int?","roll:int?","count:int?"})
-- P5.29: @1 stored the loot history number of "|HlootHistory:%d|h" lines as roll. @2 keeps it as rollID.
assert(J:RegisterType("loot.message@2","omniview.social",{"kind:text","player:text?","item:text?","itemID:int?",
    "roll:int?","count:int?","rollID:int?"}))
-- Block 30 (owner 18.12.2026: "nix redundant, alles klar zugeordnet und nichts verloren"): @3 keeps every loot line
-- completely, also lines no pattern explains (kind "other"), so the generic recorder writes none of them again.
-- Each value is stored once: the line text only when kind and the parts do not give it back exactly (S.lootText),
-- the item ID not at all (it is part of the item link), the line number and GUID as fields and every other value
-- of the event in rest ("\31"-joined like event rows; "\30" = the value stands in a field of this row).
assert(J:RegisterType("loot.message@3","omniview.social",{"kind:text","player:text?","item:text?","roll:int?","count:int?",
    "rollID:int?","itemFirst:bool?","text:text?","line:int?","guid:text?","rest:text?"}))

local function num(v)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v+0.5)
end

-- Rosters as change journals: first sight "seen", then "changed" / "left" against the last snapshot.
local function journal(kind,store,rows)
    for key,row in pairs(rows) do
        local old=store[key]
        local sig=row.sig
        row.sig=nil
        if not old then row.state="seen"; emit(kind,row)
        elseif old~=sig then row.state="changed"; emit(kind,row) end
        rows[key]=sig
    end
    for key in pairs(store) do
        if rows[key]==nil then emit(kind,{state="left",name=key}) end
    end
    for key in pairs(store) do store[key]=nil end
    for key,sig in pairs(rows) do store[key]=sig end
end
local function sig(f,keys)
    local parts={}
    for i,k in ipairs(keys) do parts[i]=tostring(f[k]) end
    return table.concat(parts,"\31")
end

local lastGuild
function S.guildSelf()
    local guild,rank,rankIndex,realm=read(GetGuildInfo,"player")
    local f={guild=text(guild),rank=text(rank),rankIndex=num(rankIndex),realm=text(realm)}
    local key=sig(f,{"guild","rank","rankIndex","realm"})
    if lastGuild~=key then lastGuild=key; emit("guild.self",f) end
end

local members={}
function S.guildRoster()
    if not (read(IsInGuild)==true) or type(GetGuildRosterInfo)~="function" then return end
    local n=num(read(GetNumGuildMembers))
    if not n or n<1 then return end
    local rows={}
    for i=1,math.min(n,S.MAX_MEMBERS) do
        local r={pcall(GetGuildRosterInfo,i)}
        if not r[1] then break end
        local name,rank,rankIndex,level,zone,online,classFile,guid=r[2],r[3],r[4],r[5],r[7],r[10],r[12],r[18]
        name=text(name)
        if name then
            local f={name=name,rank=text(rank),rankIndex=num(rankIndex),level=num(level),class=text(classFile),
                zone=text(zone),online=bool(online),guid=text(guid)}
            f.sig=sig(f,{"rank","rankIndex","level","class","zone","online"})
            rows[name]=f
        end
    end
    journal("guild.member",members,rows)
end

local friends={}
function S.friends()
    local rows={}
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        for i=1,math.min(num(read(C_FriendList.GetNumFriends)) or 0,S.MAX_MEMBERS) do
            local info=read(C_FriendList.GetFriendInfoByIndex,i)
            if type(info)=="table" and text(info.name) then
                local f={name=text(info.name),level=num(info.level),class=text(info.className),area=text(info.area),
                    online=bool(info.connected),note=text(info.notes),guid=text(info.guid)}
                f.sig=sig(f,{"level","class","area","online","note"})
                rows[f.name]=f
            end
        end
    elseif GetNumFriends and GetFriendInfo then
        for i=1,math.min(num(read(GetNumFriends)) or 0,S.MAX_MEMBERS) do
            local name,level,class,area,connected,_,note=read(GetFriendInfo,i)
            name=text(name)
            if name then
                local f={name=name,level=num(level),class=text(class),area=text(area),online=bool(connected),note=text(note)}
                f.sig=sig(f,{"level","class","area","online","note"})
                rows[name]=f
            end
        end
    else
        if ns.NoticeJournal then ns.NoticeJournal.note("friends",{{"api","missing"}}) end
        return
    end
    if next(rows)==nil and ns.NoticeJournal then
        local C=C_FriendList
        ns.NoticeJournal.note("friends",{{"count",tostring(C and C.GetNumFriends and read(C.GetNumFriends))},
            {"online",tostring(C and C.GetNumOnlineFriends and read(C.GetNumOnlineFriends))}})
    end
    journal("friend.member",friends,rows)
end

-- Loot system lines: patterns from the client's own LOOT_* format strings, most specific first.
-- Captures are classified by content: item link, number (roll or count), otherwise a player name.
S.LOOT_FORMATS={"LOOT_ROLL_WON","LOOT_ROLL_YOU_WON","LOOT_ROLL_NEED","LOOT_ROLL_GREED","LOOT_ROLL_PASSED",
    "LOOT_ROLL_DISENCHANT","LOOT_ROLL_NEED_SELF","LOOT_ROLL_GREED_SELF","LOOT_ROLL_PASSED_SELF",
    "LOOT_ROLL_DISENCHANT_SELF","LOOT_ROLL_ROLLED_NEED","LOOT_ROLL_ROLLED_GREED","LOOT_ROLL_ROLLED_DE",
    "LOOT_ROLL_ALL_PASSED","LOOT_ROLL_WON_NO_SPAM_NEED","LOOT_ROLL_WON_NO_SPAM_GREED","LOOT_ROLL_WON_NO_SPAM_DE",
    "LOOT_ITEM","LOOT_ITEM_MULTIPLE","LOOT_ITEM_PUSHED","LOOT_ITEM_PUSHED_MULTIPLE"}
local patterns
local function lootPatterns()
    if patterns then return patterns end
    patterns={}
    for _,name in ipairs(S.LOOT_FORMATS) do
        local format=_G[name]
        if type(format)=="string" and not E.restricted(format) then
            local p=format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
            p=p:gsub("%%%d%%%$s","(.+)"):gsub("%%%d%%%$d","(%%d+)")
            p=p:gsub("%%s","(.+)"):gsub("%%d","(%%d+)")
            table.insert(patterns,{kind=name,pattern="^"..p.."$",length=#format,history=format:find("|HlootHistory",1,true)~=nil})
        end
    end
    table.sort(patterns,function(a,b) return a.length>b.length end)
    return patterns
end
S.lootPatterns=function() patterns=nil; return lootPatterns() end
-- The specifiers of a format in the order they appear ("s" or "d"), positional ones included.
local function slots(format)
    local out={}
    for spec in format:gmatch("%%%d?%$?([sd])") do out[#out+1]=spec end
    return out
end
-- The line a loot.message@3 row stands for: its text, or the client format of its kind filled with its parts
-- in the order of the line (numbers: loot history number, then roll or count; texts: player and item).
function S.lootText(f)
    if f.text then return f.text end
    local format=_G[f.kind]
    if type(format)~="string" then return nil end
    local nums,texts={},{}
    if f.rollID then nums[#nums+1]=f.rollID end
    if f.roll then nums[#nums+1]=f.roll end
    if f.count then nums[#nums+1]=f.count end
    if f.itemFirst then texts={f.item,f.player} else texts={f.player,f.item} end
    local ni,ti=0,0
    local ok=true
    local line=format:gsub("%%%d?%$?([sd])",function(spec)
        local v
        if spec=="d" then ni=ni+1; v=nums[ni] else
            repeat ti=ti+1; v=texts[ti] until v~=nil or ti>=2
        end
        if v==nil then ok=false; return "" end
        return tostring(v)
    end)
    return ok and line or nil
end
local function argText(v)
    if E.restricted(v) then return "<secret>" end
    if v==nil then return "<nil>" end
    return tostring(v)
end
S.LOOT_LINE,S.LOOT_GUID=11,12   -- positions of lineID and guid in CHAT_MSG_LOOT
S.lastLoot=nil                  -- the event values the last loot.message@3 row keeps (checked by EventStream)
E.on("CHAT_MSG_LOOT",function(...)
    local n=select("#",...)
    local message=...
    S.lastLoot=nil
    if type(message)~="string" or E.restricted(message) then return end
    for i=2,n do if E.restricted((select(i,...))) then return end end
    local f={kind="other"}
    for _,p in ipairs(lootPatterns()) do
        local caps={message:match(p.pattern)}
        if #caps>0 then
            f.kind=p.kind
            local firstText
            for _,c in ipairs(caps) do
                if c:find("|H") then f.item=c; firstText=firstText or "item"
                elseif tonumber(c) then
                    if p.history and not f.rollID then f.rollID=tonumber(c)
                    elseif p.kind:find("MULTIPLE") then f.count=tonumber(c) else f.roll=tonumber(c) end
                elseif not f.player then f.player=c; firstText=firstText or "player" end
            end
            if f.item and f.player and firstText=="item" then f.itemFirst=true end
            break
        end
    end
    if S.lootText(f)~=message then f.text=message end
    local rest={}
    for i=2,n do
        local v=select(i,...)
        if i==S.LOOT_LINE and int(v) and tostring(int(v))==tostring(v) then f.line=int(v); v="\30"
        elseif i==S.LOOT_GUID and type(v)=="string" and v~="" then f.guid=v; v="\30"
        elseif i==2 and f.player and v==f.player then v="\30" end
        rest[#rest+1]=v=="\30" and v or argText(v)
    end
    if #rest>0 then f.rest=table.concat(rest,"\31") end
    if emit("loot.message@3",f) then S.lastLoot=message end
end)

local pending={}
local function later(kind,fn)
    if pending[kind] then return end
    pending[kind]=true
    local run=function() pending[kind]=nil; fn() end
    if C_Timer and C_Timer.After then C_Timer.After(S.DELAY,run) else run() end
end
E.on("GUILD_ROSTER_UPDATE",function() later("roster",S.guildRoster) end)
E.on("PLAYER_GUILD_UPDATE",function() later("guild",S.guildSelf) end)
E.on("FRIENDLIST_UPDATE",function() later("friends",S.friends) end)
-- PLAYER_ENTERING_WORLD precedes the journal session; the initial state is taken at session start.
local function initial()
    if not (J.active and J.inWorld) then return end
    later("guild",S.guildSelf); later("roster",S.guildRoster); later("friends",S.friends)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    lastGuild=nil
    for k in pairs(members) do members[k]=nil end
    for k in pairs(friends) do friends[k]=nil end
    initial()
end)
E.on("PLAYER_ENTERING_WORLD",initial)
