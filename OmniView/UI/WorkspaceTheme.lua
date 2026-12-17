local _,ns=...
-- Main and accent colour. Four presets from the owner's prototype (V5) and the same
-- derivation for a free main colour: every surface, line and text colour follows from the main
-- colour, the accent marks selection and actions. Settings: OmniViewDB.ui.theme = {preset, accent, main}.
-- Applied to ns.Theme.COLORS before a window is built; a change rebuilds the open window.
local N={DEFAULT="#e5ae86"}
ns.WorkspaceTheme=N

-- bg, surface, card, deep, control, highlight, tint, line, edge, muted, ink, soft
N.PRESETS={
    {id="#e5ae86",de="Obsidian · Kupfer",en="Obsidian · Copper",
        pal={"#14161a","#191c20","#1d2026","#111317","#24282e","#343941","#3a312b","#30343b","#42464d","#9299a5","#e7e9ed","#252b30"}},
    {id="#85b9ac",de="Forest · Salbei",en="Forest · Sage",
        pal={"#141b19","#18221e","#202c26","#101713","#26352e","#354a3e","#28433a","#34483e","#466252","#98aea2","#e1ece5","#233b31"}},
    {id="#b5a2e8",de="Midnight · Violett",en="Midnight · Violet",
        pal={"#171621","#1e1b2c","#262337","#11101b","#302b43","#423b59","#3c3254","#39334d","#514765","#a9a0bb","#ece8f7","#302940"}},
    {id="#8bb7e9",de="Glacier · Blau",en="Glacier · Blue",
        pal={"#141d28","#1b2938","#243344","#101925","#263c51","#354e66","#29465f","#344a60","#49647c","#a0b7cb","#e6eff9","#263d50"}},
}
local byId={}
for _,p in ipairs(N.PRESETS) do byId[p.id]=p end

function N.valid(hex) return type(hex)=="string" and hex:match("^#%x%x%x%x%x%x$")~=nil end
function N.rgb(hex)
    return tonumber(hex:sub(2,3),16)/255,tonumber(hex:sub(4,5),16)/255,tonumber(hex:sub(6,7),16)/255
end
function N.hex(r,g,b)
    local function c(v) return math.max(0,math.min(255,math.floor(v*255+0.5))) end
    return string.format("#%02x%02x%02x",c(r),c(g),c(b))
end
function N.mix(a,b,t)
    local r1,g1,b1=N.rgb(a)
    local r2,g2,b2=N.rgb(b)
    return N.hex(r1+(r2-r1)*t,g1+(g2-g1)*t,b1+(b2-b1)*t)
end
-- Relative luminance (sRGB), as in the prototype: above .29 counts as a light colour.
function N.luminance(hex)
    local function lin(v) return v<=0.03928 and v/12.92 or ((v+0.055)/1.055)^2.4 end
    local r,g,b=N.rgb(hex)
    return 0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b)
end

function N.settings()
    OmniViewDB=OmniViewDB or {}
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    local t=OmniViewDB.ui.theme
    if type(t)~="table" then t={}; OmniViewDB.ui.theme=t end
    if not byId[t.preset] then t.preset=N.DEFAULT end
    if not N.valid(t.accent) then t.accent=t.preset end
    if t.main~=nil and not N.valid(t.main) then t.main=nil end
    return t
end

-- The 12 colours for a preset, accent and optional main colour.
function N.palette(preset,accent,main)
    local pal
    if main then
        local light=N.luminance(main)>0.29
        local ink,op=light and "#101217" or "#ffffff",light and "#ffffff" or "#000000"
        pal={N.mix(main,op,.12),main,N.mix(main,ink,.055),N.mix(main,op,.24),N.mix(main,ink,.09),N.mix(main,ink,.17),
            N.mix(main,accent,.24),N.mix(main,ink,.13),N.mix(main,ink,.24),N.mix(main,ink,.64),ink,N.mix(main,ink,.09)}
    else
        pal={}
        for i,v in ipairs((byId[preset] or byId[N.DEFAULT]).pal) do pal[i]=v end
        if accent~=preset then pal[7]=N.mix(pal[2],accent,.22) end
    end
    return pal
end

local function set(name,hex,alpha)
    local r,g,b=N.rgb(hex)
    local c=ns.Theme.COLORS[name]
    if type(c)~="table" then c={}; ns.Theme.COLORS[name]=c end
    c[1],c[2],c[3],c[4]=r,g,b,alpha or 1
end

function N.apply()
    if not (ns.Theme and ns.Theme.COLORS) then return end
    local t=N.settings()
    local p=N.palette(t.preset,t.accent,t.main)
    local bg,surface,card,deep,control,highlight,tint,line,edge,muted,ink=p[1],p[2],p[3],p[4],p[5],p[6],p[7],p[8],p[9],p[10],p[11]
    set("panel",bg,0.97); set("header",surface); set("card",card); set("cardHover",control); set("dark",deep)
    set("border",line); set("accent",t.accent); set("accentDim",tint); set("text",ink); set("muted",muted)
    set("disabled",N.mix(muted,bg,.45)); set("highlight",highlight); set("edge",edge)
    set("onAccent",N.luminance(t.accent)>0.29 and "#141619" or "#ffffff")
    N.current={preset=t.preset,accent=t.accent,main=t.main or surface}
    return p
end

function N.choosePreset(id)
    if not byId[id] then return end
    local t=N.settings()
    t.preset,t.accent,t.main=id,id,nil
    N.apply()
end
function N.setAccent(hex) if N.valid(hex) then N.settings().accent=hex; N.apply() end end
function N.setMain(hex) if hex==nil or N.valid(hex) then N.settings().main=hex; N.apply() end end
function N.presetName(id)
    local p=byId[id]
    if not p then return nil end
    return ns.Locale and ns.Locale.lang()=="en" and p.en or p.de
end

-- The client's colour picker (the newer SetupColorPickerAndShow or the older field interface).
-- onChange(hex) while choosing (cheap: e.g. the orb), onDone(hex) once when the picker closes, or
-- onDone(nil) when it was cancelled. The window is rebuilt only in onDone: frames cannot be freed.
local pending
local hooked
local function finish()
    local p=pending
    pending=nil
    if not p then return end
    local r,g,b=ColorPickerFrame:GetColorRGB()
    p.done(not p.cancelled and N.hex(r,g,b) or nil)
end
function N.pick(hex,onChange,onDone)
    local picker=ColorPickerFrame
    if not picker then return false end
    if not hooked and picker.HookScript then picker:HookScript("OnHide",finish); hooked=true end
    if pending then pending.cancelled=true; finish() end
    local r,g,b=N.rgb(N.valid(hex) and hex or N.DEFAULT)
    local state={done=onDone or function() end}
    local function changed()
        if pending~=state then return end
        local cr,cg,cb=picker:GetColorRGB()
        if onChange then onChange(N.hex(cr,cg,cb)) end
    end
    local function cancel() if pending==state then state.cancelled=true end end
    pending=state
    if type(picker.SetupColorPickerAndShow)=="function" then
        picker:SetupColorPickerAndShow({r=r,g=g,b=b,hasOpacity=false,swatchFunc=changed,cancelFunc=cancel})
    else
        picker.hasOpacity=false
        picker.previousValues={r,g,b}
        picker.func=changed
        picker.opacityFunc=nil
        picker.cancelFunc=cancel
        if picker.SetColorRGB then picker:SetColorRGB(r,g,b) end
        pending=nil; picker:Hide(); pending=state; picker:Show()
    end
    return true
end
N.finishPick=finish
