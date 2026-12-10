# Documentation

HuntMaster's own docs are listed under [HuntMaster project docs](#huntmaster-project-docs). The rest of this folder is a general guide to writing WoW Forever addons in Lua.

## WoW Forever Lua addon guides

These guides turn **World of Warcraft: Forever** addon authoring into a practical path: install into `_forever_`, ship a valid TOC, write sandboxed Lua against Mainline APIs, wire events and UI, persist settings, optionally embed Ace3, localize, package, and copy recipes when you need working code fast.

Forever is an official Blizzard product (codename **Camelot**, Interface **16001**, Mainline UI family)—not a private server. Classic Era addons do not transfer; Midnight/Mainline patterns do.

## Recommended reading order

1. [01 — Getting started](01-getting-started.md) — first Forever HelloWorld and install path  
2. [02 — TOC and addon structure](02-toc-and-addon-structure.md) — manifests, Interface, SavedVariables directives  
3. [03 — Lua for WoW addons](03-lua-for-wow-addons.md) — sandboxed Lua 5.1, namespaces, debug loop  
4. [04 — API reference](04-api-reference.md) — `/api`, wiki, `C_*` namespaces on the Mainline path  
5. [05 — UI frames and XML](05-ui-frames-and-xml.md) — CreateFrame, templates, StatusBars, secure UI  
6. [06 — Events system](06-events-system.md) — RegisterEvent, login order, slash commands  
7. [07 — Ace3 and libraries](07-ace3-and-libraries.md) — LibStub embeds, AceDB, AceConfig  
8. [08 — SavedVariables and config](08-savedvariables-and-config.md) — defaults, profiles, Settings UX  
9. [09 — Localization](09-localization.md) — AceLocale / DIY strings; IDs not localized names  
10. [10 — Packaging and distribution](10-packaging-and-distribution.md) — `.pkgmeta`, BigWigs packager, CurseForge/Wago
11. [11 — Cookbook recipes](11-cookbook-recipes.md) — copy-paste Forever recipes  
12. [12 — Forever client notes](12-forever-client-notes.md) — Camelot identity, paths, secrets, vs Retail/Classic  

New authors: **01 → 02 → 11**. Ace-based projects: add **07 → 08**. Forever-only caveats anytime: **12**.

## Doc index (01–12)

| Doc | One-line description |
| --- | --- |
| [01-getting-started.md](01-getting-started.md) | Forever identity, `_forever_` install paths, and a minimal HelloWorld. |
| [02-toc-and-addon-structure.md](02-toc-and-addon-structure.md) | TOC directives, Interface versioning, flavor suffixes, load order, and deps. |
| [03-lua-for-wow-addons.md](03-lua-for-wow-addons.md) | Modified Lua 5.1 sandbox, taint basics, namespacing, and debugging tools. |
| [04-api-reference.md](04-api-reference.md) | Mainline Forever API lookup: `/api`, BAD, wiki, and `C_*` vs legacy globals. |
| [05-ui-frames-and-xml.md](05-ui-frames-and-xml.md) | Frames, XML vs Lua, anchoring, StatusBars, SecureTemplates, Settings panels. |
| [06-events-system.md](06-events-system.md) | Event registration, login sequence, unit filters, slash commands, OnUpdate hygiene. |
| [07-ace3-and-libraries.md](07-ace3-and-libraries.md) | LibStub/Ace3 embeds, AceDB + options, modules, and companion libs. |
| [08-savedvariables-and-config.md](08-savedvariables-and-config.md) | SavedVariables timing, safe defaults, profiles, and config UX. |
| [09-localization.md](09-localization.md) | Locale tables, AceLocale stubs, TOC locale metadata, ID-based game data. |
| [10-packaging-and-distribution.md](10-packaging-and-distribution.md) | Toolchain, `.pkgmeta` externals, multi-Interface TOCs, and store shipping. |
| [11-cookbook-recipes.md](11-cookbook-recipes.md) | Copy-paste recipes: HelloWorld, slash, health bar, SVs, Ace skeleton, locale, combat-safe. |
| [12-forever-client-notes.md](12-forever-client-notes.md) | Camelot author cheat sheet: paths, TOC, Mainline expectations, secrets, vs other clients. |

Master research report: [`../reports/WoW Forever Lua addon guides.md`](../reports/WoW%20Forever%20Lua%20addon%20guides.md)

## Quick Forever facts

| | |
| --- | --- |
| Product | Official Blizzard **WoW Forever** (not a private server) |
| Codename | **Camelot** |
| Folder | `World of Warcraft/_forever_/Interface/AddOns/` |
| Interface | **16001** (verify: `select(4, GetBuildInfo())`) |
| TOC suffixes | `_Forever.toc` / `_Camelot.toc` (then `_Mainline.toc`, then bare `.toc`) |
| Project ID | `WOW_PROJECT_CAMELOT` (**18**) |
| API family | **Mainline** (Midnight-compatible); Classic Era addons do not transfer |
| Secrets | Same disarmament posture as Midnight — prefer Blizzard systems over CLEU-heavy designs |
| Locator | Battle.net → Forever → gear → Show in Explorer / Finder |

## External resources

- [TOC format](https://warcraft.wiki.gg/wiki/TOC_format) — Interface numbers, flavor TOC suffixes, directives  
- [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes) — canonical HelloWorld + workflow  
- [Patch 1.60.1 / API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes) — Forever launch API / TOC notes  
- [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process) — load order and events  
- [Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions) — SavedVariables timing  
- [World of Warcraft API](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API) — curated API index  
- [Handling events](https://warcraft.wiki.gg/wiki/Handling_events) — RegisterEvent patterns  
- [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting) — combat lockdown / taint  
- [foreverbase: How to install addons](https://foreverbase.org/en/addons/install/) — Forever paths and enable UI  
- [stillsixty addons guide](https://www.stillsixty.com/addons) — Forever compatibility and install tips  
- [Tautellini forever-addon-development.md](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md) — community Forever author checklist  
- [Ace3 Getting Started](https://www.wowace.com/projects/ace3/pages/getting-started) — embeds and lifecycle  
- [BigWigs packager + GitHub Actions](https://warcraft.wiki.gg/wiki/Using_the_BigWigs_Packager_with_GitHub_Actions) — release packaging  
- [townlong-yak FrameXML / BAD](https://www.townlong-yak.com/framexml/live/) — live API documentation dumps  
- [wow-ui-source forever branch](https://github.com/Gethe/wow-ui-source/tree/forever) — Forever FrameXML mirror  
- [wowforeveraddons.com compatibility](https://wowforeveraddons.com/compatibility) — addon compatibility tracker  

## HuntMaster project docs

| Doc | One-line description |
| --- | --- |
| [architecture.md](architecture.md) | How the addon's code is organized: files, saved data, data flow and conventions. |
| [testing-in-game.md](testing-in-game.md) | What to check in the game after each release. |
| [images/README.md](images/README.md) | The screenshots used by the project README and how to take them. |
| [curseforge/README.md](curseforge/README.md) | CurseForge listing: name, summary, logo and description. |
| [huntmaster/research-farming-addons.md](huntmaster/research-farming-addons.md) | Research on farming and gold-tracking addons, compared with HuntMaster (2026-12-09). |
| [huntmaster/feature-ideas.md](huntmaster/feature-ideas.md) | Backlog of feature ideas with tier, effort and status. |
| [huntmaster/plan-3.1-3.3.md](huntmaster/plan-3.1-3.3.md) | Implementation plan for 3.1 Drops, 3.2 Alerts and 3.3 Gathering. |
