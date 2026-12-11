local _,ns=...
-- P5.35 (L6) Battleground result and final scoreboard, read once when the client reports a winner.
-- Only what the client already shows on its own scoreboard; the score is never requested from the
-- server by Dossier (no RequestBattlefieldScoreData). Names of other players stay local (PRIVACY.md).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local B={LIMIT=80}
ns.BattlegroundJournal=B

assert(J:RegisterType("pvp.match@1","dossier.pvp",{"instance:text?","map:int?","winner:int?","seconds:int?",
    "own:int?","names:texts","factions:ints","classes:texts","killingBlows:ints","honorableKills:ints","deaths:ints",
    "honor:ints","damage:ints","healing:ints"}))
local function emit(f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit("pvp.match@1",f,int(read(time))) end
end
local done
local function n(v) return int(v) or 0 end
function B.score()
    if type(GetBattlefieldWinner)~="function" or type(GetBattlefieldScore)~="function" then return end
    local winner=int(read(GetBattlefieldWinner))
    if winner==nil then return end
    local name,_,_,_,_,_,_,map=read(GetInstanceInfo)
    local key=tostring(text(name)).."|"..tostring(int(map)).."|"..winner
    if done==key then return end
    local me=text((read(UnitName,"player")))
    local f={instance=text(name),map=int(map),winner=winner,names={},factions={},classes={},killingBlows={},
        honorableKills={},deaths={},honor={},damage={},healing={}}
    local run=int(read(GetBattlefieldInstanceRunTime))
    f.seconds=run and math.floor(run/1000) or nil
    for i=1,math.min(n(read(GetNumBattlefieldScores)),B.LIMIT) do
        local who,kb,hk,deaths,honor,faction,_,_,_,class,damage,healing=read(GetBattlefieldScore,i)
        who=text(who)
        if who then
            local k=#f.names+1
            f.names[k]=who; f.factions[k]=n(faction); f.classes[k]=text(class) or ""; f.killingBlows[k]=n(kb)
            f.honorableKills[k]=n(hk); f.deaths[k]=n(deaths); f.honor[k]=n(honor); f.damage[k]=n(damage); f.healing[k]=n(healing)
            if who==me or (me and who:match("^([^%-]+)")==me) then f.own=k end
        end
    end
    if #f.names>0 and emit(f) then done=key end
end
E.on("UPDATE_BATTLEFIELD_SCORE",B.score)
E.on("PLAYER_ENTERING_WORLD",function() done=nil end)
