local _,ns=...
-- P6.4 Tree of the data set catalog with tri-state checkboxes, used by the recording filter and the
-- export filter. Rows are pooled; the full tree has about 175 rows. The model decides states and
-- what a click does:
--   model.state(node)  -> "on" | "some" | "off" | "locked"
--   model.toggle(node) -> called on a checkbox click
--   model.info(node)   -> optional text on the right
--   model.tooltip(node, tooltip) -> optional extra tooltip lines
-- node = {category=id} or {kind=kind}
local Tree={ROW=20,INDENT=16}
ns.UI=ns.UI or {}
ns.UI.Tree=Tree

local FLAT="Interface\\Buttons\\WHITE8x8"

local function catalog() return ns.Catalog end
local function L() return ns.Locale end

local function sortedTypes(c)
    local K,Lx=catalog(),L()
    local list={}
    for _,kind in ipairs(c.types) do list[#list+1]=kind end
    table.sort(list,function(a,b) return Lx.label(K.types[a])<Lx.label(K.types[b]) end)
    return list
end

local function makeRow(tree)
    local Theme=ns.Theme
    local row=CreateFrame("Button",nil,tree.content)
    row:SetHeight(Tree.ROW)
    local hover=row:CreateTexture(nil,"BACKGROUND")
    hover:SetAllPoints(); hover:SetTexture(FLAT); hover:SetVertexColor(Theme.Color("cardHover")); hover:Hide()
    row.hover=hover
    local arrow=CreateFrame("Button",nil,row)
    arrow:SetSize(16,16)
    arrow.text=Theme.CreateText(arrow,"GameFontHighlight","muted")
    arrow.text:SetPoint("CENTER")
    row.arrow=arrow
    local box=CreateFrame("Button",nil,row,Theme.BACKDROP_TEMPLATE)
    box:SetSize(14,14)
    Theme.ApplyBackdrop(box,"dark","border")
    local mark=box:CreateTexture(nil,"ARTWORK")
    mark:SetTexture(FLAT)
    box.mark=mark
    row.box=box
    local label=Theme.CreateText(row,"GameFontHighlightSmall","text")
    label:SetJustifyH("LEFT"); label:SetWordWrap(false)
    row.label=label
    local info=Theme.CreateText(row,"GameFontHighlightSmall","muted")
    info:SetPoint("RIGHT",-6,0); info:SetJustifyH("RIGHT")
    row.info=info
    label:SetPoint("RIGHT",info,"LEFT",-8,0)
    box:SetScript("OnClick",function() if row.node and tree.model.toggle then tree.model.toggle(row.node); tree:Refresh() end end)
    arrow:SetScript("OnClick",function()
        local id=row.node and row.node.category
        if id then tree.expanded[id]=not tree.expanded[id]; tree:Refresh() end
    end)
    row:SetScript("OnClick",function()
        local id=row.node and row.node.category
        if id then tree.expanded[id]=not tree.expanded[id]; tree:Refresh()
        elseif row.node and tree.model.toggle then tree.model.toggle(row.node); tree:Refresh() end
    end)
    row:SetScript("OnEnter",function(self)
        hover:Show()
        if not GameTooltip or not self.node then return end
        local K,Lx=catalog(),L()
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local entry=self.node.kind and K.types[self.node.kind] or K.categories[self.node.category]
        GameTooltip:AddLine(Lx.label(entry),1,1,1)
        GameTooltip:AddLine(Lx.description(entry),0.8,0.8,0.8,true)
        if self.node.kind then GameTooltip:AddLine(self.node.kind,0.5,0.5,0.5) end
        if tree.model.tooltip then tree.model.tooltip(self.node,GameTooltip) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave",function() hover:Hide(); if GameTooltip then GameTooltip:Hide() end end)
    return row
end

local function paint(row,state)
    local Theme=ns.Theme
    local mark=row.box.mark
    mark:ClearAllPoints()
    if state=="on" or state=="locked" then
        mark:SetPoint("TOPLEFT",3,-3); mark:SetPoint("BOTTOMRIGHT",-3,3)
        mark:SetVertexColor(Theme.Color(state=="locked" and "disabled" or "accent")); mark:Show()
    elseif state=="some" then
        mark:SetPoint("LEFT",3,0); mark:SetPoint("RIGHT",-3,0); mark:SetHeight(4)
        mark:SetVertexColor(Theme.Color("accent")); mark:Show()
    else
        mark:Hide()
    end
end

-- Visible rows: the full tree by expansion state, or the search hits with their ancestors.
function Tree:Rows()
    local K=catalog()
    local rows={}
    local hits=self.hits
    local function walk(id,depth)
        local c=K.categories[id]
        if hits and not hits.visible[id] then return end
        rows[#rows+1]={node={category=id},depth=depth}
        local open=hits and true or self.expanded[id]
        if not open then return end
        local children={}
        for _,child in ipairs(c.children) do children[#children+1]=child end
        for _,child in ipairs(children) do walk(child,depth+1) end
        for _,kind in ipairs(sortedTypes(c)) do
            if not hits or hits.types[kind] or hits.categories[id] then
                rows[#rows+1]={node={kind=kind},depth=depth+1}
            end
        end
    end
    walk("all",0)
    return rows
end

function Tree:Refresh()
    local K,Lx=catalog(),L()
    local list=self:Rows()
    for i,item in ipairs(list) do
        local row=self.pool[i] or makeRow(self)
        self.pool[i]=row
        row.node=item.node
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",0,-(i-1)*Tree.ROW)
        row:SetPoint("RIGHT",self.content,"RIGHT")
        local x=4+item.depth*Tree.INDENT
        row.arrow:ClearAllPoints(); row.arrow:SetPoint("LEFT",x,0)
        row.box:ClearAllPoints(); row.box:SetPoint("LEFT",x+18,0)
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT",row.box,"RIGHT",6,0); row.label:SetPoint("RIGHT",row.info,"LEFT",-8,0)
        if item.node.category then
            local c=K.categories[item.node.category]
            row.arrow:Show()
            row.arrow.text:SetText((self.hits or self.expanded[item.node.category]) and "–" or "+")
            row.label:SetText(Lx.label(c))
            row.label:SetFontObject("GameFontNormalSmall")
        else
            row.arrow:Hide()
            row.label:SetText(Lx.label(K.types[item.node.kind]))
            row.label:SetFontObject("GameFontHighlightSmall")
        end
        paint(row,self.model.state(item.node))
        row.info:SetText(self.model.info and self.model.info(item.node) or "")
        row:Show()
    end
    for i=#list+1,#self.pool do self.pool[i]:Hide() end
    self.content:SetHeight(math.max(#list*Tree.ROW,1))
    if self.empty then
        if self.hits and #list==0 then self.empty:Show() else self.empty:Hide() end
    end
    self.count=#list
end

function Tree:SetQuery(text)
    local Q=ns.CatalogSearch
    self.hits=Q and Q.match(text) or nil
    if self.hits and not next(self.hits.visible) then self.hits.visible={} end
    self.scroll:SetVerticalScroll(0)
    self:Refresh()
end
function Tree:ExpandAll()
    for id in pairs(catalog().categories) do self.expanded[id]=true end
    self:Refresh()
end
function Tree:CollapseAll()
    self.expanded={all=true}
    self:Refresh()
end

function Tree.Create(parent,model)
    local Theme=ns.Theme
    local tree=setmetatable({model=model,pool={},expanded={all=true}},{__index=Tree})
    local box=Theme.CreatePanel(parent,"dark","border")
    local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",4,-4); scroll:SetPoint("BOTTOMRIGHT",-26,4)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(1,1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged",function(_,w) content:SetWidth(w) end)
    local empty=Theme.CreateText(box,"GameFontHighlightSmall","muted")
    empty:SetPoint("TOP",0,-20); empty:SetText(L().get("REC_NO_HITS")); empty:Hide()
    tree.box,tree.scroll,tree.content,tree.empty=box,scroll,content,empty
    return tree
end
