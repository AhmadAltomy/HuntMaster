# HuntMaster 5.2: farm loops

Date: 2026-12-19. Baseline: HuntMaster 5.1.0.

**Status:** built as 5.2.0. The owner chose the guide as a strip in the tracker, loops for one mob and for the best of the zone, the world map and the minimap, saved loops, and a loop from the running hunt. The in-game checks are in [testing-in-game.md](../testing-in-game.md).

## Why

The Coach says where to hunt. Nothing said which way to walk once you are there. A loop should take about as long as the mobs need to come back: shorter ends in waiting, longer in walking.

## What others do

- GatherPath Forever, GatherRoutes, Forever Harvest and NaowhForever plan gathering loops. ForeverNav and Récolte Routes also cover mob positions.
- No page we read mentions fitting a loop to the respawn time and your own kill pace, or correcting it from real laps. That is what 5.2 does.
- Respawn times on Forever are not published. Guides say about 5 minutes for many mobs at levels 30-50.

## How it works

1. **Camps.** Spawns within 40 yards are one camp, found on a grid: 654 spawns of a zone take about 15 ms.
2. **Score.** Gain per lap / max(lap time, respawn time). A lap is the fights, a little walking inside each camp, and the way (straight lines × 1.3). The gain is kills for one mob, loot value or XP for a zone.
3. **Stops.** From each of the 8 richest camps, the stop that pays best for its detour is added until none helps by 0.5%, at most 25. The order is kept short with 2-opt and Or-opt. On small cases the result equals a full search.
4. **Spread out.** Planning runs in a coroutine, about 4 ms a frame.
5. **Respawn.** Each return to a cleared camp notes the time away and the share that was back. The time that fits the last 12 visits best is used from 5 visits on. Plain differences are added up, not squares, so one visit spoiled by another player does not decide.
6. **Better plans.** After a lap the loop is planned again with measured fights, walking and respawn. From 10% better it is offered, once.

In the zone model a lone mob's loop makes about 120 to 150 kills an hour, several times what its best single camp gives. This is a model, not a promise.

## Choices

- **Passing is not arriving.** Being within 25 yards of another stop counts only after 6 seconds or a kill there, so crossing a camp on the way does not skip the ones between.
- **Places of a hunt** are counted by the most kills of one visit, and a visit ends after 4 minutes. Standing in one place for an hour does not look like a huge camp.
- **The waypoint belongs to you.** One you set is kept until you click the strip.

## Not in 5.2

Herb and ore loops, sharing a loop as a code, and a separate bar.
