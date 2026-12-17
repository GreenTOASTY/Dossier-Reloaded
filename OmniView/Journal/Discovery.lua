local _,ns=...
-- P5.20 - World and account knowledge the client offers on its own screens: flight master nodes,
-- hearthstone bind location, saved instance lockouts, achievements, /played totals, profession
-- recipes, merchant offers and group loot rolls. Read-only and passive: nothing is requested from
-- the server, no roll, purchase or flight is triggered or hooked. Missing APIs leave no rows.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local D={DELAY=0.5,MAX=512}
ns.DiscoveryJournal=D

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.discovery",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("travel.taxinodes",{"map:int?","names:texts","kinds:texts","xs:ints","ys:ints"})
define("player.bind",{"trigger:text","location:text?"})
define("instance.lockouts",{"names:texts","ids:ints","resets:ints","locked:ints","sizes:ints","difficulties:texts","progress:texts"})
define("achievement.earned",{"id:int","name:text?","points:int?","again:bool?"})
define("achievement.summary",{"points:int?","completed:int?","total:int?"})
define("player.played",{"total:int","level:int?"})
define("profession.recipes",{"skill:text","rank:int?","max:int?","names:texts","kinds:texts","ids:ints"})
define("merchant.offer",{"merchant:text?","npc:int?","items:ints","prices:ints","stacks:ints","available:ints","extended:ints"})
define("loot.roll",{"roll:int","item:text?","itemID:int?","count:int?","quality:int?","bop:bool?","need:bool?","greed:bool?","seconds:int?"})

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

function D.taxi()
    local n=num(read(NumTaxiNodes))
    if not n or n<1 then return end
    local names,kinds,xs,ys={},{},{},{}
    for i=1,math.min(n,D.MAX) do
        names[i]=text(read(TaxiNodeName,i)) or ""
        kinds[i]=text(read(TaxiNodeGetType,i)) or ""
        local x,y=read(TaxiNodePosition,i)
        xs[i]=scaled(x,10000) or 0; ys[i]=scaled(y,10000) or 0
    end
    local map=C_Map and C_Map.GetBestMapForUnit and num(read(C_Map.GetBestMapForUnit,"player"))
    local f={map=map,names=names,kinds=kinds,xs=xs,ys=ys}
    if changed("taxi"..tostring(map),{table.concat(names,","),table.concat(kinds,",")}) then emit("travel.taxinodes",f) end
end

function D.bind(trigger)
    local location=text(read(GetBindLocation))
    if location and changed("bind",{location}) then emit("player.bind",{trigger=trigger,location=location}) end
end

function D.lockouts()
    local n=num(read(GetNumSavedInstances))
    if not n then return end
    local f={names={},ids={},resets={},locked={},sizes={},difficulties={},progress={}}
    local parts={}
    for i=1,math.min(n,D.MAX) do
        local name,id,reset,_,locked,_,_,_,size,difficulty,encounters,done=read(GetSavedInstanceInfo,i)
        f.names[i]=text(name) or ""; f.ids[i]=num(id) or 0; f.resets[i]=num(reset) or 0
        f.locked[i]=locked==true and 1 or 0; f.sizes[i]=num(size) or 0; f.difficulties[i]=text(difficulty) or ""
        f.progress[i]=(num(done) or 0).."/"..(num(encounters) or 0)
        parts[i]=f.names[i]..f.ids[i]..f.locked[i]..f.progress[i]
    end
    if changed("lockouts",parts) then emit("instance.lockouts",f) end
end

function D.achievements()
    local points=num(read(GetTotalAchievementPoints))
    local total,completed=read(GetNumCompletedAchievements)
    total,completed=num(total),num(completed)
    if (points or total) and changed("achsum",{tostring(points),tostring(total),tostring(completed)}) then
        emit("achievement.summary",{points=points,completed=completed,total=total})
    end
end

-- Trade skill window and the classic craft window (enchanting, beast training) share one shape.
local SOURCES={
    {line=function()
        if type(GetTradeSkillLine)=="function" then return read(GetTradeSkillLine) end
        local T=C_TradeSkillUI
        if T and T.GetTradeSkillLine then
            local a,b,c,d=read(T.GetTradeSkillLine)
            if type(a)=="number" then return b,c,d end
            return a,b,c
        end
        local p=T and E.table(read(T.GetBaseProfessionInfo))
        if p then return p.professionName,p.skillLevel,p.maxSkillLevel end
     end,count="GetNumTradeSkills",
     info=function(i) local name,kind=read(GetTradeSkillInfo,i); return name,kind end,
     links={"GetTradeSkillRecipeLink","GetTradeSkillItemLink"}},
    {line=function() return read(GetCraftDisplaySkillLine) end,count="GetNumCrafts",
     info=function(i) local name,_,kind=read(GetCraftInfo,i); return name,kind end,
     links={"GetCraftRecipeLink","GetCraftItemLink"}},
}
local function recipesFrom(src)
    local skill,rank,max=src.line()
    skill=text(skill)
    local n=num(read(_G[src.count]))
    if not skill or skill=="UNKNOWN" or not n then
        if n and ns.NoticeJournal then ns.NoticeJournal.note("recipes-list",{{"count",n},{"skill",tostring(skill)}}) end
        return
    end
    local names,kinds,ids={},{},{}
    for i=1,math.min(n,D.MAX) do
        local name,kind=src.info(i)
        kind=text(kind)
        if kind and kind~="header" and kind~="subheader" then
            names[#names+1]=text(name) or ""; kinds[#kinds+1]=kind
            local id
            for _,fn in ipairs(src.links) do id=id or itemID(read(_G[fn],i)) end
            ids[#ids+1]=id or 0
        end
    end
    if #names>0 and changed("recipes"..skill,{tostring(num(rank)),table.concat(names,","),table.concat(kinds,",")}) then
        emit("profession.recipes",{skill=skill,rank=num(rank),max=num(max),names=names,kinds=kinds,ids=ids})
    end
end
-- Modern profession window (Forever 1.60 has C_TradeSkillUI, no GetTradeSkillLine).
D.DIFFICULTY={[0]="optimal","medium","easy","trivial"}
local function recipesModern()
    local T=C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    -- The real session of 11.12.2026 returned a profession table without professionName: try the other
    -- source, the parent name and the skill line name before giving up.
    local child,base=E.table(read(T.GetChildProfessionInfo)),E.table(read(T.GetBaseProfessionInfo))
    local p=child or base
    local function nameOf(t)
        if not t then return nil end
        for _,k in ipairs({"professionName","parentProfessionName","name"}) do
            local v=text(t[k])
            if v and v~="" then return v end
        end
    end
    local skill=nameOf(child) or nameOf(base)
    if (not skill or skill=="") and T.GetTradeSkillDisplayName then skill=text(read(T.GetTradeSkillDisplayName)) end
    if (not skill or skill=="") and T.GetTradeSkillLine then
        local a,b=read(T.GetTradeSkillLine)
        skill=type(a)=="string" and text(a) or text(b)
    end
    local all=E.table(read(T.GetAllRecipeIDs)) or E.table(read(T.GetFilteredRecipeIDs)) or {}
    if (not skill or skill=="") and p and num(p.professionID) then skill="profession:"..num(p.professionID) end
    if not skill or skill=="" then
        if ns.NoticeJournal then
            local keys={}
            for k,v in pairs(p or {}) do if type(k)=="string" and #keys<24 then keys[#keys+1]=k.."="..type(v) end end
            table.sort(keys)
            ns.NoticeJournal.note("recipes",{{"profession",p and "table" or "nil"},{"ids",#all},{"fields",table.concat(keys,",")}})
        end
        return
    end
    p=p or {}
    local names,kinds,ids={},{},{}
    local infos=0
    for _,id in ipairs(all) do
        local r=E.table(read(T.GetRecipeInfo,id))
        if r then infos=infos+1 end
        if r and r.learned~=false and num(id) and #ids<D.MAX then
            names[#names+1]=text(r.name) or ""; ids[#ids+1]=num(id)
            kinds[#kinds+1]=D.DIFFICULTY[num(r.relativeDifficulty)] or tostring(num(r.relativeDifficulty) or "")
        end
    end
    -- Real session 11.12.2026 01:00: the profession table carried skill level 0. Take the first positive
    -- rank from child, base or the profession list (GetProfessions/GetProfessionInfo by name).
    local rank,max
    for _,t in ipairs({child or {},base or {}}) do
        if not rank and (num(t.skillLevel) or 0)>0 then rank,max=num(t.skillLevel),num(t.maxSkillLevel) end
    end
    if not rank and type(GetProfessions)=="function" and type(GetProfessionInfo)=="function" then
        local list={read(GetProfessions)}
        for i=1,math.min(select("#",read(GetProfessions)),8) do
            local name,_,r,m=read(GetProfessionInfo,list[i])
            if list[i] and text(name)==skill and (num(r) or 0)>0 then rank,max=num(r),num(m) end
        end
    end
    rank,max=rank or num(p.skillLevel),max or num(p.maxSkillLevel)
    if #ids>0 and changed("recipes"..skill,{tostring(rank),table.concat(ids,",")}) then
        emit("profession.recipes",{skill=skill,rank=rank,max=max,names=names,kinds=kinds,ids=ids})
    elseif #ids==0 and ns.NoticeJournal then
        ns.NoticeJournal.note("recipes",{{"profession",skill},{"ids",#all},{"infos",infos}})
    end
end
function D.recipes() recipesModern(); for _,src in ipairs(SOURCES) do recipesFrom(src) end end

function D.merchant()
    local n=num(read(GetMerchantNumItems))
    if not n or n<1 then return end
    local f={items={},prices={},stacks={},available={},extended={}}
    for i=1,math.min(n,D.MAX) do
        local _,_,price,stack,available=read(GetMerchantItemInfo,i)
        -- Forever 1.60: GetMerchantItemInfo returns nothing; C_MerchantFrame.GetItemInfo gives a table.
        local info=not price and C_MerchantFrame and E.table(read(C_MerchantFrame.GetItemInfo,i))
        if info then price,stack,available=info.price,info.stackCount,info.numAvailable end
        local extended=(num(read(GetMerchantItemCostInfo,i)) or 0)>0
        f.items[i]=itemID(read(GetMerchantItemLink,i)) or 0
        f.prices[i]=num(price) or 0; f.stacks[i]=num(stack) or 0
        available=num(available); f.available[i]=available and available>=0 and available or -1
        f.extended[i]=extended==true and 1 or 0
    end
    local guid=text(read(UnitGUID,"npc"))
    if guid and not guid:find("^Player%-") then
        f.merchant=guid; f.npc=tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    end
    local parts={tostring(f.merchant and f.npc)}
    for i=1,#f.items do parts[#parts+1]=f.items[i]..":"..f.prices[i]..":"..f.available[i] end
    if changed("merchant",parts) then emit("merchant.offer",f) end
end

local pending={}
local function later(kind,fn,delay)
    if pending[kind] then return end
    pending[kind]=true
    local run=function() pending[kind]=nil; fn("change") end
    if C_Timer and C_Timer.After then C_Timer.After(delay or D.DELAY,run) else run() end
end

E.on("TAXIMAP_OPENED",function() later("taxi",D.taxi) end)
E.on("HEARTHSTONE_BOUND",function() D.bind("bound") end)
E.on("UPDATE_INSTANCE_INFO",function() later("lockouts",D.lockouts) end)
E.on("ACHIEVEMENT_EARNED",function(id,again)
    id=num(id)
    if not id then return end
    local _,name,points=read(GetAchievementInfo,id)
    emit("achievement.earned",{id=id,name=text(name),points=num(points),again=bool(again)})
    later("achsum",D.achievements)
end)
E.on("TIME_PLAYED_MSG",function(total,level)
    total=num(total)
    if total and changed("played",{tostring(total)}) then emit("player.played",{total=total,level=num(level)}) end
end)
for _,event in ipairs({"TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","CRAFT_SHOW","CRAFT_UPDATE"}) do
    E.on(event,function() later("recipes",D.recipes,1) end)
end
for _,event in ipairs({"MERCHANT_SHOW","MERCHANT_UPDATE"}) do E.on(event,function() later("merchant",D.merchant) end) end
E.on("MERCHANT_CLOSED",function() last.merchant=nil end)
E.on("START_LOOT_ROLL",function(roll,ms)
    roll=num(roll)
    if not roll then return end
    local _,_,count,quality,bop,need,greed=read(GetLootRollItemInfo,roll)
    local link=text(read(GetLootRollItemLink,roll))
    emit("loot.roll",{roll=roll,item=link,itemID=itemID(link),count=num(count),quality=num(quality),bop=bool(bop),
        need=bool(need),greed=bool(greed),seconds=scaled(ms,0.001)})
end)
-- Forever 1.60 opens NPC windows through the interaction manager; TAXIMAP_OPENED did not fire in the
-- real session of 10.12.2026 (TAXIMAP_CLOSED did).
E.on("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",function(kind)
    local T=Enum and Enum.PlayerInteractionType
    kind=num(kind)
    if not (T and kind) then return end
    if kind==T.TaxiNode then later("taxi",D.taxi)
    elseif kind==T.Merchant then later("merchant",D.merchant) end
end)
-- The client fires PLAYER_ENTERING_WORLD before the journal session exists, so the initial state is
-- taken at session start (and again on later world entries).
local function initial(trigger)
    if not (J.active and J.inWorld) then return end
    D.bind(trigger); later("lockouts",D.lockouts); later("achsum",D.achievements,2)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    initial("session-start")
end)
E.on("PLAYER_ENTERING_WORLD",function() initial("enter-world") end)
