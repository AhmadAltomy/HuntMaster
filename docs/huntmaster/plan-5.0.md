# HuntMaster 5.0 "Coach": research and plan

Research date: 2026-12-18. Baseline: HuntMaster 4.3.2 on WoW Forever 1.60.1.

**Status:** built as 5.0.0. The owner chose Coach design **C** (both) and stay or move as **3 and 2** (a tracker line, plus the hover and one message). Section 7 is still ahead. The in-game checks are in [testing-in-game.md](../testing-in-game.md).

## 1. Why a coach

3.x measured a hunt and 4.x showed where to farm. 5.0 answers "what should I do now?" from the player's own numbers.

- **Tracking is now common.** Yield (107K downloads) has drop rates, goals, mob tooltips, a 5-minute graph, hunt comparison and CSV export. ForeverGold (190K) and Purser cover the gold ledger.
- **Planning data is where rivals are weak.** Players testing GoldScout complained about wrong zones, wrong levels and missing drops. HuntMaster plans from the player's own kills first.
- **Hardcore launches 2027-02-04** (15:00 PST), with a Self-Found mode: no Auction House, no mail or trade with players. Below level 60, dungeons have a lockout of at least 24 hours. It is on the 1.60.2 PTR now.

Performance does not need work. In the simulation (200 saved hunts, 600 mobs, no game drawing): a kill with its redraw 0.2 ms, the one-second tick 0.03 ms, login 68 ms, Best farms 5 ms.

## 2. Foundation: your real pace

Today `H.usualPace` is one median of kills per hour, used for every mob: an elite and a critter-sized mob get the same time. The Coach would be confidently wrong on top of that, so this comes first.

- Time each kill: the active seconds since the previous kill go to the mob killed, capped so breaks do not count.
- Keep the pace per character, not per account: a mage and a warrior differ.
- Weigh recent hunts more: your pace at level 40 says little at 60.
- Estimate in this order, and show which one was used: this mob → mobs of the same rank and level difference → your usual pace.
- Hunts saved before 5.0 split their time by kill share.
- Find item, Best farms and the item ETA use it too.

## 3. Coach: "I have an hour"

**Input:** time (30 min, 1 h, 2 h, open) and what you want (gold, XP, or an item).
**Output:** the best three hunts from your spots, mobs near your level and your dungeons, each with what you would earn in that time, travel included, and why.

- Rank by rate × (time − travel). Distance is known only on your own continent; elsewhere the card says "other continent" instead of guessing a time.
- Your own data beats the database. Every card says where its number comes from, as Plan does now.
- **Start** fills New Hunt with the targets and the timer; **Go** sets the waypoint.

### Design options

**A. A page in the Journal:** Plan → Coach, first in the list. Most room, one click further away.

```
 Coach   Find item   Best farms   My spots
 Time  [30m] [1h] [2h] [Open]     I want  [Gold] [XP] [Item]

 1  Felwood: Jadefire Satyr        ~28g in 1h    Start  Go
    your 4 hunts  •  31g/h  •  6 min away
 2  Stratholme ×2                  ~24g in 1h    Start
    your 5 runs  •  12g per run
 3  Winterspring: Owlbeast         ~19g in 1h    Start  Go
    database  •  other continent
```

**B. In New Hunt:** one suggestion line above the goals, with arrows for the next two. Always in view when starting; little room for reasons.

```
 New Hunt
 Coach: Felwood, Jadefire Satyr  ~28g in 1h    ‹ 1/3 ›  [Use]
```

**C. Both (recommended):** the line in New Hunt, the full page in Plan. Same shape as the 4.0 planner.

## 4. Stay or move

Compares your last 15 minutes with your other spots on this continent, with the trip counted.

- Only spots with your own data and at least 30 minutes there.
- Only when the other spot is at least 25% better after the trip.
- Follows the alert rules: never in combat, once per crossing, with a setting.

**Display options:**
1. **Value hover only.** The calmest; easy to miss.
2. **Hover, plus one message (recommended).** The message can be turned off.
3. **A line in the tracker** while a better spot exists. The most visible; works against the calm tracker.

This replaces the "spot dried up" alert; its setting carries over.

## 5. Hardcore and Self-Found

- **Detection:** `C_GameRules.IsHardcoreActive` and `C_PlayerInfo.IsSelfFoundActive`, both in Blizzard's Forever API docs. Guard both.
- **Self-Found:** value is the vendor price, and Auction House prices and tags are hidden. Spots store only a total made with auction prices, so for Self-Found their value is computed again from their mobs.
- **Lockouts:** below level 60 the Coach suggests a dungeon once a day, not five runs in a row.
- **Danger:** record where you died and which mobs you were fighting, on every character, and show it in the mob tooltip and on Coach cards. Who struck the last blow is not known, so the text says "died fighting", not "killed by".
- **Not possible:** near-death warnings. `UnitHealth` is always secret to addons.
- **Death on Hardcore:** the hunt is saved at once as the character's last hunt.

## 6. Order of work

1. Pace per kill, its estimates and the migration (new saved fields).
2. Coach ranking, with tests and no UI.
3. Coach UI in the chosen design.
4. Stay or move.
5. Self-Found value, then danger and lockouts.
6. Player guide, settings, in-game checklist, release.

Steps 1 to 4 do not depend on Hardcore. If 1.60.2 changes the Interface number, the TOC needs it too.

**To confirm in game first:**
- the open 4.1 question: which dungeon kills and loot are secret
- on the PTR: both Hardcore calls, and whether `PLAYER_DEAD` fires as usual

**Tests:** pace per mob, caps and fallbacks; ranking with travel, unknown distance, no history and no database; a move hint only past the threshold and never in combat; Self-Found values with auction prices present; upgrade from a version 10 save.

## 7. After 5.0

- **5.1:** party hunts (a shared goal over addon messages, outside instances only), comparing two hunts, 15-minute spot trials.
- **5.2:** farm loops, share codes, translations. Spawn IDs in GUIDs are scrambled, so respawn times would have to come from positions and need a test in game first.

**Left out:** gold ledger and Auction House tools (NaowhForever, ForeverGold), rare alerts (crowded), layer tools (being blocked by Blizzard).

## Sources

- [Hardcore goes live February 4](https://news.blizzard.com/en-us/article/24319210/the-world-of-warcraft-forever-hardcore-ruleset-goes-live-february-4)
- [1.60.2 PTR forum](https://us.forums.blizzard.com/en/wow/c/in-development/wow-forever-patch-1602-ptr/355)
- [Yield](https://www.curseforge.com/wow/addons/yield), [ForeverGold](https://www.curseforge.com/wow/addons/forevergold), [Purser](https://purser-addon.com/), [FarmSession](https://github.com/zergzorg/FarmSession)
- [GoldScout thread](https://us.forums.blizzard.com/en/wow/t/i-made-a-free-addon-that-tells-you-what-your-character-should-farm-for-gold/2409046)
- [GUID and realm API changes](https://www.warcrafttavern.com/forever/news/layer-hopping-functionality-will-be-reduced-for-addons-in-wow-forever/)
- [Blizzard UI source, forever branch](https://github.com/Gethe/wow-ui-source/tree/forever)
