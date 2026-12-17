# HuntMaster 3.4.0

For WoW Forever 1.60.1 (16001). Extract HuntMaster into _forever_/Interface/AddOns so HuntMaster.toc sits directly inside HuntMaster. Restart the client after installing or updating (a /reload is not enough when a release adds files). What changed in each version is in CHANGELOG.md on the project page: https://github.com/AhmadAltomy/HuntMaster. Saved hunts, presets and settings from 1.1.0 and 2.x load unchanged; Unlimited hunts and presets become Free.

## Free hunt

The quickest way to farm: click **Free Hunt** in the New Hunt window, or type **/hm go**. Every mob you kill is counted. A mob you have not killed yet this hunt is added at 1, then counts up. Its name comes from your target, mouseover or nameplates; until then it shows as "NPC #id". Critters are ignored (Settings → Hunting). Your New Hunt setup is kept and comes back when the Free hunt ends.

**Free** is also the third mode in New Hunt (Individual, Combined, Free), so a Free hunt can still have item goals, a timer or a few mobs listed in advance. **Continue Farming** after a completed hunt also counts every kill.

To stop counting a mob, open Edit and click its X: **Remove** stops it for this hunt, **Always ignore** stops it in every Free hunt. Settings → Hunting lists the ignored mobs; Remove counts one again.

## Hunt with goals

Click the minimap icon or use /hm to open **New Hunt**:

- **Targets**: target a hostile creature and click Add Target. Each entry uses its NPC ID. Choose Individual (a goal per mob), Combined (one shared total) or Free (count every kill, no kill goal).
- **Item goals**: drag a bag item onto the box, or click the box and shift-click an item. Set the quantity and pick **Loot** (newly collected) or **Bags** (your bag count, starting items included).
- **Finish**: All, Any, Kills, Loot or Time, with a timer in active minutes (0 = off).
- **Value goal**: earn a set amount of gold, such as 50g, counted as the estimated value (coins plus items). It is a goal like an item goal: a row with a bar and an ETA, and it finishes the hunt under All, Any and Loot (0 = none).

Presets and Journal buttons sit in the title bar. Drag the bottom-right corner to make the window larger.

Every hunt keeps a kill ledger of everything you kill, not only the goals. Kills of other mobs show in Details → Mobs under the goals as "not a goal", in Journal → Current hunt → Mobs, and in History as all kills.

## The tracker

The compact tracker shows:

- the state (Hunting, Paused, Paused: in town, Complete) and, under it, the progress (with the ETA in goal hunts) and the active time, or the time left when the hunt has a timer
- **rows**: goal mobs and item goals. In a Free hunt, the **top mobs** by kills (3 by default) with "+N more mobs"
- the **most valuable loot** of the hunt (3 by default; item goals are not repeated, gray items are left out unless Settings → Tracker includes them)
- three lines, as in 2.2:
  - **kills/h**, with the ETA (goal hunts) or the time left (timed hunts) on the right
  - **XP/h**, with the time to your next level on the right (hidden at the level cap)
  - **"23s est."**: everything earned so far (coins plus items at what they sell for), with the **value per hour** on the right

Hover a line for what is behind it:
- **Kills**: total, the last 15 minutes, goal and ETA, most killed mob, active time
- **XP**: total, the last 15 minutes, time to the next level, and XP from kills, quests and other, and the rested bonus
- **Value**: total, the last 15 minutes, coins, and items at auction and at vendor prices, gray items (junk), and spending, quest gold and net once there are any

Rates show "-" during the first active minute, when one kill or coin would read as a huge rate. Settings → Tracker lines turns each line on or off.

Pause, **Edit**, **+** (Details) and the journal book sit on the first line. Hover a row for its numbers; right-click a mob row to type its count. Drag to move. Drag the corner to resize: the width stretches the rows and the height sets how many goal rows show (scroll for the rest). The top mobs and top loot always show in full; Settings → Compact tracker sets how many (0 hides the loot rows). Rows without a goal bar take a single line. Lock is in Settings (or /hm lock).

**Details** (**+**) has Pause in the same place, then:

- two tabs, **Mobs** and **Items**, each with how many rows it has. A hunt opens on Mobs, or on Items when it has item goals and no mobs; the tab you pick is kept for the rest of that hunt.
  - **Mobs**: every mob with its kills, rate per hour and share of all kills, with a share bar (goal mobs show their goal bar instead), corrections (- and +), and other kills marked "not a goal"
  - **Items**: item goals, then everything else you looted, most valuable first, with quantity, value and value each
- the active time with the ETA or time left, then kills, XP and value lines with totals, rates per hour, the last 15 minutes and the time to level; the coins part of the value is on the right
- once you spend money or earn quest gold during the hunt, one more line: `spent 3.1g  •  quest 2g  •  net 42.1g  •  28g/h`
- Reset and Stop

"Now" rates (the last 15 minutes) appear once the hunt has 15 active minutes, when they can differ from the average. The hunt's zone is where most of its kills happen, so a hunt started in town is named after where you farmed.

## Accurate rates

- **Active time only.** Pausing stops the clock. **Auto-pause** (Settings) also pauses while you are in a town or an inn and on a flight path (both on by default), while dead (off by default), and when idle for 5 minutes. Idle time is taken back off the clock. An automatic pause ends by itself: on leaving town, landing, being alive again, or for idle, your next fight or loot. Pause by hand and it stays paused. Resume by hand during an automatic pause and that reason is ignored until it clears.
- **The estimate ("est.")** is one number: your own coin share from loot plus your items at the prices below, with gold per active hour. The coins part is exact; the items part is what they sell for. Hover the value line, or open Journal → Current hunt, for the split.
- **Item value** (Settings): **Best** counts each item at the higher of its vendor price and its auction price after the 5% Auction House cut; **Auction** uses the auction price after the cut whenever there is a quote; **Vendor** uses vendor prices only.
- Item prices need the client's item details. Right after login some are not loaded; the tracker shows "pricing…" until they arrive and updates by itself, also while paused.
- **XP per hour** counts all XP. The level time assumes your rested bonus runs out at the current pace and the base rate applies after that.

## Drop-rate ETA for item goals

HuntMaster learns how often each mob drops each item, and uses it to estimate when your item goals are done.

- **Compact tracker**: an item goal shows the time left beside its count, for example `Linen Cloth   41m   34 / 100`. A "~" means the estimate is still rough (fewer than 3 drops seen).
- **Details**: `34 / 100  •  34%  •  210 kills  •  41m`.
- **Hover an item goal**: drop rate, kills left, time left at your kill rate, which mobs drop it and how often, the best mob to farm, and how many drops the estimate is based on.
- **The hunt's ETA** (beside kills/h) covers item goals too, by the finish rule: All and Loot wait for the slowest goal, Any for the fastest, Kills uses kill goals only.
- **New Hunt**: hover an item goal for where it drops. **+ mob** adds the mob that drops it most, with enough kills for the goal at that rate. The ready line notes items with no drop data yet.

Rates are per looted corpse. This hunt counts in full; earlier hunts count as up to 30 corpses, so a few lucky drops do not swing the estimate. The time uses the mobs you are actually killing, plus items of that kind from chests or nodes per active hour.

## Mob database and mob tooltips

Every saved hunt adds its kill ledger to a mob database shared by all your characters. On the first login with 3.1 each character adds its saved hunts once. The running hunt is counted on top until it is saved.

Hover a mob to see what you know about it: kills, loot value per kill, XP per kill and its top drops with their drop chance. Item goals are listed first, in green, and a target shows its count. Hold Shift for every drop, corpses looted and coins. Settings → Tooltips: Off, Compact or Full, only while hunting, and how many drops to show.

## Gathering

Herbs, mining veins, skinning and fishing count as **nodes**, with what each yields. HuntMaster tells them apart by what you loot: an herb or ore from an object is a node, and leather (or herbs or ore) from a corpse you already looted is skinning. A corpse holding only leather and no coins counts as skinning too. A fishing catch is a node. Chests and other objects stay plain loot.

- **Tracker**: after your first gather in a hunt, one more line: `18 nodes/h` and the kinds, for example `Herb 8 • Ore 4 • Skin 6`. Hover it for nodes, value per node and each node type. Details shows the same line. Settings → Gathering → Tracker line: Auto (after the first gather), Always or Off.
- **Earnings hover**: what came from mobs, from gathering and from the rest.
- **Journal → Current hunt → Gathering** (shown when there is something): every node type with how many, items each, value and value per node.
- **Node tooltips**: hover an herb, vein or pool for how often you gathered it, what it yields per node and its value per node.
- **Goals**: in New Hunt, **Gathering…** adds:
  - any herb, any ore or any leather
  - a number of herb nodes, mining nodes or nodes of any kind
  - an herb, ore or leather you have gathered before or carry

  Item goals for herbs, ore or leather get a drop-rate ETA from items per node and nodes per hour: `Copper Ore  34 / 100  •  ~37 nodes  •  45m`.
- **Auto-start** can also start on your first gather (Settings → Hunting).

## Bags, durability and alerts

- **Tracker**: nothing extra while all is well. When free bag slots are at the warning level (5), the bags will be full within 30 minutes at your recent pace, or your gear needs repair, a small marker appears beside the clock: `Bags 4` or `28%`, orange, red when critical. Hover it for free slots, when the bags will be full and the lowest durability. Details shows the same as one line.
- **Alerts**: a chat line and a sound once when free slots reach 5, once when the bags are full, once at 30% durability and once at 10%. An alert shows again only after you free 3 slots or repair 10% above its level. In combat it waits until the fight ends. Only normal bags count, not profession or reagent bags.
- Settings → Alerts: each alert on or off, the levels, chat only, chat and sound, or a message in the middle of the screen, only during hunts (on by default), and the tracker marker.

## Spending and net profit

- **Spending**: repairs, vendor purchases and flights paid during a hunt, also while it is paused in town. Guild-paid repairs cost you nothing and are not counted. Trades, mail and the Auction House are not spending.
- **Quest gold**: gold from quest rewards during a hunt, as its own amount. It is part of net, not of the estimate.
- **Net** = the estimate + quest gold − spending. It shows in the Details line above, the value hover, the Journal's **Spent** card and History hovers.
- Settings → Hunting → Profit: turn spending or quest gold off, or **Show net value** so the value line, its per-hour rate and the value goal count net.

## Big drops

A chat line and a sound when you loot an item worth at least 10g each (Settings → Alerts → Big drops sets the amount). In combat it waits until the fight ends. Hunts with a big drop get a star in History, and their hover lists the drops.

## Auto-start and auto-finish

Settings → Hunting → **Auto-start** (off by default): your first kill, your first gather, or either, outside town starts a hunt and counts. It starts a Free hunt, or your New Hunt setup when that is ready. It does not start on a flight, while dead, in dungeons (unless you allow it) or for 2 minutes after you click Stop.

**Save a hunt paused for** (off by default): a hunt that stays auto-paused, for example in town, for that many minutes is saved and stopped.

## Loot per mob

When you open a corpse, HuntMaster notes which mob each item and coin came from, also when you loot several corpses at once. Journal → Current hunt → **Mobs** lists every mob with kills, corpses looted, XP, coins, loot value, value per kill and its best drop with the drop rate. Hover a mob for all its drops. Gathered items belong to their node, not a mob. Chests and pushed items count toward the hunt's totals but no mob.

## Editing a running hunt

Click **Edit** (or /hm edit): add or remove mobs and items, type counts, change goals, mode, finish rule and timer. Number boxes apply on Enter, when you leave the box, or on **Done**, so a half-typed number never ends the hunt. After an edit the hunt is checked again; the saved hunt is tagged "edited".

## Finishing

When a goal completes the hunt, active time and kills freeze but loot and coins keep counting, so you can loot the last mobs. **Finish** saves once to history. **Continue Farming** keeps going as a Free hunt. **Hunt Again** saves and starts fresh with the same goals. If the timer runs out first, **Finish** saves the hunt as incomplete, **Extend +15m** adds 15 active minutes and **No Timer** removes the deadline.

## Journal

Open it with the book icon, a right-click on the minimap icon or /hm journal. Drag its corner to resize it.

- **Current hunt**: cards for value, coins, vendor value, auction value and XP with hourly rates. The **Items** view lists every item with quantity, counted price each, total and price source; the **Mobs** view lists every mob. Refresh prices works at the Auction House.
- **History**: every saved hunt with date, name or zone, active time, all kills, XP per hour, result, value at finish and value now. Click a hunt to open it (Items and Mobs), Rename or Delete it.
- **Records**: your personal bests.
- **Presets**: save, Load, Rename, Copy or Delete setups.
- **Settings** (also /hm settings, /hm config, or Esc → Options → AddOns → HuntMaster): pick a category on the left. Each page has a **Defaults** button for its own settings.
  - **General**: opacity, scale, row spacing, minimap button, lock, window sizes
  - **Tracker**: the three stat lines, item goals, time left on item goals, row flashes, top mobs and top loot
  - **Hunting**: auto-pause (town, flight, dead, idle), save after a long auto-pause, auto-start, ignore critters, ignored mobs one by one
  - **Gathering**: count gathering, the tracker line, skinning, fishing, node tooltips
  - **Alerts**: goal reached message, sound when a hunt ends, bag space and durability alerts, how alerts show
  - **Tooltips**: mob tooltips
  - **Prices**: item value, oldest auction quote (1, 3 or 7 days), price sources on or off
  - **Data**: mob database (rebuild from history, clear), saved hunts kept, reset all settings

## Prices

Quotes come from HuntMaster's own Auction House scans (Journal → Current hunt → Refresh prices at the Auction House), NaowhForever (marked Naowh*, may be a regional estimate) and Auctionator. The freshest quote from the last 7 days (Settings → Prices) wins: a quote 1 to 24 hours old is marked cached, and one over a day old is marked older (refresh it at the Auction House). Quotes over 7 days old or missing use the vendor price. Bound items always use the vendor price. Item value then follows Settings → Item value, after the 5% cut for auction prices.

## History and records

History keeps each hunt's items, prices, kill ledger and loot per mob as they were at Finish, beside a current estimate at today's prices. Records use the value at Finish. Per-hour records need at least 5 active minutes. Kill records count all kills.

## Key bindings and commands

Options → Keybindings → AddOns → HuntMaster: show or hide the tracker, pause or resume, open the journal and edit the hunt.

Use /hm or /huntmaster: go (Free hunt), edit, journal, history, records, presets, settings (or config), compact, gold, xp, scale [50-200], reset layout, add [goal], start, pause, resume, stop, reset, lock, hide, stats and debug.

## How detection works

Kills: PARTY_KILL gives the attacker and victim. HuntMaster counts your own and your pet's kills, and shared kills with your threat, a witnessed death and a matching English kill XP message. Loot, coins and kill XP come from English chat lines; a line hidden as a secret value is skipped.

If a kill, item or coin is missed or counted wrong, report it at https://github.com/AhmadAltomy/HuntMaster/issues with the client build and the /hm debug output.
