# Plan: Medieval isometric life-sim ("one person in a living economy")

## Context
You want an open-world isometric game where the player is just one person inside a RimWorld-style simulated economy. Nothing appears from nowhere: everything is mined, farmed, hunted, cooked or crafted by someone. Towns grow, and people build houses or pay to have them built. The player has no special powers, but their actions can spread through the systems into famine, fire, plague or a ruined market. NPCs and the player share the same stats and skills, which improve with use. The setting is late medieval, with nothing modern.

**Decisions so far**
- **Platform and presentation**: Godot 4.7.2, direct real-time control (WASD), 2D hand-painted isometric environments with 3D-rendered character sprites.
- **World**: a procedural, seamless, open world each game.
- **Death and saving**: permadeath with **no reloading**. When you die, you continue the same world as another character or start a new one.
- **Goals**: sandbox play with optional soft ambitions.
- **Politics**: kingdoms and factions hold territory and go to war on their own. Reputation with each faction is an attribute on every character.
- **Ownership**: covers personal, shared, organizational, licensed, disputed and unowned property.
- **Economy**: a **money economy of specialists**: shops, paid services, trade between settlements and factions, regional resources, feudal dues.
- **Information**: news travels through rumors.
- **Release**: the game is released only once all phases are done.

**Where the details live**: the full, authoritative design is in **`docs/GDD.md`** (currently v0.4). Part A is the full design, Part B specifies Phase 1, and Part C holds specs already drafted for Phase 2. Part 1 below is a summary.

---

## Part 1 — Design summary (details in docs/GDD.md)

### Pillars
1. Everything comes from somewhere: only nature and the stockpiles at world creation are true sources.
2. You are one person: the player is an NPC with a human controller.
3. Consequences emerge from systems, never from scripts.
4. The world remembers: witnesses, gossip, the chronicle.
5. Kingdoms rise and fall without you.

### Time, world and travel
- **Calendar**: a 40-minute day, 4-day seasons, a 16-day year.
- **Sleep and time controls**: sleep is required. You can pause, sleep, wait, or ride a cart; sleeping, waiting and riding fast-forward the world and can be interrupted. There's no other speed-up.
- **Saving**: one autosave per world, and no reloading.
- **Lives and history**: adults at 14, most die between 40 and 60. 100 years of history are simulated before play.
- **The map**:
  - **Shape**: a seamless, open, walkable map, 16,384² tiles by default (~25 km across), 80–150 settlements and 3–5 kingdoms.
  - **Resources**: spread unevenly, so places have to trade.
  - **Streaming**: the map streams in 32×32-tile chunks.
- **Travel**: about 3 tiles per second on foot. **Scheduled carts** run on specific routes for passengers and freight.
- **Distant areas**: they run as **summary settlements**. People always exist as records, and nothing is invented when you arrive.
- **Day and night**: light levels from the sky, hearths, ovens, forges, torches and fires set how far people see, and therefore who witnesses what.

### Characters
- **Attributes**: 6 (1–10).
- **Skills**: 19 skills (0–20) that grow with use.
- **Faction Reputation**: one value per faction (−100 to +100).
- **Opinions**: what each person thinks of each person they know (family +40, household +30, neighbors +10). Trades, help, theft and debts move them.
- **Needs**: Hunger and Rest now. Mood, Warmth, Thirst and Hygiene come later.
- **Traits, status and rank**: traits, free or serf status, and a rank in a faction.
- **Work and combat**: work uses light minigames (Phase 2), and combat is skill-weighted action (Phase 2). In Phase 1 everyone uses timed actions with skill rolls, and the bow is the only weapon.
- **Starting out**: a random generated life (Phase 2). Phase 1 uses a fixed lodger start.

### Economy
- **Specialists**:
  - Most people don't grow their own food. Craftspeople sell what they make from **shops** and buy food.
  - **Services** are paid for: milling, baking, lodging, meals, rides, freight, repairs, guarding, healing, letters.
  - Coin is the normal way to pay, with **payment in kind** as a fallback. **Credit** between neighbors comes in Phase 2.
- **Retail vs. bulk**:
  - **Shops**: sell any quantity at about 1.25× the reference price.
  - **The board**: trades **bulk lots** at about the reference price, so buying in bulk is cheaper.
  - **Market days**: towns hold them, with stalls.
- **Household planner**:
  - **When**: every dawn.
  - **Targets**: needs (food, seed, fuel, tools), obligations, and wants (Phase 2).
  - **Producing for sale**: specialists keep working their trade while it's profitable.
  - **Outputs**: a work agenda, bulk orders, and rationing (fewer meals, then buy, then eat the seed, then steal).
- **Trade**:
  - **Who carries goods**: carters, peddlers, merchants, and caravans with **guards**. All of these are jobs.
  - **Between factions**: tolls, tariffs, treaties, embargoes, smuggling.
  - **Disasters**: trade softens local disasters.
- **Feudal dues**:
  - **To the lord**: the lord's share (a tenth of the harvest in kind), rent, labor days (serfs), and fees for the lord's monopoly mill and oven.
  - **Licences**: needed to hunt or fell in the lord's forest. Residents may gather deadwood.
  - **The Church's tithe**: arrives in Phase 4.
  - **Lords spend** anything above their coffer target.
- **Money**: coin comes only from mined silver struck at licensed mints. Prices are free unless a faction's law adds a rule.

### Ownership, law and consequences
- **Ownership**: each record holds an owner, a holder, and use rights (issued, lent, rented, communal, entrusted, licensed). Claims sit underneath, and each faction's law decides which claim wins.
- **Crimes and reputation**: crimes are known only if witnessed. Witnesses report them, and faction reputation changes.
- **NPC food theft rule**: an NPC steals when its Hunger is at or below 15, its household has no food, it can't buy any, and it thinks it's unseen. At 5 or below it steals even when watched.
- **Consequences**: fire, famine, ecology, disease, migration and war all emerge from the systems.

---

## Part 2 — Technical architecture (Godot 4)

- **Language**: GDScript to start. The simulation core is kept separate from scene nodes, so slow parts can move to C# or a GDExtension later.
- **Rendering**: one `TileMapLayer` per loaded chunk (isometric, 128×64), Y-sorted objects and characters, a camera that follows the player.
- **Character art pipeline**: 3D models with painted textures, baked by a Blender script (`tools/sprite_baker/`) into layered 8-direction sprites and stacked at runtime.
- **Coordinates**: the simulation uses integer tile coordinates. Rendering uses a **floating origin**.
- **Streaming**:
  - A `ChunkStreamer` loads a ring of chunks on a background thread.
  - In Phase 1 the whole small map is simulated in memory, so streaming affects only what's rendered and the tile data.
- **Pathfinding**: `AStarGrid2D` locally, plus a coarse graph of chunks and roads for long routes.
- **Simulation loop**: a fixed tick, with systems on different schedules:
  - every tick: movement and jobs
  - every few ticks: needs, fire, light
  - hourly: growth, spoilage, animals, weather, rumors
  - daily: planners, board prices, settlements, migration, aging, claim decay, summary settlements, faction AI, war
  - pre-history: the daily systems in coarse steps
- **Entity model**: a `Pawn` holds attributes, skills, needs, inventory, traits, `faction_rep`, opinions, status and rank, plus a `PlayerController` or `AIController`. Swapping controllers is how you take over another person.
- **Strategic layer**: `Faction`, the province map and `Army`.
- **Ownership**: an `Ownership` record holds an owner, claims, a holder and use rights. It's a shared service the AI, law, trade and UI all query.
- **Event bus and chronicle**: typed events, with subscribers for witnesses, rumors, the chronicle and the UI.
- **Saving**: a versioned save holds the seed, the global simulation state, and only the chunks that differ from the seed. There's one autosave slot per world.
- **Engineering constraints**:
  - The simulation never depends on *when* a chunk finishes loading.
  - Switching between detailed and summary simulation loses nothing.
  - Dead people from the pre-history are compacted into ancestor records.
- **Testing**: GUT unit tests, plus a headless runner (`Godot_v4.7.2-stable_win64_console.exe --headless`).

### Dev tools (built alongside the game, starting in Phase 1)
- **Determinism**: seeded random number generators for each system, a fixed tick and stable processing order, a daily world-state hash, and recording and replay of player input.
- **Time control**: pause, single-tick stepping, 1–100× speed, and no speed cap headless.
- **Inspector**: the full state of any person, item, building, tile, settlement or faction, including the AI's scoring breakdown, ownership and claims, and an item's production history.
- **Economy dashboard**: prices, stock, production and consumption, coin flow, and population for each settlement.
- **Strategy view**: provinces, armies and relations (from Phase 4).
- **Conservation ledger**: every item and coin created, consumed or destroyed, with the cause.
- **Overlays**: fertility, ownership, fire, light, provinces, reputation, pathfinding, level of detail.
- **Debug console**: time, teleport, reputation, fire, drought, item spawns (tagged dev-spawned).
- **Snapshots**: save, compare and jump back (dev builds only).
- **Headless runner**: simulates N days from a seed, exports CSV stats, and fails if a rule is broken.

### Proposed project layout
```
docs/GDD.md
game/project.godot
game/data/{items,recipes,buildings,workstations,plants,animals,skills,factions,troops}/*.tres
game/scripts/sim/      world_state.gd, sim_clock.gd, rng_streams.gd, needs_system.gd,
                       job_system.gd, growth_system.gd, fire_system.gd, light_system.gd,
                       weather_system.gd, household_planner.gd, market_board.gd, shops.gd,
                       services.gd, obligations.gd, cart_route.gd, opinion_system.gd,
                       ownership.gd, reputation_system.gd, settlement_system.gd,
                       summary_settlement.gd, rumor_system.gd, lifecycle_system.gd,
                       migration_system.gd, animal_population_system.gd, mint_system.gd
game/scripts/world/    chunk.gd, chunk_streamer.gd, floating_origin.gd, route_graph.gd
game/scripts/dev/      inspector.gd, ledger.gd, economy_dashboard.gd, strategy_view.gd,
                       overlays.gd, console.gd, snapshots.gd, state_hash.gd
game/scripts/strategy/ faction.gd, province_map.gd, faction_ai.gd, diplomacy_system.gd,
                       war_system.gd, army.gd, battle_resolver.gd
game/scripts/entities/ pawn.gd, item_stack.gd, building.gd, plant.gd, animal.gd
game/scripts/ai/       ai_controller.gd, utility_scorer.gd, job_givers/*.gd
game/scripts/player/   player_controller.gd, interaction.gd, timed_action.gd
game/scripts/worldgen/ world_planner.gd, chunk_generator.gd, history_sim.gd
game/scripts/save/     save_manager.gd
game/scripts/ui/       hud.gd, inventory_panel.gd, trade_panel.gd, crafting_panel.gd,
                       (Phase 2: paperdoll.gd, journal_panel.gd), known_map.gd
game/scenes/           main.tscn, world.tscn, pawn.tscn, ui/*.tscn
tools/sprite_baker/    Blender scripts that render 3D models to layered sprite sheets
game/tests/            GUT tests + headless_sim.gd
```

---

## Part 3 — Phased build plan

**Current focus: Phases 0–1.** The later phases are the roadmap and get detailed planning later.

**Phase 0 — Design doc.** `docs/GDD.md` is written (v0.4) and under review with you.

**Phase 1 — "Living Economy"** (the first playable build). A hamlet and a small market town (Hale Market, about 30 people) on one walkable map of about 576 × 192 tiles, roughly 600 m apart along a road. The full spec is in the GDD, Part B.

**1a — Simulation core and dev tools.** You watch it through the inspector rather than play it. Built in this order, with each step testable:
1. Project scaffold, chunks, streaming, floating origin, placeholder tiles, free camera. Clock, seeded randomness, fixed tick, state hash. The headless runner and ledger from the start.
2. Data Resources for the slice: items, recipes, workstations, plants, animals, skills.
3. Pawns: attributes, skills, Hunger and Rest, traits, faction reputation, opinions, status, weight-only inventory. The ownership core with licences and commons.
4. The production chains (wood, deadwood, charcoal, grain, hunting, cooking, salting, smithing) as timed actions with skill rolls, utility AI, and the **household planner** (needs, obligations, producing for sale).
5. **Shops** (retail), the **bulk board**, **services**, the lord's dues, licences and fees, **market days** in town, and the **cart route**.
6. Seasons and weather, day and night with light, crops, spoilage, deer, fire with accidental sources.
7. Saving (seed + global state + chunk changes) and the starting state (early spring, last year's stores).
8. Throughout: the inspector, console, overlays and economy dashboard.

- **Done when**: a 60-day headless run keeps both settlements stable, two runs from the same seed hash identically, the ledger is clean, and saving and loading gives back the same state.

**The order from here (D24, D28)**: the player side waits until the whole economy is built and balanced. Phase 1c's economy work comes first, the content before the balance pass, and only then 1b and the checks that need the player. NPC food theft (step 9) is built but switched off until the balance pass (D28).

**1c — A living economy and the success test** (before 1b). Steps 9 onward, each split into parts with a check-in after each:
9. **Theft and witnesses** (done): 9a the NPC food theft rule (GDD §17, §37); 9b witnesses report to the reeve or the steward, with the opinion and faction reputation changes. Switched off until step 14, and on since 14e3 (D50, D54).
10. **Credit and wants** (Phase 2's §C3, D25): credit between neighbours (done). Wants in place of the comforts were built and taken out again (D32): they cost lives while the producers' trades don't pay. They came back in the balance pass (14e2, on by default).
11. **Hired labour and wages** (D33, D34, done): a labour market on the boards. 11a the board and the farms' hands; 11b the woodward's hands and haulers making trips to the other board.
12. **New production chains** that use what the map already has, a part each: 12a tanning and leatherwork from the deer's hides (done, D35; then 12b0, D36: fixes for the two known causes of collapse), 12b flax and linen (done, D38), 12c pottery (done, D39; the need for a pot off until the balance pass, D40). Brewing from the grain waits until after the balance pass (D37), since grain already runs short before the harvest.
13. **NPC routines** (done; D41, D64 a): 13a evenings together at the cross or square (opinions rise; credit back at +20; no torch for the walk, D65), 13b feast days at Midsummer and Harvest home (no trade work but the woodward's, D66; the lord feeds the village).
14. **The balance pass** (before step 13, D41; D42 a: the target is GDD §42 on all 16 seeds with theft, wants and pots on and nobody starving in an ordinary run; the parts 14a the budget (done), 14b food (done: a grain margin, D43), 14c the trades that pay (done: the assize and the bakers' lease, D44; the woodward's flail), 14d fuel (the woodward's woodpiles done, D45; winter fuel laid in over summer and autumn, D46; the woodward's long days, D47; done, winter fuel rechecked at 14f, D48), 14e pots, wants and theft switched on one at a time (pots 14e1, wants 14e2 with D53, theft 14e3 with D54: done), 14f the labour board judged (done: hired haulers paid; kept, D56; trips for winter fuel, D57), 14g the rest of GDD §42 (D58: measured in the survey; bad years let bite, D59; the wants trip, D60; salt out of the check, D61; the woodward's carriers, D62; the wants trip after work and winter fuel before wants, D63): done; the balance pass ends), with NPC food theft switched back on and §C3's wants tried again in place of the comforts (D30, D32): the hamlet runs a small grain surplus, the town a small deficit, and they trade. With it: the town's winter fuel (D22), the broke producers who die first, town firewood at its cap, and the stability checks of GDD §42.
15. **The success test, without the player** (15a the burned-barn test, done: judged by D67 a, it passes): burning the hamlet's barn spikes local prices. Households with coin buy from Hale Market and those without ration, eat their seed and steal, and the town's price rises too, with no scripting. With it, the scripted consequence tests (15b, done: `tools\accept.cmd` makes GDD §42's other checks without the player, and all pass on 16 seeds; the carter's household keeps to the cart, D68 a; retail vs bulk judged as it was, D69 a). Then 15c, fuel and coin (D70 a): the town's firewood (at its cap, the woodward running out in later years, winter fuel for the town's poorest; first part done: the worn-out axe replaced, grain when there's no bread, and the cause found, the woodward's walk to the trees; second part done: coppice and the log drag, D72 a, winter fuel in for 92%) and something for the hamlet's coin (D75; the grain gap, D73, and the woodward's firewood to town, D74, asked with it); then the survey's checks are judged as D67 judges the burned-barn test (each on 12 seeds of 16 or more; winter fuel in for three quarters of household-winters or more).
- **Done when**: the burned-barn test passes and the §42 checks that don't need the player pass.
- Phase 4's trade network waits for the bigger world.

**1b — The player side** (after the economy).
- **Your character**: the fixed lodger start, with WASD movement and interaction.
- **Actions**: timed actions, the bow (hold to draw, release), torches and *set alight*.
- **Trading and travel**: the trade panel (counter, board, services, stalls), riding the cart.
- **Time, saving and death**: pause, sleep and wait; the no-reload autosave; on death, take over another resident or start a new world.
- **Interface**: the HUD, a simple inventory, the crafting panel.
- **Done when**: a manual checklist passes: walk to town, buy retail and bulk, ride the cart, gather deadwood and sell it, hunt with a bow, bake using the oven service, sleep, pause, quit and continue. Then the last of 1c: replaying a recorded play session to the same hash.

**Deferred: to be designed later**
- Mood, Warmth, Thirst, Hygiene
- Odd jobs, hired labor and wages (needed by Phase 4 for caravan guards)
- Debt enforcement
- The per-NPC desperation and willingness-to-steal system

**Roadmap (later, not in current scope)**

**Phase 2 — The Player's Hands.**
- **Work and combat**: minigames, melee combat with the weapon table, injuries and NPC confrontation.
- **Inventory**: the full paperdoll and bulk.
- **Starting out**: the random starting life.
- **Information**: rumors, the rumor journal, and price knowledge through rumors.
- **Economy**: credit between neighbors and planner wants.
- The specs are already drafted in GDD Part C.

**Phase 3 — Building and property.**
- **Building**: blueprints, materials, building it yourself or hiring a builder.
- **Property**: plots and deeds, renting, room detection, rebuilding after fires, housing-driven growth.
- **Hauling**: handcarts and pack animals.
- **Art pipeline proof**: one character with two outfits baked and running in the game.

**Phase 4 — World, factions and the trade network.**
- **World**: the seamless 16,384² world with full streaming, summary settlements and LOD switching, two-level pathfinding.
- **Factions**: provinces, 3–5 kingdoms, treasuries and taxes, borders, faction laws.
- **Trade network**: merchants, peddlers, caravans, guards (needs hiring and wages), regional specialization, tolls and tariffs, price laws, longer cart routes.
- **People**: aging, births, deaths and families; migration; serfdom's effects.
- **Money and Church**: mints, and the Church's tithe.
- **History**: the 100-year pre-history.
- **Animals and information**: regional animal populations, rumors spreading between settlements, the known-world map.
- **Ownership**: organizational ownership and livery.
- **Dev tools**: the strategy view.

**Phase 5 — Diplomacy and war.**
- **Strategic layer**: faction AI, diplomacy, reasons for war, rebellion.
- **Fighting**: levies, armies that need supply, battles, sieges and raids, treaties.
- **War's wider effects**: loot and conquest claims, war refugees, embargoes.
- **Player roles**: enlisting, mercenary work, profiteering.

**Phase 6 — Consequence systems.**
- **Nature**: ecology, extreme weather and crop failure.
- **Disease and lies**: disease, false rumors and propaganda.
- **Law**: per-faction law, ownership disputes and claim decay, deducing crimes.

**Phase 7 — Life and legacy.** Ambitions, heirs and inheritance, the full death flow, inherited reputation, the Chronicle screen.

**Phase 8 — Content breadth.** Mining and silver, bloomery iron, tanning and leatherwork, textiles, brewing, pottery, medicine, coin debasement and forgery, ox carts and river boats.

**Phase 9 — Presentation.** Hand-painted environments, the full sprite baking, heraldry, animation, audio, interface polish.

---

## Verification
- **Phase 0**: the GDD is reviewed with you.
- **Phase 1** (the full list is in GDD §42):
  - **Determinism**: identical daily hashes from the same seed, and a recorded session replays to the same hash.
  - **Ledger**: no unexplained item or coin changes.
  - **Stability**: a 60-day headless run with no player. Both settlements survive, prices stay in bounds, the deer stay above 4, and the forest isn't cut bare.
  - **Planner**: in a normal year every household keeps its seed and has its winter fuel in stock by the start of winter.
  - **Trade**: the hamlet sells grain and buys tools and salt, the two grain prices stay within about 1.3× of each other, and neither settlement's coin drifts more than ±30% over 60 days.
  - **Retail vs. bulk**: a board lot costs less per unit than buying at a counter.
  - **Cart**: runs on schedule, carries passengers and freight, and riding can be fast-forwarded and interrupted.
  - **Success test**: the burned-barn chain described above.
  - **Seasons**: spring sowing, harvest by early autumn, and frost killing unharvested fields in winter.
  - **Light**: a theft in the dark goes unwitnessed, the same theft by a hearth is reported, and a torch doubles the distance you can be seen from.
  - **Rights**: felling without a licence is theft if witnessed, and gathering deadwood is allowed.
  - **Saving and death**: there's no load option, a save round trip gives an identical hash, and dying offers a takeover or a new world.
  - GUT unit tests for recipes, board matching, retail pricing, the planner, needs and ownership checks.
- **Later phases**:
  - **Phase 2**: a witnessed theft reaches the next settlement only after a traveler carries the rumor.
  - **Phase 4**:
    - **Streaming**: walk edge to edge with no seams.
    - **Saves**: the save grows only with chunks that changed.
    - **Pre-history**: finishes in a few minutes and gives a believable world.
    - **Summary settlements**: switching to full detail and back loses nothing.
    - **Migration**: a disaster sends households to the places they know of, without inventing anyone.
  - **Phases 4–5**: a 10-year headless run includes at least one war, provinces change hands, and no faction takes the whole map.
  - **Phases 5–6**:
    - Issued armor becomes theft after desertion.
    - Battlefield loot is disputed until claimed.
    - Reputation passes along alliances.

## Release
No early cut: the first release comes after all phases (1–9) are done. Each phase ends with a playable internal build that passes its checks.

## Next action
Step 14f is done (the labour board kept, D56; trips for winter fuel, D57). 14g's first part is done: the survey makes GDD §42's stability and trade checks (D58). The balance pass (step 14) is done: 14g ended with D63 (576 of 576 alive in 60 days on 16 seeds; what's left of GDD §42 is in docs/STATUS.md). Step 13, NPC routines, is done (13a evenings, D64 and D65; 13b feast days, D64 and D66). Step 15: 15a, the burned-barn test, is done (`tools\barn.cmd`) and passes as D67 a judges it. 15b is done: `tools\accept.cmd` makes the §42 checks that don't need the player, and every one passes on all 16 seeds since the carter's household keeps to the cart (D68 a). 15c's first part is done (the woodward's axe worn to nothing is bought again; grain when there's no bread; the town's firewood traced to the woodward's walk to ever more distant trees), and its second (coppice and the log drag, D72 a). Next: the answers to D73–D75 (the grain gap, the woodward's firewood to town, the hamlet's coin); then the survey's checks are judged.
