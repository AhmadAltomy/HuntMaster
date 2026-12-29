---
name: huntmaster-dev
description: How to work on the HuntMaster WoW addon in this repo. Covers where each feature lives, the H namespace and H.U UI kit, saved-data migrations, the product and UI rules the owner set, and how to write and run the Lua simulation tests. Use before changing anything in HuntMaster/ or tests/.
---

# Working on HuntMaster

## 1. Orient

- Read `docs/architecture.md` for the file map, saved data, data flow and conventions. Then open only the files you need.
- Files load in TOC order (`HuntMaster/HuntMaster.toc`). Each starts with `local _,H=...` and shares the namespace `H`. A function another file needs goes on `H`. Everything else stays `local`.
- Common entry points:

  | To change | Start in |
  | --- | --- |
  | Kill crediting, hunt states | `Hunt.lua` (`H.credit`, `H.action`) and `Events.lua` |
  | Loot, coins, XP from chat | `Gains.lua` (`H.gain`) |
  | Loot window, loot per mob, auto-pause | `Ledger.lua` (`H.lootReady`, `H.attributeItem`) |
  | Prices and value | `Market.lua` (`H.value`, `H.itemWorth`) |
  | Drop-rate ETA | `Drops.lua` |
  | Pace per mob, the Coach, stay or move | `Pace.lua`, `Coach.lua`, `Planner.lua` |
  | Spot trial, the tracker strip (loop, trial or better spot) | `Trial.lua` |
  | XP: level time, level goal and log, XP bar and hover panel | `XP.lua` |
  | Farm loops: maths, following and learning, minimap | `Route.lua`, `Loop.lua`, `MiniPins.lua` |
  | Hunt recap, your usual | `Recap.lua` |
  | Deaths, Hardcore, Self-Found | `Hardcore.lua` |
  | Account-wide mob and node data, tooltips | `Bestiary.lua`, `Gather.lua` |
  | Bags, durability, alerts, auto-start | `Alerts.lua` |
  | Tracker (compact and Details), slash commands | `Interface.lua` |
  | New Hunt and Edit Hunt window | `Setup.lua` |
  | Journal pages and Settings | `Journal.lua` (`CATS` lists the setting pages) |
  | Widgets | `UI.lua` (`H.U`: `U.button`, `U.segment`, `U.list`, `U.text`, `U.tooltip`, …) |

## 2. Product rules from the owner

These were decided by the owner. Keep them unless the user changes them.

- **Calm tracker.** Keep the 2.2-style stat lines: `N kills/h | ETA`, `N XP/h | Level in`, `Xs est. | Y/h`. Details uses the same lines with totals.
  - New numbers go into hovers, Details or the Journal, or appear only when they apply (like the gathering line).
  - Stat tiles were rejected.
- **No "Gold" label.** It reads as a currency. Value is "est." or "value". Keep the coins and items split in hovers. In Details only, "incl. coins X" is fine.
- **Alerts must not annoy.**
  - The first check only sets a baseline.
  - Each alert fires once per crossing and re-arms only after things improve.
  - Alerts never fire in combat; they queue until `PLAYER_REGEN_ENABLED`.
  - Every alert has a setting.
- **Design first.** For a big UI change, propose two or three options and let the user choose. For a small, clearly specified change, build it.
- **Every feature has a setting** when a player might not want it. Add defaults to `H.DEFAULTS` (Session.lua), and add the control to the right page in Journal.lua.

## 3. Code conventions

- Follow `wow-lua` for the language and API rules, especially secret values, IDs instead of names, and no combat taint.
- **Saved data.** If you add fields to `HuntMasterDB`, initialize them in `H.migrate`. If you change their meaning, raise `d.version` and convert the old data there. Every older save must still load: the tests replay real 1.1.0 and 2.x shapes.
- **Account data.** `HuntMasterShared` is filled only when a hunt is saved (`H.absorb`), and the live hunt is added on top (`H.liveSession`). Do not write to it live, or kills are counted twice.
- **Caches.** Computed values such as `H.value`, `H.dropInfo` and `H.itemWorth` are cached briefly. Clear the cache (`H.dropReset`, `H.worthReset`) when their inputs change.
- **Style.** Match the surrounding code: compact Lua, 4-space indentation, short comments that say *why*, and no dead code.

## 4. Tests

- Run `python3 scripts/hm.py test`. It runs `tests/hunt.lua` (the 1.x core, never edit it) and `tests/features.lua` (everything since 2.0).
- **New feature.** Append a numbered section to `tests/features.lua`, wrapped in `do ... end` so its locals stay local:
  - Start it with `fresh({...})` for a clean DB.
  - Finish with `pass("<version>: what it covers")`.
- **Harness basics.**
  - Stubs live at the top of the file.
  - Frames record `shown`, `text` and their scripts.
  - Calling a CamelCase method that is not stubbed does nothing. If you depend on a return value, add a stub.
  - Helpers include `event`, `tick(dt)`, `wait(dt)`, `killOf(npcID)`, `loot(itemID,n)`, `chat(event,text)`, `click`, `hover`, `tipOf`, `said(text)`, `fresh`, `boot` and `reload`.
  - Items for tests are in the `items` table: `[id]={name,vendor,bind,stack}`.
- **Stub cleanup.** If you change a global stub inside a section, restore it, or set it to nil, at the end of that section.
- **Failures.** Read the failing line, then print state with `io.write`. `print` is overridden.
- **Prove the bug.** Tests must fail without your change. When a test finds a real bug in the addon, fix the addon, not the test.
- **What tests cannot cover.** Behavior only the game can show goes in `docs/testing-in-game.md` under the new version.

## 5. Finish

- Update the docs:
  - `HuntMaster/README.md` (the player guide), if players will notice the change
  - `README.md` (GitHub), if it changes a headline feature or command
- Then follow the `huntmaster-release` skill: add a CHANGELOG entry, bump the version and deploy.
- Report to the user:
  - what changed
  - the test results
  - the new version
  - whether they need a restart or `/reload` is enough
  - what to check in game
