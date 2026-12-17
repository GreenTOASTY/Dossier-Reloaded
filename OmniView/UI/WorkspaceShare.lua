local _,ns=...
-- BL-09b Sharing components and packages in the game (owner 12.12.2026). Sending happens only when the
-- player presses a send button, over the client's add-on channel (invisible add-on messages, own prefix),
-- to one player, the group, the raid or the guild. Received definitions are never stored or executed on
-- arrival: they open the normal import dialog with its check and preview, and only "Save" keeps them.
-- No chat text is read; only add-on messages with OmniView's prefix are handled, nothing is recorded.
local S=ns.UI.Standalone
local L=ns.Locale
local H=ns.WorkspaceShare
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={MENU_SHARE="Im Spiel teilen …",WS_SEND="Im Spiel teilen",SHARE_TITLE="Im Spiel teilen",
        SHARE_WHAT="Wird geteilt: %s (%s)",SHARE_TARGET="Spielername (für „An Spieler“)",
        SHARE_WHISPER="An Spieler",SHARE_PARTY="Gruppe",SHARE_RAID="Schlachtzug",SHARE_GUILD="Gilde",
        SHARE_NOTE="Übertragen wird nur diese Definition, keine aufgezeichneten Daten. Der Empfänger braucht OmniView und sieht vor dem Übernehmen eine Vorschau.",
        SHARE_CHAT="In den Chat einfügen",SHARE_CHAT_DONE="Hinweis steht in deiner Chat-Eingabe. Schreib deinen Text dazu und sende selbst; wer OmniView hat, holt ihn 30 Minuten lang über „Importieren › Aus dem Chat holen“.",
        SHARE_CHAT_NOBOX="Die Chat-Eingabe ließ sich nicht öffnen. Öffne sie selbst (Enter) und klicke dann noch einmal.",
        CHAT_HINT="(OmniView: Importieren › Aus dem Chat holen)",CHAT_LINK_EXPIRED="Dieses Angebot ist abgelaufen oder nicht mehr in der Liste.",CHAT_OFFERS="Aus dem Chat holen",CHAT_OFFERS_NONE="Noch kein OmniView-Hinweis im Chat gesehen.",
        CHAT_OFFER_ENTRY="%s – von %s",CHAT_REQUESTED="Bei %s angefragt. Die Vorschau erscheint, sobald die Antwort da ist.",
        CHAT_NO_ANSWER="Keine Antwort von %s. Der Hinweis gilt 30 Minuten; %s braucht OmniView und muss online sein.",
        SHARE_SENDING="Sende … %d von %d Teilen",SHARE_SENT="Gesendet (%d Teile).",SHARE_BUSY="Es läuft bereits eine Übertragung.",
        SHARE_NO_API="Dieser Client bietet keinen Add-on-Kanal.",SHARE_NO_TARGET="Bitte einen Spielernamen eingeben.",
        SHARE_NO_GROUP="Du bist in keiner Gruppe.",SHARE_NO_RAID="Du bist in keinem Schlachtzug.",SHARE_NO_GUILD="Du bist in keiner Gilde.",
        SHARE_TOO_LARGE="Zu groß zum Teilen im Spiel. Bitte als Text exportieren.",SHARE_FAILED="Senden fehlgeschlagen.",
        SHARE_FROM="Empfangen von %s. Bitte prüfen und nur bei Vertrauen übernehmen.",SHARE_EMPTY="Nichts zum Teilen.",
        SHARE_KIND_component="Baustein",SHARE_KIND_package="Paket",SHARE_KIND_workspace="Workspace mit Anordnung",SHARE_KIND_look="nur Aussehen",LOOK_MENU="Aussehen",LOOK_COPY="Aussehen kopieren",LOOK_PASTE="Aussehen einfügen",LOOK_ALL="Auf alle Elemente der Seite",LOOK_RESET="Aussehen zurücksetzen",LOOK_TEXT="Nur Aussehen als Text",LOOK_SEND="Nur Aussehen im Spiel teilen",WS_COLORS="Nur Farben teilen",WS_LAYOUT="Nur Anordnung teilen",LOOK_COPIED="Aussehen gemerkt. Rechtsklick auf ein anderes Element › Aussehen › Aussehen einfügen.",LOOK_FOUND_colors="Aussehen „%s“: Farben und Formen von %d Elementen, keine Komponenten und keine Daten.",LOOK_FOUND_layout="Anordnung „%s“: %d Seiten, keine Komponenten und keine Daten.",LOOK_APPLY="Übernehmen",LOOK_WILL="Beim Übernehmen entsteht eine Kopie des aktuellen Workspaces. Das Original bleibt, wie es ist.",LOOK_ONE="Beim Übernehmen wird das Aussehen gemerkt. Danach fügst du es per Rechtsklick auf ein Element ein.",LOOK_DONE="Neuer Workspace „%s“ angelegt.",LOOK_TITLE="Nur Aussehen",E_LOOK="Das Aussehen ist unvollständig oder ungültig"},
    en={MENU_SHARE="Share in game …",WS_SEND="Share in game",SHARE_TITLE="Share in game",
        SHARE_WHAT="Sharing: %s (%s)",SHARE_TARGET="Player name (for “To player”)",
        SHARE_WHISPER="To player",SHARE_PARTY="Party",SHARE_RAID="Raid",SHARE_GUILD="Guild",
        SHARE_NOTE="Only this definition is sent, never recorded data. The receiver needs OmniView and sees a preview before saving.",
        SHARE_CHAT="Insert into chat",SHARE_CHAT_DONE="The note is in your chat input. Add your own text and send it yourself; anyone with OmniView can fetch it for 30 minutes via \"Import › Fetch from chat\".",
        SHARE_CHAT_NOBOX="The chat input could not be opened. Open it yourself (Enter) and click again.",
        CHAT_HINT="(OmniView: Import › Fetch from chat)",CHAT_LINK_EXPIRED="This offer has expired or is no longer in the list.",CHAT_OFFERS="Fetch from chat",CHAT_OFFERS_NONE="No OmniView note seen in chat yet.",
        CHAT_OFFER_ENTRY="%s – from %s",CHAT_REQUESTED="Requested from %s. The preview appears once the answer arrives.",
        CHAT_NO_ANSWER="No answer from %s. The note is valid for 30 minutes; %s needs OmniView and must be online.",
        SHARE_SENDING="Sending … %d of %d parts",SHARE_SENT="Sent (%d parts).",SHARE_BUSY="A transfer is already running.",
        SHARE_NO_API="This client offers no add-on channel.",SHARE_NO_TARGET="Please enter a player name.",
        SHARE_NO_GROUP="You are not in a group.",SHARE_NO_RAID="You are not in a raid.",SHARE_NO_GUILD="You are not in a guild.",
        SHARE_TOO_LARGE="Too large to share in game. Please export as text.",SHARE_FAILED="Sending failed.",
        SHARE_FROM="Received from %s. Please check it and save only if you trust it.",SHARE_EMPTY="Nothing to share.",
        SHARE_KIND_component="Component",SHARE_KIND_package="Package",SHARE_KIND_workspace="Workspace with layout",SHARE_KIND_look="look only",LOOK_MENU="Look",LOOK_COPY="Copy look",LOOK_PASTE="Paste look",LOOK_ALL="Apply to all elements of the page",LOOK_RESET="Reset look",LOOK_TEXT="Look only as text",LOOK_SEND="Share look only in game",WS_COLORS="Share colours only",WS_LAYOUT="Share arrangement only",LOOK_COPIED="Look remembered. Right click another element › Look › Paste look.",LOOK_FOUND_colors="Look “%s”: colours and shapes of %d elements, no components and no data.",LOOK_FOUND_layout="Arrangement “%s”: %d pages, no components and no data.",LOOK_APPLY="Apply",LOOK_WILL="Applying creates a copy of the current workspace. The original stays as it is.",LOOK_ONE="Applying remembers the look. Then paste it by right clicking an element.",LOOK_DONE="New workspace “%s” created.",LOOK_TITLE="Look only",E_LOOK="The look is incomplete or invalid"}}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
end
local function api() return type(C_ChatInfo)=="table" and type(C_ChatInfo.SendAddonMessage)=="function" end
local function lang() return L.lang and L.lang() or "de" end

-- Sending -------------------------------------------------------------------------------------------------
S.SHARE_BURST,S.SHARE_INTERVAL=4,1.2 -- stays below the client's per-prefix add-on message budget
local outgoing
local serial=0
function S.PumpShare(limit)
    local o=outgoing
    if not o then return end
    local n=0
    while o.next<=#o.parts and n<(limit or 1) do
        local ok=call(C_ChatInfo.SendAddonMessage,H.PREFIX,o.parts[o.next],o.channel,o.target)
        if ok==false then outgoing=nil; if o.done then o.done(false) end; return end
        o.next=o.next+1
        n=n+1
        if o.progress then o.progress(o.next-1,#o.parts) end
    end
    if o.next>#o.parts then
        outgoing=nil
        if o.ticker and o.ticker.Cancel then o.ticker:Cancel() end
        if o.done then o.done(true,#o.parts) end
    end
end
-- R3-05 (13.12.2026): the name as typed or pasted becomes a whisper target. Accepts a pasted player link
-- (|Hplayer:Name-Realm|h[Name]|h), colour codes, surrounding spaces including no-break spaces, and a realm
-- typed with spaces ("Name-Die Aldor" -> "Name-DieAldor"). Only ASCII whitespace counts as a space: the
-- locale-dependent %s could match bytes inside UTF-8 letters. Returns the name or nil.
function S.shareTarget(raw)
    if type(raw)~="string" then return nil end
    local name=raw:match("|Hplayer:([^:|]+)") or raw
    name=name:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h",""):gsub("|h",""):gsub("[%[%]]","")
    name=name:gsub("\194\160"," "):gsub("^[ \t\r\n]+",""):gsub("[ \t\r\n]+$","")
    -- R3-14 (13.12.2026): Forever characters can have a first and a last name; one space inside the
    -- name is kept (runs collapsed), the realm part still loses its spaces
    name=name:gsub("[ \t]+"," ")
    local who,realm=name:match("^([^%-]+)%-(.+)$")
    if who then name=who:gsub(" $","").."-"..realm:gsub(" ","") end
    if name=="" or #name>48 or name:find("[\t\r\n|%c]") or name:find("^ ") or name:find(" %-") then return nil end
    return name
end

-- Returns true or nil, text key.
function S.SendShared(text,channel,target,progress,done)
    if not api() then return nil,"SHARE_NO_API" end
    if outgoing then return nil,"SHARE_BUSY" end
    if channel=="WHISPER" then
        target=S.shareTarget(target)
        if not target then return nil,"SHARE_NO_TARGET" end
    elseif channel=="PARTY" then
        if call(IsInGroup)~=true then return nil,"SHARE_NO_GROUP" end
        target=nil
    elseif channel=="RAID" then
        if call(IsInRaid)~=true then return nil,"SHARE_NO_RAID" end
        target=nil
    elseif channel=="GUILD" then
        if call(IsInGuild)~=true then return nil,"SHARE_NO_GUILD" end
        target=nil
    else return nil,"SHARE_FAILED" end
    serial=serial%9999+1
    local parts,why=H.fragment(text,string.format("%x%d",math.floor(tonumber(call(GetTime)) or 0)%4096,serial))
    if not parts then return nil,why=="too-large" and "SHARE_TOO_LARGE" or "SHARE_EMPTY" end
    outgoing={parts=parts,next=1,channel=channel,target=target,progress=progress,done=done}
    local o=outgoing
    S.PumpShare(S.SHARE_BURST)
    if outgoing==o and C_Timer and type(C_Timer.NewTicker)=="function" then
        o.ticker=C_Timer.NewTicker(S.SHARE_INTERVAL,function() S.PumpShare(1) end)
    end
    return true
end

function S.OpenShare(text,title,kind)
    local Theme=ns.Theme
    local d=S.shareDialog
    if not d then
        d=S.Dialog(T("SHARE_TITLE"),470,266)
        d.what=Theme.CreateText(d,"GameFontHighlightSmall","text")
        d.what:SetPoint("TOPLEFT",14,-38); d.what:SetPoint("RIGHT",-14,0); d.what:SetJustifyH("LEFT")
        local label=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        label:SetPoint("TOPLEFT",14,-62); label:SetText(T("SHARE_TARGET"))
        d.target=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(d.target,"dark","border")
        d.target:SetPoint("TOPLEFT",14,-79); d.target:SetSize(220,24)
        d.target:SetFontObject("GameFontHighlightSmall")
        d.target:SetTextInsets(8,8,0,0); d.target:SetAutoFocus(false); d.target:SetMaxLetters(48)
        d.target:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        d.target:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
        d.note=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.note:SetPoint("TOPLEFT",14,-112); d.note:SetPoint("RIGHT",-14,0); d.note:SetJustifyH("LEFT")
        d.note:SetText(T("SHARE_NOTE"))
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("TOPLEFT",14,-160); d.status:SetPoint("RIGHT",-14,0); d.status:SetJustifyH("LEFT")
        local function send(channel)
            local ok,why=S.SendShared(rawget(d,"text"),channel,d.target:GetText(),
                function(i,n) d.status:SetText(T("SHARE_SENDING",i,n)) end,
                function(success,n) d.status:SetText(success and T("SHARE_SENT",n) or T("SHARE_FAILED")) end)
            if not ok then d.status:SetText(T(why)) end
        end
        d.target:SetScript("OnEnterPressed",function(self) self:ClearFocus(); send("WHISPER") end)
        -- R3-04 (13.12.2026): a plain text note in the own chat input; the player writes around it and sends it
        d.chat=Theme.CreateButton(d,T("SHARE_CHAT"),190,24,"default",function()
            local ok=S.InsertChatOffer(rawget(d,"text"),rawget(d,"title"),rawget(d,"kind"))
            d.status:SetText(T(ok and "SHARE_CHAT_DONE" or "SHARE_CHAT_NOBOX"))
        end)
        d.chat:SetPoint("BOTTOMLEFT",14,42)
        d.buttons={}
        local prev
        for _,c in ipairs({{"WHISPER","SHARE_WHISPER"},{"PARTY","SHARE_PARTY"},{"RAID","SHARE_RAID"},{"GUILD","SHARE_GUILD"}}) do
            local b=Theme.CreateButton(d,T(c[2]),104,24,c[1]=="WHISPER" and "primary" or "default",function() send(c[1]) end)
            if prev then b:SetPoint("LEFT",prev,"RIGHT",6,0) else b:SetPoint("BOTTOMLEFT",14,12) end
            d.buttons[c[1]]=b
            prev=b
        end
        S.shareDialog=d
    end
    d.text=text
    d.title,d.kind=title,kind
    -- a targeted friendly player is the obvious recipient; never overwrite what the player typed
    if (d.target:GetText() or "")=="" and call(UnitIsPlayer,"target")==true and call(UnitIsFriend,"player","target")==true then
        local name,realm=call(UnitName,"target")
        if type(name)=="string" then d.target:SetText(realm and realm~="" and name.."-"..realm or name) end
    end
    d.what:SetText(T("SHARE_WHAT",title or "?",T("SHARE_KIND_"..(kind or "component"))))
    d.status:SetText(api() and "" or T("SHARE_NO_API"))
    S.ShowWindowChild(d)
    return d
end

function S.ShareItem(index)
    local Spec=ns.WorkspaceSpec
    local item=Spec.items(S.activeWorkspace())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local out=Spec.exportItem(def,item,lang())
    return S.OpenShare(Spec.encode(out),out.title or def.title,"component")
end
-- The whole workspace (pages, arrangement, notes and the player's own components), as workspace/2.
function S.ShareWorkspace(ws)
    ws=ws or S.activeWorkspace()
    local index=1
    for i,x in ipairs(S.workspaceState().workspaces) do if x==ws then index=i end end
    local name=S.workspaceName(ws,index)
    local text=ns.WorkspaceSpec.encode(ns.WorkspaceLayout.export(ws,name))
    return S.OpenShare(text,name,"workspace")
end

-- Only the look (Workspace/Look.lua): copy it between elements, or share it without components ----------
local function refreshAll()
    local view=S.views and S.views.workspace
    if view then view.dirty=true; if S.pages.workspace.refresh then S.pages.workspace.refresh(view) end end
    if S.RefreshHUD then S.RefreshHUD() end
end
local function copyText(look)
    local text=ns.WorkspaceSpec.encode(look,true)
    if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
        S.CloseWindowChildren()
        ns.UI.CopyWindow:ShowText(text,T("LOOK_TITLE"))
    end
    return text
end
function S.LookEntries(card)
    local K=ns.WorkspaceLook
    local item=card.item
    local def=ns.WorkspaceSpec.get(item.ref)
    local name=item.title or def and ns.WorkspaceSpec.titleOf(def,nil,lang()) or "OmniView"
    local kept=S.workspaceState().look
    return {
        {T("LOOK_COPY"),function() S.workspaceState().look=K.ofItem(item); S.SetFooter(T("LOOK_COPIED")) end},
        {T("LOOK_PASTE"),function() K.applyToItem(item,S.workspaceState().look); refreshAll() end,type(kept)=="table"},
        {T("LOOK_ALL"),function()
            local look=K.ofItem(item)
            for _,it in ipairs(ns.WorkspaceSpec.items(S.activeWorkspace())) do if it~=item then K.applyToItem(it,look) end end
            refreshAll()
        end},
        {T("LOOK_RESET"),function() item.paint,item.shape,item.contour,item.turn=nil,nil,nil,nil; refreshAll() end},
        {T("LOOK_TEXT"),function() copyText(K.item(item,name)) end},
        {T("LOOK_SEND"),function() S.OpenShare(ns.WorkspaceSpec.encode(K.item(item,name)),name,"look") end},
    }
end
function S.ShareLook(ws,part)
    ws=ws or S.activeWorkspace()
    local index=1
    for i,x in ipairs(S.workspaceState().workspaces) do if x==ws then index=i end end
    local look=ns.WorkspaceLook.workspace(ws,S.workspaceName(ws,index),part)
    if not look then S.SetFooter(T("SHARE_EMPTY")); return nil end
    return copyText(look)
end
local lookCheck,lookSave=S.CheckImport,S.SaveImport
function S.CheckImport(text)
    text=ns.WorkspaceSpec.importText(text)
    local value=ns.WorkspaceJson.decode(text)
    if type(value)~="table" or value.omniview~=ns.WorkspaceLook.FORMAT then return lookCheck(text) end
    local look,errs=ns.WorkspaceLook.validate(value)
    if not look then return nil,"• "..S.errorText(errs[1]) end
    local single=look.part=="colors" and #look.elements==1
    return {look=look,single=single,components={}},T("LOOK_FOUND_"..look.part,look.name or "?",#(look.elements or look.pages))
        .."\n"..T(single and "LOOK_ONE" or "LOOK_WILL")
end
function S.SaveImport(result,target)
    if not result.look then return lookSave(result,target) end
    local state=S.workspaceState()
    if result.single then
        state.look=ns.WorkspaceSpec.copy(result.look.elements[1])
        return {true},T("LOOK_COPIED")
    end
    local ws=S.activeWorkspace()
    local copy=ns.WorkspaceSpec.copy(ws)
    local dest=S.addWorkspace(result.look.name or T("LOOK_TITLE"))
    if not dest then return {},T("IMP_SPACE") end
    copy.id,copy.name=dest.id,(dest.name:sub(1,24):gsub("[\192-\255][\128-\191]*$",function(tail) return #dest.name>24 and "" or tail end))
    state.workspaces[#state.workspaces]=copy
    ns.WorkspaceLook.apply(copy,result.look)
    S.selectWorkspace(copy.id)
    S.RefreshTabs()
    refreshAll()
    return {true},T("LOOK_DONE",copy.name)
end

-- R3-04 Chat offers ---------------------------------------------------------------------------------------
-- The note is plain text ("[OmniView: Title #token]"), no hyperlink codes, sent by the player himself. Other
-- OmniView users see it in their chat; their import dialog lists it and a click asks the sender's add-on over
-- the add-on channel ("R1|token"). The sender answers only for its own offers of the last 30 minutes, once
-- per requester and cooldown, with the same fragments as direct sharing. Nothing is sent without a click.
S.OFFER_SECONDS,S.OFFER_MAX,S.SEEN_MAX=1800,5,10
local offers,offerOrder={},{}
local seen={}
-- R3-15 (13.12.2026): own name without realm, compared case-insensitively and with spaces collapsed;
-- Forever names can have a first and a last name
local function plainName(name)
    if type(name)~="string" then return nil end
    local short=name:match("^([^%-]+)") or name
    short=short:gsub("[ \t]+"," "):gsub("^ ",""):gsub(" $","")
    return short:lower()
end
local function mine(sender)
    local me=plainName(call(UnitName,"player"))
    return me~=nil and me~="" and plainName(sender)==me
end
S.IsOwnName=mine
local function cleanTitle(title)
    local t=tostring(title or "?"):gsub("[%[%]#|\n\r]",""):gsub("^%s+",""):gsub("%s+$","")
    if #t>40 then t=t:sub(1,40) end
    return t~="" and t or "?"
end
function S.ChatOfferTag(title,token) return "[OmniView: "..cleanTitle(title).." #"..token.."]" end
function S.MakeChatOffer(text,title,kind)
    if type(text)~="string" or text=="" then return nil end
    local now=tonumber(call(GetTime)) or 0
    serial=serial%9999+1
    local token=string.format("%x%x",math.floor(now)%65536,serial)
    offers[token]={text=text,title=cleanTitle(title),kind=kind,untilAt=now+S.OFFER_SECONDS,served={}}
    offerOrder[#offerOrder+1]=token
    while #offerOrder>S.OFFER_MAX do offers[table.remove(offerOrder,1)]=nil end
    return S.ChatOfferTag(title,token),token
end
function S.InsertChatOffer(text,title,kind)
    local tag=S.MakeChatOffer(text,title,kind)
    if not tag then return false end
    local box=call(ChatEdit_GetActiveWindow)
    if box and type(box.Insert)=="function" then box:Insert(tag); return true end
    if type(ChatFrame_OpenChat)=="function" then return call(ChatFrame_OpenChat,tag)~=false end
    return false
end
-- Sender: answer a request for one of the own offers.
function S.OnShareRequest(sender,token)
    local o=offers[token]
    local now=tonumber(call(GetTime)) or 0
    if not o or now>o.untilAt then return nil,"unknown" end
    if o.served[sender] and now-o.served[sender]<S.SHARE_COOLDOWN then return nil,"cooldown" end
    local ok,why=S.SendShared(o.text,"WHISPER",sender)
    if not ok then return nil,why end
    o.served[sender]=now
    return true
end
-- Receiver: notes seen in chat (newest first), filled by the chat filter.
local OFFER_TAG="%[OmniView: ([^%]#]-) #(%x+)%]"
local LINK_TYPE="omniviewoffer"
local linkSerial,chatLinks=0,false
function S.ChatOffers() return seen end
function S.SeeChatMessage(message,author)
    -- own notes are listed too (R3-15); fetching one loads it locally
    if not ns.Economy.text(message) or not ns.Economy.text(author) then return false end
    local links={}
    for title,token in message:gmatch(OFFER_TAG) do
        if #token<=8 and #title<=40 and not title:find("[|%c%[]") then
            local prior
            for i=#seen,1,-1 do
                local entry=seen[i]
                if entry.token==token and entry.from==author and entry.title==title then
                    prior=table.remove(seen,i)
                    break
                end
            end
            if not prior then
                linkSerial=linkSerial+1
                prior={title=title,token=token,from=author,at=tonumber(call(GetTime)) or 0,link=linkSerial}
            end
            table.insert(seen,1,prior)
            while #seen>S.SEEN_MAX do table.remove(seen) end
            links[token..":"..title]=prior.link
        end
    end
    if next(links) then return true,links end
    return false
end
S.CHAT_TIMEOUT=15
local waiting={}
function S.RequestChatOffer(index)
    local o=seen[index]
    if not o then return nil end
    -- R3-15: an offer of this very character is loaded at once; asking oneself never gets an answer
    local now=tonumber(call(GetTime)) or 0
    if now-o.at>S.OFFER_SECONDS then return nil,"expired" end
    if mine(o.from) then
        local own=offers[o.token]
        if not own or own.title~=o.title or now>own.untilAt then return nil,"expired" end
        S.QueueShared(own.text,o.from)
        return o,"local"
    end
    local target=S.shareTarget(o.from)
    if not api() or not target then return nil end
    local short=target:match("^([^%-]+)") or target
    local ok=call(C_ChatInfo.SendAddonMessage,H.PREFIX,"R1|"..o.token,"WHISPER",target)
    if ok==false then return nil end
    local mark={}
    waiting[short]=mark
    if C_Timer and C_Timer.After then
        C_Timer.After(S.CHAT_TIMEOUT,function()
            if waiting[short]~=mark then return end
            waiting[short]=nil
            local d=S.importDialog
            if d and d:IsShown() then d.status:SetText(T("CHAT_NO_ANSWER",short,short)) end
        end)
    end
    return o
end
-- Popup beside the import dialog's buttons.
function S.OpenChatOffers(anchor)
    local entries={}
    for i,o in ipairs(seen) do
        local short=o.from:match("^([^%-]+)") or o.from
        entries[#entries+1]={T("CHAT_OFFER_ENTRY",o.title,short),function()
            local ok,how=S.RequestChatOffer(i)
            if ok and how~="local" and S.importDialog then S.importDialog.status:SetText(T("CHAT_REQUESTED",short)) end
            if not ok and how=="expired" and S.importDialog then S.importDialog.status:SetText(T("CHAT_OFFERS_NONE")) end
        end}
    end
    if #entries==0 then
        if S.importDialog then S.importDialog.status:SetText(T("CHAT_OFFERS_NONE")) end
        return nil
    end
    return S.BoardPopup(anchor,entries)
end
local CHAT_EVENTS={"CHAT_MSG_SAY","CHAT_MSG_YELL","CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_GUILD","CHAT_MSG_OFFICER","CHAT_MSG_WHISPER","CHAT_MSG_CHANNEL","CHAT_MSG_INSTANCE_CHAT","CHAT_MSG_INSTANCE_CHAT_LEADER"}
-- The transmitted chat text remains a plain note. Only this client's chat display gains a link.
function S.ChatOfferFilter(_,_,message,author,...)
    local found,links=S.SeeChatMessage(message,author)
    if not found then return false end
    if chatLinks then
        local changed=message:gsub(OFFER_TAG,function(title,token)
            local id=links[token..":"..title]
            if not id then return nil end
            return "|cff7fb2ff|H"..LINK_TYPE..":"..id.."|h"..S.ChatOfferTag(title,token).."|h|r"
        end)
        return false,changed,author,...
    end
    return false,message.." |cff7fb2ff"..T("CHAT_HINT").."|r",author,...
end
function S.EnableChatOfferLinks()
    if chatLinks then return true end
    local api=LinkUtil
    if not api or type(api.RegisterLinkHandler)~="function" or type(api.IsLinkHandlerRegistered)~="function"
        or api.IsLinkHandlerRegistered(LINK_TYPE) then return false end
    api.RegisterLinkHandler(LINK_TYPE,function(_,_,data,context)
        if not context or context.button~="LeftButton" or not data then return end
        local info=tonumber(data.options)
        if not info or type(IsModifiedClick)=="function" and IsModifiedClick() then return end
        for index,o in ipairs(seen) do
            if o.link==info then
                S.Show("workspace")
                local dialog=S.OpenImport()
                local entry,how=S.RequestChatOffer(index)
                if entry and how~="local" then dialog.status:SetText(T("CHAT_REQUESTED",entry.from))
                elseif not entry then dialog.status:SetText(T(how=="expired" and "CHAT_LINK_EXPIRED" or "SHARE_FAILED")) end
                return
            end
        end
        S.Show("workspace")
        S.OpenImport().status:SetText(T("CHAT_LINK_EXPIRED"))
    end)
    chatLinks=api.IsLinkHandlerRegistered(LINK_TYPE)
    return chatLinks
end
S.EnableChatOfferLinks()
if type(ChatFrame_AddMessageEventFilter)=="function" then
    for _,event in ipairs(CHAT_EVENTS) do call(ChatFrame_AddMessageEventFilter,event,S.ChatOfferFilter) end
end

-- Receiving -----------------------------------------------------------------------------------------------
local receiver=H.receiver()
local pending={}
local lastFrom={}
S.SHARE_PENDING,S.SHARE_COOLDOWN=3,20
local CHANNELS={WHISPER=true,PARTY=true,RAID=true,GUILD=true,INSTANCE_CHAT=true}
local function own(sender) return S.IsOwnName(sender) end
local function showNext()
    local d=S.importDialog
    if d and d:IsShown() and rawget(d,"shared") then return end
    local item=table.remove(pending,1)
    if not item then return end
    d=S.OpenImport()
    d.shared=true
    d.edit:SetText(item.text)
    -- set after SetText: its change handler clears the previous result
    local result,preview=S.CheckImport(item.text)
    d:SetResult(result,T("SHARE_FROM",item.from).."\n"..(preview or ""))
    if not rawget(d,"shareHooked") and d.HookScript then
        d.shareHooked=true
        d:HookScript("OnHide",function() d.shared=nil; showNext() end)
    end
end
S.ShowNextShared=showNext
-- R3-15: a definition that is already here (own chat offer) goes the same way as a received one
function S.QueueShared(text,from)
    if type(text)~="string" or #pending>=S.SHARE_PENDING then return nil end
    local short=type(from)=="string" and (from:match("^([^%-]+)") or from) or "?"
    pending[#pending+1]={text=text,from=short}
    showNext()
    return true
end
-- One add-on message. Returns the receiver status for tests and diagnostics.
function S.OnShareMessage(prefix,message,channel,sender)
    if prefix~=H.PREFIX or not CHANNELS[channel] or type(sender)~="string" or own(sender) then return nil,"ignored" end
    local token=type(message)=="string" and message:match("^R1|(%w+)$")
    if token then
        if channel~="WHISPER" then return nil,"ignored" end
        return S.OnShareRequest(sender,token)
    end
    local now=tonumber(call(GetTime)) or 0
    local status,value=receiver:accept(sender,message,now)
    if status~="done" then
        if not status and ns.Diag then ns.Diag.info("share","share fragment rejected: %s",tostring(value)) end
        return status,value
    end
    if lastFrom[sender] and now-lastFrom[sender]<S.SHARE_COOLDOWN then return nil,"cooldown" end
    if #pending>=S.SHARE_PENDING then return nil,"queue" end
    local info,errs=H.inspect(value)
    if not info then
        if ns.Diag then ns.Diag.info("share","shared definition rejected") end
        return nil,"invalid"
    end
    lastFrom[sender]=now
    local short=sender:match("^([^%-]+)") or sender
    waiting[short]=nil
    pending[#pending+1]={text=value,from=short}
    showNext()
    return "done",info
end

if type(C_ChatInfo)=="table" and type(C_ChatInfo.RegisterAddonMessagePrefix)=="function" then
    call(C_ChatInfo.RegisterAddonMessagePrefix,H.PREFIX)
end
if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    if f and f.RegisterEvent then
        f:RegisterEvent("CHAT_MSG_ADDON")
        f:SetScript("OnEvent",function(_,_,prefix,message,channel,sender)
            if prefix==H.PREFIX then S.OnShareMessage(prefix,message,channel,sender) end
        end)
    end
end
