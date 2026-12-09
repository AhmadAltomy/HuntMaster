# TOC and addon structure

Reference for World of Warcraft addon manifests, with **Forever-first** examples. Interface numbers drift every patch — prefer `select(4, GetBuildInfo())` over any static table ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Create a WoW AddOn in 15 Minutes](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes)).

For a first working Forever addon, see **[01 — Getting started](01-getting-started.md)**.

## Folder layout

```text
World of Warcraft/
  _forever_/
    Interface/
      AddOns/
        MyAddon/                 ← folder name
          MyAddon.toc            ← or MyAddon_Forever.toc
          MyAddon.lua
          Modules/
            Foo.lua
          Media/
            icon.tga             ← media need not be listed in TOC
```

Rules ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [foreverbase](https://foreverbase.org/en/addons/install/)):

- One addon = **one directory** directly under `Interface\AddOns` (not nested inside a versioned zip wrapper).
- **Folder name** must match the **TOC basename** (`MyAddon` ↔ `MyAddon.toc`, or the flavor suffix form below).
- Prefer **`\`** in TOC paths (`Modules\Foo.lua`).
- Only **`.lua`** and **`.xml`** appear in the file list; textures, fonts, and sounds load by path without TOC listing.
- Only the first **1024** characters of each TOC line are read.

Forever install roots:

| OS | Typical path |
| --- | --- |
| Windows | `…\World of Warcraft\_forever_\Interface\AddOns` |
| macOS | `/Applications/World of Warcraft/_forever_/Interface/AddOns` |

Other flavors use `_retail_`, `_classic_era_`, `_classic_`, etc. Private **3.3.5a** clients usually use a flat client-root `Interface\AddOns` with no `_forever_` nesting.

## TOC file syntax

```toc
## Directive: Value
# This is a comment
MyAddon.lua
Modules\Foo.lua
```

- Directives: `## Name: Value`
- Comments: lines starting with `#` (that are not `##` directives)
- File list: relative paths, **top to bottom = load order** within the addon

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

### Minimal Forever TOC

```toc
## Interface: 16001
## Title: My Addon
## Notes: Short description
## Author: YourName
## Version: 1.0.0

MyAddon.lua
```

## Multi-TOC naming (flavor suffixes)

Modern Blizzard clients search TOC files in this order: **game-type suffix → family suffix → bare `AddOnName.toc`** ([TOC format — Naming](https://warcraft.wiki.gg/wiki/TOC_format)).

| Game type | Product | TOC filename |
| --- | --- | --- |
| `forever` / `camelot` | **WoW Forever** | `AddOnName_Forever.toc` / `AddOnName_Camelot.toc` |
| `standard` | Midnight (Retail Mainline) | `AddOnName_Standard.toc` |
| Family `mainline` | standard, forever, camelot, … | `AddOnName_Mainline.toc` |
| `vanilla` | Classic Era | `AddOnName_Vanilla.toc` |
| `tbc` | TBC / Anniversary | `AddOnName_TBC.toc` |
| `wrath` | Wrath Classic / Titan Reforged | `AddOnName_Wrath.toc` |
| `cata` | Cataclysm Classic | `AddOnName_Cata.toc` |
| `mists` | MoP Classic | `AddOnName_Mists.toc` |
| Family `classic` | vanilla…mists | `AddOnName_Classic.toc` |

**Forever guidance:** prefer **`_Forever.toc`** for new work. `_Camelot.toc` is an alias; the Camelot name may change over time ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)).

Shipping only `_Mainline.toc` without `16001` can still **load** on Forever but shows **out of date** ([Tautellini](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)).

When Forever and Midnight need **different file lists**, ship separate `_Forever.toc` and `_Standard.toc` / `_Mainline.toc` rather than relying only on `AllowLoadGameType`.

## Interface numbers

`## Interface:` is a packed UI version. Mismatch ⇒ addon classified **out of date**. Since Patch **10.2.7**, values may be **comma-separated** ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).

### Table (wiki-maintained, Nov 2026 — verify live)

| Client | Interface | Notes |
| --- | --- | --- |
| **Forever** | **`16001`** | Forever 1.60.1 band |
| Standard (Retail/Midnight live) | `120105` | Example: 12.1.5 → `120105` |
| Standard Test | `120107` | PTR/test |
| Mists (MoP Classic) | `50504` | |
| Cata Classic | `40402` | |
| Wrath Classic | `30405` | Official Classic |
| Wrath Titan Reforged | `38002` | |
| TBC / Anniversary | `20506` | |
| Classic Era (Vanilla) | `11509` | |
| Private server **3.3.5a** | **`30300`** | Community convention, not Battle.net |

Sources: [TOC format — Interface](https://warcraft.wiki.gg/wiki/TOC_format); private `30300`: [DivineTop Cartographer](https://www.divinetop.com/wow/addons/cartographer), [AddOn Studio tutorial](https://addonstudio.org/wiki/WoW:AddOn_programming_tutorial/Introduction).

### Encoding and discovery

- Modern `x.y.z` rule of thumb: `x*10000 + y*100 + z` (Retail/Classic families). Forever uses a distinct **16xxx** band for **1.60.x**, not Classic Era’s **11xxx**.
- Authoritative live value:

```lua
/run print((select(4, GetBuildInfo())))
```

- Offline after a run: `WTF/Config.wtf` → `lastAddonVersion` ([AddOn Studio](https://addonstudio.org/wiki/WoW:Getting_the_current_interface_number)).

### Multi-client one-TOC example

```toc
## Interface: 120105, 16001, 50504, 11509
## Title: Hello World
## Title: Hello World (Classic) [AllowLoadGameType classic]
HelloWorld.lua
```

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

## Important TOC directives

### Metadata

| Directive | Purpose |
| --- | --- |
| `## Interface:` | Packed UI version(s); drives out-of-date status |
| `## Title:` | Display name in AddOns list (can appear multiple times with filters) |
| `## Notes:` | Short description |
| `## Author:` | Author string |
| `## Version:` | Your packaging version (not the Interface number) |
| `## Category:` / `## Group:` | AddOns list organization (modern clients) |
| `## IconTexture:` / `## IconAtlas:` | Icon for list / compartment |
| `## X-*` | Custom fields ignored by the client, useful for packagers |

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

### Dependencies and load control

#### `## Dependencies:` (aliases: `RequiredDeps`, any `Dep…`)

Hard requirements. Listed addons **must** load before this one.

```toc
## Dependencies: someAddOn, someOtherAddOn
```

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

#### `## OptionalDeps:`

Soft order: listed addons load first **if present**. Typical for Ace3 / shared libraries without hard-requiring them.

```toc
## OptionalDeps: Ace3, LibStub
```

#### `## LoadOnDemand: 1`

Defer loading until `C_AddOns.LoadAddOn("MyAddon")` (or related LoD triggers).

#### `## LoadWith:`

Also LoD; loads when the listed addons load.

#### `## LoadManagers:`

If those managers exist, behave as LoD (historical AddonLoader pattern).

#### `## DefaultState: disabled`

Ships disabled; user must enable in the AddOns list.

#### `## AllowLoadGameType:` / `## ExcludeLoadGameType:`

Restrict by game type or family (`forever`, `camelot`, `standard`, `mainline`, `classic`, …).

Forever-only pattern (pair Allow + Exclude — unrecognized Allow types can still pass on older clients):

```toc
## AllowLoadGameType: forever
## ExcludeLoadGameType: standard, classic
```

([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

Midnight/Forever also support inline **`Bootstrap`** filters that restrict a directive or file to the LoD bootstrap process ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)).

### SavedVariables

| Directive | Scope | Typical path |
| --- | --- | --- |
| `## SavedVariables:` | Account-wide | `WTF\Account\<Account>\SavedVariables\<AddOn>.lua` |
| `## SavedVariablesPerCharacter:` | Per character | `WTF\Account\<Account>\<Realm>\<Char>\SavedVariables\<AddOn>.lua` |

```toc
## SavedVariables: MyAddonDB
## SavedVariablesPerCharacter: MyAddonCharDB
```

Rules ([Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions); [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)):

- Persist **strings, booleans, numbers, tables** only — not functions, userdata, or coroutines.
- Default timing: TOC files run → SavedVariables load → **`ADDON_LOADED`**. Earliest safe read is inside `ADDON_LOADED` for your addon name.
- `## LoadSavedVariablesFirst: 1` (11.1.5+) loads SVs **before** scripts.
- Written on logout / disconnect / quit / `/reload`. Last mutation chance before write: **`PLAYER_LOGOUT`**.
- Prefer one account DB with nested profile keys unless you truly need separate per-character files.

Forever beta had a SavedVariables load bug fixed during **1.60.1** builds ([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)).

### AddonCompartmentFunc (Midnight & Forever)

Registers the addon in the minimap **addon compartment** dropdown. The click handler name is **required** for automatic registration ([TOC format — Addon compartment](https://warcraft.wiki.gg/wiki/TOC_format)):

```toc
## AddonCompartmentFunc: MyAddon_OnAddonCompartmentClick
## AddonCompartmentFuncOnEnter: MyAddon_OnAddonCompartmentEnter
## AddonCompartmentFuncOnLeave: MyAddon_OnAddonCompartmentLeave
```

Values are **global function names**:

```lua
function MyAddon_OnAddonCompartmentClick(addonName, buttonName)
  -- open options, toggle UI, etc.
end
```

Classic Era / Cata / Wrath Classic authors should not depend on compartment UX unless their build’s TOC docs confirm it.

### Other modern directives worth knowing

| Directive | Role |
| --- | --- |
| `## LoadSavedVariablesFirst:` | SV-before-scripts ordering |
| `## RegionalTextLocale` | Locale variable support (Midnight 12.1.7 and Forever) |

([TOC format](https://warcraft.wiki.gg/wiki/TOC_format))

## Load order

### Across addons

1. Blizzard native UI addons
2. Custom addons (default: **alphabetically**), altered by Dependencies / OptionalDeps / LoD

([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))

Do not rely on `!!!` folder-prefix hacks on modern clients; use Dependencies / OptionalDeps. Private 3.3.5 ecosystems still sometimes use prefix tricks.

### Within one addon

1. Files in **TOC order** (XML `Include` / `Script` expand inline)
2. SavedVariables (unless `LoadSavedVariablesFirst`)
3. `ADDON_LOADED`
4. Later login: `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD`

([AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process))

### Addon namespace across files

Each listed Lua file receives the same vararg namespace:

```lua
local addonName, ns = ...
ns.Foo = ns.Foo or {}
```

([Create a WoW AddOn in 15 Minutes — AddOn namespace](https://warcraft.wiki.gg/wiki/Create_a_WoW_AddOn_in_15_Minutes))

## File listing rules

**List**

- Every `.lua` / `.xml` the client must execute for a normal load
- Paths relative to the addon folder
- Load order = list order

**Do not list**

- Media (`*.tga`, `*.ogg`, fonts, …) — reference by path at runtime
- Nested addon folders pretending to be one package

**Example**

```toc
## Interface: 16001
## Title: My Addon

Libs\LibStub\LibStub.lua
Core.lua
Modules\Config.lua
Modules\Config.xml
```

## Forever-specific caveats

| Topic | Detail |
| --- | --- |
| Product | Official Battle.net Forever — not private “Forever” hosts |
| Folder | `_forever_` only (beta was `_classic_beta_`) |
| Interface | **`16001`**; verify with `GetBuildInfo()` |
| Flavor TOC | Prefer `AddOnName_Forever.toc`; Camelot alias exists |
| UI family | **Mainline** — Classic Era Interface/`11509` habits fail |
| APIs | Vast majority of Midnight **12.1.5** Mainline APIs; Forever 1.60.1 TOC features through ~12.1.5 |
| Project ID | `WOW_PROJECT_CAMELOT` (**18**); early beta wrongly reported Mainline `1` |
| Secrets | Same disarmament posture as Midnight — design around Blizzard systems where possible |
| Compartment | Supported (Mainline-family) |
| Data | Item/quest static DBs incomplete for Forever content — cache at runtime |
| Banking | No Warband bank; character bank tabs differ from Midnight |
| Day/night | e.g. `C_DateAndTime.IsDayTime`, `DIEL_CYCLE_CHANGED` |
| CurseForge | Community-cited Forever `gameVersionTypeId` **88568** |

Sources: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format); [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md); [stillsixty](https://www.stillsixty.com/addons); [azeroth.wiki forever-addons](https://azeroth.wiki/forever/guides/forever-addons).

### Runtime Forever check

```lua
local isForever = (WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18))
local toc = select(4, GetBuildInfo())
local tocLooksForever = toc and toc > 16000 and toc < 20000
```

([Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes); [Tautellini](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md))

### Private 3.3.5a contrast (not Forever)

| | Forever | Private 3.3.5a |
| --- | --- | --- |
| Host | Battle.net | Emulator / private client |
| Interface | `16001` | usually `30300` |
| Multi-TOC / comma Interface | Yes | Generally no |
| AddonCompartment / Category | Yes | No |
| API surface | Mainline 12.x-era | Wrath FrameXML |

## Author checklist

1. Correct product folder (`_forever_` for Forever).
2. Folder name matches TOC basename (or correct `_Forever` suffix).
3. `## Interface:` includes live `GetBuildInfo()` TOC (Forever: **`16001`**).
4. Lua/XML listed with `\` paths; no extra zip nesting.
5. Dependencies / OptionalDeps set if load order matters.
6. SavedVariables read only after `ADDON_LOADED`.
7. Enable at character select; treat “Load out of date” as a temporary bypass only.
8. Forever: Mainline APIs + secrets — do not ship Classic-only builds.

## See also

- [01 — Getting started](01-getting-started.md)
- [TOC format](https://warcraft.wiki.gg/wiki/TOC_format)
- [AddOn loading process](https://warcraft.wiki.gg/wiki/AddOn_loading_process)
- [Saving variables between game sessions](https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions)
- [Patch 1.60.1/API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)
- [foreverbase: How to install addons](https://foreverbase.org/en/addons/install/)
- [Tautellini forever-addon-development](https://github.com/Tautellini/TautelliniAddons/blob/main/docs/forever-addon-development.md)
