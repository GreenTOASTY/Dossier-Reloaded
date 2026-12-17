local _,ns=...
-- Draws the layers of Workspace/MapLayers.lua on the map frame of a card, plus their legend. Only what lies in
-- or next to the visible part is drawn, with as much detail as the zoom can show.
local D={LEGEND_ROW=15}
ns.WorkspaceMapDraw=D

local DOT=10
local CLUSTER=26

-- c: {width,height} of the whole map in pixels, {vw,vh,left,top} the visible part, keep(x,y) inside a cut
function D.create(map,viewport,root,t,format)
    local draw={}
    local lines,unders,dots,labels,tiles={},{},{},{},{}
    local legend
    local hitPoints={}
    local function pool(list,make)
        local n=0
        return function()
            n=n+1
            local o=list[n]
            if not o then o=make(); list[n]=o end
            return o
        end,function() for i=n+1,#list do list[i]:Hide() end return n end
    end
    local function lineMaker(level)
        return function() return map:CreateLine(nil,"OVERLAY",nil,level) end
    end

    local function paths(layer,c,nextLine,nextUnder)
        local S=ns.WorkspaceRoute.SCALE
        local thick=(layer.layer and layer.layer.size) or c.thick
        local px=ns.WorkspaceMapView.pixel(map)
        local w,h=c.width/S,c.height/S
        -- visible part plus half a view on each side, in map units
        local x0,x1=(-c.left-c.vw/2)/w,(-c.left+c.vw*1.5)/w
        local y0,y1=(-c.top-c.vh/2)/h,(-c.top+c.vh*1.5)/h
        local tolerance=0.6/math.max(w,h)
        local segments
        for _=1,12 do
            segments={}
            for _,path in ipairs(layer.paths) do
                local a=path[1]
                for k=2,#path do
                    local b=path[k]
                    if (b[4] or math.huge)>tolerance or k==#path then
                        if math.max(a[1],b[1])>=x0 and math.min(a[1],b[1])<=x1 and math.max(a[2],b[2])>=y0 and math.min(a[2],b[2])<=y1 then
                            segments[#segments+1]=a; segments[#segments+1]=b
                        end
                        a=b
                    end
                end
                if #segments>2*ns.WorkspaceRoute.MAX_LINES*1.5 then break end
            end
            if #segments<=2*ns.WorkspaceRoute.MAX_LINES then break end
            tolerance=tolerance*1.8
        end
        -- QA-080: many passes on top of each other stay apart when the line gets thinner (never below 2 px)
        if not (layer.layer and layer.layer.size) and #segments>600 then
            thick=math.max(2*px,thick*math.max(0.45,math.sqrt(600/#segments)))
        end
        local base,low,high=layer.color,layer.low,layer.high
        for i=1,#segments,2 do
            local a,b=segments[i],segments[i+1]
            local r,g,bl,alpha=base[1],base[2],base[3],layer.alpha
            if layer.value then
                local v=layer.value(a,b)
                if v and low then r,g,bl=ns.WorkspaceMapLayers.ramp(high>low and (v-low)/(high-low) or 0.5)
                else r,g,bl,alpha=0.6,0.6,0.6,alpha*0.6 end
            end
            local shown=c.keep(a[1]/S,a[2]/S) and c.keep(b[1]/S,b[2]/S)
            local ax,ay,bx,by=a[1]*w,-a[2]*h,b[1]*w,-b[2]*h
            -- a dark line below keeps the trail readable on the light map art (owner 13.12.2026)
            local under,line=nextUnder(),nextLine()
            under:SetColorTexture(0,0,0,0.65*alpha)
            line:SetColorTexture(r,g,bl,alpha)
            for _,l in ipairs({under,line}) do
                l:SetThickness(l==line and thick or thick+2*px)
                l:SetStartPoint("TOPLEFT",map,ax,ay)
                l:SetEndPoint("TOPLEFT",map,bx,by)
                l:SetShown(shown)
            end
        end
    end

    -- QA-080: where the recording of one session breaks off and goes on elsewhere on this map. Both ends are
    -- marked and loose dots show which belong together; no way is drawn, because none was recorded.
    local function gaps(layer,c,nextDot)
        local S=ns.WorkspaceRoute.SCALE
        local count=0
        local date=date or os.date
        for i=1,#layer.paths-1 do
            local before,after=layer.paths[i],layer.paths[i+1]
            local a,b=before[#before],after[1]
            if before.session and before.session==after.session and before.actor==after.actor and a and b and a[3] and b[3] and b[3]>=a[3] then
                local ax,ay,bx,by=a[1]/S*c.width,a[2]/S*c.height,b[1]/S*c.width,b[2]/S*c.height
                local length=math.sqrt((bx-ax)^2+(by-ay)^2)
                if length>=14 and count<40 and c.keep(a[1]/S,a[2]/S) and c.keep(b[1]/S,b[2]/S) then
                    count=count+1
                    local steps=math.max(1,math.min(14,math.floor(length/14)))
                    local tip={key=after,t("MAP_GAP"),t("MAP_GAP_TEXT",date("%H:%M:%S",a[3]),date("%H:%M:%S",b[3]))}
                    for k=0,steps do
                        local x,y=ax+(bx-ax)*k/steps,ay+(by-ay)*k/steps
                        local last=k==0 or k==steps
                        for n=1,2 do
                            local dot=nextDot()
                            local side=(last and 7 or 3)+(n==1 and 2 or 0)
                            dot:ClearAllPoints()
                            dot:SetPoint("CENTER",map,"TOPLEFT",x,-y)
                            dot:SetSize(side,side)
                            if n==1 then dot:SetColorTexture(0,0,0,0.6*layer.alpha) else dot:SetColorTexture(1,1,1,(last and 0.9 or 0.55)*layer.alpha) end
                            if dot.SetRotation then dot:SetRotation(0) end
                            dot:Show()
                        end
                        if last or k%2==0 then hitPoints[#hitPoints+1]={x=x,y=y,r=last and 8 or 5,lines=tip} end
                    end
                end
            end
        end
        return count
    end

    local function points(layer,c,nextDot,nextLabel)
        local size=layer.layer.size or DOT
        local list=layer.points
        local each=layer.layer.display=="each" and #list<=ns.WorkspaceRoute.MAX_LINES
        local groups=ns.WorkspaceMapLayers.cluster(list,c.width,c.height,each and 2 or math.max(CLUSTER,size*1.8))
        local rgb=layer.color
        local shownCount=0
        for _,p in ipairs(groups) do
            local x,y=p.x*c.width,p.y*c.height
            if c.keep(p.x,p.y) and x+c.left>=-c.vw/2 and x+c.left<=c.vw*1.5 and y+c.top>=-c.vh/2 and y+c.top<=c.vh*1.5
                and shownCount<ns.WorkspaceRoute.MAX_LINES then
                shownCount=shownCount+1
                local big=each and size or math.min(30,size+5*math.log(p.n))
                for n=1,2 do
                    local dot=nextDot()
                    local side=n==1 and big+2 or big
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER",map,"TOPLEFT",x,-y)
                    dot:SetSize(side,side)
                    if n==1 then dot:SetColorTexture(0,0,0,0.7*layer.alpha) else dot:SetColorTexture(rgb[1],rgb[2],rgb[3],layer.alpha) end
                    if dot.SetRotation then dot:SetRotation(math.pi/4) end
                    dot:Show()
                end
                if not each and p.n>1 then
                    local text=nextLabel()
                    text:ClearAllPoints()
                    text:SetPoint("CENTER",map,"TOPLEFT",x,-y)
                    text:SetTextColor(1,1,1)
                    text:SetText(ns.Locale.number(p.n))
                    text:Show()
                end
                hitPoints[#hitPoints+1]={x=x,y=y,r=math.max(7,big/2+2),point=p,layer=layer}
            end
        end
    end

    local function cells(layer,c,nextTile,nextLabel)
        local n,rgb=layer.cells,layer.color
        local w,h=c.width/n,c.height/n
        for _,cell in ipairs(layer.heat) do
            if c.keep((cell.col+0.5)/n,(cell.row+0.5)/n) then
                local f=layer.max>0 and math.sqrt(math.abs(cell.value)/layer.max) or 0
                local tile=nextTile()
                tile:ClearAllPoints()
                tile:SetPoint("TOPLEFT",map,"TOPLEFT",cell.col*w,-cell.row*h)
                tile:SetSize(w,h)
                if cell.value<0 then tile:SetColorTexture(0.18,0.6,1,(0.2+0.6*f)*layer.alpha)
                else tile:SetColorTexture(rgb[1],rgb[2],rgb[3],(0.2+0.6*f)*layer.alpha) end
                tile:Show()
                if layer.layer.numbers and w>=26 and h>=12 then
                    local text=nextLabel()
                    text:ClearAllPoints()
                    text:SetPoint("CENTER",map,"TOPLEFT",(cell.col+0.5)*w,-(cell.row+0.5)*h)
                    text:SetTextColor(1,1,1)
                    text:SetText(format and format(layer.unit,cell.value) or ns.Locale.number(cell.value))
                    text:Show()
                end
            end
        end
    end

    function draw:draw(list,c)
        hitPoints={}
        local nextTile,endTiles=pool(tiles,function() return map:CreateTexture(nil,"ARTWORK",nil,2) end)
        local nextUnder,endUnders=pool(unders,lineMaker(5))
        local nextLine,endLines=pool(lines,lineMaker(6))
        local nextDot,endDots=pool(dots,function() return map:CreateTexture(nil,"OVERLAY",nil,7) end)
        local nextLabel,endLabels=pool(labels,function()
            local text=ns.WorkspaceChrome.text(map,"meta","text")
            text:SetWordWrap(false)
            text:SetShadowColor(0,0,0,1); text:SetShadowOffset(1,-1)
            return text
        end)
        for _,layer in ipairs(list) do if not layer.off then
            if layer.paths then paths(layer,c,nextLine,nextUnder) end
            if layer.heat then cells(layer,c,nextTile,nextLabel) end
            if layer.paths then layer.gaps=gaps(layer,c,nextDot) end
            if layer.points then points(layer,c,nextDot,nextLabel) end
        end end
        endTiles(); endUnders(); endDots(); endLabels()
        self.lineCount=endLines()
        self.hits=hitPoints
    end

    local function valueText(unit,v)
        if not v then return "–" end
        if unit=="speed" then return string.format("%d %%",math.floor(v+0.5)) end
        if unit=="relative" then return "" end
        local base=unit:match("^(.-)/h$")
        if base and not ns.WorkspaceSpec.UNITS[unit] then return (format and format(base,v) or ns.Locale.number(v)).."/h" end
        return format and format(unit,v) or ns.Locale.number(v)
    end

    -- Tooltip lines under the mouse (map pixels), or nil
    function draw:tip(x,y)
        local best,distance
        for _,h in ipairs(hitPoints) do
            local d=(h.x-x)^2+(h.y-y)^2
            if d<=h.r*h.r and (not best or d<distance) then best,distance=h,d end
        end
        if not best then return nil end
        if best.lines then return best.lines end
        local p,layer=best.point,best.layer
        local out={key=p,ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang())}
        table.sort(p.names,function(a,b) return a[2]>b[2] or a[2]==b[2] and tostring(a[1])<tostring(b[1]) end)
        for i=1,math.min(5,#p.names) do
            local e=p.names[i]
            out[#out+1]=p.n>1 and tostring(e[1]).." × "..ns.Locale.number(e[2]) or tostring(e[1])
        end
        if #p.names>5 then out[#out+1]=t("MAP_MORE",#p.names-5) end
        if layer.unit and layer.unit~="count" and p.v~=0 then out[#out+1]=valueText(layer.unit,p.v) end
        local date=date or os.date
        local shape=ns.Locale.lang()=="de" and "%d.%m.%Y %H:%M" or "%Y-%m-%d %H:%M"
        local a,b=date(shape,p.first),date(shape,p.last)
        out[#out+1]=p.n>1 and t("MAP_RECORDS",ns.Locale.number(p.n))..(a~=b and " · "..a.." – "..b or " · "..a) or a
        return out
    end

    -- One row per layer: colour, name, for coloured paths the value span. A click switches the layer.
    function draw:legend(list,w,h,top,toggle)
        local room=math.floor((h-(top or 0)-8)/D.LEGEND_ROW/2)
        if not list or w<150 or room<1 then if legend then legend:Hide() end return end
        if not legend then
            legend=CreateFrame("Frame",nil,root)
            legend.bg=legend:CreateTexture(nil,"BACKGROUND")
            legend.bg:SetAllPoints(legend)
            legend.bg:SetColorTexture(0,0,0,0.55)
            legend.rows={}
            draw.legendFrame=legend
        end
        if legend.SetFrameLevel and viewport.GetFrameLevel then legend:SetFrameLevel(viewport:GetFrameLevel()+6) end
        local widest=0
        for i,layer in ipairs(list) do
            local row=legend.rows[i]
            if not row and i<=room then
                row=CreateFrame("Button",nil,legend)
                row:SetHeight(D.LEGEND_ROW)
                row.mark={}
                for n=1,4 do
                    row.mark[n]=row:CreateTexture(nil,"ARTWORK")
                    row.mark[n]:SetPoint("LEFT",row,"LEFT",4+(n-1)*4,0)
                    row.mark[n]:SetSize(4,8)
                end
                row.text=ns.WorkspaceChrome.text(row,"meta","text")
                row.text:SetPoint("LEFT",row,"LEFT",25,0)
                row.text:SetWordWrap(false)
                row:SetScript("OnClick",function(self) self.toggle(self.index,not self.off) end)
                ns.Theme.SetTip(row,function() return t(row.off and "MAP_LAYER_ON" or "MAP_LAYER_OFF") end,"ANCHOR_TOP")
                legend.rows[i]=row
            end
            if row then
                row:SetShown(i<=room)
                row.index,row.off,row.toggle=layer.index,layer.off,toggle
                row:SetPoint("TOPLEFT",legend,"TOPLEFT",0,-2-(i-1)*D.LEGEND_ROW)
                for n,mark in ipairs(row.mark) do
                    local r,g,b=layer.color[1],layer.color[2],layer.color[3]
                    if layer.value and layer.layer.value~="combat" then r,g,b=ns.WorkspaceMapLayers.ramp((n-1)/3)
                    elseif layer.layer.value=="combat" then r,g,b=ns.WorkspaceMapLayers.ramp(n>2 and 1 or 0) end
                    mark:SetColorTexture(r,g,b,layer.off and 0.25 or 1)
                end
                local text=ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang())
                if layer.low and layer.layer.value~="combat" and layer.unit~="relative" then
                    text=text.."  "..valueText(layer.unit,layer.low).." – "..valueText(layer.unit,layer.high)
                end
                if layer.heat and layer.max and layer.max>0 then text=text.."  ≤ "..valueText(layer.unit,layer.max) end
                if layer.busy then text=text.." · "..t("C_INDEXING") end
                row.text:SetTextColor(ns.Theme.Color(layer.off and "muted" or "text"))
                row.text:SetText(text)
                widest=math.max(widest,(row.text.GetStringWidth and row.text:GetStringWidth() or 100)+32)
            end
        end
        for i=#list+1,#legend.rows do legend.rows[i]:Hide() end
        local width=math.min(w-8,widest)
        for _,row in ipairs(legend.rows) do row:SetWidth(width); row.text:SetWidth(width-28) end
        legend:ClearAllPoints()
        legend:SetPoint("BOTTOMLEFT",root,"BOTTOMLEFT",4,4)
        legend:SetSize(width,math.min(room,#list)*D.LEGEND_ROW+4)
        legend:Show()
    end
    function draw:hideLegend() if legend then legend:Hide() end end
    return draw
end
