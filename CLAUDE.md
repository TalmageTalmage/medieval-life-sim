# Medieval Life Sim: notes for Claude

One ordinary person in a living medieval economy (RimWorld-style simulation, isometric, open world).
Godot 4.7.2, GDScript. The user is the designer; Claude builds.

## Read only what the task needs
- `docs/GDD.md`: the authoritative design. Part A is the full design; Part B (§21–§42) holds Phase 1's numbers; Part C holds the Phase 2 drafts. Grep it rather than reading it whole.
- `docs/PLAN.md`: the phased build plan.
- `docs/STATUS.md`: where the build stands, and what each finished part found (with the balance numbers).
- `docs/DECISIONS.md`: the open design questions (D1, D2...) with options, and the decisions made.
- `README.md`: commands, game options and the rules the code keeps.

## Commands (Windows, Godot in `C:\Godot`)
- `tools\test.cmd [--filter=test_x]`: all unit tests, run by the custom runner `game/tests/run_tests.gd` (not GUT). They must stay green.
- `tools\sim.cmd --seed=1 --days=16 --twin`: the headless sim. `--twin` checks determinism. It prints a daily village and market line, so run it before reporting.
- `tools\run.cmd`: the game. Useful options: `--focus=x,y --hover=x,y --zoom=0.5 --advance-hours=N --paused --screenshot=path.png`. The screenshots let you check the HUD.
- `tools\survey.cmd [--seeds=1-4] [--days=60] [--no-dry-loss]`: the balance survey. It runs each seed and prints the alive counts every 10 days, who died when and why, price ranges, spoilage and who holds the coin, then a summary table. Run it before and after any change that touches food, prices or work, and quote it in reports. 60 days x 4 seeds takes about 5 minutes.
- `tools\budget.cmd`: writes `docs/economy-budget.md`. That file is stale since the balance pass (4 bundles a log, unbanked hearths).
- **Running one script**: `C:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game -s <script.gd>`.
- **Parse-checking a file**: add `--check-only --script res://path.gd` to the same command.
- **In a Linux cloud session**: the environment's setup script installs the Linux build to `/opt/godot` and links it as `godot` (if it's missing, download `Godot_v4.7.2-stable_linux.x86_64.zip` from the godotengine GitHub releases). Run the same scripts with it (`godot --headless --path game -s res://tests/run_tests.gd`, `-s res://tests/headless_sim.gd -- --days=16 --twin`, `-s res://tests/survey.gd`). Run `--import` first whenever a new `class_name` is added. Screenshots work under `xvfb-run -a -s "-screen 0 1600x900x24"` with `--rendering-driver opengl3`.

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
- **Questions go in `docs/DECISIONS.md`**: add each new one as the next D-number, and ask about it in the report too. When the user answers, move it to Decided with the date, and update the GDD and the code to match. Don't ask again about anything under Decided.
- **After each part**: update `docs/STATUS.md` (what was built, what it found, the survey numbers) and the short Status section below. Keep history out of this file.
- **Check-ins**: steps are split into parts (like 5a, 5b, 5c), with a check-in after each one.
- **Reports**: give honest results (tests, twin sim, the alive count, prices), in plain language.

## Status (2026-11-19)
- Phase 1a steps 1–5 and a balance pass are done. Step 6 is in parts: 6a weather, daylight, temperature and crops; 6b spoilage; 6c light and sight (all done); **6d deer and hunting (next)**; 6e fire.
- 195 tests pass. Twin runs are clean.
- **Open problem**: the food margin. 60-day runs end with about 9–13 of 36 alive. Its causes and numbers are in `docs/STATUS.md`; the calls it waits on are D1–D4 in `docs/DECISIONS.md`.
- **Before starting a part**, read its section of `docs/STATUS.md` and any open decision it touches.
