local _,ns=...
-- R4-26 (owner 13.12.2026): the prepared workspaces show what OmniView can do, and no two components look
-- the same. Every archetype has one freely designed lead component (view "canvas") plus standard cards in
-- different displays. Delivered like the other ready-made components; a player can take them apart.
local S=ns.WorkspaceSpec
local W={}
ns.WorkspaceShowcase=W

local function q(source,agg,field,where)
    return {source=source,measure={agg=agg or "count",field=field},where=where}
end
local function grouped(query,group,sort,limit)
    query.group,query.sort,query.limit=group,sort,limit
    return query
end
local function rate(query) return {op="per_hour",args={{query=query}}} end
local function one(query) return {query=query} end
local function text(x,y,w,h,s,size,color,align) return {type="text",x=x,y=y,w=w,h=h,text=s,size=size,color=color,align=align or "LEFT"} end
local function value(x,y,w,h,formula,size,color,align) return {type="value",x=x,y=y,w=w,h=h,formula=formula,size=size,color=color,align=align or "LEFT"} end
local function box(kind,x,y,w,h,fill,stroke,width,radius)
    return {type="shape",role="background",shape=kind,x=x,y=y,w=w,h=h,fill=fill,stroke=stroke,width=width,radius=radius}
end
local function line(x,y,x2,y2,stroke,width) return {type="shape",role="background",shape="line",x=x,y=y,x2=x2,y2=y2,stroke=stroke,width=width} end
local function path(points,stroke,width,closed) return {type="shape",role="background",shape="path",points=points,stroke=stroke,width=width,closed=closed} end

local LOOT={{"cause","in",{"loot","loot-model"}}}
local DONE={{"state","eq","turned-in"}}

-- Each entry: id, titles and a function(t) -> canvas; t(german,english) picks the text.
W.LEADS={
    -- a sheet of paper on a wooden board
    {id="show-farmer",de="Farmzettel",en="Farming sheet",canvas=function(t)
        local ink,soft="#2b2116","#7a6548"
        return {background={shape="round",color="#5a4024",border="#3a2815",borderWidth=3,radius=14},collapse=true,items={
            box("rect",50,40,900,920,"#f4e8cc","#cbb58a",2),
            box("circle",470,15,60,50,"#b8322a","#7d1d18",2),
            text(100,85,800,70,t("Was bringt die Runde?","What does the round pay?"),18,ink),
            line(100,165,900,165,soft,2),
            text(100,185,380,45,t("Beutegold je Stunde","Loot gold per hour"),11,soft),
            value(100,228,380,85,rate(q("money","sum","income",LOOT)),18,ink),
            text(520,185,380,45,t("Beutewert je Stunde","Loot value per hour"),11,soft),
            value(520,228,380,85,rate(q("loot","sum","value")),18,"#2f6b2f"),
            text(100,330,800,45,t("Wertvollste Funde","Most valuable finds"),11,soft),
            {type="table",x=100,y=375,w=800,h=285,query=grouped(q("loot","sum","value"),"item","value",6),color=ink,
                columns={{show="icon",width=100},{show="key",width=560},{show="value",width=340}}},
            line(100,680,900,680,soft,1),
            {type="control",control="stopwatch",var="farm-run",label=t("Farmrunde","Farm run"),category=t("Farmen","Farming"),
                x=100,y=700,w=800,h=75},
            {type="checklist",x=100,y=790,w=800,h=150,symbols="check",color=ink,rows={
                {text=t("Taschen leeren","Empty the bags")},{text=t("Ausrüstung reparieren","Repair gear")},{text=t("Munition auffüllen","Restock ammunition")}}},
        }}
    end},
    -- an account book: two columns, a total and the course
    {id="show-trader",de="Kontobuch",en="Account book",canvas=function(t)
        local light,soft,plus,minus="#eaf3ec","#8fb39a","#7ddc93","#f0907a"
        return {background={shape="rect",color="#10231a",border="#c9a24a",borderWidth=2},items={
            box("rect",0,0,1000,120,"#c9a24a"),
            text(40,28,920,70,t("Kontobuch","Account book"),18,"#10231a"),
            text(60,150,400,50,t("Einnahmen","Income"),12,soft),
            value(60,200,400,100,one(q("money","sum","income")),24,plus),
            text(540,150,400,50,t("Ausgaben","Expenses"),12,soft),
            value(540,200,400,100,one(q("money","sum","expense")),24,minus),
            line(500,150,500,320,soft,1),
            line(60,340,940,340,"#c9a24a",2),line(60,352,940,352,"#c9a24a",1),
            text(60,380,400,60,t("Unterm Strich","Bottom line"),14,light),
            value(460,370,480,90,one(q("money","sum","amount")),24,light,"RIGHT"),
            {type="chart",x=60,y=490,w=880,h=230,query=grouped(q("money","sum","amount"),"day","key",14),color="#c9a24a",width=3},
            {type="table",x=60,y=745,w=880,h=225,query=grouped(q("money","sum","amount"),"cause","value",4),color=light,
                columns={{show="key",width=620},{show="value",width=380}}},
        }}
    end},
    -- a banner with a crest for the level
    {id="show-pve",de="Heldenbanner",en="Hero banner",canvas=function(t)
        local light,soft="#fff4e0","#d9b9ba"
        return {background={shape="round",color="#4a1620",border="#d6a545",borderWidth=2,radius=10},items={
            path({{60,120},{60,620},{170,800},{280,620},{280,120}},"#d6a545",4,true),
            text(60,190,220,90,t("Stufe","Level"),17,soft,"CENTER"),
            value(60,300,220,220,one(q("xp","latest","level")),48,"#ffd66b","CENTER"),
            text(330,90,620,100,t("Erfahrung je Stunde","Experience per hour"),17,soft),
            value(330,190,620,200,rate(q("xp","sum","amount")),40,light),
            line(330,430,950,430,"#d6a545",1),
            text(330,480,190,100,"Kills",17,soft),value(330,590,190,180,one(q("kills")),32,light),
            text(540,480,190,100,t("Quests","Quests"),17,soft),value(540,590,190,180,one(q("quests",nil,nil,DONE)),32,light),
            text(750,480,200,100,t("Tode","Deaths"),17,soft),value(750,590,200,180,one(q("life",nil,nil,{{"state","eq","dead"}})),32,"#ff9b8a"),
        }}
    end},
    -- a boarding pass: stub on the right, dashed tear line
    {id="show-traveller",de="Reisepass",en="Travel pass",canvas=function(t)
        local ink,soft="#12324a","#5d7f96"
        local items={box("rect",0,0,1000,170,"#1f7aa8"),
            text(40,45,640,90,t("Unterwegs in Azeroth","Travelling Azeroth"),22,"#ffffff"),
            text(760,45,200,90,t("Fahrkarte","Ticket"),17,"#d7eefa","CENTER"),
            text(40,220,300,80,t("Gebiete","Zones"),17,soft),value(40,300,300,170,one(q("zones","distinct","zone")),36,ink),
            text(360,220,320,80,t("Orte","Places"),17,soft),value(360,300,320,170,one(q("zones","distinct","subzone")),36,ink),
            text(40,520,300,80,t("Strecke (Yards)","Distance (yards)"),17,soft),value(40,600,300,130,one(q("movement","sum","yards")),24,ink),
            text(360,520,320,80,t("Reisekosten","Travel costs"),17,soft),value(360,600,320,130,one(q("money","sum","expense",{{"cause","eq","taxi"}})),24,ink),
            {type="chart",x=40,y=760,w=640,h=200,query=grouped(q("movement","sum","yards"),"day","key",14),color="#1f7aa8",width=2},
            text(760,240,200,90,t("Flüge","Flights"),17,soft,"CENTER"),
            value(760,340,200,200,one(q("money",nil,nil,{{"cause","eq","taxi"},{"expense","gt",0}})),34,"#1f7aa8","CENTER"),
            text(760,600,200,90,t("Spielzeit","Play time"),17,soft,"CENTER"),
            value(740,700,240,130,one({source="activity"}),18,ink,"CENTER"),
        }
        for i=0,9 do items[#items+1]=line(720,190+i*80,720,230+i*80,"#9dbccd",2) end
        return {background={shape="round",color="#eef6fa",border="#1f7aa8",borderWidth=2,radius=16},items=items}
    end},
    -- a display case with six coloured compartments
    {id="show-collector",de="Schaukasten",en="Display case",canvas=function(t)
        local items={}
        local cells={
            {t("Gegenstände","Items"),q("loot","distinct","item"),"#3d2f66","#c9b4ff"},
            {t("Gegnerarten","Enemy types"),q("kills","distinct","name"),"#5c2b2b","#ffb3a8"},
            {t("Gebiete","Zones"),q("zones","distinct","zone"),"#1f4d4a","#9af0e2"},
            {t("Erfolge","Achievements"),q("achievements"),"#5a4716","#ffdf85"},
            {t("Sammlung","Collection"),q("collection"),"#22456b","#a9d5ff"},
            {t("Hergestellt","Crafted"),q("crafts","sum","count"),"#2f5426","#b9f2a3"},
        }
        for i,c in ipairs(cells) do
            local x,y=35+((i-1)%3)*315,60+math.floor((i-1)/3)*455
            items[#items+1]=box("round",x,y,300,425,c[3],c[4],1,10)
            items[#items+1]=value(x+10,y+70,280,190,one(c[2]),30,c[4],"CENTER")
            items[#items+1]=text(x+10,y+300,280,90,c[1],12,"#ffffff","CENTER")
        end
        return {background={shape="round",color="#17131f",border="#6d5a3a",borderWidth=6,radius=8},items=items}
    end},
    -- a scoreboard
    {id="show-pvp",de="Kampftafel",en="Scoreboard",canvas=function(t)
        local light,soft,red,blue="#ffffff","#a9b0bd","#ff5d5d","#5da8ff"
        return {background={shape="rect",color="#0c0e13",border="#2c3240",borderWidth=3},items={
            box("rect",0,0,490,30,red),box("rect",510,0,490,30,blue),
            text(40,80,400,90,t("Duelle gewonnen","Duels won"),17,soft,"CENTER"),
            value(40,180,400,260,one(q("duels",nil,nil,{{"result","eq","won"}})),44,red,"CENTER"),
            text(450,230,100,160,":",34,light,"CENTER"),
            text(560,80,400,90,t("Duelle verloren","Duels lost"),17,soft,"CENTER"),
            value(560,180,400,260,one(q("duels",nil,nil,{{"result","in",{"lost","fled"}}})),44,blue,"CENTER"),
            line(60,500,940,500,"#2c3240",2),
            text(40,550,290,90,t("Schlachtfelder","Battlegrounds"),17,soft,"CENTER"),value(40,650,290,200,one(q("pvp_match")),34,light,"CENTER"),
            text(355,550,290,90,t("Ehre","Honor"),17,soft,"CENTER"),value(355,650,290,200,one(q("pvp_match","sum","honor")),34,"#ffd66b","CENTER"),
            text(670,550,290,90,t("Spieler gesehen","Players seen"),17,soft,"CENTER"),value(670,650,290,200,one(q("players","distinct","guid")),34,light,"CENTER"),
        }}
    end},
}
for _,lead in ipairs(W.LEADS) do
    local byLang={}
    for _,lang in ipairs({"de","en"}) do
        byLang[lang]={omniview=S.FORMAT2,id=lead.id,title=lead[lang],view="canvas",builtin=true,
            titles={de=lead.de,en=lead.en},canvas=lead.canvas(function(de,en) return lang=="en" and en or de end)}
    end
    S.addLocalized(byLang)
end

-- Further ready-made parts with words of their own: a notepad and the way of the gold as a flow.
W.EXTRAS={
    {id="show-notes",de="Notizblock",en="Notepad",view="canvas",canvas=function(t)
        local ink="#2a2a33"
        local items={box("rect",0,0,1000,110,"#c9463d"),text(50,18,900,80,t("Notizen","Notes"),18,"#ffffff"),line(120,110,120,1000,"#e8a09a",2)}
        for i=1,7 do items[#items+1]=line(0,110+i*118,1000,110+i*118,"#c9d6e6",1) end
        items[#items+1]={type="checklist",x=150,y=125,w=820,h=460,symbols="check",color=ink,rows={
            {text=t("Doppelklick: Text ändern","Double-click: change the text")},{text=t("Rechtsklick: Zeile dazu","Right click: add a line")},{text="…"},{text="…"}}}
        items[#items+1]=text(150,610,820,330,t("Platz für eigene Gedanken","Room for your own thoughts"),14,"#6a6f80")
        -- heading and free text can be changed on a fixed display too
        items[2].editable,items[#items].editable=true,true
        return {background={shape="rect",color="#fffbe8",border="#d8cfa8",borderWidth=1},items=items}
    end},
    {id="show-flow",de="Woher das Gold kommt, wohin es geht",en="Where the gold comes from and goes",view="sankey",flows=function(t)
        local purse={label=t("Geldbeutel","Purse")}
        return {{stage=1,from="cause",to=purse,query=q("money","sum","income",{{"income","gt",0}})},
            {stage=2,from=purse,to="cause",query=q("money","sum","expense",{{"expense","gt",0}})}}
    end},
}
for _,extra in ipairs(W.EXTRAS) do
    local byLang={}
    for _,lang in ipairs({"de","en"}) do
        local function pick(de,en) return lang=="en" and en or de end
        byLang[lang]={omniview=S.FORMAT2,id=extra.id,title=extra[lang],view=extra.view,builtin=true,
            titles={de=extra.de,en=extra.en},canvas=extra.canvas and extra.canvas(pick),flows=extra.flows and extra.flows(pick)}
    end
    S.addLocalized(byLang)
end

-- Prepared workspaces: {library id, x, y, w, h, look?} on the 24 column grid. Owner 16.12.2026: they show the
-- range of tools: the live row is followed by longer histories and larger displays.
local function look(shape,background,accent,area) return {shape=shape,area=area,paint=(background or accent) and {background=background,border=accent,accent=accent} or nil} end
local AREA={area=true}
local function starter(id,de,en,range,colors,live,items)
    for _,place in ipairs(items) do place[3]=place[3]+7 end
    for i,ref in ipairs(live) do
        local shape=({"rect","octagon","round","shield"})[i]
        local style=look(shape,colors[1],colors[2])
        style.range="session"
        items[#items+1]={ref,(i-1)*6,0,6,7,style}
    end
    return {id=id,de=de,en=en,range=range,items=items}
end
S.STARTERS={
    starter("farmer","Farmer","Farmer","week",{"#3a2c10","#e0b64a"},{"active-time","loot-pieces","distance","kills"},{
        {"show-farmer",0,0,9,20},{"pre-loot-type",9,0,8,10},{"pre-gold-hour",17,0,7,8,look("round","#3a2c10","#e0b64a")},
        {"pre-loot-heat",9,10,8,10},{"pre-top-mobs",17,8,7,12},{"pre-map-loot",0,20,13,14,AREA},{"pre-gather-node",13,20,11,8},
        {"active-time",13,28,6,6,look("octagon","#15303a","#5ec4d6")},{"kills",19,28,5,6,look("hexagon","#3a1518","#e2686d")}}),
    starter("trader","Händler","Trader","week",{"#102b21","#7ddc93"},{"active-time","income","expense","net-gold"},{
        {"show-trader",0,0,9,20},{"show-flow",9,0,15,10},{"pre-income-pie",9,10,8,10},{"pre-gold-day",17,10,7,10},
        {"pre-wealth",0,20,7,8,look("octagon","#12301f","#c9a24a")},{"auction-net",7,20,6,8,look("round","#10231a","#7ddc93")},
        {"vendor-gold",13,20,5,8},{"crafted-sales",18,20,6,8,look("hexagon","#1e2440","#8fa8ff")},{"pre-bag-items",0,28,14,10},{"show-notes",14,28,10,10}}),
    starter("pve","PvE und Leveln","PvE and levelling","week",{"#4a1620","#ffd66b"},{"active-time","xp","kills","quests-done"},{
        {"show-pve",0,0,14,10},{"pre-top-mobs",14,0,10,10},{"pre-damage-time",0,10,14,9},{"pre-damage-ability",14,10,10,9},
        {"pre-map-kills",0,19,12,14,AREA},{"pre-xp-day",12,19,12,7},{"kills-above",12,26,6,7,look("shield","#4a1620","#d6a545")},
        {"active-time",18,26,6,7,look("round","#15303a","#5ec4d6")}}),
    starter("traveller","Reisender","Traveller","week",{"#12324a","#8ed6ff"},{"active-time","distance","zone-changes","current-zone"},{
        {"show-traveller",0,0,14,12},{"current-zone",14,0,10,4},{"jumps",14,4,5,8,look("round","#12324a","#5db8e8")},
        {"glide-time",19,4,5,8,look("octagon","#1d3b33","#79d8b4")},{"pre-map-routes",0,12,12,14},{"pre-map-speed",12,12,12,14,AREA},
        {"zone-changes",0,26,8,10},{"pre-loot-heat",8,26,8,10},{"show-notes",16,26,8,10}}),
    starter("collector","Sammler","Collector","week",{"#332253","#d3b9ff"},{"active-time","loot-pieces","achievements","collection-unlocks"},{
        {"show-collector",0,0,13,14},{"pre-loot-type",13,0,11,10},{"fishing-catches",13,10,5,7,look("round","#22456b","#a9d5ff")},
        {"achievement-points",18,10,6,7,look("shield","#5a4716","#ffdf85")},{"pre-look-latest",0,14,8,14},{"pre-gather-map",8,17,16,11,AREA},
        {"pre-gather-node",0,28,13,10},{"show-notes",13,28,11,10}}),
    starter("pvp","Spieler gegen Spieler","Player versus player","week",{"#2d1f24","#ff8482"},{"active-time","players-distinct","honor-kills","deaths"},{
        {"show-pvp",0,0,13,12},{"pre-look-target",13,0,11,12},{"pre-map-encounters",0,12,14,14,AREA},{"pvp-match-honor",14,12,10,6},
        {"honor-kills",14,18,5,8,look("shield","#3a1518","#ff5d5d")},{"deaths",19,18,5,8,look("hexagon","#1a1d26","#a9b0bd")},
        {"pre-death-killer",0,26,13,9},{"pre-damage-time",13,26,11,9}}),
}
