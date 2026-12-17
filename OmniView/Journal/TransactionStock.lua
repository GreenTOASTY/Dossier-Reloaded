local _, ns = ...
local E = ns.Economy
local int, read = E.int, E.read
E.type("stock",{"context:ref","item:text","before:int","after:int","delta:int"})
E.type("stockcheck",{"context:ref","state:text","slots:int?","variants:int?"})

-- Only reconcile carried items while a Phase-3 transaction window is open.
-- A denied or incomplete read invalidates the interval for every variant.
local previous, previousContext, requested
local refundQuotes = {}
local function sample()
    requested = nil
    local ctx = E.contexts.merchant or E.contexts.mail or E.contexts.trade or E.contexts.auction
    if not ctx or not ns.ReloadedJournal.active or not ns.ReloadedJournal.inWorld then return end
    local api = C_Container
    local function gap()
        if previous or previousContext~=ctx then E.emit("stockcheck",{context=ctx,state="unavailable"}) end
        previous,previousContext,refundQuotes=nil,ctx,{}
    end
    if not api or type(api.GetContainerItemInfo)~="function" then gap(); return end
    local bags = int(NUM_BAG_SLOTS) or int(Constants and Constants.InventoryConstants and Constants.InventoryConstants.NumBagSlots)
    if not bags or bags>8 then gap(); return end
    local counts, slots, variants, quotes = {}, 0, 0, {}
    for bag=0,bags do
        local n=int(read(api.GetContainerNumSlots,bag))
        if not n or n>100 or (bag==0 and n==0) then gap(); return end
        slots=slots+n
        for slot=1,n do
            local ok, info=pcall(api.GetContainerItemInfo,bag,slot)
            if not ok or E.restricted(info) then gap(); return end
            if info~=nil then
                info=E.table(info)
                local link=info and E.link(info.hyperlink)
                local qty=info and int(info.stackCount)
                if not link or not qty or qty==0 then gap(); return end
                if not counts[link] then variants=variants+1 end
                counts[link]=(counts[link] or 0)+qty
                if ctx==E.contexts.merchant and type(api.GetContainerItemPurchaseInfo)=="function" then
                    local info=E.table(read(api.GetContainerItemPurchaseInfo,bag,slot,false))
                    local money=info and int(info.money)
                    if money and money>0 and (int(info.refundSeconds) or 0)>0 then
                        quotes[bag*128+slot]={item=link,amount=money,quantity=qty}
                    end
                end
            end
        end
    end
    if previous and previousContext==ctx then
        local function changed(link, before, after)
            if before~=after then E.emit("stock",{context=ctx,item=link,before=before,after=after,delta=after-before}) end
        end
        for link, n in pairs(previous) do changed(link,n,counts[link] or 0) end
        for link, n in pairs(counts) do if not previous[link] then changed(link,0,n) end end
    else
        E.emit("stockcheck",{context=ctx,state="baseline",slots=slots,variants=variants})
    end
    previous,previousContext,refundQuotes=counts,ctx,quotes
end
for _, signal in ipairs({"MERCHANT_SHOW","AUCTION_HOUSE_SHOW","MAIL_SHOW","TRADE_SHOW"}) do E.on(signal,sample) end
E.on("BAG_UPDATE_DELAYED",function()
    if not next(E.contexts) or requested then return end
    if C_Timer and type(C_Timer.After)=="function" then
        requested=true
        C_Timer.After(0,function()
            if not pcall(sample) then requested=nil; previous=nil end
        end)
    else sample() end
end)
E.on("PLAYER_LEAVING_WORLD",function() previous,previousContext=nil,nil end)

E.on("MERCHANT_SHOW",function()
    if not C_Container then return end
    E.hook("merchant",C_Container,"UseContainerItem",function(bag,slot)
        bag,slot=int(bag),int(slot)
        local quote=bag and slot and previousContext==E.contexts.merchant and refundQuotes[bag*128+slot]
        if quote then E.emit("receipt",{kind="merchant-use-refund-quote",context=E.contexts.merchant,
            item=quote.item,amount=quote.amount,quantity=quote.quantity,slot=slot}) end
    end)
end)
