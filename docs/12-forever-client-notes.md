# Forever / Camelot client author notes

Dedicated notes for authors targeting **World of Warcraft: Forever** (internal codename **Camelot**). Interface numbers drift by patch — prefer in-client `GetBuildInfo()` over any static table.

---

## Identity

| Fact | Value |
| --- | --- |
| Product | Official Blizzard **WoW Forever** (not a private server) |
| Codename | **Camelot** |
| Product folder | `_forever_` |
| Game types | `forever`, `camelot` (Mainline family) |
| Interface (wiki, Nov 2026) | **16001** (Forever 1.60.1 era) |
| Project ID | `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (**18**) |
| UI family | **Mainline** — shares the vast majority of Midnight / 12.1.x FrameXML APIs |
| Beta folder (obsolete) | `_classic_beta_` — do not mix with live `_forever_` |

Forever is Classic+-style **content** on a **Mainline** UI client. Classic Era addons do not transfer. Unofficial hosts marketed as “WoW Forever Plus” (or similar) are a separate private-server ecosystem and are **not** this product.

---

## Install paths

| OS | Typical AddOns path |
| --- | --- |
| Windows | `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns` (or custom Battle.net install root) |
| macOS | `/Applications/World of Warcraft/_forever_/Interface/AddOns` |

Reliable locator: Battle.net → Forever → gear next to Play → **Show in Explorer / Finder**.

Create `Interface` and `AddOns` if missing. Folder name must match TOC basename one level under `AddOns` (no nested zip folders like `AddOns/Questie-vX/Questie/`).

- New addon folders: full client restart often required.
- Edits to already-discovered addons: `/reload` is enough.
- `/reload` does **not** discover brand-new addon folders.

---

## TOC suffixes and Interface

Client search order for TOC files:

1. Game-type suffix — `AddOnName_Forever.toc` / `AddOnName_Camelot.toc`
2. Family suffix — `AddOnName_Mainline.toc`
3. Bare — `AddOnName.toc`

Prefer **`_Forever`** for new Forever-specific file lists (Camelot naming may change). Example Forever TOC:

```toc
## Interface: 16001
## Title: My Forever Addon
## AllowLoadGameType: forever
## ExcludeLoadGameType: standard, classic

MyAddon.lua
```

Pair `AllowLoadGameType` with `ExcludeLoadGameType` on older clients: if listed Allow types are all unrecognized, Allow still passes.

Multi-client shipping:

```toc
## Interface: 120105, 16001, 50504, 11509
```

Or ship separate `_Forever.toc` / `_Standard.toc` / `_Mainline.toc` when file lists diverge.

Authoritative live TOC version:

```lua
/run print(select(4, GetBuildInfo()))
```

Offline hint after a post-patch run: `WTF/Config.wtf` CVar `lastAddonVersion`.

Forever Interface band heuristic from patch notes: values roughly `> 16000 and < 20000` for 1.60.x (distinct from Classic Era `11xxx`).

Shipping only `_Mainline.toc` without `16001` can still load but shows **out of date**. “Load out of date AddOns” bypasses the flag; it does not fix API incompatibility.

Forever 1.60.1 includes Modern TOC features through the 12.1.5-era set (comma Interface, flavor filters, AddonCompartment, etc.).

---

## Mainline API expectations

Treat Forever as **Midnight/Mainline**, not Classic Era:

- Prefer `C_*` namespaces (`C_Spell`, `C_Item`, `C_Container`, `C_UnitAuras`, `C_Timer`, `C_Map`, `C_AddOns`, …).
- Aura/spell APIs follow Retail removals (e.g. `UnitAura` → `C_UnitAuras.*`; spell helpers under `C_Spell`).
- Options: `Settings.Register*` / `Settings.OpenToCategory` (not legacy InterfaceOptions as primary).
- Addon compartment (minimap dropdown): `## AddonCompartmentFunc: GlobalFuncName` (+ optional OnEnter/OnLeave).
- Lua: modified **5.1** + `bit` + Blizzard extras; no `os` / `io` / `require` / `dofile`.
- Persistence: `## SavedVariables` / `## SavedVariablesPerCharacter` only; initialize on `ADDON_LOADED` (or Ace `OnInitialize`). Forever beta had an SV load bug fixed during 1.60.1 builds.

Built-in Forever systems that reduce addon demand: quest map objectives, Cooldown Manager, damage meter, Edit Mode, combined bags. Prefer Blizzard systems where they already cover the feature.

Forever-specific / noted content deltas for authors:

- Forever-skinned unit frames / minimap.
- No Warband bank (nine character bank tabs instead).
- Day/night helpers: `C_DateAndTime.IsDayTime`, `DIEL_CYCLE_CHANGED`.
- Item/quest static data mining is limited — cache at runtime.
- TOC variable `RegionalTextLocale` available on Midnight 12.1.7+ and Forever.
- Runtime detection: `WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)` (early beta wrongly reported Mainline ID `1`).

FrameXML forever branch for ongoing API surface: [Gethe/wow-ui-source `forever`](https://github.com/Gethe/wow-ui-source/tree/forever).

---

## Secrets and combat caveats

Forever shares Midnight’s **addon disarmament / secret-value** posture:

- Prefer Blizzard meters / Cooldown Manager over CLEU-heavy designs.
- Retail 12.0 removed addon access to `COMBAT_LOG_EVENT_UNFILTERED` — do not assume CLEU on Forever; feature-detect and fall back to `UNIT_*` events.
- Secret values can affect how UnitHealth / StatusBar reads behave — treat display carefully; avoid logic that assumes unrestricted numeric introspection.
- Secure/taint model is modern Mainline: `InCombatLockdown()`, SecureTemplates, configure attributes out of combat; use `HookScript` / `hooksecurefunc` when observing protected Blizzard UI.

---

## Differences vs Retail (Midnight / Standard) and Classic

| Topic | Forever | Retail / Midnight (`standard`) | Classic Era / Classic family |
| --- | --- | --- | --- |
| Folder | `_forever_` | `_retail_` | `_classic_era_`, `_classic_`, etc. |
| Interface band | `16001` (1.60.x) | e.g. `120105` (12.1.5 live wiki table) | e.g. `11509` Vanilla, `40402` Cata, `50504` Mists |
| TOC suffixes | `_Forever` / `_Camelot`, or `_Mainline` | `_Standard` / `_Mainline` | `_Vanilla`, `_Cata`, `_Mists`, `_Classic`, … |
| UI architecture | Mainline | Mainline | Classic family FrameXML subset / shims |
| Starting point for ports | Midnight addon + TOC/Interface + secrets retest | Native | Different API/data tables — poor Forever starting point |
| Secrets / disarmament | Same posture as Midnight | Same | Classic CLEU/history differs; not Forever’s model |
| Content data | Forever-specific; Classic DBs incomplete | Midnight data | Classic static DBs |
| Project ID | `WOW_PROJECT_CAMELOT` (18) | Mainline / standard IDs | Classic project IDs |
| CurseForge filter (community-cited) | Forever / gameVersionTypeId **88568** | Retail | Classic flavors |

**Porting path:** Midnight addon → set Interface `16001` and/or `_Forever.toc` → retest secrets/encounters → replace Classic static databases with runtime caching.

**Private-server Wrath (3.3.5a)** is unrelated: flat client `Interface\AddOns`, Interface often `30300`, no modern multi-flavor TOC — do not confuse with Forever.

---

## Author checklist (Forever-first)

1. Install into `_forever_/Interface/AddOns/<Name>/` with matching TOC.
2. `## Interface: 16001` (and/or `_Forever.toc`); verify with `select(4, GetBuildInfo())`.
3. Author against Mainline APIs; do not ship Classic-only builds as Forever.
4. Gate SavedVariables on `ADDON_LOADED`; AceDB only in `OnInitialize`.
5. Respect combat lockdown and secret-value restrictions; avoid CLEU-centric designs.
6. Optional: `AllowLoadGameType: forever` + Exclude for Standard/Classic.
7. Detect Forever with `WOW_PROJECT_CAMELOT` / Interface band when branching.
8. Compatibility trackers: [wowforeveraddons.com](https://wowforeveraddons.com/compatibility), [stillsixty.com/addons](https://www.stillsixty.com/addons).

---

## Key references

- [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [Patch 1.60.1 / API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)
- [Tautellini forever-addon-development.md](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)
- [foreverbase: install addons](https://foreverbase.org/en/addons/install/)
- [stillsixty addons guide](https://www.stillsixty.com/addons)
- [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)
- [wow-ui-source forever branch](https://github.com/Gethe/wow-ui-source/tree/forever)
