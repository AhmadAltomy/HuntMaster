# In-game test checklists

The Lua simulations in `tests/` run the whole addon against stubbed game APIs, but only the game can confirm what the client actually sends. After `scripts/hm.py deploy`, check the items for the area you changed, then the release's list below. Note the client build (`/dump GetBuildInfo()`) and the `/hm debug` output for any mismatch.

## Every release

- `/reload` (or restart if `hm.py install` said so) without Lua errors; enable `/console scriptErrors 1` while testing
- start a Free hunt with `/hm go`, kill a few mobs, loot them, stop it, and find it in Journal → History
- the tracker in compact and Details view, both Details tabs, and a hover on each stat line

## Pending checks by version

### 5.4.0

**Restart the client** (new file). Turn on `/console scriptErrors 1`.

- log in: no Lua error; the XP line shows the level % and a thin bar; both match the game's own XP bar, the rested part too
- **Width:** the smallest compact tracker hides the %; at the default and largest width nothing is cut or overlaps, also in Details
- **Hover the XP line:** the panel opens, stays on screen near every edge and at 50% and 200% scale, follows new XP while open and closes when you leave; dragging the tracker by that line still works
- **Rested:** note the rested XP in the panel, kill one mob while rested: it shrinks by the full XP of the kill, bonus included
- **Quest hand-in** in a running hunt: the Quests row grows by the quest's XP, and "Level in" only drops by the XP that is no longer needed. In town (paused): the row "Handed in while paused"
- **Level up:** one chat line after the fight with time, kills and XP/h; Journal → Records → Levels lists it
- **New Hunt:** XP goal, Level and XP: the fields fit beside the value goal; the goal has a row in the tracker and ends the hunt; Hunt Again after a level goal goes for the next level
- Details: XP per kill on mob rows when there is room; the mob hover shows XP per kill and per hour
- recap, History hover and /hm report name what the hunt did for the level
- Settings → Tracker: the % and the bar turn off separately; Settings pages fit the window

### 5.3.0

**Restart the client** (new file). Turn on `/console scriptErrors 1`.

- log in: no Lua error; the tracker looks as before, without a chart
- **/hm chart** in a running hunt: the chart shows under the earnings line; a new bar starts each active minute; a pause leaves no gap
- **Hover** each end and the middle: the highlighted bar matches the mouse, also at 50% and 200% scale; the hover follows the mouse and closes when you leave
- **Click** through value, XP and kills; at the level cap XP is skipped
- **Compact and Details**, at the smallest and largest width: bars, dashes and caption stay inside the frame and overlap nothing; the strip (try /hm try) is below the chart
- drag the tracker by the chart, scroll over it, resize the tracker with the chart on
- a big drop: its bar has a white top, and the others stay readable
- kill and loot in a fight and in a dungeon with the chart on: no Lua error
- /reload: the bars are still there. Settings → Tracker: the chart options fit at the smallest Journal size

### 5.2.0

**Restart the client** (new files). Turn on `/console scriptErrors 1`.

- log in: no Lua error; your hunts, spots and settings are still there
- **Plan → Loops:** the five view buttons fit, also at the smallest Journal size; the card names your zone and shows stops, lap, kills/h and value/h; XP/h too. The game does not stutter while it plans
- **Map** on the card: numbered stops and lines sit on real camps, also after zooming, and with OpenMap (or another map addon) installed
- **Start:** a Free hunt starts, the waypoint points to the nearest stop, the strip reads `Loop 3/8  name` and the distance, long names are cut off cleanly
- **One mob loop for 3 laps:** the waypoint moves on at the right moment, never in a fight; the lap time is close to the plan; no stop inside a wall or across a cliff (drop it if so)
- **At a stop:** what the game does with its own marker when you arrive; the next stop is still marked afterwards
- **Right-click the strip:** the menu opens, and every entry works. Set a waypoint of your own: the loop waits until you click the strip
- **Minimap:** the dots sit in the right direction at each zoom, also with a rotating and a square minimap, and go away when the loop ends
- **Pause, /reload and a fight** in the middle of a lap: the loop goes on where it was
- **From this hunt** after killing in 3 places; **Save loop** in the menu and in the recap; the saved loop starts again and can be deleted
- after 5 visits to cleared camps the hover says "your visits"; note the time for the level range

### 5.1.0

**Restart the client** (new files). Turn on `/console scriptErrors 1`. The 5.0.0 list below still applies.

- log in: no Lua error; your hunts, settings and spots are still there
- **Recap:** stop a hunt of 3+ minutes: it opens where New Hunt was, nothing overlaps or is cut off, the arrows show, and **Hunt again**, **Details** and **New Hunt** work. Stop during a fight: it opens after the fight
- **My spots and the map:** older hunts are listed after a few seconds; "Place estimated" in the pin's hover; the places make sense
- **Trial:** /hm try, pause once and /reload once in the middle: the strip keeps its time; after 15 active minutes the result, its color and check mark show, and one chat message comes, not in combat
- **Try** fits between Reset and Stop in Details at the smallest width; **Try 15m** fits in New Hunt's footer
- **Herbs and ore:** Find item for an ore or herb you gathered before: name, nodes, time; **Go** and **Map** point at real nodes. The same in the Coach's Item mode
- **Delete** a short test hunt: its kills leave the mob's tooltip

### 5.0.0

**Restart the client** (new files). Turn on `/console scriptErrors 1`.

- log in: no Lua error; your settings, history and spots are still there
- **New Hunt** (/hm): the Coach line sits above Targets, nothing overlaps, `<` `>` change the suggestion, hovering explains it, **Use** fills the window and sets the timer
- **Journal → Plan → Coach:** the cards fit at the Journal's smallest size; the trips look right for how far the places really are; Item mode takes a dragged item
- Best farms and My spots still fit on the header row at the smallest size
- **Pace:** after a hunt with two kinds of mobs, hover both in Best farms: "Pace" differs, and is "from your kills of it" after 20 kills
- **Better spot line:** farm a poor spot for 20 minutes with a better one saved on the same continent (30+ minutes there): the amber line appears last in the tracker, in both views; one chat message, not in combat; click sets the waypoint; right-click hides it; dragging the tracker by that line works
- **Deaths:** die to a mob: its tooltip says "You died fighting it once". No Lua error from nameplates in a busy fight or in a dungeon
- **Hardcore and Self-Found** (1.60.2 PTR, or after 2027-02-04): prices are vendor prices on a Self-Found character; a death saves the hunt as Died

### 4.3.2

- log in: no Lua error, and Settings → Data shows the same number of mobs as before the update
- with a chase running, loot one of its mobs: Journal → Goals still shows the same number of characters (not one more), and tries go up by one
- Journal → Plan, hover a dungeon you have run: "Load: your best hunt here, from <first name and surname>" after the next saved run there; older ones show the first name

### 4.3.1

`/reload` is enough. This is also the first release published by the automatic GitHub workflow.

- drag the Journal's corner to its smallest size: Settings → Hunting shows "Track dungeon runs" fully inside the window, and every other Settings page fits
- gain reputation with two factions during a hunt: Journal → Current hunt shows one line, "rep <faction> +N, +1 more"; stop and open the hunt from History: the same
- on GitHub, after pushing: Actions → Release is green, and Releases has v4.3.1 with HuntMaster-4.3.1.zip

### 4.3.0

`/reload` is enough (no new files). Turn on `/console scriptErrors 1`. Paste `/hm diag` back first.

- **Rock elementals (Badlands):** loot ones that drop only Solid Stone or Deeprock Salt: Journal → Mobs counts them as looted with those drops, and Gathering has no "Skin" or "Ore" row for them. Your older hunts with them are repaired in Journal → History
- **Skinning still counts:** loot a beast, skin it: a Skin node. Skin an empty beast corpse you never opened: also a Skin node
- kill a mob with a cast spell (Frostbolt, Shadow Bolt) and loot it at once: it is mob loot, never a node
- **Node tooltips:** hover a mining vein or herb you gathered before: its gathered and per-node lines show. `/hm diag` → "object tooltips seen" goes up and "last object" names it; note whether it says guid yes or no
- `/hm debug` on, hover a vein: note the tooltip line it prints (type, guid, name)
- **Map after combat:** in combat, click Map on a Plan row: "The map opens after combat", and it opens when the fight ends
- **Reload:** `/reload` mid-hunt: "Hunt paused after the reload". Pull a mob: it resumes without clicking
- **Discard:** Stop → Discard: nothing new in History. A 1-minute hunt with only a quest turn-in is not saved
- **Reputation:** kill mobs that give reputation (or turn in a quest): the XP hover lists the faction and its rate; the Journal line and History hover show it
- **Report:** `/hm report` locally, then `/hm report party` (or `say`): one plain line, no Lua error
- **Timeline:** after 5 active minutes, Journal → Current hunt → Timeline: blocks, Kills/XP/Value switch, hovers; the buttons do not overlap at the smallest Journal size. Open a saved hunt: Timeline there too
- AoE-loot 5+ corpses: the tracker updates, no stutter
- open a clam or lockbox during a hunt, and right-click a map pin: no errors
- a non-English client, if you have one: kill XP and critters are still read

### 4.2.0

Needs a full client restart (new files). Turn on `/console scriptErrors 1`.

- `/hm chase` with a link to a rare drop of mobs near you. Loot some of their corpses with no hunt running: tries go up in Journal → Goals and in the item's tooltip, and the mob's tooltip names the chase
- start a hunt and loot a source: the chase line appears for 10 minutes; hover it
- log in on another character and loot a source: the same chase counts, and its row shows 2 characters
- chase a common drop to test a find: after combat, a sound, a message on screen with the try, the row moves to found, and the hunt gets a ★ in History
- buy the chased item from a vendor or take it from the mail: no find
- set a savings goal: the bar matches your gold, the hours appear once you have a saved hunt of 10 minutes or more, and the earned hover shows it. Earn past it: one message
- the seven Journal tabs fit at the smallest window size, and Plan → My spots shows a sensible "Last"
- in a dungeon, note whether corpses in the loot window are readable: if not, tries there are not counted

### 4.1.0

Needs a full client restart (new file). Turn on `/console scriptErrors 1`, and note with `/hm debug` which kills show as "secret".

- start a Free hunt and enter a dungeon: the run line appears (`Run 1 • 0 bosses` and a clock). Kill trash and a boss: the boss count goes up, and the hover lists the boss with its time and the kills
- loot a boss and some trash, then compare the coins and items HuntMaster counted with your bags and money, especially for loot taken during the boss fight
- die and run back, or walk out to repair and come back: still the same run. Walk out, reset the instance and enter again: run 2
- Journal → Current hunt → Runs lists both runs; the line at the bottom shows value per run, time between runs and the hunt's value per hour
- stop the hunt: History reads "<dungeon> ×2". Plan → My spots and Best farms list the dungeon; select it, Load fills New Hunt, Go is greyed out, Map opens the dungeon map
- Plan → Find item for a dungeon drop: one row for the dungeon with drops per run. Add it as an item goal and hover it: per run, runs left, time left
- enter a battleground during a hunt: no run line and no errors
- record what was secret (boss loot lines, trash GUIDs, boss names) here for the next release

### 4.0.1

/reload is enough.

- Plan → Find item "Wool Cloth" → select a mob → **Map**: the world map opens on its zone with amber dots and no Lua error; hover a dot, click it for a waypoint
- the list has no Stormwind or Ironforge guards and no Target Dummy (for a Horde character: no Orgrimmar or Undercity guards)
- open the world map normally while a hunt with targets runs: no error, green dots on the targets' zone

### 4.0.0

Needs a full client restart (new files and TOC). Turn on `/console scriptErrors 1`.

- Settings → Planner says LibForeverData is in use, with its version
- Journal → Plan → Find item: type "Felcloth", then Find. Felwood mobs are listed with **db** tags, levels, zones and times. **Go** shows the waypoint arrow, and **Map** opens Felwood with amber spawn dots
- Best farms lists mobs near your level, and Solo leaves out elites. No hitch or freeze while the database index builds (the status line shows its progress)
- hover a mob you have never killed: database drops and "not killed yet"
- start a hunt with an item goal on a mob you have never looted: the ETA appears after the first kill and the hover says "Based on: database …"
- finish a hunt of 5 minutes or more: Plan → My spots lists it, and a coin pin appears on that zone's map. Hover it, left-click it in setup (loads into New Hunt), right-click it (waypoint)
- while a hunt with targets runs, green spawn dots show on the zone map; with the world map open, adding a target redraws them
- the pins keep their size when you zoom the world map, and do not show on continent maps
- in a dungeon: no positions recorded, no pins, no Lua errors
- New Hunt with an item goal and no target that drops it: the suggestion line, **+ mob**, **Go** and **Plan…**
- `/hm plan` with a shift-clicked item link, `/hm spots`, and the Plan key binding
- with Settings → Alerts → Spot dried up on: after 20 minutes, kill much slower for 15 minutes; one message, after combat
- with the Polestar addons disabled: Plan shows the install hint and works from your own data; mob tooltips are unchanged

### 3.4.0

Needs a full client restart (new file).

- during a hunt, repair at a vendor, buy something and take a flight: the Details spent line appears, and the value hover lists repairs, vendor purchases and flights with the right amounts
- repair while the hunt is paused in town: it still counts
- a guild-paid repair, a trade and sending mail: nothing is counted
- turn in a quest with a gold reward: Quest gold shows, and "incl. coins" does not change
- Journal → Current hunt: the sixth card, Spent, fits at the smallest window width
- loot an item worth over the Big drops amount (lower the slider to test), once out of combat and once in combat: one alert each, the second after the fight; a star on the hunt in History
- gray items are missing from the compact top loot but listed in Details → Items; the junk total is in the value hover
- New Hunt: set a value goal of a few gold, start, and watch the goal row, its ETA, the goal-reached message and Complete
- Settings → Hunting → Show net value: the value line reads "net"

### 3.3.2

- the AddOns list shows HuntMaster 3.3.2 with the new notes; nothing else changed

### 3.3.1

- Details → Mobs and Items tabs: counts, switching, the default tab for an item-only hunt

### 3.3.0


- an herb and a vein: one node each, with the right items
- skinning a mob you looted: Skin in the line, and the leather is not listed as that mob's drop
- a chest: plain loot, not a node
- fishing, if you fish
- hovering an herb or vein after gathering it

### 3.2.0

- fill your bags during a hunt: the marker, the forecast and one alert at 5 free slots
- an alert while fighting shows when the fight ends
- low durability, then repair
- auto-start on a kill outside town, and that it does not start in town

### 3.1.0

- a hunt with an item goal: the time left on its row and its hover, compared with how fast it actually drops
- hovering mobs you have farmed before, in the open world and in a dungeon
- Esc → Options → AddOns → HuntMaster
- a second character: the mob tooltips should already know your first character's mobs

### 3.0.0

- a Free hunt in an area with several mob types
- names filling in
- area loot of several corpses, compared with the per-mob coins and items
- hearthing to town and flying (auto-pause and resume)
- /reload while paused, then compare the tracker's value with the Journal
- XP per hour and the level time with rested XP, against the XP bar
