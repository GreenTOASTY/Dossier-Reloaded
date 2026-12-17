# OmniView Component Specification
I play World of Warcraft and use the add-on OmniView, which displays my game data. Build me a display element for it as JSON. The format is below, my wish at the very end.
## How to answer
1. Find out what the player wants to learn: source, measure, period, comparison. Say what must be recorded, what is only estimated and what OmniView cannot answer.
2. Keep a view the player names if it fits. For an open wish recommend one and say in plain words what it shows; offer at most two alternatives with the difference. Ask only if the choice or an unclear measure changes the result a lot.
3. For a new or designed element first show a short draft (text sketch, or a mock-up if your chat can draw one) built ONLY from pieces, shapes, colours and functions described here, so it looks and works exactly as OmniView will show it. Promise nothing OmniView cannot do. The player can answer e.g. "button lower". A request for JSON only skips the draft.
4. Then return exactly ONE valid JSON object (component, package or workspace) alone in a code block. No comments, placeholders or null. Only documented keys, sources and fields; if something is impossible, say so and offer the closest possible alternative.
5. If a detail is unclear, read the add-on source: https://github.com/GreenTOASTY/OmniView (OmniView/Workspace/Spec.lua checks every import).
Paste in the game: Workspace, side panel "Component library", "Import".
## Views
- metric · one value, such as net gold per hour.
- list · the most important groups in a compact list.
- bar · compare amounts or counts across categories.
- line · follow one measure across ordered time buckets.
- table · read exact values by category; for several computed columns, see free surface.
- timeline · inspect individual hits or transactions in time order.
- map · marked locations, routes, overlaid layers or a custom cut.
- heatmap · map cells are coloured by the total or count per location. Useful for gold or loot hotspots.
- histogram · how often values fall into size bands, such as small or large coin drops.
- scatter · one dot per record, with two numbers on the axes. It reveals patterns and outliers.
- boxplot · typical middle, middle half and spread of a series, such as daily earnings.
- sankey · flows between stages. Wider bands show larger amounts, such as gold flowing from sources to spending categories.
- network · which people or categories connect to each other, such as repeated encounters.
- pie · shares of the same total across a few categories.
- canvas · combine values, charts, tables, text and controls on one designed card.
- timer · start, pause and stop farm runs; query their recorded spans.
- model · inspect a character's available or recorded appearance.
## Component
{"omniview":"component/1","id":"<a-z0-9-_, max 40>","title":"<max 40, no pipe character>","view":"metric/list/bar/line/table/timeline/map/pie","formula":FORMULA (metric only),"defs":{"name":FORMULA} (metric only),"query":QUERY with group (list/bar/line/table/pie),"unit":UNIT,"labels":"cause" (money by cause),"range":RANGE (fixed period, else the workspace period),"caption":"<max 200>","description":"<max 200>","style":STYLE} - all but omniview, id, title, view optional.
pie = ring of the 6 largest groups plus "other". line = values over time (group minute/hour/day, sort key). table = key, value, count, share. timeline = single events on a time axis; group optional, names each event; limit = page size 1..500 (default 60); wheel pages, Ctrl+wheel zooms.
map = places of kills (query source kills; optional where, range) or, in component/2, a static route (route.version=1, ordered segments with map and integer points [x,y] 0..100000; geometry only).
Instead (component/2, omit query and route): "liveMap":{"path":true,"combat":true,"gold":true} (at least one true) = current character and area, "range":{"last":"session"} for this session; or "mapLayers":[LAYER,...] (1..6, drawn in order, all maps with data, legend with on/off).
LAYER = {"kind":"path/points/cells","label":"<max 40>","color":"#rrggbb","alpha":0.1..1,"hidden":true (starts off),"range":RANGE (else the component's)}. path = own trail of the selected characters; "size":1..24; "value":"speed" (percent of run speed) / "combat" / {"source":SOURCE,"field":NUMERIC,"mode":"last" (value known then, at most "within" s old, default 300) / "rate" (per hour over "within" s, default 120),"where":[...]} colours it blue (low) to red (high); gold production {"source":"money","field":"amount","mode":"rate"}. points = a marker per record: "query" with only source, where, range, measure on a source with map, x, y; "display":"each"/"cluster" (default; splits when zooming), "size":4..24, "show":FIELD (tooltip). cells = same query summed in a grid, "cells":5..60 per side (default 20), "numbers":true. Farm routes of two days: two path layers with {"last":"today"} and {"last":"yesterday"} in different colours.
Positions are places of the own character (source players: "place of the encounter", never "position of the other player"). Combat mark = first position in each finished fight. Gold = confirmed money at loot windows, grouped by display proximity. Unknown positions and modelled gains are left out.
Map cut (component/2): "mapCut":{"map":UIMAPID} shows only that map, fixed; "box":[x1,y1,x2,y2] in map coordinates 0..100 (as /way shows them, x right, y down) only that rectangle, e.g. a city district; "outline":[x1,y1,...] 3..160 points in 0..1 any shape. Without frame and header only the cut is drawn; with liveMap trail, fights and gold of that map appear inside. UIMAPID = numeric uiMapID (Durotar 1411, Orgrimmar 1454, The Barrens 1413, Elwynn Forest 1429, Stormwind City 1453); if unsure, ask. Keep map and outline of an exported cut when the player wants something else shown on it.
Map marks (component/2): "layer":{"version":1,"map":UIMAPID,"pins":[{"x":10000,"y":25000,"shape":"diamond","color":"amber","label":"Start"}],"edges":[{"from":1,"to":2,"arrow":true}]}; integers 0..100000; shapes square/diamond/cross; colours amber/cyan/rose/white; pins counted from 1; max 60 pins, 100 edges; can lie over a kill query or a route.
## STYLE
Optional, colours "#rrggbb"; turn wishes like "thinner bars", "each bar its own colour", "values on the bars" into: {"accent" (bars, line, points, metric value),"colors":[1-12, bars and pie slices in turn],"border","borderWidth":1-8,"cornerRadius":0-24,"outline":[[0,0],[1000,200],[850,1000],[0,900]] (unfilled custom outline, 3-16 points in per mille, closes itself, no cornerRadius),"barWidth":2-48 (default 48),"barGap":0-20,"lineWidth":1-6 (default 2),"valueLabels":bool,"durationClock":bool (seconds as H:MM:SS),"text" (title),"background" (card)}. Other keys are rejected; fonts, gradients etc. are impossible: say so.
## component/2
Same as component/1 plus:
- "shape": rect, round, diamond, triangle, hexagon, octagon, pentagon, star, shield, none, free ("contour":[x1,y1,...] 3..160 points in 0..1, x right, y down). "turn":0..359 turns the element clockwise with its contents; frame, mouse area and grips follow the shape.
- "visible":CONDITION. "rules":[{"when":CONDITION,"style":{...}}] up to 8, later matches win; style keys background, border, text, accent, alpha 0..100, caption, icon (part icon ID), hide:true, "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}} (title, meta, value, caption, label1..8, value1..6; color, hide). Hidden HUD cards vanish, workspace cards stay editable.
- CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"seconds":10}, {"target":"Name"}, {"timer":true} or a timer ID, {"value":"self","between":[10,20]} (upper exclusive), {"value":{"game":"powerPct"},"op":"lt","to":25} or value=FORMULA; ops lt le gt ge eq ne; {"all":[...]}, {"any":[...]}, {"not":C}; depth 6, 16 children; raw units (copper).
- Events (just happened; true for "seconds" 1-600, without: rest of the session): target, player-kill, loot, boss-kill, level-up, quest-done, death. "over" only with loot (worth at least N copper). Pop-up: "visible":{"any":[{"state":"battleground"},{"event":"player-kill","seconds":10}]}. player-kill = own or pet kill outdoors, or a duel won. target = while a player is targeted, "seconds" count from losing them (e.g. a figure of the target that fades 10 s later).
- States: combat, resting, mounted, flying, swimming, stealth, dead, afk, group, raid, instance, city, world, battleground, arena, dungeon, raidinstance, pvp, target, enemy, auction, merchant, mail, bank, trade (city = capital, world = outdoors, dungeon etc. = inside one). Game values: healthPct, powerPct, level, money, freeBagSlots, targetHealthPct.
- "interaction":{"send":"mob"} on a single-field grouped chart or table publishes the clicked key (click again clears); receivers "interaction":{"listen":"mob","field":"npc"}; "toggle":"detail" adds a workspace switch. CONDITION {"variable":"detail"} or {"variable":"mob","equals":123}. Names: letter or _, then letters, digits, _ -, max 32; values last for the workspace session.
- "scope":"character"/"all" (default: workspace character filter).
- "parts": title, meta, value (metric), chart (list/bar/line/table/timeline/map), axis (bar/line/timeline), caption, menu; each RECT {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false}, per mille of the block from top left, x/y/w/h required, omitted parts keep the default layout. Text and icon rects: "color", "bg"; chart, axis: "bg"; text rects "fontSize" 6..96 (shrinks to fit; omit = auto).
- parts.labels: up to 8 RECTs with "text" (max 120 bytes) or "icon" (star, circle, diamond, triangle, moon, square, cross, skull, coin, quest, flag, info; no paths), "color". parts.values: up to 6 RECTs with "formula", "unit", "color" (period and character filter of the card). parts.arrows: up to 6 RECTs with "direction":"right/left/up/down", "color". Text rects, icons, arrows: "rot" 0..359 counterclockwise.
{"omniview":"component/2","id":"loot-overview","title":"Loot overview","view":"bar","query":{"source":"kills","group":"name"},"parts":{"chart":{"x":30,"y":220,"w":940,"h":500},"axis":{"x":30,"y":220,"w":940,"h":500},"values":[{"x":30,"y":750,"w":940,"h":200,"formula":{"query":{"source":"money","measure":{"agg":"sum","field":"income"}}}}]}}
- "view":"model" (3D figure in recorded gear): "model":{"who":"target/last-target/latest/self/last-kill/group/name","name":"PLAYER" (who name),"self":true (who group: own figure too)}, no query. latest = last inspected, last-kill = last player beaten in world PvP or a duel, group = up to five party figures side by side, following the party. The player can turn, zoom, pick another recorded player and older snapshots; source "looks" counts snapshots.
- "view":"timer" (stopwatch): "timer":{"category":"Farmen","auto":{"idle":300,"resume":"activity/combat","zone":true}} (optional; idle 60-7200 s, resume needs idle). Buttons start, pause, resume, stop a span; recording goes on. Source "intervals" holds the spans.
- scatter: "axes":{"x":"t","y":"amount"}, two numeric query fields (joined too); rows lacking one are no point.
- histogram: query.group {"field":"amount","bins":[0,100,200]} (or step), measure count; gives below 0, 0-100, above 100-200, above 200.
- heatmap: query on a source with map, x, y; count, or sum/avg/min/max/latest of a field; the map grid groups; range, filters, valuation in query; "cells":5..60 per side (default 20).
- boxplot: measure {"agg":"median","field":F} or "of" for a value per group (gold per farm run); box = quartiles and median, whiskers to the last value within 1.5 interquartile ranges.
- sankey: "flows": up to 6 {"stage":1/2,"from","to","query"}; ends are fields or fixed nodes {"label":"Wallet"}; a flow runs from its stage to the next column; one unit; count, sum or latest of nonnegative weights.
- network: graph of flows in stage 1, both directions of a pair merge; size (weight/degree/uniform), strength, color (weight/uniform), labels (auto/always/hover).
- map, x, y: map = game map, x, y 0..1. Loot, fishing and attributed loot gold carry the player position when the loot window opened, encounters the observer's; missing coordinates stay empty.
## Package
{"omniview":"package/1","name":"<max 40>","components":[COMPONENT,...]} (max 24), several components for the existing workspace.
## Workspace
Only for a new dashboard with fixed layout, pages or notes: "workspace/2" (import creates it). Name max 24; range session/today/week/all or {from,to} epoch; scope all/character; pages (1..8) with name, layout grid/canvas, items, notes; item ref = bundled component id or built-in; grid pos={x,y,w,h} in cells of 24 columns from top left. Notes or free placement: keep the geometry of the player's export. HUD placement is done in the game.
{"omniview":"workspace/2","name":"Farm overview","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"qa-farm-kills","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"qa-farm-kills","title":"Kills today","view":"metric","formula":{"query":{"source":"kills"}}}]}
## QUERY
{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16),"group":FIELD/day/hour/minute/weekday/session,"measure":{"agg":"count/sum/avg/min/max/distinct/latest/median/percentile/stddev/variance/spread","field":FIELD},"sort":"value/key","limit":1-1000,"range":RANGE}. Default count (activity, combat_time: sum); latest = newest value (current ammo).
OP: eq ne lt le gt ge in contains ("in": up to 64 values). Numeric fields for sum/avg/min/max and statistics: percentile "p":1-99, stddev/variance (sample), spread = max minus min.
"derive":"gap" = seconds since the previous matching record (no field), "derive":"diff" = change of FIELD since it; agg runs over these per group: median time between kills {"agg":"median","derive":"gap"}, largest gold drop {"agg":"min","derive":"diff","field":"amount"}.
"of":{"agg":INNER,"field":F,"group":GROUP} = INNER per GROUP, then agg over those: gold per day on average {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}, best day max. Not with derive.
GROUP: a list of up to 3 parts (["zone","name"], key "Zone · Name"); a part may be {"field":F,"step":N} or {"field":F,"bins":[0,100,1000]} (up to 24 rising limits, keys "< 0", "0–100", "≥ 1000"); classes and time groups keep their order. Per minute: "group":"minute","sort":"key","limit":60, "range":{"hours":1}; empty minutes count 0 (count, sum), the newest N stay. Never group by "t" (one bar per record).
Joins: "joins":[{"source":"kills","left":"killSeq","right":"seq"}]; later joins may use link1.F, link2.F as left key; joined fields work in where, group, measure. Every match of equal, type-compatible keys counts; distinct(seq) counts main records once. Range and time groups use the main source. Max 12. Several keys "on":[["killSeq","seq"],["actor","actor"]] (all match, max 3). "mode":"left" keeps unmatched records, link1.matched = first join matched; filters on joined fields still apply then.
Time joins ("time", with or without keys): "during" = record inside a span of the joined span source (intervals, combat_intervals; pauses excluded); "overlap" = two span sources overlap; "before"/"after" + "within":1-86400 s; "asof" = last joined record up to it ("within" = max age). Characters never cross-link. linkN.offset = seconds between (overlap: overlapping seconds). "unique":F keeps only matches sorting after the record's own F (no self-pairs or mirrored duplicates). Casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}; gold per run {"source":"money","joins":[{"source":"intervals","time":"during"}],"group":"link1.name","measure":{"agg":"sum","field":"amount"}}; median run {"agg":"median","of":{"agg":"sum","field":"amount","group":"link1.id"}}.
Time sets: "span":{"of":[SET,...],"mode":"union/intersect","minus":[SET,...]} keeps records inside (max 4 each); SET {"source":"intervals/combat_intervals/activity","where":[...]}. Source "span_time" = seconds in the set (needs span, time groups only): clean farm time {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farmen"]]}],"minus":[{"source":"combat_intervals"}]}}; gold per clean hour = sum(money.amount) with that span / it * 3600.
Derived spans (as source, in time joins, span sets); separator = vertical bar, written \u007c; empty BY = all rows together; never across a session, open ones end with it; fields = first record's plus start, seconds, count, open. Next record with same BY "spans\u007cnext\u007cSOURCE\u007cBY" (gear states "spans\u007cnext\u007cgear\u007c"); FIELD=START to STOP "spans\u007cpair\u007cSOURCE\u007cBY\u007cFIELD\u007cSTART\u007cSTOP"; records at most N s apart "spans\u007cgap\u007cSOURCE\u007cBY\u007cN". Players seen together: "spans\u007cpair\u007craw:combat.presence\u007cguid\u007cstage\u007cappeared\u007cremoved" joined to itself "time":"overlap","unique":"guid", group ["guid","link1.guid"], sum link1.offset.
RANGE: {"last":"session/today/yesterday/week/lastweek/month/lastmonth/all"}, {"minutes":N}, {"hours":N}, {"days":N}, {"from":EPOCH,"to":EPOCH}; weeks start Monday. "shift":N moves back N own lengths ({"days":7,"shift":1}, {"last":"week","shift":1} = last week); compare with {"op":"sub","args":[A,B]}. Every QUERY may have its own range; {"op":"per_hour","range":R,"args":[A]} divides by the active time of R (pace of the last 10 min next to the session).
Duration "unit":"seconds" (shown 1 h 20 min). Time left = stock / use per hour * 3600: {"op":"mul","args":[{"op":"div","args":[STOCK,{"op":"per_hour","range":{"minutes":10},"args":[USE]}]},{"const":3600}]}, STOCK e.g. {"measure":{"agg":"latest","field":F}}.
Tracked quest: ["trackedQuest","eq",true] on money or loot follows the focused quest; lootQuest, lootQuestName come from monster objective progress, may be missing. Its gold and items: loot list grouped by variantRef, sum(quantity), plus parts.values sum(money.income), quest filter in both (game editor: save the gold query as metric, pick it under + Value).
## FORMULA
{"query":QUERY without group}, {"const":N}, {"ref":"name"}, {"op":"add/sub/mul/div/min/max","args":[A,B]}, {"op":"neg/abs/round","args":[A]}, {"op":"per_hour","args":[A]} (per active hour). add/sub/min/max need equal units, div of equal units = ratio; no data or division by zero shows a dash, never 0.
## SOURCES
id (label): type fields; … · * = also actor seq session t (int, t = time).
- achievements* (Achievements earned): int id points; text name; bool again
- action_slots* (Action bar history): int actionID slot spell; text actionKind trigger
- activity (Active play time): seconds
- ammo* (Ammunition): int quantity; int(count) moved refill spent; bool inCombat
- auras* (Own auras): int spell stacks; int(seconds) duration; text harmful state
- bag_items* (Contents of bags and bank (now)): int item itemClass itemSubclass quality quantity usedSlots; int(copper) auctionValue marketValue vendorValue; text bagPlace className name priceSource subclassName; bool bound
- bag_value* (Value of bags and bank): int pieces unpriced usedSlots; int(copper) auctionValue marketValue vendorValue; text bagPlace
- collection* (Collection changes): int id item; text kind name state
- combat_damage (Ability damage (combat log)): int abilityID actor damage map t; int(count) criticalHits hits; text ability instanceName zone; bool pet
- combat_deaths (Deaths from the combat log): int actor amount map overkill t; text instanceName killer killerType spell zone; bool melee
- combat_events* (Single hits and events (combat log)): int amount logFile logLine; number subsecond; number(seconds) elapsed; text ability environmentCause eventKey eventType sourceName sourceRole stamp targetName targetRole
- combat_group (Damage and healing by player (combat log)): int actor damage healing map petDamage t; text instanceName player zone; bool own
- combat_intervals* (Completed combat intervals): int map start; int(seconds) seconds
- combat_minutes (Combat log per minute): int actor deaths done healed kills map t taken; text instanceName zone
- combat_sessions (Combat log per session): int actor deaths done healed kills t taken; int(seconds) seconds
- combat_time (Observed time in combat): seconds
- crafts* (Crafted): int count itemID; int(copper) auctionValue marketValue vendorValue; text item name priceSource
- duels* (Duels): text opponent result stage
- farm_values (Farm value and proceeds): int actor item map t; int(count) assumedReturnQuantity openSaleQuantity pricedSaleQuantity quantity soldQuantity; number x y; number(copper) historicalMarket observedNet
- fishing* (Fishing): int map; number x y
- gather* (Gathering): int map objectId spell; number x y; number(seconds) seconds; text gatherKind node nodeId
- gear* (Equipment): int item slot; text trigger
- groupmates* (Group members): int class level; text name role; bool online
- intervals* (Own time spans): int id start; int(seconds) paused seconds total; text category name state; bool running
- key_bindings* (Key binding history): text command key; bool bound complete
- key_use* (Key use (derived)): int slot spell; text key keySpell keyState
- kills* (Kills): int levelDiff lootQuest map npc quest targetLevel; number x y; text classification creatureType credit killer lootQuestName name questName signal
- life* (Deaths and revivals): int map; number x y; text state
- looks* (Looks of other players): int class sex; int(count) items; text name race; bool transmog
- loot* (Loot): int item itemClass itemSubclass killSeq levelDiff lootQuest map npc objectId quality quantity targetLevel variantRef; int(copper) auctionValue marketValue value vendorValue; number x y; text className fishing lootQuestName name priceSource sourceKind subclassName target; bool bound trackedQuest
- money* (Money changes): int itemID killSeq levelDiff lootQuest map npc quest targetLevel; int(copper) amount expense income; number x y; text cause item lootQuestName questName target trigger; bool crafted trackedQuest
- movement* (Movement): int jumps map samples; number yards; number(seconds) glideSeconds; text zone
- pets* (Pet): int happiness level; text family name trigger
- players* (Player encounters): int class level map; number x y; text faction guid guild name
- pvp_match* (Battleground results): int damage deaths healing honor honorableKills killingBlows map winner; int(seconds) seconds; text name
- pvp_objective* (Battleground objectives): int left map max right value; text text
- pvp_queue* (Battleground queue): int slot; int(seconds) estimate expires waited; text name status
- pvp_week* (Weekly PvP snapshots): int lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor
- quest_items* (Quest rewards (items)): int item itemClass itemSubclass quality quantity quest; int(copper) auctionValue marketValue vendorValue; text className name priceSource questName subclassName; bool bound
- quest_objectives* (Quest objectives): int gain have index need quest; text kill questName text; bool done
- quests* (Quest history): int id level; int(copper) money; int(xp) xp; text name state; bool complete
- span_time (Time in time spans): seconds
- wallet* (Gold balance): int(copper) balance
- xp* (Experience): int level map; int(xp) amount max rested; text trigger zone
- xp_kills* (Experience from kills): int levelDiff targetLevel; int(xp) amount; text target
- zones* (Zone changes): int difficulty map; text instance instanceName subzone zone
money: cause merchant/auction/mail/trade/trainer/taxi/quest/loot/loot-model/early/unknown; copper (1 gold = 10000).
loot: a row per looted stack (also worthless items); sourceKind creature (corpse, skinning) / object (herb, ore, chest; objectId = node) / item (container). vendorValue = vendor price x quantity; auctionValue = last Auctionator/TSM price x quantity (empty without); marketValue = auction, else vendor (priceSource says which). itemClass/itemSubclass (language-free): 7/9 herb, 7/7 metal and stone, 7/6 leather, 7/5 cloth, 7/8 meat, 7/12 enchanting, 0 consumable, 15 misc; className/subclassName = client names. loot.value follows query "valuation" (loot only): {"default":MODE,"quality":{"0".."7":MODE},"items":{"ITEMID":MODE},"auctionCut":0-20,"boundVendor":true}, MODE vendor/auction (else vendor)/max/none (0); item > quality > default; bound items at vendor; without: auction, else vendor; a price the player picks per item in the game (right click on a row of a loot table grouped by item) beats all. Loot value per hour (coins + items) {"op":"per_hour","args":[{"op":"add","args":[COINS,{"query":{"source":"loot","measure":{"agg":"sum","field":"marketValue"}}}]}]}; add counts one empty part as 0.
ammo: spent = shot, inCombat = shots of a fight incl. the opener. gather: a row per plant, vein (gatherKind herb, ore), skinned creature (skin), chest (open); node = name, nodeId = that very node. bag_value: value per storage (bagPlace carried/bank/warband) after each change; now = latest, one bagPlace, {"last":"all"}. bag_items: current contents, a row per item, {"last":"all"}. intervals: seconds = active time; paused, total, running.
key_bindings: observed bindings (complete=false older partial data; true = change from a full snapshot, bound=false = unbound). action_slots: observed bar slots (configuration). key_use: the key each own cast was reachable by: keyState one / several (key lists all) / none (mouse, macro); no proof of a key press, tell the player. {"source":"key_use","group":"key","limit":12}.
Combat log of PAST sessions (the Companion prepares it after the game; this session appears after the next start): combat_deaths, combat_sessions, combat_minutes (a row per minute with combat, t = its start; {"source":"combat_minutes","group":"day","measure":{"agg":"sum","field":"done"},"range":{"days":30}}), combat_damage (own ability damage per minute and character, without overkill, pet = own pet; group ability for a ranking), combat_group (damage, healing of the own group per minute, group player; petDamage = pets' share); these four have map, zone, instanceName (only in instances). combat_events = single log lines in the range (newest 25,000 matching): short range, filter eventType; a row = ONE original event across characters; group eventKey to keep equal ticks apart; stamp with fractions, elapsed = s from file start, logFile/logLine = origin; SWING_DAMAGE_LANDED is separate; do not sum blindly. {"source":"combat_events","group":"eventKey","measure":{"agg":"latest","field":"amount"},"sort":"key","limit":40}.
farm_values: per loot lot the market value when looted (historicalMarket) and later confirmed net proceeds (observedNet); time and place of the loot; filled by the Companion after a full SQLite export; missing values stay empty.
## RAW SOURCES
raw:TYPE = a row per entry with all fields (e.g. ammo in the slot, every Auto Shot), plus actor seq session t; list fields are not queryable. Every recorded client query is raw:st.FUNCTION (raw:st.GetMoney), every event raw:ev.EVENT (raw:ev.PLAYER_LEVEL_UP); fields = return values or arguments, names in the in-game library. Invent no field names, ask if unsure.
- raw:achievement.criteria (Achievement criteria): int achievement
- raw:achievement.earned (Achievement earned): int id points; text name; bool again
- raw:achievement.list (Achievement list): int part
- raw:achievement.summary (Achievement points): int completed points total
- raw:addon.integration (Installed add-on): text name version; bool loaded
- raw:auction.seen (Seen auction page): int total; text source
- raw:character.actions (Action bars): text trigger
- raw:character.bindings (Key bindings): int part parts
- raw:character.collection (Collection list): int part total; text kind trigger
- raw:character.equipment (Equipment): text trigger
- raw:character.equipset (Equipment set): int set; text name; bool equipped
- raw:character.itemlevels (Item level): int average equipment equipped
- raw:character.macros (Macros): 
- raw:character.spells (Spellbook): text trigger
- raw:character.stats (Character stats): text trigger
- raw:character.talents (Talents): int unspent; text trigger
- raw:character.traits (Talent configuration): int config spec; text specName trigger
- raw:chat.message (Chat message): int channelNumber line; text channel channelName chatName flags guid language message sender target
- raw:client.capabilities (Client capabilities): int missing part parts; text build
- raw:client.moment (Screenshot and cinematic): int id; text kind
- raw:client.setting (Changed setting): text name value
- raw:client.settings (Interface settings): int part parts
- raw:collection.unlock (Newly collected): int appearance category id item; text guid kind name; bool removed
- raw:combat.feedback (Combat feedback): int school; int(copper) amount; text action flag unit
- raw:combat.kill (Kill): int map npc unit; number x y; text guid killer name signal; bool tapDenied
- raw:combat.killer (Killing blow): int kill; text guid name realm
- raw:combat.message (Combat message): int(copper) amount; text kind message name
- raw:combat.meter (Damage meter): int(seconds) seconds; text source
- raw:combat.model (NPC model): int model npc; text guid token
- raw:combat.player (Seen player): int class level map reaction; number x y; text faction guid guild name race realm token
- raw:combat.presence (Player sighting): int map sighting; number x y; text guid stage
- raw:combat.state (Combat start and end): int map; text state
- raw:combat.target (Target): int npc unit; text guid kind
- raw:combat.threat (Threat): int raw scaled status value; text mob unit; bool tanking
- raw:combat.unit (Seen unit): int level map maxHealth npc reaction; number x y; text classification creatureType family guid name token; bool dead tapDenied
- raw:combatlog.state (Combat log): int anchor epoch ms; text action detail mode; bool active remember
- raw:cooldown.start (Cooldown): int duration id remaining slot; text kind
- raw:coverage.gap (Recording gap): int lastSeen previous; text reason
- raw:craft.seen (Crafting message): int anchor count ms; text guid item player; bool self
- raw:diag.api (Interface check): 
- raw:diag.events (Event counts): 
- raw:diag.eventshape (Event shape): text event
- raw:diag.frame (Runtime diagnostics): int addonKB fps home inKBs luaKB memoryUs ms outKBs samplerCalls samplerMaxUs samplerUs world
- raw:diag.probe (Diagnostic probe): text what
- raw:duel.state (Duel): text opponent stage
- raw:economy.auction (Own auction and bid): int auctionID band context duration itemID quantity status; int(copper) bid buyout depositQuote unitPrice; int(seconds) seconds; text link state
- raw:economy.baseline (Money baseline): int(copper) amount; text trigger
- raw:economy.delta (Money change): int previous; int(copper) after before delta; text trigger
- raw:economy.diagnostic (Economy diagnostic): int count; text reason source
- raw:economy.gap (Money history gap): int previous; text reason
- raw:economy.interaction (Window opened): int map parent; number x y; text kind state zone
- raw:economy.invoice (Auction invoice): int mail quantity; int(copper) bid buyout commission deposit; text itemName role
- raw:economy.item (Transaction item): int itemID parent quantity slot; text link side
- raw:economy.mail (Mail): int attachment attachments basis context counterparty postage slot; int(copper) amount cod; number days; text state; bool itemsComplete returned
- raw:economy.performance (Economy performance): int calls maxUs totalUs; text signal
- raw:economy.receipt (Purchase, sale, service): int basis context counterparty itemID quantity quest slot stack; int(copper) amount; text item kind; bool extended guild
- raw:economy.stock (Stock change in window): int context; int(copper) after before delta; text item
- raw:economy.stockcheck (Stock check): int context slots variants; text state
- raw:economy.trade (Trade): int context counterparty offer ownAccepted theirAccepted; int(copper) incoming outgoing; text state
- raw:encounter.state (Encounter): int anchor difficulty ms size; text id name source state; bool success
- raw:event.block (Game event (compact)): int anchor count epoch start; text data event reason
- raw:event.raw (Game event (all values)): int n skipped; text event
- raw:friend.member (Friend list): int level; text area class guid name note state; bool online
- raw:game.notice (Game message): int anchor ms; text channel format message sender; bool secret
- raw:group.listing (Group finder): int total
- raw:group.look (Look of group members): int class sex; text guid race
- raw:group.lootrules (Loot rules): int master threshold; text method
- raw:group.member (Group member): int class level; text guid name realm role state unit; bool online
- raw:group.readycheck (Ready check): int(seconds) seconds; text name stage unit; bool ready
- raw:group.roster (Group composition): int online size; bool leader raid
- raw:guild.event (Guild log): int days hours months years; text kind player rank target
- raw:guild.member (Guild roster): int level rankIndex; text class guid name rank state zone; bool online
- raw:guild.motd (Guild message): text message
- raw:guild.self (Own guild): int rankIndex; text guild rank realm
- raw:hardcore.death (Hardcore death): text name
- raw:identity.actor (Own character): int region; text faction guid guidStatus name realm
- raw:identity.observed (Observed identity): int region; text faction guid guidStatus name realm
- raw:ignore.list (Ignore list): 
- raw:inspect.gear (Inspected gear): text guid name
- raw:inspect.honor (Honor of inspected players): text guid
- raw:inspect.look (Look of inspected players): int class sex; text guid race
- raw:inspect.talents (Talents of inspected players): int config; text guid
- raw:instance.lockouts (Instance lockouts): 
- raw:integration.status (Add-on connection): text detail name state
- raw:item.action (Item action): int basis context itemID map multicraft operation quality quantity quest recipe requiredSlots slot spell variant; text guid kind state; bool enchant
- raw:item.ammo (Ammunition): int quantity slot variant; text state
- raw:item.appearance (Appearance of seen items): int appearance item source; text context link; bool collected sourceCollected
- raw:item.bagspace (Bag space): int bags free specialFree specialTotal total
- raw:item.batch (Bag change): int action map; text trigger
- raw:item.coverage (Bag coverage gap): int container; text reason scope
- raw:item.detail (Item data): int bind class level previous quality requiredLevel stack subclass variant; int(copper) sell; text build equip locale name
- raw:item.lootkind (Loot kind): int context; bool fishing
- raw:item.lootposition (Loot position): int anchor context instance map ms mx my wx wy z
- raw:item.lootsource (Loot source): int action context slot slotType
- raw:item.rating (Item rating): int itemID; text item source; bool upgrade
- raw:item.reagent (Crafting reagent): int action quantity slot; bool required
- raw:item.sample (Bag and bank snapshot): int container previous size; text mode scope
- raw:item.scanperf (Bag scan performance): int calls maxUs over2ms totalUs
- raw:item.tooltip (Tooltip text): int item slot; text link
- raw:item.variant (Item variant): int enchant itemID suffix; text link string
- raw:item.wealth (Wealth statistic): int stat; text label trigger value
- raw:item.weaponenchant (Temporary weapon enchant): int mainCharges mainId mainMs offCharges offId offMs; bool main off
- raw:journal.offload (Offload): int pinned removed segment through; text archive reason state
- raw:journal.recording (Recording setting): text reason; bool all
- raw:journal.removed (Removed old data): int hours pinned removed through; text reason
- raw:loot.message (Loot message): int count itemID roll rollID; text item kind player
- raw:loot.roll (Loot roll): int count itemID quality roll; int(seconds) seconds; text item; bool bop greed need
- raw:loot.rollresult (Roll result): int itemID; text item key source winner; bool done
- raw:mail.pending (New mail): bool new
- raw:merchant.offer (Merchant offer): int npc; text merchant
- raw:minimap.tracking (Minimap tracking): 
- raw:movement.block (Movement samples): int anchor instance map samples start; text data reason
- raw:movement.edge (Movement change): int anchor facing flags instance map ms mx my wx wy z; text state
- raw:movement.flutter (Movement flutter): int anchor count from to
- raw:npc.gossip (NPC dialog): int npc; text name text
- raw:pet.stable (Stable): 
- raw:pet.state (Pet): int happiness level; text family name trigger; bool present
- raw:player.attack (Auto attack): text state
- raw:player.aura (Aura): int duration instance ms remaining spell stacks; text source state; bool harmful
- raw:player.bind (Hearthstone): text location trigger
- raw:player.cast (Own cast): int anchor ms spell; text cast state
- raw:player.casttarget (Cast target): int spell; text cast target
- raw:player.cc (Loss of control by type): int ms school spell; text kind name
- raw:player.combo (Combo points): int points; text target
- raw:player.control (Loss of control): text stage
- raw:player.form (Form and stance): int form forms spell; text name
- raw:player.life (Own death): int map ms; number x y; text state
- raw:player.message (Error and info message): int code ms; text kind message
- raw:player.played (Played time): int level total
- raw:player.status (Player status): bool afk combat dead dnd ffa ghost mounted pvp resting
- raw:player.timer (Bar and timer): int max value; number scale; text label stage timer; bool paused
- raw:player.title (Title): int title; text name
- raw:player.xp (Experience): int level max rested xp; text trigger
- raw:price.external (Price from price add-on): int age itemID; int(copper) price; text item source
- raw:profession.recipes (Profession recipes): int max rank; text skill
- raw:progress.change (Reputation and skill change): int maximum value; int(copper) before; text key list; bool removed
- raw:progress.list (Reputation and skills): int collapsed; text list trigger
- raw:pvp.match (Battleground result): int map own winner; int(seconds) seconds; text instance
- raw:pvp.objective (Battleground objectives): int kind left map max right value widget; text instance text
- raw:pvp.queue (Battleground queue): int estimate expires instance slot waited; text map status
- raw:pvp.stats (Honor and honorable kills): int dk hk rank sessionHK sessionHonor yesterdayHK yesterdayHonor; text trigger
- raw:pvp.week (Weekly honor and rank progress): int lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor; text trigger
- raw:quest.meta (Quest data from add-on): int level quest requiredLevel zone; text source
- raw:quest.objective (Quest objective): int have index need quest; text kind text; bool done
- raw:quest.removal (Quest removed from log): int anchor map ms quest; number x y
- raw:quest.state (Quest progress): int level ms quest xp; int(copper) money; text state title; bool complete
- raw:quest.text (Quest text): int npc quest xp; int(copper) money; text objective stage text title
- raw:raid.marker (Raid marker): int marker; text guid name unit
- raw:rare.seen (Rare seen): int map npc; number x y; text source via; bool dead
- raw:session.ended (Session end): text reason
- raw:session.started (Session start): int interface; text addon build locale
- raw:social.request (Offer from a player): text area detail kind name
- raw:spell.learned (Learned spell): int spell tab; text name
- raw:state.block (Game state (compact)): int count epoch; text data reason
- raw:state.raw (Game state (all queries)): int n; text name reason
- raw:statistic.list (Statistics): int part
- raw:time.anchor (Time anchor): int epoch heartbeat interval server; number clock; text format reason
- raw:trainer.offer (Trainer offer): int npc; text name
- raw:transmog.slots (Applied transmog): 
- raw:travel.taxinodes (Flight points): int map
- raw:who.result (/who result): int total
- raw:world.clock (Game clock): int hour minute server; text trigger
- raw:world.explored (Explored areas): int map overlays
- raw:world.holiday (Holiday): int event; text ends kind starts title
- raw:world.itemtext (Read text): int page; text creator material text title
- raw:world.loading (Loading screen): int anchor ms; text state
- raw:world.poi (Map points): int map
- raw:world.vignette (Vignette): int id map x y; text atlas key name object
- raw:world.zone (Zone change): int difficulty instance map; text instanceName instanceType signal subzone zone
## Free surface ("view":"canvas", component/2)
One element of freely placed pieces (notepad with checklist, table with switches, numbers, line chart): no top-level query or formula, instead "canvas":{"background":{...},"items":[...]} (max 48 items). x,y,w,h in per mille of the element (0-1000 from top left), colours "#rrggbb".
Define the background: base colour and border in canvas.background, artwork (paper, clip) as shapes with role "background"; role "shape" = selectable, movable, resizable and reorderable on its own. Shapes start behind content. Every text, value, chart, checklist, table and control gets its own box; shapes only for artwork. A full-size functional piece keeps its own menu.
- background: {shape: rect/round/none, color, border, borderWidth 0-8, radius 0-48}
- {type:"shape", role: background/shape, shape: rect/round/circle, x,y,w,h, fill, stroke, width 1-12, radius 0-48}; shape "line": x,y,x2,y2, stroke, width; shape "path": points [[x,y],...] 2-64, closed, stroke, fill, width (paper clip, ring)
- {type:"text", x,y,w,h, text, size 6-96, color, align LEFT/CENTER/RIGHT}
- {type:"value", x,y,w,h, formula, unit, size, color, align}
- {type:"chart", x,y,w,h, query grouped by day/hour/minute/weekday/session, color, width 1-6, bars:true (columns from zero, not with series), axis:false (hides title, value lines, first/last entry, else shown when there is room)}. "series":[{"title":"Kills","color":"#55bbff","formula":{"query":{"source":"kills"}}}] = up to 5 more formulas on the same time groups, each line scaled from its own min to max; newest 64 keys; cumulative:true sums from the left. Character balance: wallet, latest balance, one character. Loot value is not current inventory.
- {type:"checklist", x,y,w,h, symbols: check/status, rows:[{text,state}] 1-1000, size, color, reset: daily/session}; check = empty/check, status = empty/check/cross/warn (green tick, red cross, yellow !); a click steps on.
- {type:"sheet", x,y,w,h, columns:[{title,width}] 1-100, rows:[["cell",...]] 1-1000, header, size, color} = fixed texts the player fills in (recorded data: table).
- {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/check/toggle/formula, formula, title, width (per mille of the table, all 1000, the rest is shared)}], toggle:{states:["vendor","auction","farm"],labels:["","AH"]}, header}. check = tick box per row. toggle (loot only) = switch per row changing its valuation and value; exactly one loot table grouped by item with toggle controls all loot values of the canvas; states vendor, auction, farm, none (ignore). Item value table: key, quantity formula, unit price formula, total value, toggle. Formula column {"show":"formula","title":"Kills","formula":{"query":{"source":"kills"}}}: the table query gives row keys and order, each formula query inherits its group unless it sets its own matching key field, own where, range, measure; missing keys or zero divisors show a dash. Max 100 columns; more scrolls with the wheel (Shift = sideways), never shrink text for long lists. "pivot":"map" = measure by row group with a second field as columns (up to 10 values in order of appearance plus total, ellipsis if cut; no toggle; give normal columns to switch back).
- {type:"model", x,y,w,h, model as view "model"} = one 3D figure per surface; who "group" = party side by side.
- "collapse":true beside "items" = arrow top right folds the element to just the arrow.
Build ONE element: stopwatch, figure and fold arrow go on the surface with the numbers they drive.
## Controls (canvas pieces)
{type:"control", control:KIND, var:NAME, x,y,w,h, label, ...}. Their values drive filters, formulas, periods, loot valuation and visibility of this and every other component in the workspace using the same NAME; they only change what OmniView shows. NAME: letter or _, then letters, digits, _ -, max 32; one control per name.
- switch: value:false (tick box, true/false)
- cycle: options:[{label:"All"},{label:"Vendor",value:"vendor"}] 2-12, value (a click steps; no value = no restriction)
- number: value:10, min, max, step (minus, value, plus; click to type)
- text: value (note, search word)
- now: label:"New round" (a click stores the current time)
- stopwatch: label, category, auto (as "timer") = running time with Start, Pause/Resume, Stop on the surface, no extra "timer" component. Runs are spans of source "intervals" with that category (default label, else NAME; same category = same run). Value = start of the unstopped run: {"since":NAME} = this run; active time only: "span":{"of":[{"source":"intervals","where":[["category","eq",C],["running","eq",true]]}]}.
Use: filter ["zone","eq",{"var":NAME}] (any op but in; empty = condition dropped). Formula {"var":NAME} (number, switch 1/0) or {"switch":NAME,"cases":{"vendor":F,"auction":F},"default":F} (one unit; switch cases "true"/"false"). Period of a query, per_hour or component {"since":NAME} (from the stored time; all before the first click) or {"minutes":{"var":NAME}} (hours, days too). Loot "valuation":{"var":NAME} with vendor/auction/farm/none. "visible":{"variable":NAME} or {"variable":NAME,"equals":V} on a component or any piece: a switch plus pieces with that condition = a collapsible section.
## UNIT
copper copper/count copper/h count count/h map number ratio seconds xp xp/count xp/h
## LIMITS
JSON 262144 bytes, depth 48; formula nodes 200, depth 12; condition depth 6.
## EXAMPLES
Most loot gold by place (only loot gold with a position; vendor and auction proceeds have none; goods: loot.value, later proceeds at the loot place: farm_values.observedNet):
{"omniview":"component/2","id":"loot-gold-map","title":"Loot gold by location","view":"heatmap","query":{"source":"money","where":[["cause","eq","loot"],["income","gt",0]],"measure":{"agg":"sum","field":"income"}}}
{"omniview":"component/2","id":"damage-vs-hits","title":"Damage and hits","view":"scatter","query":{"source":"combat_damage","where":[["pet","eq",false]]},"axes":{"x":"hits","y":"damage"}}
Gold in and out around the wallet (totals may differ):
{"omniview":"component/2","id":"gold-flows","title":"Gold flows","view":"sankey","flows":[{"stage":1,"from":"cause","to":{"label":"Wallet"},"query":{"source":"money","where":[["income","gt",0]],"measure":{"agg":"sum","field":"income"}}},{"stage":2,"from":{"label":"Wallet"},"to":"cause","query":{"source":"money","where":[["expense","gt",0]],"measure":{"agg":"sum","field":"expense"}}}]}
{"caption":"per-active","formula":{"args":[{"query":{"measure":{"agg":"sum","field":"amount"},"source":"money"}}],"op":"per_hour"},"id":"gold-per_hour","omniview":"component/1","title":"Gold (net) per hour","view":"metric"}
{"omniview":"component/1","id":"xp-minutes-green","title":"XP per minute","view":"bar","range":{"hours":1},"query":{"source":"xp","group":"minute","measure":{"agg":"sum","field":"amount"},"sort":"key","limit":60},"style":{"accent":"#4caf50","barWidth":6,"barGap":1,"valueLabels":false}}
{"canvas":{"background":{"color":"#6b4f2a","radius":24,"shape":"round"},"items":[{"fill":"#ffffff","h":880,"role":"background","shape":"rect","stroke":"#000000","type":"shape","w":840,"width":2,"x":80,"y":70},{"points":[[700,10],[700,150],[740,180],[780,150],[780,40],[750,20],[720,40],[720,130]],"role":"background","shape":"path","stroke":"#222222","type":"shape","width":3},{"color":"#111111","h":210,"rows":[{"state":"check","text":"Gather herbs"},{"state":"cross","text":"Sell ore"},{"state":"warn","text":"Turn in quest"}],"symbols":"status","type":"checklist","w":760,"x":120,"y":100},{"color":"#111111","columns":[{"show":"key","title":"Item"},{"show":"value","title":"Value"},{"show":"toggle","title":"Price"}],"h":300,"query":{"group":"item","limit":3,"measure":{"agg":"sum","field":"value"},"sort":"value","source":"loot"},"toggle":{"labels":["","AH"],"states":["vendor","auction"]},"type":"table","w":760,"x":120,"y":340},{"color":"#111111","formula":{"args":[{"query":{"source":"kills"}}],"op":"per_hour"},"h":150,"size":28,"type":"value","w":240,"x":120,"y":700},{"color":"#111111","formula":{"query":{"source":"kills"}},"h":150,"size":28,"type":"value","w":160,"x":400,"y":700},{"color":"#333333","h":180,"query":{"group":"minute","limit":30,"measure":{"agg":"sum","field":"amount"},"sort":"key","source":"money"},"type":"chart","w":280,"x":600,"y":690}]},"id":"notepad","omniview":"component/2","title":"Notepad","view":"canvas"}
## END OF THE DESCRIPTION
My wish:
