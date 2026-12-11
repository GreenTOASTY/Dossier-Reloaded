local _,ns=...
-- P6.4 The new Dossier window (standalone interface): overview, recording, AI export, storage.
-- Opened by /dossier and the minimap button. The previous window stays reachable through
-- "Classic view" until the new interface is complete (decision of the owner, 11.12.2026).
local S={WIDTH=940,HEIGHT=620,NAV=176,pages={},order={}}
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

local function header(frame)
    local Theme=ns.Theme
    local h=Theme.CreateHeader(frame,T("TITLE"),T("SUBTITLE"))
    local classic=Theme.CreateButton(h,T("CLASSIC"),110,22,"default",function()
        ui().classic=true
        frame:Hide()
        if ns.UI.MainFrame then ns.UI.MainFrame:Show() end
    end)
    classic:SetPoint("RIGHT",h.close,"LEFT",-10,0)
    h.classicButton=classic
    local lang=Theme.CreateButton(h,"",130,22,"default",function()
        L().cycle()
        S.Rebuild()
    end)
    lang:SetPoint("RIGHT",classic,"LEFT",-8,0)
    h.langButton=lang
    return h
end

local function build()
    local Theme=ns.Theme
    local frame=Theme.CreateWindow("DossierStandaloneFrame",S.WIDTH,S.HEIGHT)
    S.frame=frame
    S.header=header(frame)
    local nav=Theme.CreatePanel(frame,"header","border")
    nav:SetPoint("TOPLEFT",0,-Theme.HEADER_HEIGHT)
    nav:SetPoint("BOTTOMLEFT",0,0)
    nav:SetWidth(S.NAV)
    local body=CreateFrame("Frame",nil,frame)
    body:SetPoint("TOPLEFT",S.NAV+12,-Theme.HEADER_HEIGHT-12)
    body:SetPoint("BOTTOMRIGHT",-12,12)
    S.body=body
    S.tabs,S.views={},{}
    for i,id in ipairs(S.order) do
        local page=S.pages[id]
        local tab=Theme.CreateTab(nav,T(page.label),function() S.Select(id) end)
        tab:SetPoint("TOPLEFT",0,-10-(i-1)*34)
        tab:SetPoint("RIGHT",nav,"RIGHT",0,0)
        S.tabs[id]=tab
    end
end

function S.Select(id)
    if not S.frame then build() end
    local page=S.pages[id] or S.pages[S.order[1]]
    id=page.id
    S.active=id
    for other,view in pairs(S.views) do if other~=id then view:Hide() end end
    for other,tab in pairs(S.tabs) do if tab.SetSelected then tab:SetSelected(other==id) end end
    local view=S.views[id]
    if not view then
        view=CreateFrame("Frame",nil,S.body)
        view:SetAllPoints()
        page.build(view)
        S.views[id]=view
    end
    view:Show()
    if page.refresh then page.refresh(view) end
end

function S.Show(id)
    if not S.frame then build() end
    S.header.langButton:SetLabel(T("LANGUAGE",T("LANG_"..L().choice())))
    S.frame:Show()
    S.Select(id or S.active or "overview")
end
function S.Hide() if S.frame then S.frame:Hide() end end
function S.IsShown() return S.frame~=nil and S.frame:IsShown() end
function S.Toggle()
    if S.IsShown() then S.Hide() else S.Show() end
end
-- Language change: rebuild the window with the new texts.
function S.Rebuild()
    local active=S.active
    if S.frame then S.frame:Hide() end
    S.frame=nil
    S.Show(active)
end

-- Opening entry used by /dossier and the minimap button.
function S.Open()
    if S.classic() and ns.UI.MainFrame then ns.UI.MainFrame:Toggle() else S.Toggle() end
end
function S.UseNew()
    ui().classic=false
    if ns.UI.MainFrame then ns.UI.MainFrame:Hide() end
    S.Show()
end

-- Overview -------------------------------------------------------------------------------------------
local function overviewBuild(view)
    local Theme=ns.Theme
    local journal=Theme.CreateCard(view,T("OV_JOURNAL"))
    journal:SetPoint("TOPLEFT"); journal:SetPoint("RIGHT"); journal:SetHeight(110)
    view.status=Theme.CreateText(journal,"GameFontHighlight","text"); view.status:SetPoint("TOPLEFT",12,-30)
    view.events=Theme.CreateText(journal,"GameFontHighlightSmall","muted"); view.events:SetPoint("TOPLEFT",view.status,"BOTTOMLEFT",0,-8)
    view.today=Theme.CreateText(journal,"GameFontHighlightSmall","muted"); view.today:SetPoint("TOPLEFT",view.events,"BOTTOMLEFT",0,-6)
    local rec=Theme.CreateCard(view,T("OV_RECORDING"))
    rec:SetPoint("TOPLEFT",journal,"BOTTOMLEFT",0,-12); rec:SetPoint("RIGHT"); rec:SetHeight(90)
    view.recording=Theme.CreateText(rec,"GameFontHighlight","text"); view.recording:SetPoint("TOPLEFT",12,-30)
    view.recording:SetPoint("RIGHT",-12,0); view.recording:SetJustifyH("LEFT")
    local adjust=Theme.CreateButton(rec,T("OV_ADJUST"),180,24,"primary",function() S.Select("recording") end)
    adjust:SetPoint("BOTTOMLEFT",12,10)
    local export=Theme.CreateButton(view,T("OV_EXPORT"),180,28,"default",function() S.Select("export") end)
    export:SetPoint("TOPLEFT",rec,"BOTTOMLEFT",0,-16)
    local storage=Theme.CreateButton(view,T("OV_STORAGE"),180,28,"default",function() S.Select("storage") end)
    storage:SetPoint("LEFT",export,"RIGHT",10,0)
end
local function overviewRefresh(view)
    local J,St,R,K=ns.ReloadedJournal,ns.JournalStats,ns.Recording,ns.Catalog
    local Lx=L()
    local store=J and J.store
    view.status:SetText(T("OV_STATUS",tostring(J and J.status or "-")))
    view.events:SetText(T("OV_EVENTS",Lx.number(store and store.size or 0),Lx.number(store and store.base or 0)))
    if St then
        local today=St.day(time())
        local rows,bytes=St.total(nil,today,today)
        view.today:SetText(T("OV_TODAY",Lx.number(rows),Lx.bytes(bytes),Lx.duration(St.played(today,today))))
    end
    if R and K then
        local s=R.settings()
        if s.all==false then view.recording:SetText(T("OV_GLOBAL_OFF")) else
            local off,total=0,0
            for kind,t in pairs(K.types) do
                if not t.essential then total=total+1; if not R.state(kind) then off=off+1 end end
            end
            view.recording:SetText(off==0 and T("OV_ALL_ON") or T("OV_SOME_OFF",off,total))
        end
    end
end
S.RegisterPage("overview","NAV_OVERVIEW",overviewBuild,overviewRefresh)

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
