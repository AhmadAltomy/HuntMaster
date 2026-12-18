# HuntMaster architecture

HuntMaster is a plain Lua addon with no bundled libraries. It reads LibForeverData at runtime when the player has it installed (`## OptionalDeps`), and never copies its data. It targets WoW Forever 1.60.1 (Interface 16001, the Mainline API family). This page explains where things live and how data flows, so a change lands in the right file.

## Files and load order

The TOC loads files in this order, and each file may use what the files before it define. All files share one namespace table `H` (the addon's private `...` table): `local _,H=...` at the top of each file.

| File | Lines | Role |
| --- | ---: | --- |
| `Hunt.lua` | ~240 | Hunt state machine (`setup` → `running` ⇄ `paused` → `complete`/`timeout`), goals, crediting kills (`H.credit`), adding mobs and items, `H.action(cmd)` |
| `Session.lua` | ~210 | Saved data: `H.newSession`, `H.migrate` (DB `version` 11), `H.DEFAULTS` settings, presets (`H.config`/`H.loadPreset`), validation, archiving to history |
| `Market.lua` | ~260 | Item prices: Auction House scans, NaowhForever and Auctionator quotes, valuation with the 5% AH cut, `H.value(session)`, formatting (`H.short`, `H.group`) |
| `Gains.lua` | ~160 | Personal gains from chat: looted items, the player's coin share, XP. Global strings become anchored patterns. |
| `Ledger.lua` | ~390 | Kill ledger (every kill, XP, coins and items per mob), loot-window attribution (`H.lootReady`), names, critters, recent rates, auto-pause |
| `Bestiary.lua` | ~250 | Account-wide mob and node knowledge (`HuntMasterShared`), mob tooltips |
| `Database.lua` | ~220 | Optional LibForeverData reader: `H.lfd()`, drops per item (`H.dbDrops`), mobs (`H.dbMob`), and an in-memory npc → item index built a slice per frame (`H.dbStep`, `H.dbLoot`, `H.dbSearch`); tooltips for mobs never killed (`H.dbTip`) |
| `Drops.lua` | ~260 | Drop-rate ETA engine for item goals (`H.dropInfo`, `H.dropTip`, `H.huntEta`). Database chances are a weak prior worth up to 10 corpses that fades out by 30 of your own. |
| `Alerts.lua` | ~230 | Bag space forecast, durability, quiet alerts, auto-start and auto-finish |
| `Profit.lua` | ~140 | Spending and quest gold from money changes by window (merchant, flight master, quest reward), net value (`H.net`, `H.shownValue`), big-drop alerts, the value goal (`H.valueTarget`), the savings goal (`H.setSavings`, `H.savings`, `H.checkSavings`) |
| `Gather.lua` | ~270 | Gathering nodes (herb, ore, skinning, fishing), type goals, node tooltips |
| `Spots.lua` | ~270 | Player position (`H.here`, none in instances), positions per hunt on a 4% grid, spots (`H.spotOf`, `H.absorbSpot`, `H.spots`), spawn camps (`H.camp`), distance, waypoints (`H.goTo`) |
| `Chase.lua` | ~320 | Chases: tries from the loot window (`H.chaseTry`, called by `H.lootReady` before its hunt check), finds (`H.chaseLoot`), luck (`H.chaseLuck`: Σ −ln(1−p) per try), the chase line, item and mob tooltip lines |
| `Runs.lua` | ~360 | Dungeon farming: runs inside a hunt (`H.runCheck`, `H.runCopy`, `H.runKill`, `H.encounterEnd`, `H.runGain`), run values (`H.runStats`, `H.runsSummary`), account-wide dungeons (`H.absorbRuns`, `H.dungeons`), drops per run (`H.runDrops`), the run line |
| `Pace.lua` | ~140 | Seconds per kill for each mob (`H.timeKill`, `H.absorbPace`), kept in `d.pace`; the estimate (`H.mobPace`: this mob, mobs like it, `H.usualPace`) |
| `Hardcore.lua` | ~125 | Self-Found (`H.selfFound`: vendor prices), Hardcore lockouts (`H.dungeonLocked`), deaths and the mobs fought (`H.foeTick`, `H.died`, `H.deathsTo`) |
| `Planner.lua` | ~190 | Planner logic: value per kill blended with the database, Find item (`H.findItem`), Best farms (`H.bestFarms`) |
| `Coach.lua` | ~310 | The Coach (`H.coach`: ranked suggestions, `H.coachUse`), trips (`H.travel`), and stay or move (`H.moveCheck`, `H.moveHint`, the tracker's last line) |
| `UI.lua` | ~450 | Widget kit `H.U`: windows, buttons, segments, lists, sliders, checks, tooltips, colors, resizing |
| `Map.lua`, `Map.xml` | ~200 | World map pins: a data provider, the `HuntMasterPinTemplate` button, pins for spots, targets and the planner preview (`H.mapPins`) |
| `Setup.lua` | ~440 | New Hunt / Edit Hunt window, the Coach line, the gathering picker, the item-goal suggestion |
| `Goals.lua` | ~240 | Journal → Goals page: the savings card and the chases list |
| `Plan.lua` | ~590 | Journal → Plan page: Coach, Find item, Best farms, My spots |
| `Journal.lua` | ~950 | Journal: Current hunt (Items, Mobs, Gathering), Plan, History, Records, Presets, Settings pages, Options → AddOns panel |
| `Interface.lua` | ~1100 | Tracker (compact and Details with Mobs/Items tabs), stat lines and hovers, minimap button, slash commands, key bindings |
| `Events.lua` | ~175 | The event frame: login, migration, routing game events, the 1-second tick |
| `Bindings.xml` | | Key binding definitions that call `HuntMaster_Binding(action)` |

When you add a file, add it to `HuntMaster.toc` in the right place. `scripts/hm.py check` fails for a Lua file the TOC does not list. A new file or TOC change needs a full client restart, not just `/reload`.

## Saved variables

- **`HuntMasterDB`** (per character), referred to as `d` (`H.db`), with settings `S` (`d.settings`):
  - Hunt setup: `state`, `mode` (Individual, Combined, Free), `rule` (All, Any, Kills, Loot, Time), `minutes`, `mobs` (`{id,name,goal,n}`), `items` (`{id,item=true,goal,n,bags}` or type goals such as `"any:herb"`)
  - `session`: the running hunt: `loot`, `coins`, `xp`, `ledger` (per npcID), `nodes` (per node key), `spent` (`repair`, `vendor`, `travel`), `quest`, `big` (big drops), `chased` (`{id,link,try}` chase finds), `cells` (positions, `"map:gx:gy"` → `{n,sumX,sumY}`), `runs` (`{name,kind,map,uiMap,start,enter,active,out,reset,copy,bosses,kills,hidden,coins,xp,loot}`), `hidden` (kills with a secret GUID), `zone`, `start`, `offset`. A saved hunt keeps `spot` (`{map,x,y,n,mob}`) instead of `cells`.
  - `valueGoal`: the value goal in whole gold (0 = none)
  - `savings`: `{name,goal,set,reached}` with `goal` in copper, or nil
  - `pace`: `{[npcID]={n,s,lv}}`, timed kills, their seconds and the level they were made at; `coach`: what the Coach was last asked (`{minutes,want,item,goal}`)
  - `history`, `records`, `presets`, `quotes`, `names`, `critters`, `ignore`, `layout`, `serial`, `version`
- **`HuntMasterShared`** (account): `{version=5, mobs, seeded, nodes, nodeNames, spots, dungeons, chases, deaths}`. `deaths` is `{[npcID]={n,last,lv,name}}`, also written live. A chase is `{id,name,link,added,goal,tries,total,miss,unknown,chars,from,found}`, keyed by item ID. Chases are the one part written live, as you loot, because they are not derived from saved hunts; `H.rebuildShared` and `H.clearShared` leave them alone. A dungeon is `{name,kind,uiMap,runs,seconds,value,xp,kills,bosses,best,last,drops,rate,config,char}`, keyed by instance name; its `seconds` include the time between runs, capped at 10 minutes. A spot is `{map,x,y,w,hunts,seconds,value,xp,kills,last,zone,mobs,rate,config,char}`, merged within 4% on the same map. It is filled only when a hunt is saved (`H.absorb`), so the running hunt is added on top (`H.liveSession`) and nothing is counted twice.

To change the saved format, bump `d.version` in `H.migrate` and convert old data there. Old saves must keep loading: the tests include real 1.1.0 save shapes.

## Data flow

1. **Events** (`Events.lua`) receive `PARTY_KILL`, `LOOT_READY`, `CHAT_MSG_LOOT`, `CHAT_MSG_MONEY`, `CHAT_MSG_COMBAT_XP_GAIN` and others.
2. **Kills** are credited by `H.credit` (Hunt.lua) and recorded in the ledger (Ledger.lua).
3. **Loot** is read from the loot window by `H.lootReady`, which records which corpse or node each slot came from. The chat line then confirms the amount (`H.gain` in Gains.lua), and `H.attributeItem` books it to that mob or node.
4. **Statistics** (`H.stats`, `H.value`, `H.dropInfo`) are computed on demand, with short caches.
5. **Display**: `H.refresh()` redraws the tracker, setup and journal. A 1-second tick calls `H.timer()`, auto-pause, auto-finish and alert checks.

## Conventions

- **Secret values.** Forever (like Midnight) can hide chat text and unit data as secret values. Guard values from the client with `issecretvalue(x)` before comparing or storing them. A secret loot line is not lost: coins come from the matching `PLAYER_MONEY` change (`H.coinsHidden`, Profit.lua), and items from the loot slots you empty (`H.lootSlotCleared`, `H.lootFallback`, Ledger.lua), never both for one item.
- **IDs, not names.** Mobs are keyed by NPC ID from the GUID, and items by item ID (`"id:variant"` keys in loot). Names are display only.
- **English chat patterns** are built from the client's global strings (`LOOT_ITEM_SELF` and others), never hard-coded text.
- **UI** goes through `H.U` (UI.lua) so every window shares one look: flat dark panels, 1px borders and an amber accent.
- **Settings** go in `H.DEFAULTS` (Session.lua), with a control on the right Settings page (Journal.lua `CATS`).
- **No combat taint:** no secure frames are touched, and alerts wait for `PLAYER_REGEN_ENABLED`.
- **LibForeverData is optional and GPL.** Read it through `H.lfd()` only, keep what it returns in memory, never save it or copy it into the repo. NPC IDs are numbers there and strings in HuntMaster.

## Tests

`tests/run.py` runs two Lua 5.1 suites in [lupa](https://pypi.org/project/lupa/):

- `tests/hunt.lua`: the original 1.x core suite. Keep it unchanged.
- `tests/features.lua`: everything since 2.0, in numbered sections wrapped in `do ... end`.

The suites stub the game API and load the real addon files in TOC order. Calls to CamelCase methods on frames that are not stubbed do nothing. Key helpers in `features.lua`:

- `event(name, ...)`, `tick(dt)`, `wait(dt)`
- `killOf(npcID)`, `loot(itemID, n)`, `chat(event, text)`
- `click(button)`, `hover(frame)`, `tipOf(frame)`, `said(text)`
- `fresh(dbFields)`, `boot`, `reload`

See [CONTRIBUTING.md](../CONTRIBUTING.md) for the workflow and [testing-in-game.md](testing-in-game.md) for what only the game can confirm.
