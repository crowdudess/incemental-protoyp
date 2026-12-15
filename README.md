# THE CURE: WASTE PROCESSOR

> *"One man's garbage is another man's last hope."*

A first-person incremental horror simulator built in **Godot 4.3** (GDScript, Forward+).
You dig through a contaminated medical landfill, feed the finds to a giant rusting grinder,
and grow the operation into an automated waste-processing empire, all while looking for the
one syringe that could end a worldwide infection.

This first version has **one playable zone**, Site 9. It is a single continuous map with four
sections: Starting Area, Medical Waste Piles, Industrial Processing Area and the Restricted Cell.

| | |
| --- | --- |
| ![Spawn](docs/01_spawn_grinder.png) | ![Pile](docs/03_pile.png) |
| ![Inspect](docs/04_inspect.png) | ![Late game](docs/06_late_game.png) |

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
  - a waste shipment truck
  - an abandoned truck
  - a sealed rare crate
  - grinder breakdowns
  - power outages
  - a mysterious package
  - a discovery surge
  - an old research container
- **Lore**: 12 classified documents tell the story of HB-9. Each one you recover strengthens
  the **Cure Signal**.
- **The Cure** can only drop for *you* (not for workers), only in the Restricted Cell, and only
  after you have recovered at least 3 documents. It is extremely rare at first, and the odds
  grow with documents read, detection gear and the number of restricted searches. Finding it
  plays the ending sequence.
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
  world/world.gd              # builds Site 9; navmesh; lights; rain; trucks; autosave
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
