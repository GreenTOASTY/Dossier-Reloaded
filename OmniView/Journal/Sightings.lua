local _,ns=...
-- P5.35 (L4, L5) Items the player is shown: loot window, loot rolls, quest rewards, merchant and
-- auction house rows. For each item once per session and state: whether its appearance and this exact
-- source are already collected (local transmog collection API), and a price request to installed
-- price add-ons. Read-only; nothing is bought, rolled or looted.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local S={DELAY=0.3,LIMIT=500}
ns.SightingJournal=S

assert(J:RegisterType("item.appearance@1","omniview.items",{"item:int","link:text?","context:text","appearance:int?",
    "source:int?","collected:bool?","sourceCollected:bool?"}))
local function emit(f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit("item.appearance@1",f,int(read(time))) end
end

local checked={}
function S.see(item,context)
    local link=text(item)
    if not link and int(item) then link="item:"..int(item) end
    if not link then return end
    local C=ns.CharacterJournal
    if C and C.priceOf and link:find("|H") then C.priceOf(link) end
    local T=C_TransmogCollection
    if type(T)~="table" or type(T.GetItemInfo)~="function" then return end
    local id=int(tonumber(link:match("item:(%d+)")))
    if not id then return end
    local appearance,source=read(T.GetItemInfo,link)
    appearance,source=int(appearance),int(source)
    if not appearance and not source then return end
    local collected,sourceCollected
    if source and type(T.GetAppearanceInfoBySource)=="function" then
        local info=E.table(read(T.GetAppearanceInfoBySource,source))
        if info then collected,sourceCollected=bool(info.appearanceIsCollected),bool(info.sourceIsCollected) end
    end
    if sourceCollected==nil and source and type(T.PlayerHasTransmogItemModifiedAppearance)=="function" then
        sourceCollected=bool(read(T.PlayerHasTransmogItemModifiedAppearance,source))
    end
    local state=context.."|"..tostring(collected).."|"..tostring(sourceCollected)
    if checked[link]==state then return end
    checked[link]=state
    emit({item=id,link=link:find("|H") and link or nil,context=context,appearance=appearance,source=source,
        collected=collected,sourceCollected=sourceCollected})
end

local pending={}
local function later(key,fn)
    if pending[key] then return end
    pending[key]=true
    local run=function() pending[key]=nil; fn() end
    if C_Timer and C_Timer.After then C_Timer.After(S.DELAY,run) else run() end
end
local function loot()
    for slot=1,math.min(int(read(GetNumLootItems)) or 0,S.LIMIT) do S.see(read(GetLootSlotLink,slot),"loot") end
end
E.on("LOOT_READY",loot)
E.on("LOOT_OPENED",loot)
E.on("START_LOOT_ROLL",function(id) S.see(read(GetLootRollItemLink,id),"roll") end)
E.on("QUEST_COMPLETE",function()
    for i=1,math.min(int(read(GetNumQuestChoices)) or 0,20) do S.see(read(GetQuestItemLink,"choice",i),"quest-choice") end
    for i=1,math.min(int(read(GetNumQuestRewards)) or 0,20) do S.see(read(GetQuestItemLink,"reward",i),"quest-reward") end
end)
local function merchant()
    for i=1,math.min(int(read(GetMerchantNumItems)) or 0,S.LIMIT) do S.see(read(GetMerchantItemLink,i),"merchant") end
end
E.on("MERCHANT_SHOW",function() later("merchant",merchant) end)
E.on("MERCHANT_UPDATE",function() later("merchant",merchant) end)
E.on("AUCTION_ITEM_LIST_UPDATE",function()
    later("auction",function()
        for i=1,math.min(int(read(GetNumAuctionItems,"list")) or 0,S.LIMIT) do S.see(read(GetAuctionItemLink,"list",i),"auction") end
    end)
end)
E.on("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",function()
    later("browse",function()
        local api=C_AuctionHouse
        local rows=api and E.table(read(api.GetBrowseResults)) or {}
        for i=1,math.min(#rows,S.LIMIT) do
            local key=E.table(rows[i]) and E.table(rows[i].itemKey)
            if key then S.see(int(key.itemID),"auction") end
        end
    end)
end)
E.on("OMNIVIEW_SESSION_STARTED",function() for k in pairs(checked) do checked[k]=nil end end)
E.on("TRANSMOG_COLLECTION_UPDATED",function() for k in pairs(checked) do checked[k]=nil end end)
