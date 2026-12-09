# In-game test checklists

The Lua simulations in `tests/` run the whole addon against stubbed game APIs, but only the game can confirm what the client actually sends. After `scripts/hm.py deploy`, check the items for the area you changed, then the release's list below. Note the client build (`/dump GetBuildInfo()`) and the `/hm debug` output for any mismatch.

## Every release

- `/reload` (or restart if `hm.py install` said so) without Lua errors; enable `/console scriptErrors 1` while testing
- start a Free hunt with `/hm go`, kill a few mobs, loot them, stop it, and find it in Journal → History
- the tracker in compact and Details view, both Details tabs, and a hover on each stat line

## Pending checks by version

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
