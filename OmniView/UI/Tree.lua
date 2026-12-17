local _,ns=...
-- P6.4 Tree of the data set catalog with tri-state checkboxes, used by the recording filter and the
-- export filter. Rows are pooled; the full tree has about 175 rows. The model decides states and
-- what a click does:
--   model.state(node)  -> "on" | "some" | "off" | "locked"
--   model.toggle(node) -> called on a checkbox click
--   model.info(node)   -> optional text on the right
--   model.tooltip(node, tooltip) -> optional extra tooltip lines
-- node = {category=id} or {kind=kind}
-- R3-09 (13.12.2026): flat mode, one row per data type with column headers that sort on click.
--   model.columns            -> {{key=,label=,width=}, ...} right of the name column (right to left order)
--   model.cell(kind,key)     -> text of a column
--   model.sortValue(kind,key)-> number or string to sort by (key "name" and "state" are built in)
local Tree={ROW=20,INDENT=16,HEADER=22}
ns.UI=ns.UI or {}
ns.UI.Tree=Tree

local FLAT="Interface\\Buttons\\WHITE8x8"

local function catalog() return ns.Catalog end
local function L() return ns.Locale end

-- model.compare(a,b) (optional) orders the types inside each category; categories keep their place
local function sortedTypes(c,model)
    local K,Lx=catalog(),L()
    local list={}
    for _,kind in ipairs(c.types) do list[#list+1]=kind end
    local cmp=model and model.compare and model.compare(c)
    if cmp==false then return list end
    table.sort(list,cmp or function(a,b) return Lx.label(K.types[a])<Lx.label(K.types[b]) end)
    return list
end

local function expandKey(tree,node)
    if not node then return nil end
    return node.category or (not tree.flat and tree.model.childRows and node.kind=="chat.message" and node.kind)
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
    row.cells={}
    label:SetPoint("RIGHT",info,"LEFT",-8,0)
    box:SetScript("OnClick",function() if row.node and tree.model.toggle then tree.model.toggle(row.node); tree:Refresh() end end)
    arrow:SetScript("OnClick",function()
        local id=expandKey(tree,row.node)
        if id then tree.expanded[id]=not tree.expanded[id]; tree:Refresh() end
    end)
    row:SetScript("OnClick",function()
        local id=expandKey(tree,row.node)
        if id then tree.expanded[id]=not tree.expanded[id]; tree:Refresh()
        elseif row.node and tree.model.toggle then tree.model.toggle(row.node); tree:Refresh() end
    end)
    row:SetScript("OnEnter",function() hover:Show() end)
    row:SetScript("OnLeave",function() hover:Hide() end)
    -- R4-132: the explanation opens as chosen (hover or middle mouse button), see Theme.SetTip
    local function explain(_,tip)
        if not row.node then return nil end
        local K,Lx=catalog(),L()
        if row.node.chat then
            tip:AddLine(row.node.label,1,1,1)
            tip:AddLine(Lx.get("TIP_REC_CHAT"),0.8,0.8,0.8,true)
            return true
        end
        local entry=row.node.kind and K.types[row.node.kind] or K.categories[row.node.category]
        tip:AddLine(Lx.label(entry),1,1,1)
        tip:AddLine(Lx.description(entry),0.8,0.8,0.8,true)
        if row.node.kind then tip:AddLine(row.node.kind,0.5,0.5,0.5) end
        if tree.model.tooltip then tree.model.tooltip(row.node,tip) end
        return true
    end
    ns.Theme.SetTip(row,explain)
    -- R4-69: the tick box and the arrow sit on the row; hovering them explains the row too
    for _,child in ipairs({box,arrow}) do
        child:SetScript("OnEnter",function() hover:Show() end)
        child:SetScript("OnLeave",function() hover:Hide() end)
        ns.Theme.SetTip(child,explain)
    end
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

-- model.include(kind) (optional) hides types; categories without a visible type then disappear too.
local function anyIncluded(K,id,include)
    local c=K.categories[id]
    for _,kind in ipairs(c.types) do if include(kind) then return true end end
    for _,child in ipairs(c.children) do if anyIncluded(K,child,include) then return true end end
    return false
end
-- Visible rows: the full tree by expansion state, or the search hits with their ancestors.
local function flatRows(self)
    local K,Lx=catalog(),L()
    local include=self.model and self.model.include
    local hits=self.hits
    local rows={}
    for kind,t in pairs(K.types) do
        if (not include or include(kind)) and (not hits or hits.types[kind] or hits.categories[t.category]) then
            rows[#rows+1]={node={kind=kind},depth=0}
        end
    end
    local key,desc,model=self.sortKey or "name",self.sortDesc,self.model
    local function value(kind)
        if key=="name" then return Lx.label(K.types[kind]) end
        if key=="state" then local st=model.state({kind=kind}); return st=="off" and 0 or st=="locked" and 2 or 1 end
        return model.sortValue and model.sortValue(kind,key) or ""
    end
    local cache={}
    for _,r in ipairs(rows) do cache[r.node.kind]={value(r.node.kind),Lx.label(K.types[r.node.kind])} end
    table.sort(rows,function(a,b)
        local x,y=cache[a.node.kind],cache[b.node.kind]
        if x[1]~=y[1] then
            if type(x[1])~=type(y[1]) then return type(x[1])=="number" end
            if desc then return x[1]>y[1] end
            return x[1]<y[1]
        end
        if x[2]~=y[2] then return x[2]<y[2] end
        return a.node.kind<b.node.kind
    end)
    return rows
end

function Tree:Rows()
    if self.flat then return flatRows(self) end
    local K=catalog()
    local rows={}
    local hits=self.hits
    local include=self.model and self.model.include
    local key,desc=self.groupSortKey,self.groupSortDesc
    local function sort(values,asNode)
        if not key then return end
        table.sort(values,function(a,b)
            local x,y=self.model.groupValue(asNode(a),key),self.model.groupValue(asNode(b),key)
            if x==y then return a<b end
            return (desc and x>y) or (not desc and x<y)
        end)
    end
    local function walk(id,depth)
        local c=K.categories[id]
        if hits and not hits.visible[id] then return end
        if include and id~="all" and not anyIncluded(K,id,include) then return end
        rows[#rows+1]={node={category=id},depth=depth}
        local open=hits and true or self.expanded[id]
        if not open then return end
        local children={}
        for _,child in ipairs(c.children) do children[#children+1]=child end
        sort(children,function(child) return {category=child} end)
        for _,child in ipairs(children) do walk(child,depth+1) end
        local types=sortedTypes(c,self.model)
        sort(types,function(kind) return {kind=kind} end)
        for _,kind in ipairs(types) do
            if (not hits or hits.types[kind] or hits.categories[id]) and (not include or include(kind)) then
                rows[#rows+1]={node={kind=kind},depth=depth+1}
                if self.model.childRows and self.expanded[kind] then
                    for _,node in ipairs(self.model.childRows(kind)) do
                        rows[#rows+1]={node=node,depth=depth+2}
                    end
                end
            end
        end
    end
    walk("all",0)
    return rows
end

-- QA-063: a column may be left out of the category view, where its value is already the row above
local function visibleColumns(self)
    local out={}
    for _,col in ipairs(self.model.columns or {}) do if self.flat or not col.flatOnly then out[#out+1]=col end end
    return out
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
        local node=item.node
        local expandable=expandKey(self,node)
        if expandable then
            row.arrow:Show()
            row.arrow.text:SetText(((node.category and self.hits) or self.expanded[expandable]) and "–" or "+")
        else row.arrow:Hide() end
        -- model.mark(node) (optional): text in front of the name, e.g. a warning sign
        row.label:SetText((self.model.mark and self.model.mark(node) or "")..(node.label or Lx.label(node.category and K.categories[node.category] or K.types[node.kind])))
        row.label:SetFontObject(node.category and "GameFontNormalSmall" or "GameFontHighlightSmall")
        paint(row,self.model.state(item.node))
        local columns=self.flat or self.model.groupColumns
        local cols=columns and visibleColumns(self) or {}
        local right=-6
        for c,col in ipairs(cols) do
            local cell=row.cells[c]
            if not cell then
                cell=ns.Theme.CreateText(row,"GameFontHighlightSmall","muted")
                cell:SetJustifyH("RIGHT"); cell:SetWordWrap(false)
                row.cells[c]=cell
            end
            cell:ClearAllPoints(); cell:SetPoint("RIGHT",right,0); cell:SetWidth(col.width-8)
            local value=node.kind and self.model.cell(node.kind,col.key)
                or (node.category and self.model.groupCell and self.model.groupCell(node.category,col.key))
            cell:SetText(value or "")
            cell:Show()
            right=right-col.width
        end
        for c=#cols+1,#row.cells do row.cells[c]:Hide() end
        if columns then
            row.info:SetText("")
            row.label:SetPoint("RIGHT",row,"RIGHT",right-8,0)
        else
            row.info:SetText(self.model.info and self.model.info(item.node) or "")
        end
        row:Show()
    end
    for i=#list+1,#self.pool do self.pool[i]:Hide() end
    self.content:SetHeight(math.max(#list*Tree.ROW,1))
    if self.empty then
        if self.hits and #list==0 then self.empty:Show() else self.empty:Hide() end
    end
    self.count=#list
end

-- Header row above the list in flat mode; click sorts, a second click reverses.
local function arrow(self,key)
    local group=not self.flat and self.model.groupColumns
    local sorted,descending=self.sortKey,self.sortDesc
    if group then sorted,descending=self.groupSortKey,self.groupSortDesc end
    return sorted==key and (descending and " v" or " ^") or ""
end
function Tree:PaintHeader()
    local h=self.header
    if not h then return end
    for _,b in ipairs(h.buttons) do
        local filtered=self.model.filterActive and self.model.filterActive(b.key)
        b.text:SetText(b.title..arrow(self,b.key)..(filtered and " •" or ""))
    end
end
function Tree:Sort(key)
    if not self.flat and self.model.groupColumns then
        if key==self.groupSortKey then self.groupSortDesc=not self.groupSortDesc
        else self.groupSortKey,self.groupSortDesc=key,(key~="name") end
    else
        if self.sortKey==key then self.sortDesc=not self.sortDesc
        else self.sortKey,self.sortDesc=key,(key~="name") end
        if self.onSort then self.onSort(self.sortKey,self.sortDesc) end
    end
    self:PaintHeader()
    self:Refresh()
end
function Tree:SetFlat(on)
    self.flat=on and true or nil
    local Theme=ns.Theme
    local showHeader=on or self.model.groupColumns
    if showHeader and not self.header then
        local h=CreateFrame("Frame",nil,self.box)
        h:SetPoint("TOPLEFT",4,-4); h:SetPoint("TOPRIGHT",-26,-4); h:SetHeight(Tree.HEADER)
        h.buttons={}
        local function button(key,title,justify)
            local b=CreateFrame("Button",nil,h)
            b:SetHeight(Tree.HEADER)
            b.text=Theme.CreateText(b,"GameFontNormalSmall","accent")
            b.text:SetAllPoints(); b.text:SetJustifyH(justify)
            b.key,b.title=key,title
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:SetScript("OnClick",function(_,mouse)
                if mouse=="RightButton" then
                    if self.model.headerFilter then self.model.headerFilter(key,b) end
                else self:Sort(key) end
            end)
            local tip=L().tip("REC_COL_"..string.upper(key))
            if self.model.headerFilter then tip=(tip and (tip.." ") or "")..L().get("REC_COL_ACTIONS") end
            Theme.SetTip(b,tip)
            h.buttons[#h.buttons+1]=b
            return b
        end
        local st=button("state",L().get("REC_COL_STATE"),"LEFT")
        st:SetPoint("LEFT",4,0); st:SetWidth(40)
        local right=-6
        for _,col in ipairs(self.model.columns or {}) do
            local b=button(col.key,col.label,"RIGHT")
            b:SetPoint("RIGHT",right,0); b:SetWidth(col.width-8)
            right=right-col.width
        end
        local name=button("name",L().get("REC_COL_NAME"),"LEFT")
        name:SetPoint("LEFT",st,"RIGHT",4,0); name:SetPoint("RIGHT",right-8,0)
        self.header=h
    end
    if self.header then
        local right,shown=-6,{}
        for _,col in ipairs(visibleColumns(self)) do shown[col.key]=right; right=right-col.width end
        local state
        for _,b in ipairs(self.header.buttons) do
            if b.key=="state" then state=b
            elseif b.key=="name" then
                b:ClearAllPoints(); b:SetPoint("LEFT",state,"RIGHT",4,0); b:SetPoint("RIGHT",right-8,0)
            elseif shown[b.key] then b:ClearAllPoints(); b:SetPoint("RIGHT",shown[b.key],0); b:Show()
            else b:Hide() end
        end
    end
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT",4,showHeader and -(4+Tree.HEADER) or -4); self.scroll:SetPoint("BOTTOMRIGHT",-26,4)
    if self.header then if showHeader then self.header:Show() else self.header:Hide() end end
    self:PaintHeader()
    self.scroll:SetVerticalScroll(0)
    self:Refresh()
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
    if self.model.childRows then self.expanded["chat.message"]=true end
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
