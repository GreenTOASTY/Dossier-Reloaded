local _,ns=...
local S,L,Spec,Layer=ns.UI.Standalone,ns.Locale,ns.WorkspaceSpec,ns.WorkspacePinLayer
local M=ns.WorkspaceMapView
local locale={
    de={MAP_EDIT_TITLE="Karte gestalten",MAP_EDIT_HINT="Wähle ein Werkzeug und klicke auf die Karte oder auf einen Pin.",
        MAP_EDIT_ADD="Setzen",MAP_EDIT_MOVE="Verschieben",MAP_EDIT_LINK="Linie",MAP_EDIT_ARROW="Pfeil",
        MAP_EDIT_UNLINK="Linie löschen",MAP_EDIT_REMOVE="Pin löschen",MAP_EDIT_LABEL="Beschriftung des Pins",MAP_EDIT_PIN="Pin %d",
        MAP_EDIT_NONE="Kein Pin ausgewählt",MAP_EDIT_PICK="Wähle zuerst einen Pin.",MAP_EDIT_NEXT="Wähle den nächsten Pin.",
        MAP_EDIT_LIMIT="Die Ebene hat ihre Größe erreicht.",MAP_EDIT_BAD="Die Ebene konnte nicht gespeichert werden.",
        MAP_EDIT_BAD_LABEL="Die Beschriftung enthält unzulässige Zeichen.",MAP_EDIT_MAP_MISSING="Keine Karte verfügbar.",
        MAP_EDIT_SAVE="Als Kartenbaustein speichern",MAP_EDIT_SHAPE_square="Quadrat",MAP_EDIT_SHAPE_diamond="Raute",
        MAP_EDIT_SHAPE_cross="Kreuz",MAP_EDIT_COLOR_amber="Gold",MAP_EDIT_COLOR_cyan="Türkis",
        MAP_EDIT_COLOR_rose="Rosa",MAP_EDIT_COLOR_white="Weiß"},
    en={MAP_EDIT_TITLE="Edit map",MAP_EDIT_HINT="Choose a tool, then click the map or a pin.",
        MAP_EDIT_ADD="Place",MAP_EDIT_MOVE="Move",MAP_EDIT_LINK="Line",MAP_EDIT_ARROW="Arrow",
        MAP_EDIT_UNLINK="Remove line",MAP_EDIT_REMOVE="Remove pin",MAP_EDIT_LABEL="Pin label",MAP_EDIT_PIN="Pin %d",
        MAP_EDIT_NONE="No pin selected",MAP_EDIT_PICK="Select a pin first.",MAP_EDIT_NEXT="Select the next pin.",
        MAP_EDIT_LIMIT="This layer has reached its size limit.",MAP_EDIT_BAD="The layer could not be saved.",
        MAP_EDIT_BAD_LABEL="The label contains unsupported characters.",MAP_EDIT_MAP_MISSING="No map available.",
        MAP_EDIT_SAVE="Save as map component",MAP_EDIT_SHAPE_square="Square",MAP_EDIT_SHAPE_diamond="Diamond",
        MAP_EDIT_SHAPE_cross="Cross",MAP_EDIT_COLOR_amber="Amber",MAP_EDIT_COLOR_cyan="Cyan",
        MAP_EDIT_COLOR_rose="Rose",MAP_EDIT_COLOR_white="White"},
}
for lang,values in pairs(locale) do for k,v in pairs(values) do L.TEXT[lang][k]=v end end
local function T(key,...) return L.get(key,...) end
local function nextValue(list,key)
    for i,value in ipairs(list) do if value==key then return list[i%#list+1] end end
    return list[1]
end

local function create()
    local Theme=ns.Theme
    local d=S.Dialog(T("MAP_EDIT_TITLE"),695,446)
    local canvas=CreateFrame("Frame",nil,d)
    canvas:SetPoint("TOPLEFT",14,-60)
    canvas:SetSize(464,315)
    local function text(key,x,y)
        local f=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        f:SetPoint("TOPLEFT",x,y); f:SetText(T(key))
        f:SetJustifyH("LEFT")
        return f
    end
    text("MAP_EDIT_HINT",14,-41)
    local function button(key,y,fn)
        local b=Theme.CreateButton(d,T(key),181,22,"default",fn)
        b:SetPoint("TOPLEFT",500,y)
        return b
    end
    d.selection=text("MAP_EDIT_NONE",500,-55)
    local function saveLabel()
        local pin=d.selected and d.layer.pins[d.selected]
        if not pin then return true end
        local input=d.label:GetText()
        local plain=Spec.plain(input,Layer.MAX_LABEL)
        if input~="" and not plain then d.status:SetText(T("MAP_EDIT_BAD_LABEL")); return nil end
        pin.label=plain
        return true
    end
    local function update()
        d.label:ClearFocus()
        local pin=d.selected and d.layer.pins[d.selected]
        d.selection:SetText(pin and T("MAP_EDIT_PIN",d.selected) or T("MAP_EDIT_NONE"))
        d.label:SetText(pin and pin.label or "")
        d.shape:SetLabel(T("MAP_EDIT_SHAPE_"..d.chosenShape))
        d.color:SetLabel(T("MAP_EDIT_COLOR_"..d.chosenColor))
        for mode,control in pairs(d.tools) do control:SetAlpha(mode==d.mode and 1 or 0.72) end
        d.preview:update(Layer.merge(d.base,d.layer),d,464,315)
    end
    d.refresh=update

    local function activate(mode)
        if not saveLabel() then return end
        d.mode=mode
        d.status:SetText(T(mode=="add" and "MAP_EDIT_HINT" or "MAP_EDIT_PICK"))
        update()
    end
    d.tools={}
    for i,v in ipairs({{"add","ADD"},{"move","MOVE"},{"link","LINK"},{"arrow","ARROW"},{"unlink","UNLINK"}}) do
        local mode,key=v[1],v[2]
        d.tools[mode]=button("MAP_EDIT_"..key,-67-(i-1)*25,function() activate(mode) end)
    end
    d.remove=button("MAP_EDIT_REMOVE",-192,function()
        if not d.selected then d.status:SetText(T("MAP_EDIT_PICK")); return end
        Layer.remove(d.layer,d.selected)
        d.selected=nil
        update()
    end)
    d.shape=button("MAP_EDIT_SHAPE_square",-224,function()
        if not saveLabel() then return end
        d.chosenShape=nextValue(Layer.SHAPES,d.chosenShape)
        if d.selected then d.layer.pins[d.selected].shape=d.chosenShape end
        update()
    end)
    d.color=button("MAP_EDIT_COLOR_amber",-249,function()
        if not saveLabel() then return end
        d.chosenColor=nextValue(Layer.COLORS,d.chosenColor)
        if d.selected then d.layer.pins[d.selected].color=d.chosenColor end
        update()
    end)
    text("MAP_EDIT_LABEL",500,-282)
    d.label=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(d.label,"dark","border")
    d.label:SetPoint("TOPLEFT",500,-300); d.label:SetSize(181,24)
    d.label:SetFontObject("GameFontHighlightSmall"); d.label:SetTextInsets(8,8,0,0)
    d.label:SetAutoFocus(false); d.label:SetMaxLetters(Layer.MAX_LABEL)
    d.label:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    d.label:SetScript("OnEnterPressed",function() if saveLabel() then update() end end)
    d.status=text("MAP_EDIT_HINT",14,-381)
    d.status:SetPoint("RIGHT",-14,0)

    function d.position(x,y)
        if not saveLabel() then return end
        local scale=ns.WorkspaceRoute.SCALE
        local ix,iy=math.floor(x*scale+0.5),math.floor(y*scale+0.5)
        if d.mode=="move" then
            local pin=d.selected and d.layer.pins[d.selected]
            if not pin then d.status:SetText(T("MAP_EDIT_PICK")); return end
            pin.x,pin.y=ix,iy
        elseif d.mode=="add" then
            local pins=d.layer.pins
            if #pins>=Layer.MAX_PINS then d.status:SetText(T("MAP_EDIT_LIMIT")); return end
            pins[#pins+1]={x=ix,y=iy,shape=d.chosenShape,color=d.chosenColor}
            d.selected=#pins
        else
            return
        end
        update()
    end
    function d.pick(index)
        if not saveLabel() then return end
        local from=d.selected
        if from and from~=index then
            if d.mode=="link" or d.mode=="arrow" then
                if not Layer.link(d.layer,from,index,d.mode=="arrow") then d.status:SetText(T("MAP_EDIT_LIMIT")); return end
            elseif d.mode=="unlink" then
                for i=#d.layer.edges,1,-1 do
                    local edge=d.layer.edges[i]
                    if (edge.from==from and edge.to==index) or (edge.from==index and edge.to==from) then table.remove(d.layer.edges,i) end
                end
            end
        end
        local pin=d.layer.pins[index]
        d.selected=index
        d.chosenShape,d.chosenColor=pin.shape,pin.color
        d.status:SetText(T("MAP_EDIT_NEXT"))
        update()
    end
    d.preview=M.create(canvas,T,function() end,{position=d.position,pin=d.pick})
    d.save=Theme.CreateButton(d,T("MAP_EDIT_SAVE"),240,25,"default",function()
        if not saveLabel() then return end
        local out=Spec.exportItem(d.card.def,d.card.item,L.lang())
        out.omniview,out.layer=Spec.FORMAT2,d.layer
        local id,err=Spec.store(out,"own")
        if not id then d.status:SetText((err and err[1] and S.errorText(err[1])) or T("MAP_EDIT_BAD")); return end
        d.card.item.ref=id
        d:Hide()
        local view=S.views.workspace
        if view then view.dirty=true; S.pages.workspace.refresh(view) end
    end)
    d.save:SetPoint("BOTTOMRIGHT",-14,10)
    return d
end

function S.OpenMapEditor(card)
    local ws=S.activeWorkspace()
    local def=rawget(card,"def")
    if not ws or not def or def.view~="map" then return nil end
    local old=def.layer
    local map=old and old.map or rawget(card.mapPanel,"mapID") or M.playerMap()
    if not map then S.SetFooter(T("MAP_EDIT_MAP_MISSING")); return nil end
    local d=rawget(S,"mapEditor") or create()
    S.mapEditor=d
    d.card,d.layer=card,old and Spec.copy(old) or {version=1,map=map,pins={},edges={}}
    d.base={}
    for _,group in ipairs(S.evaluateItem(card.item,ws,def).maps) do
        if group.id==map then d.base[1]=group; break end
    end
    d.selected,d.mode,d.chosenShape,d.chosenColor=nil,"add","square","amber"
    d.status:SetText(T("MAP_EDIT_HINT"))
    d.refresh()
    S.ShowWindowChild(d)
    return d
end

