# HuntMaster: research on farming and gold-tracking addons

Research date: 2026-12-09. Baseline: HuntMaster 3.0.5 on WoW Forever 1.60.1 (Interface 16001).

## Purpose

- Survey the addons players use to track farming: kills, loot, gold per hour, XP per hour, drops and spots.
- Compare them with HuntMaster.
- Find the features worth adding next.

The full list of ideas is in [feature-ideas.md](feature-ideas.md).

## Method

- Web search of CurseForge listings and community pages for farming, session, gold-per-hour, drop-rate, bestiary, rare-drop and respawn addons.
- Several of these addons are made for WoW Forever (Plunder Per Hour, Yield, Purser, Farmin' Forever, FarmScope, Loot Race Forever).
- Feature claims come from each addon's own listing. They were not tested in game.
- Client capabilities were checked against the addons installed in `_forever_/Interface/AddOns`:
  - NaowhForever, Polestar, CheapUpgrades, Details and others
  - see "Client constraints" below

## Comparison

| Addon | Focus | What stands out |
|---|---|---|
| **Yield** (Forever) | Session and spot tracker | Gold/h, items/h, kills/h and gathers/h; drop rates per mob and item; best-paying spots; zone stats on the world map; the clock pauses when you go AFK; Auctionator pricing |
| **Plunder Per Hour** (Forever) | Spot comparison | Side-by-side farms comparing average and best gold/h, XP/h, gold per kill, drop rate, quest income, and solo vs group rates; gold/h heatmap on the world map; minimap hot spots |
| **Sharpie's Loot Tracker** | Net gold | Subtracts vendor spending (repairs, food, ammo) from gold/h; estimates how long your bags will last; big-drop alert; auto-start on first loot; idle pause; marks stale prices |
| **Haul** | Everything in one bar | Coin, XP, reputation, currencies, kills and gathering; customizable header fields; XP split into kills, quests, gathering and discovery; mail gold tracked separately; returned auctions are not income; optional web sync |
| **Farmin' Forever** | Realized income | Auction, player-trade and vendor-sale earnings grouped by zone; keeps session earnings separate from wallet changes |
| **Purser** (Forever) | Gold and farming tracker | Session gold and loot tracking (details not reviewed) |
| **FarmScope – Forever** | Bestiary | Community bestiary with drop rates and gold per kill |
| **MobInfo2** | Mob database | Kills, loot, average coin, vendor value, XP per kill and kills to level, all in the mob tooltip. Known issue: AoE loot attributed to the wrong mob |
| **FarmLog / FarmLogs** | Classic farming log | Loot per mob and kill counts, session gold/h and vendor value; session history (capped at 50) |
| **Rarity / TryTracker / Spearity / Drop it** | Rare drops | Attempts per item; cumulative chance ("how likely the drop is by now"); a log of drops. TryTracker notes the 12.0 combat-log restriction |
| **GrindCompanion** | Grinding sessions | XP/h, gold/h, mob stats, live graphs, session history, comparison across characters |
| **Hoardlight / Loot Race Forever / GildedGauge** | Social | LootAppraiser-style valuation plus farming races and leaderboards with friends |
| **LootAppraiser (Reloaded)** | Valuation | Values loot by a chosen price source; quality filter; gold alert threshold |
| **GoldMeter / GPH / MoneyLooter** | Simple gold/h | Live gold per hour including vendor value of items |
| **FarmShift** | Profession materials | Cloth, skinning, loot value; deducts repairs from net gold/h; farming hotspots on the world map and minimap |
| **EvokeTracker** | Valuation | TSM or Auctionator pricing; progress toward a WoW Token |
| **PLG AoE Farm Timer** | Respawns | Respawn countdowns for groups of dead mobs, shared between players; hyperspawn warning; detects deaths through nameplates because the combat log is closed |

## Where HuntMaster stands

### Already ahead

- **Hunts with goals:** mob and item goals with finish rules (All, Any, Kills, Loot, Time), timers, Continue Farming, presets and records. No addon reviewed has a goal system like this.
- **Free mode with a kill ledger:** every kill counted, with mobs added automatically and named later; critters ignored; mobs can be removed or ignored for good.
- **Loot per mob that survives area looting:** uses `GetLootSourceInfo` per slot. This is the exact weakness reported for MobInfo2.
- **Pricing:**
  - its own Auction House scans
  - NaowhForever and Auctionator quotes up to 7 days old, marked "older"
  - Best, Auction or Vendor valuation, with the 5% Auction House cut
- **Accurate time:** auto-pause in town, on flights and while dead; idle time taken back off the clock; "now" rates over the last 15 minutes.
- **XP:** XP split into kills, quests and rested; level time that accounts for rested XP running out.
- **History:** hunts saved with the price at finish and the value today; personal records.

### Behind (gaps)

| Gap | Seen in |
|---|---|
| Spending and net gold/h (repairs, vendor purchases) | Sharpie's, FarmShift |
| Quest income as its own line | Plunder Per Hour, Haul |
| Realized income (vendor, Auction House, mail) compared with the estimate | Farmin' Forever, Haul |
| Bestiary and mob tooltips | MobInfo2, FarmScope |
| Drop-rate-based estimates for item goals | Nobody does this well: our opportunity |
| Gathering (nodes per hour, value per node) | Yield, Haul, FarmShift |
| Bag-full forecast, alerts | Sharpie's |
| Auto-start | Sharpie's |
| Spot comparison, map heatmap | Yield, Plunder Per Hour |
| Rare-drop odds | Rarity, TryTracker |
| Reputation and currencies per hour | Haul |
| Graphs and comparison across characters | GrindCompanion |
| Group races and shared goals | Hoardlight, Loot Race Forever |
| Respawn timers | PLG AoE Farm Timer |

## Takeaways

1. **The market is crowded with gold-per-hour trackers.** Adding more per-hour numbers does not set HuntMaster apart. Goals, accuracy and insight do.
2. **Use what only HuntMaster has.**
   - Per-mob loot attribution plus item goals can answer "how long until I have 100 Linen Cloth, and which mob should I kill for it?"
   - No reviewed addon answers that.
3. **Don't fill the tracker.**
   - Every successful addon keeps the overlay small and puts the detail in tooltips and a journal.
   - This matches the user's preference for the 2.2-style three stat lines.
4. **Alerts must be quiet:** one message per threshold crossing, hysteresis, and nothing during combat.
5. **Gathering is expected** of a farming tracker. It should appear only when the player gathers.

## Client constraints (WoW Forever 16001)

- The combat log is closed to addons on modern clients (noted by TryTracker and PLG AoE Farm Timer). HuntMaster uses `PARTY_KILL`, threat, nameplates and XP messages instead.
- Some values can be secret (`issecretvalue`). Every unit name or GUID read must be checked.
- Available and used by installed Forever addons:

| API | Used by |
|---|---|
| `TooltipDataProcessor.AddTooltipPostCall` (Unit, Object, Item) | NaowhForever Discovery, CheapUpgrades |
| `C_Container.GetContainerNumFreeSlots` / `GetContainerNumSlots` | NaowhForever QoL and Professions |
| `GetInventoryItemDurability`, `UPDATE_INVENTORY_DURABILITY` | NaowhForever QoL, armous_health |
| `GetLootSourceInfo` with GameObject GUIDs (herb and ore nodes), `IsFishingLoot` | NaowhForever Market (Runs.lua) |
| `C_Item.GetItemInfoInstant` (item class and subclass) | — |
| `C_Map.GetBestMapForUnit`, `C_Map.GetPlayerMapPosition` | — |
| `Settings.RegisterCanvasLayoutCategory` (Options → AddOns) | CheapUpgrades, QuestBagCleaner |
| `RaidNotice_AddMessage`, `UIErrorsFrame:AddMessage`, `PlaySound` | — |

- HuntMaster's saved variables are per character (`SavedVariablesPerCharacter: HuntMasterDB`). A mob or node database shared by all characters needs a new account-wide saved variable. That is a TOC change, so the client must be restarted.

## Sources

- [Yield](https://www.curseforge.com/wow/addons/yield)
- [Plunder Per Hour](https://www.curseforge.com/wow/addons/plunder-per-hour)
- [Sharpie's Loot Tracker](https://www.curseforge.com/wow/addons/sharpies-loot-tracker)
- [Haul](https://www.curseforge.com/wow/addons/haul-gold-per-hour-farm-session-tracker)
- [Farmin' Forever](https://www.curseforge.com/wow/addons/farmin-forever)
- [Purser](https://www.curseforge.com/wow/addons/purser)
- [FarmScope – Forever](https://www.curseforge.com/wow/addons/farmscope-forever)
- [MobInfo2](https://www.curseforge.com/wow/addons/mobinfo2)
- [FarmLog](https://www.curseforge.com/wow/addons/farmlog)
- [FarmLogs](https://www.curseforge.com/wow/addons/farmlogs)
- [Rarity](https://www.curseforge.com/wow/addons/rarity)
- [TryTracker](https://www.curseforge.com/wow/addons/trytracker)
- [Spearity](https://www.curseforge.com/wow/addons/spearity)
- [Drop it](https://www.curseforge.com/wow/addons/drop-it)
- [GrindCompanion](https://www.curseforge.com/wow/addons/grindcompanion)
- [Hoardlight](https://www.curseforge.com/wow/addons/hoardlight)
- [Loot Race Forever](https://www.curseforge.com/wow/addons/loot-race-forever)
- [GildedGauge](https://www.curseforge.com/wow/addons/gildedgauge)
- [LootAppraiser Reloaded](https://www.curseforge.com/wow/addons/lootappraiser-reloaded)
- [GoldMeter](https://www.curseforge.com/wow/addons/goldmeter)
- [MoneyLooter](https://www.curseforge.com/wow/addons/moneylooter)
- [FarmShift](https://www.curseforge.com/wow/addons/farmshift)
- [EvokeTracker](https://www.curseforge.com/wow/addons/evoketracker)
- [PLG AoE Farm Timer](https://www.curseforge.com/wow/addons/plg-aoe-farm-timer)
