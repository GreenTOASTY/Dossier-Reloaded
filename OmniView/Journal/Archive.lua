local _,ns=...
-- P5.25 - Full archive of what the client keeps about the character and shows on its own screens:
-- every achievement with its earned date, criteria progress, all statistics, exact unlock moments of
-- collections (mounts, pets, toys, appearances, titles), the active title, own macros, the ignore list,
-- results of the player's own /who searches and inspections, rare/treasure markers (vignettes), auction
-- house pages the player looked at, and the realm clock. Read-only: the auction house and /who are never
-- triggered, only their results are read once shown. Since 0.2.15 (R4-48) OmniView inspects group members
-- itself out of combat (A.ownInspect below).
-- The client exposes no weather API; the realm clock (day/night) is the nearest available value.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local A={DELAY=1,ACHIEVEMENT_DELAY=8,CHUNK=512,MAX_AUCTIONS=500,
    SCAN_MAX=70000,SCAN_STEP=2000,SCAN_PAUSE=0.05,STATISTIC_FLAG=1}
ns.ArchiveJournal=A

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.archive",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("achievement.list",{"part:int","ids:ints","names:texts","points:ints","done:ints","dates:texts","categories:ints"})
define("achievement.criteria",{"achievement:int","names:texts","done:ints","quantity:ints","required:ints"})
define("statistic.list",{"part:int","ids:ints","names:texts","values:texts"})
define("collection.unlock",{"kind:text","id:int?","guid:text?","removed:bool?","appearance:int?","item:int?",
    "category:int?","name:text?"})
define("player.title",{"title:int?","name:text?"})
define("character.macros",{"names:texts","icons:texts","bodies:texts","perCharacter:ints"})
define("ignore.list",{"names:texts"})
define("who.result",{"total:int?","names:texts","levels:ints","races:texts","classes:texts","guilds:texts","zones:texts"})
define("inspect.gear",{"guid:text","name:text?","slots:ints","links:texts"})
-- E31: visible look of the inspected player: body, and per slot the shown appearance and weapon illusion
define("inspect.look",{"guid:text","race:text?","sex:int?","class:int?","slots:ints","sources:ints","illusions:ints"})
define("world.vignette",{"key:text","id:int?","name:text?","map:int?","x:int?","y:int?","atlas:text?","object:text?"})
define("auction.seen",{"source:text","items:ints","counts:ints","bids:ints","buyouts:ints","sellers:texts","total:int?"})
define("world.clock",{"trigger:text","hour:int?","minute:int?","server:int?"})

local function scaled(v,scale)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v*(scale or 1)+0.5)
end
-- One value only: a second return value of read(...) must never become the scale (P5.29:
-- GetCategoryNumAchievements returned count and completed, the product was used as count).
local function num(v) return scaled(v) end
local function itemID(link)
    link=text(link)
    return link and tonumber(link:match("|H%a+:(%d+)")) or nil
end
local last={}
local function changed(kind,parts)
    local key=table.concat(parts,"\31")
    if last[kind]==key then return false end
    last[kind]=key
    return true
end
local pending={}
local function later(kind,fn,delay,...)
    if pending[kind] then return end
    pending[kind]=true
    local n,args=select("#",...),{...}
    local run=function() pending[kind]=nil; fn(unpack(args,1,n)) end
    if C_Timer and C_Timer.After then C_Timer.After(delay or A.DELAY,run) else run() end
end
-- Raw call for functions with more than the 12 values E.read passes on (WoW runs Lua 5.1:
-- no table.pack/table.unpack).
local function rest(ok,...) if ok then return {...} end return {} end
local function raw(fn,...)
    if type(fn)~="function" then return {} end
    return rest(pcall(fn,...))
end
local function chunks(kind,lists,count)
    local part=1
    repeat
        local f={part=part}
        for field,list in pairs(lists) do
            local c={}
            for i=(part-1)*A.CHUNK+1,math.min(count,part*A.CHUNK) do c[#c+1]=list[i] end
            f[field]=c
        end
        emit(kind,f)
        part=part+1
    until (part-1)*A.CHUNK>=count
end

-- Achievements: every one with points, completion and earned date; criteria of open ones.
local function categoryAchievements(categories,withState,extra)
    local r={ids={},names={},points={},done={},dates={},categories={}}
    local seen={}
    local function add(category,id,name,points,completed,month,day,year)
        id=num(id)
        if id and not seen[id] and #r.ids<20000 then
            seen[id]=true
            r.ids[#r.ids+1]=id; r.names[#r.names+1]=text(name) or ""; r.categories[#r.categories+1]=category
            if withState then
                r.points[#r.points+1]=num(points) or 0; r.done[#r.done+1]=completed==true and 1 or 0
                local y,m,d=num(year),num(month),num(day)
                r.dates[#r.dates+1]=(completed==true and y and m and d) and string.format("%04d-%02d-%02d",y<100 and 2000+y or y,m,d) or ""
            end
            return id
        end
    end
    for _,category in ipairs(categories or {}) do
        category=num(category)
        for i=1,math.min(category and num(read(GetCategoryNumAchievements,category,true)) or 0,2000) do
            local id=add(category,read(GetAchievementInfo,category,i))
            -- Achievement chains (Level 10 -> 20 -> ...) list only one step per category entry.
            for _,step in ipairs({GetPreviousAchievement,GetNextAchievement}) do
                local nextID,guard=id,0
                while nextID and type(step)=="function" and guard<50 do
                    guard=guard+1
                    nextID=num(read(step,nextID))
                    if not nextID or seen[nextID] then break end
                    add(category,read(GetAchievementInfo,nextID))
                end
            end
        end
    end
    for _,e in ipairs(extra or {}) do add(e[2],read(GetAchievementInfo,e[1])) end
    return r
end

-- P5.29: in the real session of 11.12.2026 the categories listed 52 of 111 achievements and no single
-- statistic (26 statistic categories, all empty). Once per UI load the client's achievement table is
-- read by ID in small steps (A.SCAN_STEP per frame pause): local client data, nothing is requested.
local found
local scanning=false
local function classify(into,id,ok,a1,a2,_,_,_,_,_,_,flags,_,_,_,_,_,isStatistic)
    if not ok or num(a1)~=id or not text(a2) then return end
    local statistic=isStatistic==true or (num(flags) or 0)%(A.STATISTIC_FLAG*2)>=A.STATISTIC_FLAG
    local category=type(GetAchievementCategory)=="function" and num(read(GetAchievementCategory,id)) or 0
    local list=statistic and into.stat or into.ach
    list[#list+1]={id,category}
end
function A.scan()
    if found or scanning or type(GetAchievementInfo)~="function" then return end
    scanning=true
    local result={ach={},stat={}}
    local id=0
    local step
    step=function()
        local stop=math.min(id+A.SCAN_STEP,A.SCAN_MAX)
        for i=id+1,stop do classify(result,i,pcall(GetAchievementInfo,i)) end
        id=stop
        if id<A.SCAN_MAX then
            if C_Timer and C_Timer.After then C_Timer.After(A.SCAN_PAUSE,step) else step() end
            return
        end
        found,scanning=result,false
        if ns.NoticeJournal then
            ns.NoticeJournal.note("achievement-scan",{{"achievements",#result.ach},{"statistics",#result.stat}})
        end
        A.achievements(); A.statistics()
    end
    step()
end
A.resetScan=function() found,scanning=nil,false end
function A.achievements()
    if type(GetCategoryList)~="function" or type(GetAchievementInfo)~="function" then return end
    local r=categoryAchievements(E.table(read(GetCategoryList)),true,found and found.ach)
    local total=num(read(GetNumCompletedAchievements))
    if not found and (not total or #r.ids<total) then
        later("scan",A.scan,2)
        if found then return end -- scanned at once (no timer): the complete list is already written
    end
    if #r.ids>0 and changed("achievements",{table.concat(r.ids,","),table.concat(r.done,""),table.concat(r.dates,",")}) then
        chunks("achievement.list",r,#r.ids)
    end
    for i,id in ipairs(r.ids) do
        if r.done[i]==0 and type(GetAchievementNumCriteria)=="function" then
            local f={achievement=id,names={},done={},quantity={},required={}}
            for c=1,math.min(num(read(GetAchievementNumCriteria,id)) or 0,64) do
                local name,_,completed,quantity,required=read(GetAchievementCriteriaInfo,id,c)
                f.names[#f.names+1]=text(name) or ""; f.done[#f.done+1]=completed==true and 1 or 0
                f.quantity[#f.quantity+1]=num(quantity) or 0; f.required[#f.required+1]=num(required) or 0
            end
            if #f.names>0 and changed("criteria"..id,{table.concat(f.done,""),table.concat(f.quantity,",")}) then
                emit("achievement.criteria",f)
            end
        end
    end
end
function A.statistics()
    if type(GetStatisticsCategoryList)~="function" or type(GetStatistic)~="function" then
        if ns.NoticeJournal then ns.NoticeJournal.note("statistics",{{"list",type(GetStatisticsCategoryList)},{"value",type(GetStatistic)}}) end
        return
    end
    local cats=E.table(read(GetStatisticsCategoryList))
    local r=categoryAchievements(cats,false,found and found.stat)
    if #r.ids==0 and not found then later("scan",A.scan,2) end
    if #r.ids==0 and found and ns.NoticeJournal then ns.NoticeJournal.note("statistics",{{"categories",cats and #cats or -1}}) end
    local values={}
    for i,id in ipairs(r.ids) do values[i]=text(read(GetStatistic,id)) or "" end
    if #r.ids>0 and changed("statistics",{table.concat(r.ids,","),table.concat(values,"\30")}) then
        chunks("statistic.list",{ids=r.ids,names=r.names,values=values},#r.ids)
    end
end

-- Exact unlock moments as the client announces them.
local function unlock(kind,f) f.kind=kind; emit("collection.unlock",f) end
E.on("NEW_MOUNT_ADDED",function(id) unlock("mount",{id=num(id)}) end)
E.on("NEW_TOY_ADDED",function(id) unlock("toy",{id=num(id),item=num(id)}) end)
E.on("NEW_PET_ADDED",function(guid)
    guid=text(guid)
    local species=guid and C_PetJournal and num(read(C_PetJournal.GetPetInfoByPetID,guid))
    unlock("pet",{id=species,guid=guid})
end)
E.on("NEW_TITLE_EARNED",function(title)
    unlock("title",{id=num(title),name=type(title)=="string" and text(title) or nil}); later("title",A.title)
end)
E.on("OLD_TITLE_LOST",function(title)
    unlock("title",{id=num(title),name=type(title)=="string" and text(title) or nil,removed=true}); later("title",A.title)
end)
E.on("HEIRLOOMS_UPDATED",function(item,kind)
    if num(item) and (kind=="NEW" or kind==nil) then unlock("heirloom",{id=num(item),item=num(item)}) end
end)
local function source(id,removed)
    id=num(id)
    if not id then return end
    local s=C_TransmogCollection and C_TransmogCollection.GetSourceInfo and E.table(read(C_TransmogCollection.GetSourceInfo,id))
    unlock("appearance",{id=id,removed=removed or nil,appearance=s and num(s.visualID),item=s and num(s.itemID),
        category=s and num(s.categoryID),name=s and text(s.name)})
end
E.on("TRANSMOG_COLLECTION_SOURCE_ADDED",function(id) source(id) end)
E.on("TRANSMOG_COLLECTION_SOURCE_REMOVED",function(id) source(id,true) end)
E.on("ACHIEVEMENT_EARNED",function() later("achievements",A.achievements,A.DELAY) end)
E.on("CRITERIA_UPDATE",function() later("achievements",A.achievements,10) end)
E.on("CRITERIA_EARNED",function() later("achievements",A.achievements,2) end)

function A.title()
    if type(GetCurrentTitle)~="function" then return end
    local index=num(read(GetCurrentTitle))
    local name=index and index>0 and text(read(GetTitleName,index)) or nil
    if changed("title",{tostring(index),tostring(name)}) then emit("player.title",{title=index,name=name}) end
end
E.on("KNOWN_TITLES_UPDATE",function() later("title",A.title) end)

-- Own macros (name, icon, text). They are the player's own configuration; exports drop the text.
function A.macros()
    if type(GetNumMacros)~="function" or type(GetMacroInfo)~="function" then return end
    local global,perChar=read(GetNumMacros)
    local f={names={},icons={},bodies={},perCharacter={}}
    local function add(i,char)
        local name,icon,body=read(GetMacroInfo,i)
        name=text(name)
        if name then
            f.names[#f.names+1]=name; f.icons[#f.icons+1]=tostring(num(icon) or text(icon) or "")
            f.bodies[#f.bodies+1]=(text(body) or ""):sub(1,1024); f.perCharacter[#f.perCharacter+1]=char
        end
    end
    for i=1,math.min(num(global) or 0,120) do add(i,0) end
    local base=num(MAX_ACCOUNT_MACROS) or 120
    for i=1,math.min(num(perChar) or 0,30) do add(base+i,1) end
    if changed("macros",{table.concat(f.names,"\30"),table.concat(f.bodies,"\30"),table.concat(f.icons,",")}) then
        emit("character.macros",f)
    end
end
E.on("UPDATE_MACROS",function() later("macros",A.macros,2) end)

function A.ignores()
    local F=C_FriendList
    local count=F and F.GetNumIgnores and num(read(F.GetNumIgnores)) or num(read(GetNumIgnores))
    if not count then return end
    local names={}
    for i=1,math.min(count,100) do
        local name=text(read(F and F.GetIgnoreName or GetIgnoreName,i))
        if name then names[#names+1]=name end
    end
    table.sort(names)
    if changed("ignores",{table.concat(names,",")}) then emit("ignore.list",{names=names}) end
end
E.on("IGNORELIST_UPDATE",function() later("ignores",A.ignores) end)

-- Results of the player's own /who search (public character data shown by the client).
function A.who()
    local F=C_FriendList
    if not (F and F.GetNumWhoResults and F.GetWhoInfo) then return end
    local n,total=read(F.GetNumWhoResults)
    local f={total=num(total),names={},levels={},races={},classes={},guilds={},zones={}}
    for i=1,math.min(num(n) or 0,50) do
        local w=E.table(read(F.GetWhoInfo,i))
        local name=w and text(w.fullName)
        if name then
            f.names[#f.names+1]=name; f.levels[#f.levels+1]=num(w.level) or 0; f.races[#f.races+1]=text(w.raceStr) or ""
            f.classes[#f.classes+1]=text(w.filename) or text(w.classStr) or ""; f.guilds[#f.guilds+1]=text(w.fullGuildName) or ""
            f.zones[#f.zones+1]=text(w.area) or ""
        end
    end
    if #f.names>0 and changed("who",{table.concat(f.names,","),table.concat(f.zones,",")}) then emit("who.result",f) end
end
E.on("WHO_LIST_UPDATE",function() later("who",A.who,0.2) end)

-- Gear of a player the user inspected (only once the client delivered INSPECT_READY).
A.UNITS={"target","mouseover","focus","party1","party2","party3","party4"}
function A.inspect(guid)
    guid=text(guid)
    if not guid then return end
    local unit
    for _,u in ipairs(A.UNITS) do if text(read(UnitGUID,u))==guid then unit=u; break end end
    if not unit then
        for i=1,40 do if text(read(UnitGUID,"raid"..i))==guid then unit="raid"..i; break end end
    end
    if not unit then return end
    local f={guid=guid,name=text(read(UnitName,unit)),slots={},links={}}
    for slot=1,19 do
        local link=text(read(GetInventoryItemLink,unit,slot))
        if link then f.slots[#f.slots+1]=slot; f.links[#f.links+1]=link end
    end
    if #f.slots>0 and changed("inspect"..guid,f.links) then emit("inspect.gear",f) end
    A.inspectLook(unit,guid)
end
function A.inspectLook(unit,guid)
    local _,race=read(UnitRace,unit)
    local _,_,class=read(UnitClass,unit)
    local f={guid=guid,race=text(race),sex=int(read(UnitSex,unit)),class=int(class),slots={},sources={},illusions={}}
    local T=C_TransmogCollection
    local list=T and E.table(read(T.GetInspectItemTransmogInfoList))
    for slot=1,19 do
        local info=list and E.table(list[slot])
        local source=info and int(info.appearanceID)
        if source and source>0 then
            f.slots[#f.slots+1]=slot; f.sources[#f.sources+1]=source; f.illusions[#f.illusions+1]=int(info.illusionID) or 0
        end
    end
    if (f.race or #f.slots>0) and changed("look"..guid,{f.race or "",f.sex or 0,table.concat(f.sources,","),table.concat(f.illusions,",")}) then
        emit("inspect.look",f)
    end
end
E.on("INSPECT_READY",function(guid)
    if A.ownInspect then A.ownInspect.ready(guid) end
    later("inspect"..tostring(guid),A.inspect,0.2,guid)
end)

-- R4-48/R4-49 (owner 13.12.2026: "selbst inspizieren", "alles erfassen"): OmniView inspects group members
-- itself to know what they wore in a run. NotifyInspect is an open client function for add-ons; it is only
-- called out of combat, one member every few seconds, never while the player has the inspect window open,
-- and once per member and instance visit. The gear itself is recorded by A.inspect like any inspection.
-- R4-148 l (owner 17.12.2026, twice "Ihr macht das zu schnell" on a crowded bank roof, one second after a
-- group change): the server limits inspections for the whole client, other add-ons included. OmniView now
-- waits CALM seconds after a group change and FOREIGN seconds after an inspection it did not ask for, and
-- pauses BACKOFF seconds after the server's "too fast" message.
local O={GAP=6,RETRY=30,TICK=2,CALM=10,FOREIGN=10,BACKOFF=60,THROTTLE_ID=543}
A.ownInspect=O
O.done,O.asked,O.last,O.quietUntil={},{},0,0
local function now() return read(GetTime) or 0 end
function O.hold(seconds)
    local t=now()+seconds
    if t>O.quietUntil then O.quietUntil=t end
end
function O.throttled(id,message)
    if tonumber(id)==O.THROTTLE_ID then return true end
    if type(message)~="string" then return false end
    for _,key in ipairs({"ERR_GENERIC_THROTTLE","ERR_INSPECT_THROTTLED","SPELL_FAILED_CUSTOM_ERROR_THROTTLE"}) do
        local g=rawget(_G,key)
        if type(g)=="string" and g~="" and message==g then return true end
    end
    return false
end
E.on("GROUP_ROSTER_UPDATE",function() O.hold(O.CALM) end)
O.throttledUntil=0
E.on("UI_ERROR_MESSAGE",function(id,message)
    if O.throttled(id,message) then O.hold(O.BACKOFF); O.throttledUntil=now()+O.BACKOFF end
end)
local function place()
    local name,kind,_,_,_,_,_,id=read(GetInstanceInfo)
    return tostring(id or name or "world")..":"..tostring(kind or "")
end
function O.allowed()
    if read(InCombatLockdown)==true or read(UnitAffectingCombat,"player")==true then return false end
    if InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() then return false end
    if ns.Recording and ns.Recording.enabled and not ns.Recording.enabled("inspect.gear@1") then return false end
    return type(NotifyInspect)=="function" and type(CanInspect)=="function"
end
function O.candidate()
    -- S07 (owner: "letztes Target"): a targeted player once per session, the same way as group members
    if read(UnitIsPlayer,"target")==true then
        local guid=text(read(UnitGUID,"target"))
        if guid and guid~=text(read(UnitGUID,"player")) and not O.done[guid] and (now()-(O.asked[guid] or -1e9))>=O.RETRY
            and read(CanInspect,"target")==true
            and (type(CheckInteractDistance)~="function" or read(CheckInteractDistance,"target",1)==true) then
            return "target",guid
        end
    end
    local n=int(read(GetNumGroupMembers)) or 0
    if n<=1 then return nil end
    local raid=read(IsInRaid)==true
    local prefix,count=raid and "raid" or "party",raid and n or n-1
    local here=place()
    local me=text(read(UnitGUID,"player"))
    for i=1,math.min(count,40) do
        local unit=prefix..i
        local guid=text(read(UnitGUID,unit))
        if guid and guid~=me and O.done[guid]~=here and (now()-(O.asked[guid] or -1e9))>=O.RETRY
            and read(UnitIsConnected,unit)==true and read(CanInspect,unit)==true
            and (type(CheckInteractDistance)~="function" or read(CheckInteractDistance,unit,1)==true) then
            return unit,guid
        end
    end
end
function O.step()
    if not (J.active and O.allowed()) or now()-O.last<O.GAP or now()<O.quietUntil then return end
    local unit,guid=O.candidate()
    if not unit then return end
    O.last=now(); O.asked[guid]=now(); O.mine=guid
    read(NotifyInspect,unit)
end
function O.ready(guid)
    guid=text(guid)
    if not guid then return end
    O.done[guid]=place()
    -- someone else (the player or another add-on) inspected: leave the server some room
    if O.mine~=guid then O.hold(O.FOREIGN) end
    if O.mine==guid then
        O.mine=nil
        -- the gear is read in A.inspect shortly after; release the inspection afterwards unless the
        -- player opened the inspect window in between
        local function release()
            if type(ClearInspectPlayer)=="function" and not (InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown()) then
                read(ClearInspectPlayer)
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(1,release) end
    end
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(O.TICK,function() O.step() end) end

-- Rare, treasure and event markers the client shows (vignettes); once per marker and session.
function A.vignettes()
    local V,M=C_VignetteInfo,C_Map
    if not (V and V.GetVignettes and V.GetVignetteInfo) then return end
    local map=M and M.GetBestMapForUnit and num(read(M.GetBestMapForUnit,"player"))
    for _,key in ipairs(E.table(read(V.GetVignettes)) or {}) do
        key=text(key)
        if key and changed("vignette"..key,{"1"}) then
            local v=E.table(read(V.GetVignetteInfo,key))
            if v then
                local x,y
                local pos=map and V.GetVignettePosition and read(V.GetVignettePosition,key,map)
                if type(pos)=="table" then
                    local px,py=pos.x,pos.y
                    if pos.GetXY then px,py=read(pos.GetXY,pos) end
                    x,y=scaled(px,10000),scaled(py,10000)
                end
                emit("world.vignette",{key=key,id=num(v.vignetteID),name=text(v.name),map=map,x=x,y=y,
                    atlas=text(v.atlasName),object=text(v.objectGUID)})
            end
        end
    end
end
for _,event in ipairs({"VIGNETTES_UPDATED","VIGNETTE_MINIMAP_UPDATED"}) do
    E.on(event,function() later("vignettes",A.vignettes,0.5) end)
end

-- Auction house pages the player opened: classic list, modern browse and search results.
local function auctionRows(source,f)
    if #f.items>0 and changed("auction"..source,{table.concat(f.items,","),table.concat(f.buyouts,","),table.concat(f.counts,",")}) then
        f.source=source; emit("auction.seen",f)
    end
end
function A.auctionList()
    if type(GetNumAuctionItems)~="function" then return end
    local n,total=read(GetNumAuctionItems,"list")
    local f={total=num(total),items={},counts={},bids={},buyouts={},sellers={}}
    for i=1,math.min(num(n) or 0,A.MAX_AUCTIONS) do
        local r=raw(GetAuctionItemInfo,"list",i)
        local id=num(r[17])
        if id then
            f.items[#f.items+1]=id; f.counts[#f.counts+1]=num(r[3]) or 0; f.bids[#f.bids+1]=num(r[8]) or 0
            f.buyouts[#f.buyouts+1]=num(r[10]) or 0; f.sellers[#f.sellers+1]=text(r[14]) or ""
        end
    end
    auctionRows("list",f)
end
function A.auctionBrowse()
    local H=C_AuctionHouse
    if not (H and H.GetBrowseResults) then return end
    local f={items={},counts={},bids={},buyouts={},sellers={}}
    for _,r in ipairs(E.table(read(H.GetBrowseResults)) or {}) do
        local key=type(r)=="table" and E.table(r.itemKey)
        if key and num(key.itemID) and #f.items<A.MAX_AUCTIONS then
            f.items[#f.items+1]=num(key.itemID); f.counts[#f.counts+1]=num(r.totalQuantity) or 0
            f.bids[#f.bids+1]=0; f.buyouts[#f.buyouts+1]=num(r.minPrice) or 0; f.sellers[#f.sellers+1]=""
        end
    end
    auctionRows("browse",f)
end
function A.auctionCommodity(id)
    local H=C_AuctionHouse
    id=num(id)
    if not (id and H and H.GetNumCommoditySearchResults and H.GetCommoditySearchResultInfo) then return end
    local f={items={},counts={},bids={},buyouts={},sellers={}}
    for i=1,math.min(num(read(H.GetNumCommoditySearchResults,id)) or 0,A.MAX_AUCTIONS) do
        local r=E.table(read(H.GetCommoditySearchResultInfo,id,i))
        if r then
            f.items[#f.items+1]=id; f.counts[#f.counts+1]=num(r.quantity) or 0; f.bids[#f.bids+1]=0
            f.buyouts[#f.buyouts+1]=num(r.unitPrice) or 0; f.sellers[#f.sellers+1]=""
        end
    end
    auctionRows("commodity"..id,f)
end
E.on("AUCTION_ITEM_LIST_UPDATE",function() later("auctionList",A.auctionList,0.3) end)
E.on("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",function() later("auctionBrowse",A.auctionBrowse,0.3) end)
E.on("COMMODITY_SEARCH_RESULTS_UPDATED",function(id) later("commodity"..tostring(id),A.auctionCommodity,0.3,id) end)

-- Realm clock (day/night); the client has no weather API.
function A.clock(trigger)
    local hour,minute=read(GetGameTime)
    hour,minute=num(hour),num(minute)
    if hour and changed("clock",{tostring(hour)}) then
        emit("world.clock",{trigger=trigger or "change",hour=hour,minute=minute,server=num(read(GetServerTime))})
    end
end
E.on("ZONE_CHANGED_NEW_AREA",function() A.clock("zone") end)
E.on("PLAYER_REGEN_ENABLED",function() A.clock("combat-end") end)

local function initial(trigger)
    if not (J.active and J.inWorld) then return end
    A.clock(trigger); later("title",A.title); later("macros",A.macros,3); later("ignores",A.ignores,3)
    later("achievements",A.achievements,A.ACHIEVEMENT_DELAY); later("statistics",A.statistics,A.ACHIEVEMENT_DELAY+2)
    later("vignettes",A.vignettes,2)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    initial("session-start")
end)
E.on("PLAYER_ENTERING_WORLD",function() initial("enter-world") end)
