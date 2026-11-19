# Medieval life sim (working title)

One ordinary person in a living medieval economy. The design lives in [docs/GDD.md](docs/GDD.md).
The Godot 4.7.2 project is in [game/](game/).

## Running it (Windows)

| Command | What it does |
|---|---|
| `tools\run.cmd` | Opens the game: the Phase 1 map with a free dev camera and the dev HUD |
| `tools\test.cmd` | Runs every unit test headlessly (exit code 1 on failure) |
| `tools\sim.cmd --days=60 --twin` | Simulates 60 days headlessly, checking the ledger and that two worlds from the same seed hash identically. Add `--reload` to save the world to a file and load it back halfway through every day (with `--twin`, the twin runs on without saving, so the run checks that saving loses nothing) |
| `tools\survey.cmd` | The balance survey: runs seeds 1–4 for 60 days each and prints the alive counts every 10 days, who died when and why, the staple price ranges, what spoiled and who holds the coin, then a summary table. At the start of each winter it checks every household kept its seed and has its winter fuel in (GDD §42), and the summary shows how many were ready each winter. Options: `--seeds=1-4` (or `1,3,7`), `--days=N`, `--every=N`, `--no-dry-loss` (dry spells cost the wheat nothing), `--deaths` (list every death). Takes a few minutes |
| `tools\budget.cmd` | Writes [docs/economy-budget.md](docs/economy-budget.md): every household's coin income, costs and work for one normal year at base prices. Try other prices with `--price=grain:1.2,bread:1.1 --summary` |
| `tools\edit.cmd` | Opens the project in the Godot editor |

The scripts expect Godot at `C:\Godot`. Set `GODOT` (console exe) or `GODOT_GUI` to override.

Game options (after `tools\run.cmd`): `--seed=N`, `--focus=x,y`, `--zoom=z`, `--paused`, `--advance-hours=N`, `--screenshot=path.png`, `--watch=Name` (follow one villager by given name and show what they're doing; F3 toggles following), `--empty` (no starting village), `--hover=x,y` (describe that tile as if the mouse were on it, for screenshots), `--continue` (go on with the seed's saved world), `--no-save` (don't write the autosave), `--inspect=x,y` or `--inspect=pawn:12` (open the inspector on a tile or on anything, for screenshots).

Saving: the game autosaves the world to its seed's one slot (`user://saves/world-<seed>/autosave.save`; on Windows under `%APPDATA%\Godot\app_userdata\Medieval Life Sim (working title)`) when you quit and every 10 real minutes. `--continue` goes on with it (with `--advance-hours=N`, run on N hours from where it was saved); a plain start makes a new world, which replaces the slot at its first autosave. If `--continue` can't load the save, the game starts a new world with the autosave off, so the save is kept. Screenshot runs and `--empty` never save. In the game, F5 takes a dev snapshot in memory and F9 goes back to it. The HUD's Save line shows when it last saved or loaded and the snapshot; a Loading line shows any problem loading (why a save didn't load, or its warnings). The full no-reload rule (always continue, no way back) comes with Phase 1b's menu. Hover over anything to see what it is, who owns it, what it holds, or what a person is doing. Hovering over a home also shows that household's plan for the day: food and fuel in days, rationing, coin and savings, the work agenda, its orders for the board, any trip to the other settlement's board, what it has bought but not yet carried home, its errands (shopping, tools at the smith's) and any dues it owes the lord. A trade's home also shows its shop: open or shut, and what it has for sale at what price. Hovering over the mule cart shows where it is or is going, its next departure, who is aboard and its load. Hovering over the hamlet's market cross or the town square shows that board: reference prices, and what is wanted and offered.

The HUD's second line is the weather: temperature, the day's rain or storm (or how many dry days in a row), the wind, the part of the day, the sky light and, at night, the moon. The map darkens with the sky light, and the tiles that hearths, ovens, forges and torches light glow by the light they add, exactly as the simulation counts it (walls keep it in). Hovering over any tile starts with its light: the sky's share, what each fire or torch adds, and how far away someone standing there is seen (by a person of average Perception, with and without a torch). Someone carrying a lit torch holds a flame, and hovering over them shows how long it has left. Hovering over a field shows its yield after a dry spell. The lord's deer graze in the forest (a "!" over one that's running); hovering near one shows what it's doing, its health, any arrows in it, the herd's size and how close someone can come before it runs, and the hunter's home shows the herd, his venison and what he wants before he hunts again. Food in any store or pile shows how fresh it is (100% fresh to 0%, when it's thrown away). Burning tiles show flames and glow at night; hovering over one shows what's burning, its intensity and the fuel left, over anything else how readily it would burn, and burned-out buildings are drawn charred, as are burned-out tiles for the 4 days they can't burn again.

`tools\sim.cmd` prints a line about the villagers, one about the day's weather (with the wheat's yield and any frost), one about the boards (deals, staple prices, trips, where the cart is and the carter's coin), one about the deer (the herd, the day's kills and births, the hunter's venison, arrows and coin, and smoked venison's price on each board) and what spoiled, each day; at the end, which jobs were taken and which failed, everything that spoiled, the crimes and how many anyone witnessed, the deer killed and born and the meals of venison eaten, who died, on which day, of what, and with how much coin their household held, the alms of the lord's grain given, by trade, how many rounds of work were begun in the dark and how many torches were lit, and the fires: how each started (also printed on the day it starts), the tiles that caught and burned out, the alarms raised, the buckets thrown and the tiles put out, the buildings burned, the goods lost and anyone killed.

Dev keys: WASD or arrows to pan, mouse wheel to zoom, middle-drag to pan, Space to pause, `.` to step one tick, 1-7 for 1x-100x speed, F1 for help, F2 for chunk borders, F3 to follow the watched person, F5 to take a snapshot, F9 to go back to it, left click to inspect, Backspace to go back in the inspector, Esc to close it.

The inspector (left click on the map): a panel on the right with the full state of the most specific thing on the tile (a person before their house); its header lists everything else there. Every name in it is a link: people, households, buildings, stations, the cart, animals, tiles, settlements, the faction, item types and single stacks. A person shows their needs, attributes, skills, traits, what they carry and wear, their action queue, every job giver's offer as the AI would score it now (the one marked `>` is what it would pick), their opinions, reputation, what they own and claim, the rights they hold and their crimes; "follow" points the camera at them. A household shows its members, coin, places, stores, shop, plan, dues and grants; a settlement its households, population and board; an item type where all of it is now, its board prices and the ledger's record of what was made, used and lost, by cause, today and over the last 7 days. The panel updates 4 times a second; inspecting never changes the world.

## Layout

```
game/data/              content, one .tres per definition: items, recipes, workstations, plants, animals, skills
game/scripts/data/      the definition classes (ItemDef, RecipeDef...) and ContentDB, which loads and validates them
game/scripts/sim/       the simulation: clock, random streams, systems (needs, skills, opinions), ownership, world state (no nodes)
game/scripts/entities/  people (Pawn), item stacks, inventories, households
game/scripts/strategy/  factions
game/scripts/world/     terrain, chunks, the world map, streaming, floating origin, placeholder tiles
game/scripts/worldgen/  the world plan and chunk generator
game/scripts/save/      saving and loading a world (SaveManager)
game/scripts/dev/       dev tools: state hash, ledger, camera, HUD, overlays, the inspector
game/tests/             unit tests (tests/unit), the test runner and the headless sim runner
```

## Rules the code keeps
- The simulation advances only in fixed ticks (0.1 real s = 3.6 in-game s) and never reads frame time.
- Every system draws from its own named random stream, derived from the world seed.
- Each midnight, the world records a SHA-256 hash of its whole state and checks the conservation ledger.
- Chunks are generated from the seed on demand, on any thread, in any order; only tiles changed since generation are stored.
- Rendering uses a floating origin; the simulation uses integer tile coordinates.
- A save (`SaveManager`) holds a header (format, version, content hash, seed, date), the whole simulation state and only the map tiles changed since generation. A loaded world hashes the same, saves to the same bytes and runs on exactly as the saved one would have. Every piece of world state needs a `get_state()` (hashed and saved) and a matching `from_state()` or `set_state()`, and holds plain data with ids, never object references. Saves are zstd-compressed, written to a temporary file, read back to check, then moved into place: a save that can't be written leaves the old one as it was. A save from a newer version, a file cut short, or one holding an item, workstation, building, animal or recipe the content no longer has won't load; one made with different content or different map generation (the header's map fingerprint) loads with a warning, as does one whose systems don't match the world's.
- Item quantities are whole numbers: grams for goods sold by weight (grain, flour, venison, salt), pieces for everything else. Prices are per kg or per piece, as in the design doc.
- Each content file's id matches its file name. `tools\test.cmd` checks every reference, that every made item has a recipe, and that every item has a use.
