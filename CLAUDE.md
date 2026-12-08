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
- `tools\sim.cmd --seed=1 --days=16 --twin`: the headless sim. `--twin` checks determinism; `--reload` saves and loads the world back every day (with `--twin`, a check that saving loses nothing). It prints a daily village and market line, so run it before reporting.
- `tools\run.cmd`: the game. Useful options: `--focus=x,y --hover=x,y --zoom=0.5 --advance-hours=N --paused --screenshot=path.png --continue --no-save`. The screenshots let you check the HUD.
- `tools\barn.cmd [--seeds=1-4] [--burn-day=9]`: the burned-barn test (GDD §42's success test): each seed twice, the hamlet's barn burned in one, the days after compared; prints a verdict (D67: each judged check on three quarters of the seeds).
- `tools\accept.cmd [--seeds=1-4] [--days=16]`: GDD §42's checks that don't need the player (step 15b): determinism, saving, the ledger, light, rights, seasons, retail vs bulk and the cart, a year a seed with scripted scenes in copies of the run (`tests/acceptance.gd`); prints a verdict. About 2 minutes a seed.
- `tools\survey.cmd [--seeds=1-4] [--days=60] [--no-dry-loss]`: the balance survey. It runs each seed and prints the alive counts every 10 days, who died when and why, price ranges, spoilage and who holds the coin, then a summary table. Run it before and after any change that touches food, prices or work, and quote it in reports. 60 days x 4 seeds takes about 5 minutes.
- `tools\budget.cmd`: writes `docs/economy-budget.md`: each household's year on paper at base prices and at today's prices (sampled from short runs, about 5 minutes), and which trades can't pay (step 14a). `--base-only` is quick.
- **Running one script**: `C:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path game -s <script.gd>`.
- **Parse-checking a file**: add `--check-only --script res://path.gd` to the same command.
- **In a Linux cloud session**: the environment's setup script installs the Linux build to `/opt/godot` and links it as `godot` (if it's missing, download `Godot_v4.7.2-stable_linux.x86_64.zip` from the godotengine GitHub releases). Run the same scripts with it (`godot --headless --path game -s res://tests/run_tests.gd`, `-s res://tests/headless_sim.gd -- --days=16 --twin`, `-s res://tests/survey.gd`). Run `--import` first whenever a new `class_name` is added. Screenshots work under `xvfb-run -a -s "-screen 0 1600x900x24"` with `--rendering-driver opengl3`.

## Code map (`game/scripts`)
- **Sim core**: `sim/world_state.gd` holds the registries and runs the systems in a fixed order. It also has the item and ledger API and the state hash.
- **Market and services**:
  - `sim/market.gd`: the boards, deals and the dawn clearing price.
  - `sim/credit.gd`: loans between neighbours (`WorldState.loans`), agreed in the dawn plan; the `Borrow` and `Repay` jobs are in `market_jobs.gd`.
  - `sim/labour.gd`: the labour board (`WorldState.hires`), cleared in the dawn plan; the `HiredWork` and `Wages` jobs are in `market_jobs.gd`. Work done for an employer carries `"for"` and `"hire"` on its actions.
  - `sim/household_planner.gd`: daily plans, orders, wants (or the comforts, `WorldState.wants`), the cost floor and the lord's rules.
  - `sim/obligations.gd`: dues.
  - `sim/shops.gd`: shops, stalls and the inn.
  - `sim/services.gd`: repairs and tenant fees.
- **Cart and jobs**:
  - `sim/cart_system.gd` and `sim/carter_trade.gd`: the cart and the carter's trading.
  - `sim/job_system.gd`: every action type.
- **Saving**: `save/save_manager.gd` (`SaveManager`: the save file, its header and checks); `WorldState.get_save_state` / `from_save_state`. Every piece of world state needs a `get_state()` and a matching `from_state()` or `set_state()`, and holds ids, never object references. A test's own systems come back through `from_save_state`'s `setup`.
- **Other systems**: flora, fauna (`sim/fauna_system.gd`: the deer), spoilage, station, needs, wear, skill and opinion.
- **Hunting**: `sim/hunting.gd` (the bow rules, the shot, the kill and the licence); the `hunt` action is in `job_system.gd`, the hunter's work (and tanning) in `TradeJobs.Hunter`; the shop's leatherwork in `TradeJobs.Leatherworker`.
- **Pottery**: the smith's wheel, shelf and kiln in `TradeJobs.Potter`; pots wear in `JobSystem._finish_work` (`_work_tool` finds a tool kept at home); the planner's pot and kit rules (`HouseholdPlanner.KIT`, `missing_kit`).
- **Flax and linen**: the farms' flax plots (`WorldState.field_plants`, `Household.flax_tiles`) and their work in `TradeJobs.Farmer._pull_flax` and `_flax`; the shop's spinning, weaving and sewing in `TradeJobs.Weaver`.
- **Theft and law**: `sim/theft.gd` (the NPC food theft rule: who steals, what and from where); the `steal` action is in `job_system.gd`, the job in `NeedsJobs.Steal`. `sim/law.gd` (`Law`): every crime in `WorldState.crimes` (via `record_crime`), what witnesses think, and their reports to the lord's officers.
- **Fire**: `sim/fire_system.gd` (what burns, spread, burn-out, how fires start, the alarm and the bucket line); keeping clear and firefighting in `ai/job_givers/fire_jobs.gd`.
- **Light and sight**: `sim/light.gd` (light on a tile: the sky, lit stations, torches; walls) and `sim/sight.gd` (sight range, walls, witnesses). Both are worked out on demand, not run as systems.
- `ai/`: `ai_system.gd` and the job givers (needs, chores, trades, market). Job scores:
  - sleep 90+
  - eat 75–95
  - chores 64–72
  - trade work at most 62 (`WORK_CEILING`)
- `worldgen/`: `starting_village.gd` (the map's objects, stores, dues and the cart) and `starting_people.gd` (the 36 villagers).
- **Other folders**:
  - `entities/` (people, households, stacks, stations, the cart, animals)
  - `data/`: Resource classes; the content itself is in `game/data/**/*.tres`.
  - `dev/`: HUD, the firelight layer (`light_layer.gd`), ledger, hash; the map overlays (`map_overlay.gd`: each tile's colour per mode, testable headless; `overlays.gd` paints them); the inspector (`inspector.gd` builds the text with links, `inspector_panel.gd` shows it; `describe.gd` holds the hover text both use); the console (`console.gd`: the commands, testable headless; `console_panel.gd`: the panel); the economy dashboard (`economy_stats.gd`: the numbers, from the nightly samples in `WorldState.economy_history` and the ledger's flows by settlement; `dashboard_panel.gd` and `dashboard_chart.gd`).
  - `main.gd`: the game scene.
- **Tests**: `game/tests/unit/*.gd` and `game/tests/headless_sim.gd`; GDD §42's checks in `tests/survey.gd` (stability, planner, trade), `tests/barn_test.gd` (the success test) and `tests/acceptance.gd` (the rest without the player).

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

## Status (2026-12-01)
- **Phase 1a's steps 1–8 are done** (through 8: the dev tools). **D24 and D28 set the order**: the player side (1b) waits until the economy is built and balanced, content first. Next in 1c: 12 the new chains (12a tanning and leatherwork, 12b0's fixes, 12b flax and linen and 12c pottery done; brewing after the balance pass, D37), 14 the balance pass (with theft, wants and pots), then 13 NPC routines (D41), 15 the burned-barn test. Then 1b.
- **Step 9 is built** (9a NPC food theft, `sim/theft.gd`; 9b reports, `sim/law.gd`), and **NPC food theft is on** since 14e3 (`WorldState.npc_theft`; console `theft off`; `--no-theft` for the sim and survey), the same rule for everyone (D54 a; the per-NPC system stays deferred).
- **Step 10 is done**: credit between neighbours (`sim/credit.gd`; lenders need +20 since 13a's evenings, D64; +10 before, D31). Wants were built and taken out (D32), and came back in 14e2.
- **Step 11 is done**: the labour board (`sim/labour.gd`, D33; kept on, D34 and D56).
- **Step 12a is done**: tanning and leatherwork (D35; `TradeJobs.Hunter._tan`, `TradeJobs.Leatherworker`). **12b0 is done** (D36 a): the woodward plans its fuel, the inn keeps its family's meal, the starving with coin shop in the other settlement, `HouseholdJobs.PutAway` takes any goods home. **12b is done**: flax and linen (D38 a; flax plots in `WorldState.field_plants`, `TradeJobs.Farmer._flax`, `TradeJobs.Weaver`; crops are generic through `RecipeDef.plant`; make tasks need their makings, `HouseholdPlanner.MAKINGS`). **12c is done**: cooking pots (D39 a; `TradeJobs.Potter`, `JobSystem._work_tool`, `ItemDef.breaks`; tools a household can't do without, `HouseholdPlanner.KIT`), and **pots are needed** again since 14e (D50 a; `WorldState.pots_needed`; console `pots off`; `--no-pots` for the sim and survey). **Step 14, the balance pass** (D42 a): **14a, the budget, is done** (`tools\budget.cmd`), **14b, a grain margin** (D43 b: 1.15 kg a sheaf, sheaves keep 16 days), **14c, the trades that pay** (D44 a: grain never below 0.6x base, `Market.ASSIZE`; the bakers' lease at 2d; the woodward keeps a flail for sale), and **14d, the woodward's woodpiles** (D45 a: `sim/woodpiles.gd`; firewood to Hale Market on the cart's freight tab, sold from his woodpile there), winter fuel laid in over summer and autumn (D46 a, `HouseholdPlanner.winter_stock`) the woodward's long days (D47 a, `HouseholdPlanner.long_days`) and no rent for the hamlet baker (D49 a); winter fuel is rechecked at 14f (D48 a). **14e** (D50 a: pots, then wants, then theft): **14e1, pots needed by default** (`--no-pots`, console `pots off`), with grain for a pot and gruel without one (D51 a: `Shops.buy`'s `grain_ok`, `cook_gruel`, `HouseholdPlanner.grain_meals_per_kg`) and threshing by hand without a flail (D52 a, `thresh_by_hand`). **14e2, wants, is done** (D30: §C3's savings target of 4 days of food, tools mended at 40% once it's met, spending beyond twice it; `WorldState.wants`, on by default; console `wants off`; `--no-wants` for the sim, survey and budget), with D53 a (a mend waits for a smith with charcoal, `Services.ready_to_repair`; a tool left 2 days unmended is taken back, `Services.REPAIR_WAIT_DAYS`). **14e3, theft on by default, is done** (D54 a), with the review of #9's fixes (D55 a: a tool below 20% goes to the smith only while he has room, `Services.repair_room`; needs before wants in `HouseholdPlanner._tools_wanted`). **14f is done**: the labour board judged (neutral on survival; hired haulers paid at last, `JobSystem._trade` notes the hire) and winter fuel rechecked (74%; the short are the town's poorest and the hamlet in year 1; six fixes tried in copies, trips for winter fuel the best at 78%). The survey shows hires and wages by household, who's short of winter fuel and the winter days rationing it. The board is kept (D56 a). **14g's first part is done**: trips for winter fuel (D57 a, `HouseholdPlanner.plan_trip`'s `for_winter`) and the survey makes GDD §42's stability and trade checks (D58 a; trade between the settlements counted by `Market.note_between`). **14g's second part is done**: the wants trip (D60 b, `NeedsJobs.Eat._wants_trip`), the woodward's carriers (D62 a, `Woodpiles.to_carry`, `MarketJobs.Carry`; only what the cart can't take), salt out of §42's check (D61 a), bad years let bite (D59 b). **14g ends with D63 a**: the wants trip after the day's work, and winter fuel still to buy kept before wants (`HouseholdPlanner.winter_fuel_f`). **The balance pass ends** (D58 a). **Step 13 (NPC routines) has begun** (D64 a). **13a, evenings, is done** (`HouseholdJobs.Evening`, `JobSystem._gather`, `OpinionSystem.evening_together`; credit asks +20 again, `Credit.MIN_OPINION`; no torch for the evening's walk, D65 a, `AISystem.with_torch`). **13b, feast days, is done** (`sim/feasts.gd`: Midsummer and Harvest home, no trade work but the woodward's, D66 a; the lord's feast at the manor). **Step 13 is done.** **15a, the burned-barn test, is done** (`tests/barn_test.gd`, `tools\barn.cmd`: twin worlds, the hamlet's barn burned in one) and **passes** as D67 a judges it (the autumn burn; each judged check on 12 seeds of 16 or more; the verdict printed). **Next: 15b, the §42 checks that don't need the player.**
- 394 tests pass (run one suite at a time: two at once clash over the test saves in Godot's user folder). Twin runs are clean (16 days: 36/36), also with --reload and --churn --reload, 24 days with loans, and 60 days with thefts and reports (seed 15, with --reload).
- **Balance** (after step 13 and the review of PR 10's fixes: carriers keep their loads once the cart's is stacked, `Woodpiles.to_carry`; inn meals held to the budget, `NeedsJobs.Eat.inn_meals_left`): 60-day runs, seeds 1–16, pots needed, wants, theft on, haulers paid, trips for winter fuel, the wants trip after work, carriers, evenings without torches, credit at +20, feast days with the woodward working: 576 of 576 alive; 8 thefts, 231 alms, 545 loans; 80% of neighbouring heads at +20. GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; grain within 1.3x 12 (seed 15's bad year is let bite, D59); coin within 30% 8; never at the price cap 6 (town firewood, 9 seeds). The burned-barn test passes (all five judged checks on 15 seeds). Every farm keeps its seed. Grain sits at its floor and in glut; the smith's trade doesn't pay without comforts (for wants); winter fuel is in for 77% of household-winters (GDD §42 wants all). Single seeds swing by 20 or more between near-identical builds. Left as known after the balance pass: the town's poorest short of coin and winter fuel, town firewood at its cap on some seeds, grain in glut at its floor, the leather and linen chains' tuning, and seed 5's woodward losing his firewood. Details in `docs/STATUS.md`.
- **Open decisions**: D27 (reports; live now that theft is on), in `docs/DECISIONS.md`.
- **Before starting a part**, read its section of `docs/STATUS.md` and any open decision it touches.
