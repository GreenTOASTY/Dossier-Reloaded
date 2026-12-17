local _, ns = ...
local I,E,J=ns.ItemJournal,ns.Economy,ns.ReloadedJournal
local int,read=E.int,E.read
local cache, gaps = {}, {}
local generation, pending, bank = 0,false,false
local function signed(n)
    if not I.restricted(n) and type(n)=="number" and n==math.floor(n) and math.abs(n)<1000 then return n end
end

local function unavailable(scope,id,reason)
    local key=scope.."/"..tostring(id)
    if gaps[key]~=reason then I.emit("coverage",{scope=scope,container=id,reason=reason}) end
    gaps[key]=reason
    cache[key]=nil
    if id==nil then
        for k in pairs(cache) do if k:sub(1,#scope+1)==scope.."/" then cache[k]=nil end end
    end
end

local function locations()
    local list,added={},{}
    local function add(scope,id)
        id=signed(id)
        if id==nil or added[scope.."/"..id] then return end
        added[scope.."/"..id]=true
        list[#list+1]={scope=scope,id=id}
    end
    local bags=int(NUM_BAG_SLOTS) or int(Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots)
    if bags and bags<=8 then for i=0,bags do add("carried",i) end
    else add("carried",0); unavailable("carried",nil,"bag-range-unavailable") end
    local indexes=Enum and Enum.BagIndex or {}
    add("carried",indexes.ReagentBag)
    if bags and bags<=8 and C_Container and C_Container.ContainerIDToInventoryID then
        for bag=1,bags do
            local slot=int(read(C_Container.ContainerIDToInventoryID,bag))
            if slot and slot>19 then add("bag-equipment",slot) end
        end
    end
    add("equipment",0)
    if not bank then return list end
    for _,pair in ipairs({{"personal-bank","Character"},{"account-bank","Account"}}) do
        local scope,kind=pair[1],Enum and Enum.BankType and Enum.BankType[pair[2]]
        if kind~=nil and E.bool(read(C_Bank and C_Bank.CanViewBank,kind))==true then
            local ids=E.table(read(C_Bank.FetchPurchasedBankTabIDs,kind))
            if ids then
                if #ids==0 then unavailable(scope,nil,"no-visible-tabs") end
                for _,id in ipairs(ids) do add(scope,id) end
            else
                unavailable(scope,nil,"tab-list-unavailable")
            end
        else unavailable(scope,nil,"not-viewable") end
    end
    return list
end

local function infoAt(loc,slot)
    local equipment=loc.scope=="equipment" or loc.scope=="bag-equipment"
    if loc.scope=="bag-equipment" then slot=loc.id end
    local link,count,guid,bound,location
    if equipment then
        if type(GetInventoryItemID)~="function" or type(GetInventoryItemLink)~="function" then return nil,"missing-api" end
        local ok,id=pcall(GetInventoryItemID,"player",slot)
        local good,value=pcall(GetInventoryItemLink,"player",slot)
        if not ok or not good then return nil,"api-error" end
        if I.restricted(id) or I.restricted(value) then return nil,"restricted" end
        if not id and not value then return false end
        link=value
        count=int(read(GetInventoryItemCount,"player",slot))
        -- Equipped non-stackable gear can report 0 for its stack count.
        if count==0 then count=1 end
        location=ItemLocation and E.table(read(ItemLocation.CreateFromEquipmentSlot,ItemLocation,slot))
    else
        local api=C_Container and C_Container.GetContainerItemInfo
        if type(api)~="function" then return nil,"missing-api" end
        local ok,data=pcall(api,loc.id,slot)
        if not ok then return nil,"api-error" end
        if I.restricted(data) then return nil,"restricted" end
        if data==nil then return false end
        data=E.table(data)
        if not data or I.restricted(data.hyperlink) or I.restricted(data.stackCount) then return nil,"restricted" end
        link,count,bound=data.hyperlink,int(data.stackCount),E.bool(data.isBound)
        location=ItemLocation and E.table(read(ItemLocation.CreateFromBagAndSlot,ItemLocation,loc.id,slot))
    end
    local ref=I.variant(link)
    if not ref or not count or count<=0 then I.waitingData=true; return nil,"incomplete-slot" end
    if location and C_Item then
        guid=E.text(read(C_Item.GetItemGUID,location))
        if bound==nil then bound=E.bool(read(C_Item.IsBound,location)) end
    end
    return {ref,count,guid or "",bound==nil and -1 or (bound and 1 or 0)}
end

local function prepare(loc)
    local scope,id=loc.scope,loc.id
    local key=scope.."/"..id
    local size=scope=="equipment" and 19 or scope=="bag-equipment" and 1 or int(read(C_Container and C_Container.GetContainerNumSlots,id))
    if not size or size>128 or size==0 then
        unavailable(scope,id,"size-unavailable"); return
    end
    local old=cache[key]
    local full=not old or old.size~=size or old.changes>=64
    local fields={scope=scope,container=id,size=size,mode=full and "full" or "changes",
        previous=old and old.seq,slots={},variants={},counts={},guids={},bound={}}
    local current={}
    for slot=1,size do
        local item,reason=infoAt(loc,slot)
        if item==nil then unavailable(scope,id,reason); return end
        current[slot]=item
        local prior=old and old.slots[slot]
        local changed=(not not prior)~=(not not item) or
            (prior and item and (prior[1]~=item[1] or prior[2]~=item[2] or prior[3]~=item[3] or prior[4]~=item[4]))
        if (full and item) or (not full and changed) then
            local i=#fields.slots+1
            fields.slots[i]=slot
            fields.variants[i]=item and item[1] or 0
            fields.counts[i]=item and item[2] or 0
            fields.guids[i]=item and item[3] or ""
            fields.bound[i]=item and item[4] or -1
        end
    end
    if full or #fields.slots>0 then
        return {key=key,fields=fields,next={size=size,slots=current,changes=full and 0 or old.changes+1}}
    end
end

local function publish(ready,trigger)
    if #ready==0 then return end
    local samples,contexts={},{}
    for _,location in ipairs(ready) do
        local seq=I.emit("sample",location.fields)
        if not seq then return end
        samples[#samples+1]=seq
        location.next.seq=seq
    end
    for _,ref in pairs(E.contexts) do contexts[#contexts+1]=ref end
    table.sort(contexts)
    local batch=I.emit("batch",{samples=samples,trigger=trigger,contexts=#contexts>0 and contexts or nil,
        action=I.currentAction and I.currentAction(),map=int(read(C_Map and C_Map.GetBestMapForUnit,"player"))})
    if batch then
        for _,location in ipairs(ready) do cache[location.key],gaps[location.key]=location.next,nil end
    end
end

local function later(fn)
    if C_Timer and type(C_Timer.After)=="function" then C_Timer.After(0,fn) else fn() end
end
local calls,total,maximum,slow=0,0,0,0
E.on("PLAYER_LOGOUT",function()
    if calls>0 then I.emit("scanperf",{calls=calls,totalUs=total,maxUs=maximum,over2ms=slow}) end
end)
local function request(trigger)
    if not J.active or not J.inWorld or J.loggingOut then return end
    generation=generation+1
    if pending then return end
    pending=true
    local function start()
        pending=false
        if not J.active or not J.inWorld or J.loggingOut then return end
        I.waitingData=false
        local ticket=generation
        local list,ready,index=locations(),{},1
        local function step()
            if ticket~=generation or not J.active or not J.inWorld or J.loggingOut then return end
            local loc=list[index]
            local start=read(debugprofilestop)
            local ok,one=pcall(prepare,loc)
            local finish=read(debugprofilestop)
            if not I.restricted(start) and not I.restricted(finish) and type(start)=="number" and type(finish)=="number" then
                local us=int(math.floor((finish-start)*1000))
                if us then
                    calls,total,maximum=calls+1,total+us,math.max(maximum,us)
                    if us>2000 then slow=slow+1 end
                end
            end
            if not ok then unavailable(loc.scope,loc.id,"scan-error")
            elseif one then ready[#ready+1]=one end
            index=index+1
            if index<=#list then later(step) else publish(ready,trigger) end
        end
        step()
    end
    later(start)
end
I.request=request
function I.bagSlot(id,slot)
    id,slot=signed(id),int(slot)
    local bag=id and cache["carried/"..id]
    if bag and slot then return bag.slots[slot],bag.seq end
end
for _,event in ipairs({"PLAYER_ENTERING_WORLD","OMNIVIEW_SESSION_STARTED","BAG_UPDATE_DELAYED","PLAYER_EQUIPMENT_CHANGED",
        "BANK_TABS_CHANGED","PLAYERBANKSLOTS_CHANGED","PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED","ITEM_DATA_LOAD_RESULT"}) do
    local name=event
    E.on(name,function()
        if name~="ITEM_DATA_LOAD_RESULT" or I.waitingData then request(name) end
    end)
end
E.on("BAG_UPDATE",function() request("BAG_UPDATE") end)
E.on("BANKFRAME_OPENED",function() bank=true; request("bank-open") end)
E.on("BANKFRAME_CLOSED",function()
    bank=false
    I.emit("coverage",{scope="bank",reason="closed"})
    for key in pairs(cache) do if key:find("bank/",1,true) then cache[key]=nil end end
    request("bank-close")
end)
E.on("PLAYER_LEAVING_WORLD",function()
    bank=false; generation=generation+1; cache,gaps={},{}
    I.emit("coverage",{scope="world",reason="leaving-world"})
end)
