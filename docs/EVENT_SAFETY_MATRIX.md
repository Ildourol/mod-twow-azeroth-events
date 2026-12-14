# Event Safety Matrix and Lifecycle Classification

This matrix is derived from a read-only audit of `tortoise-wow` (`1181dev` at `a4972d9a8e4e6a6233cf7292becb6997e3335aa5`, source-compatible with `origin/main` at `48cb227f2cb698920dc2f60eeadd6546243eb75e`). Policy is enforced server-side in [EventCatalogue.cpp](../src/EventCatalogue.cpp) using runtime row checks (`isValid()`, `disabled`, `hardcoded`, `requiredPhase`) plus the verified stock classification table.

## 1. Stock support counts

| Category | Total | Start/stop candidates | Restart candidates |
| --- | ---: | ---: | ---: |
| A - standard candidate | 5 | 4 | 1 |
| B - special, coordinated, or reward-coupled | 33 | 0 | 0 |
| C - protected progression | 26 | 0 | 0 |
| D - internal or dependent | 29 | 0 | 0 |
| E - unverified or unsupported | 4 | 0 | 0 |
| **Total** | **97** | **4** | **1** |

## 2. Reviewed management policy

- Midsummer Fire Festival (`1`), Children's Week (`10`), Harvest Festival (`11`), and Hallow's End (`12`) support opted-in native start/stop on matching rows. The strict review checks exact metadata, effective native enablement, phase and hardcoded flags, and absence of a registered `GameEventScript` handler. Realm operators must audit custom DB and Lua overrides.
- Children's Week (`10`) is the sole restart candidate. It has two native quest-availability associations and zero event-owned creature, game object, mail, or creature data changes in the stock audit. `UpdateEventQuests` changes availability and preserves completed quests. Restart is a separate opt-in and requires a presently active event.
- Harvest Festival (`11`) includes lootable harvest food objects in the stock template join. Midsummer Fire Festival and Hallow's End also have event-owned spawn and reward interactions. Direct restart is unavailable for all three. Lunar Festival (`7`) remains unreviewed and disabled in the stock data.
- Gift and egg sub-schedules, fishing loot cycles, and daily world cycles are inspect-only. Coordinated Battleground Call to Arms weekends are inspect-only to preserve their native rotation. Arena chest/boss events are inspect-only because doing an independent stop and start could reproduce the risky start-spell behavior of a restart.

The native lifecycle calls leave the loaded schedule untouched. State and outcomes are checked on the world thread and the native scheduler can supersede an operation. See [event lifecycle](EVENT_LIFECYCLE.md) for confirmation semantics and caveats.

## 3. Hardcoded, progression, and dependent systems

| System | Event IDs | C++ Handler / Script | Persistence (`variables`) | Why Inspect-Only |
| --- | --- | --- | --- | --- |
| **Elemental Invasion** | `13` (parent, disabled), `68-75` (children) | `ElementalInvasion` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L18-L162)) | `VAR_INVAS_TIMER`, `VAR_FIRE/AIR/EARTH/WATER`, `VAR_DELAY_*`, `VAR_FIRE/AIR/EARTH/WATER_KILLS` | `13` disabled by `20260905183441_world.sql`; `Update()` drives `68-75` and resets `creature_respawn`. |
| **Leprithus / Moonbrook** | `150`, `151` | `Leprithus`, `Moonbrook` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L168-L246)) | None | `Update()` enforces local hour windows (`>=22\|\|<=9` and `9<h<21`) every tick. |
| **Dragons of Nightmare** | `66` | `DragonsOfNightmare` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L252-L410)) | `VAR_RESP_TIME`, `VAR_REQ_UPDATE`, `VAR_PERM_1..4` | `required_phase=1`; `Update()` manages world boss respawn timers & permutations. |
| **Darkmoon Faire** | `4`, `5` (parents), `23`, `24` (TODO children) | `DarkmoonFaire` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L416-L461)) | None | `Update()` switches weekly (`weekOfTheYear % 2`) and Wednesday setup (`tm_wday == 3`). |
| **Fireworks & Goblets** | `6`, `39` (children); `34, 38, 41, 42` (triggers) | `FireworksShow`, `ToastingGoblets` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L467-L568)) | None | `6` and `39` depend on `34, 38, 41, 42` being active and nighttime hour/minute. |
| **Scourge Invasion** | `17` (parent, disabled), `80, 81, 129, 130` (subs) | `ScourgeInvasionEvent` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L570-L841)) | `VARIABLE_NAXX_ATTACK_*`, `VARIABLE_SI_*_REMAINING` | `required_phase=3`; `Disable()` deletes necropolis/shards & resets attack timers. |
| **AQ War Effort & Gate** | `84` (master), `22, 52-65, 83, 85, 86` | `WarEffortEvent` ([HardcodedEvents.cpp](../../tortoise-wow/src/game/HardcodedEvents.cpp#L1131-L1541)) | `VAR_WE_STAGE`, `VAR_WE_GONG_TIME`, `VAR_WE_HIVE_REWARD`, etc. | Permanent realm progression; `required_phase=2` (except `83` phase 0). |
| **Edge of Madness (ZG)** | `29, 30, 31, 32` | [instance_zulgurub.cpp](../../tortoise-wow/src/scripts/dungeons/zulgurub/instance_zulgurub.cpp#L48-L57) | None | Instance script calls `StartEvent(29, true)` and `EnableEvent(30..32, false, false)`. |
| **Love is in the Air** | `8` (parent, disabled), `110-115` (winners, disabled) | [random_scripts_0.cpp](../../tortoise-wow/src/scripts/miscellaneous/random_scripts_0.cpp#L2352-L2489) | `VAR_KWEE_*` | `8` is `disabled=1`; script enables/disables `110-115`. |
| **Fishing Extravaganza** | `15` (parent), `14, 40` (coordinated) | [random_scripts_0.cpp](../../tortoise-wow/src/scripts/miscellaneous/random_scripts_0.cpp#L1626) | None | Three-stage coordinated schedule (`14` announce -> `40` crew -> `15` tournament). |
| **Silithus PvP** | `103` | `GameEventMgr::UpdateSilithusPVP` ([GameEventMgr.cpp](../../tortoise-wow/src/game/GameEventMgr.cpp#L1041-L1080)) | None | Callers in `OutdoorPvPSI.cpp:114,135` are commented out. |
| **Patch Content Gates** | `156, 158, 159, 160, 163, 164` | DB schedule (`occ=1, len=2`) | None | One-way patch/content unlocks (`158, 164` phase 2; `163` phase 1; `164` has 260 quests). |
| **Unverified / Stubs** | `25, 33, 161, 162` | None (`161` has `event_mirage_raceway.cpp`) | None | Placeholders (`25, 33`) or `hardcoded=1` with `length=9999999999` (`161, 162`). |

---

## 4. Complete Safety Matrix (All 97 Events)

| ID | Description | Cat | Start | Stop | Restart | Restriction Reason (when blocked) | Dependency / Lifecycle Notes |
| ---: | --- | :---: | :---: | :---: | :---: | --- | --- |
| 1 | Midsummer Fire Festival | A | Yes | Yes | No | Restart unverified for spawn and reward behavior. | Standard holiday (`hol=341`, +115 cre, +1111 GO). |
| 2 | Feast of Winter Veil | B | No | No | No | Gift sub-schedule has its own calendar. | Standard holiday (`hol=141`, +129 cre, `cd=5` models, +1058 GO); family parent of `21`. |
| 4 | Darkmoon Faire (Elwynn) | B | No | No | No | Hardcoded world event handler | `DarkmoonFaire` `WorldEvent`; parent of `23`; conflicts with `5`. |
| 5 | Darkmoon Faire (Mulgore) | B | No | No | No | Hardcoded world event handler | `DarkmoonFaire` `WorldEvent`; parent of `24`; conflicts with `4`. |
| 6 | Fireworks | B | No | No | No | Hardcoded world event handler | `FireworksShow` `WorldEvent`; driven by `34, 38, 41, 42`. |
| 7 | Lunar Festival | A | No | No | No | Disabled in world database | `disabled=1` in DB; do not auto-enable. |
| 8 | Love is in the Air | B | No | No | No | Disabled in world database | `disabled=1` in DB; parent of `110-115`. |
| 9 | Noblegarden | B | No | No | No | Separate Noblegarden calendar controls the spawn row. | Standard holiday (`hol=181`, 0 spawns; paired with `28`). |
| 10 | Children's Week | A | Yes | Yes | Yes | No restrictions beyond permissions and opt-in config. | Standard holiday (`hol=201`, 2 quests). |
| 11 | Harvest Festival | A | Yes | Yes | No | Restart unverified for spawn and reward behavior. | Standard holiday (`hol=321`, +26 cre, +157 GO). |
| 12 | Hallow's End | A | Yes | Yes | No | Restart unverified for spawn and reward behavior. | Standard holiday (`hol=324`, +9 cre, +2114 GO, 15 quests). |
| 13 | Elemental Invasion | B | No | No | No | Disabled in world database | Disabled by `20260905183441_world.sql`; parent of `68-75`. |
| 14 | Stranglethorn Fishing Extravaganza: Announce | B | No | No | No | Script-coupled lifecycle | Coordinated with `15` and `40`. |
| 15 | Stranglethorn Fishing Extravaganza: Tournament | B | No | No | No | Script-coupled lifecycle | Checked by `random_scripts_0.cpp:1626`; parent of `14, 40`. |
| 16 | Gurubashi Arena Booty Run | B | No | No | No | Native start cast can recreate the arena chest. | Start/stop and restart are blocked because reactivation can fire the native start spell again. |
| 17 | Scourge Invasion | C | No | No | No | Disabled / phase 3 / progression | `hardcoded=1`, `disabled=1`, `required_phase=3`; parent of `80,81,129,130`. |
| 18 | Call to arms: Alterac Valley | B | No | No | No | Battleground bonuses are coupled to a shared rotation. | Sets `HOLIDAY_CALL_TO_ARMS_AV` (`BattleGroundMgr.cpp`). |
| 19 | Call to Arms: Warsong Gulch | B | No | No | No | Battleground bonuses are coupled to a shared rotation. | Sets `HOLIDAY_CALL_TO_ARMS_WS` (`BattleGroundMgr.cpp`). |
| 20 | Call to Arms: Arathi Basin | B | No | No | No | Battleground bonuses are coupled to a shared rotation. | Sets `HOLIDAY_CALL_TO_ARMS_AB` (`BattleGroundMgr.cpp`). |
| 21 | Feast of Winter Veil: Gifts | D | No | No | No | Dependent schedule or internal world cycle. | Independent DB sub-schedule of `2` (+10 GO, 2 quests). |
| 22 | AQ War Effort (NPC & GO 'Initial') | C | No | No | No | Hardcoded / phase 2 / progression | Controlled by `84` (`WarEffortEvent`). |
| 23 | Darkmoon Faire Building (Elwynn) (TODO) | D | No | No | No | Hardcoded / dependent child | Controlled by `4` (`DarkmoonFaire`). |
| 24 | Darkmoon Faire Building (Mulgore) (TODO) | D | No | No | No | Hardcoded / dependent child | Controlled by `5` (`DarkmoonFaire`). |
| 25 | Call to arms | E | No | No | No | Unverified / unsupported | Placeholder (`len=1`, 0 spawns/quests/holiday). |
| 27 | Night | D | No | No | No | Dependent schedule or internal world cycle. | Daily 12h cycle (`cd=10` equipment swaps only). |
| 28 | Noblegarden | D | No | No | No | Dependent schedule or internal world cycle. | +186 GO (`hol=0`; child of `9`). |
| 29 | Edge of Madness, Gri'lek | B | No | No | No | Script-coupled lifecycle | Managed by `instance_zulgurub.cpp`. |
| 30 | Edge of Madness, Hazza'rah | B | No | No | No | Script-coupled lifecycle | Managed by `instance_zulgurub.cpp`. |
| 31 | Edge of Madness, Renataki | B | No | No | No | Script-coupled lifecycle | Managed by `instance_zulgurub.cpp`. |
| 32 | Edge of Madness, Wushoolay | B | No | No | No | Script-coupled lifecycle | Managed by `instance_zulgurub.cpp`. |
| 33 | Arena Tournament | E | No | No | No | Unverified / unsupported | Unconfigured (`0000-00-00`, 0 spawns/quests). |
| 34 | New Year's Eve | B | No | No | No | Script-coupled lifecycle | Triggers `FireworksShow` (`6`) and `ToastingGoblets` (`39`). |
| 35 | The Maul: Mushgog | B | No | No | No | Native start cast can recreate the arena boss. | Start/stop and restart are blocked because reactivation can fire the native start spell again. |
| 36 | The Maul: Skarr the Unbreakable | B | No | No | No | Native start cast can recreate the arena boss. | Start/stop and restart are blocked because reactivation can fire the native start spell again. |
| 37 | The Maul: Razza | B | No | No | No | Native start cast can recreate the arena boss. | Start/stop and restart are blocked because reactivation can fire the native start spell again. |
| 38 | Chinese New Year | B | No | No | No | Script-coupled lifecycle | Triggers `FireworksShow` (`6`) and `ToastingGoblets` (`39`). |
| 39 | Post Firework Toasting Goblets | D | No | No | No | Hardcoded / dependent sub-event | `hardcoded=1`; triggered by `34` and `38`. |
| 40 | Stranglethorn Fishing Extravaganza: The Crew | B | No | No | No | Script-coupled lifecycle | Coordinated with `14` and `15`. |
| 41 | July 4th Fireworks Spectacular (US Only) | B | No | No | No | Script-coupled lifecycle | Triggers `FireworksShow` (`6`). |
| 42 | September 30th Peon Day (EU Only) | B | No | No | No | Script-coupled lifecycle | Triggers `FireworksShow` (`6`). |
| 45 | Fishing: summer period (for Raw Summer Bass) | D | No | No | No | Dependent schedule or internal world cycle. | Seasonal fishing loot condition (`cond=34`). |
| 46 | Fishing: winter period (for Winter Squid) | D | No | No | No | Dependent schedule or internal world cycle. | Seasonal fishing loot condition (`cond=35`). |
| 47 | Fishing: Sunscale Cycle | D | No | No | No | Dependent schedule or internal world cycle. | Daily fishing cycle (`occ=1440, len=1080`). |
| 48 | Fishing: Nightfin Cycle | D | No | No | No | Dependent schedule or internal world cycle. | Daily fishing cycle (`occ=1440, len=1080`). |
| 49 | Pyrewood Village Night | D | No | No | No | Dependent schedule or internal world cycle. | Daily 8h night transformation (`cd=49` entry swaps only). |
| 50 | Call to Arms: Blood Ring | B | No | No | No | Battleground bonuses are coupled to a shared rotation. | Sets `HOLIDAY_CALL_TO_ARMS_BR` (`BattleGroundMgr.cpp`, Turtle). |
| 51 | Call to Arms: Sunnyglade | B | No | No | No | Battleground bonuses are coupled to a shared rotation. | Sets `HOLIDAY_CALL_TO_ARMS_SV` (`BattleGroundMgr.cpp`, Turtle). |
| 52 | AQ War Effort (NPC Reput 'Only War Effort') | C | No | No | No | Hardcoded / phase 2 / progression | Controlled by `84`. |
| 53 | AQ War Effort (NPC Reput Named 'Officer') | C | No | No | No | Hardcoded / phase 2 / progression | Controlled by `84`. |
| 54 | AQ War Troop Silithus (NPC & GO) DAY 1 | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 55 | AQ War Troop Silithus (NPC & GO) DAY 2 | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 56 | AQ War Troop Silithus (NPC & GO) DAY 3 | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 57 | AQ War Troop Silithus (NPC & GO) DAY 4 | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 58 | AQ War Troop Silithus (NPC & GO) DAY 5 | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 59 | AQ War Effort (Cenarion Hold attack) | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 60 | AQ War Troop Silithus 3 (NPC & GO) | C | No | No | No | Hardcoded / phase 2 / progression | Controlled by `84`. |
| 61 | AQ War Final Battle (NPC) | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 62 | AQ War - Secrets of the Colossus Ashi | C | No | No | No | Disabled / phase 2 / progression | Controlled by `84`. |
| 63 | AQ War - Secrets of the Colossus Regal | C | No | No | No | Disabled / phase 2 / progression | Controlled by `84`. |
| 64 | AQ War - Secrets of the Colossus Zora | C | No | No | No | Disabled / phase 2 / progression | Controlled by `84`. |
| 65 | AQ War - Spawn of Crystals | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 66 | Dragons of Nightmare Spawn | B | No | No | No | Hardcoded / phase 1 | `DragonsOfNightmare` `WorldEvent`; manages world boss respawn. |
| 68 | Elemental Invasion: Fire (Un'goro Crater) | D | No | No | No | Hardcoded / dependent child | Child of `13` (`ElementalInvasion`). |
| 69 | Elemental Invasion: Air (Silithus) | D | No | No | No | Hardcoded / dependent child | Child of `13` (`ElementalInvasion`). |
| 70 | Elemental Invasion: Earth (Azshara) | D | No | No | No | Hardcoded / dependent child | Child of `13` (`ElementalInvasion`). |
| 71 | Elemental Invasion: Water (Winterspring) | D | No | No | No | Hardcoded / dependent child | Child of `13` (`ElementalInvasion`). |
| 72 | Elemental Invasion: Baron Charr (Un'goro Crater) | D | No | No | No | Hardcoded / dependent child | Boss child of `13` (`ElementalInvasion`). |
| 73 | Elemental Invasion: The Windreaver (Silithus) | D | No | No | No | Hardcoded / dependent child | Boss child of `13` (`ElementalInvasion`). |
| 74 | Elemental Invasion: Avalanchion (Azshara) | D | No | No | No | Hardcoded / dependent child | Boss child of `13` (`ElementalInvasion`). |
| 75 | Elemental Invasion: Princess Tempestria (Winterspring) | D | No | No | No | Hardcoded / dependent child | Boss child of `13` (`ElementalInvasion`). |
| 78 | Hourly Bells | B | No | No | No | Script-driven technical cycle with expired stock date range. | `gameobject_scripts.cpp:390` (+39 GO); `end_time` 2025-01-01 in DB. |
| 80 | Scourge Invasion - Skeleton spawn / Quest activation lvl 9-11 | D | No | No | No | Phase 3 / dependent child | Child of `17` (`ScourgeInvasionEvent`). |
| 81 | Scourge Invasion - Boss in instance activation | D | No | No | No | Phase 3 / dependent child | Child of `17` (`ScourgeInvasionEvent`). |
| 83 | AQ Gate | C | No | No | No | Protected progression | Controlled by `84` (`WarEffortEvent`). |
| 84 | AQ War Effort (master event) | C | No | No | No | Hardcoded / phase 2 / progression | Master `WorldEvent` for AQ War Effort. |
| 85 | AQ War Effort (gong) | C | No | No | No | Disabled / hardcoded / phase 2 | Controlled by `84`. |
| 86 | AQ War Effort (post-event) | C | No | No | No | Hardcoded / phase 2 / progression | Controlled by `84` (+30 quests). |
| 103 | Event PVP Silithus | B | No | No | No | Script-coupled lifecycle | `GameEventMgr::UpdateSilithusPVP` (callers commented out). |
| 110 | Love is in the Air - Popularity Contest Winner: Darnassus | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 111 | Love is in the Air - Popularity Contest Winner: Ironforge | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 112 | Love is in the Air - Popularity Contest Winner: Stormwind | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 113 | Love is in the Air - Popularity Contest Winner: Orgrimmar | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 114 | Love is in the Air - Popularity Contest Winner: Thunder Bluff | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 115 | Love is in the Air - Popularity Contest Winner: Undercity | D | No | No | No | Disabled / dependent child | `disabled=1`; child of `8`. |
| 129 | Scourge Invasion - Phase 2 - Invasion Stormwind | D | No | No | No | Phase 3 / dependent child | Child of `17` (`ScourgeInvasionEvent`). |
| 130 | Scourge Invasion - Phase 2 - Invasion Undercity | D | No | No | No | Phase 3 / dependent child | Child of `17` (`ScourgeInvasionEvent`). |
| 150 | Leprithus Spawn (Westfall) | B | No | No | No | Hardcoded world event handler | `Leprithus::Update()` time-of-day driven (`22:00-09:59`). |
| 151 | Fleshrippers Spawn (Westfall, Moonbrook) | B | No | No | No | Hardcoded world event handler | `Moonbrook::Update()` time-of-day driven (`10:00-20:59`). |
| 152 | Southshore Assassins | B | No | No | No | Periodic encounter spawn. Reset and reward behavior remain unverified. | Repeatable daily (`occ=1440, len=60`, +1 cre). |
| 156 | DM release : Recipes and misc item | C | No | No | No | Protected progression | Patch-content gate (`occ=1, len=2`). |
| 158 | 1.10 Patch : Recipes | C | No | No | No | Phase 2 / progression | One-way patch unlock (`occ=1, len=2`). |
| 159 | DM Release : Cloth turning NPC | C | No | No | No | Protected progression | Patch-content gate (`occ=1, len=2`, +8 cre). |
| 160 | 1.10 Patch : t0.5 Quest Chain | C | No | No | No | Protected progression | Patch-content gate (`occ=1, len=2`, +2 cre). |
| 161 | Mirage Race | E | No | No | No | Hardcoded / unverified | `hardcoded=1`, `len=9999999999` (> `UINT32_MAX`), Turtle (`event_mirage_raceway.cpp`). |
| 162 | Uldum Boss | E | No | No | No | Hardcoded / unverified | `hardcoded=1`, `len=9999999999` (> `UINT32_MAX`), no `WorldEvent` class. |
| 163 | 1.6 Patch: BWL Attunement | C | No | No | No | Phase 1 / progression | One-way patch unlock (`occ=1, len=2`). |
| 164 | 1.9 Patch: Quests | C | No | No | No | Phase 2 / progression | One-way patch unlock (`occ=1, len=2`, 260 quests). |
