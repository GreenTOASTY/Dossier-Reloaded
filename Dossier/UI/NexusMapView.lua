local _,ns=...
-- Native map art in a Nexus card. The data provider supplies normalized coordinates.
local M={}
ns.NexusMapView=M

local function restricted(value)
    return (type(issecretvalue)=="function" and issecretvalue(value))
        or (type(canaccessvalue)=="function" and not canaccessvalue(value))
end

local function fromAPI(call,...)
    if type(call)~="function" then return nil end
    local ok,value=pcall(call,...)
    if not ok or restricted(value) then return nil end
    if type(value)=="table" and type(canaccesstable)=="function" and not canaccesstable(value) then return nil end
    return value
end

local function dimension(value)
    return not restricted(value) and type(value)=="number" and value>0 and value<=32768 and value%1==0
end

function M.tiles(api,map)
    local layers=api and fromAPI(api.GetMapArtLayers,map)
    local layer=type(layers)=="table" and layers[1]
    if restricted(layer) or type(layer)~="table"
        or (type(canaccesstable)=="function" and not canaccesstable(layer)) then return nil end
    local w,h,tw,th=layer.layerWidth,layer.layerHeight,layer.tileWidth,layer.tileHeight
    if not (dimension(w) and dimension(h) and dimension(tw) and dimension(th)) then return nil end
    local cols,rows=math.ceil(w/tw),math.ceil(h/th)
    if cols*rows>64 then return nil end
    local files=fromAPI(api.GetMapArtLayerTextures,map,1)
    if type(files)~="table" or #files~=cols*rows then return nil end
    local tiles={}
    for i=1,cols*rows do
        local id=files[i]
        if restricted(id) or type(id)~="number" or id<=0 or id>=2^31 or id%1~=0 then return nil end
        local x,y=(i-1)%cols*tw,math.floor((i-1)/cols)*th
        local width,height=math.min(tw,w-x),math.min(th,h-y)
        tiles[i]={id=id,x=x/w,y=y/h,w=width/w,h=height/h,u=width/tw,v=height/th}
    end
    return {ratio=w/h,tiles=tiles}
end

local function mapName(id,t)
    local info=C_Map and fromAPI(C_Map.GetMapInfo,id)
    local name=type(info)=="table" and info.name
    return not restricted(name) and ns.NexusSpec.plain(name,90) or t("MAP_ZONE",id)
end

function M.create(parent,t,menu)
    local root=CreateFrame("Frame",nil,parent)
    root:SetAllPoints(parent)
    local map=CreateFrame("Frame",nil,root)
    map:EnableMouse(true)
    map:SetScript("OnMouseUp",function(_,button) if button=="RightButton" then menu() end end)
    local floor=map:CreateTexture(nil,"BACKGROUND")
    floor:SetAllPoints(map)
    floor:SetColorTexture(ns.Theme.Color("card"))
    local selector=ns.Theme.CreateButton(root,"",180,20,"default",function()
        local index=root.index%#root.maps+1
        root.mapID=root.maps[index].id
        root:update(root.maps,root.item,root.w,root.h)
    end)
    selector:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    local name=ns.NexusChrome.text(root,"meta","muted")
    name:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    name:SetPoint("RIGHT",root,"RIGHT",0,0)
    name:SetWordWrap(false)
    local textures,markers,paths={},{},{}
    local function marker()
        local point=CreateFrame("Frame",nil,map)
        point:EnableMouse(true)
        local texture=point:CreateTexture(nil,"OVERLAY")
        texture:SetAllPoints(point)
        texture:SetColorTexture(ns.Theme.Color("accent"))
        point:SetScript("OnMouseUp",function(_,button) if button=="RightButton" then menu() end end)
        point:SetScript("OnEnter",function(self)
            if GameTooltip then
                GameTooltip:SetOwner(self,"ANCHOR_TOP")
                GameTooltip:SetText(t("MAP_COUNT",ns.Locale.number(self.count)))
                GameTooltip:Show()
            end
        end)
        local function hide(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        point:SetScript("OnLeave",hide)
        point:SetScript("OnHide",hide)
        return point
    end

    function root:update(groups,item,w,h)
        if rawget(self,"item")~=item then self.mapID=nil end
        self.maps,self.item,self.w,self.h=groups,item,w,h
        if #groups==0 or w<12 or h<12 then self:Hide(); return nil end
        local index=1
        for i,group in ipairs(groups) do if group.id==rawget(self,"mapID") then index=i; break end end
        local group=groups[index]
        self.index,self.mapID=index,group.id
        if rawget(self,"artID")~=group.id then
            self.artID=group.id
            self.art=M.tiles(C_Map,group.id)
            self.mapName=mapName(group.id,t)
        end
        local art=rawget(self,"art")
        if #groups>1 and w>=60 and h>=55 then
            selector:SetWidth(math.min(180,w))
            selector:SetLabel(t("MAP_CYCLE",self.mapName))
            selector:Show()
            name:Hide()
        elseif #groups==1 and h>=55 then
            selector:Hide(); name:SetText(self.mapName); name:Show()
        else
            selector:Hide(); name:Hide()
        end
        local top=h>=55 and 23 or 0
        local ratio=art and art.ratio or 1.5
        local width=math.min(w,(h-top)*ratio)
        local height=width/ratio
        map:ClearAllPoints()
        map:SetPoint("TOPLEFT",root,"TOPLEFT",(w-width)/2,-top-(h-top-height)/2)
        map:SetSize(width,height)
        local tiles=art and art.tiles or {}
        for i,list in ipairs(tiles) do
            local tex=textures[i]
            if not tex then tex=map:CreateTexture(nil,"ARTWORK"); textures[i]=tex end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",map,"TOPLEFT",list.x*width,-list.y*height)
            tex:SetSize(list.w*width,list.h*height)
            tex:SetTexture(list.id)
            tex:SetTexCoord(0,list.u,0,list.v)
            tex:Show()
        end
        for i=#tiles+1,#textures do textures[i]:Hide() end
        local used=0
        local scale=ns.NexusRoute and ns.NexusRoute.SCALE or 1
        for _,path in ipairs(group.routes or {}) do
            for i=2,#path do
                used=used+1
                local line=paths[used]
                if not line then
                    line=map:CreateLine(nil,"OVERLAY")
                    line:SetThickness(2)
                    line:SetColorTexture(ns.Theme.Color("accent"))
                    paths[used]=line
                end
                local a,b=path[i-1],path[i]
                line:SetStartPoint("TOPLEFT",map,a[1]/scale*width,-a[2]/scale*height)
                line:SetEndPoint("TOPLEFT",map,b[1]/scale*width,-b[2]/scale*height)
                line:Show()
            end
        end
        for i=used+1,#paths do paths[i]:Hide() end
        for i,p in ipairs(group.points) do
            local dot=markers[i]
            if not dot then dot=marker(); markers[i]=dot end
            dot.count=p.count
            local size=math.min(14,4+math.sqrt(p.count),width,height)
            dot:ClearAllPoints()
            dot:SetPoint("TOPLEFT",map,"TOPLEFT",math.max(0,math.min(width-size,p.x*width-size/2)),
                -math.max(0,math.min(height-size,p.y*height-size/2)))
            dot:SetSize(size,size)
            dot:Show()
        end
        for i=#group.points+1,#markers do markers[i]:Hide() end
        self:Show()
        return art~=nil
    end
    return root
end

