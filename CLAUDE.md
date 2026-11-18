# Medieval Life Sim: notes for Claude

One ordinary person in a living medieval economy (RimWorld-style simulation, isometric, open world).
Godot 4.7.2, GDScript. The user is the designer; Claude builds.

## Read only what the task needs
- `docs/GDD.md`: the authoritative design. Part A is the full design; Part B (§21–§42) holds Phase 1's numbers; Part C holds the Phase 2 drafts. Grep it rather than reading it whole.
- `docs/PLAN.md`: the phased build plan. The current phase is 1a: steps 1–5 are done; step 6 is under way in parts (6a, 6b and 6c done).
- `README.md`: commands, game options and the rules the code keeps.

## Commands (Windows, Godot in `C:\Godot`)
- `tools\test.cmd [--filter=test_x]`: all unit tests, run by the custom runner `game/tests/run_tests.gd` (not GUT). They must stay green.
- `tools\sim.cmd --seed=1 --days=16 --twin`: the headless sim. `--twin` checks determinism. It prints a daily village and market line, so run it before reporting.
- `tools\run.cmd`: the game. Useful options: `--focus=x,y --hover=x,y --zoom=0.5 --advance-hours=N --paused --screenshot=path.png`. The screenshots let you check the HUD.
- `tools\budget.cmd`: writes `docs/economy-budget.md`. That file is stale since the balance pass (4 bundles a log, unbanked hearths).
- **Running one script**: `C:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game -s <script.gd>`.
- **Parse-checking a file**: add `--check-only --script res://path.gd` to the same command.
- **In a Linux cloud session**: download the Linux build (`Godot_v4.7.2-stable_linux.x86_64.zip` from the godotengine GitHub releases) to `/opt/godot`, and run the same scripts with it (`-s res://tests/run_tests.gd`, `-s res://tests/headless_sim.gd -- --days=16 --twin`). Run `--import` first whenever a new `class_name` is added. Screenshots work under `xvfb-run -a -s "-screen 0 1600x900x24"` with `--rendering-driver opengl3`.

## Code map (`game/scripts`)
- **Sim core**: `sim/world_state.gd` holds the registries and runs the systems in a fixed order. It also has the item and ledger API and the state hash.
- **Market and services**:
  - `sim/market.gd`: the boards, deals and the dawn clearing price.
  - `sim/household_planner.gd`: daily plans, orders, comforts, the cost floor and the lord's rules.
  - `sim/obligations.gd`: dues.
  - `sim/shops.gd`: shops, stalls and the inn.
  - `sim/services.gd`: repairs and tenant fees.
- **Cart and jobs**:
  - `sim/cart_system.gd` and `sim/carter_trade.gd`: the cart and the carter's trading.
  - `sim/job_system.gd`: every action type.
- **Other systems**: flora, spoilage, station, needs, wear, skill and opinion.
- **Light and sight**: `sim/light.gd` (light on a tile: the sky, lit stations, torches; walls) and `sim/sight.gd` (sight range, walls, witnesses). Both are worked out on demand, not run as systems.
- `ai/`: `ai_system.gd` and the job givers (needs, chores, trades, market). Job scores:
  - sleep 90+
  - eat 75–95
  - chores 64–72
  - trade work at most 62 (`WORK_CEILING`)
- `worldgen/`: `starting_village.gd` (the map's objects, stores, dues and the cart) and `starting_people.gd` (the 36 villagers).
- **Other folders**:
  - `entities/`
  - `data/`: Resource classes; the content itself is in `game/data/**/*.tres`.
  - `dev/`: HUD, overlays, the firelight layer (`light_layer.gd`), ledger, hash.
  - `main.gd`: the game scene.
- **Tests**: `game/tests/unit/*.gd` and `game/tests/headless_sim.gd`.

## Rules
- **Determinism**: fixed ticks, named RNG streams, sorted iteration wherever order matters. Twin runs must hash identically.
- **Conservation**: items are only created, consumed or destroyed through WorldState (the ledger). Moving or changing an item's owner isn't a ledger event. The ledger must stay clean.
- **Quantities and prices**: quantities are grams for goods sold by weight and pieces for everything else. Prices are farthings per base unit.
- **Typing**: GDScript warnings count as errors. Annotate types when inferring from a Variant. Don't name methods `free` or `reference`.
- **Docs**: keep `docs/GDD.md` and `README.md` matching behaviour. The GDD is written in plain words, in bulleted sections.

## Working with the user
- **Design calls are theirs.** For open questions, offer 2–4 options with a recommended one first. Number the issues when reporting.
- **Check-ins**: steps are split into parts (like 5a, 5b, 5c), with a check-in after each one.
- **Reports**: give honest results (tests, twin sim, the alive count, prices), in plain language.

## Status (2026-11-18)
- Phase 1a steps 1–5 are done, plus a balance pass: one clearing price at dawn, never selling below cost, forest regrowth, banked hearths, 5 bundles a log, comforts split 40/40/20, and non-farm households eat about half bread.
- **Step 6** is split into parts: 6a weather, daylight, temperature and crops (done); 6b spoilage (done); 6c light and sight (done); 6d deer and hunting; 6e fire.
  - **6a**: `sim/weather.gd` (state and questions: sky light, temperature, rain, dry spells, wind, moon) and `sim/weather_system.gd` (draws each day at midnight). `FloraSystem` is now hourly: frost kills unharvested wheat, summer dry-spell days cut the yield (7.5% a day, to 70%). Rain slows walking on dirt. The rain chances (35/20/40/30% by season) are starting values not yet confirmed by the user.
  - **6b**: `sim/spoilage_system.gd` (hourly) ages every perishable stack wherever it is; winter and the barn (`WorkstationDef.spoil_rate` 0.5) each halve the rate; spoiled batches are destroyed through the ledger ("spoiled"). Batches merge only within 10% of their life (`ItemStack.MERGE_SPAN`) and inventories keep them oldest first, so everything uses the oldest first. Starting food has aged through the winter.
    - **AI changes for it**: cooks cook for the members who'd eat now (`AIContext.eaters_now`), not a standing pot; the inn tapers its meals for sale towards closing and has no reserve of its own; bakers knead only a whole bakeable batch; a perishable's stock for sale starts at one lot and drops by what spoiled on the household in the last 3 days (`Household.spoiled`); unsold perishable asks drop 25% a day (not 10%).
    - **Tried and reverted**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut and selling stale goods below cost (no less waste, no better survival).
  - **6c**: `sim/light.gd` and `sim/sight.gd`.
    - **Light**: the sky outdoors, half of it indoors; a lit hearth, an oven or forge in use, and a lit torch add light fading evenly to 0 at their radius; it adds up to 1. Walls stop it (a building's fire lights only that building; buildings shade the outdoors).
    - **Sight**: `(8 + Perception) x light`, min 2, doubled for a torch carrier; only the awake; walls block it (same building or a clear outdoor line).
    - **Witnesses**: `WorldState.record_crime` stores who saw it (`"witnesses"` on the crime event). Reporting, opinions and reputation come in 1c. No crimes happen in a normal year yet.
    - **Torches**: `Pawn.torch_until`. JobSystem actions `light_torch` (at a lit fire, 1 min, uses the torch up through the ledger, burns 2 h) and `douse_torch`. Nobody uses them yet: the player in 1b; NPCs pending a question.
    - **Dev view**: the night map glows where fires and torches add light (`dev/light_layer.gd`, additive, on its own canvas layer); hover starts with the tile's light and sight range; people with a lit torch hold a flame.
    - **Starting values not yet confirmed**: indoors gets half the sky's light; light fades evenly to 0 at the radius; a banked hearth gives full light.
    - Behaviour is unchanged: the 16-day run's daily lines match 6b exactly (hashes differ only by the new pawn field).
- 195 tests pass. Twin runs are clean.
- **Open**: the food margin. Before 6b:
  - Without dry-spell losses, the 60-day run (seed 1) still ends with 30 of 36 alive, as before 6a: the hunter starves (no hunting until 6d), and the smith and the hamlet bakers go broke while coin pools with the carter, shop, inn and reeve.
  - With them, the region has no spare grain: 60 days end with 7 (seed 1, a 30% year), 26 (seed 2, 6–8% losses), 12 (seed 3) and 15 (seed 4) of 36 alive. The market works (grain bids reach 3–4f/kg); there is simply no grain left before harvest.
- **Spoilage made the food margin worse** (60 days, 4 seeds):
  - With dry spells: 13, 9, 9, 9 alive (before 6b: 7, 26, 12, 15). Without dry-spell losses: 24, 24, 7, 13 (before: 30, 17, 19, 31).
  - Per 60 days about 100–300 loaves, 85–180 pottage (leftovers of 2-meal batches) and, in collapsing runs, 20–230 unthreshed sheaves spoil: roughly 60 kg of grain a year before the sheaves, most of the margin. Bread is the biggest item (bakers and the carter).
  - Town bread runs dearer (2–2.7f around days 8–14, before 1.6–1.8f) because it can't pile up.
  - "eat: the food was gone" failures rose (about 10 a day): people walk home for a portion someone else just ate. Time lost, not food.
- **Pending questions from 6c**: what darkness should do to work (in winter about a third of outdoor time is in the dark, mostly walking: about 14 h of actual work in the dark over the 4 winter days, seed 1); whether NPCs should light torches out after dark; the light starting values above.
- **Pending question to the user**: how to give the region room for bad years (park the dry-spell loss until a food-margin pass after hunting, a normal-year surplus now, or milder dry spells), and whether the rain chances are right. From 6b: whether bread should keep longer than 3 days or bakers should bake closer to sales, and whether pottage should keep overnight (or come in 1-meal batches).
