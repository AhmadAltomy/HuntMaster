<div align="center">

# HuntMaster

**Farming goals, drop-rate ETAs, a farm planner and live hunting statistics for World of Warcraft: Forever.**

[![CI](https://github.com/AhmadAltomy/HuntMaster/actions/workflows/ci.yml/badge.svg)](https://github.com/AhmadAltomy/HuntMaster/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/AhmadAltomy/HuntMaster?label=release)](https://github.com/AhmadAltomy/HuntMaster/releases/latest)
[![WoW Forever 1.60.1](https://img.shields.io/badge/WoW%20Forever-1.60.1%20(16001)-ffcc66)](#compatibility)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

![HuntMaster tracking a hunt](docs/images/hero.png)

</div>

HuntMaster turns farming into a goal with a finish line. Tell it what you are after, such as 200 Dustbelcher Brutes, 20 Copper Ore, or simply "everything I kill for the next hour", and it counts kills, loot, coins, XP and gathering as you play. It tells you how fast you are going, what it is worth, and **how long until you are done**. Before you start, it tells you **where to farm**: which mob drops what you need, how long it will take at your own pace, and the way there.

## Features

- **Coach.** Say how long you have and whether you want gold, XP or an item: HuntMaster suggests the best three hunts from your own numbers, the trip included. While you farm, it tells you when another spot of yours pays better.
- **Try a spot.** `/hm try` measures a place for 15 minutes and tells you to stay, or to go to a better spot of yours.
- **Farm loops.** A planned round through the camps of a mob, or of the best mobs in your zone, timed to when they come back. The tracker and the game's waypoint guide you from stop to stop, the stops show on the world map and the minimap, and the loop learns from your laps.
- **Hunt recap.** After each hunt: what you made, how that compares with your usual there, and the best drop.
- **Farm planner.** Journal → Plan: find every mob that drops an item, and the herbs and veins you gathered it from, ranked by the time your amount takes at your own pace for each mob; the best farms near your level by value per hour; and your own best spots. One click adds the hunt, sets a waypoint or shows the spawns on the world map.
- **Spots and map pins.** Every saved hunt remembers where it happened. Your spots, your targets' spawns and the planner's pick show on the world map.
- **Chase rare drops.** Count every try at a rare item across hunts and characters, see how lucky you are and how many tries it takes, and get a celebration on the drop. A savings goal shows the hours of hunting left at your own net per hour.
- **Dungeon farming.** A hunt keeps counting inside dungeons, run after run: bosses, kills and loot the game hides, value per run and per hour with resets, item goals in runs, and your dungeons ranked next to your open-world spots.
- **Free hunts.** Type `/hm go` and every mob you kill is counted, with no setup.
- **Goals.** Kill goals per mob or combined, item goals (newly looted or in your bags), a timer, and finish rules (All, Any, Kills, Loot, Time).
- **Drop-rate ETA.** For an item goal, HuntMaster learns how often each mob drops it and estimates the **kills and time left**, with a confidence mark. With LibForeverData installed, the estimate starts at your first kill.
- **Live statistics.** Kills/h with the ETA, XP/h with your level in % and time to level (rested-aware), and the value of your loot per hour after the 5% Auction House cut.
- **Leveling.** Hover the XP line for a panel with your level bar, time and kills to the next level, and your best XP mobs. Set a level as the goal, and look up how long each level took.
- **Minute chart.** Turn it on with `/hm chart`: a bar for each minute of the hunt on the tracker, for value, XP or kills, so you see at once when a place dries up.
- **Loot per mob.** Even with area loot, HuntMaster knows which corpse each item and coin came from: value per kill, drop rates and the best mob to farm.
- **Mob tooltips.** Hover a mob you have farmed before, on any character, to see kills, value per kill and top drops; with LibForeverData, also mobs you have never killed.
- **Gathering.** Herb, mining, skinning and fishing nodes per hour, value per node, node tooltips and gathering goals.
- **Profit.** Repairs, vendor purchases and flights during a hunt, quest gold, and your **net** per hour. Set a value goal such as "earn 50g".
- **Quiet alerts.** A "bags full in 12 min" forecast and low-durability warnings. Each alert fires once and waits until combat ends. A big-drop alert tells you when something valuable drops.
- **Auto-pause** in town, on flights, while dead or idle, so your rates stay honest.
- **Journal.** The current hunt by item, mob, node or 5-minute timeline, a full history with records, presets, and a settings panel with categories.
- **Share a hunt.** `/hm report party` sends a one-line summary: time, kills, XP, value, their rates and reputation.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/images/tracker-compact.png" alt="Compact tracker"><br><sub><b>Compact tracker:</b> top mobs and loot, then kills/h, nodes/h, XP/h with time to level, and value per hour.</sub></td>
    <td width="50%"><img src="docs/images/tracker-details-mobs.png" alt="Details view, Mobs tab"><br><sub><b>Details:</b> Mobs and Items tabs, corrections, and totals with "now" rates for the last 15 minutes.</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/images/mob-tooltip.png" alt="Mob tooltip with drop rates" width="620"><br><sub><b>Mob tooltips:</b> kills, value per kill, XP and drop rates from every hunt on every character.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/journal-mobs.png" alt="Journal, current hunt by mob"><br><sub><b>Loot per mob:</b> kills, XP, coins, value, value per kill and the best drop with its rate.</sub></td>
    <td><img src="docs/images/journal-items.png" alt="Journal, current hunt by item"><br><sub><b>Items:</b> everything looted with Auction House and vendor values and price age.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/journal-gathering.png" alt="Journal, gathering nodes"><br><sub><b>Gathering:</b> nodes gathered, items per node and value per node.</sub></td>
    <td><img src="docs/images/new-hunt.png" alt="Hunt setup window"><br><sub><b>Hunt setup:</b> targets, item goals, gathering goals, finish rule and timer.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/journal-history.png" alt="Journal history"><br><sub><b>History:</b> every saved hunt with time, kills, XP/h and value then and now.</sub></td>
    <td><img src="docs/images/journal-records.png" alt="Journal records"><br><sub><b>Records:</b> your best hunts by value, value per hour, kills and XP.</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/images/settings.png" alt="Settings, Alerts page" width="620"><br><sub><b>Settings:</b> eight pages; here the quiet bag and durability alerts.</sub></td>
  </tr>
</table>

## Installation

1. Download `HuntMaster-X.Y.Z.zip` from the [latest release](https://github.com/AhmadAltomy/HuntMaster/releases/latest).
2. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`, so the path is `AddOns/HuntMaster/HuntMaster.toc`.
3. Restart the game, or log in, and make sure HuntMaster is enabled in the AddOns list.

To find the folder, open Battle.net → WoW Forever → the gear icon → **Show in Finder** (macOS) or **Show in Explorer** (Windows). When updating, replace the whole `HuntMaster` folder and restart the client. Your hunts and settings are kept.

## Quick start

| You want to… | Do this |
| --- | --- |
| Count everything you kill | `/hm go` (or **Free Hunt** in the New Hunt window) |
| Farm a specific mob | Target it, `/hm`, **Add Target**, set the goal, **Start Hunt** |
| Farm an item | `/hm`, drag the item from your bags onto the item box, set the amount, **Start Hunt** |
| Find where an item drops | `/hm plan Felcloth`, pick a mob, then **Hunt**, **Go** (waypoint) or **Map** |
| See everything about the hunt | Click **+** on the tracker for Details, or the book icon for the Journal |
| Stop and save | `/hm stop`. The hunt goes to Journal → History. |

### Commands

`/hm` or `/huntmaster`, followed by:

| Command | What it does |
| --- | --- |
| *(none)* / `hide` | Show or hide the tracker |
| `go` | Start a Free hunt |
| `try` | Measure this place for 15 minutes |
| `plan [item]`, `spots` | Open the planner, on an item (name, link or ID), or on your spots |
| `start`, `pause`, `resume`, `stop`, `reset` | Control the hunt |
| `edit` | Edit the running hunt |
| `journal`, `history`, `records`, `presets`, `settings` | Open a Journal page |
| `compact` | Switch between compact and Details |
| `add [goal]` | Add your target as a goal |
| `scale 50-200`, `lock`, `reset layout` | Size, lock and reset the windows |
| `stats` | Print the hunt's statistics in chat |
| `report [party\|raid\|guild\|instance\|say\|whisper name]` | A one-line summary of the hunt, or of your last saved hunt |
| `diag` | What your client supports, for bug reports |
| `debug` | Kill-detection diagnostics, for bug reports |

You can also set key bindings in Options → Keybindings → AddOns → HuntMaster. The complete player guide, covering every view, setting and rule, is in [HuntMaster/README.md](HuntMaster/README.md).

## Compatibility

- **Client:** World of Warcraft: Forever 1.60.1 (Interface 16001). Forever uses the Mainline (retail) API, so Classic Era clients are not supported.
- **Language:** kills, loot and XP are read from chat lines through the client's own strings, and are tested on English (enUS) clients.
- **Prices:** from your own Auction House scans, or from NaowhForever or Auctionator when installed. No other addon is required.
- **Drop and spawn data (optional):** [LibForeverData](https://github.com/fitzforge/polestar/tree/main/forever-db), installed with Polestar, adds mobs you have never killed to the planner, tooltips and ETAs. HuntMaster reads it in memory and does not copy it. Without it, everything works from your own hunts.
- **Saved data:** hunts, presets and settings from every earlier version (1.1.0 onward) load and upgrade automatically.

## Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/AhmadAltomy/HuntMaster/issues). For a counting problem, please include your client build (`/dump GetBuildInfo()`) and the `/hm diag` and `/hm debug` output.

To work on the code, see [CONTRIBUTING.md](CONTRIBUTING.md). The whole addon runs in Lua simulations (`python3 scripts/hm.py test`), so most changes can be tested without opening the game. [docs/architecture.md](docs/architecture.md) explains how the code is organized, and [CHANGELOG.md](CHANGELOG.md) lists every release.

## License

[MIT](LICENSE) © AhmadAltomy
