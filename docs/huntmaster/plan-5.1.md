# HuntMaster 5.1: better spots, herbs and ore, hunt recap, spot trial

Date: 2026-12-18. Baseline: HuntMaster 5.0.0.

**Status:** built as 5.1.0. The owner chose these four features, the recap opening in New Hunt's place, and the trial as a strip in the tracker. The in-game checks are in [testing-in-game.md](../testing-in-game.md).

## Why

5.0 ranks your own spots, but that data was thin and partly out of date: most older hunts had no position, a spot kept the prices of the day, herbs and ore were missing from the planner, and a deleted hunt stayed in the account data.

## What was built

- **Today's prices.** A spot stores its loot and coins. `H.spotRates` prices them when asked. `spot.value` keeps only the part whose items are unknown.
- **Older hunts as spots.** A hunt without a position is placed at its main mob's camp when that mob made at least 40% of the kills and spawns in the hunt's own zone. Needs LibForeverData. Marked `guess`; a measured hunt sets the real place.
- **Deleting a hunt** runs the same walk as saving it, with a minus sign, clamped at zero. The learned pace stays: it is blended and cannot be split again.
- **Herbs and ore.** Find item and the Coach's Item mode rank nodes you have gathered, at your own nodes per hour (from 5 timed nodes), with a place from the database's object spawns.
- **Recap.** Compared with your usual: the same dungeon or spot, else the zone, else your last 20 hunts. The median, from hunts of 10 minutes or more, at least 2 of them.
- **Trial.** 15 active minutes. "Move" needs another spot that pays 10% more with the trip counted, and that has 10 minutes of data.

## Limits

- The database does not link ore and herbs to their nodes, so only nodes gathered before can be ranked.
- Open-water fishing has no place.
- A hunt dropped by the history limit stays counted, as before.

## Not chosen

Steady or lucky, solo and group apart, compare two hunts, and party hunts are in [feature-ideas.md](feature-ideas.md).
