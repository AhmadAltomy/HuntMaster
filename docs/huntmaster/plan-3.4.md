# HuntMaster 3.4.0 "Profit": implementation plan

## Context
3.1–3.3 answered "how fast am I earning?" with a gross estimate. Farmers also want to know what they actually made. HuntMaster ignores repairs, vendor purchases and flights, and quest gold isn't counted at all. 3.4 adds spending and net profit, quest gold, a big-drop alert, a junk filter and a gold-target goal. All of it builds on the existing valuation (`H.value`), alerts (`Alerts.lua`) and goal logic (`Session.lua`).

**Your decisions:**
- **Scope:** spending (repairs, vendor purchases, flights) plus quest gold. Vendor, Auction House and mail sales are out of scope.
- **Gold goal:** counts the estimated value (coins plus items). It counts net when the "subtract spending" setting is on.
- **Display:** the compact tracker doesn't change. Details gets one extra line, but only after something is spent. The value hover gets a Spent section, and the Journal gets a Spent card. A setting, off by default, makes est. and /h show net.

**Shipping:** one minor release, 3.4.0. It adds a file and changes the TOC, so it needs a **full client restart**.

**As built (2026-12-10):**
- Where a money change happened is tracked in `Profit.lua` itself, like NaowhForever's working money ledger (`MERCHANT_SHOW`, `TAXIMAP_OPENED`, `QUEST_COMPLETE` and their close events, with a 3-second grace). The tracking in `Gains.lua` was not reused.
- Purchases are recognised by hooking `BuyMerchantItem` and `BuybackItem`. Any other drop at a merchant counts as a repair. Durability timing was not needed.
- Quest gold appears in the Details spent line ("spent • quest • net • /h"), not beside "incl. coins", which has no room.
- The value goal has its own row in New Hunt, under the finish rule. The window is 26 px taller (514).
- Big drops are starred with the raid-marker star icon in the History name column, because fonts may lack a ★ character.
- Six cards fit at the Journal's minimum width once the Vendor card's subtitle was shortened to "no AH quote", so no cards were merged.

## Step 0: write down the plan, check the APIs
- Copy this plan to `docs/huntmaster/plan-3.4.md`. In `feature-ideas.md`, mark #2, #3, #5, the junk filter and the gold-target goal as Planned.
- Following the `wow-lua` skill, check these against the installed client and NaowhForever/Blizzard code:
  - `PLAYER_MONEY`, `GetMoney`
  - `RepairAllItems`, `GetRepairAllCost`, `hooksecurefunc`
  - the `Enum.PlayerInteractionType` values for Merchant, TaxiNode and quest giver
  - `TAXIMAP_OPENED` and `TAXIMAP_CLOSED`
  - the item quality from `C_Item.GetItemInfo` (3rd return; 0 = Poor)

## A. Spending and quest gold (new `HuntMaster/Profit.lua`, after `Alerts.lua` in the TOC)
**Detecting money changes:**
- On `PLAYER_MONEY`, compare `GetMoney()` with the last value. The baseline is set on `PLAYER_ENTERING_WORLD` and whenever no hunt is active. Skip secret values.
- Count changes only while a session exists and the state isn't `setup`. Paused counts: town auto-pause is exactly when people repair.

**Which window it was:**
- Reuse the `open` and `closedAt` tracking in `Gains.lua`. Add a small accessor, `H.window(key)`, that returns whether that window is open or closed less than 2 s ago, and remember which window closed last.
- Add `TAXIMAP_OPENED` and `TAXIMAP_CLOSED` to the `legacy` map, plus the matching PIM kinds.

**Where each change is booked:**
- Money drops at a merchant:
  - booked as `repair` if `RepairAllItems` was just called (`hooksecurefunc`, taint-safe) or durability rose within 1 s (`UPDATE_INVENTORY_DURABILITY`)
  - otherwise booked as `vendor`
- Money drops at a flight master: booked as `travel`.
- Money rises while a quest reward window is open or just closed: booked as `s.quest`.
- Everything else is ignored: trades, mail, guild bank, Auction House, training. Loot coins stay with `CHAT_MSG_MONEY`, so nothing is counted twice.
- Guild-paid repairs don't take your money, so they correctly count as 0.

**Saved data:**
- `s.spent={repair=0,vendor=0,travel=0}` and `s.quest=0` are created in `H.newSession`. `H.migrate` initializes them for a running session. Old history stays as it is, and all readers treat nil as 0, so no DB version bump is needed. `H.archive` copies the session, so History gets these fields automatically.

**Helpers** (in Profit.lua):
- `H.spentTotal(s)`
- `H.net(s,v)`, which returns `v.total + quest − spent`
- `H.shown(s,v)`, which returns the value the tracker, the /h rate and the gold goal use: net when `S.netValue` is on, otherwise `v.total`

**Display:**
- `Interface.lua`, `H.timer`:
  - **Details:** a new `track.spent` line, shown only when spent > 0 or quest > 0: `spent 3.1g  •  net 42.1g  •  28g/h`. It sits under `track.coins`, which gets a `quest gold X` part. A redraw is triggered when the line appears (the same `H.dirty` pattern as `track.supply`).
  - When `S.netValue` is on, `est.` reads `net` and `/h` uses net, in both compact and Details.
- `earnTip`: a Spent section (repairs, vendor, flights), Quest gold, and Net.
- `summaryTip` (minimap): a Net line, shown only when there is spending.
- `Journal.lua`, Current hunt: a 6th card, **Spent**: the total spent, with "net X / hour" as the sub-line and a breakdown in its hover. If 6 cards don't fit the width, the Vendor and Auction cards merge into one Items card. That is the fallback, and you'd see it before release.
- History: the hover (`goalsTip`) gets Spent, Quest gold and Net lines.

## B. Big-drop alert
- `Gains.lua`, item branch of `H.gain`: after `s.loot` is updated, call `H.checkDrop(key,n)` (in Profit.lua).
  - The unit value comes from `H.value(s).lines[key].net`.
  - If the price is still loading, the key is retried on `H.itemInfo` for up to 10 s.
- If the unit value ≥ `S.dropWarn` gold:
  - Record the drop in `s.big[#+1]={key=,link=,value=}`.
  - Queue the alert "Big drop: [link] ~12g" through `Alerts.lua`. Add a `drop` kind to `queued`, which keeps a list so several drops all show. It waits for combat to end and uses `H.alertShow`.
  - Each drop alerts once, and the alert has its own setting.
- History: a ★ before the name or zone in the Result cell. The hover lists the big drops.

## C. Junk total and gray filter
- `Market.lua`, `quote`: keep the quality (`q.quality`). In `H.value`, add `v.junk`, the value of Poor-quality items.
- `Interface.lua`, `topLoot`: skip gray items unless `S.lootJunk` is on (default off). The Details Items tab still lists everything, with gray items dimmed.
- Junk total: a "Junk (gray items)" line in `earnTip`, and the sub-line of the Journal Vendor card.

## D. Gold-target goal
- `d.valueGoal`, in whole gold (0 = none):
  - added to `keys` in Session.lua, so presets, `H.config()` and history carry it
  - initialized in `H.migrate`
- **Goal logic** in `Session.lua`:
  - `H.evaluate` and `H.remaining`: `check(H.shown(s,v), valueGoal*10000)`, except when the rule is Kills.
  - `H.validate`: a value goal satisfies "Add a target…", and also the Loot rule.
  - `H.timer` calls `H.evaluate()` while running when a value goal is set, because prices can complete it.
- **ETA:** `Drops.lua` `H.huntEta` adds `(goal − value) / value per hour` once rates exist.
- **Setup.lua:** a "Value goal" number field (`field()`, like the Timer) with a "g" suffix, and rule help text.
- **Tracker:** a goal row `Value  23g / 50g` with a progress bar, in both compact and Details. It is a pseudo-goal `{valueGoal=true}` drawn by the existing row code (`setRow`, `goalInfo`). It uses the flash and goal-reached message like an item goal.

## Settings (`H.DEFAULTS` under `-- 3.4.0`, controls in `Journal.lua`)
- Hunting page, Profit heading:
  - `trackSpending=true`: "Count repairs, purchases and flights"
  - `netValue=false`: "Subtract spending from value"
  - `questGold=true`: "Count quest gold"
- Alerts page, Big drops heading:
  - `alertDrop=true`
  - `dropWarn=10` (slider from 1 to 250 g)
- Tracker page: `lootJunk=false`, "Show gray items in top loot"

## Tests (`tests/features.lua`, new numbered sections)
- **Harness stubs:** `GetMoney` (a settable value), `hooksecurefunc`, `GetRepairAllCost`, and the item quality in the `items` table.
- **Sections:**
  1. Spending:
     - Buying, repairing (hook and durability) and flying are each booked correctly.
     - Paused counts; setup and trade/mail are ignored.
     - Quest gold is booked only while the quest window is open.
     - Loot coins aren't counted twice.
  2. Migration and History:
     - An old running session gets `spent` and `quest`.
     - Old history entries without these fields still draw.
     - Archiving keeps both fields.
  3. Net:
     - `H.net`, and the `netValue` setting switching est. to net.
     - The Details line is hidden until money is spent.
  4. Big drop:
     - The threshold is applied and the drop is recorded in `s.big`.
     - A loading price is retried.
     - In combat the alert is queued, then flushed on `PLAYER_REGEN_ENABLED`.
     - The setting turns it off.
  5. Junk: the gray filter on top loot and `v.junk`.
  6. Gold goal:
     - validate, evaluate (All, Any, Loot, Kills) and remaining
     - the ETA
     - presets and history round-trip
     - with `netValue` on, the goal counts net
- Run `python3 scripts/hm.py test` and `python3 scripts/hm.py check`.

## Docs and release
- Update:
  - `HuntMaster/README.md`: Profit, the gold goal and the big-drop alert
  - `README.md`: the feature list
  - `docs/architecture.md`: the file table, with Profit.lua
  - `feature-ideas.md`: mark the 3.4 items Done
  - `docs/testing-in-game.md`: a 3.4 checklist
- Follow `huntmaster-release`: CHANGELOG `[3.4.0] — Profit`, `hm.py bump minor`, then `hm.py deploy`.

## Verification
- **Automated:** `hm.py test` passes with all the new sections, and `hm.py check` passes.
- **In game** (full restart; the checklist goes in `docs/testing-in-game.md`):
  - Repair at a vendor, buy something and take a flight during a hunt. Spent shows each one in the right bucket, and the Details line appears.
  - Repair with guild funds: nothing is counted.
  - Turn in a quest with a gold reward: Quest gold appears, and loot coins are unchanged.
  - Loot an item above the threshold, in combat and out of it: one alert, after combat; ★ in History.
  - Gray items are gone from the compact top loot; the junk total appears in the hover.
  - Set a value goal of a few gold: the row shows progress and an ETA, and the hunt completes when the value reaches it.
  - With "Subtract spending" on, est. and /h read net.
