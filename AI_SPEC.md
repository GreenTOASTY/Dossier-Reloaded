# OmniView Component Specification
Local addon: 0.2.73. Online reference: https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC.md
If you can browse, use the reference for details. If it describes another version, use this prompt and schemas confirmed in the player's in-game library. An inaccessible link or missing recorded data is not evidence that a feature is unsupported.
I play World of Warcraft and use the add-on OmniView, which displays my game data. Build me a display element for it as JSON. The format is below, my wish at the very end.
## Output and validation
Return one JSON object in one code block: component, package or workspace. Use only keys and source fields below; no comments, placeholders or null. For an open design request, briefly suggest a layout first. For JSON-only requests, return the block directly.
Before returning JSON, check EVERY query in every component, including canvas pieces, series, table columns, formulas, refs and rules:
- Canvas chart query.group MUST be one of day/hour/minute/weekday/session. Put categories such as money.cause in a canvas table or standalone bar/pie. To chart one cause over time, filter cause in where and group by time.
- For every join, look up each key in its own schema: left in query.source (or linkN.FIELD from an earlier join), right in joins[i].source. Match value types and meaning. Never invent keys, use equal identifiers for unrelated records, or assume a field on the other source exists on money. Use money.killSeq -> kills.seq for linked kill earnings where populated. money already has cause, target, npc, quest, itemID and map; use these directly if sufficient.
- Export data columns and query source fields are separate schemas. Use the source reference below or fields confirmed in the in-game library. For a raw schema absent here, ask the player to copy its field names from the library. If a function is unavailable, suggest the closest supported design.
- Keep group out of scalar formula queries; series and canvas table columns follow their own grouping rules. Verify range, units and renderer-specific keys.
In game: Workspace > Component library > Import > Check.
## Views
metric, list, bar, line, table, timeline, map, heatmap, histogram, scatter, boxplot, sankey, network, pie, canvas, timer, model
## Component
For new components use omniview:"component/2" (component/1 is the older format). Other required keys: id (starts with a-z or 0-9, then a-z0-9-_, max 40, unique within a package or workspace), title (max 40, no pipes), view. Optional: range (defaults to workspace), unit, caption and description (max 200), style, labels:"cause" for money grouped by cause. A metric uses formula. defs (name -> FORMULA) can supply refs in metrics and canvas formulas. list/bar/line/table/pie need a grouped query.
pie = ring of the 6 largest groups plus "other". line = values over time (group minute/hour/day, sort key). table = key, value, count, share. timeline = single events on a time axis; group optional, names each event; limit = page size 1..500 (default 60); wheel pages, Ctrl+wheel zooms.
map = places of kills (query source kills; optional where, range) or, in component/2, a static route (route.version=1, ordered segments with map and integer points [x,y] 0..100000; geometry only).
Instead (component/2, omit query and route): "liveMap":{"path":true,"combat":true,"gold":true} (at least one true) = current character and area, "range":{"last":"session"} for this session; or "mapLayers":[LAYER,...] (1..6, drawn in order, all maps with data, legend with on/off).
LAYER keys: kind (path/points/cells), label (max 40), color, alpha (0.1..1), hidden (bool), range (defaults to component). path: size 1..24; value speed (% run speed), combat, or {source,field (numeric),mode:"last"/"rate",within,where}. last = last value within 300 s by default; rate = per hour over last 120 s; colour blue to red. points: query with source (has map,x,y), where, range, measure; display each/cluster (default), size 4..24, show (tooltip field). cells: same query plus cells 5..60 (default 20), numbers:true. Compare routes via two path layers with different ranges.
Positions belong to the observer. Combat marks start of each finished fight. Gold marks confirmed loot coins with position.
Map cut (component/2): mapCut={map (uiMapID),box:[x1,y1,x2,y2] in 0..100 (/way),outline:[x1,y1,...] 3..160 points in 0..1}. Use box OR outline, or omit both for whole map. Preserve map and outline when editing an existing cut. liveMap can draw inside it.
Map marks (component/2): "layer":{"version":1,"map":UIMAPID,"pins":[{"x":10000,"y":25000,"shape":"diamond","color":"amber","label":"Start"}],"edges":[{"from":1,"to":2,"arrow":true}]}; integers 0..100000; shapes square/diamond/cross; colours amber/cyan/rose/white; pins counted from 1; max 60 pins, 100 edges; can lie over a kill query or a route.
## STYLE
STYLE keys: accent, colors (1..12 bars/slices), border, borderWidth 1..8, cornerRadius 0..24, outline (unfilled 3..16 [x,y] pairs in per mille; no cornerRadius), barWidth 2..48, barGap 0..20, lineWidth 1..6, valueLabels (bool), durationClock (seconds as H:MM:SS), text (title), background (card). Colours #rrggbb.
## component/2
Same as component/1 plus:
- "shape": rect, round, diamond, triangle, hexagon, octagon, pentagon, star, shield, none, free ("contour":[x1,y1,...] 3..160 points in 0..1, x right, y down). "turn":0..359 turns the element clockwise with its contents; frame, mouse area and grips follow the shape.
- "visible":CONDITION. "rules":[{"when":CONDITION,"style":{...}}] up to 8, later matches win; style keys background, border, text, accent, alpha 0..100, caption, icon (part icon ID), hide:true, "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}} (title, meta, value, caption, label1..8, value1..6; color, hide). Hidden HUD cards vanish, workspace cards stay editable.
- CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"seconds":10}, {"target":"Name"}, {"timer":true} or a timer ID, {"value":"self","between":[10,20]} (upper exclusive), {"value":{"game":"powerPct"},"op":"lt","to":25} or value=FORMULA; ops lt le gt ge eq ne; {"all":[...]}, {"any":[...]}, {"not":C}; depth 6, 16 children; raw units (copper).
- Events: target, player-kill, loot, boss-kill, level-up, quest-done, death. "seconds" 1-600, default rest of session; "over" only on loot (copper). player-kill = outdoor kill or duel won. target seconds count from losing the target.
- States: combat, resting, mounted, flying, swimming, stealth, dead, afk, group, raid, instance, city, world, battleground, arena, dungeon, raidinstance, pvp, target, enemy, auction, merchant, mail, bank, trade (city = capital, world = outdoors, dungeon etc. = inside one). Game values: healthPct, powerPct, level, money, freeBagSlots, targetHealthPct.
- "interaction":{"send":"mob"} on a single-field grouped chart or table publishes the clicked key (click again clears); receivers "interaction":{"listen":"mob","field":"npc"}; "toggle":"detail" adds a workspace switch. CONDITION {"variable":"detail"} or {"variable":"mob","equals":123}. Names: letter or _, then letters, digits, _ -, max 32; values last for the workspace session.
- "scope":"character"/"all" (default: workspace character filter).
- "parts": title, meta, value (metric), chart (list/bar/line/table/timeline/map), axis (bar/line/timeline), caption, menu; each RECT {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false}, per mille of the block from top left, x/y/w/h required, omitted parts keep the default layout. Text and icon rects: "color", "bg"; chart, axis: "bg"; text rects "fontSize" 6..96 (shrinks to fit; omit = auto).
- parts.labels: up to 8 RECTs with "text" (max 120 bytes) or "icon" (star, circle, diamond, triangle, moon, square, cross, skull, coin, quest, flag, info; no paths), "color". parts.values: up to 6 RECTs with "formula", "unit", "color" (period and character filter of the card). parts.arrows: up to 6 RECTs with "direction":"right/left/up/down", "color". Text rects, icons, arrows: "rot" 0..359 counterclockwise.
- model: model={who:"target/last-target/latest/self/last-kill/group/name",name (who name),self (bool, who group)}; no query. latest = last inspected; last-kill = outdoor PvP or duel; group = party side by side. Source looks holds snapshots.
- "view":"timer" (stopwatch): "timer":{"category":"Farmen","auto":{"idle":300,"resume":"activity/combat","zone":true}} (optional; idle 60-7200 s, resume needs idle). Buttons start, pause, resume, stop a span; recording goes on. Source "intervals" holds the spans.
- scatter: "axes":{"x":"t","y":"amount"}, two numeric query fields (joined too); rows lacking one are no point.
- histogram: query.group={field,bins} (at least two boundaries) or {field,step}; measure count. Omit limit, sort, joins and span.
- heatmap: query on a source with map, x, y; count, or sum/avg/min/max/latest of a field; the map grid groups; range, filters, valuation in query; "cells":5..60 per side (default 20).
- boxplot: measure.agg="median" with field or measure.of (inner value per group); omit top-level query.group, limit and sort. Quartiles, median and 1.5 IQR whiskers.
- sankey: "flows": up to 6 {"stage":1/2,"from","to","query"}; ends are fields or fixed nodes {"label":"Wallet"}; a flow runs from its stage to the next column; one unit; count, sum or latest of nonnegative weights.
- network: flows in stage 1, both directions merge. Optional network={size:"weight/degree/uniform",strength:"weight/uniform",color:"weight/uniform",labels:"auto/always/hover"}.
- map = uiMapID, x/y 0..1. Loot positions come from the loot window; unknown coordinates stay empty.
## Package
package/1: omniview, name (max 40), components (up to 24). Imports into existing workspace.
## Workspace
Only for a new dashboard with fixed layout, pages or notes: "workspace/2" (import creates it). Name max 24; range session/today/week/all or {from,to} epoch; scope all/character; pages (1..8) with name, layout grid/canvas, items, notes; item ref = bundled component id or built-in; grid pos={x,y,w,h} in cells of 24 columns from top left. Notes or free placement: keep the geometry of the player's export. HUD placement is done in the game.
## QUERY
{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16),"group":FIELD/day/hour/minute/weekday/session,"measure":{"agg":"count/sum/avg/min/max/distinct/latest/median/percentile/stddev/variance/spread","field":FIELD},"sort":"value/key","limit":1-1000,"range":RANGE}. Default count (activity, combat_time: sum); latest = newest value (current ammo).
OP: eq ne lt le gt ge in contains ("in": up to 64 values). Numeric fields for sum/avg/min/max and statistics: percentile "p":1-99, stddev/variance (sample), spread = max minus min.
"derive":"gap" = seconds since the previous matching record (no field), "derive":"diff" = change of FIELD since it; agg runs over these per group: median time between kills {"agg":"median","derive":"gap"}, largest gold drop {"agg":"min","derive":"diff","field":"amount"}.
"of":{"agg":INNER,"field":F,"group":GROUP} = INNER per GROUP, then agg over those: gold per day on average {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}, best day max. Not with derive.
GROUP: a list of up to 3 parts (["zone","name"], key "Zone · Name"); a part may be {"field":F,"step":N} or {"field":F,"bins":[0,100,1000]} (up to 24 rising limits, keys "< 0", "0–100", "≥ 1000"); classes and time groups keep their order. Per minute: "group":"minute","sort":"key","limit":60, "range":{"hours":1}; empty minutes count 0 (count, sum), the newest N stay. Never group by "t" (one bar per record).
Joins: money example "joins":[{"source":"kills","left":"killSeq","right":"seq"}]. Joined fields in where/group/measure use linkN.FIELD (N starts at 1). Each equal match counts; distinct(seq) counts main records once. Range/time groups use the main source. Max 12. Several keys "on":[["killSeq","seq"],["actor","actor"]] (all match, max 3). "mode":"left" keeps unmatched records, link1.matched = first join matched; filters on joined fields still apply then.
Time joins ("time", with or without keys): "during" = record inside a span of the joined span source (intervals, combat_intervals; pauses excluded); "overlap" = two span sources overlap; "before"/"after" + "within":1-86400 s; "asof" = last joined record up to it ("within" = max age). Characters never cross-link. linkN.offset = seconds between (overlap: overlapping seconds). "unique":F keeps only matches sorting after the record's own F (no self-pairs or mirrored duplicates). Casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}; gold per run {"source":"money","joins":[{"source":"intervals","time":"during"}],"group":"link1.name","measure":{"agg":"sum","field":"amount"}}; median run {"agg":"median","of":{"agg":"sum","field":"amount","group":"link1.id"}}.
Time sets: "span":{"of":[SET,...],"mode":"union/intersect","minus":[SET,...]} keeps records inside (max 4 each); SET {"source":"intervals/combat_intervals/activity","where":[...]}. Source "span_time" = seconds in the set (needs span, time groups only): clean farm time {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farmen"]]}],"minus":[{"source":"combat_intervals"}]}}; gold per clean hour = sum(money.amount) with that span / it * 3600.
Derived source IDs use \u007c as separator: "spans\u007cnext\u007cSOURCE\u007cBY", "spans\u007cpair\u007cSOURCE\u007cBY\u007cFIELD\u007cSTART\u007cSTOP", "spans\u007cgap\u007cSOURCE\u007cBY\u007cN". BY empty = all rows per session. next ends at next same key, pair matches start/stop values, gap groups records at most N seconds apart. Fields = first record's plus start, seconds, count, open. Open spans end with the session.
RANGE: {"last":"session/today/yesterday/week/lastweek/month/lastmonth/all"}, {"minutes":N}, {"hours":N}, {"days":N}, {"from":EPOCH,"to":EPOCH}; weeks start Monday. "shift":N moves back N own lengths ({"days":7,"shift":1}, {"last":"week","shift":1} = last week); compare with {"op":"sub","args":[A,B]}. Every QUERY may have its own range; {"op":"per_hour","range":R,"args":[A]} divides by the active time of R (pace of the last 10 min next to the session).
Duration unit seconds. To estimate time left, stock / hourly usage * 3600. For current stock use latest in a stock source.
Tracked quest: ["trackedQuest","eq",true] on money/loot follows the focused quest. lootQuest and lootQuestName require observed monster objective progress.
## FORMULA
{"query":QUERY without group}, {"const":N}, {"ref":"name"}, {"op":"add/sub/mul/div/min/max","args":[A,B]}, {"op":"neg/abs/round","args":[A]}, {"op":"per_hour","args":[A]} (per active hour). add/sub/min/max need equal units, div of equal units = ratio; no data or division by zero shows a dash, never 0.
## SOURCES
id: type fields; … · * = also actor seq session t (int, t = time).
achievements*: int id points; text name; bool again
action_slots*: int actionID slot spell; text actionKind trigger
activity: 
ammo*: int quantity; int(count) moved refill spent; bool inCombat
auras*: int spell stacks; int(seconds) duration; text harmful state
bag_items*: int item itemClass itemSubclass quality quantity usedSlots; int(copper) auctionValue marketValue vendorValue; text bagPlace className name priceSource subclassName; bool bound
bag_value*: int pieces unpriced usedSlots; int(copper) auctionValue marketValue vendorValue; text bagPlace
collection*: int id item; text kind name state
combat_damage: int abilityID actor damage map t; int(count) criticalHits hits; text ability instanceName zone; bool pet
combat_deaths: int actor amount map overkill t; text instanceName killer killerType spell zone; bool melee
combat_events*: int amount logFile logLine; number subsecond; number(seconds) elapsed; text ability environmentCause eventKey eventType sourceName sourceRole stamp targetName targetRole
combat_group: int actor damage healing map petDamage t; text instanceName player zone; bool own
combat_intervals*: int map start; int(seconds) seconds
combat_minutes: int actor deaths done healed kills map t taken; text instanceName zone
combat_sessions: int actor deaths done healed kills t taken; int(seconds) seconds
combat_time: 
crafts*: int count itemID; int(copper) auctionValue marketValue vendorValue; text item name priceSource
duels*: text opponent result stage
farm_values: int actor item map t; int(count) assumedReturnQuantity openSaleQuantity pricedSaleQuantity quantity soldQuantity; number x y; number(copper) historicalMarket observedNet
fishing*: int map; number x y
gather*: int map objectId spell; number x y; number(seconds) seconds; text gatherKind node nodeId
gear*: int item slot; text trigger
groupmates*: int class level; text name role; bool online
intervals*: int id start; int(seconds) paused seconds total; text category name state; bool running
key_bindings*: text command key; bool bound complete
key_use*: int slot spell; text key keySpell keyState
kills*: int levelDiff lootQuest map npc quest targetLevel; number x y; text classification creatureType credit killer lootQuestName name questName signal
life*: int map; number x y; text state
looks*: int class sex; int(count) items; text name race; bool transmog
loot*: int item itemClass itemSubclass killSeq levelDiff lootQuest map npc objectId quality quantity targetLevel variantRef; int(copper) auctionValue marketValue value vendorValue; number x y; text className fishing lootQuestName name priceSource sourceKind subclassName target; bool bound trackedQuest
money*: int itemID killSeq levelDiff lootQuest map npc quest targetLevel; int(copper) amount expense income; number x y; text cause item lootQuestName questName target trigger; bool crafted trackedQuest
movement*: int jumps map samples; number yards; number(seconds) glideSeconds; text zone
pets*: int happiness level; text family name trigger
players*: int class level map sex; number x y; text faction guid guild name race
pvp_match*: int damage deaths healing honor honorableKills killingBlows map winner; int(seconds) seconds; text name
pvp_objective*: int left map max right value; text text
pvp_queue*: int slot; int(seconds) estimate expires waited; text name status
pvp_week*: int lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor
quest_items*: int item itemClass itemSubclass quality quantity quest; int(copper) auctionValue marketValue vendorValue; text className name priceSource questName subclassName; bool bound
quest_objectives*: int gain have index need quest; text kill questName text; bool done
quests*: int id level; int(copper) money; int(xp) xp; text name state; bool complete
span_time: 
wallet*: int(copper) balance
xp*: int level map; int(xp) amount max rested; text trigger zone
xp_kills*: int levelDiff targetLevel; int(xp) amount; text target
zones*: int difficulty map; text instance instanceName subzone zone
money: cause merchant/auction/mail/trade/trainer/taxi/quest/loot/loot-model/early/unknown; copper (1 gold = 10000).
loot: a row per stack; sourceKind creature/object/item (objectId = node). vendorValue/auctionValue = unit price * quantity, marketValue = auction else vendor, priceSource identifies fallback. loot.value follows valuation (loot only): {default:MODE,quality:{"0".. "7":MODE},items:{ITEMID:MODE},auctionCut:0..20,boundVendor:true}; MODE vendor/auction (else vendor)/max/none (0); item > quality > default. Player's in-game item override wins. itemClass/itemSubclass are locale-neutral (7/9 herb, 7/7 metal and stone, 7/5 cloth), className/subclassName are localized. For loot value per hour, per_hour(add(sum money.income filtered to loot, sum loot.marketValue)); add treats one empty part as 0.
ammo: spent = shot, inCombat = shots of a fight incl. the opener. gather: a row per plant, vein (gatherKind herb, ore), skinned creature (skin), chest (open); node = name, nodeId = that very node. bag_value: value per storage (bagPlace carried/bank/warband) after each change; now = latest, one bagPlace, {"last":"all"}. bag_items: current contents, a row per item, {"last":"all"}. intervals: seconds = active time; paused, total, running.
key_bindings: observed bindings (complete=false partial snapshot, bound=false unbound); action_slots: observed bar slots; key_use: reachable keys per own cast, keyState one/several/none. Evidence of a binding, not a key press.
Combat log of past sessions (Companion prepares it after play): combat_deaths, combat_sessions, combat_minutes (one row/minute with combat, t = start), combat_damage (own ability damage excluding overkill, pet = own pet), combat_group (own group per minute, petDamage = pets' share). combat_events: newest 25,000 matching original log lines; use short range, filter eventType, group eventKey to keep equal ticks apart. stamp fractional, elapsed from log start, logFile/logLine origin. SWING_DAMAGE_LANDED is separate; avoid double counting.
farm_values: per loot lot the market value when looted (historicalMarket) and later confirmed net proceeds (observedNet); time and place of the loot; filled by the Companion after a full SQLite export; missing values stay empty.
## RAW SOURCES
raw:TYPE (journal), raw:st.FUNCTION (client query), raw:ev.EVENT. Each row has actor seq session t and scalar fields. Look up fields in the in-game library.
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
{"omniview":"workspace/2","name":"Farm overview","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"farm-count","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"farm-count","title":"Kills today","view":"metric","formula":{"query":{"source":"kills"}}}]}
Confirmed loot coins by position:
{"omniview":"component/2","id":"loot-gold-map","title":"Loot gold by location","view":"heatmap","query":{"source":"money","where":[["cause","eq","loot"],["income","gt",0]],"measure":{"agg":"sum","field":"income"}}}
Canvas: time series above, categories in a table below, and a scalar formula with a money join:
{"omniview":"component/2","id":"gold-canvas","title":"Gold","view":"canvas","canvas":{"items":[{"type":"chart","x":0,"y":0,"w":1000,"h":400,"query":{"source":"money","group":"day","measure":{"agg":"sum","field":"income"}}},{"type":"table","x":0,"y":420,"w":1000,"h":380,"query":{"source":"money","group":"cause","measure":{"agg":"sum","field":"income"}},"columns":[{"show":"key"},{"show":"value"}]},{"type":"value","x":0,"y":820,"w":1000,"h":180,"unit":"copper","formula":{"query":{"source":"money","joins":[{"source":"kills","left":"killSeq","right":"seq"}],"measure":{"agg":"sum","field":"income"}}}}]}}
## Registered raw schemas
raw:combat.presence*: int map sighting; number x y; text guid stage
raw:player.cast*: int anchor ms spell; text bar by cast state
raw:st.GetMoney*: int index; number result; text reason unit
raw:achievement.criteria*: int achievement
raw:achievement.earned*: int id points; text name; bool again
raw:achievement.list*: int part
raw:achievement.summary*: int completed points total
raw:addon.integration*: text name version; bool loaded
raw:auction.seen*: int total; text source
raw:character.actions*: text trigger
raw:character.bindings*: int part parts
raw:character.collection*: int part total; text kind trigger
raw:character.equipment*: text trigger
raw:character.equipset*: int set; text name; bool equipped
raw:character.itemlevels*: int average equipment equipped
raw:character.macros*: 
raw:character.spells*: text trigger
raw:character.stats*: text trigger
raw:character.talents*: int unspent; text trigger
raw:character.traits*: int config spec; text specName trigger
raw:chat.message*: int channelNumber line; text channel channelName chatName flags guid language message sender target
raw:client.capabilities*: int missing part parts; text build
raw:client.moment*: int id; text kind
raw:client.setting*: text name value
raw:client.settings*: int part parts
raw:collection.unlock*: int appearance category id item; text guid kind name; bool removed
raw:combat.auraevent*: int anchor count epoch n skipped start; text data event reason
raw:combat.damagemeter*: int base n; text data head name order reason; text(seconds) seconds
raw:combat.feedback*: int school; int(copper) amount; text action flag unit
raw:combat.kill*: int map npc unit; number x y; text guid killer name signal; bool tapDenied
raw:combat.killer*: int kill; text guid name realm
raw:combat.message*: int(copper) amount; text kind message name
raw:combat.meter*: int(seconds) seconds; text source
raw:combat.model*: int model npc; text guid token
raw:combat.player*: int class level map reaction sex; number x y; text faction guid guild name race realm token
raw:combat.spellevent*: int anchor count epoch n skipped start; text data event reason
raw:combat.state*: int map; text state
raw:combat.target*: int npc unit; text guid kind
raw:combat.threat*: int raw scaled status value; text mob unit; bool tanking
raw:combat.unit*: int level map maxHealth npc reaction; number x y; text classification creatureType family guid name token; bool dead tapDenied
raw:combat.vitals*: int anchor count epoch n skipped start; text data event reason
raw:combatlog.state*: int anchor epoch ms; text action detail mode; bool active remember
raw:cooldown.start*: int duration id remaining slot; text kind
raw:coverage.gap*: int lastSeen previous; text reason
raw:craft.others*: int anchor count start; text data reason
raw:craft.seen*: int anchor count ms; text guid item player; bool self
raw:diag.api*: 
raw:diag.events*: 
raw:diag.eventshape*: text event
raw:diag.frame*: int addonKB fps home inKBs luaKB memoryUs ms outKBs samplerCalls samplerMaxUs samplerUs world
raw:diag.probe*: text what
raw:duel.state*: text opponent stage
raw:economy.auction*: int auctionID band context duration itemID quantity status; int(copper) bid buyout depositQuote unitPrice; int(seconds) seconds; text link state
raw:economy.baseline*: int(copper) amount; text trigger
raw:economy.delta*: int previous; int(copper) after before delta; text trigger
raw:economy.diagnostic*: int count; text reason source
raw:economy.gap*: int previous; text reason
raw:economy.interaction*: int map parent; number x y; text kind state zone
raw:economy.invoice*: int mail quantity; int(copper) bid buyout commission deposit; text itemName role
raw:economy.item*: int itemID parent quantity slot; text link side
raw:economy.mail*: int attachment attachments basis context counterparty postage slot; int(copper) amount cod; number days; text state; bool itemsComplete returned
raw:economy.performance*: int calls maxUs totalUs; text signal
raw:economy.receipt*: int basis context counterparty itemID quantity quest slot stack; int(copper) amount; text item kind; bool extended guild
raw:economy.stock*: int context; int(copper) after before delta; text item
raw:economy.stockcheck*: int context slots variants; text state
raw:economy.trade*: int context counterparty offer ownAccepted theirAccepted; int(copper) incoming outgoing; text state
raw:encounter.state*: int anchor difficulty ms size; text id name source state; bool success
raw:event.addon*: int anchor count epoch n skipped start; text data event reason
raw:event.block*: int anchor count epoch start; text data event reason
raw:event.character*: int anchor count epoch n skipped start; text data event reason
raw:event.client*: int anchor count epoch n skipped start; text data event reason
raw:event.fight*: int anchor count epoch n skipped start; text data event reason
raw:event.group*: int anchor count epoch n skipped start; text data event reason
raw:event.input*: int anchor count epoch n skipped start; text data event reason
raw:event.item*: int anchor count epoch n skipped start; text data event reason
raw:event.look*: int anchor count epoch n skipped start; text data event reason
raw:event.map*: int anchor count epoch n skipped start; text data event reason
raw:event.movement*: int anchor count epoch n skipped start; text data event reason
raw:event.pet*: int anchor count epoch n skipped start; text data event reason
raw:event.progress*: int anchor count epoch n skipped start; text data event reason
raw:event.pvp*: int anchor count epoch n skipped start; text data event reason
raw:event.quest*: int anchor count epoch n skipped start; text data event reason
raw:event.raw*: int n skipped; text event
raw:event.trade*: int anchor count epoch n skipped start; text data event reason
raw:event.unit*: int anchor count epoch n skipped start; text data event reason
raw:friend.member*: int level; text area class guid name note state; bool online
raw:game.notice*: int anchor ms; text channel format message sender; bool secret
raw:group.listing*: int total
raw:group.look*: int class sex; text guid race
raw:group.lootrules*: int master threshold; text method
raw:group.member*: int class level; text guid name realm role state unit; bool online
raw:group.readycheck*: int(seconds) seconds; text name stage unit; bool ready
raw:group.roster*: int online size; bool leader raid
raw:guild.event*: int days hours months years; text kind player rank target
raw:guild.member*: int level rankIndex; text class guid name rank state zone; bool online
raw:guild.motd*: text message
raw:guild.self*: int rankIndex; text guild rank realm
raw:hardcore.death*: text name
raw:identity.actor*: int region; text faction guid guidStatus name realm
raw:identity.observed*: int region; text faction guid guidStatus name realm
raw:ignore.list*: 
raw:inspect.gear*: text guid name
raw:inspect.honor*: text guid
raw:inspect.look*: int class sex; text guid race
raw:inspect.talents*: int config; text guid
raw:instance.lockouts*: 
raw:integration.status*: text detail name state
raw:item.action*: int basis context itemID map multicraft operation quality quantity quest recipe requiredSlots slot spell variant; text guid kind state; bool enchant
raw:item.ammo*: int quantity slot variant; text state
raw:item.appearance*: int appearance item source; text context link; bool collected sourceCollected
raw:item.bagspace*: int bags free specialFree specialTotal total
raw:item.batch*: int action map; text trigger
raw:item.coverage*: int container; text reason scope
raw:item.detail*: int bind class level previous quality requiredLevel stack subclass variant; int(copper) sell; text build equip locale name
raw:item.lootkind*: int context; bool fishing
raw:item.lootposition*: int anchor context instance map ms mx my wx wy z
raw:item.lootsource*: int action context slot slotType
raw:item.rating*: int itemID; text item source; bool upgrade
raw:item.reagent*: int action quantity slot; bool required
raw:item.sample*: int container previous size; text mode scope
raw:item.scanperf*: int calls maxUs over2ms totalUs
raw:item.tooltip*: int item slot; text link
raw:item.variant*: int enchant itemID suffix; text link string
raw:item.wealth*: int stat; text label trigger value
raw:item.weaponenchant*: int mainCharges mainId mainMs offCharges offId offMs; bool main off
raw:journal.offload*: int pinned removed segment through; text archive reason state
raw:journal.recording*: text reason; bool all
raw:journal.removed*: int hours pinned removed through; text reason
raw:loot.message*: int count itemID line roll rollID; text guid item kind player rest text; bool itemFirst
raw:loot.roll*: int count itemID quality roll; int(seconds) seconds; text item; bool bop greed need
raw:loot.rollresult*: int itemID; text item key source winner; bool done
raw:mail.pending*: bool new
raw:merchant.offer*: int npc; text merchant
raw:meter.event*: int anchor count epoch n skipped start; text data event reason
raw:minimap.tracking*: 
raw:movement.block*: int anchor instance map samples start; text data reason
raw:movement.edge*: int anchor facing flags instance map ms mx my wx wy z; text state
raw:movement.flutter*: int anchor count from to
raw:notice.chatevent*: int anchor count epoch n skipped start; text data event reason
raw:npc.gossip*: int npc; text name text
raw:pet.stable*: 
raw:pet.state*: int happiness level; text family name trigger; bool present
raw:player.attack*: text state
raw:player.aura*: int duration instance ms remaining spell stacks; text source state; bool harmful
raw:player.bind*: text location trigger
raw:player.casttarget*: int spell; text cast target
raw:player.cc*: int ms school spell; text kind name
raw:player.combo*: int points; text target
raw:player.control*: text stage
raw:player.form*: int form forms spell; text name
raw:player.life*: int map ms; number x y; text state
raw:player.message*: int code ms; text kind message
raw:player.played*: int level total
raw:player.status*: bool afk combat dead dnd ffa ghost mounted pvp resting
raw:player.timer*: int max value; number scale; text label stage timer; bool paused
raw:player.title*: int title; text name
raw:player.xp*: int level max rested xp; text trigger
raw:price.external*: int age itemID; int(copper) price; text item source
raw:profession.recipes*: int max rank; text skill
raw:progress.change*: int maximum value; int(copper) before; text key list; bool removed
raw:progress.list*: int collapsed; text list trigger
raw:pvp.match*: int map own winner; int(seconds) seconds; text instance
raw:pvp.objective*: int kind left map max right value widget; text instance text
raw:pvp.queue*: int estimate expires instance slot waited; text map status
raw:pvp.stats*: int dk hk rank sessionHK sessionHonor yesterdayHK yesterdayHonor; text trigger
raw:pvp.week*: int lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor; text trigger
raw:query.aura*: int count epoch n; text data name reason
raw:query.character*: int count epoch n; text data name reason
raw:query.client*: int count epoch n; text data name reason
raw:query.group*: int count epoch n; text data name reason
raw:query.item*: int count epoch n; text data name reason
raw:query.look*: int count epoch n; text data name reason
raw:query.map*: int count epoch n; text data name reason
raw:query.performance*: int count epoch n; text data name reason
raw:query.progress*: int count epoch n; text data name reason
raw:query.pvp*: int count epoch n; text data name reason
raw:query.quest*: int count epoch n; text data name reason
raw:query.spell*: int count epoch n; text data name reason
raw:query.tooltip*: int count epoch n; text data name reason
raw:query.trade*: int count epoch n; text data name reason
raw:query.unit*: int count epoch n; text data name reason
raw:quest.meta*: int level quest requiredLevel zone; text source
raw:quest.objective*: int have index need quest; text kind text; bool done
raw:quest.removal*: int anchor map ms quest; number x y
raw:quest.state*: int level ms quest xp; int(copper) money; text state title; bool complete
raw:quest.text*: int npc quest xp; int(copper) money; text objective stage text title
raw:raid.marker*: int marker; text guid name unit
raw:rare.seen*: int map npc; number x y; text source via; bool dead
raw:row.same*: int of
raw:session.ended*: text reason
raw:session.started*: int interface; text addon build locale
raw:social.request*: text area detail kind name
raw:spell.learned*: int spell tab; text name
raw:st.AreClassRolesSoftSuggestions*: int index; text reason unit; bool result
raw:st.AreDangerousScriptsAllowed*: int index; text reason unit; bool allowed
raw:st.C_AchievementInfo.AreGuildAchievementsEnabled*: int index; text reason unit; bool enabled
raw:st.C_AchievementInfo.GetRewardItemID*: int index; number rewardItemID; text reason unit
raw:st.C_AchievementInfo.GetSupercedingAchievements*: int index; text reason supercedingAchievements unit
raw:st.C_AchievementInfo.IsGuildAchievement*: int index; text reason unit; bool isGuild
raw:st.C_AchievementInfo.IsValidAchievement*: int index; text reason unit; bool isValidAchievement
raw:st.C_ActionBar.FindAssistedCombatActionButtons*: int index; text reason slots unit
raw:st.C_ActionBar.FindFlyoutActionButtons*: int index; text reason slots unit
raw:st.C_ActionBar.FindPetActionButtons*: int index; text reason slots unit
raw:st.C_ActionBar.FindSpellActionButtons*: int index; text reason slots unit
raw:st.C_ActionBar.GetActionBarPage*: int index; number currentPage; text reason unit
raw:st.C_ActionBar.GetBonusBarIndex*: int index; number bonusBarIndex; text reason unit
raw:st.C_ActionBar.GetBonusBarIndexForSlot*: int index; number bonusBarIndex; text reason unit
raw:st.C_ActionBar.GetBonusBarOffset*: int index; number bonusBarOffset; text reason unit
raw:st.C_ActionBar.GetExtraBarIndex*: int index; number extraBarIndex; text reason unit
raw:st.C_ActionBar.GetItemActionOnEquipSpellID*: int index; number onEquipSpellID; text reason unit
raw:st.C_ActionBar.GetMultiCastBarIndex*: int index; number multiCastBarIndex; text reason unit
raw:st.C_ActionBar.GetOverrideBarIndex*: int index; number overrideBarIndex; text reason unit
raw:st.C_ActionBar.GetOverrideBarSkin*: int index; number textureFileID; text reason unit
raw:st.C_ActionBar.GetPetActionPetBarIndices*: int index; text reason slots unit
raw:st.C_ActionBar.GetProfessionQuality*: int index; number quality; text reason unit
raw:st.C_ActionBar.GetProfessionQualityInfo*: int index; text info reason unit
raw:st.C_ActionBar.GetSpell*: int index; number spellID; text reason unit
raw:st.C_ActionBar.GetTempShapeshiftBarIndex*: int index; number tempShapeshiftBarIndex; text reason unit
raw:st.C_ActionBar.GetVehicleBarIndex*: int index; number vehicleBarIndex; text reason unit
raw:st.C_ActionBar.HasAssistedCombatActionButtons*: int index; text reason unit; bool hasButtons
raw:st.C_ActionBar.HasBonusActionBar*: int index; text reason unit; bool hasBonusActionBar
raw:st.C_ActionBar.HasExtraActionBar*: int index; text reason unit; bool hasExtraActionBar
raw:st.C_ActionBar.HasFlyoutActionButtons*: int index; text reason unit; bool hasFlyoutActionButtons
raw:st.C_ActionBar.HasOverrideActionBar*: int index; text reason unit; bool hasOverrideActionBar
raw:st.C_ActionBar.HasPetActionButtons*: int index; text reason unit; bool hasPetActionButtons
raw:st.C_ActionBar.HasPetActionPetBarIndices*: int index; text reason unit; bool hasPetActionPetBarIndices
raw:st.C_ActionBar.HasSpellActionButtons*: int index; text reason unit; bool hasSpellActionButtons
raw:st.C_ActionBar.HasTempShapeshiftActionBar*: int index; text reason unit; bool hasTempShapeshiftActionBar
raw:st.C_ActionBar.HasVehicleActionBar*: int index; text reason unit; bool hasVehicleActionBar
raw:st.C_ActionBar.IsAssistedCombatAction*: int index; text reason unit; bool isAssistedCombatAction
raw:st.C_ActionBar.IsAutoCastPetAction*: int index; text reason unit; bool isAutoCastPetAction
raw:st.C_ActionBar.IsEnabledAutoCastPetAction*: int index; text reason unit; bool isEnabledAutoCastPetAction
raw:st.C_ActionBar.IsEquippedGearOutfitAction*: int index; text reason unit; bool isEquippedGearOutfitAction
raw:st.C_ActionBar.IsHarmfulAction*: int index; text reason unit; bool isHarmful
raw:st.C_ActionBar.IsHelpfulAction*: int index; text reason unit; bool isHelpful
raw:st.C_ActionBar.IsHighestSpellRank*: int index; text reason unit; bool isHighestRank
raw:st.C_ActionBar.IsInterruptAction*: int index; text reason unit; bool isInterruptAction
raw:st.C_ActionBar.IsOnBarOrSpecialBar*: int index; text reason unit; bool isOnBarOrSpecialBar
raw:st.C_ActionBar.IsPossessBarVisible*: int index; text reason unit; bool isPossessBarVisible
raw:st.C_ActionBar.ShouldOverrideBarShowHealthBar*: int index; text reason unit; bool showHealthBar
raw:st.C_ActionBar.ShouldOverrideBarShowManaBar*: int index; text reason unit; bool showManaBar
raw:st.C_ActionBar.ShouldShowKeyring*: int index; text reason unit; bool isKeyringEnabled
raw:st.C_AddOnProfiler.GetAddOnMetric*: int index; number result; text reason unit
raw:st.C_AddOnProfiler.GetApplicationMetric*: int index; number result; text reason unit
raw:st.C_AddOnProfiler.GetOverallMetric*: int index; number result; text reason unit
raw:st.C_AddOnProfiler.GetTicksPerSecond*: int index; number frequency; text reason unit
raw:st.C_AddOnProfiler.GetTopKAddOnsForMetric*: int index; text reason results unit
raw:st.C_AddOnProfiler.IsEnabled*: int index; text reason unit; bool enabled
raw:st.C_AddOns.DoesAddOnExist*: int index; text reason unit; bool exists
raw:st.C_AddOns.DoesAddOnHaveLoadError*: int index; text reason unit; bool hadError
raw:st.C_AddOns.GetAddOnDependencies*: int index; text deps reason unit
raw:st.C_AddOns.GetAddOnEnableState*: int index; number state; text reason unit
raw:st.C_AddOns.GetAddOnInfo*: int index; text name notes reason security title unit; bool loadable
raw:st.C_AddOns.GetAddOnInterfaceVersion*: int index; number interfaceVersion; text reason unit
raw:st.C_AddOns.GetAddOnLocalTable*: int index; text reason table unit
raw:st.C_AddOns.GetAddOnMetadata*: int index; text reason unit value
raw:st.C_AddOns.GetAddOnName*: int index; text name reason unit
raw:st.C_AddOns.GetAddOnNotes*: int index; text notes reason unit
raw:st.C_AddOns.GetAddOnOptionalDependencies*: int index; text deps reason unit
raw:st.C_AddOns.GetAddOnSecurity*: int index; number security; text reason unit
raw:st.C_AddOns.GetAddOnTitle*: int index; text reason title unit
raw:st.C_AddOns.GetNumAddOns*: int index; number numAddOns; text reason unit
raw:st.C_AddOns.GetScriptsDisallowedForBeta*: int index; text reason unit; bool disallowed
raw:st.C_AddOns.IsAddOnDefaultEnabled*: int index; text reason unit; bool defaultEnabled
raw:st.C_AddOns.IsAddOnLoadOnDemand*: int index; text reason unit; bool loadOnDemand
raw:st.C_AddOns.IsAddOnLoadable*: int index; text reason unit; bool loadable
raw:st.C_AddOns.IsAddOnLoaded*: int index; text reason unit; bool loaded loadedOrLoading
raw:st.C_AddOns.IsAddonVersionCheckEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_AdventureMap.GetNumMapInsets*: int index; number numMapInsets; text reason unit
raw:st.C_AdventureMap.GetNumQuestOffers*: int index; number numQuestOffers; text reason unit
raw:st.C_AdventureMap.GetNumZoneChoices*: int index; number numZoneChoices; text reason unit
raw:st.C_AdventureMap.GetQuestPortraitInfo*: int index; text info reason unit
raw:st.C_AnimaDiversion.GetAnimaDiversionNodes*: int index; text animaNodes reason unit
raw:st.C_AnimaDiversion.GetOriginPosition*: int index; text normalizedPosition reason unit
raw:st.C_AnimaDiversion.GetReinforceProgress*: int index; number progress; text reason unit
raw:st.C_ArdenwealdGardening.GetGardenData*: int index; text data reason unit
raw:st.C_ArdenwealdGardening.IsGardenAccessible*: int index; text reason unit; bool accessible
raw:st.C_AreaPoiInfo.GetAreaPOIForMap*: int index; text areaPoiIDs reason unit
raw:st.C_AreaPoiInfo.GetDelvesForMap*: int index; text areaPoiIDs reason unit
raw:st.C_AreaPoiInfo.GetDragonridingRacesForMap*: int index; text areaPoiIDs reason unit
raw:st.C_AreaPoiInfo.GetEventsForMap*: int index; text areaPoiIDs reason unit
raw:st.C_AreaPoiInfo.GetQuestHubsForMap*: int index; text areaPoiIDs reason unit
raw:st.C_ArtifactUI.DoesEquippedArtifactHaveAnyRelicsSlotted*: int index; text reason unit; bool hasAnyRelicsSlotted
raw:st.C_ArtifactUI.GetAppearanceSetInfo*: int index; number artifactAppearanceSetID numAppearances; text appearanceSetDescription appearanceSetName reason unit
raw:st.C_ArtifactUI.GetArtifactArtInfo*: int index; text artifactArtInfo reason unit
raw:st.C_ArtifactUI.GetArtifactInfo*: int index; number altItemAppearanceID altItemID appearanceModID artifactAppearanceID icon itemAppearanceID itemID pointsSpent quality xp; text name reason tier unit; bool altOnTop
raw:st.C_ArtifactUI.GetArtifactItemID*: int index; number itemID; text reason unit
raw:st.C_ArtifactUI.GetArtifactTier*: int index; text reason tier unit
raw:st.C_ArtifactUI.GetEquippedArtifactArtInfo*: int index; text artifactArtInfo reason unit
raw:st.C_ArtifactUI.GetEquippedArtifactInfo*: int index; number altItemAppearanceID altItemID appearanceModID artifactAppearanceID icon itemAppearanceID itemID pointsSpent quality xp; text name reason tier unit; bool altOnTop
raw:st.C_ArtifactUI.GetEquippedArtifactItemID*: int index; number itemID; text reason unit
raw:st.C_ArtifactUI.GetEquippedArtifactNumRelicSlots*: int index; number numRelicSlots; text reason unit
raw:st.C_ArtifactUI.GetEquippedArtifactRelicInfo*: int index; number icon; text link name reason slotTypeName unit
raw:st.C_ArtifactUI.GetForgeRotation*: int index; number forgeRotationX forgeRotationY forgeRotationZ; text reason unit
raw:st.C_ArtifactUI.GetMetaPowerInfo*: int index; number currentRank powerCost spellID; text reason unit
raw:st.C_ArtifactUI.GetNumAppearanceSets*: int index; number numAppearanceSets; text reason unit
raw:st.C_ArtifactUI.GetNumObtainedArtifacts*: int index; number numObtainedArtifacts; text reason unit
raw:st.C_ArtifactUI.GetNumRelicSlots*: int index; number numRelicSlots; text reason unit
raw:st.C_ArtifactUI.GetPointsRemaining*: int index; number pointsRemaining; text reason unit
raw:st.C_ArtifactUI.GetPowers*: int index; text powerID reason unit
raw:st.C_ArtifactUI.GetPowersAffectedByRelic*: int index; number powerIDs; text reason unit
raw:st.C_ArtifactUI.GetPreviewAppearance*: int index; number artifactAppearanceID; text reason unit
raw:st.C_ArtifactUI.GetRelicInfo*: int index; number icon; text link name reason slotTypeName unit
raw:st.C_ArtifactUI.GetRelicInfoByItemID*: int index; number icon; text link name reason slotTypeName unit
raw:st.C_ArtifactUI.GetRelicSlotType*: int index; text reason slotTypeName unit
raw:st.C_ArtifactUI.GetRespecArtifactArtInfo*: int index; text artifactArtInfo reason unit
raw:st.C_ArtifactUI.GetRespecArtifactInfo*: int index; number altItemAppearanceID altItemID appearanceModID artifactAppearanceID icon itemAppearanceID itemID pointsSpent quality xp; text name reason tier unit; bool altOnTop
raw:st.C_ArtifactUI.GetRespecCost*: int index; number cost; text reason unit
raw:st.C_ArtifactUI.GetTotalPurchasedRanks*: int index; number totalPurchasedRanks; text reason unit
raw:st.C_ArtifactUI.IsArtifactDisabled*: int index; text reason unit; bool artifactDisabled
raw:st.C_ArtifactUI.IsAtForge*: int index; text reason unit; bool isAtForge
raw:st.C_ArtifactUI.IsEquippedArtifactDisabled*: int index; text reason unit; bool artifactDisabled
raw:st.C_ArtifactUI.IsEquippedArtifactMaxed*: int index; text reason unit; bool artifactMaxed
raw:st.C_ArtifactUI.IsMaxedByRulesOrEffect*: int index; text reason unit; bool isEffectivelyMaxed
raw:st.C_ArtifactUI.IsViewedArtifactEquipped*: int index; text reason unit; bool isViewedArtifactEquipped
raw:st.C_ArtifactUI.ShouldSuppressForgeRotation*: int index; text reason unit; bool shouldSuppressForgeRotation
raw:st.C_AssistedCombat.GetActionSpell*: int index; number spellID; text reason unit
raw:st.C_AssistedCombat.GetNextCastSpell*: int index; number spellID; text reason unit
raw:st.C_AssistedCombat.GetRotationSpells*: int index; text reason spellIDs unit
raw:st.C_AssistedCombat.IsAvailable*: int index; text failureReason reason unit; bool isAvailable
raw:st.C_AuctionHouse.GetBidInfo*: int index; text bid reason unit
raw:st.C_AuctionHouse.GetBidType*: int index; text reason typeItemKey unit
raw:st.C_AuctionHouse.GetBids*: int index; text bids reason unit
raw:st.C_AuctionHouse.GetBrowseResults*: int index; text browseResults reason unit
raw:st.C_AuctionHouse.GetCommoditySearchResultsQuantity*: int index; number totalQuantity; text reason unit
raw:st.C_AuctionHouse.GetFilterGroups*: int index; text filterGroups reason unit
raw:st.C_AuctionHouse.GetMaxBidItemBid*: int index; number maxBid; text reason unit
raw:st.C_AuctionHouse.GetMaxBidItemBuyout*: int index; number maxBuyout; text reason unit
raw:st.C_AuctionHouse.GetMaxCommoditySearchResultPrice*: int index; number maxUnitPrice; text reason unit
raw:st.C_AuctionHouse.GetMaxOwnedAuctionBid*: int index; number maxBid; text reason unit
raw:st.C_AuctionHouse.GetMaxOwnedAuctionBuyout*: int index; number maxBuyout; text reason unit
raw:st.C_AuctionHouse.GetNumBidTypes*: int index; number numBidTypes; text reason unit
raw:st.C_AuctionHouse.GetNumBids*: int index; number numBids; text reason unit
raw:st.C_AuctionHouse.GetNumCommoditySearchResults*: int index; number numSearchResults; text reason unit
raw:st.C_AuctionHouse.GetNumOwnedAuctionTypes*: int index; number numOwnedAuctionTypes; text reason unit
raw:st.C_AuctionHouse.GetNumOwnedAuctions*: int index; number numOwnedAuctions; text reason unit
raw:st.C_AuctionHouse.GetNumReplicateItems*: int index; number numReplicateItems; text reason unit
raw:st.C_AuctionHouse.GetOwnedAuctionInfo*: int index; text ownedAuction reason unit
raw:st.C_AuctionHouse.GetOwnedAuctionType*: int index; text reason typeItemKey unit
raw:st.C_AuctionHouse.GetOwnedAuctions*: int index; text ownedAuctions reason unit
raw:st.C_AuctionHouse.GetQuoteDurationRemaining*: int index; number quoteDurationSeconds; text reason unit
raw:st.C_AuctionHouse.GetReplicateItemBattlePetInfo*: int index; number creatureID displayID; text reason unit
raw:st.C_AuctionHouse.GetReplicateItemInfo*: int index; number bidAmount buyoutPrice count itemID level minBid minIncrement qualityID saleStatus texture; text bidderFullName highBidder levelType name owner ownerFullName reason unit; bool hasAllInfo usable
raw:st.C_AuctionHouse.GetReplicateItemLink*: int index; text itemLink reason unit
raw:st.C_AuctionHouse.HasFavorites*: int index; text reason unit; bool hasFavorites
raw:st.C_AuctionHouse.HasFullBidResults*: int index; text reason unit; bool hasFullBidResults
raw:st.C_AuctionHouse.HasFullBrowseResults*: int index; text reason unit; bool hasFullBrowseResults
raw:st.C_AuctionHouse.HasFullCommoditySearchResults*: int index; text reason unit; bool hasFullResults
raw:st.C_AuctionHouse.HasFullOwnedAuctionResults*: int index; text reason unit; bool hasFullOwnedAuctionResults
raw:st.C_AuctionHouse.HasMaxFavorites*: int index; text reason unit; bool hasMaxFavorites
raw:st.C_AuctionHouse.IsThrottledMessageSystemReady*: int index; text reason unit; bool canSendThrottledMessage
raw:st.C_AuctionHouse.ShouldAutoPopulatePrice*: int index; text reason unit; bool shouldAutoPopulatePrice
raw:st.C_Bank.AreAnyBankTypesViewable*: int index; text reason unit; bool areAnyBankTypesViewable
raw:st.C_Bank.CanViewBank*: int index; text reason unit; bool canViewBank
raw:st.C_Bank.FetchDepositedMoney*: int index; number amount; text reason unit
raw:st.C_Bank.FetchMaxNumBankTabs*: int index; number numPurchasedBankTabs; text reason unit
raw:st.C_Bank.FetchNextPurchasableBankTabData*: int index; text nextPurchasableTabData reason unit
raw:st.C_Bank.FetchNumPurchasedBankTabs*: int index; number numPurchasedBankTabs; text reason unit
raw:st.C_Bank.FetchPurchasedBankTabData*: int index; text purchasedBankTabData reason unit
raw:st.C_Bank.ShouldUsePlayerBagsInBank*: int index; text reason unit; bool shouldUsePlayerBagsInBank
raw:st.C_CVar.AreCVarsLoaded*: int index; text reason unit; bool loaded
raw:st.C_CVar.GetCVarInfo*: int index; text defaultValue reason unit value; bool isLockedFromUser isReadOnly isSecure isStoredServerAccount isStoredServerCharacter
raw:st.C_Calendar.AreNamesReady*: int index; text reason unit; bool ready
raw:st.C_Calendar.CanAddEvent*: int index; text reason unit; bool canAddEvent
raw:st.C_Calendar.CanSendInvite*: int index; text reason unit; bool canSendInvite
raw:st.C_Calendar.EventCanEdit*: int index; text reason unit; bool canEdit
raw:st.C_Calendar.EventGetCalendarType*: int index; text calendarType reason unit
raw:st.C_Calendar.EventGetInvite*: int index; text info reason unit
raw:st.C_Calendar.EventGetInviteResponseTime*: int index; text reason time unit
raw:st.C_Calendar.EventGetInviteSortCriterion*: int index; text criterion reason unit; bool reverse
raw:st.C_Calendar.EventGetSelectedInvite*: int index; number inviteIndex; text reason unit
raw:st.C_Calendar.EventGetStatusOptions*: int index; text options reason unit
raw:st.C_Calendar.EventGetTextures*: int index; text reason textures unit
raw:st.C_Calendar.EventGetTypes*: int index; text reason types unit
raw:st.C_Calendar.EventGetTypesDisplayOrdered*: int index; text infos reason unit
raw:st.C_Calendar.EventHasPendingInvite*: int index; text reason unit; bool hasPendingInvite
raw:st.C_Calendar.GetDayEvent*: int index; text event reason unit
raw:st.C_Calendar.GetDefaultGuildFilter*: int index; text info reason unit
raw:st.C_Calendar.GetEventIndex*: int index; text info reason unit
raw:st.C_Calendar.GetEventInfo*: int index; text info reason unit
raw:st.C_Calendar.GetFirstPendingInvite*: int index; number firstPendingInvite; text reason unit
raw:st.C_Calendar.GetGuildEventInfo*: int index; text info reason unit
raw:st.C_Calendar.GetGuildEventSelectionInfo*: int index; text info reason unit
raw:st.C_Calendar.GetHolidayInfo*: int index; text event reason unit
raw:st.C_Calendar.GetMaxCreateDate*: int index; text maxCreateDate reason unit
raw:st.C_Calendar.GetMinDate*: int index; text minDate reason unit
raw:st.C_Calendar.GetMonthInfo*: int index; text monthInfo reason unit
raw:st.C_Calendar.GetNumDayEvents*: int index; number numDayEvents; text reason unit
raw:st.C_Calendar.GetNumGuildEvents*: int index; number numGuildEvents; text reason unit
raw:st.C_Calendar.GetNumInvites*: int index; number num; text reason unit
raw:st.C_Calendar.GetNumPendingInvites*: int index; number num; text reason unit
raw:st.C_Calendar.GetRaidInfo*: int index; text info reason unit
raw:st.C_Calendar.IsActionPending*: int index; text reason unit; bool actionPending
raw:st.C_Calendar.IsEventOpen*: int index; text reason unit; bool isOpen
raw:st.C_CampaignInfo.GetAvailableCampaigns*: int index; text campaignIDs reason unit
raw:st.C_CampaignInfo.GetCampaignID*: int index; number campaignID; text reason unit
raw:st.C_CampaignInfo.IsCampaignQuest*: int index; text reason unit; bool isCampaignQuest
raw:st.C_ChallengeMode.GetActiveChallengeMapID*: int index; number mapChallengeModeID; text reason unit
raw:st.C_ChallengeMode.GetActiveKeystoneInfo*: int index; number activeKeystoneLevel; text activeAffixIDs reason unit; bool wasActiveKeystoneCharged
raw:st.C_ChallengeMode.GetChallengeCompletionInfo*: int index; text info reason unit
raw:st.C_ChallengeMode.GetDeathCount*: int index; number numDeaths timeLost; text reason unit
raw:st.C_ChallengeMode.GetGuildLeaders*: int index; text reason topAttempt unit
raw:st.C_ChallengeMode.GetMapScoreInfo*: int index; text displayScores reason unit
raw:st.C_ChallengeMode.GetMapTable*: int index; text mapChallengeModeIDs reason unit
raw:st.C_ChallengeMode.GetNumMedals*: int index; number numMedals; text reason unit
raw:st.C_ChallengeMode.GetOverallDungeonScore*: int index; number overallDungeonScore; text reason unit
raw:st.C_ChallengeMode.GetSlottedKeystoneInfo*: int index; number keystoneLevel mapChallengeModeID; text affixIDs reason unit
raw:st.C_ChallengeMode.HasSlottedKeystone*: int index; text reason unit; bool hasSlottedKeystone
raw:st.C_ChallengeMode.IsChallengeModeActive*: int index; text reason unit; bool challengeModeActive
raw:st.C_ChallengeMode.IsChallengeModeEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_ChallengeMode.IsChallengeModeResettable*: int index; text reason unit; bool canReset
raw:st.C_ChatBubbles.GetAllChatBubbles*: int index; text chatBubbles reason unit
raw:st.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted*: int index; text reason unit; bool isRestricted
raw:st.C_ChatInfo.CanPlayerSpeakLanguage*: int index; text reason unit; bool canSpeakLanguage
raw:st.C_ChatInfo.GetChannelRosterInfo*: int index; text guid name reason unit; bool moderator owner
raw:st.C_ChatInfo.GetChannelRuleset*: int index; number ruleset; text reason unit
raw:st.C_ChatInfo.GetChannelRulesetForChannelID*: int index; number ruleset; text reason unit
raw:st.C_ChatInfo.GetChannelShortcut*: int index; text reason shortcut unit
raw:st.C_ChatInfo.GetChannelShortcutForChannelID*: int index; text reason shortcut unit
raw:st.C_ChatInfo.GetChatTypeName*: int index; text name reason unit
raw:st.C_ChatInfo.GetColorForChatType*: int index; text color reason unit
raw:st.C_ChatInfo.GetGeneralChannelID*: int index; number channelID; text reason unit
raw:st.C_ChatInfo.GetGeneralChannelLocalID*: int index; number localID; text reason unit
raw:st.C_ChatInfo.GetMentorChannelID*: int index; number channelID; text reason unit
raw:st.C_ChatInfo.GetNumActiveChannels*: int index; number numChannels; text reason unit
raw:st.C_ChatInfo.GetNumReservedChatWindows*: int index; number numReserved; text reason unit
raw:st.C_ChatInfo.GetRegisteredAddonMessagePrefixes*: int index; text reason registeredPrefixes unit
raw:st.C_ChatInfo.InChatMessagingLockdown*: int index; text reason unit; bool isRestricted
raw:st.C_ChatInfo.IsLoggingChat*: int index; text reason unit; bool enabled
raw:st.C_ChatInfo.IsLoggingCombat*: int index; text reason unit; bool advanced enabled
raw:st.C_ChatInfo.IsPartyChannelType*: int index; text reason unit; bool isPartyChannelType
raw:st.C_ChatInfo.IsValidChatLine*: int index; text reason unit; bool isValid
raw:st.C_CinematicList.GetUICinematicList*: int index; text cinematics reason unit
raw:st.C_ClassTalents.CanChangeTalents*: int index; text changeError reason unit; bool canAdd canChange
raw:st.C_ClassTalents.CanCreateNewConfig*: int index; text reason unit; bool canCreate
raw:st.C_ClassTalents.CanEditTalents*: int index; text changeError reason unit; bool canEdit
raw:st.C_ClassTalents.GetActiveConfigID*: int index; number activeConfigID; text reason unit
raw:st.C_ClassTalents.GetActiveHeroTalentSpec*: int index; number heroSpecID; text reason unit
raw:st.C_ClassTalents.GetConfigIDsBySpecID*: int index; text configIDs reason unit
raw:st.C_ClassTalents.GetHasStarterBuild*: int index; text reason unit; bool hasStarterBuild
raw:st.C_ClassTalents.GetHeroTalentSpecsForClassSpec*: int index; number requiredPlayerLevel; text reason subTreeIDs unit
raw:st.C_ClassTalents.GetLastSelectedSavedConfigID*: int index; number configID; text reason unit
raw:st.C_ClassTalents.GetNextStarterBuildPurchase*: int index; number entryID nodeID; text reason unit
raw:st.C_ClassTalents.GetStarterBuildActive*: int index; text reason unit; bool isActive
raw:st.C_ClassTalents.GetTraitTreeForSpec*: int index; number treeID; text reason unit
raw:st.C_ClassTalents.HasUnspentHeroTalentPoints*: int index; number numHeroPoints; text reason unit; bool hasUnspentPoints
raw:st.C_ClassTalents.HasUnspentTalentPoints*: int index; number numClassPoints numSpecPoints; text reason unit; bool hasUnspentPoints
raw:st.C_ClassTalents.IsConfigPopulated*: int index; text reason unit; bool isPopulated
raw:st.C_ClickBindings.CanSpellBeClickBound*: int index; text reason unit; bool canBeBound
raw:st.C_ClickBindings.GetProfileInfo*: int index; text infoVec reason unit
raw:st.C_ClickBindings.GetTutorialShown*: int index; text reason unit; bool tutorialShown
raw:st.C_ClientScene.IsSceneTypeActive*: int index; text reason unit; bool isPlaying
raw:st.C_ColorOverrides.GetColorOverrideInfo*: int index; text overrideInfo reason unit
raw:st.C_CombatAudioAlert.GetSpeakerSpeed*: int index; number speed; text reason unit
raw:st.C_CombatAudioAlert.IsEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_CombatLog.AreFilteredEventsEnabled*: int index; text reason unit; bool enabled
raw:st.C_CombatLog.DoesObjectMatchFilter*: int index; text reason unit; bool matches
raw:st.C_CombatLog.GetEntryRetentionTime*: int index; number retentionTime; text reason unit
raw:st.C_CombatLog.GetMessageLimit*: int index; number messageLimit; text reason unit
raw:st.C_CombatLog.IsCombatLogRestricted*: int index; text reason unit; bool restricted
raw:st.C_CombatText.GetActiveUnit*: int index; text reason unit unitTarget
raw:st.C_CombatText.GetCurrentEventInfo*: int index; text reason unit
raw:st.C_Commentator.AreTeamsSwapped*: int index; text reason unit; bool teamsAreSwapped
raw:st.C_Commentator.CanUseCommentatorCheats*: int index; text reason unit; bool canUseCommentatorCheats
raw:st.C_Commentator.FindTeamNameInCurrentInstance*: int index; text reason teamName unit
raw:st.C_Commentator.GetCameraCollision*: int index; text reason unit; bool isColliding
raw:st.C_Commentator.GetCommentatorHistory*: int index; text history reason unit
raw:st.C_Commentator.GetDampeningPercent*: int index; number percentage; text reason unit
raw:st.C_Commentator.GetDurationToForceHorizontalConvergence*: int index; number ms; text reason unit
raw:st.C_Commentator.GetHardlockWeight*: int index; number weight; text reason unit
raw:st.C_Commentator.GetHorizontalAngleThresholdToSmooth*: int index; number angle; text reason unit
raw:st.C_Commentator.GetLookAtLerpAmount*: int index; number amount; text reason unit
raw:st.C_Commentator.GetMatchDuration*: int index; number seconds; text reason unit
raw:st.C_Commentator.GetMaxNumPlayersPerTeam*: int index; number maxNumPlayersPerTeam; text reason unit
raw:st.C_Commentator.GetMaxNumTeams*: int index; number maxNumTeams; text reason unit
raw:st.C_Commentator.GetMode*: int index; number commentatorMode; text reason unit
raw:st.C_Commentator.GetMsToHoldForHorizontalMovement*: int index; number ms; text reason unit
raw:st.C_Commentator.GetMsToHoldForVerticalMovement*: int index; number ms; text reason unit
raw:st.C_Commentator.GetMsToSmoothHorizontalChange*: int index; number ms; text reason unit
raw:st.C_Commentator.GetMsToSmoothVerticalChange*: int index; number ms; text reason unit
raw:st.C_Commentator.GetNumMaps*: int index; number numMaps; text reason unit
raw:st.C_Commentator.GetPositionLerpAmount*: int index; number amount; text reason unit
raw:st.C_Commentator.GetSoftlockWeight*: int index; number weight; text reason unit
raw:st.C_Commentator.GetSpeedFactor*: int index; number factor; text reason unit
raw:st.C_Commentator.GetStartLocation*: int index; text pos reason unit
raw:st.C_Commentator.GetTeamColor*: int index; text color reason unit
raw:st.C_Commentator.GetTeamColorByUnit*: int index; text color reason unit
raw:st.C_Commentator.IsSmartCameraLocked*: int index; text reason unit; bool isSmartCameraLocked
raw:st.C_Commentator.IsSpectating*: int index; text reason unit; bool isSpectating
raw:st.C_Commentator.IsUsingSmartCamera*: int index; text reason unit; bool isUsingSmartCamera
raw:st.C_ConfigurationWarnings.GetConfigurationWarningSeen*: int index; text reason unit; bool hasSeenConfigurationWarning
raw:st.C_ConfigurationWarnings.GetConfigurationWarningString*: int index; text configurationWarningString reason unit
raw:st.C_ConfigurationWarnings.GetConfigurationWarnings*: int index; text configurationWarnings reason unit
raw:st.C_ConsoleScriptCollection.GetCollectionDataByID*: int index; text data reason unit
raw:st.C_ConsoleScriptCollection.GetElements*: int index; text elementIDs reason unit
raw:st.C_ConsoleScriptCollection.GetScriptData*: int index; text data reason unit
raw:st.C_Container.GetBackpackAutosortDisabled*: int index; text reason unit; bool isDisabled
raw:st.C_Container.GetBackpackSellJunkDisabled*: int index; text reason unit; bool isDisabled
raw:st.C_Container.GetBagName*: int index; text name reason unit
raw:st.C_Container.GetBagSlotFlag*: int index; text reason unit; bool isSet
raw:st.C_Container.GetBankAutosortDisabled*: int index; text reason unit; bool isDisabled
raw:st.C_Container.GetContainerFreeSlots*: int index; text freeSlots reason unit
raw:st.C_Container.GetContainerItemDurability*: int index; number durability maxDurability; text reason unit
raw:st.C_Container.GetContainerItemEquipmentSetInfo*: int index; text reason setList unit; bool inSet
raw:st.C_Container.GetContainerItemGems*: int index; text numGems reason unit
raw:st.C_Container.GetContainerItemID*: int index; number containerID; text reason unit
raw:st.C_Container.GetContainerItemInfo*: int index; text containerInfo reason unit
raw:st.C_Container.GetContainerItemLink*: int index; text itemLink reason unit
raw:st.C_Container.GetContainerItemPurchaseCurrency*: int index; text currencyInfo reason unit
raw:st.C_Container.GetContainerItemPurchaseInfo*: int index; text info reason unit
raw:st.C_Container.GetContainerItemPurchaseItem*: int index; text itemInfo reason unit
raw:st.C_Container.GetContainerItemQuestInfo*: int index; text questInfo reason unit
raw:st.C_Container.GetContainerNumFreeSlots*: int index; number bagFamily numFreeSlots; text reason unit
raw:st.C_Container.GetContainerNumSlots*: int index; number numSlots; text reason unit
raw:st.C_Container.GetInsertItemsLeftToRight*: int index; text reason unit; bool isEnabled
raw:st.C_Container.GetMaxArenaCurrency*: int index; number maxCurrency; text reason unit
raw:st.C_Container.GetSortBagsRightToLeft*: int index; text reason unit; bool isEnabled
raw:st.C_Container.HasContainerItem*: int index; text reason unit; bool hasItem
raw:st.C_Container.IsBagSlotFlagEnabledOnOtherBankBags*: int index; text reason unit; bool isSet
raw:st.C_Container.IsBattlePayItem*: int index; text reason unit; bool isBattlePayItem
raw:st.C_Container.IsContainerFiltered*: int index; text reason unit; bool isFiltered
raw:st.C_Container.PlayerHasHearthstone*: int index; number itemID; text reason unit
raw:st.C_ContentTracking.GetBestMapForTrackable*: int index; number mapID result; text reason unit
raw:st.C_ContentTracking.GetCollectableSourceTrackingEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_ContentTracking.GetCollectableSourceTypes*: int index; text collectableSourceTypes reason unit
raw:st.C_ContentTracking.GetEncounterTrackingInfo*: int index; text reason trackingInfo unit
raw:st.C_ContentTracking.GetObjectiveText*: int index; text objectiveText reason unit
raw:st.C_ContentTracking.GetTitle*: int index; text reason title unit
raw:st.C_ContentTracking.GetTrackedIDs*: int index; text entryIDs reason unit
raw:st.C_ContentTracking.GetWaypointText*: int index; text reason unit waypointText
raw:st.C_ContentTracking.IsNavigable*: int index; number result; text reason unit; bool isNavigable
raw:st.C_ContributionCollector.GetActive*: int index; number contributionID; text reason unit
raw:st.C_ContributionCollector.GetContributionCollectorsForMap*: int index; text contributionCollectors reason unit
raw:st.C_CooldownViewer.GetGroupBuffItems*: int index; text groupBuffItems reason unit
raw:st.C_CooldownViewer.GetLayoutData*: int index; text data reason unit
raw:st.C_CooldownViewer.GetValidAlertTypes*: int index; text reason unit validAlertTypes
raw:st.C_CraftingOrders.AreOrderNotesDisabled*: int index; text reason unit; bool areNotesDisabled
raw:st.C_CraftingOrders.GetCrafterBuckets*: int index; text buckets reason unit
raw:st.C_CraftingOrders.GetCrafterOrders*: int index; text orders reason unit
raw:st.C_CraftingOrders.GetCustomerCategories*: int index; text categories reason unit
raw:st.C_CraftingOrders.GetCustomerOrders*: int index; text customerOrders reason unit
raw:st.C_CraftingOrders.GetDefaultOrdersSkillLine*: int index; number skillLineID; text reason unit
raw:st.C_CraftingOrders.GetMyOrders*: int index; text myOrders reason unit
raw:st.C_CraftingOrders.GetNumFavoriteCustomerOptions*: int index; number numFavorites; text reason unit
raw:st.C_CraftingOrders.GetPersonalOrdersInfo*: int index; text infos reason unit
raw:st.C_CraftingOrders.HasFavoriteCustomerOptions*: int index; text reason unit; bool hasFavorites
raw:st.C_CraftingOrders.ShouldShowCraftingOrderTab*: int index; text reason unit; bool showTab
raw:st.C_CreatureInfo.GetClassInfo*: int index; text classInfo reason unit
raw:st.C_CreatureInfo.GetCreatureFamilyIDs*: int index; text creatureFamilyIDs reason unit
raw:st.C_CreatureInfo.GetCreatureFamilyInfo*: int index; text creatureFamilyInfo reason unit
raw:st.C_CreatureInfo.GetCreatureID*: int index; number creatureID; text reason unit
raw:st.C_CreatureInfo.GetCreatureTypeIDs*: int index; text creatureTypeIDs reason unit
raw:st.C_CreatureInfo.GetCreatureTypeInfo*: int index; text creatureTypeInfo reason unit
raw:st.C_CreatureInfo.GetFactionInfo*: int index; text factionInfo reason unit
raw:st.C_CreatureInfo.GetRaceInfo*: int index; text raceInfo reason unit
raw:st.C_CurrencyInfo.CanTransferCurrency*: int index; number failureReason; text reason unit; bool canTransferCurrency
raw:st.C_CurrencyInfo.DoesCurrentFilterRequireAccountCurrencyData*: int index; text reason unit; bool doesCurrentFilterRequireAccountCurrencyData
raw:st.C_CurrencyInfo.DoesWarModeBonusApply*: int index; text reason unit; bool limitOncePerTooltip warModeApplies
raw:st.C_CurrencyInfo.GetAzeriteCurrencyID*: int index; number azeriteCurrencyID; text reason unit
raw:st.C_CurrencyInfo.GetBackpackCurrencyInfo*: int index; text info reason unit
raw:st.C_CurrencyInfo.GetBasicCurrencyInfo*: int index; text info reason unit
raw:st.C_CurrencyInfo.GetCurrencyDescription*: int index; text description reason unit
raw:st.C_CurrencyInfo.GetCurrencyFilter*: int index; number filterType; text reason unit
raw:st.C_CurrencyInfo.GetCurrencyInfo*: int index; text info reason unit
raw:st.C_CurrencyInfo.GetCurrencyLink*: int index; text link reason unit
raw:st.C_CurrencyInfo.GetCurrencyListInfo*: int index; text info reason unit
raw:st.C_CurrencyInfo.GetCurrencyListLink*: int index; text link reason unit
raw:st.C_CurrencyInfo.GetCurrencyListSize*: int index; number currencyListSize; text reason unit
raw:st.C_CurrencyInfo.GetDragonIslesSuppliesCurrencyID*: int index; number dragonIslesSuppliesCurrencyID; text reason unit
raw:st.C_CurrencyInfo.GetFactionGrantedByCurrency*: int index; number factionID; text reason unit
raw:st.C_CurrencyInfo.GetPlayerCurrencyCategoryInfo*: int index; text info reason unit
raw:st.C_CurrencyInfo.GetWarResourcesCurrencyID*: int index; number warResourceCurrencyID; text reason unit
raw:st.C_CurrencyInfo.IsAccountTransferableCurrency*: int index; text reason unit; bool isAccountTransferableCurrency
raw:st.C_CurrencyInfo.IsAccountWideCurrency*: int index; text reason unit; bool isAccountWideCurrency
raw:st.C_CurrencyInfo.IsCurrencyTransferInProgress*: int index; text reason unit; bool currencyTransferInProgress
raw:st.C_CurrencyInfo.IsCurrencyTransferTransactionDataReady*: int index; text reason unit; bool isReady
raw:st.C_CurrencyInfo.PlayerHasMaxQuantity*: int index; text reason unit; bool hasMaxQuantity
raw:st.C_CurrencyInfo.PlayerHasMaxWeeklyQuantity*: int index; text reason unit; bool hasMaxWeeklyQuantity
raw:st.C_Cursor.GetCursorItem*: int index; text item reason unit
raw:st.C_DamageMeter.GetAvailableCombatSessions*: int index; text availableSessions reason unit
raw:st.C_DamageMeter.GetCombatSessionFromID*: int index; text reason session_ unit
raw:st.C_DamageMeter.GetCombatSessionFromType*: int index; text reason session_ unit
raw:st.C_DamageMeter.GetCombatSessionSourceFromID*: int index; text reason sessionSource unit
raw:st.C_DamageMeter.GetCombatSessionSourceFromType*: int index; text reason sessionSource unit
raw:st.C_DamageMeter.GetSessionDurationSeconds*: int index; number durationSeconds; text reason unit
raw:st.C_DamageMeter.IsDamageMeterAvailable*: int index; text failureReason reason unit; bool isAvailable
raw:st.C_DateAndTime.GetCurrentCalendarTime*: int index; text date reason unit
raw:st.C_DateAndTime.GetSecondsUntilDailyReset*: int index; number seconds; text reason unit
raw:st.C_DateAndTime.GetSecondsUntilWeeklyReset*: int index; number seconds; text reason unit
raw:st.C_DateAndTime.GetServerTimeLocal*: int index; number serverTimeLocal; text reason unit
raw:st.C_DateAndTime.GetWeeklyResetStartTime*: int index; number seconds; text reason unit
raw:st.C_DateAndTime.IsDayTime*: int index; text reason unit; bool isDayTime
raw:st.C_DeathInfo.GetCorpseMapPosition*: int index; text position reason unit
raw:st.C_DeathInfo.GetDeathReleasePosition*: int index; text position reason unit
raw:st.C_DeathInfo.GetGraveyardsForMap*: int index; text graveyards reason unit
raw:st.C_DeathInfo.GetSelfResurrectOptions*: int index; text options reason unit
raw:st.C_DeathRecap.GetRecapEvents*: int index; text events reason unit
raw:st.C_DeathRecap.GetRecapLink*: int index; text link reason unit
raw:st.C_DeathRecap.GetRecapMaxHealth*: int index; number maxHealth; text reason unit
raw:st.C_DeathRecap.HasRecapEvents*: int index; text reason unit; bool hasEvents
raw:st.C_DelvesUI.GetActiveDelveTier*: int index; text reason tierInfo unit
raw:st.C_DelvesUI.GetCompanionInfoForActivePlayer*: int index; number playerCompanionInfoID; text reason unit
raw:st.C_DelvesUI.GetCreatureDisplayInfoForCompanion*: int index; number creatureDisplayInfoID; text reason unit
raw:st.C_DelvesUI.GetCurrentDelvesSeasonNumber*: int index; number seasonNumber; text reason unit
raw:st.C_DelvesUI.GetDelveEntranceBackgroundWidgetSetID*: int index; number backgroundWidgetSetID; text reason unit
raw:st.C_DelvesUI.GetDelveEntranceHeaderString*: int index; text header reason unit
raw:st.C_DelvesUI.GetDelveEntranceMapID*: int index; number mapID; text reason unit
raw:st.C_DelvesUI.GetDelveEntranceTiers*: int index; text levelInfo reason unit
raw:st.C_DelvesUI.GetDelveEntranceTitleString*: int index; text reason title unit
raw:st.C_DelvesUI.GetDelvesAffixSpellsForSeason*: int index; text affixSpellIDs reason unit
raw:st.C_DelvesUI.GetDelvesFactionForSeason*: int index; number factionID; text reason unit
raw:st.C_DelvesUI.GetDelvesMinRequiredLevel*: int index; number minRequiredLevel; text reason unit
raw:st.C_DelvesUI.GetFactionForCompanion*: int index; number factionID; text reason unit
raw:st.C_DelvesUI.GetFlavorNodeForCompanion*: int index; number nodeID; text reason unit
raw:st.C_DelvesUI.GetFlavorNodeNameForCompanion*: int index; text name reason unit
raw:st.C_DelvesUI.GetLockedTextForCompanion*: int index; text reason text unit
raw:st.C_DelvesUI.GetModelSceneForCompanion*: int index; number modelSceneID; text reason unit
raw:st.C_DelvesUI.GetPlayerCompanionPDEID*: int index; number pdeID; text reason unit
raw:st.C_DelvesUI.GetRoleNodeForCompanion*: int index; number nodeID; text reason unit
raw:st.C_DelvesUI.GetTieredEntranceOptionalAffixTraitTreeID*: int index; number treeID; text reason unit
raw:st.C_DelvesUI.GetTieredEntrancePDEID*: int index; number pdeID; text reason unit
raw:st.C_DelvesUI.GetTieredEntranceType*: int index; number entranceType; text reason unit
raw:st.C_DelvesUI.GetTraitTreeForCompanion*: int index; number treeID; text reason unit
raw:st.C_DelvesUI.GetWorldTierDifficultyForActivePlayer*: int index; number difficulty; text reason unit
raw:st.C_DelvesUI.HasActiveDelve*: int index; text reason unit; bool result
raw:st.C_DelvesUI.HasActiveLFGLair*: int index; text reason unit; bool result
raw:st.C_DelvesUI.HasActiveLair*: int index; text reason unit; bool result
raw:st.C_DelvesUI.IsEligibleForActiveDelveRewards*: int index; text reason unit; bool result
raw:st.C_DelvesUI.IsInLair*: int index; text reason unit; bool result
raw:st.C_DyeColor.GetAllDyeColorCategories*: int index; text dyeColorCategoryIDs reason unit
raw:st.C_DyeColor.GetAllDyeColors*: int index; text dyeColorIDs reason unit
raw:st.C_DyeColor.GetDyeColorCategoryInfo*: int index; text dyeColorCategoryInfo reason unit
raw:st.C_DyeColor.GetDyeColorForItem*: int index; number dyeColorID; text reason unit
raw:st.C_DyeColor.GetDyeColorForItemLocation*: int index; number dyeColorID; text reason unit
raw:st.C_DyeColor.GetDyeColorInfo*: int index; text dyeColorInfo reason unit
raw:st.C_DyeColor.GetDyeColorsForItem*: int index; text dyeColorIDs reason unit
raw:st.C_DyeColor.GetDyeColorsForItemLocation*: int index; text dyeColorIDs reason unit
raw:st.C_DyeColor.IsDyeColorOwned*: int index; text reason unit; bool isOwned
raw:st.C_EditMode.GetAccountSettings*: int index; text accountSettings reason unit
raw:st.C_EditMode.GetEditModeDefaultLayout*: int index; number defaultLayout; text reason unit
raw:st.C_EditMode.GetLayouts*: int index; text layoutInfo reason unit
raw:st.C_EncounterEvents.GetEventList*: int index; text encounterEventIDs reason unit
raw:st.C_EncounterJournal.GetBaseDifficultyID*: int index; number baseDifficultyID; text reason unit
raw:st.C_EncounterJournal.GetDungeonEntrancesForMap*: int index; text dungeonEntrances reason unit
raw:st.C_EncounterJournal.GetEncountersOnMap*: int index; text encounters reason unit
raw:st.C_EncounterJournal.GetInstanceForGameMap*: int index; number journalInstanceID; text reason unit
raw:st.C_EncounterJournal.GetLootInfoByIndex*: int index; text itemInfo reason unit
raw:st.C_EncounterJournal.GetSectionIconFlags*: int index; text iconFlags reason unit
raw:st.C_EncounterJournal.GetSectionInfo*: int index; text info reason unit
raw:st.C_EncounterJournal.GetSlotFilter*: int index; number filter; text reason unit
raw:st.C_EncounterJournal.InstanceHasDifficultyID*: int index; text reason unit; bool hasDifficultyID
raw:st.C_EncounterJournal.InstanceHasLoot*: int index; text reason unit; bool hasLoot
raw:st.C_EncounterJournal.IsEncounterComplete*: int index; text reason unit; bool isEncounterComplete
raw:st.C_EncounterWarnings.GetWarningsShown*: int index; text reason unit; bool shown
raw:st.C_EncounterWarnings.IsFeatureAvailable*: int index; text reason unit; bool isAvailable
raw:st.C_EncounterWarnings.IsFeatureEnabled*: int index; text reason unit; bool isAvailableAndEnabled
raw:st.C_EndOfMatchUI.GetEndOfMatchDetails*: int index; text matchDetails reason unit
raw:st.C_Engraving.GetCurrentRuneCast*: int index; text engravingInfo reason unit
raw:st.C_Engraving.GetEngravingModeEnabled*: int index; text reason unit; bool enabled
raw:st.C_Engraving.GetExclusiveCategoryFilter*: int index; number category; text reason unit
raw:st.C_Engraving.GetNumRunesKnown*: int index; number known max; text reason unit
raw:st.C_Engraving.GetRuneCategories*: int index; text categories reason unit
raw:st.C_Engraving.GetRuneForEquipmentSlot*: int index; text engravingInfo reason unit
raw:st.C_Engraving.GetRuneForInventorySlot*: int index; text engravingInfo reason unit
raw:st.C_Engraving.GetRunesForCategory*: int index; text engravingInfo reason unit
raw:st.C_Engraving.HasCategoryFilter*: int index; text reason unit; bool result
raw:st.C_Engraving.IsEngravingEnabled*: int index; text reason unit; bool value
raw:st.C_Engraving.IsEquipmentSlotEngravable*: int index; text reason unit; bool result
raw:st.C_Engraving.IsEquippedFilterEnabled*: int index; text reason unit; bool enabled
raw:st.C_Engraving.IsInventorySlotEngravable*: int index; text reason unit; bool result
raw:st.C_Engraving.IsInventorySlotEngravableByCurrentRuneCast*: int index; text reason unit; bool result
raw:st.C_Engraving.IsKnownRuneSpell*: int index; text reason unit; bool result
raw:st.C_Engraving.IsRuneEquipped*: int index; text reason unit; bool result
raw:st.C_EquipmentSet.CanUseEquipmentSets*: int index; text reason unit; bool canUseEquipmentSets
raw:st.C_EquipmentSet.GetEquipmentSetAssignedSpec*: int index; number specIndex; text reason unit
raw:st.C_EquipmentSet.GetEquipmentSetForSpec*: int index; number equipmentSetID; text reason unit
raw:st.C_EquipmentSet.GetEquipmentSetIDs*: int index; text equipmentSetIDs reason unit
raw:st.C_EquipmentSet.GetEquipmentSetInfo*: int index; number iconFileID numEquipped numIgnored numInInventory numItems numLost setID; text name reason unit; bool isEquipped
raw:st.C_EquipmentSet.GetIgnoredSlots*: int index; text reason slotIgnored unit
raw:st.C_EquipmentSet.GetItemIDs*: int index; text itemIDs reason unit
raw:st.C_EquipmentSet.GetItemLocations*: int index; text locations reason unit
raw:st.C_EquipmentSet.GetNumEquipmentSets*: int index; number numEquipmentSets; text reason unit
raw:st.C_EquipmentSet.IsSlotIgnoredForSave*: int index; text reason unit; bool isSlotIgnored
raw:st.C_EventScheduler.CanShowEvents*: int index; text reason unit; bool canShow
raw:st.C_EventScheduler.GetActiveContinentName*: int index; text name reason unit
raw:st.C_EventScheduler.GetOngoingEvents*: int index; text events reason unit
raw:st.C_EventScheduler.GetScheduledEvents*: int index; text events reason unit
raw:st.C_EventScheduler.HasData*: int index; text reason unit; bool hasData
raw:st.C_EventScheduler.HasSavedReminders*: int index; text reason unit; bool hasSavedReminders
raw:st.C_EventToastManager.GetNextToastToDisplay*: int index; text reason toastInfo unit
raw:st.C_ExternalEventURL.CanShow*: int index; text reason unit; bool canShow
raw:st.C_ExternalEventURL.HasURL*: int index; text reason unit; bool hasURL
raw:st.C_ExternalEventURL.IsNew*: int index; text reason unit; bool isNew
raw:st.C_Flyout.GetFlyoutID*: int index; number flyoutID; text reason unit
raw:st.C_Flyout.GetNumFlyouts*: int index; number numFlyouts; text reason unit
raw:st.C_FogOfWar.GetFogOfWarForMap*: int index; number fogOfWarID; text reason unit
raw:st.C_FogOfWar.GetFogOfWarInfo*: int index; text fogOfWarInfo reason unit
raw:st.C_GamePad.GetActiveDeviceID*: int index; number deviceID; text reason unit
raw:st.C_GamePad.GetAllConfigIDs*: int index; text configIDs reason unit
raw:st.C_GamePad.GetAllDeviceIDs*: int index; text deviceIDs reason unit
raw:st.C_GamePad.GetAllowHoverEventsWithFreeLook*: int index; text reason unit; bool enabled
raw:st.C_GamePad.GetCombinedDeviceID*: int index; number deviceID; text reason unit
raw:st.C_GamePad.GetDeviceMappedState*: int index; text reason state unit
raw:st.C_GamePad.GetDeviceRawState*: int index; text rawState reason unit
raw:st.C_GamePad.GetLedColor*: int index; text color reason unit
raw:st.C_GamePad.GetPowerLevel*: int index; number powerLevel; text reason unit
raw:st.C_GamePad.IsEnabled*: int index; text reason unit; bool enabled
raw:st.C_GameRules.AccountHasSDEnabled*: int index; text reason unit; bool isSDEnabled
raw:st.C_GameRules.DoesGameModeHavePromo*: int index; text reason unit; bool hasPromo
raw:st.C_GameRules.GetActiveGameMode*: int index; text gameMode reason unit
raw:st.C_GameRules.GetCurrentEventRealmQueues*: int index; number eventRealmQueues; text reason unit
raw:st.C_GameRules.GetCurrentGameModeDisplayInfo*: int index; text info reason unit
raw:st.C_GameRules.GetCurrentGameModeRecordID*: int index; number gameModeRecordID; text reason unit
raw:st.C_GameRules.GetDisplayedGameModeRecordIDAtIndex*: int index; number gameModeRecordID; text reason unit
raw:st.C_GameRules.GetForeverExperiencePreset*: int index; number preset; text reason unit
raw:st.C_GameRules.GetGameModeDisplayInfoByRecordID*: int index; text info reason unit
raw:st.C_GameRules.GetGameModeGlueScreenName*: int index; text reason screenName unit
raw:st.C_GameRules.GetGameModePromoGlobalString*: int index; text promoGlobalString reason unit
raw:st.C_GameRules.GetGameRuleAsFloat*: int index; number value; text reason unit
raw:st.C_GameRules.GetGameRuleAsFrameStrata*: int index; text frameStrata reason unit
raw:st.C_GameRules.GetNumDisplayedGameModes*: int index; number numDisplayedGameModes; text reason unit
raw:st.C_GameRules.IsClassAllowedForGameMode*: int index; text reason unit; bool valid
raw:st.C_GameRules.IsGameModeEnabled*: int index; text reason unit; bool enabled
raw:st.C_GameRules.IsGameRuleActive*: int index; text reason unit; bool isActive
raw:st.C_GameRules.IsHardcoreActive*: int index; text reason unit; bool active
raw:st.C_GameRules.IsMultiActionBarVisibilityForced*: int index; text reason unit; bool valid
raw:st.C_GameRules.IsPersonalResourceDisplayEnabled*: int index; text reason unit; bool isPersonalResourceDisplayEnabled
raw:st.C_GameRules.IsPlunderstorm*: int index; text reason unit; bool active
raw:st.C_GameRules.IsSDHDToggleEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_GameRules.IsSelfFoundAllowed*: int index; text reason unit; bool active
raw:st.C_GameRules.IsStandard*: int index; text reason unit; bool active
raw:st.C_GameRules.IsWoWHack*: int index; text reason unit; bool active
raw:st.C_GamepadUI.GetFirstGamepadActionBarStorageSlotIndexForActiveStance*: int index; number activeStanceFirstGamepadStorageSlotIndex; text reason unit
raw:st.C_GamepadUI.GetFirstGamepadActionStorageSlotIndex*: int index; number firstGamepadActionStorageSlotIndex; text reason unit
raw:st.C_GamepadUI.GetFirstGamepadPetActionStorageSlotIndex*: int index; number firstGamepadPetActionStorageSlotID; text reason unit
raw:st.C_GamepadUI.IsValidGamepadActionStorageSlotIndex*: int index; text reason unit; bool isValid
raw:st.C_GamepadUI.IsValidGamepadPossessBarStorageSlotIndex*: int index; text reason unit; bool isValid
raw:st.C_Glue.IsFirstLoadThisSession*: int index; text reason unit; bool IsFirstLoadThisSession
raw:st.C_Glue.IsOnGlueScreen*: int index; text reason unit; bool isOnGlueScreen
raw:st.C_GossipInfo.GetActiveQuests*: int index; text info reason unit
raw:st.C_GossipInfo.GetAvailableQuests*: int index; text info reason unit
raw:st.C_GossipInfo.GetCompletedOptionDescriptionString*: int index; text description reason unit
raw:st.C_GossipInfo.GetCustomGossipDescriptionString*: int index; text description reason unit
raw:st.C_GossipInfo.GetFriendshipReputation*: int index; text reason reputationInfo unit
raw:st.C_GossipInfo.GetFriendshipReputationRanks*: int index; text rankInfo reason unit
raw:st.C_GossipInfo.GetNumActiveQuests*: int index; number numQuests; text reason unit
raw:st.C_GossipInfo.GetNumAvailableQuests*: int index; number numQuests; text reason unit
raw:st.C_GossipInfo.GetOptionUIWidgetSetsAndTypesByOptionID*: int index; text gossipOptionUIWidgetSetsAndTypes reason unit
raw:st.C_GossipInfo.GetOptions*: int index; text info reason unit
raw:st.C_GossipInfo.GetPoiForUiMapID*: int index; number gossipPoiID; text reason unit
raw:st.C_GossipInfo.GetPoiInfo*: int index; text gossipPoiInfo reason unit
raw:st.C_GossipInfo.GetText*: int index; text gossipText reason unit
raw:st.C_GuildBank.IsGuildBankEnabled*: int index; text reason unit; bool enabled
raw:st.C_GuildInfo.AreGuildEventsEnabled*: int index; text reason unit; bool enabled
raw:st.C_GuildInfo.CanEditOfficerNote*: int index; text reason unit; bool canEditOfficerNote
raw:st.C_GuildInfo.CanSpeakInGuildChat*: int index; text reason unit; bool canSpeakInGuildChat
raw:st.C_GuildInfo.CanViewOfficerNote*: int index; text reason unit; bool canViewOfficerNote
raw:st.C_GuildInfo.GetGuildNewsInfo*: int index; text newsInfo reason unit
raw:st.C_GuildInfo.GetGuildTabardInfo*: int index; text reason tabardInfo unit
raw:st.C_GuildInfo.GetPreferredPlaySettings*: int index; number changeCooldownDays lastPreferredDatacenterLocalityChangeDate lastPreferredLocaleChangeDate preferredDatacenterLocalityID preferredLocaleID; text reason unit; bool loaded
raw:st.C_GuildInfo.GetPreferredPlaySettingsFeatures*: int index; text reason unit; bool canChangeDatacenterLocality canChangeLocale
raw:st.C_GuildInfo.IsEncounterGuildNewsEnabled*: int index; text reason unit; bool enabled
raw:st.C_GuildInfo.IsGuildOfficer*: int index; text reason unit; bool isOfficer
raw:st.C_GuildInfo.IsGuildReputationEnabled*: int index; text reason unit; bool enabled
raw:st.C_HeirloomInfo.AreAllCollectionFiltersChecked*: int index; text reason unit; bool areAllCollectionFiltersChecked
raw:st.C_HeirloomInfo.AreAllSourceFiltersChecked*: int index; text reason unit; bool areAllSourceFiltersChecked
raw:st.C_HeirloomInfo.IsHeirloomSourceValid*: int index; text reason unit; bool isHeirloomSourceValid
raw:st.C_HeirloomInfo.IsUsingDefaultFilters*: int index; text reason unit; bool isUsingDefaultFilters
raw:st.C_ImmersiveInteraction.HasImmersiveInteraction*: int index; text reason unit; bool immersiveInteraction
raw:st.C_IncomingSummon.HasIncomingSummon*: int index; text reason unit; bool summon
raw:st.C_InputInterfaceStyle.GetCurrentStyle*: int index; number style; text reason unit
raw:st.C_InstanceEncounter.IsEncounterInProgress*: int index; text reason unit; bool isInProgress
raw:st.C_InstanceEncounter.IsEncounterLimitingResurrections*: int index; text reason unit; bool isLimitingResurrections
raw:st.C_InstanceEncounter.IsEncounterSuppressingRelease*: int index; text reason unit; bool isSuppressingRelease
raw:st.C_InstanceEncounter.ShouldShowTimelineForEncounter*: int index; text reason unit; bool shouldShow
raw:st.C_InstanceLeaver.IsPlayerLeaver*: int index; text reason unit; bool isLeaver
raw:st.C_InterfaceFileManifest.GetInterfaceArtFiles*: int index; text images reason unit
raw:st.C_Intl.GetCurrentLocale*: int index; text reason result unit
raw:st.C_InvasionInfo.AreInvasionsAvailable*: int index; text reason unit; bool areInvasionsAvailable
raw:st.C_InvasionInfo.GetInvasionForUiMapID*: int index; number invasionID; text reason unit
raw:st.C_IslandsQueue.GetIslandDifficultyInfo*: int index; text islandDifficultyInfo reason unit
raw:st.C_IslandsQueue.GetIslandsMaxGroupSize*: int index; number maxGroupSize; text reason unit
raw:st.C_IslandsQueue.GetIslandsWeeklyQuestID*: int index; number questID; text reason unit
raw:st.C_Item.CanBeRefunded*: int index; text reason unit; bool canBeRefunded
raw:st.C_Item.DoesItemContainSpec*: int index; text reason unit; bool result
raw:st.C_Item.DoesItemExistByID*: int index; text reason unit; bool itemExists
raw:st.C_Item.DoesItemMatchSpellItemCondition*: int index; text reason unit; bool matches
raw:st.C_Item.DoesItemMatchTargetEnchantingSpell*: int index; text reason unit; bool matchesTargetEnchantingSpell
raw:st.C_Item.GetAppliedItemTransmogInfo*: int index; text info reason unit
raw:st.C_Item.GetCurrentItemLevel*: int index; number currentItemLevel; text reason unit
raw:st.C_Item.GetDetailedItemLevelInfo*: int index; number actualItemLevel sparseItemLevel; text reason unit; bool previewLevel
raw:st.C_Item.GetItemChildInfo*: int index; text reason result unit
raw:st.C_Item.GetItemClassInfo*: int index; text reason result unit
raw:st.C_Item.GetItemConversionOutputIcon*: int index; number icon; text reason unit
raw:st.C_Item.GetItemCount*: int index; number count; text reason unit
raw:st.C_Item.GetItemCreationContext*: int index; number itemID; text creationContext reason unit
raw:st.C_Item.GetItemFamily*: int index; number result; text reason unit
raw:st.C_Item.GetItemGUID*: int index; text itemGUID reason unit
raw:st.C_Item.GetItemGemID*: int index; number gemID; text reason unit
raw:st.C_Item.GetItemID*: int index; number itemID; text reason unit
raw:st.C_Item.GetItemIDByGUID*: int index; number itemID; text reason unit
raw:st.C_Item.GetItemIDForItemInfo*: int index; number itemID; text reason unit
raw:st.C_Item.GetItemIcon*: int index; number icon; text reason unit
raw:st.C_Item.GetItemIconByID*: int index; number icon; text reason unit
raw:st.C_Item.GetItemInfo*: int index; number bindType classID expansionID itemLevel itemMinLevel itemQuality itemStackCount itemTexture sellPrice setID subclassID; text itemDescription itemEquipLoc itemLink itemName itemSubType itemType reason unit; bool isCraftingReagent
raw:st.C_Item.GetItemInfoInstant*: int index; number classID icon itemID subClassID; text itemEquipLoc itemSubType itemType reason unit
raw:st.C_Item.GetItemInventorySlotInfo*: int index; text reason result unit
raw:st.C_Item.GetItemInventorySlotKey*: int index; text reason result unit
raw:st.C_Item.GetItemInventoryType*: int index; number inventoryType; text reason unit
raw:st.C_Item.GetItemInventoryTypeByID*: int index; number inventoryType; text reason unit
raw:st.C_Item.GetItemLearnTransmogSet*: int index; number setID; text reason unit
raw:st.C_Item.GetItemLink*: int index; text itemLink reason unit
raw:st.C_Item.GetItemLinkByGUID*: int index; text itemLink reason unit
raw:st.C_Item.GetItemLocation*: int index; text itemLocation reason unit
raw:st.C_Item.GetItemMaxStackSize*: int index; number stackSize; text reason unit
raw:st.C_Item.GetItemMaxStackSizeByID*: int index; number stackSize; text reason unit
raw:st.C_Item.GetItemName*: int index; text itemName reason unit
raw:st.C_Item.GetItemNameByID*: int index; text itemName reason unit
raw:st.C_Item.GetItemNumAddedSockets*: int index; number socketCount; text reason unit
raw:st.C_Item.GetItemNumSockets*: int index; number socketCount; text reason unit
raw:st.C_Item.GetItemQuality*: int index; number itemQuality; text reason unit
raw:st.C_Item.GetItemQualityByID*: int index; number itemQuality; text reason unit
raw:st.C_Item.GetItemQualityColor*: int index; number colorRGBB colorRGBG colorRGBR; text qualityString reason unit
raw:st.C_Item.GetItemSetInfo*: int index; text reason result unit
raw:st.C_Item.GetItemSpecInfo*: int index; text reason specTable unit
raw:st.C_Item.GetItemSpell*: int index; number spellID; text reason spellName unit
raw:st.C_Item.GetItemSubClassInfo*: int index; text reason subClassName unit; bool subClassUsesInvType
raw:st.C_Item.GetItemUniqueness*: int index; number limitCategory limitMax; text reason unit
raw:st.C_Item.GetItemUniquenessByID*: int index; number limitCategoryCount limitCategoryID; text limitCategoryName reason unit; bool isUnique
raw:st.C_Item.GetItemUpgradeInfo*: int index; text itemUpgradeInfo reason unit
raw:st.C_Item.GetLimitedCurrencyItemInfo*: int index; number icon maxQuantity quantity totalEarned; text name reason unit
raw:st.C_Item.GetStackCount*: int index; number stackCount; text reason unit
raw:st.C_Item.GetWeaponEnchantInfo*: int index; text enchants reason unit
raw:st.C_Item.IsAnimaItemByID*: int index; text reason unit; bool isAnimaItem
raw:st.C_Item.IsArtifactPowerItem*: int index; text reason unit; bool result
raw:st.C_Item.IsBound*: int index; text reason unit; bool isBound
raw:st.C_Item.IsBoundToAccountUntilEquip*: int index; text reason unit; bool isBoundToAccountUntilEquip
raw:st.C_Item.IsConsumableItem*: int index; text reason unit; bool result
raw:st.C_Item.IsCorruptedItem*: int index; text reason unit; bool result
raw:st.C_Item.IsCosmeticItem*: int index; text reason unit; bool result
raw:st.C_Item.IsCurioItem*: int index; text reason unit; bool result
raw:st.C_Item.IsCurrentItem*: int index; text reason unit; bool result
raw:st.C_Item.IsDecorItem*: int index; text reason unit; bool isDecor
raw:st.C_Item.IsDressableItem*: int index; text reason unit; bool result
raw:st.C_Item.IsDressableItemByID*: int index; text reason unit; bool isDressableItem
raw:st.C_Item.IsEquippableItem*: int index; text reason unit; bool result
raw:st.C_Item.IsEquippedItem*: int index; text reason unit; bool result
raw:st.C_Item.IsHarmfulItem*: int index; text reason unit; bool result
raw:st.C_Item.IsHelpfulItem*: int index; text reason unit; bool result
raw:st.C_Item.IsItemBindToAccount*: int index; text reason unit; bool isItemBindToAccount
raw:st.C_Item.IsItemBindToAccountUntilEquip*: int index; text reason unit; bool isItemBindToAccountUntilEquip
raw:st.C_Item.IsItemConvertibleAndValidForPlayer*: int index; text reason unit; bool isItemConvertibleAndValidForPlayer
raw:st.C_Item.IsItemCorrupted*: int index; text reason unit; bool isCorrupted
raw:st.C_Item.IsItemDataCached*: int index; text reason unit; bool isCached
raw:st.C_Item.IsItemDataCachedByID*: int index; text reason unit; bool isCached
raw:st.C_Item.IsItemGUIDInInventory*: int index; text reason unit; bool valid
raw:st.C_Item.IsItemKeystoneByID*: int index; text reason unit; bool isKeystone
raw:st.C_Item.IsItemSpecificToPlayerClass*: int index; text reason unit; bool isItemSpecificToPlayerClass
raw:st.C_Item.IsLocked*: int index; text reason unit; bool isLocked
raw:st.C_Item.IsRelicItem*: int index; text reason unit; bool result
raw:st.C_Item.ItemHasRange*: int index; text reason unit; bool result
raw:st.C_ItemInteraction.GetChargeInfo*: int index; text chargeInfo reason unit
raw:st.C_ItemInteraction.GetItemInteractionInfo*: int index; text info reason unit
raw:st.C_ItemInteraction.GetItemInteractionSpellId*: int index; number spellId; text reason unit
raw:st.C_ItemSocketInfo.GetCurrUIType*: int index; number uiType; text reason unit
raw:st.C_ItemSocketInfo.GetExistingSocketInfo*: int index; number icon; text name reason unit; bool gemMatchesSocket
raw:st.C_ItemSocketInfo.GetExistingSocketLink*: int index; text existingSocketLink reason unit
raw:st.C_ItemSocketInfo.GetNewSocketInfo*: int index; number icon; text name reason unit; bool gemMatchesSocket
raw:st.C_ItemSocketInfo.GetNewSocketLink*: int index; text newSocketLink reason unit
raw:st.C_ItemSocketInfo.GetNumSockets*: int index; number numSockets; text reason unit
raw:st.C_ItemSocketInfo.GetSocketItemBoundTradeable*: int index; text reason unit; bool socketItemTradeable
raw:st.C_ItemSocketInfo.GetSocketItemInfo*: int index; number icon quality; text name reason unit
raw:st.C_ItemSocketInfo.GetSocketItemRefundable*: int index; text reason unit; bool socketItemRefundable
raw:st.C_ItemSocketInfo.GetSocketTypes*: int index; text reason socketType unit
raw:st.C_ItemSocketInfo.HasBoundGemProposed*: int index; text reason unit; bool hasBoundGemProposed
raw:st.C_ItemUpgrade.GetHighWatermarkForItem*: int index; number accountHighWatermark characterHighWatermark; text reason unit
raw:st.C_ItemUpgrade.GetHighWatermarkSlotForItem*: int index; number itemRedundancySlot; text reason unit
raw:st.C_ItemUpgrade.GetItemHyperlink*: int index; text link reason unit
raw:st.C_ItemUpgrade.GetItemUpgradeCurrentLevel*: int index; number itemLevel; text reason unit; bool isPvpItemLevel
raw:st.C_ItemUpgrade.GetItemUpgradeEffect*: int index; text outBaseEffect outUpgradedEffect reason unit
raw:st.C_ItemUpgrade.GetItemUpgradeItemInfo*: int index; text itemInfo reason unit
raw:st.C_ItemUpgrade.GetNumItemUpgradeEffects*: int index; number numItemUpgradeEffects; text reason unit
raw:st.C_ItemUpgrade.IsItemBound*: int index; text reason unit; bool isBound
raw:st.C_KeyBindings.GetCustomBindingType*: int index; number customBindingType; text reason unit
raw:st.C_KeyBindings.GetTurnStrafeStyle*: int index; number style; text reason unit
raw:st.C_KeyBindings.IsBindingContextActive*: int index; text reason unit; bool isActive
raw:st.C_LFGInfo.AreCrossFactionGroupQueuesAllowed*: int index; text reason unit; bool areCrossFactionGroupQueuesAllowed
raw:st.C_LFGInfo.CanPlayerUseGroupFinder*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.CanPlayerUseLFD*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.CanPlayerUseLFR*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.CanPlayerUsePVP*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.CanPlayerUsePremadeGroup*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.CanPlayerUseScenarioFinder*: int index; text failureReason reason unit; bool canUse
raw:st.C_LFGInfo.DoesActivePartyMeetPremadeLaunchCount*: int index; text reason unit; bool doesActivePartyMeetPremadeLaunchCount
raw:st.C_LFGInfo.DoesCrossFactionQueueRequireFullPremade*: int index; text reason unit; bool doesCrossFactionQueueRequireFullPremade
raw:st.C_LFGInfo.GetActiveLFGDungeonName*: int index; text name reason unit
raw:st.C_LFGInfo.GetAllEntriesForCategory*: int index; text lfgDungeonIDs reason unit
raw:st.C_LFGInfo.GetDungeonInfo*: int index; text dungeonInfo reason unit
raw:st.C_LFGInfo.GetLFDLockStates*: int index; text lockInfo reason unit
raw:st.C_LFGInfo.GetLevelUpInstances*: int index; text instances reason unit
raw:st.C_LFGInfo.GetRoleCheckDifficultyDetails*: int index; number maxLevel; text reason unit; bool isLevelReduced
raw:st.C_LFGInfo.IsGroupFinderEnabled*: int index; text reason unit; bool enabled
raw:st.C_LFGInfo.IsInLFGFollowerDungeon*: int index; text reason unit; bool result
raw:st.C_LFGInfo.IsInMatchmadeRaidWithoutRoleRequirements*: int index; text reason unit; bool result
raw:st.C_LFGInfo.IsLFDEnabled*: int index; text reason unit; bool enabled
raw:st.C_LFGInfo.IsLFGFollowerDungeon*: int index; text reason unit; bool result
raw:st.C_LFGInfo.IsLFREnabled*: int index; text reason unit; bool enabled
raw:st.C_LFGList.CanActiveEntryUseAutoAccept*: int index; text reason unit; bool canUseAutoAccept
raw:st.C_LFGList.CanCreateQuestGroup*: int index; text reason unit; bool canCreate
raw:st.C_LFGList.DoesEntryTitleMatchPrebuiltTitle*: int index; text reason unit; bool matches
raw:st.C_LFGList.GetActiveEntryInfo*: int index; text entryData reason unit
raw:st.C_LFGList.GetActivityFullName*: int index; text fullName reason unit
raw:st.C_LFGList.GetActivityGroupInfo*: int index; number orderIndex; text name reason unit
raw:st.C_LFGList.GetActivityInfoTable*: int index; text activityInfo reason unit
raw:st.C_LFGList.GetAdvancedFilter*: int index; text options reason unit
raw:st.C_LFGList.GetApplicantInfo*: int index; text applicantData reason unit
raw:st.C_LFGList.GetAvailableActivityGroups*: int index; text activityIDs reason unit
raw:st.C_LFGList.GetFilteredSearchResults*: int index; number totalResultsFound; text filteredResults reason unit
raw:st.C_LFGList.GetGroupLeaverCountsByRole*: int index; number damageLeavers healerLeavers tankLeavers; text reason unit
raw:st.C_LFGList.GetLfgCategoryInfo*: int index; text categoryData reason unit
raw:st.C_LFGList.GetOwnedKeystoneActivityAndGroupAndLevel*: int index; number activityID groupID keystoneLevel; text reason unit
raw:st.C_LFGList.GetPremadeGroupFinderStyle*: int index; number style; text reason unit
raw:st.C_LFGList.GetSearchResultInfo*: int index; text reason searchResultData unit
raw:st.C_LFGList.GetSearchResultLeaderInfo*: int index; text leaderInfo reason unit
raw:st.C_LFGList.GetSearchResultPlayerInfo*: int index; text playerInfo reason unit
raw:st.C_LFGList.GetSearchResults*: int index; number totalResultsFound; text reason results unit
raw:st.C_LFGList.HasActiveEntryInfo*: int index; text reason unit; bool hasActiveEntryInfo
raw:st.C_LFGList.HasSearchResultInfo*: int index; text reason unit; bool hasSearchResultInfo
raw:st.C_LFGList.IsCensoredActiveEntryUnresolved*: int index; text reason unit; bool isUnresolved
raw:st.C_LFGList.IsPlayerAuthenticatedForLFG*: int index; text reason unit; bool isAuthenticated
raw:st.C_LFGList.IsPlayerValidForEndgameFieldEdits*: int index; text reason unit; bool isValid
raw:st.C_LFGList.IsPremadeGroupFinderEnabled*: int index; text reason unit; bool enabled
raw:st.C_LFGListRoles.GetRoles*: int index; text reason roles unit
raw:st.C_LFGListRoles.GetSavedRoles*: int index; text reason roles unit
raw:st.C_LegendaryCrafting.GetRuneforgeLegendaryCraftSpellID*: int index; number spellID; text reason unit
raw:st.C_LegendaryCrafting.GetRuneforgeLegendaryCurrencies*: int index; text currencies reason unit
raw:st.C_LegendaryCrafting.GetRuneforgeModifiers*: int index; text modifiedReagentItemIDs reason unit
raw:st.C_LegendaryCrafting.GetRuneforgePowers*: int index; text otherRuneforgePowerIDs primaryRuneforgePowerIDs reason unit
raw:st.C_LegendaryCrafting.GetRuneforgePowersByClassSpecAndCovenant*: int index; text reason runeforgePowerIDs unit
raw:st.C_LevelLink.IsActionLocked*: int index; text reason unit; bool isLocked
raw:st.C_LevelLink.IsSpellLocked*: int index; text reason unit; bool isLocked
raw:st.C_LobbyMatchmakerInfo.GetCurrQueuePlaylistEntry*: int index; text playlistEntry reason unit
raw:st.C_LobbyMatchmakerInfo.GetCurrQueueState*: int index; number queueState; text reason unit
raw:st.C_LobbyMatchmakerInfo.GetQueueFromMainlineEnabled*: int index; text reason unit; bool queueFromMainlineEnabled
raw:st.C_LobbyMatchmakerInfo.IsInQueue*: int index; text reason unit; bool isInQueue
raw:st.C_Loot.GetLootRollDuration*: int index; number duration; text reason unit
raw:st.C_Loot.IsLegacyLootModeEnabled*: int index; text reason unit; bool isLegacyLootModeEnabled
raw:st.C_LootHistory.GetAllEncounterInfos*: int index; text infos reason unit
raw:st.C_LootHistory.GetInfoForEncounter*: int index; text info reason unit
raw:st.C_LootHistory.GetLootHistoryTime*: int index; number time; text reason unit
raw:st.C_LootHistory.GetSortedDropsForEncounter*: int index; text drops reason unit
raw:st.C_LootJournal.GetItemSets*: int index; text itemSets reason unit
raw:st.C_LossOfControl.GetActiveLossOfControlData*: int index; text event reason unit
raw:st.C_LossOfControl.GetActiveLossOfControlDataByUnit*: int index; text event reason unit
raw:st.C_LossOfControl.GetActiveLossOfControlDataCount*: int index; number count; text reason unit
raw:st.C_LossOfControl.GetActiveLossOfControlDataCountByUnit*: int index; number count; text reason unit
raw:st.C_MacOptions.AreOSShortcutsDisabled*: int index; text reason unit; bool osShortcutsDisabled osShortcutsDisabledCVar
raw:st.C_MacOptions.GetGameBundleName*: int index; text reason result unit
raw:st.C_MacOptions.HasNewStyleInputMonitoring*: int index; text reason unit; bool result
raw:st.C_MacOptions.IsInputMonitoringEnabled*: int index; text reason unit; bool result
raw:st.C_MacOptions.IsMicrophoneEnabled*: int index; text reason unit; bool result
raw:st.C_MacOptions.IsUniversalAccessEnabled*: int index; text reason unit; bool result
raw:st.C_Macro.GetMacroName*: int index; text name reason unit
raw:st.C_Macro.GetNumIcons*: int index; number numIcons; text reason unit
raw:st.C_Macro.GetSelectedMacroIcon*: int index; number textureNum; text reason unit
raw:st.C_Mail.CanCheckInbox*: int index; number secondsUntilAllowed; text reason unit; bool canCheckInbox
raw:st.C_Mail.GetCraftingOrderMailInfo*: int index; text info reason unit
raw:st.C_Mail.HasInboxMoney*: int index; text reason unit; bool inboxItemHasMoneyAttached
raw:st.C_Mail.IsCODEnabled*: int index; text reason unit; bool isCODEnabled
raw:st.C_Mail.IsCommandPending*: int index; text reason unit; bool isCommandPending
raw:st.C_MajorFactions.GetMajorFactionIDs*: int index; text majorFactionIDs reason unit
raw:st.C_MajorFactions.GetRenownNPCFactionID*: int index; number renownNPCFactionID; text reason unit
raw:st.C_Map.CanSetUserWaypointOnMap*: int index; text reason unit; bool canSet
raw:st.C_Map.GetAreaInfo*: int index; text name reason unit
raw:st.C_Map.GetBestMapForUnit*: int index; number uiMapID; text reason unit
raw:st.C_Map.GetBountySetIDForMap*: int index; number bountySetID; text reason unit
raw:st.C_Map.GetBountySetMaps*: int index; text mapIDs reason unit
raw:st.C_Map.GetFallbackWorldMapID*: int index; number uiMapID; text reason unit
raw:st.C_Map.GetMapArtBackgroundAtlas*: int index; text atlasName reason unit
raw:st.C_Map.GetMapArtHelpTextPosition*: int index; number position; text reason unit
raw:st.C_Map.GetMapArtID*: int index; number uiMapArtID; text reason unit
raw:st.C_Map.GetMapArtLayerTextures*: int index; text reason textures unit
raw:st.C_Map.GetMapArtLayers*: int index; text layerInfo reason unit
raw:st.C_Map.GetMapArtZoneTextPosition*: int index; number position; text reason unit
raw:st.C_Map.GetMapBannersForMap*: int index; text mapBanners reason unit
raw:st.C_Map.GetMapChildrenInfo*: int index; text info reason unit
raw:st.C_Map.GetMapDisplayInfo*: int index; text reason unit; bool hideIcons
raw:st.C_Map.GetMapGroupID*: int index; number uiMapGroupID; text reason unit
raw:st.C_Map.GetMapGroupMembersInfo*: int index; text info reason unit
raw:st.C_Map.GetMapHighlightPulseInfo*: int index; number fileDataID scrollChildX scrollChildY texturePercentageX texturePercentageY textureX textureY; text atlasID reason unit
raw:st.C_Map.GetMapInfo*: int index; text info reason unit
raw:st.C_Map.GetMapLevels*: int index; number petMaxLevel petMinLevel playerMaxLevel playerMinLevel; text reason unit
raw:st.C_Map.GetMapLinksForMap*: int index; text mapLinks reason unit
raw:st.C_Map.GetMapRectOnMap*: int index; number maxX maxY minX minY; text reason unit
raw:st.C_Map.GetMapWorldSize*: int index; number height width; text reason unit
raw:st.C_Map.GetUserWaypoint*: int index; text point reason unit
raw:st.C_Map.GetUserWaypointHyperlink*: int index; text hyperlink reason unit
raw:st.C_Map.GetUserWaypointPositionForMap*: int index; text mapPosition reason unit
raw:st.C_Map.HasUserWaypoint*: int index; text reason unit; bool hasUserWaypoint
raw:st.C_Map.IsCityMap*: int index; text reason unit; bool isCityMap
raw:st.C_Map.IsMapValidForNavBarDropdown*: int index; text reason unit; bool isValid
raw:st.C_Map.MapHasArt*: int index; text reason unit; bool hasArt
raw:st.C_MerchantFrame.GetBuybackItemID*: int index; number buybackItemID; text reason unit
raw:st.C_MerchantFrame.GetItemInfo*: int index; text info reason unit
raw:st.C_MerchantFrame.GetMerchantCurrencies*: int index; text currencies reason unit
raw:st.C_MerchantFrame.GetNumJunkItems*: int index; number numJunkItems; text reason unit
raw:st.C_MerchantFrame.IsMerchantItemRefundable*: int index; text reason unit; bool refundable
raw:st.C_MerchantFrame.IsSellAllJunkEnabled*: int index; text reason unit; bool enabled
raw:st.C_Minimap.CanTrackBattlePets*: int index; text reason unit; bool CanTrackBattlePets
raw:st.C_Minimap.GetDefaultTrackingValue*: int index; text reason unit; bool defaultValue
raw:st.C_Minimap.GetDrawGroundTextures*: int index; text reason unit; bool draw
raw:st.C_Minimap.GetNumQuestPOIWorldEffects*: int index; number worldEffectCount; text reason unit
raw:st.C_Minimap.GetNumTrackingTypes*: int index; number numTrackingTypes; text reason unit
raw:st.C_Minimap.GetPOITextureCoords*: int index; number textureCoordsW textureCoordsX textureCoordsY textureCoordsZ; text reason unit
raw:st.C_Minimap.GetTrackingFilter*: int index; text reason trackingType unit
raw:st.C_Minimap.GetTrackingInfo*: int index; text reason trackingInfo unit
raw:st.C_Minimap.GetUiMapID*: int index; number uiMapID; text reason unit
raw:st.C_Minimap.GetViewRadius*: int index; number yards; text reason unit
raw:st.C_Minimap.IsFilteredOut*: int index; text reason unit; bool isFiltered
raw:st.C_Minimap.IsInsideQuestBlob*: int index; text reason unit; bool isInside
raw:st.C_Minimap.IsRotateMinimapIgnored*: int index; text reason unit; bool isIgnored
raw:st.C_Minimap.IsTrackingAccountCompletedQuests*: int index; text reason unit; bool IsTrackingAccountCompletedQuests
raw:st.C_Minimap.IsTrackingBattlePets*: int index; text reason unit; bool isTrackingBattlePets
raw:st.C_Minimap.IsTrackingHiddenQuests*: int index; text reason unit; bool isTrackingHiddenQuests
raw:st.C_Minimap.ShouldUseHybridMinimap*: int index; text reason unit; bool shouldUse
raw:st.C_ModelInfo.GetModelSceneActorDisplayInfoByID*: int index; text actorDisplayInfo reason unit
raw:st.C_ModelInfo.GetModelSceneActorInfoByID*: int index; text actorInfo reason unit
raw:st.C_ModelInfo.GetModelSceneCameraInfoByID*: int index; text modelSceneCameraInfo reason unit
raw:st.C_ModelInfo.GetModelSceneInfoByID*: int index; number flags modelSceneType; text modelActorsIDs modelCameraIDs reason unit
raw:st.C_ModifiedInstance.GetModifiedInstanceInfoFromMapID*: int index; text info reason unit
raw:st.C_MountJournal.AreMountEquipmentEffectsSuppressed*: int index; text reason unit; bool areEffectsSuppressed
raw:st.C_MountJournal.GetAllCreatureDisplayIDsForMountID*: int index; text creatureDisplayIDs reason unit
raw:st.C_MountJournal.GetAppliedMountEquipmentID*: int index; number itemID; text reason unit
raw:st.C_MountJournal.GetCollectedDragonridingMounts*: int index; text mountIDs reason unit
raw:st.C_MountJournal.GetCollectedFilterSetting*: int index; text reason unit; bool isChecked
raw:st.C_MountJournal.GetDisplayedMountAllCreatureDisplayInfo*: int index; text allDisplayInfo reason unit
raw:st.C_MountJournal.GetDisplayedMountID*: int index; number mountID; text reason unit
raw:st.C_MountJournal.GetDisplayedMountInfo*: int index; number faction icon mountID sourceType spellID; text name reason unit; bool isActive isCollected isFactionSpecific isFavorite isSteadyFlight isUsable shouldHideOnChar
raw:st.C_MountJournal.GetDisplayedMountInfoExtra*: int index; number animID creatureDisplayInfoID mountTypeID spellVisualKitID uiModelSceneID; text description reason source unit; bool disablePlayerMountPreview isSelfMount
raw:st.C_MountJournal.GetDynamicFlightModeSpellID*: int index; number spellID; text reason unit
raw:st.C_MountJournal.GetIsFavorite*: int index; text reason unit; bool canSetFavorite isFavorite
raw:st.C_MountJournal.GetMountAllCreatureDisplayInfoByID*: int index; text allDisplayInfo reason unit
raw:st.C_MountJournal.GetMountEquipmentUnlockLevel*: int index; number level; text reason unit
raw:st.C_MountJournal.GetMountFromItem*: int index; number mountID; text reason unit
raw:st.C_MountJournal.GetMountFromSpell*: int index; number mountID; text reason unit
raw:st.C_MountJournal.GetMountIDs*: int index; text mountIDs reason unit
raw:st.C_MountJournal.GetMountInfoByID*: int index; number faction icon mountID sourceType spellID; text name reason unit; bool isActive isCollected isFactionSpecific isFavorite isSteadyFlight isUsable shouldHideOnChar
raw:st.C_MountJournal.GetMountInfoExtraByID*: int index; number animID creatureDisplayInfoID mountTypeID spellVisualKitID uiModelSceneID; text description reason source unit; bool disablePlayerMountPreview isSelfMount
raw:st.C_MountJournal.GetMountLink*: int index; text mountCreatureDisplayInfoLink reason unit
raw:st.C_MountJournal.GetNumDisplayedMounts*: int index; number numMounts; text reason unit
raw:st.C_MountJournal.GetNumMounts*: int index; number numMounts; text reason unit
raw:st.C_MountJournal.GetNumMountsNeedingFanfare*: int index; number numMountsNeedingFanfare; text reason unit
raw:st.C_MountJournal.HasDisplayableMount*: int index; text reason unit; bool hasMount
raw:st.C_MountJournal.IsDragonridingUnlocked*: int index; text reason unit; bool isUnlocked
raw:st.C_MountJournal.IsMountEquipmentApplied*: int index; text reason unit; bool isApplied
raw:st.C_MountJournal.IsSourceChecked*: int index; text reason unit; bool isChecked
raw:st.C_MountJournal.IsTypeChecked*: int index; text reason unit; bool isChecked
raw:st.C_MountJournal.IsUsingDefaultFilters*: int index; text reason unit; bool isUsingDefaultFilters
raw:st.C_MountJournal.IsValidSourceFilter*: int index; text reason unit; bool isValid
raw:st.C_MountJournal.IsValidTypeFilter*: int index; text reason unit; bool isValid
raw:st.C_NamePlate.GetNamePlateSize*: int index; text height reason unit width
raw:st.C_NamePlate.GetNamePlates*: int index; text nameplates reason unit
raw:st.C_NamePlateManager.GetNamePlateHitTestInsets*: int index; text bottom left reason right top unit
raw:st.C_Navigation.GetNextWaypointForMap*: int index; number x y; text reason unit waypointDescription
raw:st.C_Navigation.GetTargetState*: int index; number state; text reason unit
raw:st.C_NewItems.IsNewItem*: int index; text reason unit; bool isNew
raw:st.C_PaperDollInfo.CanAutoEquipCursorItem*: int index; text reason unit; bool canAutoEquip
raw:st.C_PaperDollInfo.CursorCanGoInSlot*: int index; text reason unit; bool canOccupySlot
raw:st.C_PaperDollInfo.GetInspectGuildInfo*: int index; number achievementPoints numMembers; text guildName realmName reason unit
raw:st.C_PaperDollInfo.GetInspectItemLevel*: int index; number equippedItemLevel; text reason unit
raw:st.C_PaperDollInfo.GetInspectRatedBGBlitzData*: int index; text ratedBGBlitzData reason unit
raw:st.C_PaperDollInfo.GetInspectRatedBGData*: int index; text ratedBGData reason unit
raw:st.C_PaperDollInfo.GetInspectRatedSoloShuffleData*: int index; text ratedSoloShuffleData reason unit
raw:st.C_PaperDollInfo.GetInventorySlotInfo*: int index; number invSlot slotTexture; text reason unit; bool checkRelic
raw:st.C_PaperDollInfo.GetInventorySlotInfoForInvSlot*: int index; number invSlot slotTexture; text reason slotName unit; bool checkRelic
raw:st.C_PaperDollInfo.GetMinItemLevel*: int index; number minItemLevel; text reason unit
raw:st.C_PaperDollInfo.GetStaggerPercentage*: int index; number stagger staggerAgainstTarget; text reason unit
raw:st.C_PaperDollInfo.GetTemporaryEnchantmentInfo*: int index; text enchantInfo reason unit
raw:st.C_PaperDollInfo.IsInventorySlotEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_PaperDollInfo.IsRangedSlotShown*: int index; text reason unit; bool isShown
raw:st.C_PaperDollInfo.OffhandHasShield*: int index; text reason unit; bool offhandHasShield
raw:st.C_PaperDollInfo.OffhandHasWeapon*: int index; text reason unit; bool offhandHasWeapon
raw:st.C_PartyInfo.CanFormCrossFactionParties*: int index; text reason unit; bool canFormCrossFactionParties
raw:st.C_PartyInfo.CanInvite*: int index; text reason unit; bool allowedToInvite
raw:st.C_PartyInfo.CanStartInstanceAbandonVote*: int index; text reason unit; bool canStart
raw:st.C_PartyInfo.GetActiveCategories*: int index; text categories reason unit
raw:st.C_PartyInfo.GetAvailableLootMethods*: int index; text methods reason unit
raw:st.C_PartyInfo.GetInstanceAbandonShutdownTime*: int index; number durationSeconds timeLeftSeconds; text reason unit
raw:st.C_PartyInfo.GetInstanceAbandonVoteRequirements*: int index; number keystoneOwnerVoteWeight votesRequired; text reason unit
raw:st.C_PartyInfo.GetInstanceAbandonVoteResponse*: int index; text reason unit; bool response
raw:st.C_PartyInfo.GetInstanceAbandonVoteTime*: int index; number durationSeconds timeLeftSeconds; text reason unit
raw:st.C_PartyInfo.GetLootMethod*: int index; number masterLootPartyID masterLooterRaidID method; text reason unit
raw:st.C_PartyInfo.GetLootMethodStyle*: int index; number methodStyle; text reason unit
raw:st.C_PartyInfo.GetMinItemLevel*: int index; number minItemLevel; text playerNameWithLowestItemLevel reason unit
raw:st.C_PartyInfo.GetMinLevel*: int index; number minLevel; text reason unit
raw:st.C_PartyInfo.GetNumInstanceAbandonGroupVoteResponses*: int index; number count; text reason unit
raw:st.C_PartyInfo.GetRestrictPings*: int index; number restrictTo; text reason unit
raw:st.C_PartyInfo.IsChallengeModeActive*: int index; text reason unit; bool active
raw:st.C_PartyInfo.IsChallengeModeKeystoneOwner*: int index; text reason unit; bool isKeystoneOwner
raw:st.C_PartyInfo.IsCrossFactionParty*: int index; text reason unit; bool isCrossFactionParty
raw:st.C_PartyInfo.IsDelveComplete*: int index; text reason unit; bool isDelveComplete
raw:st.C_PartyInfo.IsDelveInProgress*: int index; text reason unit; bool isDelveComplete
raw:st.C_PartyInfo.IsGUIDInGroup*: int index; text reason unit; bool isInGroup
raw:st.C_PartyInfo.IsLootMethodAvailable*: int index; text reason unit; bool available
raw:st.C_PartyInfo.IsPartyFull*: int index; text reason unit; bool isFull
raw:st.C_PartyInfo.IsPartyInJailersTower*: int index; text reason unit; bool isPartyInJailersTower
raw:st.C_PartyInfo.IsPartyWalkIn*: int index; text reason unit; bool isPartyWalkIn
raw:st.C_PartyInfo.IsRaidListEnabled*: int index; text reason unit; bool isRaidListEnabled
raw:st.C_PartyInfo.IsRaidListSupported*: int index; text reason unit; bool isRaidListSupported
raw:st.C_PartyPose.GetPartyPoseInfoByID*: int index; text info reason unit
raw:st.C_PartyPose.GetPartyPoseInfoByMapID*: int index; text info reason unit
raw:st.C_PetInfo.CanPetEatItem*: int index; text reason unit; bool canEat
raw:st.C_PetInfo.GetPetFoodTypes*: int index; text foodTypes reason unit
raw:st.C_PetInfo.GetPetHappiness*: int index; number damagePercentage happiness loyaltyRate; text reason unit
raw:st.C_PetInfo.GetPetLoyalty*: int index; text loyaltyName reason unit
raw:st.C_PetInfo.GetPetTalentTree*: int index; text reason talentTreeName unit
raw:st.C_PetInfo.GetPetTamersForMap*: int index; text petTamers reason unit
raw:st.C_PetInfo.GetPetTrainingPoints*: int index; number totalPoints usedPoints; text reason unit
raw:st.C_PetInfo.GetPetUIModelSceneID*: int index; number modelSceneID; text reason unit
raw:st.C_PetInfo.GetSpellForPetAction*: int index; number spellID; text reason unit
raw:st.C_PetInfo.IsPetActionPassive*: int index; text reason unit; bool isPassive
raw:st.C_PetInfo.IsPetOrderMoveToPending*: int index; text reason unit; bool isPetOrderMoveToPending
raw:st.C_PetJournal.GetNonBattlePetLinkByIndex*: int index; text link reason unit
raw:st.C_PetJournal.GetOwnedPetIDs*: int index; text ownedPetIDs reason unit
raw:st.C_PetJournal.GetPetLoadOutInfo*: int index; number ability1ID ability2ID ability3ID; text petID reason unit; bool locked
raw:st.C_PetJournal.GetSearchFilter*: int index; text filterText reason unit
raw:st.C_PetJournal.HasFavoritePets*: int index; text reason unit; bool hasFavorites
raw:st.C_PetJournal.IsUsingDefaultFilters*: int index; text reason unit; bool isUsingDefaultFilters
raw:st.C_Ping.GetDefaultPingOptions*: int index; text pingTypes reason unit
raw:st.C_Ping.GetTextureKitForType*: int index; text reason uiTextureKitID unit
raw:st.C_Ping.IsPingSystemEnabled*: int index; text reason unit; bool isEnabled
raw:st.C_PlayerChoice.GetCurrentPlayerChoiceInfo*: int index; text choiceInfo reason unit
raw:st.C_PlayerChoice.GetNumRerolls*: int index; number numRerolls; text reason unit
raw:st.C_PlayerChoice.IsWaitingForPlayerChoiceResponse*: int index; text reason unit; bool isWaitingForResponse
raw:st.C_PlayerInfo.CanPlayerUseAreaLoot*: int index; text reason unit; bool canUseAreaLoot
raw:st.C_PlayerInfo.CanPlayerUseMountEquipment*: int index; text failureReason reason unit; bool canUseMountEquipment
raw:st.C_PlayerInfo.CanUseItem*: int index; text reason unit; bool isUseable
raw:st.C_PlayerInfo.GetAlternateFormInfo*: int index; text reason unit; bool hasAlternateForm inAlternateForm
raw:st.C_PlayerInfo.GetClass*: int index; number classID; text classFilename className reason unit
raw:st.C_PlayerInfo.GetContentDifficultyCreatureForPlayer*: int index; number difficulty; text reason unit
raw:st.C_PlayerInfo.GetContentDifficultyQuestForPlayer*: int index; number difficulty; text reason unit
raw:st.C_PlayerInfo.GetDisplayID*: int index; number displayID; text reason unit
raw:st.C_PlayerInfo.GetGlidingInfo*: int index; number forwardSpeed; text reason unit; bool canGlide isGliding
raw:st.C_PlayerInfo.GetInstancesUnlockedAtLevel*: int index; text dungeonID reason unit
raw:st.C_PlayerInfo.GetName*: int index; text name reason unit
raw:st.C_PlayerInfo.GetNativeDisplayID*: int index; number nativeDisplayID; text reason unit
raw:st.C_PlayerInfo.GetPetStableCreatureDisplayInfoID*: int index; number creatureDisplayInfoID; text reason unit
raw:st.C_PlayerInfo.GetPlayerCharacterData*: int index; text characterData reason unit
raw:st.C_PlayerInfo.GetRace*: int index; number raceID; text reason unit
raw:st.C_PlayerInfo.GetSex*: int index; number sex; text reason unit
raw:st.C_PlayerInfo.HasAccountInventoryLock*: int index; text reason unit; bool hasAccountInventoryLock
raw:st.C_PlayerInfo.HasVisibleInvSlot*: int index; text reason unit; bool isVisible
raw:st.C_PlayerInfo.IsAccountBankEnabled*: int index; text reason unit; bool isAccountBankEnabled
raw:st.C_PlayerInfo.IsCharacterBankEnabled*: int index; text reason unit; bool isCharacterBankEnabled
raw:st.C_PlayerInfo.IsConnected*: int index; text reason unit; bool isConnected
raw:st.C_PlayerInfo.IsDisplayRaceNative*: int index; text reason unit; bool isDisplayRaceNative
raw:st.C_PlayerInfo.IsMirrorImage*: int index; text reason unit; bool isMirrorImage
raw:st.C_PlayerInfo.IsPlayerEligibleForNPE*: int index; text failureReason reason unit; bool isEligible
raw:st.C_PlayerInfo.IsPlayerEligibleForNPEv2*: int index; text failureReason reason unit; bool isEligible
raw:st.C_PlayerInfo.IsPlayerInRPE*: int index; text reason unit; bool isInRPE
raw:st.C_PlayerInfo.IsPlayerNPERestricted*: int index; text reason unit; bool isRestricted
raw:st.C_PlayerInfo.IsReturningCharacter*: int index; text reason unit; bool isReturning
raw:st.C_PlayerInfo.IsSelfFoundActive*: int index; text reason unit; bool active
raw:st.C_PlayerInfo.IsTradingPostAvailable*: int index; text reason unit; bool isAvailable
raw:st.C_PlayerInfo.IsTravelersLogAvailable*: int index; text reason unit; bool isAvailable
raw:st.C_PlayerInfo.IsTutorialsTabAvailable*: int index; text reason unit; bool isAvailable
raw:st.C_PlayerInfo.IsXPUserDisabled*: int index; text reason unit; bool isDisabled
raw:st.C_PlayerInfo.ShouldDisplaySurname*: int index; text reason unit; bool display
raw:st.C_PlayerInfo.UnitIsSameServer*: int index; text reason unit; bool unitIsSameServer
raw:st.C_PlayerInteractionManager.IsInteractingWithNpcOfType*: int index; text reason unit; bool interacting
raw:st.C_PlayerInteractionManager.IsReplacingUnit*: int index; text reason unit; bool replacing
raw:st.C_PlayerInteractionManager.IsValidNPCInteraction*: int index; text reason unit; bool isValidInteraction
raw:st.C_PlayerMentorship.GetMentorLevelRequirement*: int index; number level; text reason unit
raw:st.C_PlayerMentorship.GetMentorRequirements*: int index; number optionalCompleteAtLeastCount; text achievementIDs optionalAchievementIDs reason unit
raw:st.C_PlayerMentorship.IsActivePlayerConsideredNewcomer*: int index; text reason unit; bool isConsideredNewcomer
raw:st.C_PlayerMentorship.IsMentorRestricted*: int index; text reason unit; bool isRestricted
raw:st.C_ProfSpecs.GetDefaultSpecSkillLine*: int index; number defaultSpecSkillLine; text reason unit
raw:st.C_ProfSpecs.GetNewSpecReminderProfName*: int index; text profName reason unit
raw:st.C_ProfSpecs.GetSpecTabInfo*: int index; text reason specTabInfo unit
raw:st.C_ProfSpecs.ShouldShowPointsReminder*: int index; text reason unit; bool showReminder
raw:st.C_ProfSpecs.ShouldShowSpecTab*: int index; text reason unit; bool showSpecTab
raw:st.C_PvP.ArePvpTalentsUnlocked*: int index; text reason unit; bool arePvpTalentsUnlocked
raw:st.C_PvP.AreTrainingGroundsEnabled*: int index; text reason unit; bool areTrainingGroundsEnabled
raw:st.C_PvP.CanDisplayDeaths*: int index; text reason unit; bool canDisplay
raw:st.C_PvP.CanDisplayHonorableKills*: int index; text reason unit; bool canDisplay
raw:st.C_PvP.CanPlayerUseRatedPVPUI*: int index; text failureReason reason unit; bool canUse
raw:st.C_PvP.CanPlayerUseTrainingGroundsUI*: int index; text failureReason reason unit; bool canUseTrainingGroundsUI
raw:st.C_PvP.CanSurrenderArena*: int index; text reason unit; bool CanSurrenderArena
raw:st.C_PvP.CanToggleWarModeInArea*: int index; text reason unit; bool canTogglePvPInArea
raw:st.C_PvP.DoesMatchOutcomeAffectRating*: int index; text reason unit; bool doesAffect
raw:st.C_PvP.GetActiveBrawlInfo*: int index; text brawlInfo reason unit
raw:st.C_PvP.GetActiveMatchBracket*: int index; number bracket; text reason unit
raw:st.C_PvP.GetActiveMatchDuration*: int index; number seconds; text reason unit
raw:st.C_PvP.GetActiveMatchState*: int index; number state; text reason unit
raw:st.C_PvP.GetActiveMatchWinner*: int index; number winner; text reason unit
raw:st.C_PvP.GetArenaOpponentSpec*: int index; number gender specializationID; text reason unit
raw:st.C_PvP.GetArenaRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetArenaSkirmishRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetAvailableBrawlInfo*: int index; text brawlInfo reason unit
raw:st.C_PvP.GetBattlefieldFlagPosition*: int index; number flagTexture uiPosx uiPosy; text reason unit
raw:st.C_PvP.GetBattlefieldVehicleInfo*: int index; text info reason unit
raw:st.C_PvP.GetBattlefieldVehicles*: int index; text reason unit vehicles
raw:st.C_PvP.GetBattlegroundInfo*: int index; text battlegroundInfo reason unit
raw:st.C_PvP.GetBrawlSoloRBGMinItemLevel*: int index; number minItemLevel; text reason unit
raw:st.C_PvP.GetCustomVictoryStatID*: int index; number statID; text reason unit
raw:st.C_PvP.GetHolidayBGInfo*: int index; text info reason unit
raw:st.C_PvP.GetHolidayBGLossRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetHolidayBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetHonorRewardInfo*: int index; text info reason unit
raw:st.C_PvP.GetLevelUpBattlegrounds*: int index; text battlefields reason unit
raw:st.C_PvP.GetLocklistMap*: int index; number mapID; text reason unit
raw:st.C_PvP.GetLocklistMapName*: int index; text mapName reason unit
raw:st.C_PvP.GetMatchPVPStatColumns*: int index; text columns reason unit
raw:st.C_PvP.GetNextHonorLevelForReward*: int index; number nextHonorLevelWithReward; text reason unit
raw:st.C_PvP.GetOutdoorPvPWaitTime*: int index; number pvpWaitTime; text reason unit
raw:st.C_PvP.GetPVPActiveMatchPersonalRatedInfo*: int index; text info reason unit
raw:st.C_PvP.GetPVPActiveRatedMatchDeserterPenalty*: int index; text deserterPenalty reason unit
raw:st.C_PvP.GetPVPSeasonRewardAchievementID*: int index; number achievementID; text reason unit
raw:st.C_PvP.GetPersonalRatedBGBlitzSpecStats*: int index; text reason specStats unit
raw:st.C_PvP.GetPersonalRatedSoloShuffleSpecStats*: int index; text reason specStats unit
raw:st.C_PvP.GetPostMatchCurrencyRewards*: int index; text reason rewards unit
raw:st.C_PvP.GetPostMatchItemRewards*: int index; text reason rewards unit
raw:st.C_PvP.GetPvpTalentsUnlockedLevel*: int index; number unlockLevel; text reason unit
raw:st.C_PvP.GetRandomBGInfo*: int index; text info reason unit
raw:st.C_PvP.GetRandomBGLossRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRandomBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRandomEpicBGInfo*: int index; text info reason unit
raw:st.C_PvP.GetRandomEpicBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRandomTrainingGroundArenaRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRandomTrainingGroundBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRatedBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRatedSoloRBGMinItemLevel*: int index; number minItemLevel; text reason unit
raw:st.C_PvP.GetRatedSoloRBGRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetRatedSoloShuffleMinItemLevel*: int index; number minItemLevel; text reason unit
raw:st.C_PvP.GetRatedSoloShuffleRewards*: int index; number experience honor; text currencyRewards itemRewards reason roleShortageBonus unit
raw:st.C_PvP.GetScoreInfo*: int index; text info reason unit
raw:st.C_PvP.GetSeasonBestInfo*: int index; number nextTierID tierID; text reason unit
raw:st.C_PvP.GetSelectedBattlefieldIndex*: int index; text reason unit
raw:st.C_PvP.GetSkirmishInfo*: int index; text battlemasterListInfo reason unit
raw:st.C_PvP.GetSpecialEventBrawlInfo*: int index; text brawlInfo reason unit
raw:st.C_PvP.GetTeamInfo*: int index; text info reason unit
raw:st.C_PvP.GetTrainingGrounds*: int index; text reason trainingGrounds unit
raw:st.C_PvP.GetUIDisplaySeason*: int index; number uiDisplaySeason; text reason unit
raw:st.C_PvP.GetWarModeRewardBonus*: int index; number rewardBonus; text reason unit
raw:st.C_PvP.GetWarModeRewardBonusDefault*: int index; number defaultBonus; text reason unit
raw:st.C_PvP.GetWeeklyChestInfo*: int index; number pvpTierMaxFromWins; text reason unit; bool lastWeekRewardAchieved lastWeekRewardClaimed rewardAchieved
raw:st.C_PvP.GetWorldPVPAreaInfo*: int index; text info reason unit
raw:st.C_PvP.GetWorldPvPWaitTime*: int index; number pvpWaitTime; text reason unit
raw:st.C_PvP.GetZonePVPInfo*: int index; text factionName pvpType reason unit; bool isSubZonePvP
raw:st.C_PvP.HasArenaSkirmishWinToday*: int index; text reason unit; bool hasArenaSkirmishWinToday
raw:st.C_PvP.HasMatchStarted*: int index; text reason unit; bool hasStarted
raw:st.C_PvP.HasRandomTrainingGroundArenaWinToday*: int index; text reason unit; bool hasRandomTrainingGroundArenaWinToday
raw:st.C_PvP.HasRandomTrainingGroundBGWinToday*: int index; text reason unit; bool hasRandomTrainingGroundBGWinToday
raw:st.C_PvP.IsActiveBattlefield*: int index; text reason unit; bool isActiveBattlefield
raw:st.C_PvP.IsActiveMatchRegistered*: int index; text reason unit; bool registered
raw:st.C_PvP.IsArena*: int index; text reason unit; bool isArena
raw:st.C_PvP.IsBattleground*: int index; text reason unit; bool isBattleground
raw:st.C_PvP.IsBattlegroundEnlistmentBonusActive*: int index; text reason unit; bool battlegroundActive brawlActive
raw:st.C_PvP.IsBrawlSoloRBG*: int index; text reason unit; bool isBrawlSoloRBG
raw:st.C_PvP.IsBrawlSoloShuffle*: int index; text reason unit; bool isBrawlSoloShuffle
raw:st.C_PvP.IsInBrawl*: int index; text reason unit; bool isInBrawl
raw:st.C_PvP.IsInRatedMatchWithDeserterPenalty*: int index; text reason unit; bool isInRatedMatchWithDeserterPenalty
raw:st.C_PvP.IsMatchActive*: int index; text reason unit; bool isActive
raw:st.C_PvP.IsMatchComplete*: int index; text reason unit; bool isComplete
raw:st.C_PvP.IsMatchConsideredArena*: int index; text reason unit; bool asArena
raw:st.C_PvP.IsMatchFactional*: int index; text reason unit; bool isFactional
raw:st.C_PvP.IsPVPMap*: int index; text reason unit; bool isPVPMap
raw:st.C_PvP.IsRatedArena*: int index; text reason unit; bool isRatedArena
raw:st.C_PvP.IsRatedBattleground*: int index; text reason unit; bool isRatedBattleground
raw:st.C_PvP.IsRatedMap*: int index; text reason unit; bool isRatedMap
raw:st.C_PvP.IsRatedSoloRBG*: int index; text reason unit; bool isRatedSoloRBG
raw:st.C_PvP.IsRatedSoloShuffle*: int index; text reason unit; bool isRatedSoloShuffle
raw:st.C_PvP.IsSoloRBG*: int index; text reason unit; bool isSoloRBG
raw:st.C_PvP.IsSoloShuffle*: int index; text reason unit; bool isSoloShuffle
raw:st.C_PvP.IsSubZonePVPPOI*: int index; text reason unit; bool result
raw:st.C_PvP.IsWarModeActive*: int index; text reason unit; bool warModeActive
raw:st.C_PvP.IsWarModeDesired*: int index; text reason unit; bool warModeDesired
raw:st.C_PvP.IsWarModeFeatureEnabled*: int index; text reason unit; bool warModeEnabled
raw:st.C_QuestChoice.GetQuestChoiceInfo*: int index; number choiceID numOptions; text questionText reason unit
raw:st.C_QuestChoice.GetQuestChoiceOptionInfo*: int index; number iconID responseID; text answer description reason unit
raw:st.C_QuestChoice.GetQuestChoiceRewardCurrency*: int index; number currencyID iconID quantity; text reason unit
raw:st.C_QuestChoice.GetQuestChoiceRewardFaction*: int index; number factionID quantity; text reason unit
raw:st.C_QuestChoice.GetQuestChoiceRewardInfo*: int index; number money numCurrencies numFactions numItemChoices numItems skillLineID skillPointCount xp; text reason title unit
raw:st.C_QuestChoice.GetQuestChoiceRewardItem*: int index; number iconID itemID quantity; text name reason unit
raw:st.C_QuestInfoSystem.GetQuestClassification*: int index; number classification; text reason unit
raw:st.C_QuestInfoSystem.GetQuestHasShortExpirationWarning*: int index; text reason unit; bool hasShortExpirationWarning
raw:st.C_QuestInfoSystem.GetQuestLogRewardFavor*: int index; number amount; text reason unit
raw:st.C_QuestInfoSystem.GetQuestRewardCurrencies*: int index; text questRewardCurrencyInfo reason unit
raw:st.C_QuestInfoSystem.GetQuestRewardSpellInfo*: int index; text info reason unit
raw:st.C_QuestInfoSystem.GetQuestRewardSpells*: int index; text reason spellIDs unit
raw:st.C_QuestInfoSystem.GetQuestShouldToastCompletion*: int index; text reason unit; bool shouldToast
raw:st.C_QuestInfoSystem.HasQuestRewardCurrencies*: int index; text reason unit; bool hasQuestRewardCurrencies
raw:st.C_QuestInfoSystem.HasQuestRewardSpells*: int index; text reason unit; bool hasRewardSpells
raw:st.C_QuestLine.GetAvailableQuestLines*: int index; text questLines reason unit
raw:st.C_QuestLine.GetForceVisibleQuests*: int index; text questIDs reason unit
raw:st.C_QuestLine.GetQuestLineInfo*: int index; text questLineInfo reason unit
raw:st.C_QuestLine.GetQuestLineQuests*: int index; text questIDs reason unit
raw:st.C_QuestLine.IsComplete*: int index; text reason unit; bool isComplete
raw:st.C_QuestLog.CanAbandonQuest*: int index; text reason unit; bool canAbandon
raw:st.C_QuestLog.DoesQuestAwardReputationWithFaction*: int index; text reason unit; bool awardsReputation
raw:st.C_QuestLog.GetAbandonQuest*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetAbandonQuestItems*: int index; text itemIDs reason unit
raw:st.C_QuestLog.GetActivePreyQuest*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetActiveThreatMaps*: int index; text reason uiMapIDs unit
raw:st.C_QuestLog.GetAllCompletedQuestIDs*: int index; text quests reason unit
raw:st.C_QuestLog.GetBountiesForMapID*: int index; text bounties reason unit
raw:st.C_QuestLog.GetBountySetInfoForMapID*: int index; number bountySetID displayLocation lockQuestID; text reason unit; bool isActivitySet
raw:st.C_QuestLog.GetHeaderIndexForQuest*: int index; text reason unit
raw:st.C_QuestLog.GetInfo*: int index; text info reason unit
raw:st.C_QuestLog.GetLogIndexForQuestID*: int index; number questLogIndex; text reason unit
raw:st.C_QuestLog.GetMapForQuestPOIs*: int index; number uiMapID; text reason unit
raw:st.C_QuestLog.GetMaxNumQuests*: int index; number maxNumQuests; text reason unit
raw:st.C_QuestLog.GetMaxNumQuestsCanAccept*: int index; number maxNumQuestsCanAccept; text reason unit
raw:st.C_QuestLog.GetNextWaypoint*: int index; number mapID x y; text reason unit
raw:st.C_QuestLog.GetNextWaypointForMap*: int index; number x y; text reason unit
raw:st.C_QuestLog.GetNextWaypointText*: int index; text reason unit waypointText
raw:st.C_QuestLog.GetNumQuestLogEntries*: int index; number numQuests numShownEntries; text reason unit
raw:st.C_QuestLog.GetNumQuestObjectives*: int index; number leaderboardCount; text reason unit
raw:st.C_QuestLog.GetNumQuestWatches*: int index; number numQuestWatches; text reason unit
raw:st.C_QuestLog.GetNumWorldQuestWatches*: int index; number numQuestWatches; text reason unit
raw:st.C_QuestLog.GetQuestAdditionalHighlights*: int index; number uiMapID; text reason unit; bool dungeons treasures worldQuests worldQuestsElite
raw:st.C_QuestLog.GetQuestDetailsTheme*: int index; text reason theme unit
raw:st.C_QuestLog.GetQuestDifficultyLevel*: int index; number level; text reason unit
raw:st.C_QuestLog.GetQuestIDForLogIndex*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetQuestIDForQuestWatchIndex*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetQuestIDForWorldQuestWatchIndex*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetQuestInfo*: int index; text reason title unit
raw:st.C_QuestLog.GetQuestLogMajorFactionReputationRewards*: int index; text reason reputationRewards unit
raw:st.C_QuestLog.GetQuestLogPortraitGiver*: int index; number portraitGiver portraitGiverModelSceneID portraitGiverMount; text portraitGiverName portraitGiverText reason unit
raw:st.C_QuestLog.GetQuestObjectives*: int index; text objectives reason unit
raw:st.C_QuestLog.GetQuestRewardCurrencies*: int index; text questRewardCurrencies reason unit
raw:st.C_QuestLog.GetQuestRewardCurrencyInfo*: int index; text questRewardCurrencyInfo reason unit
raw:st.C_QuestLog.GetQuestTagInfo*: int index; text info reason unit
raw:st.C_QuestLog.GetQuestTimers*: int index; text questTimers reason unit
raw:st.C_QuestLog.GetQuestType*: int index; number questType; text reason unit
raw:st.C_QuestLog.GetQuestWatchType*: int index; number watchType; text reason unit
raw:st.C_QuestLog.GetQuestsOnMap*: int index; text quests reason unit
raw:st.C_QuestLog.GetRequiredMoney*: int index; number requiredMoney; text reason unit
raw:st.C_QuestLog.GetSelectedQuest*: int index; number questID; text reason unit
raw:st.C_QuestLog.GetSuggestedGroupSize*: int index; number suggestedGroupSize; text reason unit
raw:st.C_QuestLog.GetTimeAllowed*: int index; number elapsedTime totalTime; text reason unit
raw:st.C_QuestLog.GetTitleForLogIndex*: int index; text reason title unit
raw:st.C_QuestLog.GetTitleForQuestID*: int index; text reason title unit
raw:st.C_QuestLog.GetTrivialRange*: int index; number range; text reason unit
raw:st.C_QuestLog.GetZoneStoryInfo*: int index; number achievementID storyMapID; text reason unit
raw:st.C_QuestLog.HasActiveThreats*: int index; text reason unit; bool hasActiveThreats
raw:st.C_QuestLog.IsAccountQuest*: int index; text reason unit; bool isAccountQuest
raw:st.C_QuestLog.IsComplete*: int index; text reason unit; bool isComplete
raw:st.C_QuestLog.IsEliteQuest*: int index; text reason unit; bool isEliteQuest
raw:st.C_QuestLog.IsFailed*: int index; text reason unit; bool isFailed
raw:st.C_QuestLog.IsImportantQuest*: int index; text reason unit; bool isImportant
raw:st.C_QuestLog.IsMetaQuest*: int index; text reason unit; bool isMeta
raw:st.C_QuestLog.IsOnMap*: int index; text reason unit; bool hasLocalPOI onMap
raw:st.C_QuestLog.IsOnQuest*: int index; text reason unit; bool isOnQuest
raw:st.C_QuestLog.IsPushableQuest*: int index; text reason unit; bool isPushable
raw:st.C_QuestLog.IsQuestBounty*: int index; text reason unit; bool isBounty
raw:st.C_QuestLog.IsQuestCalling*: int index; text reason unit; bool isCalling
raw:st.C_QuestLog.IsQuestCriteriaForBounty*: int index; text reason unit; bool isCriteriaForBounty
raw:st.C_QuestLog.IsQuestDisabledForSession*: int index; text reason unit; bool isDisabled
raw:st.C_QuestLog.IsQuestFlaggedCompleted*: int index; text reason unit; bool isCompleted
raw:st.C_QuestLog.IsQuestFlaggedCompletedOnAccount*: int index; text reason unit; bool isCompletedOnAccount
raw:st.C_QuestLog.IsQuestFromContentPush*: int index; text reason unit; bool isFromContentPush
raw:st.C_QuestLog.IsQuestInvasion*: int index; text reason unit; bool isInvasion
raw:st.C_QuestLog.IsQuestReplayable*: int index; text reason unit; bool isReplayable
raw:st.C_QuestLog.IsQuestReplayedRecently*: int index; text reason unit; bool recentlyReplayed
raw:st.C_QuestLog.IsQuestTask*: int index; text reason unit; bool isTask
raw:st.C_QuestLog.IsQuestTrivial*: int index; text reason unit; bool isTrivial
raw:st.C_QuestLog.IsRepeatableQuest*: int index; text reason unit; bool isRepeatable
raw:st.C_QuestLog.IsThreatQuest*: int index; text reason unit; bool isThreat
raw:st.C_QuestLog.IsUnitOnQuest*: int index; text reason unit; bool isOnQuest
raw:st.C_QuestLog.IsWorldQuest*: int index; text reason unit; bool isWorldQuest
raw:st.C_QuestLog.QuestContainsFirstTimeRepBonusForPlayer*: int index; text reason unit; bool questContainsFirstTimeRepBonusForPlayer
raw:st.C_QuestLog.QuestIgnoresAccountCompletedFiltering*: int index; text reason unit; bool questIgnoresAccountCompletedFiltering
raw:st.C_QuestLog.ShouldDisplayTimeRemaining*: int index; text reason unit; bool displayTimeRemaining
raw:st.C_QuestLog.ShouldShowQuestRewards*: int index; text reason unit; bool shouldShow
raw:st.C_QuestLog.UnitIsRelatedToActiveQuest*: int index; text reason unit; bool isRelatedToActiveQuest
raw:st.C_QuestOffer.GetHideRequiredItems*: int index; text reason unit; bool hideRequiredItems
raw:st.C_QuestOffer.GetQuestOfferMajorFactionReputationRewards*: int index; text reason reputationRewards unit
raw:st.C_QuestOffer.GetQuestRequiredCurrencyInfo*: int index; text questRequiredCurrencyInfo reason unit
raw:st.C_QuestOffer.GetQuestRewardCurrencyInfo*: int index; text questRewardCurrencyInfo reason unit
raw:st.C_QuestSession.CanStart*: int index; text reason unit; bool allowed
raw:st.C_QuestSession.CanStop*: int index; text reason unit; bool allowed
raw:st.C_QuestSession.GetAvailableSessionCommand*: int index; number command; text reason unit
raw:st.C_QuestSession.GetPendingCommand*: int index; number command; text reason unit
raw:st.C_QuestSession.GetProposedMaxLevelForSession*: int index; number proposedMaxLevel; text reason unit
raw:st.C_QuestSession.GetSessionBeginDetails*: int index; text details reason unit
raw:st.C_QuestSession.GetSuperTrackedQuest*: int index; number questID; text reason unit
raw:st.C_QuestSession.HasJoined*: int index; text reason unit; bool hasJoined
raw:st.C_QuestSession.HasPendingCommand*: int index; text reason unit; bool hasPendingCommand
raw:st.C_RaidLocks.GetRedirectedDifficultyID*: int index; number redirectedDifficultyID; text reason unit
raw:st.C_RaidLocks.IsEncounterComplete*: int index; text reason unit; bool encounterIsComplete
raw:st.C_RaidLocks.IsRaidLockExtendFeatureEnabled*: int index; text reason unit; bool raidLockExtendFeatureEnabled
raw:st.C_RaidLocks.IsRaidLockExtendFeatureSupported*: int index; text reason unit; bool raidLockExtendFeatureSupported
raw:st.C_RecentAllies.IsSystemEnabled*: int index; text reason unit; bool isRecentAllySystemEnabled
raw:st.C_RecentAllies.IsSystemSupported*: int index; text reason unit; bool isRecentAllySystemSupported
raw:st.C_Reforge.GetNumReforgeOptions*: int index; number numOptions; text reason unit
raw:st.C_Reforge.GetReforgeItemInfo*: int index; number itemID itemQualityID reforgeCost; text itemName reason soulbound unit
raw:st.C_Reforge.GetReforgeItemStats*: int index; text reason reforgeStats unit
raw:st.C_Reforge.GetReforgeOptionInfo*: int index; number dstStat dstStatAddition srcStat srcStatReduction; text dstStatName reason srcStatName unit
raw:st.C_Reforge.GetSourceReforgeStats*: int index; text reason srcStatsInfo unit
raw:st.C_RemixArtifactUI.GetArtifactArtInfo*: int index; text artifactArtInfo reason unit
raw:st.C_RemixArtifactUI.GetArtifactItemInfo*: int index; number altItemAppearanceID altItemID appearanceModID artifactAppearanceID itemAppearanceID itemID; text reason unit; bool altOnTop
raw:st.C_RemixArtifactUI.GetCurrArtifactItemID*: int index; number reqitemID; text reason unit
raw:st.C_RemixArtifactUI.GetCurrItemSpecIndex*: int index; number specIndex; text reason unit
raw:st.C_RemixArtifactUI.GetCurrTraitTreeID*: int index; number traitTreeID; text reason unit
raw:st.C_Reputation.AreLegacyReputationsShown*: int index; text reason unit; bool areLegacyReputationsShown
raw:st.C_Reputation.GetFactionDataByID*: int index; text factionData reason unit
raw:st.C_Reputation.GetFactionDataByIndex*: int index; text factionData reason unit
raw:st.C_Reputation.GetFactionParagonInfo*: int index; number currentValue paragonStorageLevel rewardQuestID threshold; text reason unit; bool hasRewardPending tooLowLevelForParagon
raw:st.C_Reputation.GetGuildFactionData*: int index; text guildFactionData reason unit
raw:st.C_Reputation.GetGuildRepExpirationTime*: int index; number expirationTime; text reason unit
raw:st.C_Reputation.GetNumFactions*: int index; number numFactions; text reason unit
raw:st.C_Reputation.GetReputationSortType*: int index; number sortType; text reason unit
raw:st.C_Reputation.GetSelectedFaction*: int index; number selectedFactionSortIndex; text reason unit
raw:st.C_Reputation.GetWatchedFactionData*: int index; text reason unit watchedFactionData
raw:st.C_Reputation.IsAccountWideReputation*: int index; text reason unit; bool isAccountWide
raw:st.C_Reputation.IsFactionActive*: int index; text reason unit; bool isActive
raw:st.C_Reputation.IsFactionParagon*: int index; text reason unit; bool factionIsParagon
raw:st.C_Reputation.IsFactionParagonForCurrentPlayer*: int index; text reason unit; bool currentPlayerHasParagon
raw:st.C_Reputation.IsMajorFaction*: int index; text reason unit; bool isMajorFaction
raw:st.C_ResearchInfo.GetDigSitesForMap*: int index; text digSites reason unit
raw:st.C_RestrictedActions.GetAddOnRestrictionState*: int index; number state; text reason unit
raw:st.C_RestrictedActions.InCombatLockdown*: int index; text reason unit; bool inCombatLockdown
raw:st.C_RestrictedActions.IsAddOnRestrictionActive*: int index; text reason unit; bool active
raw:st.C_Roleset.GetActiveAllowedRolesets*: int index; text allowedRolesets reason unit
raw:st.C_Roleset.GetActiveBlockedRolesets*: int index; text blockedRolesets reason unit
raw:st.C_ScenarioInfo.GetCriteriaInfo*: int index; text reason scenarioCriteriaInfo unit
raw:st.C_ScenarioInfo.GetCriteriaInfoByStep*: int index; text reason scenarioCriteriaInfo unit
raw:st.C_ScenarioInfo.GetDisplayInfo*: int index; text info reason unit
raw:st.C_ScenarioInfo.GetScenarioIconInfo*: int index; text reason scenarioInfos unit
raw:st.C_ScenarioInfo.GetScenarioInfo*: int index; text reason scenarioInfo unit
raw:st.C_ScenarioInfo.GetScenarioStepInfo*: int index; text reason scenarioStepInfo unit
raw:st.C_ScenarioInfo.GetTieredEntranceActiveSpells*: int index; text reason spellIDs unit
raw:st.C_ScenarioInfo.GetUnitCriteriaProgressValues*: int index; number actualValue percentValue; text percentValueString reason unit
raw:st.C_ScenarioInfo.IsTieredEntranceScenario*: int index; text reason unit; bool isTieredEntrance
raw:st.C_SeasonInfo.GetCurrentDisplaySeasonExpansion*: int index; number expansionID; text reason unit
raw:st.C_SeasonInfo.GetCurrentDisplaySeasonID*: int index; number seasonID; text reason unit
raw:st.C_Seasons.GetActiveSeason*: int index; number seasonID; text reason unit
raw:st.C_Seasons.HasActiveSeason*: int index; text reason unit; bool value
raw:st.C_Secrets.CanCompareUnitTokens*: int index; text reason unit; bool isUnitComparisonPermitted
raw:st.C_Secrets.GetPowerTypeSecrecy*: int index; number secrecy; text reason unit
raw:st.C_Secrets.GetSpellAuraSecrecy*: int index; number secrecy; text reason unit
raw:st.C_Secrets.GetSpellCastSecrecy*: int index; number secrecy; text reason unit
raw:st.C_Secrets.HasSecretRestrictions*: int index; text reason unit; bool hasSecretRestrictions
raw:st.C_Secrets.ShouldAurasBeSecret*: int index; text reason unit; bool hasSecretAuras
raw:st.C_Secrets.ShouldSpellAuraBeSecret*: int index; text reason unit; bool isAuraSecret
raw:st.C_Secrets.ShouldTotemSlotBeSecret*: int index; text reason unit; bool isTotemSecret
raw:st.C_Secrets.ShouldTotemSpellBeSecret*: int index; text reason unit; bool isTotemSecret
raw:st.C_Secrets.ShouldUnitAuraIndexBeSecret*: int index; text reason unit; bool isAuraSecret
raw:st.C_Secrets.ShouldUnitAuraInstanceBeSecret*: int index; text reason unit; bool isAuraSecret
raw:st.C_Secrets.ShouldUnitComparisonBeSecret*: int index; text reason unit; bool isUnitComparisonSecret
raw:st.C_Secrets.ShouldUnitHealthMaxBeSecret*: int index; text reason unit; bool isUnitHealthMaxSecret
raw:st.C_Secrets.ShouldUnitIdentityBeSecret*: int index; text reason unit; bool isUnitIdentitySecret
raw:st.C_Secrets.ShouldUnitPowerBeSecret*: int index; text reason unit; bool isUnitPowerSecret
raw:st.C_Secrets.ShouldUnitPowerMaxBeSecret*: int index; text reason unit; bool isUnitPowerMaxSecret
raw:st.C_Secrets.ShouldUnitSpellCastBeSecret*: int index; text reason unit; bool isSpellCastSecret
raw:st.C_Secrets.ShouldUnitSpellCastingBeSecret*: int index; text reason unit; bool isSpellCastingSecret
raw:st.C_Secrets.ShouldUnitStatsBeSecret*: int index; text reason unit; bool hasSecretStats
raw:st.C_SkillInfo.GetNumSkillLines*: int index; number numSkillLines; text reason unit
raw:st.C_SkillInfo.GetSelectedSkill*: int index; text reason unit
raw:st.C_SkillInfo.GetSkillLineInfo*: int index; text reason skillLineAttributes unit
raw:st.C_SkillInfo.GetSkillLineInfoByID*: int index; text reason skillLineAttributes unit
raw:st.C_SpecializationInfo.CanPlayerUsePVPTalentUI*: int index; text failureReason reason unit; bool canUse
raw:st.C_SpecializationInfo.CanPlayerUseTalentSpecUI*: int index; text failureReason reason unit; bool canUse
raw:st.C_SpecializationInfo.CanPlayerUseTalentUI*: int index; text failureReason reason unit; bool canUse
raw:st.C_SpecializationInfo.GetActiveSpecGroup*: int index; number groupIndex; text reason unit
raw:st.C_SpecializationInfo.GetAllClassIDs*: int index; text allClassIDs reason unit
raw:st.C_SpecializationInfo.GetAllSelectedPvpTalentIDs*: int index; text reason selectedPvpTalentIDs unit
raw:st.C_SpecializationInfo.GetClassIDFromSpecID*: int index; number classID; text reason unit
raw:st.C_SpecializationInfo.GetCombatConfigIDForSpecGroup*: int index; number configID; text reason unit
raw:st.C_SpecializationInfo.GetInspectSelectedPvpTalent*: int index; number selectedTalentID; text reason unit
raw:st.C_SpecializationInfo.GetInspectSpecialization*: int index; number specializationID; text reason unit
raw:st.C_SpecializationInfo.GetNumSpecializationsForClassID*: int index; number specCount; text reason unit
raw:st.C_SpecializationInfo.GetPvpTalentAlertStatus*: int index; text reason unit; bool hasNewTalent hasUnspentSlot
raw:st.C_SpecializationInfo.GetPvpTalentInfo*: int index; text reason talentInfo unit
raw:st.C_SpecializationInfo.GetPvpTalentSlotInfo*: int index; text reason slotInfo unit
raw:st.C_SpecializationInfo.GetPvpTalentSlotUnlockLevel*: int index; number requiredLevel; text reason unit
raw:st.C_SpecializationInfo.GetPvpTalentUnlockLevel*: int index; number requiredLevel; text reason unit
raw:st.C_SpecializationInfo.GetSpecIDs*: int index; text reason specIDs unit
raw:st.C_SpecializationInfo.GetSpecialization*: int index; number specializationIndex; text reason unit
raw:st.C_SpecializationInfo.GetSpecializationInfo*: int index; number icon pointsSpent previewPointsSpent primaryStat specId; text background description name reason role unit; bool isUnlocked
raw:st.C_SpecializationInfo.GetSpecializationMasterySpells*: int index; text reason spellIDs unit
raw:st.C_SpecializationInfo.HasPlayerEarnedATalentPoint*: int index; text reason unit; bool hasEarned
raw:st.C_SpecializationInfo.IsInitialized*: int index; text reason unit; bool isSpecializationDataInitialized
raw:st.C_SpecializationInfo.IsPvpTalentLocked*: int index; text reason unit; bool locked
raw:st.C_SpecializationInfo.IsSpecSelectionEnabled*: int index; text reason unit; bool enabled
raw:st.C_Spell.DoesSpellExist*: int index; text reason unit; bool spellExists
raw:st.C_Spell.GetAuraStatChanges*: int index; number healthChange; text powerTypeChanges reason unit
raw:st.C_Spell.GetBaseSpell*: int index; number baseSpellID; text reason unit
raw:st.C_Spell.GetDeadlyDebuffInfo*: int index; text deadlyDebuffInfo reason unit
raw:st.C_Spell.GetItemModifiedAppearancesApplied*: int index; text itemModifiedAppearanceIDs reason unit
raw:st.C_Spell.GetMawPowerLinkBySpellID*: int index; text link reason unit
raw:st.C_Spell.GetMawPowerRarityInfoBySpellID*: int index; number rarityID; text rarityBorderAtlas reason unit
raw:st.C_Spell.GetOverrideSpell*: int index; number overrideSpellID; text reason unit
raw:st.C_Spell.GetSpellAutoCast*: int index; text reason unit; bool autoCastAllowed autoCastEnabled
raw:st.C_Spell.GetSpellChargeDuration*: int index; text duration reason unit
raw:st.C_Spell.GetSpellDescription*: int index; text description reason unit
raw:st.C_Spell.GetSpellDisplayCount*: int index; text displayCount reason unit
raw:st.C_Spell.GetSpellIDForSpellIdentifier*: int index; number spellID; text reason unit
raw:st.C_Spell.GetSpellInfo*: int index; text reason spellInfo unit
raw:st.C_Spell.GetSpellLevelLearned*: int index; number levelLearned; text reason unit
raw:st.C_Spell.GetSpellLink*: int index; text reason spellLink unit
raw:st.C_Spell.GetSpellMaxCumulativeAuraApplications*: int index; number cumulativeAura; text reason unit
raw:st.C_Spell.GetSpellName*: int index; text name reason unit
raw:st.C_Spell.GetSpellPowerCost*: int index; text powerCosts reason unit
raw:st.C_Spell.GetSpellQueueWindow*: int index; number result; text reason unit
raw:st.C_Spell.GetSpellSkillLineAbilityRank*: int index; number rank; text reason unit
raw:st.C_Spell.GetSpellSubtext*: int index; text reason subtext unit
raw:st.C_Spell.GetSpellTexture*: int index; number conditionalIconID iconID originalIconID; text reason unit
raw:st.C_Spell.GetSpellTradeSkillLink*: int index; text reason spellLink unit
raw:st.C_Spell.GetTargetSpellID*: int index; number spellID; text reason unit
raw:st.C_Spell.GetVisibilityInfo*: int index; text reason unit; bool alwaysShowMine hasCustom showForMySpec
raw:st.C_Spell.IsActiveSpell*: int index; text reason unit; bool isActiveSpell
raw:st.C_Spell.IsAutoAttackSpell*: int index; text reason unit; bool isAutoAttack
raw:st.C_Spell.IsAutoRepeatSpell*: int index; text reason unit; bool isAutoRepeat
raw:st.C_Spell.IsClassTalentSpell*: int index; text reason unit; bool isAutoRepeat
raw:st.C_Spell.IsConsumableSpell*: int index; text reason unit; bool consumable
raw:st.C_Spell.IsCurrentSpell*: int index; text reason unit; bool isCurrentSpell
raw:st.C_Spell.IsExternalDefensive*: int index; text reason unit; bool isExternalDefensive
raw:st.C_Spell.IsPressHoldReleaseSpell*: int index; text reason unit; bool isPressHoldRelease
raw:st.C_Spell.IsPriorityAura*: int index; text reason unit; bool isHighPriority
raw:st.C_Spell.IsPvPTalentSpell*: int index; text reason unit; bool isAutoRepeat
raw:st.C_Spell.IsRangedAutoAttackSpell*: int index; text reason unit; bool isRangedAutoAttack
raw:st.C_Spell.IsSelfBuff*: int index; text reason unit; bool hasSelfEffectsOnly
raw:st.C_Spell.IsSpellCrowdControl*: int index; text reason unit; bool isCrowdControl
raw:st.C_Spell.IsSpellDataCached*: int index; text reason unit; bool isCached
raw:st.C_Spell.IsSpellDisabled*: int index; text reason unit; bool disabled
raw:st.C_Spell.IsSpellHarmful*: int index; text reason unit; bool isHarmful
raw:st.C_Spell.IsSpellHelpful*: int index; text reason unit; bool isHelpful
raw:st.C_Spell.IsSpellImportant*: int index; text reason unit; bool isImportant
raw:st.C_Spell.IsSpellPassive*: int index; text reason unit; bool isPassive
raw:st.C_Spell.SpellHasRange*: int index; text reason unit; bool hasRange
raw:st.C_SpellActivationOverlay.IsSpellOverlayed*: int index; text reason unit; bool isSpellOverlayed
raw:st.C_SpellBook.FindBaseSpellByID*: int index; number baseSpellID; text reason unit
raw:st.C_SpellBook.FindFlyoutSlotBySpellID*: int index; number flyoutSlot; text reason unit
raw:st.C_SpellBook.FindSpellBookSlotForSpell*: int index; number spellBookItemSlotIndex spellBookItemSpellBank; text reason unit
raw:st.C_SpellBook.FindSpellOverrideByID*: int index; number overrideSpellID; text reason unit
raw:st.C_SpellBook.GetClassSkillLineInfo*: int index; text reason skillLineInfo unit
raw:st.C_SpellBook.GetCurrentLevelSpells*: int index; text reason spellIDs unit
raw:st.C_SpellBook.GetNumSpellBookSkillLines*: int index; number numSpellBookSkillLines; text reason unit
raw:st.C_SpellBook.GetSkillLineIndexByID*: int index; number skillIndex; text reason unit
raw:st.C_SpellBook.GetSpellBookItemAutoCast*: int index; text reason unit; bool autoCastAllowed autoCastEnabled
raw:st.C_SpellBook.GetSpellBookItemChargeDuration*: int index; text duration reason unit
raw:st.C_SpellBook.GetSpellBookItemDescription*: int index; text description reason unit
raw:st.C_SpellBook.GetSpellBookItemInfo*: int index; text reason spellBookItemInfo unit
raw:st.C_SpellBook.GetSpellBookItemLevelLearned*: int index; number levelLearned; text reason unit
raw:st.C_SpellBook.GetSpellBookItemLink*: int index; text reason spellLink unit
raw:st.C_SpellBook.GetSpellBookItemName*: int index; text name reason subName unit
raw:st.C_SpellBook.GetSpellBookItemPowerCost*: int index; text powerCosts reason unit
raw:st.C_SpellBook.GetSpellBookItemSkillLineIndex*: int index; number skillLineIndex; text reason unit
raw:st.C_SpellBook.GetSpellBookItemTexture*: int index; number iconID; text reason unit
raw:st.C_SpellBook.GetSpellBookItemTradeSkillLink*: int index; text reason spellLink unit
raw:st.C_SpellBook.GetSpellBookItemType*: int index; number actionID itemType spellID; text reason unit
raw:st.C_SpellBook.GetSpellBookSkillLineInfo*: int index; text reason skillLineInfo unit
raw:st.C_SpellBook.HasPetSpells*: int index; number numPetSpells; text petNameToken reason unit
raw:st.C_SpellBook.IsAutoAttackSpellBookItem*: int index; text reason unit; bool isAutoAttack
raw:st.C_SpellBook.IsClassTalentSpellBookItem*: int index; text reason unit; bool isClassTalent
raw:st.C_SpellBook.IsPvPTalentSpellBookItem*: int index; text reason unit; bool isPvPTalent
raw:st.C_SpellBook.IsRangedAutoAttackSpellBookItem*: int index; text reason unit; bool isRangedAutoAttack
raw:st.C_SpellBook.IsSpellBookItemHarmful*: int index; text reason unit; bool isHarmful
raw:st.C_SpellBook.IsSpellBookItemHelpful*: int index; text reason unit; bool isHelpful
raw:st.C_SpellBook.IsSpellBookItemLooseFlyoutMember*: int index; text reason unit; bool isFlyoutMember
raw:st.C_SpellBook.IsSpellBookItemLowRank*: int index; text reason unit; bool isLowRank
raw:st.C_SpellBook.IsSpellBookItemOffSpec*: int index; text reason unit; bool isOffSpec
raw:st.C_SpellBook.IsSpellBookItemPassive*: int index; text reason unit; bool isPassive
raw:st.C_SpellBook.IsSpellInSpellBook*: int index; text reason unit; bool isInSpellBook
raw:st.C_SpellBook.IsSpellKnown*: int index; text reason unit; bool isKnown
raw:st.C_SpellBook.IsSpellKnownOrInSpellBook*: int index; text reason unit; bool isKnownOrInSpellBook
raw:st.C_SpellDiminish.IsSystemSupported*: int index; text reason unit; bool isSystemSupported
raw:st.C_SplashScreen.CanViewSplashScreen*: int index; text reason unit; bool canView
raw:st.C_StableInfo.GetActivePetList*: int index; text activePets reason unit
raw:st.C_StableInfo.GetAvailablePetSpecInfos*: int index; text petSpecInfos reason unit
raw:st.C_StableInfo.GetNextStableSlotCost*: int index; number cost; text reason unit
raw:st.C_StableInfo.GetNumActivePets*: int index; number numActivePets; text reason unit
raw:st.C_StableInfo.GetNumStablePets*: int index; number numStablePets; text reason unit
raw:st.C_StableInfo.GetNumStableSlots*: int index; number numSlots; text reason unit
raw:st.C_StableInfo.GetStablePetFoodTypes*: int index; text foodTypes reason unit
raw:st.C_StableInfo.GetStablePetInfo*: int index; text petInfo reason unit
raw:st.C_StableInfo.GetStabledPetList*: int index; text reason stabledPets unit
raw:st.C_StableInfo.IsAtStableMaster*: int index; text reason unit; bool isAtStableMaster
raw:st.C_StableInfo.IsBonusPetSlotAvailable*: int index; text reason unit; bool isAvailable
raw:st.C_StableInfo.IsPetFavorite*: int index; text reason unit; bool isFavorite
raw:st.C_StringUtil.GetDefaultAbbreviationBreakpoints*: int index; text reason unit
raw:st.C_StringUtil.IsEuropeanNumbers*: int index; text reason unit
raw:st.C_SummonInfo.GetSummonConfirmAreaName*: int index; text areaName reason unit
raw:st.C_SummonInfo.GetSummonConfirmSummoner*: int index; text reason summoner unit
raw:st.C_SummonInfo.GetSummonReason*: int index; number summonReason; text reason unit
raw:st.C_SummonInfo.IsSummonSkippingStartExperience*: int index; text reason unit; bool isSummonSkippingStartExperience
raw:st.C_SuperTrack.GetHighestPrioritySuperTrackingType*: int index; number type; text reason unit
raw:st.C_SuperTrack.GetSuperTrackedContent*: int index; number trackableID trackableType; text reason unit
raw:st.C_SuperTrack.GetSuperTrackedItemName*: int index; text description name reason unit
raw:st.C_SuperTrack.GetSuperTrackedMapPin*: int index; number type typeID; text reason unit
raw:st.C_SuperTrack.GetSuperTrackedQuestID*: int index; number questID; text reason unit
raw:st.C_SuperTrack.GetSuperTrackedVignette*: int index; text reason unit vignetteGUID
raw:st.C_SuperTrack.IsSuperTrackingAnything*: int index; text reason unit; bool isSuperTracking
raw:st.C_SuperTrack.IsSuperTrackingContent*: int index; text reason unit; bool isSuperTracking
raw:st.C_SuperTrack.IsSuperTrackingCorpse*: int index; text reason unit; bool isSuperTracking
raw:st.C_SuperTrack.IsSuperTrackingMapPin*: int index; text reason unit; bool isSuperTracking
raw:st.C_SuperTrack.IsSuperTrackingQuest*: int index; text reason unit; bool isSuperTracking
raw:st.C_SuperTrack.IsSuperTrackingUserWaypoint*: int index; text reason unit; bool isSuperTracking
raw:st.C_SwingTimer.IsTargetWithinSwingRange*: int index; text reason unit; bool isInRange
raw:st.C_System.GetFrameStack*: int index; text objects reason unit
raw:st.C_TaskQuest.DoesMapShowTaskQuestObjectives*: int index; text reason unit; bool showsTaskQuestObjectives
raw:st.C_TaskQuest.GetQuestInfoByQuestID*: int index; number factionID; text questTitle reason unit; bool capped displayAsObjective
raw:st.C_TaskQuest.GetQuestProgressBarInfo*: int index; number progress; text reason unit
raw:st.C_TaskQuest.GetQuestUIWidgetSetByType*: int index; number widgetSet; text reason unit
raw:st.C_TaskQuest.GetQuestZoneID*: int index; number uiMapID; text reason unit
raw:st.C_TaskQuest.GetQuestsOnMap*: int index; text reason taskPOIs unit
raw:st.C_TaskQuest.GetThreatQuests*: int index; text quests reason unit
raw:st.C_TaskQuest.IsActive*: int index; text reason unit; bool active
raw:st.C_TaxiMap.GetAllTaxiNodes*: int index; text reason taxiNodes unit
raw:st.C_TaxiMap.GetTaxiNodesForMap*: int index; text mapTaxiNodes reason unit
raw:st.C_TaxiMap.ShouldMapShowTaxiNodes*: int index; text reason unit; bool shouldShowNodes
raw:st.C_Texture.GetAtlasElements*: int index; text atlases reason unit
raw:st.C_Texture.GetFilenameFromFileDataID*: int index; text filename reason unit
raw:st.C_TooltipInfo.GetAchievementByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetAction*: int index; text data reason unit
raw:st.C_TooltipInfo.GetBackpackToken*: int index; text data reason unit
raw:st.C_TooltipInfo.GetBagItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetBuybackItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetCurrencyByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetCurrencyToken*: int index; text data reason unit
raw:st.C_TooltipInfo.GetEquipmentSet*: int index; text data reason unit
raw:st.C_TooltipInfo.GetExistingSocketGem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetGuildBankItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetInboxItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetInstanceLockEncountersComplete*: int index; text data reason unit
raw:st.C_TooltipInfo.GetInventoryItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetInventoryItemByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetItemByGUID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetItemByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetItemByItemModifiedAppearanceID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetLFGDungeonReward*: int index; text data reason unit
raw:st.C_TooltipInfo.GetLootCurrency*: int index; text data reason unit
raw:st.C_TooltipInfo.GetLootItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetLootRollItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetMerchantCostItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetMerchantItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetMinimapMouseover*: int index; text data reason unit
raw:st.C_TooltipInfo.GetOwnedItemByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetPetAction*: int index; text data reason unit
raw:st.C_TooltipInfo.GetPossession*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestCurrency*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestLogCurrency*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestLogItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestLogSpecialItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetQuestPartyProgress*: int index; text data reason unit
raw:st.C_TooltipInfo.GetRecipeRankInfo*: int index; text data reason unit
raw:st.C_TooltipInfo.GetRecipeReagentItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetRecipeResultItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetSendMailItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetShapeshift*: int index; text data reason unit
raw:st.C_TooltipInfo.GetSocketGem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetSocketedItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetSpellBookItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetSpellByID*: int index; text data reason unit
raw:st.C_TooltipInfo.GetTalent*: int index; text data reason unit
raw:st.C_TooltipInfo.GetTotem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetTradePlayerItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetTradeTargetItem*: int index; text data reason unit
raw:st.C_TooltipInfo.GetTrainerService*: int index; text data reason unit
raw:st.C_TooltipInfo.GetUnit*: int index; text data reason unit
raw:st.C_TooltipInfo.GetWorldCursor*: int index; text data reason unit
raw:st.C_ToyBoxInfo.HasAnyToy*: int index; text reason unit; bool hasToy
raw:st.C_ToyBoxInfo.IsToySourceValid*: int index; text reason unit; bool isToySourceValid
raw:st.C_ToyBoxInfo.IsUsingDefaultFilters*: int index; text reason unit; bool isUsingDefaultFilters
raw:st.C_TradeInfo.ShouldShowTradeOfferWarning*: int index; text reason unit; bool shouldShow
raw:st.C_TradeSkillUI.CanStoreEnchantInItem*: int index; text reason unit; bool canStore
raw:st.C_TradeSkillUI.CanTradeSkillShowCraftingUI*: int index; text reason unit; bool canShow
raw:st.C_TradeSkillUI.GetAllProfessionTradeSkillLines*: int index; text reason skillLineID unit
raw:st.C_TradeSkillUI.GetBaseProfessionInfo*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetChildProfessionInfo*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetChildProfessionInfos*: int index; text infos reason unit
raw:st.C_TradeSkillUI.GetCraftableCount*: int index; number numAvailable; text reason unit
raw:st.C_TradeSkillUI.GetEnchantItems*: int index; text items reason unit
raw:st.C_TradeSkillUI.GetFactionSpecificOutputItem*: int index; number itemID; text reason unit
raw:st.C_TradeSkillUI.GetGatheringOperationInfo*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetHideUnownedFlags*: int index; text reason unit; bool alwaysShowUnowned cannotModifyHideUnowned
raw:st.C_TradeSkillUI.GetItemCraftedQualityByItemInfo*: int index; number quality; text reason unit
raw:st.C_TradeSkillUI.GetItemCraftedQualityInfo*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetItemReagentQualityByItemInfo*: int index; number quality; text reason unit
raw:st.C_TradeSkillUI.GetItemReagentQualityInfo*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetOriginalCraftRecipeID*: int index; number recipeID skillLineAbilityID; text reason unit
raw:st.C_TradeSkillUI.GetProfessionByInventorySlot*: int index; number profession; text reason unit
raw:st.C_TradeSkillUI.GetProfessionChildSkillLineID*: int index; number skillLineID; text reason unit
raw:st.C_TradeSkillUI.GetProfessionForCursorItem*: int index; number profession; text reason unit
raw:st.C_TradeSkillUI.GetProfessionInfoByRecipeID*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetProfessionInfoBySkillLineID*: int index; text info reason unit
raw:st.C_TradeSkillUI.GetProfessionInventorySlots*: int index; text invSlots reason unit
raw:st.C_TradeSkillUI.GetProfessionNameForSkillLineAbility*: int index; text professionNmae reason unit
raw:st.C_TradeSkillUI.GetProfessionSkillLineID*: int index; number skillLineID; text reason unit
raw:st.C_TradeSkillUI.GetProfessionSlots*: int index; text reason slots unit
raw:st.C_TradeSkillUI.GetProfessionSpells*: int index; text knownSpells reason unit
raw:st.C_TradeSkillUI.GetQualitiesForRecipe*: int index; text qualityIDs reason unit
raw:st.C_TradeSkillUI.GetRecipeInfo*: int index; text reason recipeInfo unit
raw:st.C_TradeSkillUI.GetRecipeInfoForSkillLineAbility*: int index; text reason recipeInfo unit
raw:st.C_TradeSkillUI.GetRecipeOutputItemData*: int index; text outputInfo reason unit
raw:st.C_TradeSkillUI.GetRecipeQualityItemIDs*: int index; text qualityItemIDs reason unit
raw:st.C_TradeSkillUI.GetRecipeQualityReagentLink*: int index; text link reason unit
raw:st.C_TradeSkillUI.GetRecipeRequirements*: int index; text reason requirements unit
raw:st.C_TradeSkillUI.GetRecipeSchematic*: int index; text reason schematic unit
raw:st.C_TradeSkillUI.GetRecipesTracked*: int index; text reason recipeIDs unit
raw:st.C_TradeSkillUI.GetRecraftItems*: int index; text items reason unit
raw:st.C_TradeSkillUI.GetRemainingRecasts*: int index; number remaining; text reason unit
raw:st.C_TradeSkillUI.GetSalvagableItemIDs*: int index; text itemIDs reason unit
raw:st.C_TradeSkillUI.GetShowLearned*: int index; text reason unit; bool flag
raw:st.C_TradeSkillUI.GetShowUnlearned*: int index; text reason unit; bool flag
raw:st.C_TradeSkillUI.GetSkillLineForGear*: int index; number skillLineID; text reason unit
raw:st.C_TradeSkillUI.GetSourceTypeFilter*: int index; number sourceTypeFilter; text reason unit
raw:st.C_TradeSkillUI.GetTradeSkillDisplayName*: int index; text professionDisplayName reason unit
raw:st.C_TradeSkillUI.GetTradeSkillTexture*: int index; number tradeSkillTexture; text reason unit
raw:st.C_TradeSkillUI.HasFavoriteOrderRecipes*: int index; text reason unit; bool hasFavorites
raw:st.C_TradeSkillUI.HasNoReagentCost*: int index; text reason unit; bool hasNoReagentCost
raw:st.C_TradeSkillUI.IsGuildTradeSkillsEnabled*: int index; text reason unit; bool enabled
raw:st.C_TradeSkillUI.IsNPCCrafting*: int index; text reason unit; bool result
raw:st.C_TradeSkillUI.IsNearProfessionSpellFocus*: int index; text reason unit; bool nearFocus
raw:st.C_TradeSkillUI.IsOriginalCraftRecipeLearned*: int index; text reason unit; bool learned
raw:st.C_TradeSkillUI.IsRecipeFirstCraft*: int index; text reason unit; bool result
raw:st.C_TradeSkillUI.IsRecipeInBaseSkillLine*: int index; text reason unit; bool result
raw:st.C_TradeSkillUI.IsRecipeInSkillLine*: int index; text reason unit; bool result
raw:st.C_TradeSkillUI.IsRecipeProfessionLearned*: int index; text reason unit; bool recipeProfessionLearned
raw:st.C_TradeSkillUI.IsRecipeTracked*: int index; text reason unit; bool tracked
raw:st.C_TradeSkillUI.IsRuneforging*: int index; text reason unit; bool result
raw:st.C_Trainer.GetCategorizeTrainerUI*: int index; text reason unit; bool value
raw:st.C_Trainer.GetTrainerType*: int index; number trainerType; text reason unit
raw:st.C_Traits.CanEditConfig*: int index; text errorMessage reason unit; bool canEdit
raw:st.C_Traits.ConfigHasStagedChanges*: int index; text reason unit; bool hasChanges
raw:st.C_Traits.GetConditionInfo*: int index; text condInfo reason unit
raw:st.C_Traits.GetConfigIDBySystemID*: int index; number configID; text reason unit
raw:st.C_Traits.GetConfigIDByTreeID*: int index; number configID; text reason unit
raw:st.C_Traits.GetConfigInfo*: int index; text configInfo reason unit
raw:st.C_Traits.GetDefinitionInfo*: int index; text definitionInfo reason unit
raw:st.C_Traits.GetEntryInfo*: int index; text entryInfo reason unit
raw:st.C_Traits.GetGroupDisplayInfoByTreeID*: int index; text displayInfos reason unit
raw:st.C_Traits.GetIncreasedTraitData*: int index; text itemName reason unit
raw:st.C_Traits.GetLoadoutSerializationVersion*: int index; number serializationVersion; text reason unit
raw:st.C_Traits.GetMaxAvailableTraitCurrency*: int index; number maxAvailable; text reason unit
raw:st.C_Traits.GetNodeCost*: int index; text costs reason unit
raw:st.C_Traits.GetNodeInfo*: int index; text nodeInfo reason unit
raw:st.C_Traits.GetStagedChanges*: int index; text nodeIDsWithPurchases nodeIDsWithRefunds nodeIDsWithSelectionSwaps reason unit
raw:st.C_Traits.GetStagedChangesCost*: int index; text costs reason unit
raw:st.C_Traits.GetSubTreeInfo*: int index; text reason subTreeInfo unit
raw:st.C_Traits.GetTraitCurrencyForAchievement*: int index; number amount; text reason unit
raw:st.C_Traits.GetTraitCurrencyInfo*: int index; number currencyTypesID flags icon type; text reason unit
raw:st.C_Traits.GetTraitSystemFlags*: int index; number flags; text reason unit
raw:st.C_Traits.GetTraitSystemWidgetSetID*: int index; number uiWidgetSetID; text reason unit
raw:st.C_Traits.GetTreeCurrencyInfo*: int index; text reason treeCurrencyInfo unit
raw:st.C_Traits.GetTreeHash*: int index; text reason result unit
raw:st.C_Traits.GetTreeInfo*: int index; text reason treeInfo unit
raw:st.C_Traits.GetTreeNodes*: int index; text nodeIDs reason unit
raw:st.C_Traits.HasValidInspectData*: int index; text reason unit; bool hasValidInspectData
raw:st.C_Traits.IsReadyForCommit*: int index; text reason unit; bool isReadyForCommit
raw:st.C_Transmog.CanHaveSecondaryAppearanceForSlotID*: int index; text reason unit; bool canHaveSecondaryAppearance
raw:st.C_Transmog.GetItemIDForSource*: int index; number itemID; text reason unit
raw:st.C_Transmog.GetSlotForInventoryType*: int index; number slot; text reason unit
raw:st.C_Transmog.IsAtTransmogNPC*: int index; text reason unit; bool isAtNPC
raw:st.C_TransmogCollection.GetAppearanceCameraID*: int index; number cameraID; text reason unit
raw:st.C_TransmogCollection.GetAppearanceCameraIDBySource*: int index; number cameraID; text reason unit
raw:st.C_TransmogCollection.GetAppearanceInfoBySource*: int index; text info reason unit
raw:st.C_TransmogCollection.GetAppearanceSourceDrops*: int index; text encounterInfo reason unit
raw:st.C_TransmogCollection.GetAppearanceSourceInfo*: int index; text info reason unit
raw:st.C_TransmogCollection.GetAppearanceSources*: int index; text reason sources unit
raw:st.C_TransmogCollection.GetCategoryInfo*: int index; text name reason unit; bool canHaveIllusions canMainHand canOffHand canRanged isWeapon
raw:st.C_TransmogCollection.GetClassFilter*: int index; number classID; text reason unit
raw:st.C_TransmogCollection.GetCustomSetInfo*: int index; number icon; text name reason unit
raw:st.C_TransmogCollection.GetCustomSetItemTransmogInfoList*: int index; text list reason unit
raw:st.C_TransmogCollection.GetCustomSets*: int index; text customSetID reason unit
raw:st.C_TransmogCollection.GetFallbackWeaponAppearance*: int index; number appearanceID; text reason unit
raw:st.C_TransmogCollection.GetIllusionStrings*: int index; text hyperlink name reason sourceText unit
raw:st.C_TransmogCollection.GetIllusions*: int index; text illusions reason unit
raw:st.C_TransmogCollection.GetIsAppearanceFavorite*: int index; text reason unit; bool isFavorite
raw:st.C_TransmogCollection.GetNumMaxCustomSets*: int index; number maxCustomSets; text reason unit
raw:st.C_TransmogCollection.GetNumTransmogSources*: int index; number count; text reason unit
raw:st.C_TransmogCollection.GetSourceIcon*: int index; number icon; text reason unit
raw:st.C_TransmogCollection.GetSourceInfo*: int index; text reason sourceInfo unit
raw:st.C_TransmogCollection.GetSourceItemID*: int index; number itemID; text reason unit
raw:st.C_TransmogCollection.GetSourceRequiredHoliday*: int index; text holidayName reason unit
raw:st.C_TransmogCollection.GetValidAppearanceSourcesForClass*: int index; text reason sources unit
raw:st.C_TransmogCollection.HasAnyAppearance*: int index; text reason unit; bool hasAnyAppearance
raw:st.C_TransmogCollection.IsAppearanceHiddenVisual*: int index; text reason unit; bool isHiddenVisual
raw:st.C_TransmogCollection.IsNewAppearance*: int index; text reason unit; bool isNew
raw:st.C_TransmogCollection.IsSearchDBLoading*: int index; text reason unit; bool isLoading
raw:st.C_TransmogCollection.IsSearchInProgress*: int index; text reason unit; bool inProgress
raw:st.C_TransmogCollection.IsSourceTypeFilterChecked*: int index; text reason unit; bool checked
raw:st.C_TransmogCollection.IsSpellItemEnchantmentHiddenVisual*: int index; text reason unit; bool isHiddenVisual
raw:st.C_TransmogCollection.IsUsingDefaultFilters*: int index; text reason unit; bool isUsingDefaultFilters
raw:st.C_TransmogCollection.IsValidTransmogSource*: int index; text reason unit; bool valid
raw:st.C_TransmogCollection.PlayerCanCollectSource*: int index; text reason unit; bool canCollect hasItemData
raw:st.C_TransmogOutfitInfo.CanPlayerTransmogSlot*: int index; text reason unit; bool valid
raw:st.C_TransmogOutfitInfo.GetActiveOutfitID*: int index; number outfitID; text reason unit
raw:st.C_TransmogOutfitInfo.GetAllSlotLocationInfo*: int index; text appearanceSlotInfo illusionSlotInfo reason unit
raw:st.C_TransmogOutfitInfo.GetAllTransmogOutfitOptionSheatheCategoryInfo*: int index; text categoryInfo reason unit
raw:st.C_TransmogOutfitInfo.GetCollectionInfoForSlotAndOption*: int index; text collectionInfo reason unit
raw:st.C_TransmogOutfitInfo.GetCurrentlyViewedOutfitID*: int index; number outfitID; text reason unit
raw:st.C_TransmogOutfitInfo.GetEquippedSlotOptionFromTransmogSlot*: int index; number option; text reason unit
raw:st.C_TransmogOutfitInfo.GetIllusionDefaultIMAIDForCollectionType*: int index; number imaID; text reason unit
raw:st.C_TransmogOutfitInfo.GetItemModifiedAppearanceEffectiveCategory*: int index; number categoryID; text reason unit
raw:st.C_TransmogOutfitInfo.GetLinkedSlotInfo*: int index; text linkedSlotInfo reason unit
raw:st.C_TransmogOutfitInfo.GetMaxNumberOfTotalOutfitsForSource*: int index; number maxOutfitCount; text reason unit
raw:st.C_TransmogOutfitInfo.GetNextOutfitCost*: int index; number outfitCost; text reason unit
raw:st.C_TransmogOutfitInfo.GetNumberOfOutfitsUnlockedForSource*: int index; number unlockedOutfitCount; text reason unit
raw:st.C_TransmogOutfitInfo.GetOptionsForSlot*: int index; text artifactOptions options reason unit
raw:st.C_TransmogOutfitInfo.GetOutfitInfo*: int index; text outfitInfo reason unit
raw:st.C_TransmogOutfitInfo.GetOutfitSituationsEnabled*: int index; text reason unit; bool enabled
raw:st.C_TransmogOutfitInfo.GetOutfitsInfo*: int index; text outfitsInfo reason unit
raw:st.C_TransmogOutfitInfo.GetPendingTransmogCost*: int index; number cost modifierFlags; text reason unit
raw:st.C_TransmogOutfitInfo.GetSecondarySlotState*: int index; text reason unit; bool state
raw:st.C_TransmogOutfitInfo.GetSlotGroupInfo*: int index; text reason slotGroups unit
raw:st.C_TransmogOutfitInfo.GetSourceIDsForSlot*: int index; text reason sources unit
raw:st.C_TransmogOutfitInfo.GetUISituationCategoriesAndOptions*: int index; text categoryData reason unit
raw:st.C_TransmogOutfitInfo.GetViewedOutfitSlotInfo*: int index; text reason slotInfo unit
raw:st.C_TransmogOutfitInfo.HasPendingOutfitSituations*: int index; text reason unit; bool hasPending
raw:st.C_TransmogOutfitInfo.HasPendingOutfitTransmogs*: int index; text reason unit; bool hasPending
raw:st.C_TransmogOutfitInfo.InTransmogEvent*: int index; text reason unit; bool inTransmogEvent
raw:st.C_TransmogOutfitInfo.IsEquippedGearOutfitDisplayed*: int index; text reason unit; bool isDisplayed
raw:st.C_TransmogOutfitInfo.IsEquippedGearOutfitLocked*: int index; text reason unit; bool isLocked
raw:st.C_TransmogOutfitInfo.IsLockedOutfit*: int index; text reason unit; bool isLocked
raw:st.C_TransmogOutfitInfo.IsSlotWeaponSlot*: int index; text reason unit; bool isWeaponSlot
raw:st.C_TransmogOutfitInfo.IsTransmogEnabled*: int index; text reason unit; bool enabled
raw:st.C_TransmogOutfitInfo.SlotHasSecondary*: int index; text reason unit; bool hasSecondary
raw:st.C_TransmogSets.GetAllSourceIDs*: int index; text reason sources unit
raw:st.C_TransmogSets.GetAvailableSets*: int index; text reason sets unit
raw:st.C_TransmogSets.GetBaseSetID*: int index; number baseTransmogSetID; text reason unit
raw:st.C_TransmogSets.GetBaseSets*: int index; text reason sets unit
raw:st.C_TransmogSets.GetCameraIDs*: int index; number detailsCameraID vendorCameraID; text reason unit
raw:st.C_TransmogSets.GetIsFavorite*: int index; text reason unit; bool isFavorite isGroupFavorite
raw:st.C_TransmogSets.GetSetInfo*: int index; text reason set unit
raw:st.C_TransmogSets.GetSetPrimaryAppearances*: int index; text apppearances reason unit
raw:st.C_TransmogSets.GetSetsFilter*: int index; text reason unit; bool isChecked
raw:st.C_TransmogSets.GetSourcesForSlot*: int index; text reason sources unit
raw:st.C_TransmogSets.GetUsableSets*: int index; text reason sets unit
raw:st.C_TransmogSets.GetVariantSets*: int index; text reason sets unit
raw:st.C_TransmogSets.HasAvailableSets*: int index; text reason unit; bool hasAvailableSets
raw:st.C_TransmogSets.IsUsingDefaultSetsFilters*: int index; text reason unit; bool isUsingDefaultSetsFilters
raw:st.C_Tutorial.GetCombatEventInfo*: int index; text reason unit
raw:st.C_UI.DoesAnyDisplayHaveNotch*: int index; text reason unit; bool notchPresent
raw:st.C_UI.GetUIParent*: int index; text reason uiParent unit
raw:st.C_UI.GetWorldFrame*: int index; text reason unit worldFrame
raw:st.C_UI.ShouldUIParentAvoidNotch*: int index; text reason unit; bool willAvoidNotch
raw:st.C_UIColor.GetColors*: int index; text colors reason unit
raw:st.C_UIWidgetManager.GetAllWidgetsBySetID*: int index; text reason unit widgets
raw:st.C_UIWidgetManager.GetBelowMinimapWidgetSetID*: int index; number setID; text reason unit
raw:st.C_UIWidgetManager.GetBulletTextListWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetButtonHeaderWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetCaptureBarWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetCaptureZoneVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetDiscreteProgressStepsVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetDoubleIconAndTextWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetDoubleStateIconRowVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetFillUpFramesWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetHorizontalCurrenciesWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetIconTextAndBackgroundWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetIconTextAndCurrenciesWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetItemDisplayVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetObjectiveTrackerWidgetSetID*: int index; number setID; text reason unit
raw:st.C_UIWidgetManager.GetPowerBarWidgetSetID*: int index; number setID; text reason unit
raw:st.C_UIWidgetManager.GetPreyHuntProgressWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetScenarioHeaderCurrenciesAndBackgroundWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetScenarioHeaderTimerWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetSpacerVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetSpellDisplayVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetStackedResourceTrackerWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetStatusBarWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTextColumnRowVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTextWithStateWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTextWithSubtextWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTextureAndTextRowVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTextureAndTextVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetTopCenterWidgetSetID*: int index; number setID; text reason unit
raw:st.C_UIWidgetManager.GetTugOfWarWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetUnitPowerBarWidgetVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UIWidgetManager.GetWidgetSetInfo*: int index; text reason unit widgetSetInfo
raw:st.C_UIWidgetManager.GetZoneControlVisualizationInfo*: int index; text reason unit widgetInfo
raw:st.C_UnitAuras.AuraIsBigDefensive*: int index; text reason unit; bool isBigDefensive
raw:st.C_UnitAuras.AuraIsPrivate*: int index; text reason unit; bool isPrivate
raw:st.C_UnitAuras.GetAuraDataByAuraInstanceID*: int index; text aura reason unit
raw:st.C_UnitAuras.GetAuraDataByIndex*: int index; text aura reason unit
raw:st.C_UnitAuras.GetAuraSlots*: int index; number outContinuationToken slots; text reason unit
raw:st.C_UnitAuras.GetBuffDataByIndex*: int index; text aura reason unit
raw:st.C_UnitAuras.GetCooldownAuraBySpellID*: int index; number cooldownSpellID; text reason unit
raw:st.C_UnitAuras.GetDebuffDataByIndex*: int index; text aura reason unit
raw:st.C_UnitAuras.GetGroupBuffVisualAlerts*: int index; text reason unit visualAlerts
raw:st.C_UnitAuras.GetHiddenGroupBuffs*: int index; text reason spellIDs unit
raw:st.C_VideoOptions.AreHighResTexturesAvailable*: int index; text reason unit; bool areAvailable
raw:st.C_VideoOptions.GetCurrentGameWindowSize*: int index; text reason size unit
raw:st.C_VideoOptions.GetDefaultGameWindowSize*: int index; text reason size unit
raw:st.C_VideoOptions.GetGameWindowSizes*: int index; text reason sizes unit
raw:st.C_VideoOptions.GetGxAdapterInfo*: int index; text adapters reason unit
raw:st.C_VideoOptions.IsLinearEnabledOnStart*: int index; text reason unit; bool isEnabled
raw:st.C_VideoOptions.IsOutlineModeSupported*: int index; text reason unit; bool isSupported
raw:st.C_VideoOptions.IsPBRWaterSupported*: int index; text reason unit; bool isSupported
raw:st.C_VideoOptions.IsSecondaryLightingSupported*: int index; text reason unit; bool isSupported
raw:st.C_VideoOptions.IsSpellVisualDensitySystemSupported*: int index; text reason unit; bool isSupported
raw:st.C_VignetteInfo.GetVignettes*: int index; text reason unit vignetteGUIDs
raw:st.C_WarbandScene.GetRandomEntryID*: int index; number warbandSceneID; text reason unit
raw:st.C_Weather.GetCurrentWeather*: int index; text info reason unit
raw:st.C_WorldLootObject.GetWorldLootObjectInfo*: int index; text info reason unit
raw:st.C_WorldLootObject.IsWorldLootObject*: int index; text reason unit; bool isWorldLootObject
raw:st.C_XMLUtil.GetTemplates*: int index; text reason templates unit
raw:st.C_ZoneAbility.GetActiveAbilities*: int index; text reason unit zoneAbilities
raw:st.CanAffordMerchantItem*: int index; text reason unit
raw:st.CanAutoSetGamePadCursorControl*: int index; text reason unit
raw:st.CanBeRaidTarget*: int index; text reason unit; bool result
raw:st.CanCancelScene*: int index; text reason unit
raw:st.CanChangePlayerDifficulty*: int index; text reason unit; bool canChange notOnCooldown
raw:st.CanComplainInboxItem*: int index; text reason unit
raw:st.CanCreateCharacter*: int index; text reason unit
raw:st.CanDualWield*: int index; text reason unit; bool result
raw:st.CanEditGuildBankTabInfo*: int index; text reason unit
raw:st.CanEditGuildEvent*: int index; text reason unit
raw:st.CanEditGuildInfo*: int index; text reason unit
raw:st.CanEditGuildTabInfo*: int index; text reason unit
raw:st.CanEditMOTD*: int index; text reason unit
raw:st.CanEditPublicNote*: int index; text reason unit
raw:st.CanEjectPassengerFromSeat*: int index; text reason unit; bool result
raw:st.CanExitVehicle*: int index; text reason unit
raw:st.CanGuildBankRepair*: int index; text reason unit
raw:st.CanGuildDemote*: int index; text reason unit
raw:st.CanGuildInvite*: int index; text reason unit
raw:st.CanGuildPromote*: int index; text reason unit
raw:st.CanGuildRemove*: int index; text reason unit
raw:st.CanHearthAndResurrectFromArea*: int index; text reason unit
raw:st.CanInspect*: int index; text reason unit; bool result
raw:st.CanLootUnit*: int index; text reason unit; bool canLoot hasLoot
raw:st.CanMapChangeDifficulty*: int index; text reason unit; bool canChange
raw:st.CanMerchantRepair*: int index; text reason unit
raw:st.CanPartyLFGBackfill*: int index; text reason unit
raw:st.CanPortGraveyard*: int index; text reason unit; bool canPortGraveyard
raw:st.CanReplaceGuildMaster*: int index; text reason unit
raw:st.CanScanResearchSite*: int index; text reason unit
raw:st.CanShowAchievementUI*: int index; text reason unit
raw:st.CanShowResetInstances*: int index; text reason unit; bool result
raw:st.CanShowSetRoleButton*: int index; text reason unit; bool result
raw:st.CanSignPetition*: int index; text reason unit
raw:st.CanSolveArtifact*: int index; text reason unit
raw:st.CanSwitchVehicleSeat*: int index; text reason unit; bool result
raw:st.CanUpgradeToCurrentExpansion*: int index; text reason unit; bool canUpgradeExpansion
raw:st.CanViewGuildRecipes*: int index; text reason unit
raw:st.CanWithdrawGuildBankMoney*: int index; text reason unit
raw:st.ConsoleGetAllCommands*: int index; text commands reason unit
raw:st.ConsoleGetColorFromType*: int index; text color reason unit
raw:st.ConsoleGetFontHeight*: int index; number fontHeightInPixels; text reason unit
raw:st.ConsoleIsActive*: int index; text reason unit; bool consoleIsActive
raw:st.CursorHasItem*: int index; text reason unit; bool result
raw:st.CursorHasMacro*: int index; text reason unit; bool result
raw:st.CursorHasMoney*: int index; text reason unit; bool result
raw:st.CursorHasSpell*: int index; text reason unit; bool result
raw:st.DoesCurrentLocaleSellExpansionLevels*: int index; text reason unit; bool regionSellsExpansions
raw:st.DoesInstanceTypeMatchBattlefieldMapSettings*: int index; text reason unit
raw:st.GetAbandonQuestName*: int index; text reason unit
raw:st.GetAccountExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetAchievementCategory*: int index; text reason unit
raw:st.GetAchievementComparisonInfo*: int index; text reason unit
raw:st.GetAchievementCriteriaInfo*: int index; text reason unit
raw:st.GetAchievementGuildRep*: int index; text reason unit
raw:st.GetAchievementInfo*: int index; text reason unit
raw:st.GetAchievementInfoFromCriteria*: int index; text reason unit
raw:st.GetAchievementLink*: int index; text reason unit
raw:st.GetAchievementNumCriteria*: int index; text reason unit
raw:st.GetAchievementSearchProgress*: int index; text reason unit
raw:st.GetAchievementSearchSize*: int index; text reason unit
raw:st.GetActionBarToggles*: int index; text reason unit
raw:st.GetActionInfo*: int index; text reason unit
raw:st.GetActiveLootRollIDs*: int index; text reason unit
raw:st.GetActiveQuestID*: int index; text reason unit
raw:st.GetActiveTitle*: int index; text reason unit
raw:st.GetAddOnCPUUsage*: int index; number result; text reason unit
raw:st.GetAddOnMemoryUsage*: int index; number result; text reason unit
raw:st.GetAllowLowLevelRaid*: int index; text reason unit; bool result
raw:st.GetAlternativeDefaultLanguage*: int index; text reason unit
raw:st.GetArchaeologyInfo*: int index; text reason unit
raw:st.GetArchaeologyRaceInfo*: int index; text reason unit
raw:st.GetArchaeologyRaceInfoByID*: int index; text reason unit
raw:st.GetAreaSpiritHealerTime*: int index; number result; text reason unit
raw:st.GetAreaText*: int index; text reason text unit
raw:st.GetArmorPenetration*: int index; number result; text reason unit
raw:st.GetArtifactInfoByRace*: int index; text reason unit
raw:st.GetArtifactProgress*: int index; text reason unit
raw:st.GetAutoDeclineGuildInvites*: int index; text reason unit; bool result
raw:st.GetAutoQuestPopUp*: int index; text reason unit
raw:st.GetAvailableBandwidth*: int index; number result; text reason unit
raw:st.GetAvailableLocaleInfo*: int index; text localeInfos reason unit
raw:st.GetAvailableLocales*: int index; text localeName reason unit
raw:st.GetAvailableQuestInfo*: int index; text reason unit
raw:st.GetAvailableTitle*: int index; text reason unit
raw:st.GetAverageItemLevel*: int index; text reason unit
raw:st.GetAvoidance*: int index; number result; text reason unit
raw:st.GetBackgroundLoadingStatus*: int index; number result; text reason unit
raw:st.GetBankSlotCost*: int index; text reason unit
raw:st.GetBaseDifficultyID*: int index; number baseDifficultyID; text reason unit
raw:st.GetBattlefieldArenaFaction*: int index; text reason unit
raw:st.GetBattlefieldInstanceExpiration*: int index; text reason unit
raw:st.GetBattlefieldPortExpiration*: int index; text reason unit
raw:st.GetBattlefieldStatus*: int index; text reason unit
raw:st.GetBattlefieldWinner*: int index; text reason unit
raw:st.GetBestRFChoice*: int index; text reason unit
raw:st.GetBindLocation*: int index; text reason result unit
raw:st.GetBlockChance*: int index; number result; text reason unit
raw:st.GetBuildInfo*: int index; number interfaceVersion; text buildDate buildInfo buildNumber buildVersion localizedVersion reason unit
raw:st.GetBuybackItemInfo*: int index; text reason unit
raw:st.GetBuybackItemLink*: int index; text reason unit
raw:st.GetCallPetSpellInfo*: int index; text reason unit
raw:st.GetCallstackHeight*: int index; number height; text reason unit
raw:st.GetCameraFOVDefaults*: int index; number fieldOfViewDegreesDefault fieldOfViewDegreesPlayerMax fieldOfViewDegreesPlayerMin; text reason unit
raw:st.GetCategoryAchievementPoints*: int index; text reason unit
raw:st.GetCategoryList*: int index; text reason unit
raw:st.GetCategoryNumAchievements*: int index; text reason unit
raw:st.GetCemeteryPreference*: int index; number result; text reason unit
raw:st.GetChannelDisplayInfo*: int index; text reason unit
raw:st.GetChannelList*: int index; text reason unit
raw:st.GetChannelName*: int index; text reason unit
raw:st.GetChatTypeIndex*: int index; text reason unit
raw:st.GetChatWindowChannels*: int index; text reason unit
raw:st.GetChatWindowInfo*: int index; text reason unit
raw:st.GetChatWindowMessages*: int index; text reason unit
raw:st.GetChatWindowSavedDimensions*: int index; text reason unit
raw:st.GetChatWindowSavedPosition*: int index; text reason unit
raw:st.GetClassicExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetClientDisplayExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetCombatRating*: int index; number result; text reason unit
raw:st.GetCombatRatingBonus*: int index; number result; text reason unit
raw:st.GetComboPoints*: int index; number result; text reason unit
raw:st.GetComparisonAchievementPoints*: int index; text reason unit
raw:st.GetComparisonCategoryNumAchievements*: int index; text reason unit
raw:st.GetComparisonStatistic*: int index; text reason unit
raw:st.GetCorpseRecoveryDelay*: int index; number result; text reason unit
raw:st.GetCreditsDisplayInfo*: int index; text info reason unit
raw:st.GetCritChance*: int index; number result; text reason unit
raw:st.GetCritChanceProvidesParryEffect*: int index; text reason unit; bool result
raw:st.GetCriteriaSpell*: int index; text reason unit
raw:st.GetCurrentArenaSeason*: int index; text reason unit
raw:st.GetCurrentArenaSeasonUsesTeams*: int index; text reason unit
raw:st.GetCurrentCinematicSummary*: int index; text reason summary unit
raw:st.GetCurrentEventID*: int index; number eventID; text reason unit
raw:st.GetCurrentGlyphNameForSpell*: int index; text reason unit
raw:st.GetCurrentGuildBankTab*: int index; text reason unit
raw:st.GetCurrentTitle*: int index; number result; text reason unit
raw:st.GetCursorCenterPosition*: int index; number posX posY; text reason unit
raw:st.GetCursorDelta*: int index; number deltaX deltaY; text reason unit
raw:st.GetCursorInfo*: int index; text reason unit
raw:st.GetCursorMoney*: int index; number amount; text reason unit
raw:st.GetCursorPosition*: int index; number posX posY; text reason unit
raw:st.GetDefaultLanguage*: int index; text reason unit
raw:st.GetDefaultScale*: int index; number scale; text reason unit
raw:st.GetDifficultyInfo*: int index; number maxPlayers minPlayers toggleDifficultyID; text instanceType name reason unit; bool displayHeroic displayMythic isChallengeMode isHeroic isLFR isUserSelectable
raw:st.GetDodgeChance*: int index; number result; text reason unit
raw:st.GetDodgeChanceFromAttribute*: int index; number result; text reason unit
raw:st.GetDownloadedPercentage*: int index; number result; text reason unit
raw:st.GetDuelerInfo*: int index; text reason unit
raw:st.GetDungeonDifficultyID*: int index; number result; text reason unit
raw:st.GetDungeonForRandomSlot*: int index; text reason unit
raw:st.GetEquipmentNameFromSpell*: int index; text reason unit
raw:st.GetErrorCallstackHeight*: int index; number height; text reason unit
raw:st.GetEventCPUUsage*: int index; number call_count call_time; text reason unit
raw:st.GetEventTime*: int index; number numExecutedHandlers slowestHandlerTime totalElapsedTime; text reason slowestHandlerName unit
raw:st.GetExpansionDisplayInfo*: int index; text info reason unit
raw:st.GetExpansionForLevel*: int index; number expansionLevel; text reason unit
raw:st.GetExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetExperience*: int index; text reason unit
raw:st.GetExpertise*: int index; number mainhandExpertise offhandExpertise rangedExpertise; text reason unit
raw:st.GetExpertisePercent*: int index; number mainhandExpertisePercent offhandExpertisePercent rangedExpertisePercent; text reason unit
raw:st.GetFactionPanelThemeByIndex*: int index; text reason unit
raw:st.GetFileStreamingStatus*: int index; number result; text reason unit
raw:st.GetFilteredAchievementID*: int index; text reason unit
raw:st.GetFirstBagBankSlotIndex*: int index; text reason unit
raw:st.GetFollowerTypeIDFromSpell*: int index; text reason unit
raw:st.GetFonts*: int index; text fontNames reason unit
raw:st.GetFunctionCPUUsage*: int index; number call_count call_time; text reason unit
raw:st.GetGameMessageInfo*: int index; number soundKitID voiceID; text errorName reason unit
raw:st.GetGameTime*: int index; number hour minute; text reason unit
raw:st.GetGlyphClearInfo*: int index; text reason unit
raw:st.GetGreetingText*: int index; text reason unit
raw:st.GetGroupMemberCounts*: int index; text reason unit
raw:st.GetGroupPreviewTalentPointsSpent*: int index; text reason unit
raw:st.GetGuildAchievementMemberInfo*: int index; text reason unit
raw:st.GetGuildAchievementMembers*: int index; text reason unit
raw:st.GetGuildAchievementNumMembers*: int index; text reason unit
raw:st.GetGuildBankItemInfo*: int index; text reason unit
raw:st.GetGuildBankItemLink*: int index; text reason unit
raw:st.GetGuildBankMoney*: int index; text reason unit
raw:st.GetGuildBankMoneyTransaction*: int index; text reason unit
raw:st.GetGuildBankTabCost*: int index; text reason unit
raw:st.GetGuildBankTabInfo*: int index; text reason unit
raw:st.GetGuildBankTabPermissions*: int index; text reason unit
raw:st.GetGuildBankText*: int index; text reason unit
raw:st.GetGuildBankTransaction*: int index; text reason unit
raw:st.GetGuildBankWithdrawGoldLimit*: int index; text reason unit
raw:st.GetGuildBankWithdrawMoney*: int index; text reason unit
raw:st.GetGuildCategoryList*: int index; text reason unit
raw:st.GetGuildChallengeInfo*: int index; text reason unit
raw:st.GetGuildCharterCost*: int index; text reason unit
raw:st.GetGuildFactionGroup*: int index; text reason unit
raw:st.GetGuildInfo*: int index; text reason unit
raw:st.GetGuildLogoInfo*: int index; text reason unit
raw:st.GetGuildNewsFilters*: int index; text reason unit
raw:st.GetGuildPerkInfo*: int index; text reason unit
raw:st.GetGuildRecipeInfoPostQuery*: int index; text reason unit
raw:st.GetGuildRecipeMember*: int index; text reason unit
raw:st.GetGuildRenameRequired*: int index; text reason unit
raw:st.GetGuildRewardInfo*: int index; text reason unit
raw:st.GetGuildTabardFiles*: int index; text reason unit
raw:st.GetHaste*: int index; number result; text reason unit
raw:st.GetHealthRegen*: int index; number combatHealthRegen healthRegen; text reason unit
raw:st.GetHealthRegenFromSpirit*: int index; number combatHealthRegen healthRegen; text reason unit
raw:st.GetHitModifier*: int index; number result; text reason unit
raw:st.GetInboxHeaderInfo*: int index; text reason unit
raw:st.GetInboxInvoiceInfo*: int index; text reason unit
raw:st.GetInboxNumItems*: int index; text reason unit
raw:st.GetInboxText*: int index; text reason unit
raw:st.GetInspectArenaData*: int index; text reason unit
raw:st.GetInspectHonorData*: int index; text reason unit
raw:st.GetInstanceBootTimeRemaining*: int index; number result; text reason unit
raw:st.GetInstanceInfo*: int index; number difficultyID dynamicDifficulty instanceGroupSize instanceID lfgDungeonID maxPlayers; text difficultyName instanceType name reason unit; bool hasWorldTier isDynamic
raw:st.GetInstanceLockTimeRemaining*: int index; number encountersCompleted encountersTotal timeLeft; text reason unit; bool extending
raw:st.GetInstanceLockTimeRemainingEncounter*: int index; text encounterName reason texture unit; bool ineligible isKilled
raw:st.GetInventoryAlertStatus*: int index; text reason unit
raw:st.GetInventoryItemBroken*: int index; text reason unit
raw:st.GetInventoryItemCount*: int index; text reason unit
raw:st.GetInventoryItemDurability*: int index; text reason unit
raw:st.GetInventoryItemEquippedUnusable*: int index; text reason unit
raw:st.GetInventoryItemID*: int index; text reason unit
raw:st.GetInventoryItemLink*: int index; text reason unit
raw:st.GetInventoryItemQuality*: int index; text reason unit
raw:st.GetInventoryItemTexture*: int index; text reason unit
raw:st.GetInventoryItemsForSlot*: int index; text reason unit
raw:st.GetInviteConfirmationInfo*: int index; text reason unit
raw:st.GetItemLevelColor*: int index; text reason unit
raw:st.GetJournalInfoForSpellConfirmation*: int index; text reason unit
raw:st.GetKeysArray*: int index; text reason unit
raw:st.GetLFDChoiceCollapseState*: int index; text reason unit
raw:st.GetLFDChoiceEnabledState*: int index; text reason unit
raw:st.GetLFDChoiceOrder*: int index; text reason unit
raw:st.GetLFDLockInfo*: int index; text reason unit
raw:st.GetLFDLockPlayerCount*: int index; text reason unit
raw:st.GetLFDRoleLockInfo*: int index; text reason unit
raw:st.GetLFDRoleRestrictions*: int index; text reason unit
raw:st.GetLFGBootProposal*: int index; text reason unit
raw:st.GetLFGCategoryForID*: int index; text reason unit
raw:st.GetLFGCompletionReward*: int index; text reason unit
raw:st.GetLFGCompletionRewardItem*: int index; text reason unit
raw:st.GetLFGCompletionRewardItemLink*: int index; text reason unit
raw:st.GetLFGDeserterExpiration*: int index; text reason unit
raw:st.GetLFGDungeonEncounterInfo*: int index; text reason unit
raw:st.GetLFGDungeonInfo*: int index; text reason unit
raw:st.GetLFGDungeonNumEncounters*: int index; text reason unit
raw:st.GetLFGDungeonRewardCapInfo*: int index; text reason unit
raw:st.GetLFGDungeonRewardInfo*: int index; text reason unit
raw:st.GetLFGDungeonRewards*: int index; text reason unit
raw:st.GetLFGDungeonShortageRewardInfo*: int index; text reason unit
raw:st.GetLFGInfoServer*: int index; text reason unit
raw:st.GetLFGInviteRoleAvailability*: int index; text reason unit
raw:st.GetLFGInviteRoleRestrictions*: int index; text reason unit
raw:st.GetLFGProposal*: int index; text reason unit
raw:st.GetLFGProposalEncounter*: int index; text reason unit
raw:st.GetLFGProposalMember*: int index; text reason unit
raw:st.GetLFGQueueStats*: int index; text reason unit
raw:st.GetLFGQueuedList*: int index; text reason unit
raw:st.GetLFGRandomDungeonInfo*: int index; text reason unit
raw:st.GetLFGReadyCheckUpdate*: int index; text reason unit
raw:st.GetLFGReadyCheckUpdateBattlegroundInfo*: int index; text reason unit
raw:st.GetLFGRoleShortageRewards*: int index; text reason unit
raw:st.GetLFGRoleUpdate*: int index; text reason unit
raw:st.GetLFGRoleUpdateBattlegroundInfo*: int index; text reason unit
raw:st.GetLFGRoleUpdateSlot*: int index; text reason unit
raw:st.GetLFGRoles*: int index; text reason unit
raw:st.GetLFGSuspendedPlayers*: int index; text reason unit
raw:st.GetLanguageByIndex*: int index; text reason unit
raw:st.GetLatestCompletedAchievements*: int index; text reason unit
raw:st.GetLatestThreeSenders*: int index; text reason unit
raw:st.GetLegacyRaidDifficultyID*: int index; number result; text reason unit
raw:st.GetLifesteal*: int index; number result; text reason unit
raw:st.GetLoadedMapScene*: int index; text reason unit
raw:st.GetLocalGameTime*: int index; number hour minute; text reason unit
raw:st.GetLocale*: int index; text localeName reason unit
raw:st.GetLooseMacroIcons*: int index; text reason unit
raw:st.GetLooseMacroItemIcons*: int index; text reason unit
raw:st.GetLootRollItemInfo*: int index; text reason unit
raw:st.GetLootSlotInfo*: int index; text reason unit
raw:st.GetLootSlotLink*: int index; text reason unit
raw:st.GetLootSlotType*: int index; text reason unit
raw:st.GetLootThreshold*: int index; text reason unit
raw:st.GetMacroIcons*: int index; text reason unit
raw:st.GetMacroInfo*: int index; text reason unit
raw:st.GetMacroItemIcons*: int index; text reason unit
raw:st.GetMacroSpell*: int index; text reason unit
raw:st.GetManaRegen*: int index; number baseManaRegen castingManaRegen; text reason unit
raw:st.GetManaRegenFromSpirit*: int index; number combatPowerRegen powerRegen; text reason unit
raw:st.GetMasterLootCandidate*: int index; text reason unit
raw:st.GetMastery*: int index; number result; text reason unit
raw:st.GetMasteryEffect*: int index; number bonusCoefficient masteryEffect; text reason unit
raw:st.GetMaxBattlefieldID*: int index; text reason unit
raw:st.GetMaxLevelForExpansionLevel*: int index; number maxLevel; text reason unit
raw:st.GetMaxLevelForLatestExpansion*: int index; number maxLevel; text reason unit
raw:st.GetMaxLevelForPlayerExpansion*: int index; number maxLevel; text reason unit
raw:st.GetMaxPlayerLevel*: int index; number maxPlayerLevel; text reason unit
raw:st.GetMaximumExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetMeleeHaste*: int index; number result; text reason unit
raw:st.GetMerchantFilter*: int index; text reason unit
raw:st.GetMerchantItemCostInfo*: int index; text reason unit
raw:st.GetMerchantItemCostItem*: int index; text reason unit
raw:st.GetMerchantItemID*: int index; text reason unit
raw:st.GetMerchantItemInfo*: int index; text reason unit
raw:st.GetMerchantItemLink*: int index; text reason unit
raw:st.GetMerchantItemMaxStack*: int index; text reason unit
raw:st.GetMerchantNumItems*: int index; text reason unit
raw:st.GetMinimapZoneText*: int index; text reason text unit
raw:st.GetMinimumExpansionLevel*: int index; number expansionLevel; text reason unit
raw:st.GetMirrorTimerInfo*: int index; number maxValue paused scale spellID startValue; text label name reason unit
raw:st.GetModResilienceDamageReduction*: int index; number result; text reason unit
raw:st.GetMouseButtonClicked*: int index; text buttonName reason unit
raw:st.GetMouseFoci*: int index; text reason region unit
raw:st.GetMovieDownloadProgress*: int index; number downloaded total; text reason unit; bool inProgress
raw:st.GetMultiCastTotemSpells*: int index; text reason unit
raw:st.GetNativeRealmID*: int index; number nativeRealmID; text reason unit
raw:st.GetNegativeCorruptionEffectInfo*: int index; text corruptionEffects reason unit
raw:st.GetNetIpTypes*: int index; text ipTypes reason unit
raw:st.GetNextAchievement*: int index; text reason unit
raw:st.GetNextAvailableRaidTargetMarkerIndex*: int index; number nextAvailableRaidTargetMarkerIndex; text reason unit
raw:st.GetNextCompleatedTutorial*: int index; text reason unit
raw:st.GetNextPendingInviteConfirmation*: int index; text reason unit
raw:st.GetNormalizedRealmName*: int index; text reason result unit
raw:st.GetNumArchaeologyRaces*: int index; text reason unit
raw:st.GetNumArenaOpponentSpecs*: int index; text reason unit
raw:st.GetNumArenaOpponents*: int index; text reason unit
raw:st.GetNumArtifactsByRace*: int index; text reason unit
raw:st.GetNumAutoQuestPopUps*: int index; text reason unit
raw:st.GetNumBankSlots*: int index; text reason unit
raw:st.GetNumBattlefieldFlagPositions*: int index; text reason unit
raw:st.GetNumBattlefieldScores*: int index; text reason unit
raw:st.GetNumBattlegroundTypes*: int index; text reason unit
raw:st.GetNumBuybackItems*: int index; text reason unit
raw:st.GetNumClasses*: int index; text reason unit
raw:st.GetNumCompletedAchievements*: int index; text reason unit
raw:st.GetNumDisplayChannels*: int index; text reason unit
raw:st.GetNumDungeonForRandomSlot*: int index; text reason unit
raw:st.GetNumExpansions*: int index; number numExpansions; text reason unit
raw:st.GetNumFilteredAchievements*: int index; text reason unit
raw:st.GetNumGroupChannels*: int index; text reason unit
raw:st.GetNumGroupMembers*: int index; text reason unit
raw:st.GetNumGuildBankMoneyTransactions*: int index; text reason unit
raw:st.GetNumGuildBankTabs*: int index; text reason unit
raw:st.GetNumGuildBankTransactions*: int index; text reason unit
raw:st.GetNumGuildChallenges*: int index; text reason unit
raw:st.GetNumGuildMembers*: int index; text reason unit
raw:st.GetNumGuildNews*: int index; text reason unit
raw:st.GetNumGuildPerks*: int index; text reason unit
raw:st.GetNumGuildRewards*: int index; text reason unit
raw:st.GetNumLanguages*: int index; text reason unit
raw:st.GetNumLootItems*: int index; text reason unit
raw:st.GetNumMacros*: int index; text reason unit
raw:st.GetNumMembersInRank*: int index; text reason unit
raw:st.GetNumPetitionNames*: int index; text reason unit
raw:st.GetNumQuestChoices*: int index; text reason unit
raw:st.GetNumQuestCurrencies*: int index; text reason unit
raw:st.GetNumQuestItemDrops*: int index; text reason unit
raw:st.GetNumQuestItems*: int index; text reason unit
raw:st.GetNumQuestLeaderBoards*: int index; text reason unit
raw:st.GetNumQuestLogChoices*: int index; text reason unit
raw:st.GetNumQuestLogRewardCurrencies*: int index; text reason unit
raw:st.GetNumQuestLogRewards*: int index; text reason unit
raw:st.GetNumQuestRewards*: int index; text reason unit
raw:st.GetNumRFDungeons*: int index; text reason unit
raw:st.GetNumRandomDungeons*: int index; text reason unit
raw:st.GetNumRandomScenarios*: int index; text reason unit
raw:st.GetNumRoutes*: int index; text reason unit
raw:st.GetNumSavedInstances*: int index; text reason unit
raw:st.GetNumSavedWorldBosses*: int index; text reason unit
raw:st.GetNumShapeshiftForms*: int index; text reason unit
raw:st.GetNumSpecGroups*: int index; text reason unit
raw:st.GetNumSpecializations*: int index; text reason unit
raw:st.GetNumSpellTabs*: int index; text reason unit
raw:st.GetNumSubgroupMembers*: int index; text reason unit
raw:st.GetNumTalents*: int index; text reason unit
raw:st.GetNumTitles*: int index; number result; text reason unit
raw:st.GetNumTotemSlots*: int index; number numSlots; text reason unit
raw:st.GetNumTrackedAchievements*: int index; text reason unit
raw:st.GetNumTrainerServices*: int index; text reason unit
raw:st.GetNumUnspentTalents*: int index; text reason unit
raw:st.GetNumWarGameTypes*: int index; text reason unit
raw:st.GetOSLocale*: int index; text localeName reason unit
raw:st.GetOffhandHitModifier*: int index; number result; text reason unit
raw:st.GetOptOutOfLoot*: int index; text reason unit
raw:st.GetOverrideAPBySpellPower*: int index; number result; text reason unit
raw:st.GetOverrideSpellPowerByAP*: int index; number result; text reason unit
raw:st.GetPVPDesired*: int index; text reason unit; bool result
raw:st.GetPVPGearStatRules*: int index; text reason unit; bool result
raw:st.GetPVPLifetimeStats*: int index; number lifetimeHonorableKills lifetimeMaxPVPRank; text reason unit
raw:st.GetPVPRoles*: int index; text reason unit
raw:st.GetPVPSessionStats*: int index; number dishonorableKills honorableKills; text reason unit
raw:st.GetPVPTimer*: int index; number result; text reason unit
raw:st.GetPVPYesterdayStats*: int index; number dishonorableKills honorableKills; text reason unit
raw:st.GetParryChance*: int index; number result; text reason unit
raw:st.GetParryChanceFromAttribute*: int index; number result; text reason unit
raw:st.GetPartyAssignment*: int index; text reason unit
raw:st.GetPartyLFGBackfillInfo*: int index; text reason unit
raw:st.GetPartyLFGID*: int index; text reason unit
raw:st.GetPendingGlyphName*: int index; text reason unit
raw:st.GetPersonalRatedInfo*: int index; text reason unit
raw:st.GetPetActionInfo*: int index; text reason unit
raw:st.GetPetCritChance*: int index; number meleeCrit spellCrit; text reason unit
raw:st.GetPetDodgeChance*: int index; number result; text reason unit
raw:st.GetPetExperience*: int index; text reason unit
raw:st.GetPetHitChanceModifier*: int index; number result; text reason unit
raw:st.GetPetIcon*: int index; text reason unit
raw:st.GetPetMeleeHaste*: int index; number result; text reason unit
raw:st.GetPetSpellBonusDamage*: int index; number result; text reason unit
raw:st.GetPetSpellHitChanceModifier*: int index; number result; text reason unit
raw:st.GetPetitionInfo*: int index; text reason unit
raw:st.GetPetitionNameInfo*: int index; text reason unit
raw:st.GetPhysicalScreenSize*: int index; number sizeX sizeY; text reason unit
raw:st.GetPlayerInfoByGUID*: int index; number level sex; text englishClass englishRace localizedClass localizedRace name realmName reason unit
raw:st.GetPlayersOnServer*: int index; text reason unit
raw:st.GetPossessInfo*: int index; text reason unit
raw:st.GetPowerRegen*: int index; number basePowerRegen castingPowerRegen; text reason unit
raw:st.GetPowerRegenForPowerType*: int index; number basePowerRegen castingPowerRegen; text reason unit
raw:st.GetPrevCompleatedTutorial*: int index; text reason unit
raw:st.GetPreviousAchievement*: int index; text reason unit
raw:st.GetProfessionInfo*: int index; text reason unit
raw:st.GetProfessions*: int index; text reason unit
raw:st.GetProgressText*: int index; text reason unit
raw:st.GetProtocolTypes*: int index; text protocolTypes reason unit
raw:st.GetPvpPowerDamage*: int index; number result; text reason unit
raw:st.GetPvpPowerHealing*: int index; number result; text reason unit
raw:st.GetPvpTalentInfoByID*: int index; text reason unit
raw:st.GetPvpTalentLink*: int index; text reason unit
raw:st.GetQuestBackgroundMaterial*: int index; text reason unit
raw:st.GetQuestFactionGroup*: int index; text reason unit
raw:st.GetQuestID*: int index; text reason unit
raw:st.GetQuestIndexForTimer*: int index; text reason unit
raw:st.GetQuestIndexForWatch*: int index; text reason unit
raw:st.GetQuestItemInfo*: int index; text reason unit
raw:st.GetQuestItemInfoLootType*: int index; text reason unit
raw:st.GetQuestItemLink*: int index; text reason unit
raw:st.GetQuestLink*: int index; text reason unit
raw:st.GetQuestLogChoiceInfo*: int index; text reason unit
raw:st.GetQuestLogChoiceInfoLootType*: int index; text reason unit
raw:st.GetQuestLogCompletionText*: int index; text reason unit
raw:st.GetQuestLogCriteriaSpell*: int index; text reason unit
raw:st.GetQuestLogIndexByID*: int index; text reason unit
raw:st.GetQuestLogItemDrop*: int index; text reason unit
raw:st.GetQuestLogItemLink*: int index; text reason unit
raw:st.GetQuestLogLeaderBoard*: int index; text reason unit
raw:st.GetQuestLogPushable*: int index; text reason unit
raw:st.GetQuestLogQuestText*: int index; text reason unit
raw:st.GetQuestLogRequiredMoney*: int index; text reason unit
raw:st.GetQuestLogRewardArtifactXP*: int index; text reason unit
raw:st.GetQuestLogRewardHonor*: int index; text reason unit
raw:st.GetQuestLogRewardInfo*: int index; text reason unit
raw:st.GetQuestLogRewardMoney*: int index; text reason unit
raw:st.GetQuestLogRewardSkillPoints*: int index; text reason unit
raw:st.GetQuestLogRewardTitle*: int index; text reason unit
raw:st.GetQuestLogRewardXP*: int index; text reason unit
raw:st.GetQuestLogSelectedID*: int index; text reason unit
raw:st.GetQuestLogSelection*: int index; text reason unit
raw:st.GetQuestLogSpecialItemInfo*: int index; text reason unit
raw:st.GetQuestLogTitle*: int index; text reason unit
raw:st.GetQuestMoneyToGet*: int index; text reason unit
raw:st.GetQuestObjectiveInfo*: int index; text reason unit
raw:st.GetQuestPOIBlobCount*: int index; text reason unit
raw:st.GetQuestPOILeaderBoard*: int index; text reason unit
raw:st.GetQuestPortraitGiver*: int index; text reason unit
raw:st.GetQuestPortraitTurnIn*: int index; text reason unit
raw:st.GetQuestProgressBarPercent*: int index; text reason unit
raw:st.GetQuestReward*: int index; text reason unit
raw:st.GetQuestText*: int index; text reason unit
raw:st.GetQuestUiMapID*: int index; text reason unit
raw:st.GetRFDungeonInfo*: int index; text reason unit
raw:st.GetRaidDifficultyID*: int index; number result; text reason unit
raw:st.GetRaidRosterInfo*: int index; text reason unit
raw:st.GetRaidTargetIndex*: int index; number result; text reason unit
raw:st.GetRandomDungeonBestChoice*: int index; text reason unit
raw:st.GetRandomScenarioBestChoice*: int index; text reason unit
raw:st.GetRandomScenarioInfo*: int index; text reason unit
raw:st.GetRangedCritChance*: int index; number result; text reason unit
raw:st.GetRangedHaste*: int index; number quiverHaste result; text reason unit
raw:st.GetRangedHitModifier*: int index; number result; text reason unit
raw:st.GetRatedBattleGroundInfo*: int index; text reason unit
raw:st.GetReadyCheckStatus*: int index; text reason unit
raw:st.GetRealZoneText*: int index; text reason text unit
raw:st.GetRealmID*: int index; number realmID; text reason unit
raw:st.GetRealmName*: int index; text realmName reason unit
raw:st.GetRepairAllCost*: int index; text reason unit
raw:st.GetResSicknessDuration*: int index; text reason result unit
raw:st.GetRestState*: int index; number exhaustionID factor; text name reason unit
raw:st.GetRewardArtifactXP*: int index; text reason unit
raw:st.GetRewardHonor*: int index; text reason unit
raw:st.GetRewardMoney*: int index; text reason unit
raw:st.GetRewardPackArtifactPower*: int index; text reason unit
raw:st.GetRewardPackCurrencies*: int index; text reason unit
raw:st.GetRewardPackItems*: int index; text reason unit
raw:st.GetRewardPackMoney*: int index; text reason unit
raw:st.GetRewardPackTitle*: int index; text reason unit
raw:st.GetRewardPackTitleName*: int index; text reason unit
raw:st.GetRewardSkillPoints*: int index; text reason unit
raw:st.GetRewardText*: int index; text reason unit
raw:st.GetRewardTitle*: int index; text reason unit
raw:st.GetRewardXP*: int index; text reason unit
raw:st.GetRuneCount*: int index; number result; text reason unit
raw:st.GetSavedInstanceChatLink*: int index; text reason unit
raw:st.GetSavedInstanceInfo*: int index; text reason unit
raw:st.GetSavedWorldBossInfo*: int index; text reason unit
raw:st.GetScenariosChoiceOrder*: int index; text reason unit
raw:st.GetScreenDPIScale*: int index; number scale; text reason unit
raw:st.GetScreenHeight*: int index; number height; text reason unit
raw:st.GetScreenWidth*: int index; number width; text reason unit
raw:st.GetScriptBucketThrottleLimits*: int index; text limits reason unit
raw:st.GetScriptCPUUsage*: int index; number result; text reason unit
raw:st.GetSecondsUntilParentalControlsKick*: int index; number remaining; text reason unit
raw:st.GetSelectedArtifactInfo*: int index; text reason unit
raw:st.GetSelectedWarGameType*: int index; text reason unit
raw:st.GetSendMailCOD*: int index; text reason unit
raw:st.GetSendMailMoney*: int index; text reason unit
raw:st.GetSendMailPrice*: int index; text reason unit
raw:st.GetServerExpansionLevel*: int index; number serverExpansionLevel; text reason unit
raw:st.GetServerTime*: int index; number time; text reason unit
raw:st.GetShapeshiftForm*: int index; text reason unit
raw:st.GetShapeshiftFormID*: int index; text reason unit
raw:st.GetShapeshiftFormInfo*: int index; text reason unit
raw:st.GetSheathState*: int index; number result; text reason unit
raw:st.GetShieldBlock*: int index; number result; text reason unit
raw:st.GetSkillLineDisplayNameForRace*: int index; text reason unit
raw:st.GetSourceLocation*: int index; text location reason unit
raw:st.GetSpecializationInfoByID*: int index; text reason unit
raw:st.GetSpecializationInfoForClassID*: int index; number icon id masterySpell1 masterySpell2; text description name reason role unit; bool allowedForBoost recommended
raw:st.GetSpecializationInfoForSpecID*: int index; number icon id masterySpell1 masterySpell2; text description name reason role unit; bool allowedForBoost recommended
raw:st.GetSpecializationNameForSpecID*: int index; text name reason unit
raw:st.GetSpecializationRole*: int index; text reason unit
raw:st.GetSpecializationRoleEnum*: int index; text reason unit
raw:st.GetSpecializationRoleEnumByID*: int index; text reason unit
raw:st.GetSpecializationSystem*: int index; number system; text reason unit
raw:st.GetSpellAutocast*: int index; text reason unit
raw:st.GetSpellAvailableLevel*: int index; text reason unit
raw:st.GetSpellBonusDamage*: int index; number result; text reason unit
raw:st.GetSpellBonusHealing*: int index; number result; text reason unit
raw:st.GetSpellConfirmationPromptsInfo*: int index; text reason unit
raw:st.GetSpellCritChance*: int index; number result; text reason unit
raw:st.GetSpellHitModifier*: int index; number result; text reason unit
raw:st.GetSpellPenetration*: int index; number result; text reason unit
raw:st.GetSpellTabInfo*: int index; text reason unit
raw:st.GetStatistic*: int index; text reason unit
raw:st.GetStatisticsCategoryList*: int index; text reason unit
raw:st.GetSturdiness*: int index; number result; text reason unit
raw:st.GetSubZoneText*: int index; text reason text unit
raw:st.GetTabardCreationCost*: int index; text reason unit
raw:st.GetTalentPrereqs*: int index; text reason unit
raw:st.GetTalentTierInfo*: int index; text reason unit
raw:st.GetTaskInfo*: int index; text reason unit
raw:st.GetTasksTable*: int index; text reason unit
raw:st.GetTaxiBenchmarkMode*: int index; text reason unit; bool result
raw:st.GetTaxiMapID*: int index; text reason unit
raw:st.GetTitleName*: int index; text reason titleString unit; bool playerTitle
raw:st.GetTitleText*: int index; text reason unit
raw:st.GetTotalAchievementPoints*: int index; text reason unit
raw:st.GetTotemCannotDismiss*: int index; text reason unit; bool cannotDismiss
raw:st.GetTotemDuration*: int index; text duration reason unit
raw:st.GetTotemInfo*: int index; number duration icon modRate spellID startTime; text reason totemName unit; bool haveTotem
raw:st.GetTrackedAchievements*: int index; text reason unit
raw:st.GetTradePlayerItemInfo*: int index; text reason unit
raw:st.GetTradePlayerItemLink*: int index; text reason unit
raw:st.GetTradeTargetItemInfo*: int index; text reason unit
raw:st.GetTradeTargetItemLink*: int index; text reason unit
raw:st.GetTrainerSelectionIndex*: int index; text reason unit
raw:st.GetTrainerServiceAbilityReq*: int index; text reason unit
raw:st.GetTrainerServiceCost*: int index; text reason unit
raw:st.GetTrainerServiceInfo*: int index; text reason unit
raw:st.GetTrainerServiceNumAbilityReq*: int index; text reason unit
raw:st.GetTrainerServiceSkillLine*: int index; text reason unit
raw:st.GetTrainerServiceSkillReq*: int index; text reason unit
raw:st.GetTrainerServiceStepIndex*: int index; text reason unit
raw:st.GetTrainerServiceTypeFilter*: int index; text reason unit
raw:st.GetTrainerTradeskillRankValues*: int index; text reason unit
raw:st.GetTutorialsEnabled*: int index; text reason unit
raw:st.GetUICameraInfo*: int index; number animFrame animID animVariation lookAtX lookAtY lookAtZ posX posY posZ; text reason unit; bool useModelCenter
raw:st.GetUITextureKitInfo*: int index; text reason unit
raw:st.GetUnitChargedPowerPoints*: int index; text pointIndices reason unit
raw:st.GetUnitEmpowerHoldAtMaxTime*: int index; number holdAtMaxTime; text reason unit
raw:st.GetUnitEmpowerMinHoldTime*: int index; number minHoldTime; text reason unit
raw:st.GetUnitEmpowerStageDuration*: int index; number duration; text reason unit
raw:st.GetUnitHealthModifier*: int index; number result; text reason unit
raw:st.GetUnitMaxHealthModifier*: int index; number result; text reason unit
raw:st.GetUnitPowerBarInfo*: int index; text info reason unit
raw:st.GetUnitPowerBarInfoByID*: int index; text info reason unit
raw:st.GetUnitPowerBarStrings*: int index; text cost name reason tooltip unit
raw:st.GetUnitPowerBarStringsByID*: int index; text cost name reason tooltip unit
raw:st.GetUnitPowerBarTextureInfo*: int index; number colorA colorB colorG colorR texture; text reason unit
raw:st.GetUnitPowerBarTextureInfoByID*: int index; number colorA colorB colorG colorR texture; text reason unit
raw:st.GetUnitPowerModifier*: int index; number result; text reason unit
raw:st.GetUnitSpeed*: int index; number currentSpeed flightSpeed runSpeed swimSpeed; text reason unit
raw:st.GetUnitTotalModifiedMaxHealthPercent*: int index; number result; text reason unit
raw:st.GetUnspentTalentPoints*: int index; text reason unit
raw:st.GetUpgradeExpansionLevel*: int index; number upgradeExpansionLevel; text reason unit
raw:st.GetValuesArray*: int index; text reason unit
raw:st.GetVehicleUIIndicator*: int index; number backgroundTextureID numSeatIndicators; text reason unit
raw:st.GetVehicleUIIndicatorSeat*: int index; number virtualSeatIndex xPos yPos; text reason unit
raw:st.GetVersatilityBonus*: int index; number result; text reason unit
raw:st.GetWarGameTypeInfo*: int index; text reason unit
raw:st.GetWorldMapActionButtonSpellInfo*: int index; text reason unit
raw:st.GetWorldPVPQueueStatus*: int index; text reason unit
raw:st.GetXPExhaustion*: int index; number result; text reason unit
raw:st.GetZoneText*: int index; text reason text unit
raw:st.HasAPEffectsSpellPower*: int index; text reason unit; bool result
raw:st.HasArtifactEquipped*: int index; text reason unit
raw:st.HasAttachedGlyph*: int index; text reason unit
raw:st.HasCompletedAnyAchievement*: int index; text reason unit
raw:st.HasDualWieldPenalty*: int index; text reason unit; bool result
raw:st.HasFullControl*: int index; text reason unit; bool result
raw:st.HasIgnoreDualWieldWeapon*: int index; text reason unit; bool result
raw:st.HasInboxItem*: int index; text reason unit
raw:st.HasKey*: int index; text reason unit; bool hasKey
raw:st.HasLFGRestrictions*: int index; text reason unit
raw:st.HasLootSpecializations*: int index; text reason unit; bool hasLootSpecializations
raw:st.HasNewMail*: int index; text reason unit
raw:st.HasNoReleaseAura*: int index; number longestDuration; text reason unit; bool hasCannotReleaseEffect hasUntilCancelledDuration
raw:st.HasPendingGlyphCast*: int index; text reason unit
raw:st.HasPetUI*: int index; text reason unit
raw:st.HasSPEffectsAttackPower*: int index; text reason unit; bool result
raw:st.HasSendMailItem*: int index; text reason unit
raw:st.InCinematic*: int index; text reason unit; bool inCinematic
raw:st.InGuildParty*: int index; text reason unit
raw:st.IsAchievementEligible*: int index; text reason unit
raw:st.IsActive*: int index; text reason unit; bool isActive
raw:st.IsActiveBattlefieldArena*: int index; text reason unit
raw:st.IsActiveQuestTrivial*: int index; text reason unit
raw:st.IsAdvancedFlyableArea*: int index; text reason unit; bool result
raw:st.IsAllowedToUserTeleport*: int index; text reason unit
raw:st.IsAltKeyDown*: int index; text reason unit; bool down
raw:st.IsArenaSkirmish*: int index; text reason unit
raw:st.IsArtifactCompletionHistoryAvailable*: int index; text reason unit
raw:st.IsBattlefieldArena*: int index; text reason unit
raw:st.IsBetaBuild*: int index; text reason unit; bool isBetaBuild
raw:st.IsCastingGlyph*: int index; text reason unit
raw:st.IsCemeterySelectionAvailable*: int index; text reason unit; bool result
raw:st.IsChannelModerator*: int index; text reason unit
raw:st.IsChannelOwner*: int index; text reason unit
raw:st.IsChatChannelRaid*: int index; text reason unit
raw:st.IsColdSwapFeatureEnabled*: int index; text reason unit
raw:st.IsCollisionEnabled*: int index; text reason unit; bool result
raw:st.IsControlKeyDown*: int index; text reason unit; bool down
raw:st.IsCpuBound*: int index; text reason unit; bool isCpuBound
raw:st.IsCurrentQuestFailed*: int index; text reason unit
raw:st.IsCursorVisible*: int index; text reason unit; bool visible
raw:st.IsDebugBuild*: int index; text reason unit; bool isDebugBuild
raw:st.IsDemonHunterAvailable*: int index; text reason unit; bool available
raw:st.IsDisplayChannelModerator*: int index; text reason unit
raw:st.IsDisplayChannelOwner*: int index; text reason unit
raw:st.IsDrivableArea*: int index; text reason unit; bool result
raw:st.IsDualWielding*: int index; text reason unit; bool result
raw:st.IsEveryoneAssistant*: int index; text reason unit
raw:st.IsFactionInactive*: int index; text reason unit
raw:st.IsFalling*: int index; text reason unit; bool result
raw:st.IsFishingLoot*: int index; text reason unit
raw:st.IsFlyableArea*: int index; text reason unit; bool result
raw:st.IsFlying*: int index; text reason unit; bool result
raw:st.IsGuildLeader*: int index; text reason unit; bool result
raw:st.IsGuildMember*: int index; text reason unit
raw:st.IsInActiveWorldPVP*: int index; text reason unit
raw:st.IsInCinematicScene*: int index; text reason unit
raw:st.IsInGroup*: int index; text reason unit
raw:st.IsInGuild*: int index; text reason unit; bool result
raw:st.IsInInstance*: int index; text instanceType reason unit; bool isInInstance
raw:st.IsInLFGDungeon*: int index; text reason unit
raw:st.IsInRaid*: int index; text reason unit
raw:st.IsIndoors*: int index; text reason unit; bool result
raw:st.IsInventoryItemLocked*: int index; text reason unit
raw:st.IsInventoryItemProfessionBag*: int index; text reason unit
raw:st.IsItemPreferredArmorType*: int index; text reason unit; bool isItemPreferredArmorType
raw:st.IsLFGComplete*: int index; text reason unit
raw:st.IsLFGDungeonJoinable*: int index; text reason unit
raw:st.IsLeftAltKeyDown*: int index; text reason unit; bool down
raw:st.IsLeftControlKeyDown*: int index; text reason unit; bool down
raw:st.IsLeftMetaKeyDown*: int index; text reason unit; bool down
raw:st.IsLeftShiftKeyDown*: int index; text reason unit; bool down
raw:st.IsLegacyDifficulty*: int index; text reason unit; bool result
raw:st.IsLinuxClient*: int index; text reason unit; bool isLinux
raw:st.IsLoggedIn*: int index; text reason unit; bool result
raw:st.IsMacClient*: int index; text reason unit; bool isMac
raw:st.IsMapSceneLoaded*: int index; text reason unit
raw:st.IsMetaKeyDown*: int index; text reason unit; bool down
raw:st.IsModifierKeyDown*: int index; text reason unit; bool down
raw:st.IsMouseButtonDown*: int index; text reason unit; bool down
raw:st.IsMovieLocal*: int index; text reason unit; bool isLocal
raw:st.IsMoviePlayable*: int index; text reason unit; bool isPlayable
raw:st.IsMovieReadable*: int index; text reason unit; bool readable
raw:st.IsOnTournamentRealm*: int index; text reason unit; bool result
raw:st.IsOutOfBounds*: int index; text reason unit; bool result
raw:st.IsOutdoors*: int index; text reason unit; bool result
raw:st.IsPVPTimerRunning*: int index; text reason unit; bool result
raw:st.IsPartyLFG*: int index; text reason unit
raw:st.IsPartyWorldPVP*: int index; text reason unit
raw:st.IsPassiveSpell*: int index; text reason unit
raw:st.IsPendingGlyphRemoval*: int index; text reason unit
raw:st.IsPetActive*: int index; text reason unit
raw:st.IsPetAttackAction*: int index; text reason unit
raw:st.IsPlayerInGuildFromGUID*: int index; text reason unit; bool IsInGuild
raw:st.IsPlayerInWorld*: int index; text reason unit; bool result
raw:st.IsPublicBuild*: int index; text reason unit; bool isPublicBuild
raw:st.IsPublicTestClient*: int index; text reason unit; bool isPublicTestClient
raw:st.IsQuestCompletable*: int index; text reason unit
raw:st.IsQuestIDValidSpellTarget*: int index; text reason unit
raw:st.IsQuestItemHidden*: int index; text reason unit
raw:st.IsQuestSequenced*: int index; text reason unit
raw:st.IsQuestWatched*: int index; text reason unit
raw:st.IsRaidMarkerActive*: int index; text reason unit; bool result
raw:st.IsRaidMarkerSystemEnabled*: int index; text reason unit; bool enabled
raw:st.IsRangedWeapon*: int index; text reason unit; bool result
raw:st.IsResting*: int index; text reason unit; bool result
raw:st.IsRightAltKeyDown*: int index; text reason unit; bool down
raw:st.IsRightControlKeyDown*: int index; text reason unit; bool down
raw:st.IsRightMetaKeyDown*: int index; text reason unit; bool down
raw:st.IsRightShiftKeyDown*: int index; text reason unit; bool down
raw:st.IsSelectedSpellBookItem*: int index; text reason unit
raw:st.IsServerControlledBackfill*: int index; text reason unit
raw:st.IsShiftKeyDown*: int index; text reason unit; bool down
raw:st.IsSpecializationActivateSpell*: int index; text reason unit
raw:st.IsSpellHidden*: int index; text reason unit
raw:st.IsSpellValidForPendingGlyph*: int index; text reason unit
raw:st.IsStealthed*: int index; text reason unit; bool result
raw:st.IsSubmerged*: int index; text reason unit; bool result
raw:st.IsSwimming*: int index; text reason unit; bool result
raw:st.IsTargetLoose*: int index; text reason unit; bool isTargetLoose
raw:st.IsTestBuild*: int index; text reason unit; bool isTestBuild
raw:st.IsThreatWarningEnabled*: int index; text reason unit; bool result
raw:st.IsTitleKnown*: int index; text reason unit; bool result
raw:st.IsTrackedAchievement*: int index; text reason unit
raw:st.IsTradeskillTrainer*: int index; text reason unit
raw:st.IsTutorialFlagged*: int index; text reason unit
raw:st.IsUnitModelReadyForUI*: int index; text reason unit; bool isReady
raw:st.IsUsingFixedTimeStep*: int index; text reason unit; bool isUsingFixedTimeStep
raw:st.IsUsingGamepad*: int index; text reason unit; bool down
raw:st.IsUsingLegacyAuctionClient*: int index; text reason unit
raw:st.IsUsingMouse*: int index; text reason unit; bool down
raw:st.IsVASEnabledOnRealm*: int index; text reason unit
raw:st.IsWindowsClient*: int index; text reason unit; bool isWindows
raw:st.IsXPUserDisabled*: int index; text reason unit; bool result
raw:st.NumTaxiNodes*: int index; text reason unit
raw:st.PlatformIsHandheld*: int index; text reason unit; bool isHandheld
raw:st.PlayerCanTeleport*: int index; text reason unit; bool result
raw:st.PlayerEffectiveAttackPower*: int index; number baseAttackPower baseRangedAttackPower mainHandAttackPower offHandAttackPower rangedAttackPower; text reason unit
raw:st.PlayerIsInCombat*: int index; text reason unit; bool playerIsInCombat
raw:st.PlayerIsPVPInactive*: int index; text reason unit; bool result
raw:st.PlayerIsSpellTarget*: int index; text reason unit; bool result
raw:st.PlayerVehicleHasComboPoints*: int index; text reason unit; bool vehicleHasComboPoints
raw:st.ResurrectGetOfferer*: int index; text name reason unit
raw:st.ResurrectHasSickness*: int index; text reason unit; bool result
raw:st.ResurrectHasTimer*: int index; text reason unit; bool result
raw:st.ShouldKnowUnitHealth*: int index; text reason unit; bool shouldKnowUnitHealth
raw:st.ShouldShowExpansionUpgradeBanner*: int index; text reason unit; bool showUpgradeBanner
raw:st.ShouldShowSpecialSplashScreen*: int index; text reason unit; bool result
raw:st.UnitAffectingCombat*: int index; text reason unit; bool result
raw:st.UnitArmor*: int index; number base bonus effective real; text reason unit
raw:st.UnitAttackPower*: int index; number attackPower negBuff posBuff; text reason unit
raw:st.UnitAttackSpeed*: int index; number attackSpeed offhandAttackSpeed rangedAttackSpeed; text reason unit
raw:st.UnitCanAssist*: int index; text reason unit; bool result
raw:st.UnitCanAttack*: int index; text reason unit; bool result
raw:st.UnitCanCooperate*: int index; text reason unit; bool result
raw:st.UnitCanPetBattle*: int index; text reason unit; bool result
raw:st.UnitClass*: int index; number classID; text classFilename className reason unit
raw:st.UnitClassBase*: int index; number classID; text classFilename reason unit
raw:st.UnitClassFromGUID*: int index; number classID; text classFilename className reason unit
raw:st.UnitClassification*: int index; text reason result unit
raw:st.UnitControllingVehicle*: int index; text reason unit; bool result
raw:st.UnitCreatureFamily*: int index; number id; text name reason unit
raw:st.UnitCreatureType*: int index; number id; text name reason unit
raw:st.UnitDamage*: int index; number maxDamage minDamage negBuff offhandMaxDamage offhandMinDamage percent posBuff; text reason unit
raw:st.UnitDefenseSkill*: int index; number base modifier; text reason unit
raw:st.UnitExists*: int index; text reason unit; bool result
raw:st.UnitFullName*: int index; text reason unit unitName unitServer
raw:st.UnitGUID*: int index; text reason result unit
raw:st.UnitGetAvailableRoles*: int index; text reason unit; bool dps healer tank
raw:st.UnitGroupRolesAssigned*: int index; text reason result unit
raw:st.UnitGroupRolesAssignedEnum*: int index; number result; text reason unit
raw:st.UnitHPPerStamina*: int index; number result; text reason unit
raw:st.UnitHasEffectivelyTankAura*: int index; text reason unit; bool result
raw:st.UnitHasIncomingResurrection*: int index; text reason unit
raw:st.UnitHasLFGDeserter*: int index; text reason unit
raw:st.UnitHasLootInteraction*: int index; text reason unit; bool result
raw:st.UnitHasMouseoverHighlight*: int index; text reason unit; bool result
raw:st.UnitHasPowerType*: int index; text reason unit; bool hasPower
raw:st.UnitHasVehiclePlayerFrameUI*: int index; text reason unit; bool result
raw:st.UnitHasVehicleUI*: int index; text reason unit; bool result
raw:st.UnitHealthMax*: int index; number result; text reason unit
raw:st.UnitHonor*: int index; number result; text reason unit
raw:st.UnitHonorLevel*: int index; number result; text reason unit
raw:st.UnitHonorMax*: int index; number result; text reason unit
raw:st.UnitInAnyGroup*: int index; text reason unit; bool result
raw:st.UnitInBattleground*: int index; number result; text reason unit
raw:st.UnitInOtherParty*: int index; text reason unit; bool inOtherParty
raw:st.UnitInParty*: int index; text reason unit; bool result
raw:st.UnitInPartyIsAI*: int index; text reason unit; bool result
raw:st.UnitInPartyShard*: int index; text reason unit; bool inPartyShard
raw:st.UnitInRaid*: int index; number result; text reason unit
raw:st.UnitInSubgroup*: int index; text reason unit; bool result
raw:st.UnitInVehicle*: int index; text reason unit; bool result
raw:st.UnitInVehicleControlSeat*: int index; text reason unit; bool result
raw:st.UnitInVehicleHidesPetFrame*: int index; text reason unit; bool result
raw:st.UnitIsAFK*: int index; text reason unit; bool result
raw:st.UnitIsBossMob*: int index; text reason unit; bool result
raw:st.UnitIsCharmed*: int index; text reason unit; bool result
raw:st.UnitIsConnected*: int index; text reason unit; bool isConnected
raw:st.UnitIsControlling*: int index; text reason unit; bool result
raw:st.UnitIsCorpse*: int index; text reason unit; bool result
raw:st.UnitIsDND*: int index; text reason unit; bool result
raw:st.UnitIsDead*: int index; text reason unit; bool result
raw:st.UnitIsDeadOrGhost*: int index; text reason unit; bool result
raw:st.UnitIsEnemy*: int index; text reason unit; bool result
raw:st.UnitIsFeignDeath*: int index; text reason unit; bool result
raw:st.UnitIsFriend*: int index; text reason unit; bool result
raw:st.UnitIsGameObject*: int index; text reason unit; bool result
raw:st.UnitIsGhost*: int index; text reason unit; bool result
raw:st.UnitIsGroupAssistant*: int index; text reason unit; bool isAssistant
raw:st.UnitIsGroupLeader*: int index; text reason unit; bool isLeader
raw:st.UnitIsHumanPlayer*: int index; text reason unit; bool result
raw:st.UnitIsInInteractRange*: int index; text reason unit; bool result
raw:st.UnitIsInteractable*: int index; text reason unit; bool result
raw:st.UnitIsLieutenant*: int index; text reason unit; bool result
raw:st.UnitIsMinion*: int index; text reason unit; bool result
raw:st.UnitIsNPCAsPlayer*: int index; text reason unit; bool result
raw:st.UnitIsOtherPlayersPet*: int index; text reason unit; bool result
raw:st.UnitIsOwnerOrControllerOfUnit*: int index; text reason unit; bool unitIsOwnerOrControllerOfUnit
raw:st.UnitIsPVP*: int index; text reason unit; bool result
raw:st.UnitIsPVPFreeForAll*: int index; text reason unit; bool result
raw:st.UnitIsPVPSanctuary*: int index; text reason unit; bool result
raw:st.UnitIsPlayer*: int index; text reason unit; bool result
raw:st.UnitIsPlayerControlledOrGroupMember*: int index; text reason unit; bool result
raw:st.UnitIsPossessed*: int index; text reason unit; bool result
raw:st.UnitIsQuestBoss*: int index; text reason unit; bool result
raw:st.UnitIsRaidOfficer*: int index; text reason unit; bool result
raw:st.UnitIsTapDenied*: int index; text reason unit; bool result
raw:st.UnitIsTrivial*: int index; text reason unit; bool result
raw:st.UnitIsUnconscious*: int index; text reason unit; bool result
raw:st.UnitLeadsAnyGroup*: int index; text reason unit; bool isLeader
raw:st.UnitName*: int index; text reason unit unitName unitServer
raw:st.UnitNameFromGUID*: int index; text reason unit unitName unitServer
raw:st.UnitNameUnmodified*: int index; text reason unit unitName unitServer
raw:st.UnitNameplateShowsWidgetsOnly*: int index; text reason unit; bool nameplateShowsWidgetsOnly
raw:st.UnitNumPowerBarTimers*: int index; number result; text reason unit
raw:st.UnitOnTaxi*: int index; text reason unit; bool result
raw:st.UnitOwnerGUID*: int index; text ownerGUID reason unit
raw:st.UnitPVPName*: int index; text reason result unit
raw:st.UnitPercentHealthFromGUID*: int index; number percentHealth; text reason unit
raw:st.UnitPhaseReason*: int index; text reason unit
raw:st.UnitPlayerControlled*: int index; text reason unit; bool result
raw:st.UnitPlayerOrPetInParty*: int index; text reason unit; bool result
raw:st.UnitPlayerOrPetInRaid*: int index; text reason unit; bool result
raw:st.UnitPowerBarID*: int index; number barID; text reason unit
raw:st.UnitPowerBarTimerInfo*: int index; number auraID barID duration expiration; text reason unit
raw:st.UnitPowerDisplayMod*: int index; number displayMod; text reason unit
raw:st.UnitPowerMax*: int index; number maxPower; text reason unit
raw:st.UnitPowerType*: int index; number powerType rgbX rgbY rgbZ; text powerTypeToken reason unit
raw:st.UnitPvpClassification*: int index; number classification; text reason unit
raw:st.UnitQuestTrivialLevelRange*: int index; number levelRange; text reason unit
raw:st.UnitQuestTrivialLevelRangeScaling*: int index; number levelRange; text reason unit
raw:st.UnitRace*: int index; number raceID; text englishRaceName localizedRaceName reason unit
raw:st.UnitRangedAttackPower*: int index; number attackPower negBuff posBuff; text reason unit
raw:st.UnitRangedDamage*: int index; number maxDamage minDamage negBuff percent posBuff speed; text reason unit
raw:st.UnitReaction*: int index; number result; text reason unit
raw:st.UnitRealmRelationship*: int index; number realmRelationship; text reason unit
raw:st.UnitResistance*: int index; number baseResistance bonusResistance effectiveResistance realResistance; text reason unit
raw:st.UnitSelectionColor*: int index; number resultA resultB resultG resultR; text reason unit
raw:st.UnitSelectionType*: int index; number result; text reason unit
raw:st.UnitSex*: int index; number sex; text reason unit
raw:st.UnitSexBase*: int index; number sex; text reason unit
raw:st.UnitShouldDisplayName*: int index; text reason unit; bool result
raw:st.UnitShouldDisplaySpellTargetName*: int index; text reason unit; bool result
raw:st.UnitSpellHaste*: int index; number result; text reason unit
raw:st.UnitSpellTargetClass*: int index; text classFilename reason unit
raw:st.UnitSpellTargetName*: int index; text reason targetName unit
raw:st.UnitStagger*: int index; number result; text reason unit
raw:st.UnitStat*: int index; number currentStat effectiveStat statNegativeBuff statPositiveBuff; text reason unit
raw:st.UnitTargetsVehicleInRaidUI*: int index; text reason unit; bool result
raw:st.UnitTokenFromGUID*: int index; text reason unit unitToken
raw:st.UnitTreatAsPlayerForDisplay*: int index; text reason unit; bool treatAsPlayer
raw:st.UnitUsesAmmo*: int index; text reason unit; bool result
raw:st.UnitUsingVehicle*: int index; text reason unit; bool result
raw:st.UnitVehicleSeatCount*: int index; number result; text reason unit
raw:st.UnitVehicleSeatInfo*: int index; text controlType occupantName reason serverName unit; bool canSwitchSeats ejectable
raw:st.UnitVehicleSkin*: int index; number result; text reason unit
raw:st.UnitWeaponAttackPower*: int index; number mainHandWeaponAttackPower offHandWeaponAttackPower rangedWeaponAttackPower; text reason unit
raw:st.UnitWidgetSet*: int index; number uiWidgetSet; text reason unit
raw:st.UnitXP*: int index; number result; text reason unit
raw:st.UnitXPMax*: int index; number result; text reason unit
raw:state.block*: int count epoch; text data reason
raw:state.raw*: int n; text name reason
raw:statistic.list*: int part
raw:time.anchor*: int epoch heartbeat interval server; number clock; text format reason
raw:trainer.offer*: int npc; text name
raw:transmog.slots*: 
raw:travel.taxinodes*: int map
raw:who.result*: int total
raw:world.clock*: int hour minute server; text trigger
raw:world.explored*: int map overlays
raw:world.holiday*: int event; text ends kind starts title
raw:world.itemtext*: int page; text creator material text title
raw:world.loading*: int anchor ms; text state
raw:world.poi*: int map
raw:world.vignette*: int id map x y; text atlas key name object
raw:world.zone*: int difficulty instance map; text instanceName instanceType signal subzone zone
## My wish:
