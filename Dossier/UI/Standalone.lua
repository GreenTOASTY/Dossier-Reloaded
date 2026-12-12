local _,ns=...
-- P6.4 The new Dossier window (standalone interface), since Nexus M1 the Nexus frame: top bar with
-- workspace tabs, colour orbs and recording state; navigation workspace, HUD, recording, storage, export, options.
-- Opened by /dossier and the minimap button. The previous window stays reachable through
-- "Classic view" until the new interface is complete (decision of the owner, 11.12.2026).
-- M4d: sizes of the prototype frame (title bar 48, rail 72, footer 27); the window can be resized.
local S={WIDTH=1060,HEIGHT=680,NAV=72,TITLE=48,FOOT=27,MIN_W=860,MIN_H=560,pages={},order={}}
ns.UI=ns.UI or {}
ns.UI.Standalone=S

local function L() return ns.Locale end
local function T(key,...) return ns.Locale.get(key,...) end

local function ui()
    DossierDB=DossierDB or {}
    if type(DossierDB.ui)~="table" then DossierDB.ui={} end
    return DossierDB.ui
end
function S.classic() return ui().classic==true end

-- Pages register themselves: build(parent) once, refresh() on every show.
function S.RegisterPage(id,labelKey,build,refresh)
    if not S.pages[id] then S.order[#S.order+1]=id end
    S.pages[id]={id=id,label=labelKey,build=build,refresh=refresh}
end

-- Nexus M1: navigation order of the window. Pages registered under other ids are not shown.
S.NAV_ORDER={"workspace","hud","recording","storage","export","options"}

-- Workspaces (tabs in the top bar). DossierDB.nexus = {workspaces={{id,name?,profile?}}, active, next}.
-- A workspace without a name shows the localized default name.
function S.nexus()
    DossierDB=DossierDB or {}
    local n=DossierDB.nexus
    if type(n)~="table" or type(n.workspaces)~="table" or #n.workspaces==0 then
        n={workspaces={{id=1}},active=1,next=2}
        DossierDB.nexus=n
    end
    return n
end
function S.workspaceName(ws,index)
    if type(ws.name)=="string" and ws.name~="" then return ws.name end
    return index==1 and T("WS_DEFAULT") or T("WS_NUMBER",index)
end
function S.activeWorkspace()
    local n=S.nexus()
    for i,ws in ipairs(n.workspaces) do if ws.id==n.active then return ws,i end end
    n.active=n.workspaces[1].id
    return n.workspaces[1],1
end
S.MAX_WORKSPACES=6
function S.addWorkspace(name)
    local n=S.nexus()
    if #n.workspaces>=S.MAX_WORKSPACES then return nil end
    local ws={id=n.next,name=name}
    n.next=n.next+1
    n.workspaces[#n.workspaces+1]=ws
    n.active=ws.id
    return ws
end
function S.renameWorkspace(id,name)
    for _,ws in ipairs(S.nexus().workspaces) do
        if ws.id==id then
            name=type(name)=="string" and name:gsub("^%s+",""):gsub("%s+$",""):sub(1,24) or ""
            ws.name=name~="" and name or nil
        end
    end
end
function S.removeWorkspace(id)
    local n=S.nexus()
    if #n.workspaces<=1 then return false end
    for i,ws in ipairs(n.workspaces) do
        if ws.id==id then table.remove(n.workspaces,i); break end
    end
    if n.active==id then n.active=n.workspaces[1].id end
    return true
end
function S.selectWorkspace(id)
    S.nexus().active=id
    S.RefreshTabs()
    S.Select("workspace")
end

local function topTab(parent,label,onClick)
    return ns.NexusChrome.titleTab(parent,label,onClick)
end

-- A small round-looking colour swatch (the client has no circles without a texture: a square with
-- a border is the honest fallback).
local function orb(parent,tooltip,onClick)
    local Theme=ns.Theme
    local b=CreateFrame("Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    b:SetSize(18,18)
    Theme.ApplyBackdrop(b,"header","edge")
    local swatch=b:CreateTexture(nil,"ARTWORK")
    swatch:SetPoint("TOPLEFT",2,-2); swatch:SetPoint("BOTTOMRIGHT",-2,2)
    swatch:SetTexture("Interface\\Buttons\\WHITE8x8")
    b.swatch=swatch
    function b:SetHex(hex)
        local N=ns.NexusTheme
        if N and N.valid(hex) then swatch:SetVertexColor(N.rgb(hex)) end
        self.hex=hex
    end
    b:SetScript("OnClick",onClick)
    b:SetScript("OnEnter",function(self)
        Theme.SetBorderColor(self,"accent")
        if GameTooltip and GameTooltip.SetOwner then
            GameTooltip:SetOwner(self,"ANCHOR_BOTTOM"); GameTooltip:SetText(tooltip); GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave",function(self)
        Theme.SetBorderColor(self,"edge")
        if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
    end)
    return b
end

local function pickColor(button,setter)
    local N=ns.NexusTheme
    N.pick(button.hex,function(hex) button:SetHex(hex) end,function(hex)
        if hex then setter(hex); S.Rebuild() else N.apply(); S.RefreshHeader() end
    end)
end

local function renamePopup(ws,index)
    if type(StaticPopupDialogs)~="table" or type(StaticPopup_Show)~="function" then return end
    StaticPopupDialogs.DOSSIER_NEXUS_WORKSPACE={
        text=T("WS_RENAME"),button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),
        hasEditBox=true,maxLetters=24,timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnShow=function(self) local box=self.editBox or self.EditBox; if box then box:SetText(S.workspaceName(ws,index)); box:HighlightText() end end,
        OnAccept=function(self) local box=self.editBox or self.EditBox; S.renameWorkspace(ws.id,box and box:GetText()); S.RefreshTabs() end,
        EditBoxOnEnterPressed=function(self) local p=self:GetParent(); S.renameWorkspace(ws.id,self:GetText()); S.RefreshTabs(); p:Hide() end,
    }
    StaticPopup_Show("DOSSIER_NEXUS_WORKSPACE")
end

local function tabMenu(tab,ws,index)
    S.CloseWindowChildren()
    local menu=S.header.workspaceMenu
    if not menu then
        local Theme=ns.Theme
        menu=CreateFrame("Frame",nil,S.header,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(menu,"panel","accent")
        menu:SetFrameStrata("DIALOG")
        menu:EnableMouse(true)
        menu:SetSize(220,190)
        menu.buttons={}
        local function option(key,fn)
            local button=Theme.CreateButton(menu,T(key),204,22,"default",function()
                menu:Hide()
                fn(menu.ws,menu.index)
            end)
            button:SetPoint("TOPLEFT",8,-6-#menu.buttons*26)
            menu.buttons[#menu.buttons+1]=button
            return button
        end
        option("WS_RENAME",renamePopup)
        option("WS_SHARE",function(w) S.ExportWorkspaceLayout(w) end)
        option("WS_PACKAGE",function(w) S.ExportWorkspace(w) end)
        option("WS_SEND",function(w) S.ShareWorkspace(w) end)
        menu.duplicate=option("WS_DUP",function(w,i)
            local copy=ns.NexusSpec.copy(w)
            local dest=S.addWorkspace(T("WS_COPY",S.workspaceName(w,i)))
            if dest then
                copy.id,copy.name=dest.id,dest.name
                local list=S.nexus().workspaces
                list[#list]=copy
                S.selectWorkspace(copy.id)
            end
        end)
        menu.remove=option("WS_REMOVE",function(w)
            if type(StaticPopup_Show)~="function" then return end
            StaticPopupDialogs.DOSSIER_NEXUS_DELETE={text=T("WS_DELETE"),button1=T("WS_REMOVE"),
                button2=CANCEL or T("CANCEL"),timeout=0,whileDead=true,hideOnEscape=true,
                OnAccept=function() if S.removeWorkspace(w.id) then S.RefreshTabs(); S.Select("workspace") end end}
            StaticPopup_Show("DOSSIER_NEXUS_DELETE")
        end)
        S.header:HookScript("OnHide",function() menu:Hide() end)
        S.header.workspaceMenu=menu
    end
    menu.ws,menu.index=ws,index
    menu.duplicate:SetEnabled(#S.nexus().workspaces<S.MAX_WORKSPACES)
    menu.remove:SetEnabled(#S.nexus().workspaces>1)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT",tab,"BOTTOMLEFT",0,0)
    S.ShowPopup(menu)
end

local function header(frame)
    local Theme,C=ns.Theme,ns.NexusChrome
    local h=Theme.CreatePanel(frame,"header","none")
    h:SetPoint("TOPLEFT",1,-1); h:SetPoint("TOPRIGHT",-1,-1); h:SetHeight(S.TITLE)
    h:EnableMouse(true)
    h:SetScript("OnMouseDown",function(_,button) if button=="LeftButton" then frame:StartMoving() end end)
    h:SetScript("OnMouseUp",function() frame:StopMovingOrSizing(); S.SavePosition() end)
    local rule=C.rule(h,false,"border")
    rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT")
    local brand=C.text(h,"brand","text")
    brand:SetPoint("LEFT",14,0); brand:SetJustifyV("MIDDLE")
    brand:SetText("dossier"..Theme.ColorCode("accent")..".|r")
    h.title=brand
    h.sep=C.rule(h,true,"border")
    h.sep:SetPoint("LEFT",brand,"RIGHT",14,0); h.sep:SetHeight(26)
    h.close=Theme.CreateCloseButton(h,function() frame:Hide() end)
    h.close:SetPoint("RIGHT",-12,0)
    local N=ns.NexusTheme
    h.accentOrb=orb(h,T("ORB_ACCENT"),function(self) pickColor(self,N.setAccent) end)
    h.accentOrb:SetPoint("RIGHT",h.close,"LEFT",-14,0)
    h.mainOrb=orb(h,T("ORB_MAIN"),function(self) pickColor(self,N.setMain) end)
    h.mainOrb:SetPoint("RIGHT",h.accentOrb,"LEFT",-6,0)
    h.status=C.text(h,"meta","good")
    h.status:SetPoint("RIGHT",h.mainOrb,"LEFT",-14,0); h.status:SetJustifyH("RIGHT"); h.status:SetJustifyV("MIDDLE")
    h.tabs={}
    h.workspaceMenu=false
    -- M8: "+" offers an empty standard workspace or a starter for an archetype
    h.add=topTab(h,"+",function(self) S.OpenNewWorkspaceMenu(self) end)
    return h
end

function S.NewWorkspace(starter)
    local Spec=ns.NexusSpec
    local ws=S.addWorkspace()
    if not ws then return nil end
    if starter and Spec and Spec.applyStarter then
        Spec.applyStarter(ws,starter,ns.Locale.lang and ns.Locale.lang() or "de")
    end
    S.RefreshTabs(); S.Select("workspace")
    return ws
end
function S.OpenNewWorkspaceMenu(anchor)
    local Spec=ns.NexusSpec
    local full=#S.nexus().workspaces>=S.MAX_WORKSPACES
    local entries={{T("WS_NEW_STD"),function() S.NewWorkspace(nil) end,not full}}
    local lang=ns.Locale.lang and ns.Locale.lang() or "de"
    for _,st in ipairs(Spec and Spec.STARTERS or {}) do
        entries[#entries+1]={T("WS_NEW_STARTER",lang=="en" and st.en or st.de),function() S.NewWorkspace(st.id) end,not full}
    end
    return S.BoardPopup(anchor or S.header.add,entries)
end
function S.RefreshTabs()
    local h=S.header
    if not h then return end
    local n=S.nexus()
    local x=14+(h.title:GetStringWidth() or 80)+14+10
    for i,ws in ipairs(n.workspaces) do
        local tab=h.tabs[i]
        if not tab then
            tab=topTab(h,"",function(self,button)
                local current=S.nexus().workspaces[self.index]
                if not current then return end
                if button=="RightButton" then tabMenu(self,current,self.index)
                else
                    if h.workspaceMenu then h.workspaceMenu:Hide() end
                    S.selectWorkspace(current.id)
                end
            end)
            h.tabs[i]=tab
        end
        tab.index=i
        tab:SetLabel(S.workspaceName(ws,i))
        tab:SetSelected(ws.id==n.active and S.active=="workspace")
        tab:ClearAllPoints()
        tab:SetPoint("LEFT",h,"LEFT",x,0)
        tab:Show()
        x=x+tab:GetWidth()+2
    end
    for i=#n.workspaces+1,#h.tabs do h.tabs[i]:Hide() end
    h.add:ClearAllPoints()
    h.add:SetPoint("LEFT",h,"LEFT",x+2,0)
    if #n.workspaces>=S.MAX_WORKSPACES then h.add:Hide() else h.add:Show() end
end

function S.RefreshHeader()
    local h=S.header
    if not h then return end
    local N=ns.NexusTheme
    if N and N.current then h.mainOrb:SetHex(N.current.main); h.accentOrb:SetHex(N.current.accent) end
    local J,R=ns.ReloadedJournal,ns.Recording
    local status=J and J.status or "-"
    local text
    if status~="ready" then
        text=ns.Theme.ColorCode("warning").."● |r"..T("OV_STATUS",tostring(status))
    elseif R and R.settings().all==false then
        text=ns.Theme.ColorCode("danger").."● |r"..T("REC_OFF")
    else
        text=ns.Theme.ColorCode("good").."● |r"..T("REC_ACTIVE")
    end
    h.status:SetText(text)
    S.RefreshTabs()
end

function S.SavePosition()
    local f=S.frame
    if not (f and f.GetPoint) then return end
    local point,_,rel,x,y=f:GetPoint(1)
    if type(point)=="string" and type(x)=="number" then ui().position={point,rel,x,y} end
end
local function restorePosition(frame)
    local p=ui().position
    if type(p)=="table" and type(p[1])=="string" and type(p[3])=="number" and type(p[4])=="number" then
        frame:ClearAllPoints()
        frame:SetPoint(p[1],UIParent,p[2] or p[1],p[3],p[4])
    end
end

-- Window glyphs of the side rail (prototype order: workspace, HUD | recording, storage, export ... options).
S.RAIL={workspace="workspace",hud="hud",recording="recording",storage="storage",export="export",options="options"}

local function footer(frame)
    local Theme,C=ns.Theme,ns.NexusChrome
    local f=Theme.CreatePanel(frame,"header","none")
    f:SetPoint("BOTTOMLEFT",1,1); f:SetPoint("BOTTOMRIGHT",-1,1); f:SetHeight(S.FOOT)
    local rule=C.rule(f,false,"border")
    rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT")
    f.left=C.text(f,"meta","muted")
    f.left:SetPoint("LEFT",12,0); f.left:SetJustifyV("MIDDLE")
    f.right=C.text(f,"meta","muted")
    f.right:SetPoint("RIGHT",-26,0); f.right:SetJustifyH("RIGHT"); f.right:SetJustifyV("MIDDLE")
    return f
end
-- Footer line of the active page (left) and a hint (right); the version when a page sets nothing.
function S.SetFooter(left,right)
    local f=S.footer
    if not f then return end
    f.left:SetText(left or "")
    f.right:SetText(right or ("v"..tostring(ns.constants and ns.constants.VERSION or "")))
end

-- Own sizing instead of StartSizing: the client keeps a clamped window on screen by pushing its left
-- edge outwards when the cursor leaves the screen (ingame report enhanced.52). Here the top left corner
-- stays fixed and width and height stop at the screen edge.
function S.ClampSize(left,top,w,h)
    local maxW,maxH=w,h
    if UIParent and UIParent.GetRight then
        local right,bottom=tonumber(UIParent:GetRight()),tonumber(UIParent:GetBottom()) or 0
        if right and left then maxW=right-left end
        if top then maxH=top-bottom end
    end
    w=math.max(S.MIN_W,math.min(w,maxW or w))
    h=math.max(S.MIN_H,math.min(h,maxH or h))
    return math.floor(w),math.floor(h)
end
local function sizeGrip(frame)
    local grip=CreateFrame("Button",nil,frame)
    grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",-2,2)
    grip:SetFrameLevel((frame:GetFrameLevel() or 1)+20)
    local C=ns.NexusChrome
    for i=1,2 do
        local l=C.rule(grip,false,"muted")
        l:SetSize(i*6,1); l:SetPoint("BOTTOMRIGHT",-2,2+i*3)
    end
    local function stop()
        grip:SetScript("OnUpdate",nil)
        local w,h=frame:GetWidth(),frame:GetHeight()
        if type(w)=="number" and type(h)=="number" then ui().size={math.floor(w),math.floor(h)} end
        S.SavePosition()
    end
    grip:SetScript("OnMouseDown",function()
        if type(GetCursorPosition)~="function" then return end
        local left,top=frame:GetLeft(),frame:GetTop()
        if not (left and top) then return end
        local scale=frame:GetEffectiveScale() or 1
        local cx,cy=GetCursorPosition()
        cx,cy=cx/scale,cy/scale
        local dx,dy=left+frame:GetWidth()-cx,cy-(top-frame:GetHeight())
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left,top)
        grip:SetScript("OnUpdate",function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then stop(); return end
            local x,y=GetCursorPosition()
            x,y=x/scale,y/scale
            frame:SetSize(S.ClampSize(left,top,x+dx-left,top-(y-dy)))
        end)
    end)
    grip:SetScript("OnMouseUp",stop)
end

local function build()
    local Theme,C=ns.Theme,ns.NexusChrome
    if ns.NexusTheme then ns.NexusTheme.apply() end
    local size=ui().size
    local w,h=S.WIDTH,S.HEIGHT
    if type(size)=="table" and type(size[1])=="number" and type(size[2])=="number" then
        w,h=math.max(S.MIN_W,size[1]),math.max(S.MIN_H,size[2])
    end
    -- never larger than the screen (also for sizes saved by enhanced.52)
    local sw,sh=UIParent and tonumber(UIParent:GetWidth()),UIParent and tonumber(UIParent:GetHeight())
    if sw and sw>0 then w=math.max(S.MIN_W,math.min(w,math.floor(sw))) end
    if sh and sh>0 then h=math.max(S.MIN_H,math.min(h,math.floor(sh))) end
    local frame=Theme.CreateWindow("DossierStandaloneFrame",w,h)
    Theme.ApplyBackdrop(frame,"panel","edge")
    S.frame=frame
    restorePosition(frame)
    S.header=header(frame)
    S.footer=footer(frame)
    local nav=Theme.CreatePanel(frame,"header","none")
    nav:SetPoint("TOPLEFT",1,-S.TITLE-1)
    nav:SetPoint("BOTTOMLEFT",1,S.FOOT+1)
    nav:SetWidth(S.NAV)
    local navRule=C.rule(nav,true,"border")
    navRule:SetPoint("TOPRIGHT"); navRule:SetPoint("BOTTOMRIGHT")
    local body=CreateFrame("Frame",nil,frame)
    body:SetPoint("TOPLEFT",S.NAV+1,-S.TITLE-1)
    body:SetPoint("BOTTOMRIGHT",-1,S.FOOT+1)
    S.body=body
    S.tabs,S.views={},{}
    local y=-10
    for _,id in ipairs(S.NAV_ORDER) do
        local page=S.pages[id]
        if page then
            local tab=C.railButton(nav,S.RAIL[id] or "workspace",T(page.label),function() S.Select(id) end)
            if id=="options" then
                tab:SetPoint("BOTTOM",nav,"BOTTOM",0,10)
            else
                tab:SetPoint("TOP",nav,"TOP",0,y)
                y=y-59
                if id=="hud" then
                    local sep=C.rule(nav,false,"border")
                    sep:SetPoint("TOPLEFT",nav,"TOPLEFT",8,y+2); sep:SetPoint("TOPRIGHT",nav,"TOPRIGHT",-8,y+2)
                    y=y-6
                end
            end
            S.tabs[id]=tab
        end
    end
    sizeGrip(frame)
    S.SetFooter()
end

function S.Select(id)
    if not S.frame then build() end
    S.CloseWindowChildren()
    local page=S.pages[id] or S.pages[S.NAV_ORDER[1]] or S.pages[S.order[1]]
    id=page.id
    S.active=id
    for other,view in pairs(S.views) do if other~=id then view:Hide() end end
    for other,tab in pairs(S.tabs) do if tab.SetSelected then tab:SetSelected(other==id) end end
    local view=S.views[id]
    if not view then
        view=CreateFrame("Frame",nil,S.body)
        if page.full then view:SetAllPoints()
        else view:SetPoint("TOPLEFT",16,-14); view:SetPoint("BOTTOMRIGHT",-16,12) end
        page.build(view)
        S.views[id]=view
    end
    view:Show()
    if not page.full then S.SetFooter(T(page.label)) end
    if page.refresh then page.refresh(view) end
    S.RefreshHeader()
    if ns.Diag then ns.Diag.info("ui","page %s",id) end
end

function S.Show(id)
    if not S.frame then build() end
    S.frame:Show()
    S.Select(id or S.active or "workspace")
end
function S.Hide()
    if S.frame then S.CloseWindowChildren(); S.frame:Hide() end
end
function S.IsShown() return S.frame~=nil and S.frame:IsShown() end
function S.Toggle()
    if S.IsShown() then S.Hide() else S.Show() end
end
-- Language or colour change: rebuild the window with the new texts and colours.
-- Menus, dialogs and the library are made once and hang on the window; the new window needs new ones
-- (otherwise they would open on the hidden old window and stay invisible).
S.WINDOW_CHILDREN={"boardMenu","noteEditor","itemMenu","importDialog","exportDialog","libraryPanel","builder","componentBuilder","hudOptions","filterDialog","routeDialog","mapEditor","shareDialog"}
function S.ClosePopup()
    if S.activePopup then
        S.activePopup:Hide()
        S.activePopup=nil
    end
end
function S.ShowPopup(menu)
    if S.activePopup~=menu then S.ClosePopup() end
    S.activePopup=menu
    if not S.popupWatcher then
        local watcher=CreateFrame("Frame",nil,UIParent)
        watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
        watcher:SetScript("OnEvent",function()
            local frame=S.activePopup
            if frame and frame:IsShown() and frame.IsMouseOver and not frame:IsMouseOver() then
                S.ClosePopup()
            end
        end)
        S.popupWatcher=watcher
    end
    menu:Show()
end
function S.CloseWindowChildren(except)
    S.ClosePopup()
    for _,key in ipairs(S.WINDOW_CHILDREN) do
        local frame=S[key]
        if key~="libraryPanel" and frame and frame~=except then frame:Hide() end
    end
end
function S.ShowWindowChild(frame)
    S.CloseWindowChildren(frame)
    frame:Show()
end
function S.Rebuild()
    local active=S.active
    S.ClosePopup()
    if S.frame then S.SavePosition(); S.frame:Hide() end
    for _,key in ipairs(S.WINDOW_CHILDREN) do
        local f=rawget(S,key)
        if f and f.Hide then f:Hide() end
        S[key]=nil
    end
    S.frame=nil
    S.Show(active)
end

-- Opening entry used by /dossier and the minimap button.
function S.Open()
    if S.classic() and ns.UI.MainFrame then ns.UI.MainFrame:Toggle() else S.Toggle() end
end
function S.UseClassic()
    ui().classic=true
    if S.frame then S.frame:Hide() end
    if ns.UI.MainFrame then ns.UI.MainFrame:Show() end
end
function S.UseNew()
    ui().classic=false
    if ns.UI.MainFrame then ns.UI.MainFrame:Hide() end
    S.Show()
end

-- Recording ------------------------------------------------------------------------------------------
local function recordingModel(view)
    local K,R,St=ns.Catalog,ns.Recording,ns.JournalStats
    local model={}
    local recent
    function model.prepare()
        recent=St and St.byKind(St.day(time()-29*86400)) or {}
    end
    function model.state(node)
        if node.kind then
            local t=K.types[node.kind]
            if t.essential then return "locked" end
            return R.state(node.kind) and "on" or "off"
        end
        return R.categoryState(node.category)
    end
    function model.toggle(node)
        local dependents
        if node.kind then
            local t=K.types[node.kind]
            if t.essential then return end
            dependents=R.set({node.kind},not R.own(node.kind) or not R.state(node.kind))
        else
            local state=R.categoryState(node.category)
            if state=="locked" then return end
            dependents=R.setCategory(node.category,state~="on")
        end
        local names={}
        for _,kind in ipairs(dependents or {}) do names[#names+1]=L().label(K.types[kind]) end
        view.notice:SetText(#names>0 and T("REC_ALSO_OFF",table.concat(names,", ")) or T("REC_HINT"))
        view.global:SetChecked(R.settings().all~=false)
    end
    function model.info(node)
        local bytes=0
        if node.kind then bytes=(recent[node.kind] or {0,0})[2]
        else for _,kind in ipairs(R.typesOf(node.category)) do bytes=bytes+(recent[kind] or {0,0})[2] end end
        return bytes>0 and T("REC_LAST30",L().bytes(bytes)) or ""
    end
    function model.tooltip(node,tip)
        if not node.kind then return end
        local t=K.types[node.kind]
        local function names(list)
            local out={}
            for _,k in ipairs(list) do out[#out+1]=L().label(K.types[k]) end
            return table.concat(out,", ")
        end
        tip:AddLine(T("TIP_PROFILE",T("PROFILE_"..t.level)),0.6,0.8,0.8)
        if t.essential then tip:AddLine(T("TIP_ESSENTIAL"),0.6,0.8,0.8) end
        if t.persons then tip:AddLine(T("TIP_PERSONS"),0.9,0.8,0.5,true) end
        if t.gameText then tip:AddLine(T("TIP_TEXT"),0.6,0.8,0.8,true) end
        if t.volume then tip:AddLine(T("TIP_VOLUME"),0.9,0.8,0.5) end
        if K.requires[node.kind] then tip:AddLine(T("TIP_REQUIRES",names(K.requires[node.kind])),0.7,0.7,0.7,true) end
        local deps=R.dependentsOf(node.kind)
        if #deps>0 then tip:AddLine(T("TIP_DEPENDENTS",names(deps)),0.7,0.7,0.7,true) end
        local on,why=R.state(node.kind)
        if not on and why and why:find("^requires:") then
            tip:AddLine(T("TIP_REASON_requires",L().label(K.types[why:sub(10)])),0.95,0.42,0.36,true)
        end
    end
    return model
end

-- Search box with placeholder; calls onChange(text) on every change.
function S.SearchBox(parent,width,onChange)
    local Theme=ns.Theme
    local box=CreateFrame("EditBox",nil,parent,Theme.BACKDROP_TEMPLATE)
    box:SetSize(width,24)
    Theme.ApplyBackdrop(box,"dark","border")
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(8,8,0,0)
    box:SetAutoFocus(false)
    local hint=Theme.CreateText(box,"GameFontHighlightSmall","disabled")
    hint:SetPoint("LEFT",8,0)
    hint:SetText(T("REC_SEARCH"))
    -- Typing stays fluid: the tree is filtered once typing pauses for a moment (ingame test
    -- 11.12.2026: letters appeared late because every key press rebuilt the tree).
    local pending=0
    box:SetScript("OnTextChanged",function(self)
        local text=self:GetText() or ""
        if text=="" then hint:Show() else hint:Hide() end
        pending=pending+1
        local mine=pending
        if text=="" or not (C_Timer and C_Timer.After) then onChange(text); return end
        C_Timer.After(0.25,function() if mine==pending then onChange(self:GetText() or "") end end)
    end)
    box:SetScript("OnEscapePressed",function(self) self:SetText(""); self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) pending=pending+1; onChange(self:GetText() or ""); self:ClearFocus() end)
    return box
end

local function recordingBuild(view)
    local Theme=ns.Theme
    local R=ns.Recording
    local global=Theme.CreateCheckbox(view,T("REC_ACTIVE"),function(self)
        R.setAll(self:GetChecked() and true or false)
        view.tree:Refresh()
    end)
    global:SetPoint("TOPLEFT",2,-4)
    view.global=global
    local model=recordingModel(view)
    view.model=model
    local search=S.SearchBox(view,300,function(text) view.tree:SetQuery(text) end)
    search:SetPoint("TOPLEFT",0,-28)
    view.search=search
    local expand=Theme.CreateButton(view,T("REC_EXPAND"),120,24,"default",function() view.tree:ExpandAll() end)
    expand:SetPoint("LEFT",search,"RIGHT",10,0)
    local collapse=Theme.CreateButton(view,T("REC_COLLAPSE"),120,24,"default",function() view.tree:CollapseAll() end)
    collapse:SetPoint("LEFT",expand,"RIGHT",6,0)
    local tree=ns.UI.Tree.Create(view,model)
    tree.box:SetPoint("TOPLEFT",0,-60)
    tree.box:SetPoint("BOTTOMRIGHT",0,28)
    view.tree=tree
    local notice=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    notice:SetPoint("BOTTOMLEFT",2,6); notice:SetPoint("RIGHT",0,0); notice:SetJustifyH("LEFT")
    notice:SetText(T("REC_HINT"))
    view.notice=notice
end
local function recordingRefresh(view)
    view.model.prepare()
    view.global:SetChecked(ns.Recording.settings().all~=false)
    view.tree:Refresh()
end
S.RegisterPage("recording","NAV_RECORDING",recordingBuild,recordingRefresh)

-- Placeholders until P6.5 and P6.6 register the real pages under the same ids.
local function soon(view)
    local text=ns.Theme.CreateText(view,"GameFontHighlight","muted")
    text:SetPoint("TOPLEFT",4,-4); text:SetText(T("SOON"))
end
S.RegisterPage("export","NAV_EXPORT",soon)
S.RegisterPage("storage","NAV_STORAGE",soon)
