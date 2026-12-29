# Changelog

All notable changes to HuntMaster. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/) as described in [CONTRIBUTING.md](CONTRIBUTING.md#versioning).

## [Unreleased]

## [5.4.0] - 2026-12-29

### Added
- **Your level on the tracker:** the XP line shows how full your level is, with a thin bar under it and rested XP ahead. Settings → Tracker turns each off.
- **New XP hover:** a panel with a big level bar, the XP to go, time and kills to the next level, speed, and where this hunt's XP came from.
- **XP goal** in New Hunt: reach a level, or gain an amount of XP. Hunt Again after a level goes for the next one.
- **Level-up message** with the hunting time, kills and XP per hour the level took, and Journal → Records → Levels to look them up.
- **Best XP mobs** in the XP hover, XP per kill in Details, and a note when you have outleveled a mob.
- The recap, the History hover, the minimap button and /hm report show what a hunt did for your level.
- Quest XP has its own row, also for quests handed in while the hunt is paused in town.

### Changed
- "Level in" follows your last 15 active minutes and leaves quest XP out, so one hand-in no longer makes it too short.

### Fixed
- Rested XP was expected to last twice as long as it does, which made the level time too short.
- The level time no longer counts a rested bonus you have used up.
- "Level in" waits for the first active minute, like XP/h.
- Hunt Again no longer ends a hunt when its goals cannot start again.

Restart the client after updating.

## [5.3.0] - 2026-12-25

### Added
- **Minute chart on the tracker:** one bar for each active minute of your hunt, with your average as a dashed line. It is off at first: turn it on in Settings → Tracker or with /hm chart.
- Click the chart for value, XP or kills. Hover a bar for that minute's value, coins, kills, XP and best items.
- Settings → Tracker: show the last 15, 30 or 60 minutes.

Restart the client after updating.

## [5.2.0] - 2026-12-19

### Added
- **Farm loops:** a planned round through a mob's camps that takes about as long as the mobs need to come back. The tracker's last line and the game's waypoint guide you from stop to stop; click skips a stop, right-click has more.
- **Where loops come from:** the best loop of your zone by value or XP (Journal → Plan → Loops, or /hm loop), **Loop** for one mob in Find item and Best farms, or **From this hunt**: the places where you really killed.
- **On the maps:** numbered stops and the way between them on the world map, and the next three stops on the minimap.
- **Loops learn:** how long mobs really take to come back, and your own fight and walking times. When a clearly better round is found after a lap, the tracker offers it; nothing changes by itself.
- **Saved loops** for all your characters, with laps, best lap, kills and value per hour at today's prices. The Coach suggests them too, and the recap shows your laps.
- Settings → Planner → Farm loops: world map, minimap and better plans, each on or off.

Restart the client after updating.

## [5.1.0] - 2026-12-18

### Added
- **Hunt recap:** when a hunt is saved, a short summary opens instead of New Hunt: value, kills and XP against your usual there, the best drop, and buttons to hunt again. Settings → Hunting turns it off.
- **Try a spot** (**Try** in Details, **Try 15m** in New Hunt, or /hm try): measures a place for 15 active minutes, then the tracker says to stay, or names a better spot of yours.
- **Herbs, ore and leather in the planner:** Find item and the Coach list the nodes you have gathered, with time, waypoint and map.
- Older hunts saved without a position become spots, placed where their main mob lives (needs LibForeverData).

### Changed
- Your spots' value follows today's prices instead of the prices on the day of each hunt.

### Fixed
- Deleting a hunt also takes its kills, loot and value out of your spots, mobs, nodes and dungeons.

Restart the client after updating.

## [5.0.0] - 2026-12-18

### Added
- **Coach** (Journal → Plan → Coach, or /hm coach): say how long you have and whether you want gold, XP or an item, and get the best three hunts, with the trip there counted.
- New Hunt shows the Coach's best suggestion above the goals, with the next ones behind the arrows. **Use** fills in the hunt and the timer.
- **A better spot:** while another spot of yours pays at least 25% more than your last 15 minutes, the tracker's last line names it. Click it for a waypoint. One chat message says so too; each has a setting.
- Every kill is timed, so the planner knows your real pace for each mob instead of one average for all.
- HuntMaster remembers the mobs you were fighting when you died, and warns you in their tooltip and in the Coach.
- Ready for Hardcore and Self-Found: vendor prices on Self-Found characters, one dungeon a day below level 60, and your last hunt is saved when you die on Hardcore.

### Changed
- Find item, Best farms and chase times use your pace for that mob. Times for elites you have not fought are longer, as they should be.
- New Hunt is a little taller to fit the Coach line.

### Removed
- The "Spot dried up" alert and its setting: the better spot message replaces it.

Restart the client after updating.

## [4.3.2] - 2026-12-18

### Fixed
- Two of your characters with the same first name but different surnames are kept apart in the account-wide mob data and in chases.
- The planner's dungeon hover shows your character's name without a stray dash.

## [4.3.1] - 2026-12-18

### Fixed
- Settings → Hunting no longer runs past the bottom of the Journal at its smallest size; the Journal's minimum height is a little taller.
- The line under a hunt's title in the Journal stays on one line, with your top reputation and "+N more".

### Changed
- Saved hunts show the reputation gained on that line too, as the running hunt does.

## [4.3.0] - 2026-12-18

### Added
- Journal → Current hunt → **Timeline**: the hunt in 5-minute blocks of kills, XP and value, also for saved hunts.
- Reputation gained during a hunt, with per hour, in the XP hover, the minimap hover, the Journal and History.
- `/hm report [party|raid|guild|instance|say|whisper name]`: a one-line summary of the hunt, or of your last saved hunt.
- Stop offers **Discard** to end a hunt without saving it.
- `/hm diag`: what your client supports, to paste into a bug report.
- Settings: Resume after a reload (Hunting), Skip short empty hunts (Data).

### Fixed
- Mobs that drop only stone, ore or salt (such as rock elementals) no longer count as skinned or mined nodes. Saved hunts and the mob database are repaired on login.
- An item left on one corpse is no longer booked to the next corpse that drops the same item.
- A big drop whose price was still loading reported fewer items than you looted.
- Show on map waits for combat to end and then opens, instead of doing nothing.
- Hovering an herb or vein without object details now shows its node lines; mailboxes and doors are no longer kept as node names.
- XP from kills and critters are read in every client language.
- `/hm stats` with no hunt running now says so.
- Per-hour numbers in hovers use active time only.

### Changed
- A hunt running at `/reload` or logout resumes with your first fight or loot.
- A hunt under 2 minutes with no kills, loot or coins (only quest XP) is not saved to History.
- Area looting many corpses redraws the tracker once per frame, and fights read threat less often.
- Auction House quotes older than 7 days are removed at login.

## [4.2.0] - 2026-12-17

### Added
- Chase a rare drop: every try across hunts and characters, your chance by now, the tries for even odds, and a celebration with the try it took when it drops.
- Tries count with or without a hunt: each corpse you loot of a mob that drops it, and each node or catch that yields it.
- Journal → Goals: your chases and a savings goal with the hours of hunting left at your own net per hour.
- A chase line in the tracker for 10 minutes after a try, item and mob tooltip lines for chases, and a Chase button in Plan → Find item.
- `/hm chase [item]` and `/hm goals`.
- Settings: Count chase tries (Hunting), Chase line (Tracker), Chase drop and Savings goal reached (Alerts), Chases in tooltips (Tooltips).

### Fixed
- Plan → My spots and the map pin hover showed the last hunt as thousands of days ago.

### Changed
- The Journal tabs are narrower to fit the Goals tab.
- Restart the client after updating.

## [4.1.0] - 2026-12-17

### Added
- Dungeon farming: a hunt keeps counting inside dungeons and raids, and each visit to a copy of an instance is a run inside the hunt.
- A run line in the tracker inside instances (`Run 3 • 2 bosses` and its time), with the run's value, kills and bosses on hover (Settings → Tracker).
- Boss kills, and kills the game hides from addons, counted for each run.
- Journal → Current hunt → **Runs**: each run's time, bosses, kills, value and value per hour, and the hunt's value per hour with resets. History names hunts after their dungeon ("Stratholme ×5").
- Item goals for dungeon drops estimate in runs: "~1 per 3.2 runs • 6 runs • 2h 40m".
- Plan lists your dungeons: one row per dungeon in Find item, and dungeons in Best farms and My spots with Load and Map.
- Settings → Hunting → Track dungeon runs.

### Fixed
- Coins and items looted while the game keeps the loot chat line secret (as in boss fights) are now counted, from your money and the loot window.

### Changed
- The "spot dried up" alert stays quiet in hunts with dungeon runs.
- Restart the client after updating.

## [4.0.1] - 2026-12-17

### Fixed
- A Lua error when the planner's **Map** button, or any map change, drew HuntMaster's pins on the world map.
- The planner no longer suggests guards of your own faction or NPCs that never spawn (such as Target Dummy) for drops.

## [4.0.0] - 2026-12-17

### Added
- Journal → **Plan**: find every mob that drops an item, with level, zone, distance and the time your amount takes at your usual pace; **Best farms** near your level by value per hour; **My spots**.
- **Hunt**, **Go** and **Map** buttons in the planner: add the hunt to New Hunt, set a waypoint to the closest spawns, or show them on the world map.
- Spots: each saved hunt remembers where it happened; hunts at the same place share a spot with its best hunt as a preset, for all characters.
- World map pins for your spots, your targets' spawns while hunting, and the planner's pick (Settings → Planner).
- Optional LibForeverData (installed with Polestar): drop chances and spawns for mobs you have never killed. Nothing is copied or saved.
- Drop-rate ETA from the first kill when the database knows the drop; your own loot takes over after 30 corpses.
- Mob tooltips for mobs you have not killed yet, from the database (Settings → Tooltips).
- New Hunt suggests the best mob for an item goal no target drops, with + mob, Go and Plan….
- "Spot dried up" alert when your kills slow down a lot (Settings → Alerts, off by default).
- `/hm plan [item]`, `/hm spots` and a Plan key binding.

### Changed
- The best mob for an item goal is one in the open world; dungeon mobs only when nothing else drops it.
- New Hunt is a little taller to fit the suggestion line.
- Restart the client after updating.

## [3.4.0] - 2026-12-11

### Added
- Spending during a hunt: repairs, vendor purchases and flights, also while paused in town.
- Quest gold as its own amount, and **net** value (estimate plus quest gold, minus spending).
- Details shows a spent and net line once you spend; the value hover, a Journal **Spent** card and History hovers break it down.
- Settings → Hunting → Profit: count spending, count quest gold, and **Show net value** for the value line.
- **Value goal** in New Hunt ("earn 50g"): a goal row with a bar, an ETA and a goal-reached message.
- **Big-drop alert** for an item worth at least a set amount (10g by default), queued until combat ends; starred hunts in History.
- A junk total (gray items) in the value hover and the Journal's Vendor card.

### Changed
- Gray items stay out of the compact top loot (Settings → Tracker brings them back); Details → Items still lists them.
- New Hunt is a little taller to fit the value goal.
- Restart the client after updating.

## [3.3.2] - 2026-12-09

### Changed
- The TOC now names the author, website and license, and its notes describe what the addon does.
- The guide links to the project page for the changelog and bug reports.

## [3.3.1] - 2026-12-09

### Changed
- Details view: mobs and items are on two tabs, **Mobs** and **Items**, each with its row count. A hunt opens on Mobs, or on Items when it has item goals and no mobs; the tab you pick is kept for that hunt.
- The Items tab lists everything you looted, most valuable first. The "Most valuable loot" setting now sizes only the compact view.

## [3.3.0] - 2026-12-09 — Gathering

### Added
- Herb, mining, skinning and fishing nodes, detected from what you loot. Chests stay plain loot.
- A gathering line in the tracker (Auto, Always or Off) with nodes per hour and kinds, and a hover with value per node.
- Journal → Current hunt → Gathering view; node tooltips with gather counts and yield.
- Gathering goals in New Hunt: any herb, ore or leather, node counts, and known gathered items.
- Drop-rate ETA from items per node for herb, ore and leather goals.
- Auto-start on the first gather. Settings → Gathering page.

## [3.2.0] - 2026-12-09 — Alerts

### Added
- Bag space and durability marker with a "bags full in" forecast.
- One alert per crossing (chat, sound or on-screen), queued until combat ends.
- Auto-start on the first kill outside town, and auto-finish after a long pause.
- Settings → Alerts and Hunting pages.

## [3.1.0] - 2026-12-09 — Drops

### Added
- An account-wide mob database (`HuntMasterShared`), built from saved hunts.
- Drop-rate ETA for item goals: kills left and time left, with a confidence mark.
- Mob tooltips with kills, value per kill and top drops.
- Settings reorganized into category pages, plus an Options → AddOns panel.

## [3.0.5] - 2026-12-09

### Fixed
- Fixes and polish after 3.0.0 (3.0.1 to 3.0.5).

## [3.0.0] - 2026-12-09 — Free hunts

### Added
- **Free** mode and `/hm go`: every mob you kill is counted and added automatically.
- A kill ledger for every hunt, loot and coins per mob, and the Journal Mobs view.
- Auto-pause in town, on flights, while dead or idle.
- Valuation settings with the 5% Auction House cut; top mobs and top loot in the compact tracker.

### Changed
- Unlimited mode became Free.

## [2.2.0] - 2026-12-08

### Added
- Key bindings (toggle, pause, journal, edit) and editing targets and goals during a hunt.

## [2.1.0] - 2026-12-08

### Added
- One New Hunt window for targets, item goals and finish rules; the Journal with history and records.

## [2.0.0] - 2026-12-08

### Added
- Item goals (Loot or Bags counting), a timer and finish rules (All, Any, Kills, Loot, Time).
- Earnings and value tracking with Auction House prices.

## [1.1.0] - 2026-12-08

### Fixed
- Fixes to the first release.

## [1.0.0] - 2026-12-08

### Added
- First release: kill goals per mob (Individual, Combined or Unlimited), a movable tracker with ETA, and a minimap button.
