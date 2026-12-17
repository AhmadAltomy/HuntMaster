# HuntMaster architecture

HuntMaster is a plain Lua addon with no libraries. It targets WoW Forever 1.60.1 (Interface 16001, the Mainline API family). This page explains where things live and how data flows, so a change lands in the right file.

## Files and load order

The TOC loads files in this order, and each file may use what the files before it define. All files share one namespace table `H` (the addon's private `...` table): `local _,H=...` at the top of each file.

| File | Lines | Role |
| --- | ---: | --- |
| `Hunt.lua` | ~240 | Hunt state machine (`setup` → `running` ⇄ `paused` → `complete`/`timeout`), goals, crediting kills (`H.credit`), adding mobs and items, `H.action(cmd)` |
| `Session.lua` | ~210 | Saved data: `H.newSession`, `H.migrate` (DB `version` 6), `H.DEFAULTS` settings, presets (`H.config`/`H.loadPreset`), validation, archiving to history |
| `Market.lua` | ~260 | Item prices: Auction House scans, NaowhForever and Auctionator quotes, valuation with the 5% AH cut, `H.value(session)`, formatting (`H.short`, `H.group`) |
| `Gains.lua` | ~160 | Personal gains from chat: looted items, the player's coin share, XP. Global strings become anchored patterns. |
| `Ledger.lua` | ~390 | Kill ledger (every kill, XP, coins and items per mob), loot-window attribution (`H.lootReady`), names, critters, recent rates, auto-pause |
| `Bestiary.lua` | ~250 | Account-wide mob and node knowledge (`HuntMasterShared`), mob tooltips |
| `Drops.lua` | ~240 | Drop-rate ETA engine for item goals (`H.dropInfo`, `H.dropTip`, `H.huntEta`) |
| `Alerts.lua` | ~230 | Bag space forecast, durability, quiet alerts, auto-start and auto-finish |
| `Profit.lua` | ~140 | Spending and quest gold from money changes by window (merchant, flight master, quest reward), net value (`H.net`, `H.shownValue`), big-drop alerts, the value goal (`H.valueTarget`) |
| `Gather.lua` | ~270 | Gathering nodes (herb, ore, skinning, fishing), type goals, node tooltips |
| `UI.lua` | ~450 | Widget kit `H.U`: windows, buttons, segments, lists, sliders, checks, tooltips, colors, resizing |
| `Setup.lua` | ~420 | New Hunt / Edit Hunt window and the gathering picker |
| `Journal.lua` | ~910 | Journal: Current hunt (Items, Mobs, Gathering), History, Records, Presets, Settings pages, Options → AddOns panel |
| `Interface.lua` | ~1100 | Tracker (compact and Details with Mobs/Items tabs), stat lines and hovers, minimap button, slash commands, key bindings |
| `Events.lua` | ~175 | The event frame: login, migration, routing game events, the 1-second tick |
| `Bindings.xml` | | Key binding definitions that call `HuntMaster_Binding(action)` |

When you add a file, add it to `HuntMaster.toc` in the right place. `scripts/hm.py check` fails for a Lua file the TOC does not list. A new file or TOC change needs a full client restart, not just `/reload`.

## Saved variables

- **`HuntMasterDB`** (per character), referred to as `d` (`H.db`), with settings `S` (`d.settings`):
  - Hunt setup: `state`, `mode` (Individual, Combined, Free), `rule` (All, Any, Kills, Loot, Time), `minutes`, `mobs` (`{id,name,goal,n}`), `items` (`{id,item=true,goal,n,bags}` or type goals such as `"any:herb"`)
  - `session`: the running hunt: `loot`, `coins`, `xp`, `ledger` (per npcID), `nodes` (per node key), `spent` (`repair`, `vendor`, `travel`), `quest`, `big` (big drops), `zone`, `start`, `offset`
  - `valueGoal`: the value goal in whole gold (0 = none)
  - `history`, `records`, `presets`, `quotes`, `names`, `critters`, `ignore`, `layout`, `serial`, `version`
- **`HuntMasterShared`** (account): `{version=1, mobs, seeded, nodes, nodeNames}`. It is filled only when a hunt is saved (`H.absorb`), so the running hunt is added on top (`H.liveSession`) and nothing is counted twice.

To change the saved format, bump `d.version` in `H.migrate` and convert old data there. Old saves must keep loading: the tests include real 1.1.0 save shapes.

## Data flow

1. **Events** (`Events.lua`) receive `PARTY_KILL`, `LOOT_READY`, `CHAT_MSG_LOOT`, `CHAT_MSG_MONEY`, `CHAT_MSG_COMBAT_XP_GAIN` and others.
2. **Kills** are credited by `H.credit` (Hunt.lua) and recorded in the ledger (Ledger.lua).
3. **Loot** is read from the loot window by `H.lootReady`, which records which corpse or node each slot came from. The chat line then confirms the amount (`H.gain` in Gains.lua), and `H.attributeItem` books it to that mob or node.
4. **Statistics** (`H.stats`, `H.value`, `H.dropInfo`) are computed on demand, with short caches.
5. **Display**: `H.refresh()` redraws the tracker, setup and journal. A 1-second tick calls `H.timer()`, auto-pause, auto-finish and alert checks.

## Conventions

- **Secret values.** Forever (like Midnight) can hide chat text and unit data as secret values. Guard values from the client with `issecretvalue(x)` before comparing or storing them.
- **IDs, not names.** Mobs are keyed by NPC ID from the GUID, and items by item ID (`"id:variant"` keys in loot). Names are display only.
- **English chat patterns** are built from the client's global strings (`LOOT_ITEM_SELF` and others), never hard-coded text.
- **UI** goes through `H.U` (UI.lua) so every window shares one look: flat dark panels, 1px borders and an amber accent.
- **Settings** go in `H.DEFAULTS` (Session.lua), with a control on the right Settings page (Journal.lua `CATS`).
- **No combat taint:** no secure frames are touched, and alerts wait for `PLAYER_REGEN_ENABLED`.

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
