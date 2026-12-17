local addonName,ns=...
-- R4-27: start of the add-on. One event frame receives every game event OmniView listens to and hands
-- it to the journal; modules register their events through ns.RegisterCoreEvent. Save tables are
-- created by the journal and the windows themselves when they first need them.
_G.OmniView=ns
ns.name=addonName or "OmniView"
ns.UI=ns.UI or {}

local frame=CreateFrame("Frame")
ns.eventFrame=frame
local registered={}

-- true when the client knows the event (unknown events raise an error on some clients)
function ns.RegisterCoreEvent(event)
    if registered[event] then return true end
    local ok,result=pcall(frame.RegisterEvent,frame,event)
    if ok and result~=false then registered[event]=true end
    return registered[event]==true
end

frame:SetScript("OnEvent",function(_,event,...)
    if ns.ReloadedJournal then ns.ReloadedJournal:Dispatch(event,...) end
    -- recording starts first; the HUD can fail on its own without stopping it
    if event=="PLAYER_LOGIN" and ns.UI.Standalone and ns.UI.Standalone.RefreshHUD then ns.UI.Standalone.RefreshHUD() end
    if event=="PLAYER_LOGIN" and ns.UI.Launcher then ns.UI.Launcher.Login() end
end)
ns.RegisterCoreEvent("ADDON_LOADED")
ns.RegisterCoreEvent("PLAYER_LOGIN")
