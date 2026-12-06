# Torque & Tombs: project contracts

How the pieces fit together, and the rules a new scene or script has to follow. Node trees, stats,
costs and input bindings are not repeated here: the scenes and resources are the source of truth.

## 1. Where things are defined

| What | Where |
|------|-------|
| Input bindings | Project Settings > Input Map |
| Physics layer names | Project Settings > Layer Names > 3D Physics |
| Scene paths for menu, garage, dungeon, tutorial | `scenes/autoload/GameManager.tscn` |
| Death penalty, depth scaling, score weights | `data/run_config.tres` |
| Combo tuning | `scenes/autoload/ComboTracker.tscn` |
| Buggy stats before upgrades | `data/player/base_stats.tres` |
| Handling, ramming | root of `scenes/player/PlayerVehicle.tscn` |
| Gravity, air control, landings | the `AirControl` node in `PlayerVehicle.tscn` |
| Respawn delay, safe ground, stuck reset | the `Respawn` node in `PlayerVehicle.tscn` |
| Blink while invulnerable, hiding during a respawn | the `VisualState` animations in `PlayerVehicle.tscn` |
| Drift: when it starts and ends, handling, charge, burst, spark colours | the `Drift` node in `PlayerVehicle.tscn` |
| Nitro: tank, refill delay, push | the `Boost` node in `PlayerVehicle.tscn` and its `RegenDelay` timer |
| Truck model and wheels | `scenes/player/TruckModel.tscn` |
| Weapons | `data/weapons/` |
| Weapon and upgrade part placement | mount nodes in `scenes/player/PlayerVehicle.tscn` |
| Upgrade part models | `scenes/upgrades/`, chosen by `visual_scene` on each shop item |
| Shop items | `data/upgrades/` (every file there appears in the shop) |
| Floor surfaces | `data/surfaces/` |
| UI look | `ui/ui_theme.tres` (type variations such as `TitleLabel`, `HintLabel`) |
| Shop, loadout and score rows | `ShopRow.tscn`, `ShopTab.tscn`, `LoadoutRow.tscn`, `RunSummary.tscn` in `scenes/ui/` |
| Where the buggy starts in the Garage and the tutorial | the `PlayerVehicle` node in each scene |
| Test scenes (run with F6) | `scenes/test/`, all inheriting `TestBase.tscn` |
| Starting states for test scenes | `data/scenarios/`, chosen on the test scene's `Scenario` node |

The autoloads are scenes, registered in this order: `PlayerData`, `GameManager`, `ComboTracker`.

Scenes and resources are edited in Godot. No script writes them.

## 2. Rules for scenes

- **-Z is forward.** Model the buggy, enemies, doors, sockets and boost pads facing -Z.
- Most scripts take their child nodes through exported references. Assign them in the Inspector;
  `tools/tests/scene_contract_test.gd` lists the ones that must not be empty.
- In an instanced scene, override only what differs. A copied value stops following the original.
- A shape that a script resizes at runtime needs **Local to Scene** (turret detection sphere,
  rocket and mortar blast spheres).
- Nodes on the buggy that only matter while driving belong to the group `gameplay_only`, so the main
  menu's display car can leave them out.
- Every damageable thing has `take_damage(amount: float, source: Node = null)`.

## 3. Physics layers

| # | Name               | Used by |
|---|--------------------|---------|
| 1 | World              | Floors, walls, ramps, door gates, socket blockers |
| 2 | Player             | PlayerVehicle |
| 3 | Enemies            | Enemies, training dummies |
| 4 | PlayerProjectiles  | Player bullets and rockets |
| 5 | EnemyProjectiles   | Enemy fireballs and shells |
| 6 | Triggers           | Room entrance triggers, lava, boost pads, spike areas, teleporters |
| 7 | Breakables         | Loot crates |

| Node | Layer | Mask |
|------|-------|------|
| PlayerVehicle | 2 | 1, 3 |
| Enemy (CharacterBody3D) | 3 | 1, 2, 3, 7 |
| TrainingDummy | 3 | none |
| LootCrate | 7 | 1, 3, 7 (its TouchArea: 2) |
| Player Bullet / Rocket | 4 | 1, 3, 7 |
| Rocket's SplashArea | none | 3, 7 |
| Enemy projectile | 5 | 1, 2 |
| Enemy shell's SplashArea | none | 2 |
| Turret DetectionArea (keep Monitorable on, or it misses static dummies) | none | 3, 7 |
| EntranceTrigger, ShopZone, Teleporter, BoostPad | 6 | 2 |
| LavaPit, spike HurtArea | 6 | 2, 3 |

## 4. Groups

Added by scripts: `player`, `enemies`, `breakable`, `unsafe_ground` (LavaPit).

`unsafe_ground` marks where the buggy must never be put back after a respawn. It works on two kinds
of node:
- a floor body the buggy stands on (pit floors);
- a hazard `Area3D` on the Triggers layer (lava, the spike trap's `HurtArea`). The buggy's
  `HazardSensor` box reaches about 1 m past the buggy, so points next to a hazard are refused too.

Give every new hazard one of the two, or the buggy can respawn on it.

Set in scenes: `gameplay_only`, and `unsafe_ground` on pit floors and on the spike trap's `HurtArea`.

## 5. Rooms

- Rooms are 56 x 56 m, centred on their origin, matching `cell_size` on the DungeonGenerator.
- `Sockets/North|East|South|West` are Marker3D nodes on the room edges with -Z pointing out. Each has
  a `Blocker` wall plug that the generator removes on connected sides.
- A room needs a `NavigationRegion3D` with a baked mesh, and an `EntranceTrigger` area.
- Arena and exit rooms have a `WaveSpawner`; exit rooms also have a Teleporter.

## 6. How the pieces talk

- **PlayerData** holds stats, health and scrap. It emits `health_changed`, `scrap_changed`,
  `stats_changed` and `player_died`.
- **GameManager** handles scene flow. A run starts at a NEW_RUN teleporter (Garage) and ends at a
  GARAGE teleporter (exit room) or when you die.
- **ArenaRoom**: entering locks the doors and starts the WaveSpawner. `all_waves_completed` unlocks
  the doors, drops scrap and crates and marks the room cleared.
- **ShopUI**: buying checks the cost, then `PlayerData.apply_upgrade()` deducts scrap, adds the stat
  modifier, equips the weapon and saves. **GarageHub** then calls
  `PlayerVehicle.refresh_attachments()`, which reloads the weapons and attaches the new meshes.
- The save file is `user://torque_tombs_save.json`. Settings are in `user://settings.cfg`. The test and screenshot
  runners point `PlayerData.save_path` at their own files.

## 7. Adding things

- **Upgrade:** new UpgradeResource in `data/upgrades/`. A new stat goes in
  `scripts/resources/PlayerStats.gd`, gets a variable of the same name on `PlayerData`, and a value in
  `data/player/base_stats.tres`.
- **Upgrade part:** make a scene in `scenes/upgrades/` and set it as `visual_scene` on the shop item,
  with `visual_attach_point` naming a node under `VisualRoot/Mounts`. A new point needs an
  `UpgradePreview` child (`scripts/player/UpgradePreview.gd`) to show up in the editor.
- **Truck model:** make a scene like `TruckModel.tscn` (root uses `VehicleModel.gd`) and swap the
  `Model` node in `PlayerVehicle.tscn`, then point the `model` reference at it.
- **Surface:** new SurfaceProfile in `data/surfaces/`; set the metadata `surface` on a floor body to
  the file name.

## 8. Tuning tips

- The buggy feels floaty: raise **Gravity Multiplier** on the buggy's `AirControl` node.
- Drifts are too slidey: lower `drift_factor` or raise `grip` in `base_stats.tres`.
- You can't clear the lava gap: raise the BoostPad's `boost_speed`, or give it a small `vertical_speed`.
- Enemies stand still: bake the room's NavigationRegion3D. Without a mesh they drive straight at you.
- The turret ignores enemies: check that the DetectionArea mask includes layer 3.
