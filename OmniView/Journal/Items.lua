local _, ns = ...
local E, runtime = ns.Economy, ns.ReloadedJournal
local I = {variants={}, details={}, seen={}}
ns.ItemJournal = I
local int, text, read = E.int, E.text, E.read

function I.define(kind, fields)
    assert(runtime:RegisterType("item."..kind.."@1","omniview.items",fields))
end
function I.emit(kind, fields)
    if runtime.active and not runtime.loggingOut then
        return runtime:Emit("item."..kind.."@1",fields,int(read(time)))
    end
end
I.define("variant",{"string:text","link:text","itemID:int","enchant:int?","suffix:int?"})
I.define("detail",{"variant:ref","previous:ref?","build:text","locale:text?","name:text","quality:int?",
    "level:int?","requiredLevel:int?","class:int?","subclass:int?","equip:text?","stack:int?","bind:int?",
    "sell:int?","stats:texts?","effects:texts?"})
I.define("sample",{"scope:text","container:int","size:int","mode:text","previous:ref?","slots:ints",
    "variants:ints","counts:ints","guids:texts","bound:ints"})
I.define("batch",{"samples:refs","trigger:text","contexts:refs?","action:ref?","map:int?"})
I.define("coverage",{"scope:text","container:int?","reason:text"})
I.define("scanperf",{"calls:int","totalUs:int","maxUs:int","over2ms:int"})
I.define("wealth",{"stat:int","value:text","label:text?","trigger:text"})

function I.index(seq, kind, store)
    if kind=="item.variant@1" then I.variants[store:Get(seq).fields.string]=seq
    elseif kind=="item.detail@1" then I.details[store:Get(seq).fields.variant]=seq end
end

local restricted=E.restricted
I.restricted=restricted

local function equipmentEffects(link)
    local kinds=Enum and Enum.TooltipDataLineType
    if not kinds or not C_TooltipInfo then return end
    local data=E.table(read(C_TooltipInfo.GetHyperlink,link))
    local lines=data and E.table(data.lines)
    if not lines then return end
    local effects={}
    for i=1,math.min(#lines,100) do
        local row=E.table(lines[i])
        local kind=row and int(row.type)
        if kind and (kind==kinds.ItemSpellTriggerOnEquip or kind==kinds.ItemSpellTriggerOnUse
                or kind==kinds.ItemSpellTriggerOnProc) then
            local value=text(row.leftText)
            if value then effects[#effects+1]=value end
        end
    end
    if #effects>0 then return effects end
end

local function metadata(ref,link)
    if I.seen[ref] then return end
    local api=C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(api)~="function" then return end
    local ok,name,_,quality,level,required,_,_,stack,equip,_,sell,class,subclass,bind=pcall(api,link)
    name=text(name)
    if not ok or not name or name=="" then I.waitingData=true; return end
    local f={variant=ref,build=runtime.build,locale=text(read(GetLocale)),name=name,quality=int(quality),
        level=int(level),requiredLevel=int(required),class=int(class),subclass=int(subclass),equip=text(equip),
        stack=int(stack),bind=int(bind),sell=int(sell),effects=equipmentEffects(link)}
    local stats=E.table(read(C_Item and C_Item.GetItemStats,link))
    if stats then
        local values={}
        for k,v in pairs(stats) do
            if text(k) and not restricted(v) and type(v)=="number" and math.abs(v)<=9007199254740991 then
                values[#values+1]=k.."="..tostring(v)
            end
        end
        if #values>0 and #values<=512 then table.sort(values); f.stats=values end
    end
    local old=I.details[ref]
    if old then
        local prior=runtime.store:Get(old).fields
        local equal=true
        for _,k in ipairs({"build","locale","name","quality","level","requiredLevel","class","subclass","equip","stack","bind","sell"}) do
            if prior[k]~=f[k] then equal=false; break end
        end
        for _,k in ipairs({"effects","stats"}) do
            local a,b=prior[k] or {},f[k] or {}
            if #a~=#b then equal=false end
            for i=1,#a do if a[i]~=b[i] then equal=false; break end end
        end
        if equal then I.seen[ref]=true; return end
        f.previous=old
    end
    local seq=I.emit("detail",f)
    if seq then I.details[ref],I.seen[ref]=seq,true end
end

function I.variant(raw)
    local link=E.link(raw)
    if not link then return end
    local key=link:match("|H(item:[^|]+)|h") or link:match("^(item:[^%s|]+)$")
    local id=key and tonumber(key:match("^item:(%d+)"))
    if not int(id) or id==0 then return end
    local ref=I.variants[key]
    if not ref then
        local fields={}
        for part in (key..":"):gmatch("([^:]*):") do fields[#fields+1]=part end
        ref=I.emit("variant",{string=key,link=link,itemID=id,enchant=int(tonumber(fields[3])),
            suffix=tonumber(fields[8])})
        if not ref then return end
        I.variants[key]=ref
    end
    metadata(ref,link)
    if I.observeSpell then I.observeSpell(ref,link) end
    return ref
end

local wealth={}
function I.wealth(trigger)
    if not runtime.inWorld then return end
    for _,id in ipairs({919,921}) do
        local value=text(read(GetStatistic,id))
        if value and value~=wealth[id] then
            local _,label=read(GetAchievementInfo,id)
            if I.emit("wealth",{stat=id,value=value,label=text(label),trigger=trigger}) then wealth[id]=value end
        end
    end
end
for _,signal in ipairs({"PLAYER_ENTERING_WORLD","OMNIVIEW_SESSION_STARTED","MERCHANT_CLOSED","MAIL_CLOSED","AUCTION_HOUSE_CLOSED"}) do
    local trigger=signal
    E.on(signal,function() I.wealth(trigger) end)
end
