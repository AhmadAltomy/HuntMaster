# HuntMaster 5.4: XP

Baseline: HuntMaster 5.3.0.

**Status:** built as 5.4.0. The in-game checks are in [testing-in-game.md](../testing-in-game.md).

## Context

The tracker shows XP/h and "Level in", but never how full the level is. The XP hover is a plain text list. The owner asked for a better hover, the % on the tracker without hurting the design, and at least 10 XP changes. Reading the code also turned up errors in the level time.

**The owner's choices:** % as text plus a thin XP bar; the hover as its own panel with a big bar; extras: level goal, level-up message + log, best XP mobs. Quests ready to hand in are **not** included.

It is a minor version: new file, settings and saved fields. The client needs a restart.

## What changes

### Tracker and hover
1. **% on the XP line.** Compact: `12,400 XP/h  •  43.2%      Level in 1h 20m`. The % is rounded down, so it never says 100% early. If it does not fit (a narrow tracker), the % hides; nothing is cut or overlaps.
2. **Thin XP bar** (3 px, purple) under that line in both views, with rested XP ahead in a lighter shade. Adds 6 px of height.
3. **% in Details**, on the right of the XP line, which is empty today. If the left text is too long, its "now" part goes first (it is in the hover).
4. **New hover panel**, updated every second while open:

```
Level 23                                43.2%
[=====before=====|##this hunt##|::rested::   ]
12,960 / 30,000 XP              17,040 to go
THIS LEVEL
  Level 24 in          1h 20m   (~71 kills)
  Rested               4,200 XP (~18m left)
SPEED
  This hunt            12,400/h
  Last 15 minutes      13,100/h
THIS HUNT              +5,230 XP  (+17.4%)
  Kills / Quests / Other          one row each
  Best XP mobs         top 3: XP per kill, XP/h
```
   Rows without data are left out. Reputation stays at the bottom, as today.

### Fixes
5. **Rested time is twice too long.** `GetXPExhaustion` includes the normal XP of rested kills (Zygor's code on this client says so), but `H.xpInfo` counts it as bonus only. Rested kills use up `2 × bonus`, not `bonus`.
6. **"Level in" is too short once rested runs out.** With an empty pool it still uses the rate that includes the bonus. It must use the base rate.
7. **"Level in" shows in the first minute** while XP/h still reads "-". Both wait for 60 active seconds.
8. **Quest XP distorts the level time.** One hand-in raises XP/h for the whole hunt. `QUEST_TURNED_IN` gives the quest's XP, so it gets its own row, and "Level in" uses hunting XP only. The XP/h line keeps all XP.
9. **"Level in" reacts to now:** the last 15 active minutes once there are that many, the hunt's average before that.
10. **Quest XP while auto-paused in town** is lost today, although quest gold counts. It gets its own row, "Handed in while paused", outside XP/h.

### Features
11. **Kills to level**, from the last 20 kills' base XP, with the rested pool counted.
12. **Level goal** in New Hunt beside the value goal: `Level | XP` and a number ("reach level 25" or "gain 50,000 XP"). It works like the value goal: tracker row, finish rules, goal message, presets, Edit Hunt. The time left shows only when the goal is the next level, because the game does not tell us the XP of later levels.
13. **Level-up message:** "Level 24! 2h 10m hunting, 212 kills, 13,800 XP/h." Waits until combat ends.
14. **Level log:** Journal → Records gets `Records | Levels`: date, hunting time, kills and XP/h per level. Levels only partly hunted with HuntMaster are marked.
15. **Best XP mobs:** XP per kill on Details mob rows when it fits, XP per hour in the mob hover, top 3 in the panel.
16. **Outleveled note** in the panel and mob hover: "Scorpid: 240 → 180 XP since level 24". Needs 5 solo kills at both levels and a drop of at least 20%.
17. **Level progress elsewhere:** the recap and History hover ("+38% of a level", "23 → 24"), minimap hover, `/hm stats` and `/hm report`.

At the level cap or with XP turned off, all of it hides, as the XP line does now.

## How to build it

**New `HuntMaster/XP.lua`** (in the TOC after `Chart.lua`): maths first, then the panel.
- `H.xpState()` → level, cur, cap, pct, left, pool; nil if values are secret or `H.maxLevel()`
- `H.xpInfo()` moves here from `Interface.lua:215`, same return values (rate, levelIn, restedFor), with fixes 5–9
- `H.killsToLevel()`, `H.xpMobs(s, n)` (XP per kill × `H.mobPace(id)` from `Pace.lua`), `H.xpTarget()`, the level log, and `H.makeXPBar` / `H.xpPanel`

The panel is our own frame (`U.skin`, `U.text`, `U.C.xp`), mouse-disabled, clamped to the screen and one per addon. Nothing is added to `GameTooltip`.

| File | Change |
| --- | --- |
| `Interface.lua` | `makeLines`, `placeLine`, `drawMini`, `drawFull`, `H.timer`; `xpTip` replaced by the panel; goal rows (`itemCount`, `goalInfo`, `compactList`, `itemList`), `countInfo`, `goalTip`, `summaryTip`, stats and report |
| `Gains.lua` | `xp()`: note the start level and %, then evaluate the goal |
| `Ledger.lua` | `H.xpMessage`: last 20 kills, and base XP per mob and level when not in a group; a ring for quest XP |
| `Events.lua` | register `QUEST_TURNED_IN` and `PLAYER_LEVEL_UP` (its level argument is used, as `UnitLevel` can lag) |
| `Session.lua` | defaults, migration, `keys`, `H.validate`, `H.remaining`, `H.evaluate`; close the level's time on archive |
| `Hunt.lua`, `Drops.lua`, `Alerts.lua` | goal message and Free hunt reset; `H.huntEta`; alert kind `level` |
| `Setup.lua`, `Journal.lua`, `Recap.lua` | goal field; settings, Levels view, History hover; recap line |

**Pattern to copy for the level goal:** `H.valueTarget` / `H.valueEta` (`Profit.lua:144`) and every place that calls them.

**Saved data:** `d.version` 14. New: `d.xpGoal` ({kind, n}), `d.levels`, `d.levelRun`, `session.questXP`, `session.questPaused`, `session.lv0`. Old hunts and presets read missing fields as none. Discarded hunts do not count in the level log.

**Settings:** Tracker → `xpPercent` and `xpBar`; Alerts → `alertLevel`. All on by default.

**Order:** maths and fixes with tests → tracker and panel → quest XP, kills to level, mobs → level goal → level log and message → recap and the rest → docs and release.

## Verification

- `python3 scripts/hm.py test`: a new section in `tests/features.lua`:
  - %, bar and text at widths 200, 260 and 480; level cap; secret values; level-up in mid-hunt
  - quest XP while running and while paused; kills to level with and without rested
  - level goal under each finish rule, in presets and after Edit Hunt; level log across two hunts; message held in combat
  - loading saves from version 13 and older
- The rested test at `tests/features.lua:1229` expects the old, wrong numbers. New values for its fixture: rested lasts 900 s and level in 14,025 s; with no pool, 14,250 s.
- Update `CHANGELOG.md`, both READMEs, `docs/huntmaster/plan-5.4.md` and `docs/testing-in-game.md`, then `hm.py bump minor` and `hm.py deploy`. No commit.
- **In game** (after a client restart):
  - the % and bar match the game's own XP bar, rested part included
  - the pool shrinks by the full XP of a rested kill (confirms fix 5)
  - the hover stays on screen at 50% and 200% scale, and dragging the tracker by the XP line still works
  - a quest hand-in moves the Quests row but not "Level in"; a level-up gives one message after combat
