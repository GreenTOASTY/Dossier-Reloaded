local _,ns=...
-- R4-49 (owner 13.12.2026: "OmniView soll alles erfassen, was es zu erfassen gibt für Add-ons. Alles."):
-- the gaps G01-G14 of ERFASSUNGSPRUEFUNG.md. Chat of all visible channels, shapeshift form, offers of
-- other players (group, trade, guild, resurrection, summon), new mail, minimap tracking, temporary weapon
-- enchants, guild message of the day and guild event log, auto attack and auto repeat, screenshots,
-- cinematics and movies, read book and letter texts, hardcore death notices, loot rules, newly learned
-- spells, loss of control. Plus client.capabilities: which documented events and C_ namespaces this
-- client really has, once per client build. Read-only, no game action; Battle.net data stays out.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local X={}
ns.ExtendedJournal=X

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.extended",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
X.emit=emit

-- G01 chat ------------------------------------------------------------------------------------------
define("chat.message",{"channel:text","message:text?","sender:text?","guid:text?","target:text?","language:text?",
    "channelName:text?","channelNumber:int?","flags:text?","line:int?"})
-- event -> channel id; WHISPER_INFORM is the own whisper, its "sender" is the recipient
X.CHAT={CHAT_MSG_SAY="say",CHAT_MSG_YELL="yell",CHAT_MSG_EMOTE="emote",CHAT_MSG_TEXT_EMOTE="text_emote",
    CHAT_MSG_PARTY="party",CHAT_MSG_PARTY_LEADER="party_leader",CHAT_MSG_RAID="raid",CHAT_MSG_RAID_LEADER="raid_leader",
    CHAT_MSG_RAID_WARNING="raid_warning",CHAT_MSG_GUILD="guild",CHAT_MSG_OFFICER="officer",
    CHAT_MSG_WHISPER="whisper",CHAT_MSG_WHISPER_INFORM="whisper_out",CHAT_MSG_CHANNEL="channel",
    CHAT_MSG_INSTANCE_CHAT="instance",CHAT_MSG_INSTANCE_CHAT_LEADER="instance_leader",
    CHAT_MSG_BATTLEGROUND="battleground",CHAT_MSG_BATTLEGROUND_LEADER="battleground_leader",
    CHAT_MSG_AFK="afk",CHAT_MSG_DND="dnd",CHAT_MSG_IGNORED="ignored",CHAT_MSG_CHANNEL_NOTICE="channel_notice",
    CHAT_MSG_SYSTEM_GUILD="guild_system"}
function X.chat(event,message,sender,language,channelName,target,flags,_,channelNumber,_,_,line,guid)
    local channel=X.CHAT[event]
    if not channel then return end
    -- R4-55: the player chooses which chat groups and channels are recorded
    local R=ns.Recording
    if R and R.chatWanted and not R.chatWanted(channel,channelName) then return end
    local f={channel=channel,message=text(message),language=text(language),channelName=text(channelName),
        flags=text(flags),channelNumber=int(channelNumber),line=int(line),guid=text(guid)}
    if channel=="whisper_out" then f.target=text(sender) else f.sender=text(sender); f.target=text(target) end
    if channel=="channel_notice" then f.message=text(message) end
    emit("chat.message",f)
end
for event in pairs(X.CHAT) do
    E.on(event,function(...) X.chat(event,...) end)
end

-- G02 shapeshift form / stance -------------------------------------------------------------------------
define("player.form",{"form:int","spell:int?","name:text?","forms:int?"})
local lastForm
function X.form()
    local form=int(read(GetShapeshiftForm)) or 0
    if form==lastForm then return end
    lastForm=form
    local f={form=form,forms=int(read(GetNumShapeshiftForms))}
    if form>0 then
        local _,_,_,spell=read(GetShapeshiftFormInfo,form)
        f.spell=int(spell)
        if f.spell and type(GetSpellInfo)=="function" then f.name=text(read(GetSpellInfo,f.spell)) end
    end
    emit("player.form",f)
end
E.on("UPDATE_SHAPESHIFT_FORM",X.form)
E.on("UPDATE_SHAPESHIFT_FORMS",X.form)

-- G03 offers of other players to me ------------------------------------------------------------------
define("social.request",{"kind:text","name:text?","detail:text?","area:text?"})
E.on("PARTY_INVITE_REQUEST",function(name) emit("social.request",{kind="party",name=text(name)}) end)
E.on("TRADE_REQUEST",function(name) emit("social.request",{kind="trade",name=text(name)}) end)
E.on("GUILD_INVITE_REQUEST",function(name,guild) emit("social.request",{kind="guild",name=text(name),detail=text(guild)}) end)
E.on("RESURRECT_REQUEST",function(name) emit("social.request",{kind="resurrect",name=text(name)}) end)
E.on("CONFIRM_SUMMON",function()
    local S=C_SummonInfo
    local name=S and S.GetSummonConfirmSummoner and text(read(S.GetSummonConfirmSummoner)) or text(read(GetSummonConfirmSummoner))
    local area=S and S.GetSummonConfirmAreaName and text(read(S.GetSummonConfirmAreaName)) or text(read(GetSummonConfirmAreaName))
    emit("social.request",{kind="summon",name=name,area=area})
end)

-- G04 new mail -----------------------------------------------------------------------------------------
define("mail.pending",{"new:bool","senders:texts"})
local mailKey
function X.mail()
    local new=read(HasNewMail)==true or read(HasNewMail)==1
    local senders={}
    for i=1,3 do
        local s=text((select(i,read(GetLatestThreeSenders))))
        if s then senders[#senders+1]=s end
    end
    local key=tostring(new)..table.concat(senders,",")
    if key==mailKey then return end
    mailKey=key
    emit("mail.pending",{new=new and true or false,senders=senders})
end
E.on("UPDATE_PENDING_MAIL",X.mail)

-- G05 minimap tracking ---------------------------------------------------------------------------------
define("minimap.tracking",{"names:texts","icons:texts"})
local trackKey
function X.tracking()
    local names,icons={},{}
    local M=C_Minimap
    if M and type(M.GetNumTrackingTypes)=="function" and type(M.GetTrackingInfo)=="function" then
        for i=1,math.min(int(read(M.GetNumTrackingTypes)) or 0,60) do
            local info=read(M.GetTrackingInfo,i)
            if type(info)=="table" then
                if info.active then names[#names+1]=text(info.name) or ""; icons[#icons+1]=tostring(info.texture or "") end
            else
                local name,texture,active=read(M.GetTrackingInfo,i)
                if active then names[#names+1]=text(name) or ""; icons[#icons+1]=tostring(texture or "") end
            end
        end
    elseif type(GetTrackingTexture)=="function" then
        local t=read(GetTrackingTexture)
        if t then icons[1]=tostring(t); names[1]="" end
    end
    local key=table.concat(names,",")..";"..table.concat(icons,",")
    if key==trackKey then return end
    trackKey=key
    emit("minimap.tracking",{names=names,icons=icons})
end
E.on("MINIMAP_UPDATE_TRACKING",X.tracking)

-- G06 temporary weapon enchants (poisons, oils, sharpening stones) -----------------------------------------
define("item.weaponenchant",{"main:bool","mainMs:int?","mainCharges:int?","mainId:int?",
    "off:bool","offMs:int?","offCharges:int?","offId:int?"})
local enchantKey
function X.weaponEnchant(unit)
    if unit~=nil and unit~="player" then return end
    if type(GetWeaponEnchantInfo)~="function" then return end
    local hm,mm,mc,mid,ho,om,oc,oid=read(GetWeaponEnchantInfo)
    local f={main=hm==true or hm==1,mainCharges=int(mc),mainId=int(mid),off=ho==true or ho==1,offCharges=int(oc),offId=int(oid)}
    -- the key ignores the running time so only a change of the enchant itself is a new row
    local key=tostring(f.main)..tostring(f.mainId)..tostring(f.mainCharges)..tostring(f.off)..tostring(f.offId)..tostring(f.offCharges)
    if key==enchantKey then return end
    enchantKey=key
    f.mainMs,f.offMs=int(mm),int(om)
    emit("item.weaponenchant",f)
end
E.on("UNIT_INVENTORY_CHANGED",X.weaponEnchant)

-- G07 guild message of the day and guild event log ---------------------------------------------------------
define("guild.motd",{"message:text?"})
define("guild.event",{"kind:text","player:text?","target:text?","rank:text?","years:int?","months:int?","days:int?","hours:int?"})
local motd
function X.motd(message)
    message=text(message) or text(read(GetGuildRosterMOTD))
    if message==motd or not message then return end
    motd=message
    emit("guild.motd",{message=message})
end
E.on("GUILD_MOTD",X.motd)
local seenEvents,asked={},false
function X.guildLog()
    local n=int(read(GetNumGuildEvents)) or 0
    for i=1,math.min(n,100) do
        local kind,p1,p2,rank,y,m,d,h=read(GetGuildEventInfo,i)
        kind=text(kind)
        if kind then
            -- the client gives the age, not the date: the same entry ages by an hour now and then, so the
            -- key leaves the age out and one entry is only recorded once per session
            local key=kind.."|"..tostring(p1).."|"..tostring(p2).."|"..tostring(rank)
            if not seenEvents[key] then
                seenEvents[key]=true
                emit("guild.event",{kind=kind,player=text(p1),target=text(p2),rank=text(rank),
                    years=int(y),months=int(m),days=int(d),hours=int(h)})
            end
        end
    end
end
E.on("GUILD_EVENT_LOG_UPDATE",X.guildLog)
E.on("GUILD_ROSTER_UPDATE",function()
    if not asked and read(IsInGuild) and type(QueryGuildEventLog)=="function" then
        asked=true; read(QueryGuildEventLog)
    end
    X.motd()
end)

-- G08 auto attack and auto repeat (wand, bow) ---------------------------------------------------------------
define("player.attack",{"state:text"})
E.on("PLAYER_ENTER_COMBAT",function() emit("player.attack",{state="melee-start"}) end)
E.on("PLAYER_LEAVE_COMBAT",function() emit("player.attack",{state="melee-stop"}) end)
E.on("START_AUTOREPEAT_SPELL",function() emit("player.attack",{state="repeat-start"}) end)
E.on("STOP_AUTOREPEAT_SPELL",function() emit("player.attack",{state="repeat-stop"}) end)

-- G09 screenshots, cinematics, movies -------------------------------------------------------------------------
define("client.moment",{"kind:text","id:int?"})
E.on("SCREENSHOT_SUCCEEDED",function() emit("client.moment",{kind="screenshot"}) end)
E.on("CINEMATIC_START",function() emit("client.moment",{kind="cinematic-start"}) end)
E.on("CINEMATIC_STOP",function() emit("client.moment",{kind="cinematic-stop"}) end)
E.on("PLAY_MOVIE",function(id) emit("client.moment",{kind="movie",id=int(id)}) end)

-- G10 read texts of books, letters and plaques (game content) ---------------------------------------------------
define("world.itemtext",{"title:text?","page:int?","text:text?","material:text?","creator:text?"})
local pageKey
function X.itemText()
    local f={title=text(read(ItemTextGetItem)),page=int(read(ItemTextGetPage)),text=text(read(ItemTextGetText)),
        material=text(read(ItemTextGetMaterial)),creator=text(read(ItemTextGetCreator))}
    local key=tostring(f.title).."|"..tostring(f.page).."|"..tostring(f.text)
    if key==pageKey then return end
    pageKey=key
    emit("world.itemtext",f)
end
E.on("ITEM_TEXT_READY",X.itemText)

-- G11 hardcore death notices ---------------------------------------------------------------------------------
define("hardcore.death",{"name:text?"})
E.on("HARDCORE_DEATHS",function(name) emit("hardcore.death",{name=text(name)}) end)

-- G12 loot rules of the group ---------------------------------------------------------------------------------
define("group.lootrules",{"method:text?","master:int?","threshold:int?"})
local lootKey
function X.lootRules()
    if type(GetLootMethod)~="function" then return end
    local method,party,raid=read(GetLootMethod)
    local f={method=text(method),master=int(raid) or int(party),threshold=int(read(GetLootThreshold))}
    local key=tostring(f.method)..tostring(f.master)..tostring(f.threshold)
    if key==lootKey then return end
    lootKey=key
    emit("group.lootrules",f)
end
E.on("PARTY_LOOT_METHOD_CHANGED",X.lootRules)

-- G13 newly learned spells -----------------------------------------------------------------------------------
-- R4-167 (19.12.2026): Forever has neither LEARNED_SPELL_IN_TAB nor GetSpellInfo; it reports a new spell with
-- LEARNED_SPELL_IN_SKILL_LINE(spellID, skillLineIndex, isGuildPerkSpell) and names it through C_Spell.GetSpellInfo.
-- Both ways are kept, so other clients still work. tab = spellbook tab or skill line index.
define("spell.learned",{"spell:int?","tab:int?","name:text?"})
local function learned(spell,tab,perk)
    local f={spell=int(spell),tab=int(tab)}
    if f.spell then
        local info=C_Spell and type(C_Spell.GetSpellInfo)=="function" and read(C_Spell.GetSpellInfo,f.spell)
        if type(info)=="table" then f.name=text(info.name) end
        if not f.name and type(GetSpellInfo)=="function" then f.name=text(read(GetSpellInfo,f.spell)) end
    end
    X.lastLearned=nil
    -- the event recorder leaves out what this row holds completely (not a guild perk flag, which it keeps)
    if emit("spell.learned",f) and f.spell and not perk then X.lastLearned=f.spell end
end
E.on("LEARNED_SPELL_IN_TAB",learned)
E.on("LEARNED_SPELL_IN_SKILL_LINE",learned)

-- G14 loss of control (stun, fear, ...) -----------------------------------------------------------------------
define("player.cc",{"kind:text?","spell:int?","name:text?","ms:int?","school:int?"})
E.on("LOSS_OF_CONTROL_ADDED",function(index)
    local L=C_LossOfControl
    if not (L and type(L.GetActiveLossOfControlData)=="function") then return end
    local d=read(L.GetActiveLossOfControlData,index or 1)
    if type(d)~="table" then return end
    emit("player.cc",{kind=text(d.locType),spell=int(d.spellID),name=text(d.displayText),
        ms=d.duration and int(math.floor(d.duration*1000)) or nil,school=int(d.lockoutSchool)})
end)

-- Capabilities of this client: documented events that exist here, and the C_ namespaces --------------------
-- a list holds at most 512 entries in the journal, so the event names come in parts of 500
define("client.capabilities",{"build:text","part:int","parts:int","events:texts","missing:int?","namespaces:texts?"})
function X.capabilities()
    local list=ns.ClientEvents
    if type(list)~="table" or type(CreateFrame)~="function" then return end
    local build=table.concat({tostring((read(GetBuildInfo))),tostring(select(2,read(GetBuildInfo))),tostring(select(4,read(GetBuildInfo)))},"/")
    local key=build.."#3" -- #3: list from the forever docs (14.12.2026), written once again for every client
    local store=type(OmniViewDB)=="table" and OmniViewDB or nil
    if store and store.capabilitiesBuild==key then return end
    -- Ask the client, never register: registering an event reserved for the Blizzard UI raises the
    -- "OmniView wurde geblockt" dialog (0.2.16-0.2.27, 14.12.2026). Without C_EventUtils no event list.
    local valid=C_EventUtils and C_EventUtils.IsEventValid
    local callback=C_EventUtils and C_EventUtils.IsCallbackEvent
    local have,missing={},nil
    if type(valid)=="function" then
        missing=0
        for _,event in ipairs(list) do
            local ok,res=pcall(valid,event)
            local ok2,cb=true,false
            if type(callback)=="function" then ok2,cb=pcall(callback,event) end
            if ok and res==true and not (ok2 and cb==true) then have[#have+1]=event else missing=missing+1 end
        end
    end
    local spaces={}
    for k,v in pairs(_G) do
        if type(k)=="string" and k:sub(1,2)=="C_" and type(v)=="table" then spaces[#spaces+1]=k end
    end
    table.sort(spaces)
    local parts=math.max(1,math.ceil(#have/500))
    local done=true
    for part=1,parts do
        local chunk={}
        for i=(part-1)*500+1,math.min(#have,part*500) do chunk[#chunk+1]=have[i] end
        local first=part==1
        done=emit("client.capabilities",{build=build,part=part,parts=parts,events=chunk,
            missing=first and missing or nil,namespaces=first and spaces or nil}) and done
    end
    if done and store then store.capabilitiesBuild=key end
end
-- A large journal may finish opening after the initial world entry. In that case the
-- event subscribers were not yet active. Start once both the world and session exist.
local pending=false
local function initial()
    if not (J.active and J.inWorld) or J.loggingOut then return end
    if not pending then
        local function check()
            pending=false
            if J.active and J.inWorld and not J.loggingOut and
                (not ns.Recording or ns.Recording.enabled("client.capabilities@1")) then X.capabilities() end
        end
        if C_Timer and C_Timer.After then pending=true; C_Timer.After(20,check) else check() end
    end
    X.tracking(); X.form(); X.lootRules()
end
E.on("PLAYER_ENTERING_WORLD",initial)
E.on("OMNIVIEW_SESSION_STARTED",initial)

-- R4-79 (owner 14.12.2026, highest priority) · the last gaps of ERFASSUNGSPRUEFUNG.md ----------------------
-- G18 combo points on the current target (on change only)
define("player.combo",{"points:int","target:text?"})
local lastCombo
function X.combo()
    local points=int(read(GetComboPoints,"player","target"))
    if points==nil and UnitPower and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        points=int(read(UnitPower,"player",Enum.PowerType.ComboPoints))
    end
    if points==nil then return end
    local target=text(read(UnitGUID,"target"))
    local key=points..":"..tostring(target)
    if key==lastCombo then return end
    lastCombo=key
    emit("player.combo",{points=points,target=target})
end
E.on("UNIT_POWER_UPDATE",function(unit,power) if text(unit)=="player" and (power==nil or power=="COMBO_POINTS") then X.combo() end end)
E.on("PLAYER_TARGET_CHANGED",function() X.combo() end)

-- G19 talents and honor of an inspected player (after the client delivered the inspection)
define("inspect.talents",{"guid:text","keys:texts?","ranks:ints?","config:int?","nodes:ints?","entries:ints?","spells:ints?"})
define("inspect.honor",{"guid:text","values:ints"})
-- R4-148 l: another add-on inspected the same player every 10 to 20 seconds; each time the same talents were
-- written again and the honor data requested from the server again. Now only changes are written, and the
-- honor request goes out once per player every HONOR_EVERY seconds and never after the server's "too fast".
X.HONOR_EVERY=600
local talentKey,honorAt={},{}
function X.inspectTalents(guid)
    guid=text(guid)
    if not guid then return end
    local f={guid=guid}
    -- classic talent tabs with the inspect flag
    if type(GetTalentInfo)=="function" then
        local keys,ranks={},{}
        for tab=1,8 do
            if read(GetTalentTabInfo,tab,true)==nil then break end
            for i=1,64 do
                local name,_,tier,column,rank=read(GetTalentInfo,tab,i,true)
                if name==nil then break end
                rank=int(rank)
                if rank and rank>0 and #keys<512 then keys[#keys+1]=tab..":"..i..":"..(int(tier) or 0)..":"..(int(column) or 0); ranks[#ranks+1]=rank end
            end
        end
        if #keys>0 then f.keys,f.ranks=keys,ranks end
    end
    -- trait system: the client keeps the inspected player's tree under a fixed config id
    local T=C_Traits
    local id=Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
    if id and T and T.GetConfigInfo and T.GetTreeNodes and T.GetNodeInfo then
        local info=E.table(read(T.GetConfigInfo,id))
        local nodes,entries,ranks,spells={},{},{},{}
        for _,tree in ipairs(info and E.table(info.treeIDs) or {}) do
            for _,node in ipairs(E.table(read(T.GetTreeNodes,tree)) or {}) do
                local n=E.table(read(T.GetNodeInfo,id,node))
                local rank=n and int(n.activeRank)
                local active=n and E.table(n.activeEntry)
                if rank and rank>0 and active and #nodes<512 then
                    local entry=int(active.entryID)
                    local e=entry and T.GetEntryInfo and E.table(read(T.GetEntryInfo,id,entry))
                    local d=e and T.GetDefinitionInfo and E.table(read(T.GetDefinitionInfo,e.definitionID))
                    nodes[#nodes+1]=int(node) or 0; entries[#entries+1]=entry or 0; ranks[#ranks+1]=rank
                    spells[#spells+1]=d and int(d.spellID) or 0
                end
            end
        end
        if #nodes>0 then f.config,f.nodes,f.entries,f.spells=id,nodes,entries,spells; f.ranks=f.ranks or ranks end
    end
    if f.keys or f.nodes then
        local key=table.concat(f.keys or {},",").."|"..table.concat(f.nodes or {},",").."|"..table.concat(f.ranks or {},",")
        if talentKey[guid]~=key then talentKey[guid]=key; emit("inspect.talents",f) end
    end
    -- honor of the inspected player arrives separately (open client request, no game action)
    local O=ns.ArchiveJournal and ns.ArchiveJournal.ownInspect
    local t=type(GetTime)=="function" and GetTime() or 0
    local quiet=O and O.throttledUntil and t<O.throttledUntil
    if type(RequestInspectHonorData)=="function" and not quiet and t-(honorAt[guid] or -1e9)>=X.HONOR_EVERY then
        honorAt[guid]=t
        X.honorFor=guid; read(RequestInspectHonorData)
    end
end
E.on("INSPECT_READY",function(guid) X.inspectTalents(guid) end)
E.on("INSPECT_HONOR_UPDATE",function()
    local guid=X.honorFor
    if not guid or type(GetInspectHonorData)~="function" then return end
    local values={}
    local res={read(GetInspectHonorData)}
    for i=1,math.min(#res,32) do values[i]=int(res[i]) or 0 end
    if #values>0 then emit("inspect.honor",{guid=guid,values=values}) end
end)

-- G20 interface settings (console variables): all values once per session and every change. Names that
-- could hold account or login data are left out.
define("client.settings",{"part:int","parts:int","names:texts","values:texts"})
define("client.setting",{"name:text","value:text?"})
local SENSITIVE={"account","password","login","portal","realm","server","bnet","battlenet","email","token","secret",
    "lastcharacter","guid","name$","ip","proxy","url","launcher"}
local function sensitive(name)
    local low=tostring(name):lower()
    for _,p in ipairs(SENSITIVE) do if low:find(p) then return true end end
    return false
end
X.sensitiveSetting=sensitive
X.SETTINGS_PART=50
function X.settings()
    local all=read(ConsoleGetAllCommands) or (C_Console and read(C_Console.GetAllCommands))
    if type(all)~="table" or type(GetCVar)~="function" then return end
    local names,values={},{}
    for _,c in ipairs(all) do
        local name=type(c)=="table" and text(c.command)
        if name and (c.commandType==0 or c.commandType==nil) and not sensitive(name) then
            local v=read(GetCVar,name)
            if v~=nil then names[#names+1]=name; values[#values+1]=tostring(v) end
        end
    end
    -- only when something differs from the last full list of this account (changes in between: client.setting)
    local h=5381
    for i=1,#names do
        local item=names[i].."="..values[i]
        for k=1,#item do h=(h*33+item:byte(k))%4294967296 end
    end
    local store=type(OmniViewDB)=="table" and OmniViewDB or nil
    if store and store.settingsHash==h then return end
    -- step 32.4: small parts, so one changed value repeats 50 names and not 500 (unchanged parts become one number each)
    local parts=math.ceil(#names/X.SETTINGS_PART)
    local done=true
    for part=1,parts do
        local n,v={},{}
        for i=(part-1)*X.SETTINGS_PART+1,math.min(#names,part*X.SETTINGS_PART) do n[#n+1]=names[i]; v[#v+1]=values[i] end
        done=emit("client.settings",{part=part,parts=parts,names=n,values=v}) and done
    end
    if done and store and parts>0 then store.settingsHash=h end
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    if J.inWorld and (not ns.Recording or ns.Recording.enabled("client.settings@1")) then X.settings() end
end)
E.on("CVAR_UPDATE",function(name,value)
    name=text(name)
    if name and not sensitive(name) then emit("client.setting",{name=name,value=text(value)}) end
end)
