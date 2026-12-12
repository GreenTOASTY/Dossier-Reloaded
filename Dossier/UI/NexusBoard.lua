local _,ns=...
-- Nexus M4 - the workspace board: components at their grid or canvas places, pages, edit mode
-- (drag, resize, snap preview), annotations (text, arrow, icon) and workspace sharing (workspace/1).
-- All places and annotations live in Nexus/Layout.lua; this file only draws them and turns the
-- player's own mouse actions into Layout calls. Nothing is recalculated when the window changes
-- size or the edit mode toggles: the same stored values give the same anchors.
local S=ns.UI.Standalone
local Loc=ns.Locale
local function T(key,...) return Loc.get(key,...) end

local TEXT={
    de={PARTS_HISTORY_SHOW="Historienhinweis anzeigen",PARTS_HISTORY_HIDE="Historienhinweis ausblenden",PARTS_EDIT="Inhalt gestalten",PARTS_DONE="Fertig",PARTS_TEXT="+ Text",PARTS_ELEMENTS="Elemente",PARTS_SHAPE="Form",
        PARTS_SHOW="Einblenden: %s",PARTS_RESET="Standardanordnung",PARTS_HIDE="Ausblenden",PARTS_DELETE="Löschen",PARTS_RENAME="Text ändern",
        PARTS_LEFT="Links ausrichten",PARTS_CENTER="Mittig ausrichten",PARTS_RIGHT="Rechts ausrichten",PARTS_ASK="Text für dieses Element",
        PART_title="Titel",PART_meta="Zeitraum und Art",PART_value="Kennzahl",PART_chart="Diagramm",PART_caption="Beschriftung",PART_axis="Diagrammachsen",PART_EXTRA="Kennzahl %d",PARTS_ARROW="+ Pfeil",ARROW_right="Nach rechts",ARROW_left="Nach links",ARROW_up="Nach oben",ARROW_down="Nach unten",
        SHAPE_rect="Rechteck",SHAPE_round="Rund",SHAPE_diamond="Raute",SHAPE_triangle="Dreieck",SHAPE_none="Ohne Fläche",
        PARTS_HINT="Elemente ziehen und an ihrer Ecke skalieren; freie Blockfläche verschiebt den Block, die Blockecke ändert seine Größe. Rechtsklick: Ausrichten, Ausblenden. „Fertig“ fixiert.",
        BOARD_EDIT="Layout bearbeiten",BOARD_DONE="Bearbeitung beenden",BOARD_GRID="Raster",BOARD_CANVAS="Frei",
        BOARD_PAGE="Seite: %s",BOARD_PAGE_N="Seite %d",BOARD_NEW_PAGE="+ Neue Seite",BOARD_RENAME_PAGE="Seite umbenennen",
        BOARD_REMOVE_PAGE="Seite löschen",BOARD_REMOVE_PAGE_Q="Diese Seite mit ihren Komponenten und Anmerkungen löschen?",
        BOARD_DESIGN="Gestaltung",BOARD_ADD_TEXT="+ Text",BOARD_ADD_ARROW="+ Pfeil",BOARD_ADD_ICON="+ Symbol",
        BOARD_FOOT_GRID="Raster · 24 Spalten · %d Komponenten · %d Anmerkungen",BOARD_FOOT_CANVAS="Frei platziert · %d Komponenten · %d Anmerkungen",
        BOARD_EDIT_HINT="Ziehen verschiebt, die Ecke unten rechts ändert die Größe, Rechtsklick öffnet das Menü. Pfeile: Enden einzeln ziehen.",
        BOARD_NEW_TEXT="Text",NOTE_TITLE="Anmerkung bearbeiten",NOTE_TEXT="Text (mehrzeilig)",NOTE_SIZE="Größe",
        NOTE_ALIGN_H="Waagrecht",NOTE_ALIGN_V="Senkrecht",NOTE_ROT="Drehung %d°",NOTE_COLOR="Farbe",NOTE_PICK="Farbwähler …",
        NOTE_BG="Hintergrund",NOTE_ICON="Symbol",NOTE_THICK="Stärke",NOTE_SAVE="Übernehmen",NOTE_DELETE="Löschen",
        NOTE_EDIT="Bearbeiten",NOTE_INVALID="Ungültig: %s",
        A_LEFT="Links",A_CENTER="Mitte",A_RIGHT="Rechts",A_TOP="Oben",A_MIDDLE="Mitte",A_BOTTOM="Unten",
        ICON_star="Stern",ICON_circle="Kreis",ICON_diamond="Raute",ICON_triangle="Dreieck",ICON_moon="Mond",ICON_square="Quadrat",
        ICON_cross="Kreuz",ICON_skull="Totenkopf",ICON_coin="Münze",ICON_quest="Quest",ICON_flag="Fahne",ICON_info="Frage",
        WS_SHARE="Workspace teilen (mit Layout)",WS_SHARE_TITLE="Workspace als Text (Seiten, Layout, Anmerkungen, eigene Komponenten)",
        IMP_WORKSPACE="Workspace „%s“: %d Seite(n), %d Komponente(n), %d Anmerkung(en), %d eigene Definition(en).",
        IMP_WS_DONE="Workspace „%s“ angelegt.",IMP_WS_FULL="Höchstens %d Workspaces. Erst einen entfernen.",
        E_PAGES="Seitenliste fehlt oder ist zu lang",E_PAGE="Ungültige Seite",E_ITEMS="Ungültige Komponentenliste",
        E_REF="Komponente unbekannt",E_NOTES="Ungültige Anmerkungsliste",E_NOTE="Ungültige Anmerkung",E_COMPONENTS="Ungültige Definitionsliste",
        E_COMPONENT="Ungültige Definition"},
    en={PARTS_HISTORY_SHOW="Show history notice",PARTS_HISTORY_HIDE="Hide history notice",PARTS_EDIT="Design content",PARTS_DONE="Done",PARTS_TEXT="+ Text",PARTS_ELEMENTS="Elements",PARTS_SHAPE="Shape",
        PARTS_SHOW="Show: %s",PARTS_RESET="Default arrangement",PARTS_HIDE="Hide",PARTS_DELETE="Delete",PARTS_RENAME="Change text",
        PARTS_LEFT="Align left",PARTS_CENTER="Align centre",PARTS_RIGHT="Align right",PARTS_ASK="Text for this element",
        PART_title="Title",PART_meta="Period and kind",PART_value="Value",PART_chart="Chart",PART_caption="Caption",PART_axis="Chart axes",PART_EXTRA="Value %d",PARTS_ARROW="+ Arrow",ARROW_right="Right",ARROW_left="Left",ARROW_up="Up",ARROW_down="Down",
        SHAPE_rect="Rectangle",SHAPE_round="Round",SHAPE_diamond="Diamond",SHAPE_triangle="Triangle",SHAPE_none="No surface",
        PARTS_HINT="Drag elements and resize them at their corner; the free block area moves the block, the block corner resizes it. Right-click: align, hide. \"Done\" fixes.",
        BOARD_EDIT="Edit layout",BOARD_DONE="Finish editing",BOARD_GRID="Grid",BOARD_CANVAS="Free",
        BOARD_PAGE="Page: %s",BOARD_PAGE_N="Page %d",BOARD_NEW_PAGE="+ New page",BOARD_RENAME_PAGE="Rename page",
        BOARD_REMOVE_PAGE="Delete page",BOARD_REMOVE_PAGE_Q="Delete this page with its components and annotations?",
        BOARD_DESIGN="Design",BOARD_ADD_TEXT="+ Text",BOARD_ADD_ARROW="+ Arrow",BOARD_ADD_ICON="+ Icon",
        BOARD_FOOT_GRID="Grid · 24 columns · %d components · %d annotations",BOARD_FOOT_CANVAS="Free placement · %d components · %d annotations",
        BOARD_EDIT_HINT="Drag to move, the bottom right corner resizes, right click opens the menu. Arrows: drag each end.",
        BOARD_NEW_TEXT="Text",NOTE_TITLE="Edit annotation",NOTE_TEXT="Text (multi-line)",NOTE_SIZE="Size",
        NOTE_ALIGN_H="Horizontal",NOTE_ALIGN_V="Vertical",NOTE_ROT="Rotation %d°",NOTE_COLOR="Colour",NOTE_PICK="Colour picker …",
        NOTE_BG="Background",NOTE_ICON="Icon",NOTE_THICK="Thickness",NOTE_SAVE="Apply",NOTE_DELETE="Delete",
        NOTE_EDIT="Edit",NOTE_INVALID="Invalid: %s",
        A_LEFT="Left",A_CENTER="Centre",A_RIGHT="Right",A_TOP="Top",A_MIDDLE="Middle",A_BOTTOM="Bottom",
        ICON_star="Star",ICON_circle="Circle",ICON_diamond="Diamond",ICON_triangle="Triangle",ICON_moon="Moon",ICON_square="Square",
        ICON_cross="Cross",ICON_skull="Skull",ICON_coin="Coin",ICON_quest="Quest",ICON_flag="Flag",ICON_info="Question",
        WS_SHARE="Share workspace (with layout)",WS_SHARE_TITLE="Workspace as text (pages, layout, annotations, own components)",
        IMP_WORKSPACE="Workspace \"%s\": %d page(s), %d component(s), %d annotation(s), %d own definition(s).",
        IMP_WS_DONE="Workspace \"%s\" created.",IMP_WS_FULL="At most %d workspaces. Remove one first.",
        E_PAGES="Page list missing or too long",E_PAGE="Invalid page",E_ITEMS="Invalid component list",
        E_REF="Unknown component",E_NOTES="Invalid annotation list",E_NOTE="Invalid annotation",E_COMPONENTS="Invalid definition list",
        E_COMPONENT="Invalid definition"},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do Loc.TEXT[lang][k]=v end end

local function lang() return Loc.lang and Loc.lang() or "de" end
local function L() return ns.NexusLayout end
local function rgb(hex)
    hex=type(hex)=="string" and hex:match("^#(%x%x%x%x%x%x)$")
    if not hex then return 1,1,1 end
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
local function ws() return S.activeWorkspace() end
local function kindOf(item) return L().kindOf(ns.NexusSpec.get(item.ref)) end

-- Icon textures: raid target icons (always part of the client) and a few standard icons.
local RAID={star=1,circle=2,diamond=3,triangle=4,moon=5,square=6,cross=7,skull=8}
local FILES={coin="Interface\\Icons\\INV_Misc_Coin_01",quest="Interface\\GossipFrame\\AvailableQuestIcon",
    flag="Interface\\Icons\\INV_BannerPVP_02",info="Interface\\Icons\\INV_Misc_QuestionMark"}
local function setIcon(tex,id)
    local n=RAID[id]
    if n then
        tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        local col,row=(n-1)%4,math.floor((n-1)/4)
        tex:SetTexCoord(col*0.25,(col+1)*0.25,row*0.25,(row+1)*0.25)
    else
        tex:SetTexture(FILES[id] or FILES.info)
        tex:SetTexCoord(0,1,0,1)
    end
end

-- Small menu used for pages, the design menu and annotations ---------------------------------------
local function popup(anchor,entries)
    local Theme=ns.Theme
    local m=S.boardMenu
    if not m then
        m=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(m,"header","edge")
        m:SetFrameStrata("FULLSCREEN_DIALOG"); m:EnableMouse(true)
        m:SetClampedToScreen(true)
        m.buttons={}
        S.boardMenu=m
    end
    for _,b in ipairs(m.buttons) do b:Hide() end
    for i,e in ipairs(entries) do
        local b=m.buttons[i]
        if not b then
            b=Theme.CreateButton(m,"",184,22,"ghost",function() m:Hide(); if b.fn then b.fn() end end)
            b:SetPoint("TOPLEFT",8,-6-(i-1)*26)
            m.buttons[i]=b
        end
        b:SetLabel(e[1]); b.fn=e[2]
        if e[3]==false then b:Disable() else b:Enable() end
        b:Show()
    end
    local height=10+#entries*26
    m:SetSize(200,height)
    m:ClearAllPoints()
    local below=anchor:GetBottom()
    if type(below)=="number" and below<height+2 then
        m:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,2)
    else
        m:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-2)
    end
    S.ShowPopup(m)
    m.entries=entries
    return m
end
S.BoardPopup=popup

local function confirm(key,text,onAccept)
    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then onAccept(); return end
    StaticPopupDialogs[key]={text=text,button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),timeout=0,whileDead=true,
        hideOnEscape=true,preferredIndex=3,OnAccept=onAccept}
    StaticPopup_Show(key)
end
local function ask(key,title,value,onAccept,maxLetters)
    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then return end
    StaticPopupDialogs[key]={text=title,button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),hasEditBox=true,maxLetters=maxLetters or 24,
        timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnShow=function(self) local box=self.editBox or self.EditBox; if box then box:SetText(value or ""); box:HighlightText() end end,
        OnAccept=function(self) local box=self.editBox or self.EditBox; onAccept(box and box:GetText()) end,
        EditBoxOnEnterPressed=function(self) onAccept(self:GetText()); self:GetParent():Hide() end}
    StaticPopup_Show(key)
end

-- Toolbar ------------------------------------------------------------------------------------------
function S.PageName(w,index)
    index=tonumber(index) or 1
    local p=L().pages(w)[index]
    return p and p.name or T("BOARD_PAGE_N",index)
end
local function refresh() S.RefreshBoard() end
function S.RefreshBoard()
    local view=S.views and S.views.workspace
    if not view then return end
    view.dirty=true
    S.pages.workspace.refresh(view)
end
function S.SelectPage(index)
    if L().selectPage(ws(),index) then refresh() end
end
function S.AddPage(name)
    local index=L().addPage(ws(),name)
    if index then refresh() end
    return index
end
function S.OpenPageMenu(anchor)
    local w=ws()
    local entries={}
    for i in ipairs(L().pages(w)) do
        entries[#entries+1]={(i==w.page and "» " or "   ")..S.PageName(w,i),function() S.SelectPage(i) end}
    end
    entries[#entries+1]={T("BOARD_NEW_PAGE"),function() S.AddPage() end,#L().pages(w)<L().MAX_PAGES}
    entries[#entries+1]={T("BOARD_RENAME_PAGE"),function()
        ask("DOSSIER_NEXUS_PAGE",T("BOARD_RENAME_PAGE"),S.PageName(w,w.page),function(text)
            L().renamePage(w,w.page,text); refresh()
        end)
    end}
    entries[#entries+1]={T("BOARD_REMOVE_PAGE"),function()
        confirm("DOSSIER_NEXUS_PAGE_DELETE",T("BOARD_REMOVE_PAGE_Q"),function() if L().removePage(w,w.page) then refresh() end end)
    end,#L().pages(w)>1}
    entries[#entries+1]={T("CANCEL"),function() end}
    return popup(anchor or S.views.workspace.pageButton,entries)
end
function S.SetBoardMode(mode)
    local view=S.views.workspace
    local w=ws()
    local cell=L().cell(view.content:GetWidth() or 740)
    if L().setLayout(w,mode,kindOf,cell,ns.NexusSpec.items(w)) then refresh() end
end
function S.ToggleEdit(on)
    local view=S.views.workspace
    if on==nil then on=not view.editing end
    view.editing=on and true or false
    if not view.editing then view.drag=nil; view.partCard=nil end
    refresh()
    return view.editing
end

-- M4d: tools on the right of the toolbar (prototype order: page, Grid | Canvas, edit, library).
function S.BuildBoardBar(view)
    local Theme,C=ns.Theme,ns.NexusChrome
    local main=view.main or view
    local bar=CreateFrame("Frame",nil,main)
    bar:SetPoint("TOPRIGHT",main,"TOPRIGHT",-16,-20); bar:SetSize(10,24)
    view.libraryButton=S.Chip(bar,T("LIB_OPEN"),function() S.ToggleLibrary() end,96)
    view.libraryButton:SetPoint("TOPRIGHT",0,0)
    view.editButton=Theme.CreateButton(bar,T("BOARD_EDIT"),150,22,"default",function() S.ToggleEdit(true) end)
    view.editButton:SetPoint("RIGHT",view.libraryButton,"LEFT",-6,0)
    view.doneButton=Theme.CreateButton(bar,T("BOARD_DONE"),150,22,"primary",function() S.ToggleEdit(false) end)
    view.doneButton:SetPoint("RIGHT",view.libraryButton,"LEFT",-6,0)
    view.doneButton:Hide()
    view.modeSeg=C.seg(bar,{{"grid",T("BOARD_GRID"),"grid"},{"canvas",T("BOARD_CANVAS"),"canvas"}},function(id) S.SetBoardMode(id) end)
    view.modeSeg:SetPoint("RIGHT",view.editButton,"LEFT",-6,0)
    view.pageButton=C.dropdown(bar,140,function(self) S.OpenPageMenu(self) end)
    view.pageButton:SetPoint("RIGHT",view.modeSeg,"LEFT",-6,0)
    view.boardBar=bar
    -- faint grid lines (columns and rows), only while editing; dotted look in canvas mode is not drawn
    view.rowGuides={}
    view.guides={}
    for i=1,L().COLS-1 do
        local g=view.content:CreateTexture(nil,"BACKGROUND")
        g:SetColorTexture(1,1,1,0.06)
        g:Hide()
        view.guides[i]=g
    end
    view.preview=CreateFrame("Frame",nil,view.content,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(view.preview,"dark","accent")
    view.preview:SetFrameLevel((view.content:GetFrameLevel() or 1)+40)
    view.preview:Hide()
    -- annotations lie above the cards; the layer itself never takes the mouse
    view.noteLayer=CreateFrame("Frame",nil,view.content)
    view.noteLayer:SetPoint("TOPLEFT"); view.noteLayer:SetPoint("BOTTOMRIGHT")
    view.noteLayer:SetFrameLevel((view.content:GetFrameLevel() or 1)+30)
    view.noteLayer:EnableMouse(false)
    view.notePool={text={},arrow={},icon={}}
end

-- Dragging -------------------------------------------------------------------------------------------
local function cursor(frame)
    local x,y=GetCursorPosition()
    local s=frame:GetEffectiveScale() or 1
    return x/s,y/s
end
local function finishDrag(view,cancel)
    local d=rawget(view,"drag")
    if not d then return end
    if not cancel and d.moved then d:update() end
    view.drag=nil
    if rawget(view,"preview") then view.preview:Hide() end
    if rawget(view,"hudPreview") then view.hudPreview:Hide() end
    view.content:SetScript("OnUpdate",nil)
    local redraw=rawget(view,"redraw") or refresh
    if cancel or not d.commit then
        if d.moved then redraw() end
        return
    end
    d.commit()
    redraw()
end
local function startDrag(view,update,allowInView)
    if (not view.editing and not allowInView) or type(GetCursorPosition)~="function" then return end
    if rawget(view,"drag") then finishDrag(view,true) end
    local cx,cy=cursor(view.content)
    local d={cx=cx,cy=cy}
    view.drag=d
    function d:update()
        local x,y=cursor(view.content)
        local dx,dy=x-self.cx,self.cy-y
        self.moved=self.moved or math.abs(dx)+math.abs(dy)>=4
        if self.moved then self.commit=update(dx,dy,x,y) end
    end
    view.content:SetScript("OnUpdate",function()
        d:update()
        if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then finishDrag(view) end
    end)
    d.finish=function() d:update(); finishDrag(view) end
    return d
end
function S.CancelBoardDrag(view)
    if view and rawget(view,"drag") then finishDrag(view,true) end
end
S.FinishBoardDrag=function() local v=S.views.workspace; if v then finishDrag(v) end end

-- Card places ------------------------------------------------------------------------------------------
local function place(frame,content,x,y,w,h)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",content,"TOPLEFT",x,-y)
    frame:SetSize(w,h)
    frame.anchor={x=x,y=y,w=w,h=h}
    if S.AdaptCard then S.AdaptCard(frame,w,h) end
end

local function contains(frame,x,y)
    local l,b,w,h=frame:GetRect()
    return type(l)=="number" and x>=l and x<=l+w and y>=b and y<=b+h
end

function S.AddLibraryCardAt(view,id,x,y)
    local w=ws()
    local Spec,Layout=ns.NexusSpec,L()
    local index=Spec.addItem(w,id)
    if not index then return end
    local items=Spec.items(w)
    local size=Layout.SIZE[kindOf(items[index])]
    if Layout.page(w).layout=="grid" then
        local gx,gy=Layout.snap(x,y,view.cell)
        items[index].pos={x=0,y=0,w=size[1],h=size[2]}
        Layout.move(items,index,gx,gy)
    else
        local _,_,width,height=Layout.rect({x=0,y=0,w=size[1],h=size[2]},view.cell)
        items[index].free={x=0,y=0,w=width,h=height}
        Layout.moveFree(items,index,x,y)
    end
    return index
end

function S.StartLibraryDrag(view,id)
    local w=ws()
    local page=L().page(w)
    return startDrag(view,function(_,_,x,y)
        local Spec,Layout=ns.NexusSpec,L()
        local def=Spec.get(id)
        if not (def and w==ws() and page==Layout.page(w) and contains(view.scroll,x,y) and #Spec.items(w)<Spec.MAX_ITEMS) then
            view.preview:Hide()
            return
        end
        local left,top=view.content:GetLeft(),view.content:GetTop()
        if not (left and top) then return end
        local px,py=math.max(0,x-left),math.max(0,top-y)
        local size=Layout.SIZE[Layout.kindOf(def)]
        local _,_,width,height=Layout.rect({x=0,y=0,w=size[1],h=size[2]},view.cell)
        if page.layout=="grid" then
            local gx,gy=Layout.snap(px,py,view.cell)
            px,py=Layout.rect({x=math.min(gx,Layout.COLS-size[1]),y=math.min(gy,Layout.MAX_Y),w=size[1],h=size[2]},view.cell)
        end
        place(view.preview,view.content,px,py,width,height)
        view.preview:Show()
        return function() S.AddLibraryCardAt(view,id,px,py) end
    end,true)
end

local function editOverlay(view,card)
    local Theme=ns.Theme
    local o=rawget(card,"edit")
    if o then return o end
    o=CreateFrame("Frame",nil,card,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(o,"dark","accent")
    Theme.SetBackdropAlpha(o,"dark","accent",0.25)
    o:SetAllPoints(card)
    o:SetFrameLevel((card:GetFrameLevel() or 1)+5)
    o:EnableMouse(true)
    o.grip=CreateFrame("Frame",nil,o)
    o.grip:SetSize(16,16); o.grip:SetPoint("BOTTOMRIGHT",0,0)
    o.grip:SetFrameLevel((card:GetFrameLevel() or 1)+12)
    o.grip:EnableMouse(true)
    o.grip.tex=o.grip:CreateTexture(nil,"OVERLAY")
    o.grip.tex:SetAllPoints(); o.grip.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    local function items() return ns.NexusSpec.items(ws()) end
    local function drawGeometry(x,y,w,h,resize)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",view.content,"TOPLEFT",x,-y)
        if resize then
            card:SetSize(w,h)
            S.DrawCardForSize(card,w,h,ws())
        end
        if rawget(view,"partCard")==card then
            card.anchor={x=x,y=y,w=w,h=h}
            S.LayoutPartEditor(view,card)
        end
    end
    local function moveBlock(_,button)
        if button~="LeftButton" then return end
        local w=ws()
        local mode=L().page(w).layout
        local a=card.anchor
        local item=items()[card.index]
        startDrag(view,function(dx,dy,cx,cy)
            if rawget(view,"partCard")~=card and S.AddHUDCard and not contains(S.frame,cx,cy) then
                view.preview:Hide()
                local rootScale=UIParent:GetEffectiveScale() or 1
                local scale=(view.content:GetEffectiveScale() or 1)/rootScale
                local x=(view.content:GetLeft()+a.x+dx)*scale
                local y=(view.content:GetTop()-a.y-dy)*scale
                local width,height=a.w*scale,a.h*scale
                if not rawget(view,"hudPreview") then
                    local ghost=Theme.CreatePanel(S.frame,"none","accent")
                    ghost:SetFrameStrata("TOOLTIP")
                    view.hudPreview=ghost
                end
                local ghost=view.hudPreview
                ghost:ClearAllPoints()
                ghost:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
                ghost:SetSize(width,height)
                ghost:Show()
                return function() S.AddHUDCard(item,w,width,height,x,y) end
            end
            if rawget(view,"hudPreview") then view.hudPreview:Hide() end
            local x,y=math.max(0,a.x+dx),math.max(0,a.y+dy)
            if mode=="grid" then
                local gx,gy=L().snap(x,y,view.cell)
                local pos=items()[card.index].pos
                local px,py,pw,ph=L().rect({x=math.max(0,math.min(gx,L().COLS-pos.w)),y=math.max(0,gy),w=pos.w,h=pos.h},view.cell)
                drawGeometry(px,py,pw,ph,false)
                place(view.preview,view.content,px,py,pw,ph); view.preview:Show()
                return function() L().move(items(),card.index,gx,gy) end
            end
            drawGeometry(x,y,a.w,a.h,false)
            place(view.preview,view.content,x,y,a.w,a.h)
            view.preview:Show()
            return function() L().moveFree(items(),card.index,x,y) end
        end)
    end
    o.startMove=moveBlock
    o:SetScript("OnMouseDown",moveBlock)
    o:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then S.OpenItemMenu(card) elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    local function resizeBlock(_,button)
        if button~="LeftButton" then return end
        local mode=L().page(ws()).layout
        local a=card.anchor
        startDrag(view,function(dx,dy)
            local w,h=math.max(1,a.w+dx),math.max(1,a.h+dy)
            if mode=="grid" then
                local pos=items()[card.index].pos
                local gw=math.max(1,math.min(L().COLS-pos.x,math.floor((w+L().GAP)/(view.cell+L().GAP)+0.5)))
                local gh=math.max(1,math.min(120,math.floor((h+L().GAP)/(L().ROW+L().GAP)+0.5)))
                local px,py,pw,ph=L().rect({x=pos.x,y=pos.y,w=gw,h=gh},view.cell)
                drawGeometry(px,py,pw,ph,true)
                place(view.preview,view.content,px,py,pw,ph); view.preview:Show()
                return function() L().resize(items(),card.index,gw,gh,kindOf(items()[card.index])) end
            end
            w,h=math.max(40,w),math.max(24,h)
            drawGeometry(a.x,a.y,w,h,true)
            return function() L().resizeFree(items(),card.index,w,h) end
        end)
    end
    o.startResize=resizeBlock
    o.grip:SetScript("OnMouseDown",resizeBlock)
    o.grip:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then S.OpenItemMenu(card)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    card.edit=o
    return o
end

-- Annotations -------------------------------------------------------------------------------------------
local function noteFrame(view,kind,n)
    local pool=view.notePool[kind]
    local f=pool[n]
    if f then return f end
    local layer=view.noteLayer
    f=CreateFrame("Frame",nil,layer)
    f.kind=kind
    f:SetFrameLevel((layer:GetFrameLevel() or 1)+1)
    if kind=="text" then
        f.bg=f:CreateTexture(nil,"BACKGROUND"); f.bg:SetAllPoints()
        f.text=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f.text:SetAllPoints()
    elseif kind=="icon" then
        f.tex=f:CreateTexture(nil,"ARTWORK"); f.tex:SetAllPoints()
    else
        f.lines={layer:CreateLine(nil,"OVERLAY"),layer:CreateLine(nil,"OVERLAY"),layer:CreateLine(nil,"OVERLAY")}
        f.handles={}
        for i=1,3 do
            local h=CreateFrame("Frame",nil,layer)
            h:SetSize(14,14); h:SetFrameLevel((layer:GetFrameLevel() or 1)+3)
            h.tex=h:CreateTexture(nil,"OVERLAY"); h.tex:SetAllPoints(); h.tex:SetColorTexture(1,1,1,0.5)
            f.handles[i]=h
        end
    end
    pool[n]=f
    return f
end

local function drawArrow(view,f,n)
    local layer=view.noteLayer
    local r,g,b=rgb(n.color)
    local len,angle=L().arrowGeometry(n)
    local head=math.min(len*0.6,8+n.size*2)
    local function at(line,x1,y1,x2,y2)
        line:SetStartPoint("TOPLEFT",layer,x1,-y1)
        line:SetEndPoint("TOPLEFT",layer,x2,-y2)
        line:SetThickness(n.size)
        line:SetColorTexture(r,g,b,1)
        line:Show()
    end
    at(f.lines[1],n.x,n.y,n.x2,n.y2)
    for i,side in ipairs({1,-1}) do
        local a=angle+math.pi+side*math.pi/6
        at(f.lines[i+1],n.x2,n.y2,n.x2+head*math.cos(a),n.y2-head*math.sin(a))
    end
    f.anchor={x=n.x,y=n.y,x2=n.x2,y2=n.y2}
end

local function noteDrag(view,index,part)
    local w=ws()
    local n=L().page(w).notes[index]
    if not n then return end
    local start={x=n.x,y=n.y,x2=n.x2,y2=n.y2}
    startDrag(view,function(dx,dy)
        dx,dy=math.floor(dx+0.5),math.floor(dy+0.5)
        local changes
        if part=="tail" then changes={x=start.x+dx,y=start.y+dy}
        elseif part=="tip" then changes={x2=start.x2+dx,y2=start.y2+dy}
        else
            changes={x=start.x+dx,y=start.y+dy}
            if n.kind=="arrow" then changes.x2,changes.y2=start.x2+dx,start.y2+dy end
        end
        local preview={}
        for k,v in pairs(n) do preview[k]=v end
        for k,v in pairs(changes) do preview[k]=math.max(0,v) end
        if n.kind=="arrow" then drawArrow(view,view.notePool.arrow[view.noteIndex[index]],preview)
        else
            local f=view.notePool[n.kind][view.noteIndex[index]]
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",view.noteLayer,"TOPLEFT",preview.x,-preview.y)
        end
        return function() L().setNote(w,index,changes) end
    end)
end

function S.OpenNoteMenu(anchor,index)
    return popup(anchor,{{T("NOTE_EDIT"),function() S.OpenNoteEditor(index) end},
        {T("NOTE_DELETE"),function() L().removeNote(ws(),index); refresh() end},{T("CANCEL"),function() end}})
end

local function bindNote(view,f,index,editing)
    f.index=index
    local function down(part) return function(_,button) if button=="LeftButton" then noteDrag(view,index,part) end end end
    local function up(_,button)
        if button=="RightButton" then S.OpenNoteMenu(f,index)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end
    if f.kind=="arrow" then
        for i,h in ipairs(f.handles) do
            h:EnableMouse(editing)
            h:SetScript("OnMouseDown",down(i==1 and "tail" or i==2 and "tip" or "move"))
            h:SetScript("OnMouseUp",up)
            if editing then h:Show() else h:Hide() end
        end
    else
        f:EnableMouse(editing)
        f:SetScript("OnMouseDown",down("move"))
        f:SetScript("OnMouseUp",up)
    end
end

local function layoutNotes(view,w)
    local notes=L().page(w).notes
    local used={text=0,arrow=0,icon=0}
    view.noteIndex={}
    for _,kind in pairs({"text","arrow","icon"}) do
        for _,f in ipairs(view.notePool[kind]) do
            f:Hide()
            if f.kind=="arrow" then for _,l in ipairs(f.lines) do l:Hide() end; for _,h in ipairs(f.handles) do h:Hide() end end
        end
    end
    for index,n in ipairs(notes) do
        used[n.kind]=used[n.kind]+1
        local f=noteFrame(view,n.kind,used[n.kind])
        view.noteIndex[index]=used[n.kind]
        local r,g,b=rgb(n.color)
        if n.kind=="text" then
            place(f,view.noteLayer,n.x,n.y,n.w,n.h)
            local font,_,flags=(GameFontHighlight and GameFontHighlight.GetFont and GameFontHighlight:GetFont())
            if font then f.text:SetFont(font,n.size,flags or "") end
            f.text:SetText(n.text)
            f.text:SetTextColor(r,g,b)
            f.text:SetJustifyH(n.alignH)
            f.text:SetJustifyV(n.alignV)
            if f.text.SetRotation then f.text:SetRotation(math.rad(n.rot)) end
            if n.bg then local br,bg,bb=rgb(n.bg); f.bg:SetColorTexture(br,bg,bb,0.7); f.bg:Show() else f.bg:Hide() end
            f:Show()
        elseif n.kind=="icon" then
            place(f,view.noteLayer,n.x,n.y,n.w,n.w)
            setIcon(f.tex,n.icon)
            if n.color~="#ffffff" then f.tex:SetVertexColor(r,g,b) else f.tex:SetVertexColor(1,1,1) end
            if f.tex.SetRotation then f.tex:SetRotation(math.rad(n.rot)) end
            f:Show()
        else
            drawArrow(view,f,n)
            local mx,my=(n.x+n.x2)/2,(n.y+n.y2)/2
            for i,p in ipairs({{n.x,n.y},{n.x2,n.y2},{mx,my}}) do
                local h=f.handles[i]
                h:ClearAllPoints(); h:SetPoint("CENTER",view.noteLayer,"TOPLEFT",p[1],-p[2])
            end
        end
        bindNote(view,f,index,view.editing)
    end
    return #notes
end

function S.AddNote(kind)
    local view=S.views.workspace
    local w=ws()
    local top=math.floor((tonumber(view.scroll and view.scroll:GetVerticalScroll()) or 0)+0.5)
    local def={text={kind="text",x=20,y=top+20,w=220,h=60,text=T("BOARD_NEW_TEXT"),size=16,color="#ffffff",bg="#000000"},
        arrow={kind="arrow",x=40,y=top+80,x2=160,y2=top+40,color="#ffd100",size=3},
        icon={kind="icon",x=40,y=top+40,w=32,icon="star",color="#ffffff"}}
    local index=L().addNote(w,def[kind])
    if not index then return nil end
    if not view.editing then view.editing=true end
    refresh()
    if kind~="arrow" then S.OpenNoteEditor(index) end
    return index
end

-- Annotation editor ---------------------------------------------------------------------------------------
local SIZES,THICK,ICON_SIZES={10,12,14,18,24,32},{2,3,5,8},{24,32,48,64}
local COLORS={"#ffffff","#a0a0a0","#ffd100","#ff8000","#ff4040","#40c040","#4090ff","#c080ff"}
function S.OpenNoteEditor(index)
    local Theme=ns.Theme
    local w=ws()
    local n=L().page(w).notes[index]
    if not n then return nil end
    local d=S.noteEditor
    if not d then
        d=S.Dialog(T("NOTE_TITLE"),560,420)
        local box=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetPoint("TOPLEFT",14,-56); box:SetPoint("RIGHT",-14,0); box:SetHeight(90)
        local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-26,6)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject("GameFontHighlight")
        edit:SetWidth(490); edit:SetMaxLetters(L().MAX_NOTE_TEXT)
        edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true); box:SetScript("OnMouseDown",function() edit:SetFocus() end)
        d.box,d.edit=box,edit
        d.textLabel=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.textLabel:SetPoint("BOTTOMLEFT",box,"TOPLEFT",0,4); d.textLabel:SetText(T("NOTE_TEXT"))
        local function row(y,label)
            local t=Theme.CreateText(d,"GameFontHighlightSmall","muted")
            t:SetPoint("TOPLEFT",14,y); t:SetWidth(90); t:SetText(label)
            return t
        end
        local function chips(y,label,values,name,width)
            local list={label=row(y,label)}
            for i,v in ipairs(values) do
                local c=S.Chip(d,tostring(v[2]),function() d.pending[name]=v[1]; S.RefreshNoteEditor() end,width or 56)
                c:SetPoint("TOPLEFT",110+(i-1)*((width or 56)+4),y+4)
                c.value=v[1]
                list[i]=c
            end
            d.groups[name]=list
            return list
        end
        d.groups={}
        local sizes,thick,iconSizes,ah,av,icons={}, {}, {}, {}, {}, {}
        for _,v in ipairs(SIZES) do sizes[#sizes+1]={v,v} end
        for _,v in ipairs(THICK) do thick[#thick+1]={v,v} end
        for _,v in ipairs(ICON_SIZES) do iconSizes[#iconSizes+1]={v,v} end
        for _,v in ipairs({"LEFT","CENTER","RIGHT"}) do ah[#ah+1]={v,T("A_"..v)} end
        for _,v in ipairs({"TOP","MIDDLE","BOTTOM"}) do av[#av+1]={v,T("A_"..v)} end
        chips(-160,T("NOTE_SIZE"),sizes,"size")
        chips(-160,T("NOTE_THICK"),thick,"thick")
        chips(-160,T("NOTE_SIZE"),iconSizes,"w")
        chips(-188,T("NOTE_ALIGN_H"),ah,"alignH",80)
        chips(-216,T("NOTE_ALIGN_V"),av,"alignV",80)
        for i,id in ipairs(ns.NexusLayout.ICONS) do icons[i]={id,T("ICON_"..id)} end
        -- icons: two rows of six
        local iconList={label=row(-188,T("NOTE_ICON"))}
        for i,v in ipairs(icons) do
            local c=S.Chip(d,v[2],function() d.pending.icon=v[1]; S.RefreshNoteEditor() end,70)
            c:SetPoint("TOPLEFT",110+((i-1)%6)*74,-184-math.floor((i-1)/6)*26)
            c.value=v[1]
            iconList[i]=c
        end
        d.groups.icon=iconList
        d.rotLabel=row(-244,"")
        d.rotMinus=Theme.CreateButton(d,"-15°",56,22,"default",function() d.pending.rot=((d.pending.rot or 0)-15)%360; S.RefreshNoteEditor() end)
        d.rotMinus:SetPoint("TOPLEFT",110,-240)
        d.rotPlus=Theme.CreateButton(d,"+15°",56,22,"default",function() d.pending.rot=((d.pending.rot or 0)+15)%360; S.RefreshNoteEditor() end)
        d.rotPlus:SetPoint("LEFT",d.rotMinus,"RIGHT",4,0)
        d.rotZero=Theme.CreateButton(d,"0°",44,22,"default",function() d.pending.rot=0; S.RefreshNoteEditor() end)
        d.rotZero:SetPoint("LEFT",d.rotPlus,"RIGHT",4,0)
        d.colorLabel=row(-276,T("NOTE_COLOR"))
        d.swatches={}
        for i,hex in ipairs(COLORS) do
            local s=CreateFrame("Button",nil,d)
            s:SetSize(22,22); s:SetPoint("TOPLEFT",110+(i-1)*26,-272)
            s.tex=s:CreateTexture(nil,"ARTWORK"); s.tex:SetAllPoints(); s.tex:SetColorTexture(rgb(hex))
            s:SetScript("OnClick",function() d.pending.color=hex; S.RefreshNoteEditor() end)
            d.swatches[i]=s
        end
        d.pick=Theme.CreateButton(d,T("NOTE_PICK"),120,22,"default",function()
            ns.NexusTheme.pick(d.pending.color,function(hex) d.pending.color=hex; S.RefreshNoteEditor() end,function(hex)
                if hex then d.pending.color=hex end; S.RefreshNoteEditor()
            end)
        end)
        d.pick:SetPoint("TOPLEFT",110+#COLORS*26+8,-272)
        d.bg=Theme.CreateCheckbox(d,T("NOTE_BG"),function(self) d.pending.bg=self:GetChecked() and "#000000" or false; S.RefreshNoteEditor() end)
        d.bg:SetPoint("TOPLEFT",14,-306)
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("BOTTOMLEFT",14,46); d.status:SetPoint("RIGHT",-14,0)
        d.save=Theme.CreateButton(d,T("NOTE_SAVE"),140,24,"primary",function() S.SaveNoteEditor() end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.delete=Theme.CreateButton(d,T("NOTE_DELETE"),110,24,"default",function()
            L().removeNote(ws(),d.index); d:Hide(); refresh()
        end)
        d.delete:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        S.noteEditor=d
    end
    d.index,d.kind=index,n.kind
    d.pending={size=n.size,thick=n.size,w=n.w,alignH=n.alignH,alignV=n.alignV,rot=n.rot,color=n.color,bg=n.bg,icon=n.icon}
    d.edit:SetText(n.text or "")
    d.status:SetText("")
    S.RefreshNoteEditor()
    S.ShowWindowChild(d)
    return d
end
function S.RefreshNoteEditor()
    local d=S.noteEditor
    if not d then return end
    local kind,p=d.kind,d.pending
    local show={size=kind=="text",thick=kind=="arrow",w=kind=="icon",alignH=kind=="text",alignV=kind=="text",icon=kind=="icon"}
    for name,list in pairs(d.groups) do
        local on=show[name]
        if on then list.label:Show() else list.label:Hide() end
        for _,c in ipairs(list) do
            if on then c:Show() else c:Hide() end
            c:SetActive(p[name]==c.value)
        end
    end
    for _,f in ipairs({d.box,d.textLabel,d.bg}) do if kind=="text" then f:Show() else f:Hide() end end
    local rot=kind~="arrow"
    for _,f in ipairs({d.rotLabel,d.rotMinus,d.rotPlus,d.rotZero}) do if rot then f:Show() else f:Hide() end end
    d.rotLabel:SetText(T("NOTE_ROT",p.rot or 0))
    d.bg:SetChecked(p.bg and true or false)
    d.colorLabel:SetText(T("NOTE_COLOR").."  "..tostring(p.color))
end
function S.SaveNoteEditor()
    local d=S.noteEditor
    local p=d.pending
    local changes={color=p.color,rot=p.rot}
    if d.kind=="text" then
        changes.text=d.edit:GetText(); changes.size=p.size; changes.alignH=p.alignH; changes.alignV=p.alignV
        changes.bg=p.bg or false
    elseif d.kind=="arrow" then changes.size=p.thick; changes.rot=nil
    else changes.icon=p.icon; changes.w=p.w end
    local ok,why=L().setNote(ws(),d.index,changes)
    if not ok then d.status:SetText(T("NOTE_INVALID",tostring(why))); return false end
    d:Hide()
    refresh()
    return true
end

-- Board layout (called by the workspace page) --------------------------------------------------------------
function S.LayoutBoard(view)
    local w=ws()
    local page=L().page(w)
    local width=(view.scroll and view.scroll:GetWidth()) or (view:GetWidth() or 740)
    view.content:SetWidth(width)
    local cell=L().cell(width)
    view.cell=cell
    local items=ns.NexusSpec.items(w)
    local mode=page.layout
    if mode=="canvas" then L().toCanvas(items,kindOf,cell) else L().ensure(items,kindOf) end
    for _,card in ipairs(view.cards) do
        local it=items[card.index]
        if it then
            if mode=="canvas" then local f=it.free; place(card,view.content,f.x,f.y,f.w,f.h)
            else place(card,view.content,L().rect(it.pos,cell)) end
            -- M5c (owner 12.12.2026): in "Inhalt gestalten" the block stays movable and resizable exactly
            -- as in edit mode. The overlay lies under the element frames (free block area moves the
            -- block, an element moves the element) and its corner grip lies above them.
            local o=editOverlay(view,card)
            local designing=rawget(view,"partCard")==card
            if view.editing then o:Show() else o:Hide() end
            if designing then
                ns.Theme.SetBackgroundColor(o,"none"); ns.Theme.SetBorderColor(o,"accent")
            else
                ns.Theme.SetBackdropAlpha(o,"dark","accent",0.25)
            end
            S.LayoutPartEditor(view,card)
        end
    end
    -- guides: columns and rows of the grid while editing
    local rows=0
    if view.editing and mode=="grid" then
        local height=math.max(view.scroll and view.scroll:GetHeight() or 400,L().bottom(items,mode,cell)+200)
        rows=math.min(80,math.floor(height/(L().ROW+L().GAP)))
    end
    for r=1,math.max(rows,#view.rowGuides) do
        local g=view.rowGuides[r]
        if not g and r<=rows then
            g=view.content:CreateTexture(nil,"BACKGROUND")
            g:SetColorTexture(1,1,1,0.05)
            view.rowGuides[r]=g
        end
        if g then
            if r<=rows then
                g:ClearAllPoints()
                g:SetPoint("TOPLEFT",view.content,"TOPLEFT",0,-(r*(L().ROW+L().GAP)-L().GAP/2))
                g:SetPoint("RIGHT",view.content,"RIGHT",0,0)
                g:SetHeight(1)
                g:Show()
            else g:Hide() end
        end
    end
    for i,g in ipairs(view.guides) do
        if view.editing and mode=="grid" then
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT",view.content,"TOPLEFT",i*(cell+L().GAP)-L().GAP/2,0)
            g:SetPoint("BOTTOM",view.content,"BOTTOM",0,0)
            g:SetWidth(1)
            g:Show()
        else g:Hide() end
    end
    local notes=layoutNotes(view,w)
    local bottom=L().bottom(items,mode,cell)
    for _,n in ipairs(page.notes) do bottom=math.max(bottom,(n.y2 or n.y)+(n.h or n.w or 0),n.y+(n.h or n.w or 0)) end
    local visibleHeight=view.scroll and view.scroll:GetHeight() or 1
    view.content:SetHeight(math.max(bottom+(view.editing and 200 or 20),visibleHeight,1))
    -- toolbar
    view.pageButton:SetLabel(S.PageName(w,w.page))
    view.modeSeg:SetValue(mode)
    if view.editing then view.editButton:Hide(); view.doneButton:Show() else view.doneButton:Hide(); view.editButton:Show() end
    local partCard=rawget(view,"partCard")
    if rawget(view,"partBar") and not (view.editing and partCard and partCard:IsShown()) then view.partBar:Hide(); view.partCard=nil end
    if S.active=="workspace" and S.SetFooter then
        S.SetFooter(rawget(view,"partCard") and view.editing and T("PARTS_HINT") or view.editing and T("BOARD_EDIT_HINT") or T(mode=="grid" and "BOARD_FOOT_GRID" or "BOARD_FOOT_CANVAS",#items,notes),
            not view.editing and T("FOOT_TIP") or nil)
    end
    if view.empty then if #view.cards==0 and notes==0 then view.empty:Show() else view.empty:Hide() end end
end

-- Elements inside a block (M4e) -------------------------------------------------------------------------
-- "Inhalt gestalten" puts one card into element mode: every visible element gets a frame to drag and a
-- corner to resize, right-click aligns, hides, renames or deletes; a bar below the card adds texts,
-- shows hidden elements, picks the shape and fixes everything ("Fertig"). Data: Nexus/Parts.lua.
local function P() return ns.NexusParts end
local function cardItem(card) return card.item end
local function changed(card)
    local redraw=rawget(card,"onPartChanged") or refresh
    redraw()
end
local function partIds(card)
    local ids={}
    for _,id in ipairs(P().KINDS[card.kind] or P().KINDS.metric) do ids[#ids+1]=id end
    ids[#ids+1]="menu"
    local item=cardItem(card)
    local a=card.anchor
    local parts=P().resolve(item,card.kind,a.w,a.h,rawget(card,"def"))
    for i in ipairs(parts.labels) do ids[#ids+1]=i end
    for i in ipairs(parts.values) do ids[#ids+1]="v"..i end
    for i in ipairs(parts.arrows) do ids[#ids+1]="a"..i end
    return ids
end
local function partRect(card,id)
    local item=cardItem(card)
    local a=card.anchor
    local r=P().resolve(item,card.kind,a.w,a.h,rawget(card,"def"))
    if type(id)=="number" then return r.labels[id] end
    local v=P().valueIndex(id)
    if v then return r.values[v] end
    local arrow=P().arrowIndex(id)
    if arrow then return r.arrows[arrow] end
    return r[id]
end
local function partFrame(view,card,n)
    local Theme=ns.Theme
    card.partFrames=rawget(card,"partFrames") or {}
    local f=card.partFrames[n]
    if f then return f end
    f=CreateFrame("Frame",nil,card,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(f,"none","accent")
    f:SetFrameLevel((card:GetFrameLevel() or 1)+8)
    f:EnableMouse(true)
    f.grip=CreateFrame("Frame",nil,f)
    f.grip:SetSize(10,10); f.grip:SetPoint("BOTTOMRIGHT",0,0); f.grip:EnableMouse(true)
    f.grip.tex=f.grip:CreateTexture(nil,"OVERLAY"); f.grip.tex:SetAllPoints()
    f.grip.tex:SetColorTexture(ns.Theme.Color("accent"))
    local function commit(x,y,w,h)
        local a=card.anchor
        P().set(cardItem(card),card.kind,a.w,a.h,f.id,x,y,w,h,rawget(card,"def"))
    end
    f:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        local r=partRect(card,f.id)
        if not r then return end
        startDrag(view,function(dx,dy)
            local a=card.anchor
            local x=math.max(0,math.min(a.w-r.w,r.x+dx))
            local y=math.max(0,math.min(a.h-r.h,r.y+dy))
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",card,"TOPLEFT",x,-y)
            local apply=function() commit(x,y,r.w,r.h) end
            if rawget(card,"onPartChanged") then apply(); S.AdaptCard(card,a.w,a.h) end
            return apply
        end)
    end)
    f:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then S.OpenPartMenu(card,f.id,f)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    f.grip:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        local r=partRect(card,f.id)
        if not r then return end
        startDrag(view,function(dx,dy)
            local a=card.anchor
            local w=math.max(1,math.min(a.w-r.x,r.w+dx))
            local h=math.max(1,math.min(a.h-r.y,r.h+dy))
            f:SetSize(w,h)
            local apply=function() commit(r.x,r.y,w,h) end
            if rawget(card,"onPartChanged") then apply(); S.AdaptCard(card,a.w,a.h) end
            return apply
        end)
    end)
    f.grip:SetScript("OnMouseUp",function() if view.drag and view.drag.finish then view.drag.finish() end end)
    card.partFrames[n]=f
    return f
end
local function partBar(view)
    local Theme=ns.Theme
    local bar=rawget(view,"partBar")
    if bar then return bar end
    bar=Theme.CreatePanel(view.content,"header","accent")
    bar:SetSize(330,30)
    bar:SetFrameLevel((view.content:GetFrameLevel() or 1)+60)
    local x=4
    local function add(key,width,style,fn)
        local b=Theme.CreateButton(bar,T(key),width,22,style,fn)
        b:SetPoint("LEFT",x,0)
        x=x+width+4
        return b
    end
    bar.text=add("PARTS_TEXT",62,"default",function() S.AddPartLabel(view.partCard) end)
    bar.arrow=add("PARTS_ARROW",65,"default",function()
        local card=view.partCard
        if not card then return end
        local a=card.anchor
        if P().addArrow(cardItem(card),card.kind,a.w,a.h,rawget(card,"def")) then refresh() end
    end)
    bar.elements=add("PARTS_ELEMENTS",80,"default",function(self) S.OpenPartElements(view.partCard,self) end)
    bar.shape=add("PARTS_SHAPE",64,"default",function(self) S.OpenPartShapes(view.partCard,self) end)
    bar.done=add("PARTS_DONE",98,"primary",function() S.EditParts(nil) end)
    bar:SetWidth(x)
    view.partBar=bar
    return bar
end
-- Shows or hides the element frames of one card (called for every card by LayoutBoard).
function S.LayoutPartEditor(view,card)
    local frames=rawget(card,"partFrames") or {}
    local active=view.editing and rawget(view,"partCard")==card
    if not active then
        for _,f in ipairs(frames) do f:Hide() end
        return
    end
    local ids=partIds(card)
    for n,id in ipairs(ids) do
        local f=partFrame(view,card,n)
        local r=partRect(card,id)
        f.id=id
        if r and not r.hide then
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",card,"TOPLEFT",r.x,-r.y); f:SetSize(math.max(4,r.w),math.max(4,r.h)); f:Show()
        else f:Hide() end
    end
    for n=#ids+1,#(rawget(card,"partFrames") or {}) do card.partFrames[n]:Hide() end
    if rawget(view,"noPartBar") then return end
    local bar=partBar(view)
    local a=card.anchor
    local left=math.max(0,math.min(a.x,view.content:GetWidth()-bar:GetWidth()))
    bar:ClearAllPoints(); bar:SetPoint("TOPLEFT",view.content,"TOPLEFT",left,-a.y-a.h-4); bar:Show()
    if S.SetFooter then S.SetFooter(T("PARTS_HINT")) end
end
function S.EditParts(card)
    local view=S.views.workspace
    if card and not view.editing then view.editing=true end
    view.partCard=card
    if not card and rawget(view,"partBar") then view.partBar:Hide() end
    refresh()
    return card
end
local function cardSize(card) local a=card.anchor; return a.w,a.h end
function S.OpenPartMenu(card,id,anchor)
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    if id=="menu" then return end
    local arrow=P().arrowIndex(id)
    local entries={}
    for _,al in ipairs({{"PARTS_LEFT","LEFT"},{"PARTS_CENTER","CENTER"},{"PARTS_RIGHT","RIGHT"}}) do
        if not arrow and id~="chart" and id~="axis" then entries[#entries+1]={T(al[1]),function() P().setAlign(item,card.kind,w,h,id,al[2],def); changed(card) end} end
    end
    if arrow then
        P().ensure(item,card.kind,w,h,def)
        for _,direction in ipairs(P().DIRECTIONS) do
            entries[#entries+1]={T("ARROW_"..direction),function() P().setArrow(item,arrow,direction); changed(card) end}
        end
        entries[#entries+1]={T("PARTS_DELETE"),function() P().removeArrow(item,arrow); changed(card) end}
    elseif type(id)=="number" then
        P().ensure(item,card.kind,w,h,def)
        entries[#entries+1]={T("PARTS_RENAME"),function()
            ask("DOSSIER_NEXUS_PART",T("PARTS_ASK"),item.parts.labels[id].text,function(text) P().setLabel(item,id,text); changed(card) end,P().MAX_LABEL_TEXT)
        end}
        entries[#entries+1]={T("PARTS_DELETE"),function() P().removeLabel(item,id); changed(card) end}
    else
        entries[#entries+1]={T("PARTS_HIDE"),function() P().setHidden(item,card.kind,w,h,id,true,def); changed(card) end}
    end
    return popup(anchor or card,entries)
end
function S.OpenPartElements(card,anchor)
    if not card then return end
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    P().ensure(item,card.kind,w,h,def)
    local entries={}
    for _,id in ipairs(P().hidden(item)) do
        local v=P().valueIndex(id)
        local name=v and T("PART_EXTRA",v) or T("PART_"..id)
        entries[#entries+1]={T("PARTS_SHOW",name),function() P().setHidden(item,card.kind,w,h,id,false,def); changed(card) end}
    end
    entries[#entries+1]={T(item.hideHistoryNotice and "PARTS_HISTORY_SHOW" or "PARTS_HISTORY_HIDE"),function()
        item.hideHistoryNotice=not item.hideHistoryNotice or nil
        changed(card)
    end}
    entries[#entries+1]={T("PARTS_RESET"),function() P().reset(item); changed(card) end}
    return popup(anchor or card,entries)
end
function S.OpenPartShapes(card,anchor)
    if not card then return end
    local item=cardItem(card)
    local entries={}
    for _,shape in ipairs(P().SHAPES) do
        entries[#entries+1]={(P().shapeOf(item,rawget(card,"def"))==shape and "» " or "   ")..T("SHAPE_"..shape),function() P().setShape(item,shape); changed(card) end}
    end
    return popup(anchor or card,entries)
end
function S.AddPartLabel(card,text)
    if not card then return end
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    if text then local i=P().addLabel(item,card.kind,w,h,text,def); changed(card); return i end
    ask("DOSSIER_NEXUS_PART",T("PARTS_ASK"),"",function(value) P().addLabel(item,card.kind,w,h,value,def); changed(card) end,P().MAX_LABEL_TEXT)
end

-- Workspace sharing (workspace/2, imports workspace/1) -----------------------------------------------------------------------
function S.ExportWorkspaceLayout(w)
    w=w or ws()
    local index=1
    for i,x in ipairs(S.nexus().workspaces) do if x==w then index=i end end
    local text=ns.NexusSpec.encode(L().export(w,S.workspaceName(w,index)),true)
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(text,T("WS_SHARE_TITLE")) end
    return text
end

local baseCheck,baseSave=S.CheckImport,S.SaveImport
function S.CheckImport(text)
    local value=ns.NexusJson.decode(text)
    if type(value)~="table" or not L().FORMATS[value.dossier] then return baseCheck(text) end
    local clean,detail=L().validate(value)
    if not clean then
        local errs=detail
        local lines={}
        for i=1,math.min(#errs,6) do lines[#lines+1]="• "..S.errorText(errs[i]) end
        return nil,table.concat(lines,"\n")
    end
    local items,notes=#(clean.items or {}),0
    for p,page in ipairs(clean.pages) do
        notes=notes+#page.notes
        if p>1 then items=items+#page.items end
    end
    if #S.nexus().workspaces>=S.MAX_WORKSPACES then return nil,T("IMP_WS_FULL",S.MAX_WORKSPACES) end
    -- on success validate returns the own component definitions as second value
    return {workspace=clean,components=detail},T("IMP_WORKSPACE",clean.name or "Workspace",#clean.pages,items,notes,#detail)
end
function S.SaveImport(result)
    if not result.workspace then return baseSave(result) end
    local clean=L().install(result.workspace,result.components)
    if not clean then return {} end
    local dest=S.addWorkspace(clean.name)
    if not dest then return {} end
    for k,v in pairs(clean) do if k~="id" then dest[k]=v end end
    if ns.Diag then ns.Diag.info("nexus","imported workspace with %d page(s)",#clean.pages) end
    S.RefreshTabs()
    S.Select("workspace")
    refresh()
    return {dest.id},T("IMP_WS_DONE",clean.name or S.workspaceName(dest,#S.nexus().workspaces))
end
