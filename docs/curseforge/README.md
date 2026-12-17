# CurseForge listing

What to enter when creating or editing the project on [CurseForge](https://authors.curseforge.com/). Keep this in step with the GitHub README.

| Field | Value |
| --- | --- |
| Project name | `HuntMaster: Farming Goals & Tracker` |
| Summary | `Set farming goals and track kills, XP, loot value and gathering per hour, with a drop-rate ETA that tells you how many kills until your item drops.` |
| Logo | [`logo.png`](logo.png) (800×800; [`logo-400.png`](logo-400.png) is the 400×400 size CurseForge shows) |
| Description | Paste [`description.md`](description.md) with the editor set to Markdown |
| Game version | World of Warcraft: Forever (Interface 16001) |
| Main category | Auction & Economy |
| Additional categories | Quests & Leveling, Professions, Tooltip, Bags & Inventory |
| License | MIT |
| Source | https://github.com/AhmadAltomy/HuntMaster |
| Issues | https://github.com/AhmadAltomy/HuntMaster/issues |

The description loads its screenshots from the public GitHub repo (`raw.githubusercontent.com/.../main/docs/images/`), so they update when the images in `docs/images/` change. Also upload the screenshots to the project's **Images** tab, so they show in the CurseForge gallery.

Files are uploaded automatically with the `CF_API_KEY` secret of the GitHub `release` environment (Settings → Environments → release): the Release workflow uploads each new version's zip after its GitHub release, as a Release file for WoW Forever with that version's CHANGELOG section (see CONTRIBUTING.md → Releasing). Keep CurseForge's own Automatic Packaging off (Source tab), or every version is packaged twice. The project's optional LibForeverData relation is set once in the Default Relations tab.

By hand, if ever needed: upload the zip from the GitHub release and use `python3 scripts/hm.py notes X.Y.Z` as the changelog, release type Release.
