local _,ns=...
-- R4-27: window that shows a finished text (export, sharing code, error report) selected and ready
-- to copy with Ctrl+C. Nothing leaves the game; the player copies the text themselves.
-- QA-133: always one block. The game's edit box hands over several megabytes with Ctrl+C but draws nothing of a
-- long text (measured 11.12.2026). A long text therefore lies selected in the edit box, unseen, and a reader of
-- our own in front of it draws the part that is scrolled to, up to the last line.
local W={READER_BYTES=30000,COLUMNS=100}
ns.UI=ns.UI or {}
ns.UI.CopyWindow=W
local TEXT={
    de={COPY_PICK="Klicke in den Text, dann ist wieder alles markiert.",COPY_DONE="Strg+C erkannt: Der ganze Text (%s) ist kopiert. Füge ihn jetzt mit Strg+V ein.",
        COPY_LOST="Das Spiel hat den Text nicht vollständig angenommen (%s von %s).",
        COPY_PREVIOUS="Vorheriger Teil",COPY_NEXT="Nächster Teil",COPY_FINISH="Schließen"},
    en={COPY_PICK="Click into the text to select all of it again.",COPY_DONE="Ctrl+C received: the whole text (%s) is copied. Paste it now with Ctrl+V.",
        COPY_LOST="The game did not accept the whole text (%s of %s).",
        COPY_PREVIOUS="Previous part",COPY_NEXT="Next part",COPY_FINISH="Close"},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do ns.Locale.TEXT[lang][k]=v end end
local function T(...) return ns.Locale.get(...) end

-- first byte of the UTF-8 character at or before this position
local function letter(text,at)
    while at>1 and (text:byte(at) or 0)>=128 and text:byte(at)<192 do at=at-1 end
    return at
end
-- the row after / before the one that starts at this byte; a long line counts as several rows
local function below(text,at)
    local newline=text:find("\n",at,true)
    if newline and newline-at<=W.COLUMNS then return newline+1 end
    return letter(text,math.min(at+W.COLUMNS,#text+1))
end
local function above(text,at)
    if at<=1 then return 1 end
    local from=math.max(at-W.COLUMNS,1)
    local newline=text:sub(from,at-2):match(".*()\n")
    return newline and from+newline or letter(text,from)
end
W.below,W.above=below,above

local function build()
    local Theme=ns.Theme
    local frame=Theme.CreateWindow("OmniViewCopyWindow",760,540)
    local header=Theme.CreateHeader(frame,"OmniView","")
    -- R4-125: an optional note above the text (e.g. the Companion tip under an error report)
    local note=Theme.CreateText(frame,"GameFontHighlightSmall","accent")
    note:SetPoint("TOPLEFT",16,-(Theme.HEADER_HEIGHT+10)); note:SetPoint("RIGHT",-16,0)
    note:SetJustifyH("LEFT"); note:SetWordWrap(true)
    local area=Theme.CreatePanel(frame,"dark","border")
    area:SetPoint("BOTTOMRIGHT",-14,14)

    local scroll=CreateFrame("ScrollFrame","OmniViewCopyScroll",area,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",8,-8); scroll:SetPoint("BOTTOMRIGHT",-28,8)
    local edit=CreateFrame("EditBox","OmniViewCopyEdit",scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(false)
    edit:SetMaxLetters(0); edit:SetMaxBytes(0)
    edit:SetFontObject(ChatFontNormal)
    edit:SetTextInsets(4,4,4,4)
    edit:SetTextColor(Theme.Color("text"))
    edit:SetPoint("TOPLEFT"); edit:SetSize(680,1)
    scroll:SetScrollChild(edit)
    -- a hidden font string with the same width measures the text height for the scroll range
    local probe=scroll:CreateFontString(nil,"ARTWORK","ChatFontNormal")
    probe:SetJustifyH("LEFT"); probe:Hide()

    -- the reader: draws a few thousand characters from W.at on
    local reader=CreateFrame("Frame",nil,area)
    reader:SetPoint("TOPLEFT",8,-8); reader:SetPoint("BOTTOMRIGHT",-28,8)
    reader:SetFrameLevel((scroll:GetFrameLevel() or 1)+20)
    reader:SetClipsChildren(true); reader:EnableMouse(true); reader:EnableMouseWheel(true)
    local clip=CreateFrame("Frame",nil,reader); clip:SetAllPoints()
    local marked=clip:CreateTexture(nil,"BACKGROUND"); marked:SetAllPoints()
    local r,g,b=Theme.Color("accent"); marked:SetColorTexture(r,g,b,0.16)
    local words=clip:CreateFontString(nil,"ARTWORK","ChatFontNormal")
    words:SetPoint("TOPLEFT",4,-4); words:SetPoint("RIGHT",-4,0)
    words:SetJustifyH("LEFT"); words:SetJustifyV("TOP"); words:SetWordWrap(true)
    if words.SetNonSpaceWrap then words:SetNonSpaceWrap(true) end
    words:SetTextColor(Theme.Color("text"))
    local bar=CreateFrame("Slider",nil,area,Theme.BACKDROP_TEMPLATE)
    bar:SetOrientation("VERTICAL"); bar:SetWidth(14)
    bar:SetPoint("TOPRIGHT",-7,-8); bar:SetPoint("BOTTOMRIGHT",-7,8)
    Theme.ApplyBackdrop(bar,"dark","border")
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
    local thumb=bar:GetThumbTexture()
    if thumb then thumb:SetSize(10,36); thumb:SetVertexColor(r,g,b,0.8) end
    bar:SetMinMaxValues(0,1000); bar:SetValue(0)
    if bar.SetValueStep then bar:SetValueStep(1) end

    local function relayout()
        if W.reading then
            edit:SetWidth(math.max((scroll:GetWidth() or 0)-8,100)); edit:SetHeight(math.max(scroll:GetHeight() or 1,1))
            W:Draw()
            return
        end
        local width=math.max((scroll:GetWidth() or 0)-8,100)
        edit:SetWidth(width)
        probe:SetWidth(width-8); probe:SetText(edit:GetText() or "")
        edit:SetHeight(math.max((probe:GetStringHeight() or 0)+8,scroll:GetHeight() or 1))
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    end
    edit:SetScript("OnTextChanged",function(self,user)
        -- the selected text is only there to be copied: typing or cutting must not change it
        if (W.reading or W.navigation) and user then self:SetText(W.text); W:SelectAll() end
        if not W.reading then relayout() end
    end)
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus(); frame:Hide() end)
    edit:SetScript("OnEditFocusGained",function() marked:Show() end)
    edit:SetScript("OnEditFocusLost",function()
        marked:Hide()
        if W.reading and frame:IsShown() then note:SetText(T("COPY_PICK")) end
    end)
    edit:SetScript("OnKeyDown",function(_,key)
        if W.reading and not W.lost and key=="C" and IsControlKeyDown and IsControlKeyDown() then
            note:SetText(T("COPY_DONE",ns.Locale.bytes(#W.text)))
        end
    end)
    reader:SetScript("OnMouseDown",function() W:SelectAll(); if not W.lost then note:SetText(W.noteText) end end)
    reader:SetScript("OnMouseWheel",function(_,delta) W:Scroll(delta>0 and -3 or 3) end)
    bar:SetScript("OnValueChanged",function(_,value) if not W.moving then W:ScrollTo(value/1000) end end)
    scroll:SetScript("OnSizeChanged",relayout)
    local previous=Theme.CreateButton(frame,T("COPY_PREVIOUS"),146,24,"default",function()
        local nav=W.navigation
        if nav and nav.index>1 then nav.show(nav.index-1) end
    end)
    previous:SetPoint("BOTTOMLEFT",14,12)
    previous:Hide()
    local nextPart=Theme.CreateButton(frame,T("COPY_NEXT"),146,24,"primary",function()
        local nav=W.navigation
        if nav and not W.lost then
            if nav.index<nav.total then nav.show(nav.index+1) else frame:Hide() end
        end
    end)
    nextPart:SetPoint("BOTTOMRIGHT",-14,12)
    nextPart:Hide()
    frame:SetScript("OnHide",function()
        edit:ClearFocus()
        -- megabytes are given back
        if W.reading or W.navigation then W.reading=false; W.text=""; edit:SetText(""); words:SetText("") end
        W.navigation=nil
    end)
    W.frame,W.header,W.scroll,W.edit,W.relayout,W.note,W.area=frame,header,scroll,edit,relayout,note,area
    W.reader,W.words,W.bar,W.marked=reader,words,bar,marked
    W.previous,W.nextPart=previous,nextPart
end

function W:SelectAll()
    self.edit:SetFocus(); self.edit:HighlightText()
end

-- how many rows fit, and the last position that still fills the reader
local function rowsOf(self)
    return math.max(3,math.floor((tonumber(self.reader:GetHeight()) or 420)/15))
end
function W:Draw()
    if not self.reading then return end
    local text=self.text
    if self.rows~=rowsOf(self) then
        self.rows=rowsOf(self)
        local at=#text+1
        for _=1,self.rows-1 do at=above(text,at) end
        self.last=at
    end
    self.at=math.max(1,math.min(self.at or 1,self.last))
    local stop=self.at
    for _=1,self.rows do stop=below(text,stop) end
    local part=text:sub(self.at,stop-1)
    self.words:SetText((part:gsub("|","||"):gsub("\t","  ")))
    self.moving=true
    self.bar:SetValue(self.last>1 and (self.at-1)/(self.last-1)*1000 or 0)
    self.moving=false
end
function W:Scroll(rows)
    if not self.reading then return end
    for _=1,math.abs(rows) do self.at=(rows>0 and below or above)(self.text,self.at) end
    self:Draw()
end
function W:ScrollTo(share)
    if not self.reading then return end
    local at=math.floor(1+(self.last-1)*math.max(0,math.min(1,share)))
    -- start at the beginning of a row
    self.at=at<=1 and 1 or at>=self.last and self.last or below(self.text,above(self.text,at))
    self:Draw()
end

function W:ShowText(text,title,note,nav)
    if not self.frame then build() end
    self.navigation=nav
    self.previous:SetShown(nav~=nil)
    self.nextPart:SetShown(nav~=nil)
    if nav then
        self.previous:SetEnabled(nav.index>1)
        self.nextPart:SetEnabled(true)
        self.nextPart:SetLabel(T(nav.index<nav.total and "COPY_NEXT" or "COPY_FINISH"))
    end
    self.header.title:SetText(title or "OmniView")
    local Theme=ns.Theme
    text=text or ""
    if type(note)~="string" then note="" end
    local reading=#text>self.READER_BYTES
    if reading and note=="" then note=T("COPY_PICK") end
    self.note:SetText(note)
    self.note:SetShown(note~="")
    self.noteText=note
    local top=Theme.HEADER_HEIGHT+10
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT",16,-top); self.note:SetPoint("RIGHT",-16,0)
    if note~="" then
        top=top+math.ceil(self.note.GetStringHeight and self.note:GetStringHeight() or 28)+8
    end
    self.area:ClearAllPoints()
    self.area:SetPoint("TOPLEFT",14,-top); self.area:SetPoint("BOTTOMRIGHT",-14,nav and 46 or 14)
    self.reading,self.text,self.at,self.rows,self.lost,self.held=reading,text,1,nil,nil,nil
    self.reader:SetShown(reading); self.bar:SetShown(reading)
    local own=rawget(self.scroll,"ScrollBar") or _G.OmniViewCopyScrollScrollBar
    if type(own)=="table" then own:SetAlpha(reading and 0 or 1); if own.EnableMouse then own:EnableMouse(not reading) end end
    self.edit:SetAlpha(reading and 0 or 1)
    self.frame:Show()
    self.edit:SetText(text)
    local held=#(self.edit:GetText() or "")
    self.held=held
    if held<#text then
        self.lost=true
        if nav then self.nextPart:SetEnabled(false) end
        self.note:SetText(T("COPY_LOST",ns.Locale.bytes(held),ns.Locale.bytes(#text)))
    end
    if ns.Diag and (reading or self.lost) then
        ns.Diag.info("copy","text bytes=%d held=%d",#text,held)
    end
    self.relayout()
    self:SelectAll()
    self.scroll:SetVerticalScroll(0)
    -- sizes are only final one frame later
    if C_Timer and C_Timer.After then
        C_Timer.After(0,function()
            if self.frame:IsShown() then self.relayout(); self.scroll:SetVerticalScroll(0) end
        end)
    end
end

function W:Hide() if self.frame then self.frame:Hide() end end
function W:IsShown() return self.frame~=nil and self.frame:IsShown() end
function W:GetText() return self.edit and self.edit:GetText() end
