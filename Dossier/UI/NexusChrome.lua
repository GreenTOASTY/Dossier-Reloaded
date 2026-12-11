local _,ns=...
-- Nexus M4d - the look of the owner's prototype (NEXUS/Prototype_v5.html) in client frames: fonts,
-- line glyphs for the side rail, segmented control, dropdown button, rail button, title bar tab, pill.
-- Only own frames, textures, lines and font strings; colours come from ns.Theme.COLORS (NexusTheme).
local C={}
ns.NexusChrome=C

local FLAT="Interface\\Buttons\\WHITE8x8"
-- Arial Narrow for text (the closest to the prototype's Segoe UI that every client ships), Friz Quadrata
-- for headings and values.
C.FONT_TEXT="Fonts\\ARIALN.TTF"
C.FONT_HEAD="Fonts\\FRIZQT__.TTF"
local SPEC={brand={"HEAD",20},h1={"HEAD",19},value={"HEAD",24},valueSmall={"HEAD",15},
    title={"TEXT",13},body={"TEXT",13},small={"TEXT",12},meta={"TEXT",11},eyebrow={"TEXT",10},rail={"TEXT",10}}
local FALLBACK={brand="GameFontNormalLarge",h1="GameFontNormalLarge",value="GameFontNormalHuge",
    valueSmall="GameFontNormalLarge",title="GameFontHighlight",body="GameFontHighlight",small="GameFontHighlightSmall",
    meta="GameFontHighlightSmall",eyebrow="GameFontDisableSmall",rail="GameFontHighlightSmall"}

function C.font(key)
    local spec=SPEC[key] or SPEC.body
    if type(CreateFont)~="function" then return FALLBACK[key] or "GameFontHighlight" end
    local name="DossierNexus_"..key
    if not _G[name] then
        local f=CreateFont(name)
        if f and f.SetFont then
            f:SetFont(spec[1]=="HEAD" and C.FONT_HEAD or C.FONT_TEXT,spec[2],"")
            if f.SetShadowOffset then f:SetShadowOffset(1,-1) end
            if f.SetShadowColor then f:SetShadowColor(0,0,0,0.6) end
        end
    end
    return name
end
function C.text(parent,key,color)
    return ns.Theme.CreateText(parent,C.font(key),color)
end

-- Glyphs from lines and squares (the client fonts have no symbol glyphs) ------------------------------
local function part(f,p) f.parts[#f.parts+1]=p; return p end
local function line(f,x1,y1,x2,y2,t)
    local l=part(f,f:CreateLine(nil,"ARTWORK"))
    l:SetThickness(t or 1.6)
    l:SetColorTexture(1,1,1,1)
    l:SetStartPoint("CENTER",f,x1,y1)
    l:SetEndPoint("CENTER",f,x2,y2)
    return l
end
local function box(f,x,y,w,h)
    local t=part(f,f:CreateTexture(nil,"ARTWORK"))
    t:SetTexture(FLAT)
    t:SetSize(w,h)
    t:SetPoint("CENTER",f,"CENTER",x,y)
    return t
end
local function poly(f,points,t)
    for i=1,#points do
        local a,b=points[i],points[i%#points+1]
        line(f,a[1],a[2],b[1],b[2],t)
    end
end
local function ring(f,r,n,t)
    local pts={}
    for i=0,n-1 do local a=2*math.pi*i/n; pts[#pts+1]={r*math.cos(a),r*math.sin(a)} end
    poly(f,pts,t)
end
C.GLYPHS={
    workspace=function(f) for _,p in ipairs({{-4,4},{4,4},{-4,-4},{4,-4}}) do box(f,p[1],p[2],6,6) end end,
    hud=function(f) poly(f,{{-8,7},{8,7},{8,-7},{-8,-7}}); line(f,0,7,0,-7); line(f,-8,0,8,0) end,
    recording=function(f) ring(f,8,14); box(f,0,0,7,7) end,
    storage=function(f) poly(f,{{-8,-5},{5,-5},{8,5},{-5,5}}) end,
    export=function(f) line(f,0,8,0,-4); line(f,-5,1,0,-4); line(f,5,1,0,-4); line(f,-7,-8,7,-8) end,
    options=function(f)
        ring(f,4.5,10)
        for i=0,7 do
            local a=2*math.pi*i/8
            line(f,5*math.cos(a),5*math.sin(a),8.5*math.cos(a),8.5*math.sin(a),2.4)
        end
    end,
    chevron=function(f) line(f,-3.5,1.8,0,-1.8,1.4); line(f,0,-1.8,3.5,1.8,1.4) end,
    grid=function(f) for _,p in ipairs({{-3,3},{3,3},{-3,-3},{3,-3}}) do box(f,p[1],p[2],4,4) end end,
    canvas=function(f) poly(f,{{-6,5},{6,5},{6,-5},{-6,-5}},1.2); box(f,-1,1,4,3) end,
    dots=function(f) for _,x in ipairs({-5,0,5}) do box(f,x,0,2.5,2.5) end end,
    drag=function(f) for _,p in ipairs({{-2,4},{2,4},{-2,0},{2,0},{-2,-4},{2,-4}}) do box(f,p[1],p[2],2,2) end end,
}
function C.glyph(parent,kind,size)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(size or 20,size or 20)
    f.parts={}
    if f.CreateLine and f.CreateTexture then (C.GLYPHS[kind] or C.GLYPHS.workspace)(f) end
    function f:SetColor(name)
        local r,g,b,a=ns.Theme.Color(name)
        for _,p in ipairs(self.parts) do if p.SetVertexColor then p:SetVertexColor(r,g,b,a) end end
    end
    f:SetColor("muted")
    return f
end

-- Controls --------------------------------------------------------------------------------------------
local function plain(parent,kind)
    local Theme=ns.Theme
    local b=CreateFrame(kind or "Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(b,"none","none")
    return b
end

-- Segmented control (Grid | Canvas): options {{id,label,glyph?}}, onPick(id).
function C.seg(parent,options,onPick)
    local Theme=ns.Theme
    local f=Theme.CreatePanel(parent,"dark","border")
    f:SetHeight(24)
    f.buttons={}
    local x=2
    for i,o in ipairs(options) do
        local b=plain(f)
        b.id=o[1]
        b.glyph=false
        local left=8
        if o[3] then
            b.glyph=C.glyph(b,o[3],14)
            b.glyph:SetPoint("LEFT",6,0)
            left=22
        end
        b.label=C.text(b,"small","muted")
        b.label:SetPoint("LEFT",left,0)
        b.label:SetText(o[2])
        local w=math.floor((b.label:GetStringWidth() or 40)+left+10)
        b:SetSize(w,20)
        b:SetPoint("LEFT",x,0)
        x=x+w+2
        b:SetScript("OnClick",function() onPick(o[1]) end)
        b:SetScript("OnEnter",function(self) if not self.on then self.label:SetTextColor(Theme.Color("text")) end end)
        b:SetScript("OnLeave",function(self) if not self.on then self.label:SetTextColor(Theme.Color("muted")) end end)
        f.buttons[i]=b
    end
    f:SetWidth(x+1)
    function f:SetValue(id)
        for _,b in ipairs(self.buttons) do
            b.on=b.id==id
            Theme.SetBackgroundColor(b,b.on and "accentDim" or "none")
            b.label:SetTextColor(Theme.Color(b.on and "accent" or "muted"))
            if b.glyph then b.glyph:SetColor(b.on and "accent" or "muted") end
        end
        self.value=id
    end
    return f
end

-- Dropdown-looking button (input colours, chevron right): onClick(self) opens a menu.
function C.dropdown(parent,width,onClick)
    local Theme=ns.Theme
    local b=CreateFrame("Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(b,"dark","border")
    b:SetSize(width or 140,24)
    b.label=C.text(b,"small","text")
    b.label:SetPoint("LEFT",8,0); b.label:SetPoint("RIGHT",-20,0)
    b.label:SetJustifyV("MIDDLE"); b.label:SetWordWrap(false)
    b.chevron=C.glyph(b,"chevron",12)
    b.chevron:SetPoint("RIGHT",-6,0)
    b:SetScript("OnClick",onClick)
    b:SetScript("OnEnter",function(self) Theme.SetBorderColor(self,"accent") end)
    b:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"border") end)
    function b:SetLabel(v) self.label:SetText(v or "") end
    return b
end

-- Side rail button: glyph over a small label; selected = tinted with accent border.
function C.railButton(parent,glyph,label,onClick)
    local Theme=ns.Theme
    local b=plain(parent)
    b:SetSize(60,53)
    b.glyph=C.glyph(b,glyph,20)
    b.glyph:SetPoint("CENTER",0,7)
    b.label=C.text(b,"rail","muted")
    b.label:SetPoint("BOTTOM",0,7); b.label:SetJustifyH("CENTER")
    b.label:SetText(label or "")
    b:SetScript("OnClick",onClick)
    local function paint(self,hover)
        local on=self.selected
        Theme.SetBackgroundColor(self,on and "accentDim" or (hover and "highlight" or "none"))
        Theme.SetBorderColor(self,on and "accent" or (hover and "border" or "none"))
        self.glyph:SetColor(on and "accent" or (hover and "text" or "muted"))
        self.label:SetTextColor(Theme.Color(on and "accent" or "muted"))
    end
    b:SetScript("OnEnter",function(self) paint(self,true) end)
    b:SetScript("OnLeave",function(self) paint(self,false) end)
    function b:SetSelected(on) self.selected=on and true or false; paint(self,false) end
    b:SetSelected(false)
    return b
end

-- Workspace tab in the title bar: ghost, the active one tinted with accent border.
function C.titleTab(parent,label,onClick)
    local Theme=ns.Theme
    local b=plain(parent)
    b:SetHeight(26)
    b.label=C.text(b,"small","muted")
    b.label:SetPoint("CENTER",0,0); b.label:SetJustifyH("CENTER"); b.label:SetJustifyV("MIDDLE")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",onClick)
    local function paint(self,hover)
        local on=self.selected
        Theme.SetBackgroundColor(self,on and "accentDim" or (hover and "highlight" or "none"))
        Theme.SetBorderColor(self,on and "accent" or "none")
        self.label:SetTextColor(Theme.Color(on and "accent" or (hover and "text" or "muted")))
    end
    b:SetScript("OnEnter",function(self) paint(self,true) end)
    b:SetScript("OnLeave",function(self) paint(self,false) end)
    function b:SetLabel(v)
        self.label:SetText(v or "")
        self:SetWidth(math.max(40,math.min(170,(self.label:GetStringWidth() or 60)+20)))
    end
    function b:SetSelected(on) self.selected=on and true or false; paint(self,false) end
    b:SetLabel(label)
    b:SetSelected(false)
    return b
end

-- Small rounded-looking info pill (border line, muted text).
function C.pill(parent)
    local Theme=ns.Theme
    local f=Theme.CreatePanel(parent,"none","border")
    f:SetHeight(20)
    f.text=C.text(f,"meta","muted")
    f.text:SetPoint("CENTER",0,0); f.text:SetJustifyV("MIDDLE")
    function f:SetText(v)
        self.text:SetText(v or "")
        self:SetWidth((self.text:GetStringWidth() or 60)+18)
    end
    return f
end

-- Upper-case small label (prototype .eyebrow).
function C.eyebrow(parent,text)
    local t=C.text(parent,"eyebrow","muted")
    t:SetText(string.upper(text or ""))
    return t
end

-- One-pixel line texture.
function C.rule(parent,vertical,color)
    local t=parent:CreateTexture(nil,"BORDER")
    t:SetTexture(FLAT)
    t:SetVertexColor(ns.Theme.Color(color or "border"))
    if vertical then t:SetWidth(1) else t:SetHeight(1) end
    return t
end
