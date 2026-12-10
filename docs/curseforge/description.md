dsfdsdf


![HuntMaster](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/hero.png)

## Farming with a finish line

**HuntMaster** turns farming into a goal you can see coming. Tell it what you are after, such as 200 Dustbelcher Brutes, 20 Mithril Ore, or simply everything you kill for the next hour. It counts your kills, loot, coins, XP and gathering as you play, and tells you **how fast you are going, what it is worth, and how long until you are done**.

No setup is needed to start: type **/hm go** and every mob you kill is counted.

## Features

- **Free hunts.** `/hm go` counts every mob you kill, with no setup. Critters are ignored, and you can tell it to always ignore any mob.
- **Goals.** Kill goals per mob or combined, item goals (newly looted, or the count in your bags), gathering goals, a timer, and finish rules: All, Any, Kills, Loot or Time.
- **Drop-rate ETA.** For an item goal, HuntMaster learns how often each mob drops the item and estimates the **kills and time left** (for example `Silk Cloth 34 / 100 • ~210 kills • 41m`), with a confidence mark while data is thin.
- **Live statistics.** Kills/h with ETA, XP/h with time to level (rested XP included), and the value of your loot per hour after the 5% Auction House cut. "Now" rates show your pace over the last 15 minutes.
- **Loot per mob.** Even with area loot, HuntMaster knows which corpse each item and coin came from: value per kill, drop rates and the best mob to farm.
- **Mob tooltips.** Hover a mob you have farmed before, on any of your characters, to see kills, value per kill, XP and its top drops.
- **Gathering.** Herbs, mining, skinning and fishing: nodes per hour, items and value per node, and node tooltips.
- **Quiet alerts.** A "bags full in 12 min" forecast and low-durability warnings. Each alert fires once, never during combat, and you can switch each one off.
- **Honest rates.** The hunt pauses automatically in town, on flight paths, while dead or when idle, so downtime never drags your numbers down.
- **Journal.** The current hunt by item, mob or node, a history of every hunt with records, saved presets, and eight pages of settings.

## Screenshots

**Compact tracker and Details**

![Compact tracker](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/tracker-compact.png) ![Details view](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/tracker-details-mobs.png)

**Mob tooltips**

![Mob tooltip](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/mob-tooltip.png)

**Loot per mob**

![Journal: mobs](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/journal-mobs.png)

**Gathering**

![Journal: gathering](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/journal-gathering.png)

**History and records**

![Journal: history](https://raw.githubusercontent.com/AhmadAltomy/HuntMaster/main/docs/images/journal-history.png)

## Getting started

| You want to… | Do this |
| --- | --- |
| Count everything you kill | `/hm go` |
| Farm a specific mob | Target it, type `/hm`, click **Add Target**, set the goal, then **Start Hunt** |
| Farm an item | `/hm`, drag the item from your bags onto the item box, set the amount, then **Start Hunt** |
| See everything about the hunt | Click **+** on the tracker for Details, or the book icon for the Journal |
| Stop and save | `/hm stop` (the hunt goes to Journal → History) |

**Commands:** `/hm` or `/huntmaster`, followed by `go`, `start`, `pause`, `resume`, `stop`, `edit`, `journal`, `history`, `records`, `presets`, `settings`, `compact`, `scale 50-200`, `lock`, `reset layout`, `stats` or `debug`. With no command, `/hm` shows or hides the tracker. Key bindings are under Options → Keybindings → AddOns → HuntMaster.

## Compatibility

- Made for **World of Warcraft: Forever** (1.60.1, Interface 16001).
- Kills, loot and XP are read through the client's own chat strings; tested on English (enUS) clients.
- Prices come from your own Auction House scans, or from **NaowhForever** or **Auctionator** when installed. No other addon is required.
- Your hunts and settings carry over when you update.

## Feedback and source

HuntMaster is open source (MIT). Bug reports and ideas are welcome on [GitHub Issues](https://github.com/AhmadAltomy/HuntMaster/issues). For a counting problem, please include your client build (`/dump GetBuildInfo()`) and the `/hm debug` output.

Source code, changelog and the full guide: [github.com/AhmadAltomy/HuntMaster](https://github.com/AhmadAltomy/HuntMaster)
