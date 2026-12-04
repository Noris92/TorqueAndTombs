# Torque & Tombs

Top-down vehicular action roguelite for **Godot 4.7** (GDScript). Drive an armed buggy through
procedurally connected tomb rooms, survive arena lockdowns, jump lava, smash crates for scrap,
then spend it in the Garage on weapons, engines, armor and tires.

## Open & play

1. Open Godot 4.7, click **Import**, and pick `project.godot` in this folder.
2. Press **F5** (Play). The game starts at the main menu.
3. Pick **Tutorial** first. It teaches every mechanic in about two minutes and ends in the Garage.

| Action        | Keyboard / Mouse | Gamepad       |
|---------------|------------------|---------------|
| Drive / brake | W / S (or arrows)| RT / LT       |
| Steer         | A / D            | Left stick    |
| Drift         | Space (hold while turning, release for a boost) | A |
| Nitro         | Shift            | X             |
| Fire rocket   | E / Right mouse  | RB            |
| Roof turret   | automatic        | automatic     |
| Shop          | Park in the bay, F in the bay, or Tab anywhere in the Garage | Y / Back |
| Pause         | Esc / P          | Start         |

## Game loop

- **Garage** (`scenes/garage/GarageHub.tscn`): drive into the yellow SHOP bay to open the shop. Drive into the
  START RUN teleporter to begin a run.
- **Dungeon** (`scenes/world/Dungeon.tscn`): a new random layout every run. You'll meet:
  - Start rooms
  - two kinds of maze rooms, with spike traps and roaming enemies
  - ambush rooms, which look like a maze room until you reach the centre, then lock you in with 1–2 waves
  - mine fields, an open hall with 20 half-buried bombs and roaming rammers. A bomb you drive over blinks for 0.25 s,
    then blows up: 25 damage and a hard shove for everything nearby, rammers included
  - lava platform rooms, with boost-pad jumps
  - arenas, where the doors lock and three waves attack
  - turret rooms (half of the arenas), where 4 wall turrets open fire, then 3 more turrets arrive with 2 rammers.
    The doors open once every turret is destroyed
  - treasure vaults
  - the boss room, where a Juggernaut guards the exit teleporter

  About half the runs have a wandering merchant on the second half of the path: park on the TRADE pad (or press F
  there) to repair 40 hull for 25 scrap, or buy Overcharge (+30% damage until the run ends) for 60 scrap.

  Most runs also have a loop: a two-room detour that leaves the main path and rejoins it, so there's more than one
  way through.
- **Rooms** are 56 m square. In the lava platform room, the jump lanes sit beside the doorways rather than in front
  of them.
- **Depth:** every successful run takes you one level deeper. Enemies gain +20% health, +15% damage, a little speed
  and a faster fire rate per level, and the waves themselves grow (see below). Enemy scrap grows +10% per level so
  upgrades stay reachable. The dungeon grows too: +1 room on the main path every 2 levels (up to +4) and +1 side
  branch every 3 levels (up to +2). Tune it under **Depth Scaling** on `DungeonGenerator` in `Dungeon.tscn`.
- **Random waves:** arenas roll 2–4 waves each time you enter. The count rises with depth. Each wave buys random
  enemies with a "threat budget" (rammer 2, fire caster 3, mortar buggy 5) that grows with the wave number and the
  depth. From depth 4, elite Juggernauts can join normal arenas; from depth 6, Pyre Archons and Siege Crawlers can
  too. Boss rooms roll random warm-up waves, and their final wave is always the boss with random escorts.
  Combat rooms also get harder the further they are along the path: up to +6 threat per wave at the exit.
- **Roaming enemies:** maze rooms and mine fields roll their own enemies every run from a smaller budget (5.5 threat,
  +1 per depth level, plus the same bonus near the exit). They spawn on random markers and only chase you within 25 m.
- **Minimap** (bottom right): rooms you've visited, the doors out of them and the unexplored rooms behind those
  doors. The exit room shows in red once you find it.
- **Score screen:** back in the garage after each run you get time, scrap, kills, rooms cleared, best combo, boss
  defeated and damage taken, plus a score and your best score. Faster and deeper runs score more.
- **Economy:** a normal run earns roughly 150–200 scrap, enough for one or two upgrades (tier 1 costs 50–180, and each
  tier costs 1.5× the last). Treasure vaults are rare side rooms (about one run in three) with gold crates and loose
  scrap worth about 130, i.e. an extra upgrade or two. Every other branch dead end swaps its crates for gold crates,
  so exploring a side branch always pays.
- **Gauntlet rooms** sit on straight stretches of the path. A 15 m lava or spike trench splits the room, and the only
  way across is the boost pad and ramp in front of the entry door. They're one-way, like the rest of the run.
- **Bosses:** each run's exit is guarded by one of three bosses at random, never the same one twice in a row:
  - the Juggernaut, a giant rammer
  - the Pyre Archon, a giant fire caster that fires 5-fireball fans
  - the Siege Crawler, a giant mortar buggy that drops 5-shell barrages around you
- **Combos:** drifts, air time (with a bonus for clean landings) and quick kills each add style points and +1 to the
  multiplier, up to x8. If you go 3.5 s without a new trick, the combo cashes in as scrap. Getting wrecked loses it.
  Combos only count during runs and the tutorial.
- **Crates** smash on contact without slowing you down. Each room fills a random 1–3 of its 6 crate spots every run
  (2–4 in the start room), so the crate layout changes from run to run.
  Plain crates have a 12% chance to drop a green repair kit (+20 hull). Kits stay on the floor until your hull
  is damaged, so the scrap magnet never wastes one.
- **Utility tab:** Scrap Magnet (2 tiers, pull range 7 → 19 → 31 m) and Scrap Vacuum (auto-collects every piece of
  scrap in the room you're in).
- **Targeting Computer** (shop, Weapons tab): the rocket pod swivels to fire wherever the mouse points, or the right
  stick on a gamepad.
- Reach the exit teleporter to bank your scrap and get a bonus. If you're wrecked you lose half of the scrap you found
  that run.
- Progress saves to `user://torque_tombs_save.json`. Use **Reset Save** in the main menu to start over.

## Folder layout

```
scripts/      All gameplay code (see docs/SETUP.md for what each script does)
scenes/       Generated scenes: player, enemies, projectiles, hazards, rooms, levels, UI
models/       Low-poly meshes (.tres), flat-shaded with vertex colors
materials/    Shared materials (vertex-color, metal, glow, lava, particles)
audio/        Placeholder synthesized sound effects (swap in real ones anytime)
data/         WeaponResource and UpgradeResource files (shop items live in data/upgrades/)
ui/           UI theme
tools/        The generator that built all of the above, plus playtest scripts
docs/         SETUP.md: script reference, node hierarchies, physics layers
```

## Credits

Third-party models in `models/itch/`:

| Asset | Author | Source | License |
|-------|--------|--------|---------|
| Turret Pack 01 (`turret_pack_01/`) | T Allen Studios | https://t-allen-studios.itch.io/turret-pack-01 | Free for personal and commercial use, credit not required |
| Low Poly Bomb (`low_poly_bomb/`) | Egideon | https://egideon.itch.io/low-poly-bomb | Free for personal and commercial use |
| Simple Medkit (`medkit/`) | pomarf | https://pomarf.itch.io/medkit | Free for any use, including commercial |
| Stylized low poly Explosive Barrel (`explosive_barrel/`, model and color map only) | The-Wild-Dodo | https://damindudesilva1gmailcom.itch.io/stylized-low-poly-explosive-barrel | CC0 |

## Editing

Everything is ordinary Godot content, so you can open any scene and change it in the editor:
- **Tune the buggy:** open `scenes/player/PlayerVehicle.tscn` and select the root. All the handling,
  drift, boost and air settings are in the Inspector. Base stats are in `scripts/autoload/PlayerData.gd`.
- **Add a shop item:** right-click `data/upgrades/`, choose New Resource, pick UpgradeResource, and fill it in. It appears in
  the shop automatically.
- **Change waves:** open a room in `scenes/world/rooms/`, select `WaveSpawner`, and edit `waves`.
- **New room:** duplicate a room scene. Keep the `Sockets/North|East|South|West` markers and their
  `Blocker` children at the edges of a 40 x 40 m footprint. Then add the scene to the `DungeonGenerator`
  in `Dungeon.tscn`.

## Regenerating (optional)

`tools/build.gd` recreates every model, scene and data file from code:

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tools/build.gd
```

**This overwrites** `scenes/`, `models/`, `materials/`, `audio/`, `data/` and `ui/`. Only use it if you'd
rather change the generator than the scenes. The headless playtest (77 checks) covers:
- a full dungeon run, the shop, death and the tutorial
- lava jumps and the gauntlets, wall-hopping and crate smashing
- combos, aimed rockets, the bosses and enemy pathfinding
- depth scaling, the score screen, the scrap magnet and vacuum, and treasure frequency

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tools/tests/run_tests.gd
```
