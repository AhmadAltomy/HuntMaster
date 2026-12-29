# HuntMaster 5.4.0

For WoW Forever 1.60.1 (16001). Extract HuntMaster into _forever_/Interface/AddOns so HuntMaster.toc sits directly inside HuntMaster. Restart the client after installing or updating (a /reload is not enough when a release adds files). What changed in each version is in CHANGELOG.md on the project page: https://github.com/AhmadAltomy/HuntMaster. Saved hunts, presets and settings from 1.1.0 onward load unchanged; Unlimited hunts and presets become Free. Optional: LibForeverData (installed with Polestar) for the drops and spawns of mobs you have not killed.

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
  - **XP/h** and how full your level is, with the time to your next level on the right (hidden at the level cap). A thin bar under it shows your level, with rested XP ahead in a lighter shade. On a narrow tracker the % hides
  - **"23s est."**: everything earned so far (coins plus items at what they sell for), with the **value per hour** on the right

A fourth line appears only while another spot of yours pays clearly more (see Spots and the world map).

Hover a line for what is behind it:
- **Kills**: total, the last 15 minutes, goal and ETA, most killed mob, active time
- **XP**: a panel with your level as a big bar (before this hunt, this hunt, rested ahead), the XP to go, time and kills to the next level, speed, XP from kills, quests and other, your best XP mobs, and reputation. See [XP](#xp)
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

## Minute chart

A chart under the tracker's earnings line, with one bar for each active minute. It is off at first: turn it on in Settings → Tracker or with /hm chart.

- **Bars:** the last 15, 30 or 60 minutes (Settings → Tracker). The last bar is the current minute and is dimmer. A thin gray line is a minute with nothing gained. Pauses are not counted.
- **Dashed line:** your average per minute over the whole hunt.
- **White top:** the bar is taller than shown, usually a lucky drop. It is cut so the other bars stay readable.
- **Click** for value, XP or kills. **Hover** a bar for that minute's value, coins, kills, XP and best items.

Value counts coins plus items at today's prices, before spending. In dungeons the game hides some kills, so the kills bars can show too few there. The last 60 minutes survive a /reload; a saved hunt keeps its 5-minute Timeline in the Journal.

## XP

- **Time to the next level** uses your last 15 active minutes, or the whole hunt before that. Quest XP is left out, because one hand-in says nothing about the next hour. Rested XP is counted until it runs out, then your normal rate.
- **Kills to level** comes from your last 20 kills, rested XP included.
- **Quests** finished while the hunt is paused, in town for example, have their own row and do not change XP/h.
- **Best XP mobs**: XP per kill (without rested) and per hour at your own pace for that mob. Details shows XP per kill on each mob when there is room.
- **Outleveled**: a mob that gives at least 20% less XP than at your level before is marked in the panel and in its hover. It needs 5 solo kills at each level.
- **XP goal** (New Hunt): reach a level, such as 25, or gain an amount of XP. It works like the value goal. A level goal shows a time only for the next level: the game does not tell how much XP later levels need. Hunt Again after reaching a level goes for the next one.
- **Level-up message**: how long you hunted for the level, your kills and XP per hour (Settings → Alerts). Journal → **Records** → **Levels** keeps them all; discarded hunts do not count.
- The recap, the History hover and /hm report say what a hunt did for your level.

Settings → Tracker turns the % and the bar off.

## Accurate rates

- **Active time only.** Pausing stops the clock. **Auto-pause** (Settings) also pauses while you are in a town or an inn and on a flight path (both on by default), while dead (off by default), and when idle for 5 minutes. Idle time is taken back off the clock. An automatic pause ends by itself: on leaving town, landing, being alive again, or for idle, your next fight or loot. Pause by hand and it stays paused. Resume by hand during an automatic pause and that reason is ignored until it clears.
- **The estimate ("est.")** is one number: your own coin share from loot plus your items at the prices below, with gold per active hour. The coins part is exact; the items part is what they sell for. Hover the value line, or open Journal → Current hunt, for the split.
- **Item value** (Settings): **Best** counts each item at the higher of its vendor price and its auction price after the 5% Auction House cut; **Auction** uses the auction price after the cut whenever there is a quote; **Vendor** uses vendor prices only.
- Item prices need the client's item details. Right after login some are not loaded; the tracker shows "pricing…" until they arrive and updates by itself, also while paused.
- **XP per hour** counts all XP. For the level time see [XP](#xp).

## Drop-rate ETA for item goals

HuntMaster learns how often each mob drops each item, and uses it to estimate when your item goals are done.

- **Compact tracker**: an item goal shows the time left beside its count, for example `Linen Cloth   41m   34 / 100`. A "~" means the estimate is still rough (fewer than 3 drops seen).
- **Details**: `34 / 100  •  34%  •  210 kills  •  41m`.
- **Hover an item goal**: drop rate, kills left, time left at your kill rate, which mobs drop it and how often, the best mob to farm, and how many drops the estimate is based on.
- **The hunt's ETA** (beside kills/h) covers item goals too, by the finish rule: All and Loot wait for the slowest goal, Any for the fastest, Kills uses kill goals only.
- **New Hunt**: hover an item goal for where it drops. **+ mob** adds the mob that drops it most, with enough kills for the goal at that rate. The ready line notes items with no drop data yet.

Rates are per looted corpse. This hunt counts in full; earlier hunts count as up to 30 corpses, so a few lucky drops do not swing the estimate. The time uses the mobs you are actually killing, plus items of that kind from chests or nodes per active hour.

With **LibForeverData** installed (it comes with Polestar), its drop chance gives an estimate from your first kill, before you have seen a drop. It counts as up to 10 corpses and fades out as your own looted corpses reach 30, so your own data takes over. The hover then says "Based on: database 5%: no drops seen yet", and mobs from the database are marked **db**. The best mob to farm is one in the open world; dungeon mobs are suggested only when nothing else drops the item.

## Mob database and mob tooltips

Every saved hunt adds its kill ledger to a mob database shared by all your characters. On the first login with 3.1 each character adds its saved hunts once. The running hunt is counted on top until it is saved.

Hover a mob to see what you know about it: kills, loot value per kill, XP per kill and its top drops with their drop chance. Item goals are listed first, in green, and a target shows its count. Hold Shift for every drop, corpses looted and coins. Settings → Tooltips: Off, Compact or Full, only while hunting, and how many drops to show.

A mob you have never killed shows its drops from LibForeverData, when it is installed: `~1.2g/kill • not killed yet` and its most valuable drops marked **db**. Settings → Tooltips → Mobs you have not killed.

## Hunt recap

When a hunt is saved, the **recap** opens in New Hunt's place: the value, kills and XP with their rates, the best drop, where the value came from, goals reached, the laps of a farm loop (with **Save loop**), and the result of a spot trial.

- **Your usual:** each rate is compared with the middle of your other hunts in the same dungeon or at the same spot, else in the same zone, else your last 20. The **Usual** line says which. Only hunts of 10 active minutes or more count, and it needs two of them.
- **Hunt again** starts the same setup, **Details** opens the hunt in the Journal, **New Hunt** opens the setup window.
- It waits until the fight ends. Discarded, reset and unsaved hunts have no recap. Settings → Hunting → **Recap after a hunt** turns it off, and New Hunt opens instead.

## Coach: what to hunt now

Journal → **Plan** → **Coach** (or /hm coach) answers "I have an hour, what should I do?". Set the time you have (30m, 1h, 2h or Open) and what you want (Gold, XP or an Item), and it shows the best three hunts from your spots, mobs near your level and your dungeons.

- Each card shows what you would have after that time with the trip there counted, how far it is, and where the number comes from: your hunts, your kills, or the database. Your own numbers count for more.
- **Use** fills New Hunt with the targets and your time as the timer; nothing starts until you click Start Hunt. **Go** sets the waypoint, **Map** opens a dungeon's map.
- The trip assumes running speed, or a 60% mount from level 40. For another continent no time is guessed: the card says so, and 10 minutes are assumed.
- **New Hunt** shows the best suggestion in a line above the goals, with `<` and `>` for the next ones. Click the line to change your time and what you want. Settings → Planner turns the line off.

**Hardcore and Self-Found.** On a Self-Found character everything counts at its vendor price. On Hardcore the Coach leaves out places where a character of yours died, and suggests a dungeon once a day below level 60. If you die there, the hunt is saved at once, marked Died.

**Where you died fighting.** When you die, HuntMaster remembers the mobs you were fighting, on every character. Their tooltip and the Coach then say "you died fighting it". Settings → Tooltips turns this off.

## Plan: where to farm

Journal → **Plan** (or /hm plan, or a key binding) answers "where do I get this?" and "what should I farm?" from your own hunts at your own prices and pace. With LibForeverData installed it also knows mobs you have never killed. Each number says where it came from: nothing for your own kills, **~** for your kills blended with the database, **db** for the database alone.

- **Find item**: drag an item onto the box, shift-click one, or type part of its name or its ID, then **Find**. Set the amount you want. Every mob that drops it is listed with its level, zone and distance, drop chance, the kills and time your amount takes at your pace for that mob, and its loot value per hour. The fastest comes first; rares and dungeon mobs come last. Herbs, ore and leather list the nodes you have gathered before, with nodes for your amount and the time at your own nodes per hour (from 5 nodes); **Go** and **Map** use the nodes' spawns from LibForeverData. **Hunt** adds only the item goal there. `/hm plan Felcloth` opens it on an item.
- **Best farms**: mobs from 3 levels below you to 2 above (or All levels), ranked by loot value per kill times your kills per hour of that mob. **Solo** leaves out elites and rares. **XP/h** sorts by XP, known only for mobs you have killed.
- **My spots**: where your saved hunts happened, best value per hour first (see below).
- Select a row, then:
  - **Hunt** adds the mob as a target, with enough kills for your amount, and the item as a goal, in New Hunt (or the running hunt). In My spots it is **Load**: the spot's best hunt.
  - **Go** sets the game's waypoint arrow to the closest dense group of its spawns, on your map first.
  - **Map** opens the world map there with its spawns marked in amber.
- **Your pace** is measured for each mob: every kill is timed from the one before, travel and looting included, per character. A mob with 20 timed kills uses its own pace. Before that it uses mobs like it (elite or not, below, around or above your level), then your usual pace: the median of your last 20 hunts of 10 minutes or more, or 120 kills/h until you have one. An elite you never fought is assumed to take three times as long. Hover a row to see which one was used.
- **New Hunt** suggests the best mob for the last item goal that no target drops: `Felcloth: Jadefire Rogue (Felwood 50-51) 1 per 20 kills • ~1h 40m`, with **+ mob**, **Go** and **Plan…**.

- **Loop** (Find item and Best farms) plans a farm loop for the selected mob and starts it. **Loops** has the best one of your zone and the ones you saved (see below).

LibForeverData is optional: HuntMaster reads it in memory and never copies or saves its data. Without it, the Plan tab works from your own hunts. The first time you open Plan, it reads the database over a second or two (the status line shows the progress). Settings → Planner turns it off.

## Farm loops

A good farmer walks a circle that takes about as long as the mobs need to come back: a shorter one ends in waiting, a longer one in walking for nothing. A **loop** is that circle, planned for you.

**Start one**

- Journal → **Plan** → **Loops**: the best loop of the zone you are in, by value or XP per hour, from mobs near your level (no elites or rares, nothing you always ignore, and on Hardcore nothing that killed you). **Map** shows it first, **Start** walks it.
- **Loop** in Find item and Best farms: a loop for that one mob.
- **From this hunt** (in Loops while a hunt runs): a loop through the places where you killed, from 3 places on. It needs no database.
- **/hm loop**: the best loop of this zone, or the end of the running one.

A loop runs inside your hunt, or starts a Free hunt. It begins at the stop nearest to you.

**Walk it**

- The tracker's last line shows the stop and the distance, `Loop 3/8  Dunemaul Enforcer   120 yd`, then how many are left there. The game's waypoint points to it.
- The next stop is set once its usual number is dead, or after 8 seconds without a fight, kill or loot. Never in combat. Going to another stop yourself continues from there.
- **Click** the line to skip a stop. **Right-click** for Reverse, Drop this stop, Show on map, Save loop and End loop. Also /hm loop skip, reverse and save.
- **Hover** it for this lap, the planned lap, your best lap, kills and value per hour in this loop, the next stops, and how long mobs take to come back.
- The world map shows numbered stops, the next one in amber: click one to go there next, right-click to drop it. The minimap shows the next three.
- A waypoint you set yourself is respected: click the line to go on with the loop. Pauses stop the lap clock, and a loop survives /reload.

**It learns**

- **Respawn:** nobody publishes how long mobs take on Forever, so 5 minutes are assumed at first. Each time you come back to a camp you cleared, HuntMaster notes how many were back. From 5 visits on it uses your number, for that mob in that zone, on all characters. The hover says which one it is.
- **Better plans:** after a lap the loop is planned again with your own fight and walking times. If that pays at least 10% more, the line turns amber and offers it, for example `Loop: +2 stops, about +15%`. Click to take it, right-click to keep yours.

**Save it** from the right-click menu or the recap. Saved loops list your laps, best lap, kills and value per hour at today's prices, for all your characters. With 10 minutes or more in one, the Coach suggests it.

**Good to know:** the database knows where mobs spawn, not where walls, cliffs and caves are. Distances are straight lines with 30% added until your laps show better; **Drop this stop** takes out a bad one for good. Numbers marked ~ are estimates until you have walked the loop. Loops stay in one zone, work outside dungeons only, and planned ones need LibForeverData.

## Dungeon farming

A hunt keeps counting inside dungeons and raids. Each visit to a copy of an instance is a **run** inside the hunt, so one hunt can span many runs and resets, the way people farm a dungeon. Its value per hour includes walking out and resetting. Battlegrounds and arenas are not runs.

- **Runs:** a new run starts when you enter a fresh copy: after a reset ("has been reset"), in a new copy (told by its creatures), or after 30 minutes outside. Dying and running back, or a trip out to repair, stays in the same run.
- **Tracker:** inside, one more line: `Run 3 • 2 bosses` and the run's time. Hover it for the run's value, kills and bosses, and the hunt's average per run, time between runs and value per hour with resets. Settings → Tracker → Run line.
- **Bosses** come from the game's encounter events. **Kills** count everyone in your group, also kills the game hides from addons (its creatures' identities are secret in some places); those show as "the game hid" and do not count for a mob. Loot, coins and XP are yours.
- **Loot the game hides:** during boss fights the game can keep loot lines secret. HuntMaster then counts coins from your money change and items from the loot window slots you empty. This also works outside dungeons.
- **Journal → Current hunt → Runs** (and the same view for a saved hunt): each run with time inside, bosses, kills, value and value per hour inside, and a line for the whole hunt. History names the hunt after its dungeon, for example `Stratholme ×5`.
- **Item goals for dungeon drops:** when only dungeon mobs drop the item, or you are in a run, the estimate is in runs: `~1 per 3.2 runs • 6 runs • 2h 40m`, at your average run time with resets (30 minutes until you have one). It blends your own runs with LibForeverData's chances times how many of each mob spawn there, and your runs take over after 10.
- **Plan** lists your dungeons: Find item has one row per dungeon with drops per run and runs for your amount, Best farms ranks your dungeons by value per hour with resets, and My spots lists them with runs, value per run and value per hour. **Load** loads your best hunt there; **Go** is off, as dungeon entrances are not known; **Map** opens the dungeon's map.
- Settings → Hunting → **Track dungeon runs** turns it off. Saved hunts from before 4.1 have no runs.

## Chase a rare drop

A **chase** counts every try at one rare item across hunts and characters, and tells you how lucky you are.

- **Start one:** Journal → **Goals**, then shift-click or drag the item into the box and click **Chase**. Or type `/hm chase` with the item's link or ID, or open the item in Plan → Find item and click **Chase**.
- **A try** is a corpse you loot of a mob that drops the item, or a herb, vein, skinned corpse or catch that has yielded it. Tries count with or without a hunt, on every character. Corpses you don't loot are not tries.
- **Sources** come from your own loot and, with LibForeverData, from the database. A chase on an item nothing is known to drop counts once you have looted it from somewhere.
- **Luck:** each try adds its source's drop chance. **By now** is how likely you were to have the item after your tries. **To 50%** is how many more tries at the best source make it even odds, and about how long that takes at your usual kills per hour.
- **The drop:** a sound, a message on screen, and the try it took: "Chase over: Hand of Edward on try 213 (you had a 71% chance by now)". The hunt gets a ★ in History. A purchase, mail or trade never counts.
- **Tracker:** during a hunt, for 10 minutes after a try: `Chase: Hand of Edward • 213 tries • 71%`. Hover it for the best source, the tries for 50% and 90%, and tries by character. Settings → Tracker → Chase line.
- **Tooltips:** an item you chase shows its tries in its tooltip, and the mobs that drop it name the chase (Settings → Tooltips).
- **Goals tab:** every chase with tries, chance by now, best source, chance per try, tries to 50% and how many characters tried. Found ones stay, dimmed, with the try and how lucky it was. **Again** chases one more copy; **Remove** asks twice.
- When the game hides a loot line or a corpse's identity (in some dungeons), the loot window fills in for the line, but a hidden corpse is not a try.

## Savings goal

Journal → **Goals** → **Savings goal**: name it, type the gold and click **Set**, for example "Epic mount" and 1000.

- **Progress** is the gold on this character.
- **Hours to go** come from your net per hour over your last 10 saved hunts of 10 minutes or more: the estimate plus quest gold, minus spending.
- The earned line's hover in the tracker shows `Epic mount: 640g / 1000g • ~6h of hunting`.
- **Alert:** a message once when you reach it, and again only after your gold falls below 95% of it (Settings → Alerts).

## Spots and the world map

Each kill and gather notes where you stood (not in dungeons). When a hunt is saved, its densest patch becomes a **spot**; hunts within a few yards of each other on the same map share one. A spot keeps hunts, time, value, XP and kills, its main mob and the hunt with the best value per hour as a preset. Spots are shared by all your characters, and their value follows today's prices.

Hunts without a position (saved before 4.0) are placed where their main mob lives, when LibForeverData is installed, that mob made at least 40% of the kills and it spawns in the hunt's zone. Their hover says the place is estimated, until you save another hunt there. Deleting a hunt in the Journal also takes it out of your spots, mobs, nodes and dungeons.

The world map shows (Settings → Planner, each on or off):

- **Your spots**: a coin, bigger for more value per hour. Hover it for its rates, hunts and last visit. Click it to load its best hunt into New Hunt; right-click for a waypoint.
- **Target spawns while hunting**: green dots where your targets spawn, and the best mob for each item goal.
- **Planner preview**: amber dots for the mob picked with **Map** in the Plan tab.
- **Loop**: the stops and the way of your farm loop.

Pins show on zone maps, at most 300 at a time.

**A better spot.** After 20 active minutes, HuntMaster compares your last 15 minutes with your other spots on this continent, the trip included. While one pays at least 25% more, the tracker's last line names it on an amber strip: `→ Jadefire Satyr   31g/h • 6m`. Hover it for the comparison, click it for a waypoint, right-click to hide it for this hunt. One chat message says so too, after combat, and again only after the spot stopped being better. Only spots with 30 minutes of your own hunting count, and there is no hint while a kill goal or an item goal is open, or in a dungeon. It compares XP when the Coach is set to XP. Settings → Tracker and Settings → Alerts turn the line and the message off.

**Try a spot.** Not sure about a place? **Try** in Details, **Try 15m** in New Hunt (starts a Free hunt) or /hm try measures it for 15 active minutes. The tracker's last line counts down, then says:

- **Stay:** it beats your best other spot on this continent, the trip there included, or nothing pays at least 10% more.
- **→ a spot's name:** that spot pays at least 10% more, even with the trip. Click for a waypoint.
- **First spot here:** there is nothing to compare with yet.

The hover lists both rates and the trip, and warns when one drop made most of the value. Pauses do not count, and a trial survives /reload. Right-click ends it or hides the result; the hunt goes on. It compares XP when the Coach is set to XP, and does not work in dungeons. Settings → Alerts → **Trial result message** turns the chat line off.

## Gathering

Herbs, mining veins, skinning and fishing count as **nodes**, with what each yields. HuntMaster tells them apart by what you loot: an herb or ore from an object is a node, and leather (or herbs or ore) from a corpse you already looted is skinning. A corpse you open as a skinning cast ends, holding only leather and no coins, counts as skinning too. A mob that drops only stone, ore or salt on its first loot (a rock elemental) is that mob's loot, not a node. A fishing catch is a node. Chests and other objects stay plain loot.

- **Tracker**: after your first gather in a hunt, one more line: `18 nodes/h` and the kinds, for example `Herb 8 • Ore 4 • Skin 6`. Hover it for nodes, value per node and each node type. Details shows the same line. Settings → Gathering → Tracker line: Auto (after the first gather), Always or Off.
- **Earnings hover**: what came from mobs, from gathering and from the rest.
- **Journal → Current hunt → Gathering** (shown when there is something): every node type with how many, items each, value and value per node.
- **Node tooltips**: hover an herb, vein or pool for how often you gathered it, what it yields per node and its value per node. Node names are learned from the nodes you gather.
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

**Resume after a reload** (on by default): a hunt running at /reload or logout waits paused ("Paused after a reload") and resumes with your first fight or loot. Off: it waits for Resume.

## Loot per mob

When you open a corpse, HuntMaster notes which mob each item and coin came from, also when you loot several corpses at once. Journal → Current hunt → **Mobs** lists every mob with kills, corpses looted, XP, coins, loot value, value per kill and its best drop with the drop rate. Hover a mob for all its drops. Gathered items belong to their node, not a mob. Chests and pushed items count toward the hunt's totals but no mob.

## Editing a running hunt

Click **Edit** (or /hm edit): add or remove mobs and items, type counts, change goals, mode, finish rule and timer. Number boxes apply on Enter, when you leave the box, or on **Done**, so a half-typed number never ends the hunt. After an edit the hunt is checked again; the saved hunt is tagged "edited".

## Finishing

**Stop** asks to save the hunt to History; **Discard** ends it without saving. A hunt under 2 minutes with no kills, loot or coins, only quest XP for example, is not saved (Settings → Data → Skip short empty hunts).

When a goal completes the hunt, active time and kills freeze but loot and coins keep counting, so you can loot the last mobs. **Finish** saves once to history. **Continue Farming** keeps going as a Free hunt. **Hunt Again** saves and starts fresh with the same goals. If the timer runs out first, **Finish** saves the hunt as incomplete, **Extend +15m** adds 15 active minutes and **No Timer** removes the deadline.

## Journal

Open it with the book icon, a right-click on the minimap icon or /hm journal. Drag its corner to resize it.

- **Current hunt**: cards for value, coins, vendor value, auction value and XP with hourly rates. The **Items** view lists every item with quantity, counted price each, total and price source; the **Mobs** view lists every mob; **Gathering** and **Runs** show when the hunt has them. **Timeline** (from 5 active minutes) lists the hunt in 5-minute blocks of active time with kills, XP and value, and a bar for the one you pick: hover a block for its coins and top items. Saved hunts have it too. The line under the title shows reputation gained. Refresh prices works at the Auction House.
- **Plan**: Coach, Find item, Best farms, My spots and Loops (see above).
- **Goals**: the savings goal and your chases (see above). Also /hm goals.
- **History**: every saved hunt with date, name or zone, active time, all kills, XP per hour, result, value at finish and value now. Click a hunt to open it (Items and Mobs), Rename or Delete it (its numbers leave your mob, spot, node and dungeon data too).
- **Records**: your personal bests, and **Levels**: the time, kills and XP per hour each level took.
- **Presets**: save, Load, Rename, Copy or Delete setups.
- **Settings** (also /hm settings, /hm config, or Esc → Options → AddOns → HuntMaster): pick a category on the left. Each page has a **Defaults** button for its own settings.
  - **General**: opacity, scale, row spacing, minimap button, lock, window sizes
  - **Tracker**: the three stat lines, item goals, time left on item goals, row flashes, top mobs and top loot, the run line, the chase line, the better spot line, the minute chart
  - **Hunting**: auto-pause (town, flight, dead, idle), save after a long auto-pause, recap after a hunt, resume after a reload, auto-start, dungeon runs, ignore critters, ignored mobs one by one, chase tries
  - **Gathering**: count gathering, the tracker line, skinning, fishing, node tooltips
  - **Planner**: use LibForeverData, the Coach line in New Hunt, the world map pins (your spots, target spawns, Planner preview), and farm loops (world map, minimap, better plans)
  - **Alerts**: goal reached message, sound when a hunt ends, bag space and durability alerts, chase drops, savings goal reached, better spot message, trial result message, how alerts show
  - **Tooltips**: mob tooltips, chases in item and mob tooltips, where you died fighting, and database drops for mobs you have not killed
  - **Prices**: item value, oldest auction quote (1, 3 or 7 days), price sources on or off
  - **Data**: mob database (rebuild from history, clear), saved hunts kept, skip short empty hunts, reset all settings

## Prices

Quotes come from HuntMaster's own Auction House scans (Journal → Current hunt → Refresh prices at the Auction House), NaowhForever (marked Naowh*, may be a regional estimate) and Auctionator. The freshest quote from the last 7 days (Settings → Prices) wins: a quote 1 to 24 hours old is marked cached, and one over a day old is marked older (refresh it at the Auction House). Quotes over 7 days old or missing use the vendor price. Bound items always use the vendor price. Item value then follows Settings → Item value, after the 5% cut for auction prices.

## History and records

History keeps each hunt's items, prices, kill ledger and loot per mob as they were at Finish, beside a current estimate at today's prices. Records use the value at Finish. Per-hour records need at least 5 active minutes. Kill records count all kills.

## Key bindings and commands

Options → Keybindings → AddOns → HuntMaster: show or hide the tracker, pause or resume, open the journal, edit the hunt and open the Planner.

Use /hm or /huntmaster: go (Free hunt), try (15-minute spot trial), loop [skip, reverse or save], loops, coach, plan [item name, link or ID], spots, chase [item link or ID], goals, edit, journal, history, records, presets, settings (or config), compact, gold, xp, chart (minute chart on or off), scale [50-200], reset layout, add [goal], start, pause, resume, stop, reset, lock, hide, stats, report, diag and debug.

**/hm report** prints a one-line summary of the hunt (or of your last saved hunt): time, kills, XP and value with their rates, reputation and zone. Add party, raid, guild, instance, say or whisper and a name to send it there. **/hm diag** prints what your client supports, for bug reports.

## How detection works

Kills: PARTY_KILL gives the attacker and victim. HuntMaster counts your own and your pet's kills, and shared kills with your threat, a witnessed death and a matching English kill XP message. Loot, coins, kill XP and reputation come from chat lines read through the client's own strings, so other languages work; a line hidden as a secret value is skipped.

If a kill, item or coin is missed or counted wrong, report it at https://github.com/AhmadAltomy/HuntMaster/issues with the client build and the /hm diag and /hm debug output.
