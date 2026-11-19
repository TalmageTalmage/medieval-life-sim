# Medieval Life Sim: notes for Claude

One ordinary person in a living medieval economy (RimWorld-style simulation, isometric, open world).
Godot 4.7.2, GDScript. The user is the designer; Claude builds.

## Read only what the task needs
- `docs/GDD.md`: the authoritative design. Part A is the full design; Part B (§21–§42) holds Phase 1's numbers; Part C holds the Phase 2 drafts. Grep it rather than reading it whole.
- `docs/PLAN.md`: the phased build plan. The current phase is 1a: steps 1–5 are done; step 6 is under way in parts (6a to 6d done).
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
- **Other systems**: flora, fauna (`sim/fauna_system.gd`: the deer), spoilage, station, needs, wear, skill and opinion.
- **Hunting**: `sim/hunting.gd` (the bow rules, the shot, the kill and the licence); the `hunt` action is in `job_system.gd`, the hunter's work in `TradeJobs.Hunter`.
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
- **Step 6** is split into parts: 6a weather, daylight, temperature and crops (done); 6b spoilage (done); 6c light and sight (done); 6d deer and hunting (done); follow-ups 1–3 (done); 6e fire: 6e1 fire itself (done), 6e2 the alarm, fleeing and bucket lines (next).
  - **6a**: `sim/weather.gd` (state and questions: sky light, temperature, rain, dry spells, wind, moon) and `sim/weather_system.gd` (draws each day at midnight). `FloraSystem` is now hourly: frost kills unharvested wheat, summer dry-spell days cut the yield (7.5% a day, to 70%). Rain slows walking on dirt. The rain chances (35/20/40/30% by season) are confirmed by the user.
  - **6b**: `sim/spoilage_system.gd` (hourly) ages every perishable stack wherever it is; winter and the barn (`WorkstationDef.spoil_rate` 0.5) each halve the rate; spoiled batches are destroyed through the ledger ("spoiled"). Batches merge only within 10% of their life (`ItemStack.MERGE_SPAN`) and inventories keep them oldest first, so everything uses the oldest first. Starting food has aged through the winter.
    - **AI changes for it**: cooks cook for the members who'd eat now (`AIContext.eaters_now`), not a standing pot; the inn tapers its meals for sale towards closing and has no reserve of its own; bakers knead only a whole bakeable batch; a perishable's stock for sale starts at one lot and drops by what spoiled on the household in the last 3 days (`Household.spoiled`); unsold perishable asks drop 25% a day (not 10%).
    - **Tried and reverted**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut and selling stale goods below cost (no less waste, no better survival).
  - **6c**: `sim/light.gd` and `sim/sight.gd`.
    - **Light**: the sky outdoors, half of it indoors; a lit hearth, an oven or forge in use, and a lit torch add light fading evenly to 0 at their radius; it adds up to 1. Walls stop it (a building's fire lights only that building; buildings shade the outdoors).
    - **Sight**: `(8 + Perception) x light`, min 2, doubled for a torch carrier; only the awake; walls block it (same building or a clear outdoor line).
    - **Witnesses**: `WorldState.record_crime` stores who saw it (`"witnesses"` on the crime event). Reporting, opinions and reputation come in 1c. No crimes happen in a normal year yet.
    - **Torches**: `Pawn.torch_until`. JobSystem actions `light_torch` (at a lit fire, 1 min, uses the torch up through the ledger, burns 2 h) and `douse_torch`. NPCs use them since part 3; the player in 1b.
    - **Dev view**: the night map glows where fires and torches add light (`dev/light_layer.gd`, additive, on its own canvas layer); hover starts with the tile's light and sight range; people with a lit torch hold a flame.
    - **Confirmed by the user**: indoors gets half the sky's light; light fades evenly to 0 at the radius; a banked hearth gives full light.
    - Behaviour is unchanged: the 16-day run's daily lines match 6b exactly (hashes differ only by the new pawn field).
  - **6d**: deer and hunting.
    - **Deer** (`entities/animal.gd`, `sim/fauna_system.gd`): 16 on the map in 4 groups, only on forest floor. They graze, wander a few tiles about every half hour, and run 20 tiles (8 tiles/s) from anyone awake outdoors within `(8 − Stealth) × light`, or when shot at; then stay alert half an hour. Wounds heal in a day. Spring births at 05:00: +25% a year spread over the 4 spring days, cap 24, none below 4. Arrows in a deer are its inventory (the ledger counts them).
    - **Hunting** (`sim/hunting.gd`, the `hunt` action): close in to 10 tiles, draw (1.2 s × (1 − 0.025 × Archery)), shoot by GDD §36 (C2 damage factors; half damage at 40 tiles). Half the arrows break; the rest land by the deer or stay in it. The kill leaves a carcass where it fell: the hunter's with the licence, else the lord's plus a poaching crime with witnesses (`Ownership.check_right`).
    - **The hunter** (`TradeJobs.Hunter`): hunts while the plan's agenda says so (herd > 10 and venison held below target, `HouseholdPlanner.venison_held`), in daylight with 3 h of work left, no meat waiting and 9 firewood at home; carries the carcass to the block, butchers, smokes 3 loads at once (the smokehouse now takes up to 4 loads: `WorkstationDef.batch_loads`), takes the 3 kg left home where the cook roasts it at once (`Cook` roasts raw venison first); picks up arrows; buys arrows at the woodward's counter below 12. His Strength is at least 6 (a carcass with his bow).
    - **Also**: the woodward makes arrows (stock space 16, at the workbench, puts the knife back after). Ready food is bread or smoked venison, whichever is cheaper a meal on the household's board, venison only if some was left unsold there yesterday or a shop has it (`HouseholdPlanner.ready_food_to_buy`).
    - **Results** (60 days, dry spells on): 14, 24, 12, 15 of 36 alive (before 6d: 13, 9, 9, 9). The herd ends at 21–24; 6–7 deer killed in 60 days (about 1.7 a year, against the GDD's ~4); 220–260 meals of venison eaten; the hunter is alive at day 60 on all four seeds. The 16-day run: 36/36 alive, 1 deer killed.
    - **Venison barely sells in a normal year**: bread is cheaper a meal than smoked venison at its cost floor (about 2.26f/kg, 1.13f a meal), and the carter never brings any to town because town households only bid for it once it's on their board. The hunter feeds himself, but his coin runs down (to 1–25f by day 60).
    - **Confirmed by the user**: the smokehouse's 4 loads; wander chance and radius, the 20-tile run and the half-hour alert; wounds healing in a day; NPCs shooting from 10 tiles and not below sky light 0.5; half damage at 40 tiles; the hunter's Strength of 6; the woodward making arrows (16 kept, the hunter buying at 12, up to 20). Not asked: the hunter's firewood rule.
- **Follow-up part 1 (food changes, done)**: pottage keeps 24 h (`pottage.tres`); bread is baked to sales (`HouseholdPlanner.sales_target`: 1.5 days of what the household sold over the last 3 days, on boards, counter and stall, at least a lot, at most the space; `Household.sold`, noted in `Market._make_deal` and `Shops.buy`; goods keeping ≤ 4 days only); taste stand-in (`mood_tags`: venison smoked/salted/roast "tasty", bread "plain", pottage "dull"; `HouseholdPlanner.taste_extra`: 0.5f a meal for tasty food × the head's comfort spending, used in `ready_food_to_buy`); the hunter hunts for his own table (2 days of venison) even when selling doesn't pay.
  - **Results** (60 days, dry spells on, 8 seeds): 21, 15, 20, 27, 12, 13, 18, 16 alive (6d: 14, 24, 12, 15, 10, 20, 10, 11): 142 against 116 in total, but seeds swing a lot. Pottage spoiled 2–10 per run (was 75–150); bread about 15% less (80–282 loaves). The hunter's coin at day 60 is 30–82 where he lives (6d: 3–25); venison sells in the hamlet, never in town (the carter doesn't carry it). The hunter dies in 3 of 8 runs (6d: 2 of 8), each time in a regional firewood collapse (hamlet firewood at its 4× cap), unable to cook or smoke. The 16-day twin run: 36/36, clean.
  - **Tried and reverted**: counting unfilled board bids into the bread target (town bread hit its cap on seed 2): fewer survivors (73 against 83 on seeds 1–4).
  - **Bread still spoiling**, seed 4 by holder: the hamlet baker 79, the carter 75 (bought to resell in town), the manor 64 (lots of 8 for 5 people), the rest small.
- **Follow-up part 2 (food margin, built; survival not better)**: fields are about a third bigger (hamlet 351 tiles, town 697: `WorldPlan`, strips 233/232/232, seed 0.25 kg a tile in the starting stores); venison through the carter (`HouseholdPlanner.ready_food`: venison seen on the other board in the last 2 days counts at (price + freight) / 0.9 and is bid at that on the household's own board; `_bid` takes a reference); the headless sim lists who died, when, of what and with what coin.
  - **Results** (60 days, dry spells on, 8 seeds): 32, 0, 13, 11, 14, 27, 24, 23 alive: 144 (part 1: 142; 6d: 116). Grain is now plentiful: at its floor price (0.30f/kg) in both settlements from the first winter.
  - **The real cause of the collapses**: the smith's household is the first to die on all 8 seeds (days 21–33, with 0–1f): no income (tools sell rarely, repairs are few) while coin pools elsewhere (the inn died with 860f on seed 2). Then the woodward's axe, left at the dead smith's forge for repair (seed 2, day 21), never comes back and no tools can be bought: no felling, firewood drains over the next winter, and households starve with coin and cheap grain (no fuel to cook). Farm households go broke too, selling grain at the floor price. Town bread sits at its 4.40f cap from year 2.
  - **Venison through the carter barely happens**: on seed 1, town households bid for 5 kg once in 24 days and none was traded in town; they rarely saw the hamlet board within the last 2 days.
  - **Hunter**: dies in 4 of 8 runs, in the same collapses.
- **Follow-up part 2b (done)**: alms (`HouseholdPlanner.alms_wanted`, `Obligations.officer_of` / `give_alms`, the `alms` action, `MarketJobs.Alms` at 68: less than a day's food at home, seed counted, and coin short of a day's grain or a lot of it, whichever is more → a day's grain, 1 kg a member, from the lord's barn via the reeve or the manor, once a day); owners take back tools from a forge whose household is gone (`Services.is_going`, `can_be_done`; `repairer` skips a dead smith); the carter brings news (`CarterTrade.bring_news`: his settlement's households know the other board as he saw it); venison through the carter only when food urgency is below 0.5 (it takes a day or two). The headless sim prints alms given by trade.
  - **Results** (60 days, dry spells on, 8 seeds): 32, 6, 21, 27, 28, 28, 24, 15 alive: 181 (part 2: 144; part 1: 142; 6d: 116). The hunter lives on 7 of 8. First deaths come later (days 31–40, were 21–33). Alms: 10–90 kg a run, mostly to the smith.
  - **Left**: town bread sits at its 4.40f cap for most of years 2–3 and town firewood at 3–4× base while grain is at its floor: town households (the smith, farm households, even the manor) starve with coin, because they still buy half their meals as bread whatever it costs. The smith still dies on most seeds, later. Farm households go broke (grain at the floor price).
- **Follow-up part 2c (done)**: ready food too dear (user's option a): when the chosen ready food's meal (less taste) costs over 3× a pottage meal cooked at home (`HouseholdPlanner.pottage_meal_cost`: half a kg of grain plus 1/32 of a firewood bundle; `READY_FOOD_DEAR`), households that can cook buy grain for all their meals.
  - **Results** (60 days, 8 seeds): 32, 18, 29, 29, 14, 27, 32, 29 alive: 210 (2b: 181). The hunter lives on 6 of 8.
  - **New first casualty**: the town baker's household dies first on 7 of 8 seeds (days 28–36, broke). With grain at its floor, pottage costs about 0.18f a meal, so bread at 1.38f is "too dear" and nobody buys it; the baker keeps less than a lot (8) beyond his own use, so he never posts an ask and bread's reference price never falls (seed 7: no bread sold days 14–28). He starves with 2 kg of flour he can't bake (no firewood for the oven) that the alms rule counts as food.
- **Follow-up part 2d (done)**: prices follow sales (`HouseholdPlanner.mark_down_unsold`, at dawn before planning: a trade with a board good for sale, none sold in 2 days and no ask of its own standing → the board's reference drops like an unsold ask, 25% a day if it spoils, 10% otherwise, not below its cost or 0.25× base); alms count only food eatable or cookable now (`eatable_meals`: ready food, grain with seed, raw meat; not flour or dough).
  - **Results** (60 days, 8 seeds): 32, 15, 26, 29, 26, 10, 30, 26 alive: 194 (2c: 210; the swing between runs is large). Bread prices are sane again (0.28–0.70f). The town baker is first to die on 1 of 8 (was 7 of 8).
  - **What's left: coin**. The first deaths are now broke producers: town farm households (Bond, Akerman), the bakers, the shop, the smith, all with 0–1f, while coin pools (the inn died with 896f, the carter with 312f on seed 6, after the farmers were gone and no grain was grown). Grain sits at its floor price all year with the bigger fields, so farmers earn almost nothing; town firewood stays at 3–4× base.
- **Follow-up part 2e (user's option c, done)**: fields back halfway (hamlet 300 tiles, town 600 in strips of 200; seed 75 and 150 kg); comforts spend half the spare coin (`COMFORT_SHARE` 0.5, was 0.25) and what clothes, inn meals and the tool don't use goes on a better table (`TABLE_DAYS` 2: smoked venison if a shop in the settlement has it, else bread; not for the hunter or bakers).
  - **Results** (60 days, 8 seeds): 32, 34, 27, 26, 14, 27, 21, 31 alive: 212 (2d: 194; 2c: 210). The hunter lives on 7 of 8.
  - **Left**: a town farm household (the Bonds, on 6 of 8) dies first, around days 31–50, broke and **with grain in the barn** (seed 8: 165 kg) but **no firewood**: its grain won't sell even at the floor price, and town firewood costs 3–4× base. Forest near the town is sparse (trees thin out with distance from the woodward's yard), so there's little deadwood to gather there.
- **Follow-up part 2f (user's option a, done)**: a stand of 100 trees in the forest north of Hale Market (`StartingVillage.TOWN_STAND`, thinning out as exp(-d/30) around a spot 12 tiles inside the forest edge above the square), so townsfolk have deadwood near home; 350 trees in all.
  - **Results** (60 days, 8 seeds): 32, 19, 36, 32, 31, 22, 34, 33 alive: 239 (2e: 212). Seed 3 keeps all 36. First deaths come at days 35–59, mostly the bakers' households (Baxter in the hamlet, Pistor in town), broke. Town firewood still ends at its cap (1.00f) on every seed; the stand helps through gathering, not the price.
- **Part 3 (darkness and NPC torches, done)**: work begun below light 0.3 takes 1.5× as long and loses 0.05 of quality value (`WorkRules.DARK_*`, in `JobSystem._work`; the action keeps `"dark"`); households keep 2 torches (`HouseholdJobs.Torches`, score 48, make_torches at the lit hearth, not when fuel-rationing); `AISystem.with_torch` lights one at the home hearth before a job that leaves home while the sky is below 0.3, keeps it for the next trip, and douses it before bed or once it's light. Dev counters in `WorldState.stats` (not hashed); the headless sim prints dark work rounds and torches lit.
  - **Results** (60 days, 8 seeds): 33, 34, 30, 16, 32, 31, 36, 36 alive: 248 (2f: 239). The hunter lives on all 8. About 400–620 rounds of work begun in the dark and 530–920 torches lit per run (about 9 bundles of firewood a day across the region). 16 days: 36/36, 302 torches, 81 dark rounds.
- **6e1 (fire, done; no firefighting yet)**: `sim/fire_system.gd` (`FireSystem`, a step every 10 ticks): `world.fires` (tile → kind, intensity, fuel), `world.burnt` (tile → day burned out), `world.dropped_torches`, `Building.burned`. Flammability by kind (thatch 0.9 for any thatched building, straw 1.0, grain in the open 0.5, grass/meadow/pasture/standing wheat/forest floor 0.6 dry or 0.1 wet, trees burn 60 min); spread `fl × intensity × wind bias × (1 − wetness) × 0.06` to 8 neighbors; rain −0.25 intensity a step; burn-out destroys goods (not coin or metal) through the ledger ("fire"), crops, trees, deadwood; 60% burned → building burned; people on a burning tile lose 3 × intensity health a step. Starts: hearth/oven/forge sparks 0.02%/h (×3 dry spell, ×(1 + wind)), lightning strikes, dropped torches (on collapse or death; 25% a minute), the `set_alight` action (arson crime on others' buildings or fields). Burning tiles light 4 tiles (`Light.sources`). Keeping clear: `ai/job_givers/fire_jobs.gd` (`Escape` at 200 interrupts anything, sleep included, when on/beside a fire or inside a burning building; `KeepAway` at 95 while the home burns). Dev view: flames, charred tiles and buildings, hover readout; the headless sim prints each fire's start and a fire summary.
  - **Results** (60 days, 8 seeds, no firefighting): 22, 24, 12, 9, 19, 15, 28, 3 alive: 132 (part 3: 248). 3–6 fires a run, all hearth sparks; each burns a thatched house down in about 15 minutes, with its stores; none spread past its building (dirt yards); nobody died in a fire, but the lost stores starve households later. No lightning or torch fires happened. 16 days: 36/36, one house fire (the Carters' on day 14).
- 229 tests pass. Twin runs are clean (16 days: 36/36, nobody died).
- **Open**: the food margin. Before 6b:
  - Without dry-spell losses, the 60-day run (seed 1) still ends with 30 of 36 alive, as before 6a: the hunter starves (no hunting until 6d), and the smith and the hamlet bakers go broke while coin pools with the carter, shop, inn and reeve.
  - With them, the region has no spare grain: 60 days end with 7 (seed 1, a 30% year), 26 (seed 2, 6–8% losses), 12 (seed 3) and 15 (seed 4) of 36 alive. The market works (grain bids reach 3–4f/kg); there is simply no grain left before harvest.
- **Spoilage made the food margin worse** (60 days, 4 seeds):
  - With dry spells: 13, 9, 9, 9 alive (before 6b: 7, 26, 12, 15). Without dry-spell losses: 24, 24, 7, 13 (before: 30, 17, 19, 31).
  - Per 60 days about 100–300 loaves, 85–180 pottage (leftovers of 2-meal batches) and, in collapsing runs, 20–230 unthreshed sheaves spoil: roughly 60 kg of grain a year before the sheaves, most of the margin. Bread is the biggest item (bakers and the carter).
  - Town bread runs dearer (2–2.7f around days 8–14, before 1.6–1.8f) because it can't pile up.
  - "eat: the food was gone" failures rose (about 10 a day): people walk home for a portion someone else just ate. Time lost, not food.
- **Decided by the user (2026-11-18)** (the answers to the questions from 6a–6d). Order agreed: part 1 food changes (done), part 2 the food-margin pass, part 3 darkness and NPC torches, then 6e fire.
  1. **Food margin**: a food-margin pass now: retune (fields, yield or stores) so a normal year leaves a surplus that covers spoilage and a 30% dry spell; dry spells stay as designed.
  2. **Bread** (built in part 1): keeps 3 days; bakers size each baking to what they actually sold recently instead of filling their stock space.
  3. **Pottage** (built in part 1): keeps 24 hours (overnight), still 2-meal batches.
  4. **Venison and food mood** (built in part 1): a taste stand-in now, with no Mood stat: foods get mood tags (venison and roast "tasty", bread "plain", pottage "dull"), and households pay up to a set extra a meal for tasty food, so venison sells in normal years. When Mood is designed, the same tags feed it. (The user asked for a mood bonus on venison and some foods.)
  5. **Darkness and work**: below light 0.3, work is slower (about 1.5x) and quality drops a little; walking is unchanged; a torch or a fire nearby removes the penalty.
  6. **NPC torches**: an NPC lights a torch for walks outdoors after dark when the household has one; households keep a few, made at the hearth. Feeds 6e (dropped torches) and 1c.
  7. **Kept as built**: rain chances, the 6c light values, the 6d deer and hunting values, the smokehouse's 4 loads, the hunter's Strength and the woodward's arrows.
  8. **After part 1** (answered 2026-11-18): the food-margin lever is **bigger fields** (roughly +30–40%: hamlet ~350 tiles, town ~700, yield stays 4:1), with the hunter's firewood deaths and the bread wasted after the bakers (carter, manor) folded into part 2. **Venison to town**: town households also count venison they know is on the hamlet's board (its price ×1.1 plus freight) and bid for it on their own board, so the carter brings it. **Confirmed**: the 0.5f taste extra a meal; bread stock of 1.5 days of the last 3 days' sales.
  9. **After part 2** (answered 2026-11-18): **alms from the lord**: a household with no food and no coin gets a day's grain from the lord's barn from the reeve or steward (the rationing order becomes eat less, buy, eat seed, alms, then theft in 1c). **Owners take back their tools** left for a repair that can't happen (the repairer's household gone). **Keep the bigger fields** for now; look at grain prices and farm income again after the coin problem. **The carter brings news**: town households know the hamlet board's prices and offers as the carter last saw them (a stand-in for the Phase 2 rumors).
  10. **After part 2e**: more trees near Hale Market (option a), built as part 2f.
  11. **After part 2f** (answered 2026-11-19): move on to part 3 (darkness and NPC torches), then 6e fire; the bakers going broke, town firewood at its cap and the seeds that still collapse wait for the 1c balance pass.
  12. **After part 3** (answered 2026-11-19): torches kept as built (option a: lit for any walk out in the dark, kept until bed); start 6e fire.
  13. **After 6e1** (answered 2026-11-19): the alarm wakes sleepers within 30 tiles; adults form the bucket line, children and the old keep clear; a fighter needs a bucket (the household's or a well's), so the line is as long as the buckets; the spark rate stays at 0.02%/h until judged after 6e2; a burned house stays usable (only its contents lost) until Phase 3.
