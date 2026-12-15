# THE CURE: WASTE PROCESSOR

> *"One man's garbage is another man's last hope."*

A first-person incremental horror simulator built in **Godot 4.3** (GDScript, Forward+).
They threw you down **Disposal Chute 9** with the rest of the medical waste. You survived the
fall. Now you live in **The Pit**, a pitch-dark underground dump lit by failing, flickering
lamps. You dig through the junk, feed the finds to a giant rusting grinder, and grow the
operation into an automated waste-processing empire, all while looking for the one syringe
that could end a worldwide infection.

This first version has **one playable zone**, Site 9 (The Pit), a single enclosed cavern:
- the landing mound under the chute, where new loads crash down
- junk dunes with the waste piles
- a steel **processing platform** in the middle with everything you need (grinder, storage,
  terminal, generator, sorting table, test-subject cell, maintenance office)
- a catwalk north through a concrete wall into the **Restricted Cell**

| | |
| --- | --- |
| ![Spawn](docs/01_spawn_grinder.png) | ![Pile](docs/03_pile.png) |
| ![Landfill](docs/03b_landfill.png) | ![Test subject](docs/03c_test_subject.png) |
| ![Chute](docs/03d_chute.png) | ![Platform](docs/03e_platform.png) |
| ![Inspect](docs/04_inspect.png) | ![Late game](docs/06_late_game.png) |
| ![Restricted gate](docs/07_restricted_gate.png) | ![Restricted cell](docs/08_restricted_cell.png) |

---

## Running it

1. Install **Godot 4.3 or newer** (standard build; .NET is not needed): https://godotengine.org/download
2. Open Godot, choose **Import**, and select this folder's `project.godot`.
3. Press **F5** (Run Project).

From the command line:

```bash
godot --path .
```

The game has **no art or audio files**. All meshes, textures and sounds are generated at
runtime, so the repo is pure code.

### Controls

| Key | Action |
| --- | --- |
| WASD | Walk |
| Shift | Sprint (uses stamina) |
| Mouse | Look |
| **E** / Left click | Interact. **Hold** to search piles, clear jams and restart generators |
| Tab / I | Inventory (inspect or drop items) |
| F | Flashlight |
| Esc | Pause menu (volume, sensitivity, save, wipe) |

---

## The loop

1. **Search** a garbage pile (hold E). Finds pop out as physical objects.
2. **Pick them up.** Each item has a weight, and your carrying capacity is limited.
3. **Carry** them to the grinder intake and press E to dump your bag.
4. The grinder **processes** each item in a processing chamber, and money comes out.
5. **Upgrade** at the physical terminal. There are 31 upgrade lines with **489 tiers** in total,
   across Scavenging, Processing, Infrastructure and Automation.
6. **Automate** with conveyors, sorters, intake chutes and hired workers.
7. **Unlock the north gate** and dig in the Restricted Cell for the cure.

### Progression highlights

- **Collection gear** goes from bare hands to a garbage bag, a heavy sack, a shopping cart, a
  hospital gurney and finally an industrial hauler. Each tier is visible in your hands or in
  front of you.
- **Grinder**: motor speed, blade value (×2 every 10 levels), hopper size, and up to 8
  **processing chambers** that bolt onto the machine where you can see them.
- **Power**: chambers and machines draw kW. Generators appear in the power shed as you buy
  them. A power shortfall slows everything down.
- **Workers** are visible people in hazmat suits:
  - **Collectors** search piles and haul finds to storage. Anything rare is set aside on the
    ground for you to inspect.
  - **Loaders** carry stock from storage into the grinder.
  - **Sorters** work the sorting table.
  - **Mechanics** clear jams and restart the generators.
- **Random events** happen every 1–2 minutes:
  - a waste load crashing down the chute (a fresh pile on the mound, all piles topped up)
  - a wrecked truck dropped down the chute
  - a sealed rare crate
  - grinder breakdowns
  - power outages
  - a mysterious package
  - a discovery surge
  - an old research container
- **Serum testing**: unlabeled syringes (amber, blue, red, black, violet, milky, gold,
  teal) turn up in the piles. You don't know what one does until you inject it into
  **Subject 0417** in the observation cell next to the site office (hold E). Outcomes:
  - research payouts
  - sedation
  - healing
  - lethal toxins (the subject can die; a replacement arrives after a while)
  - mutations
  - a whispered lore document
  - a 3-minute ×2 value buff

  Once a colour has been tested, it is identified and logged under RECORDS → SERUM TEST LOG.
  Untested syringes never go into the grinder.
- **Lore**: 12 classified documents tell the story of HB-9. Each one you recover strengthens
  the **Cure Signal**.
- **The Cure** can only drop for *you* (not for workers), only in the Restricted Cell, and only
  after you have recovered at least 3 documents. It is extremely rare at first, and the odds
  grow with documents read, detection gear and the number of restricted searches.
  - It looks exactly like the **Glowing Syringes** of the degraded HB-9 batch. Those pay out
    well and strengthen the cure signal, but they aren't the cure.
  - The only way to know is to test it on the subject. When the subject recovers, the ending
    plays.
- **Everything is walkable**: the floor is a heightmap of compacted junk with a trimesh
  collider, and more than 600 big props (wrecked cars, fridges, vending machines, hospital
  beds, server racks, shipping containers, mattresses, stacked crates) are solid. Some lie
  toppled and some are stacked, so you can climb over them. Piles have dome colliders you can
  walk up.
- **The landfill is made of objects**: every pile is a heap of hundreds of individual props,
  and the floor is carpeted with thousands more. The props are boxes, biohazard and bin bags,
  sharps bins, waste tubs, bottle crates, pallets, tires, gas cylinders, monitors, drums,
  scrubs and jugs. Searching takes objects off the top of a pile, and it rebuilds as it
  refills. See `util/junk_kit.gd`; everything is drawn through MultiMesh, so it stays fast.
- **Decontamination Protocol (New Game+)** becomes available after $1M lifetime earnings or
  after finding the cure. It resets the run for permanent **HOPE**:
  - each point of HOPE gives +10% value and +5% search speed
  - each cure you recover doubles all value

### No offline progression

Nothing happens while the game is closed. The save file (`user://thecure_save.json`)
stores progress only. It holds no timestamps, and nothing is ever computed from real time
that passed while you were away. Machines and workers advance only inside `_process`, and they
also stop while the pause menu is open.

---

## Project layout

```
project.godot
scenes/main.tscn              # a single Node3D running world.gd
scripts/
  autoload/game.gd            # "Game": state, economy, loot rolls, cure odds, prestige, save/load
  autoload/sfx.gd             # "Sfx": procedural audio synthesis (ambience, machinery, one-shots)
  data/item_db.gd             # material catalogue (weight, value, rarity, category, description)
  data/upgrade_db.gd          # upgrade catalogue + compute_stats()
  data/lore_db.gd             # research notes and ending text
  util/mesh_factory.gd        # "MF": procedural meshes, materials, noise textures
  util/junk_kit.gd            # junk prop kit (one merged mesh per kind) + MultiMesh builder
  data/serum_db.gd            # what each syringe does to the test subject
  world/test_subject.gd       # observation cell, Subject 0417, injections and reactions
  world/world.gd              # builds The Pit: cavern, junk terrain, chute, platform, props, lamps; navmesh; autosave
  world/garbage_pile.gd       # searchable piles (deplete and refill while playing)
  world/search_container.gd   # event containers (truck, crate, research container, package)
  world/loose_item.gd         # physical items (RigidBody3D)
  world/grinder.gd            # the grinder: hopper queue, chambers, visuals, jams
  world/grinder_panel.gd      # live status panel / jam clearing
  world/storage_bin.gd, conveyor.gd, terminal.gd, generator_shed.gd, north_gate.gd
  player/player.gd            # first-person controller, hands, carts, interaction, inspection
  workers/worker.gd, worker_manager.gd
  systems/events.gd           # random event director
  ui/ui.gd                    # HUD, inventory, terminal UI, inspect, pause, title, ending
tests/
  smoke_test.tscn             # headless end-to-end gameplay test
  screenshots.tscn            # renders in-game screenshots
```

### Extending

- **New material**: add an entry to `ItemDB.ITEMS`. Loot tables, the inventory, records and the
  grinder all pick it up automatically. Use `tier` to restrict it to a zone.
- **New upgrade**: add an entry to `UpgradeDB.UPGRADES`, give it a line in `effect_text()` and
  read it in `compute_stats()`.
- **New event**: add it to `EventDirector.EVENTS` and handle it in `trigger()`.
- **New zone**: piles and containers take a `tier`. The world builder is split per area, so a
  second zone can be added as another builder section with its own tier.
- **Interactables**: any node with `interact_prompt(player)`, `interact_hold_time(player)`
  and `interact(player)` works automatically. A hold time of 0 is instant, > 0 means hold,
  and < 0 shows the prompt only.

### Tests

```bash
godot --headless --path . res://tests/smoke_test.tscn
```

The smoke test drives the real game:

- search, pick up, weight limits and grinding
- buying all 489 upgrade tiers
- automation earning money
- every random event, with mechanics recovering from them
- the north gate
- the cure odds and the ending
- the save/load roundtrip
