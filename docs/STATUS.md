# Status

Where the build stands and what each finished part found. The newest is at the top of each list. Open design questions live in [DECISIONS.md](DECISIONS.md); the phases and steps in [PLAN.md](PLAN.md).

## Now (2026-11-19)
- **Phase 1a**: steps 1–5 are done, plus a balance pass. Step 6 is under way in parts: 6a, 6b and 6c are done; 6d (deer and hunting) is next, then 6e (fire).
- **Tests**: 195 pass. Twin runs are clean.
- **Biggest open problem**: the food margin (below). The decisions it waits on are D1–D4 in DECISIONS.md.
- **Balance numbers**: `tools\survey.cmd` (60 days, seeds 1–4) gives the alive counts, deaths, price ranges, spoilage and coin in one report. Run it before and after any change that touches food, prices or work.

## The food margin
- **Before 6a** (no weather): the 60-day run (seed 1) ended with 30 of 36 alive. The hunter starves (no hunting until 6d), and the smith and the hamlet bakers go broke while coin pools with the carter, shop, inn and reeve.
- **After 6a, with dry-spell losses**: the region has no spare grain. 60 days end with 7 (seed 1, a 30% year), 26 (seed 2, 6–8% losses), 12 (seed 3) and 15 (seed 4) of 36 alive. The market works (grain bids reach 3–4f/kg); there is simply no grain left before harvest.
- **After 6b, spoilage made it worse** (60 days, seeds 1–4):
  - With dry spells: 13, 9, 9, 9 alive (before 6b: 7, 26, 12, 15). Without dry-spell losses: 24, 24, 7, 13 (before: 30, 17, 19, 31).
  - Per 60 days about 100–300 loaves, 85–180 pottage (leftovers of 2-meal batches) and, in collapsing runs, 20–230 unthreshed sheaves spoil: roughly 60 kg of grain a year before the sheaves, most of the margin. Bread is the biggest item (bakers and the carter).
  - Town bread runs dearer (2–2.7f around days 8–14, before 1.6–1.8f) because it can't pile up.
  - "eat: the food was gone" failures rose (about 10 a day): people walk home for a portion someone else just ate. Time lost, not food.

## Done

### 6c: light and sight
- **Code**: `sim/light.gd` and `sim/sight.gd`, worked out on demand.
- **Light**: the sky outdoors, half of it indoors; a lit hearth, an oven or forge in use, and a lit torch add light fading evenly to 0 at their radius; it adds up to 1. Walls stop it (a building's fire lights only that building; buildings shade the outdoors).
- **Sight**: `(8 + Perception) x light`, min 2, doubled for a torch carrier; only the awake; walls block it (same building or a clear outdoor line).
- **Witnesses**: `WorldState.record_crime` stores who saw it (`"witnesses"` on the crime event). Reporting, opinions and reputation come in 1c. No crimes happen in a normal year yet.
- **Torches**: `Pawn.torch_until`. JobSystem actions `light_torch` (at a lit fire, 1 min, uses the torch up through the ledger, burns 2 h) and `douse_torch`. Nobody uses them yet: the player in 1b; NPCs wait on D6.
- **Dev view**: the night map glows where fires and torches add light (`dev/light_layer.gd`, additive, on its own canvas layer); hover starts with the tile's light and sight range; people with a lit torch hold a flame.
- **Behaviour is unchanged**: the 16-day run's daily lines match 6b exactly (hashes differ only by the new pawn field).
- **Finding**: in winter about a third of outdoor time is in the dark, mostly walking: about 14 h of actual work in the dark over the 4 winter days (seed 1). See D5.

### 6b: spoilage
- **Code**: `sim/spoilage_system.gd` (hourly) ages every perishable stack wherever it is; winter and the barn (`WorkstationDef.spoil_rate` 0.5) each halve the rate; spoiled batches are destroyed through the ledger ("spoiled"). Batches merge only within 10% of their life (`ItemStack.MERGE_SPAN`) and inventories keep them oldest first, so everything uses the oldest first. Starting food has aged through the winter.
- **AI changes for it**:
  - Cooks cook for the members who'd eat now (`AIContext.eaters_now`), not a standing pot.
  - The inn tapers its meals for sale towards closing and has no reserve of its own.
  - Bakers knead only a whole bakeable batch.
  - A perishable's stock for sale starts at one lot and drops by what spoiled on the household in the last 3 days (`Household.spoiled`).
  - Unsold perishable asks drop 25% a day (not 10%).
- **Tried and reverted**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut and selling stale goods below cost (no less waste, no better survival).

### 6a: weather, daylight, temperature and crops
- **Code**: `sim/weather.gd` (state and questions: sky light, temperature, rain, dry spells, wind, moon) and `sim/weather_system.gd` (draws each day at midnight).
- `FloraSystem` is now hourly: frost kills unharvested wheat, summer dry-spell days cut the yield (7.5% a day, to 70%).
- Rain slows walking on dirt.

### Steps 1–5 and the balance pass
- Steps 1–5 as in PLAN.md.
- **Balance pass**: one clearing price at dawn, never selling below cost, forest regrowth, banked hearths, 5 bundles a log, comforts split 40/40/20, and non-farm households eat about half bread.
- `docs/economy-budget.md` (from `tools\budget.cmd`) is stale since this pass (4 bundles a log, unbanked hearths).
