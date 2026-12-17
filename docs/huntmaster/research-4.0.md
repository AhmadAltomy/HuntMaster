# HuntMaster 4.0: research and proposal

Research date: 2026-12-17. Baseline: HuntMaster 3.4.0 on WoW Forever 1.60.1 (Interface 16001). The earlier survey is in [research-farming-addons.md](research-farming-addons.md), and the backlog is in [feature-ideas.md](feature-ideas.md).

**Status:** the owner chose Atlas for 4.0 (LibForeverData optional, Plan tab plus New Hunt suggestion, all three map pin kinds). It shipped as 4.0.0. For 4.1 the owner chose **dungeon farming** over a full run tracker, because NaowhForever already has a Run Panel (splits, Need rolls, the 5-per-hour instance counter): runs inside hunts, hidden kills and loot, value with resets, ETAs in runs and dungeons in Plan. It shipped as 4.1.0. For 4.2 the owner kept only what no installed addon does: **Chase** and a **savings goal** with hours at your own net per hour. NaowhForever_Market already logs sales, resale profit and bag worth, so realized income and the sell list were dropped. It shipped as 4.2.0.

## What changed since the 3.1 research (2026-12-09)

### The market
Several new Forever addons have appeared in the last month. They are moving from "how much am I making" to "**what should I farm, and where**":

| Addon | What it does | Signal |
|---|---|---|
| **ForeverGold** | Ledger of every gold change by source, zone, character and day; gold/h by zone **and by dungeon**; Auction House profit with cost basis; savings goal with time-to-goal | ~188K downloads in 2 months. Players want **real** money, not estimates |
| **GoldScout** | Ranks what your character should farm by gold/h; Hunt mode with a waypoint arrow, nameplate markers and a small tracker; crowd-sourced drop rates via a Windows companion app | The forum thread praises the idea but complains about the **data**: wrong zones, wrong levels, missing drop sources |
| **ForeverWhatToFarm** | Static guide: 160+ farms by level, a materials planner, a smelting calculator | Static data, prices only, no gold-per-hour measurement |
| **GoldSpots** | Gold/h plus farm spots the player marks on the world map | The map is the selling point |
| **Gathering** (HydraMods) | Light gathering and loot tracker | 2.6M downloads. A small, quiet UI wins |
| **Haul** | All-in-one bar, rep and currencies, web sync | Customizable header |
| **metabot.gg** (web) | Best farms by level, computed from drop rates, mob health and AH prices; kills/h and gold/h per spot | Players look up "where to farm" outside the game |

Rare-spawn addons (RareScanner Forever, RareNet, Better Rare Spawns, Forever Sightings, Rare Spawn Alert) crowd that niche, so HuntMaster should not compete there.

### The game
- Level-60 raids (Barrow Deeps, Hyjal Summit, Onyxia's Lair) opened on 2026-12-09. Endgame players now spend much of their time in **instances**.
- The first content patch is expected in spring 2027. The Hardcore ruleset has no date.
- **Instance restrictions** (Midnight's rules, confirmed for Forever by a Blizzard representative in the UI developer Discord, and seen in NaowhForever's notes from The Deadmines):
  - Creature GUIDs and kill identities are secret, so `PARTY_KILL` fires but does not say which mob died.
  - Loot chat lines can be secret during a boss encounter, but they are readable otherwise.
  - `ENCOUNTER_END` reliably reports boss kills.
  - Addons cannot message other players inside instances. Outside instances, `C_ChatInfo.SendAddonMessage` works (NaowhForever uses it).
  - HuntMaster's per-mob attribution cannot work inside, but a whole-run summary can.

### What the installed client proves is possible
Each of these is used by an addon installed in the Forever client:

| Capability | API | Used by |
|---|---|---|
| Waypoint arrow | `C_Map.SetUserWaypoint`, `UiMapPoint.CreateFromCoordinates`, `C_SuperTrack.SetSuperTrackedUserWaypoint` | NaowhForever Core/Waypoint.lua |
| World map pins | `MapCanvasDataProviderMixin`, `map:AcquirePin` | NaowhForever Discovery RarePins.lua |
| Party addon messages (outside instances) | `C_ChatInfo.SendAddonMessage`, `CHAT_MSG_ADDON` | NaowhForever DungeonJournal RunSync.lua |
| Boss kills in instances | `ENCOUNTER_END` | NaowhForever DungeonJournal Kills.lua |
| Owned auctions and sales | `C_AuctionHouse.QueryOwnedAuctions`, `OWNED_AUCTIONS_UPDATED` | NaowhForever Market and Professions |

### LibForeverData: a database HuntMaster can read
`LibForeverData` (shipped with Polestar, built from forever-db for client 1.60.1) is installed by many players. Its API:
- `Get("item", id).sources`: the **NPCs that drop an item, with the drop chance**. For example, Felcloth lists about 30 mobs (5–35%), and Linen Cloth lists hundreds. About 1,800 items have sources. Ores have none, because they are nodes.
- `Get("npc", id)`: level range, rank (normal, elite, rare) and **spawn points in map percent**.
- `Spawns`, `ToUiMap`: spawn coordinates on UI maps.

**License:** the database is GPL-3.0, and HuntMaster is MIT. HuntMaster must **not bundle** the data. It can read the library at runtime when the player has it installed (`## OptionalDeps: LibForeverData`, then a test for the global), and work without it.

**Accuracy:** the data comes from classic-db, VMaNGOS and community sources. Forever has changed some mobs and drops, so the player's own observations must outweigh it quickly.

## Where HuntMaster can win
1. **It is the only addon that knows the player's own truth per mob.** It knows per-mob loot (even with area loot), the player's real kills/h, and their own Auction House prices. GoldScout and metabot guess these from crowd data or formulas, and players complain about exactly that.
2. **The database fills the cold start.** The database supplies an answer before the first kill. HuntMaster's own data then takes over. No other addon blends the two.
3. **Goals with a finish line** are HuntMaster's identity. Planning ("what do I need to farm, and how long will it take?") is the natural next step.
4. **Instances are now a blind spot** for every per-mob tracker. A run summary that respects the restrictions would fill it.

## Proposal: HuntMaster 4 "Atlas", from measuring to guiding

The tracker stays calm: the same three lines. New things live in the Journal, the world map, tooltips and New Hunt.

### A. Farm Planner (the headline)
- **"Where do I get this item?"**
  - Pick or drag an item, and HuntMaster lists every mob that drops it. For each mob it shows the drop % (your own data, or the database, with the source marked), level, elite/rare flag, zone and distance, the kills and **time to your goal at your own pace**, and value/h counting the mob's other drops too.
  - **Hunt this** fills New Hunt. **Take me there** sets the waypoint arrow to the nearest spawn cluster.
- **"What should I farm?"**
  - Mobs in your level band, ranked by expected value/h at your prices:
    - drop chance × price for each item, plus coins per kill (your data), times your kills/h for mobs of that level (from your history)
  - Filters: level band, zone, solo (no elites), and value or XP.
  - Every number says where it came from: "you" (your kills), "db" (the database) or "mixed".
- **The drop ETA works from the first kill.** The database chance becomes a weak prior, a third layer below this hunt and past hunts (Drops.lua already blends two layers).
- **Mob tooltips for mobs you have never killed**: "db: Felcloth 6.5%".
- Without LibForeverData, the Planner uses only the Bestiary and says so.

### B. Spots and the world map
- Every kill and gather outside instances records a coarse map position. Hunts group into **spots**: a zone plus a cluster, named after the main mob.
- The Journal gets **Spots**, ranked by value/h, XP/h and kills/h, the best character, the last visit, and a trend (is it getting crowded?). Clicking a spot loads it as a preset.
- **World map pins:**
  - your spots, as a coin sized by value/h
  - for the running hunt, database spawn points of the target mobs (can be turned off)
- **"Spot dried up" alert** (off by default, quiet): kills/h over the last 10 minutes fell below 60% of this hunt's average. The alert suggests your next-best spot nearby. It follows the existing alert rules: once per crossing, never in combat.

### C. Runs: dungeons and raids
- A **Run** starts automatically on entering an instance. It records time, bosses killed (`ENCOUNTER_END`), your loot (chat lines outside encounters), coins, XP, a trash kill count (the count only, because identities are secret), value, value/h, and the repair cost afterwards.
- **Run history per dungeon**: best time, average value/h and drops seen.
- **Records compare** dungeon and open-world farming: "Stratholme 38/h vs Felwood 52/h".
- The limits are stated honestly in the UI: no per-mob loot inside instances.

### D. Real money
- **Realized income:**
  - vendor sales of hunt loot
  - Auction House sales from mail invoices (`GetInboxInvoiceInfo`), with deposits and fees
  - History shows "est. 42 • sold 38 so far"
- **Savings goal across hunts:** for example "Epic mount: 1000g". It tracks progress from your gold on hand, and an ETA in **farming hours at your average net/h**.
- **Sell list:** loot from hunts still in your bags, with the best channel (AH or vendor) and the total.

### E. Chase: rare drops
- A **Chase** goal for one rare item tracks attempts across hunts and characters.
- It shows the chance you would have it by now, 1 − (1 − p)^n, and the median number of attempts.
- On the drop, a celebration and a record: "dropped on attempt 213".

### F. Smaller additions
- Hunt timeline (5-minute bars) in the Journal
- Reputation and currencies per hour
- Characters page
- `/hm report`
- Translated UI text (competitors ship 6–7 languages)

### G. Party hunts (later)
- A shared goal and party totals through addon messages. These work outside instances only.

## Release plan (suggested)

| Release | Contents | Saved data |
|---|---|---|
| **4.0.0 "Atlas"** | A (Planner, database prior, waypoints) + B (spots, map pins) | Positions in the ledger; spots in `HuntMasterShared` (version 2). 3.x cannot read the new shared format, so this is a real major |
| 4.1.0 "Runs" | C | Runs in history |
| 4.2.0 "Ledger" | D + E | Sales, savings goal, chases |
| 4.3.0 | F, then G | |

## Risks and open questions
- **Database accuracy on Forever.** Show the source of every number. Let observed data take over after about 30 kills.
- **Secret values.** Positions come from `C_Map.GetPlayerMapPosition`, which returns nil in instances, and the code must check for that. Runs need an in-game check of what is readable in each instance type, and whether battlegrounds count as instances.
- **License boundary.** Read LibForeverData at runtime only, and never copy its data into the repo.
- **Planner performance.** Build the item→mob index lazily, only for items that have a price, and cache it per session.
- **Market impact.** A ranking that everyone follows floods one item (raised in the GoldScout thread). Ranking with the player's own pace and prices spreads players out more than one global list does.

## UI options to choose from (Planner placement)
1. **A new Journal page, "Plan"**, with two tabs: *Find item* and *Best farms*.
2. **Inside New Hunt**: type or drag an item and get suggestions under the goal row.
3. **Both**: short suggestions in New Hunt, the full page in the Journal. (Recommended.)

## Sources
- [ForeverGold](https://www.curseforge.com/wow/addons/forevergold)
- [ForeverWhatToFarm](https://www.curseforge.com/wow/addons/foreverwhattofarm)
- [GoldScout forum thread](https://us.forums.blizzard.com/en/wow/t/i-made-a-free-addon-that-tells-you-what-your-character-should-farm-for-gold/2409046)
- [Gathering](https://www.curseforge.com/wow/addons/gathering)
- [GoldSpots](https://www.curseforge.com/wow/addons/goldspots)
- [Haul](https://www.curseforge.com/wow/addons/haul-gold-per-hour-farm-session-tracker)
- [metabot.gg gold farms](https://metabot.gg/en/wow-forever/gold-farming)
- [WoW Forever addon restrictions](https://wowforevertierlist.com/addons/restrictions)
- [What the Forever beta breaks for addons](https://wowforeverbuilds.com/news/what-the-wow-forever-beta-breaks-for-addons-secret-health-values-dead-secure-sni)
- [WoW Forever roadmap](https://warcraftmaps.com/roadmap)
- [RareNet](https://www.curseforge.com/wow/addons/rarenet), [Better Rare Spawns](https://www.curseforge.com/wow/addons/better-rare-spawns/files/all), [Forever Sightings](https://www.curseforge.com/wow/addons/forever-sightings)
- [Rarity](https://www.curseforge.com/wow/addons/rarity), [TryTracker](https://www.curseforge.com/wow/addons/trytracker)
