# Game Design Document

**Working title:** TBD. A medieval isometric life-sim.
**Engine:** Godot 4.7.2
**Status:** Draft v0.4 (Phase 0)
**Current build focus:** Phase 0 (this document) and Phase 1, **"Living Economy"**: a hamlet and a small market town on one walkable map.

- **Part A** is the full game design.
- **Part B** specifies Phase 1 in implementable detail.
- **Part C** holds specs already drafted for Phase 2 ("The Player's Hands").

Every number is a tunable starting value, not a final balance. Items marked **(deferred)** are acknowledged but will be designed in a later phase.

**Phases**

| Phase | Name |
|---|---|
| 0 | Design doc |
| 1 | Living Economy |
| 2 | The Player's Hands |
| 3 | Building & Property |
| 4 | World, Factions & Trade Network |
| 5 | Diplomacy & War |
| 6 | Consequence Systems |
| 7 | Life & Legacy |
| 8 | Content Breadth |
| 9 | Presentation |

---

# Part A — Full design

## 1. Vision
You are one ordinary person in a living medieval world. Everything around you is made by someone: grain is grown, flour is milled, bread is baked, timber is felled, coin is struck from mined silver. Towns grow and shrink, lords rise and fall, and kingdoms go to war, all whether or not you are involved. You have no special powers. But one burned granary, one hoarded harvest, or one stolen tabard can spread through the world's systems into famine, fire, war or ruin.

### Pillars
1. **Everything comes from somewhere.** Every item has a production history. The only true sources are nature (plants growing, animals breeding, ore deposits that run out) and the stockpiles that exist at world creation.
2. **You are one person.** The player is an ordinary person with a human controller attached. The player can only do what an NPC could also do.
3. **Consequences emerge from systems.** Nothing is scripted.
4. **The world remembers.** People witness things, gossip spreads, and a chronicle records history.
5. **Kingdoms rise and fall without you.** Factions follow their own goals.

## 2. Setting
Roughly 1300–1450, Europe-inspired, low-fantasy, with no magic. The technology includes watermills and windmills, bloomery iron, charcoal, horse carts, longbows, rare plate armor, and silver pennies.

## 3. Time
- **Clock**: one in-game day lasts 40 real minutes at 1× speed, so an in-game hour is 100 real seconds.
- **Calendar**: a season is **4 days** and a year is **16 days**.
- **Sleep is required**: going without it brings escalating penalties and finally collapse. With sleep fast-forwarded, a day costs about 27 real minutes and a year about 7 real hours.
- **Time controls (player)**:
  - **Pause** at any time.
  - **Sleep**, **wait** 1–12 hours, and **ride** a scheduled cart.
  - Sleeping, waiting and riding fast-forward the world, and are interrupted by danger, by someone addressing you, or by a fire alarm.
  - There's no other speed-up. Dev builds also have 1–100× speed and single-tick stepping.
- **Saving: no reloading.** Each world has one save slot, written on sleep, on quit, and every 10 real minutes. There's no manual save and no loading of earlier states. Dev builds have separate snapshots.
  - **What a save holds**: the seed, the whole simulation state, and only the map tiles that differ from what the seed generates. Loading generates the map again from the seed and puts the changes back, and the world goes on exactly as it would have without the save.
  - **Versions**: a save from a newer version of the game won't load, nor one holding something the game's content no longer has (an item, workstation, building, animal or recipe that was removed or renamed); the message names what's missing. One made with different content (items, recipes...) or with different map generation loads with a warning (D19; revisit before release).
- **Aging**:
  - Ages follow the calendar.
  - Adulthood comes at 14, and most people die between 40 and 60.
  - A generation is about 180 real hours.
- **100 years of pre-history** are simulated before play begins. Dead people are compacted into ancestor records.

## 4. Day, night and light
- **Daylight**: spring 12 h, summer 15 h, autumn 12 h, winter 9 h. Dawn and dusk each last an hour.
- **Light level** (0–1) is computed per tile:
  - **Sky**: day 1.0, overcast 0.7, dusk 0.5, moonlit night 0.25, moonless 0.1. Indoors gets half the sky's light, through the door and small windows.
  - **Light sources**: hearths, ovens, forges, torches and fires add light that fades evenly, from full at the source to nothing at its radius. Light adds up, to at most 1.
  - **Walls stop light**: a fire indoors lights only its own building, and outdoors a building casts a shadow.
- **Sight**: `(8 + Perception) × light at the target` tiles, minimum 2, in a straight line. Anyone carrying a torch can be seen from twice as far.
  - **Who sees**: only the living and awake.
  - **Walls block sight** as they block light: someone indoors is seen only by those in the same building, and outdoors a building between two people hides them from each other.
- **Darkness**: stealth works better in the dark, while work and aiming get harder. NPCs sleep at night, so there are few witnesses.
  - **Work in the dark**: a round of work begun where the light is below 0.3 takes 1.5× as long and comes out a little worse (its quality value −0.05). Walking is unaffected. A torch in hand, or a fire nearby, lifts the light above 0.3.
  - **Torches**: households keep 2 torches at home, made at their lit hearth (a bundle of firewood makes 2), unless they're short of fuel. Someone setting out from home while the sky is dark lights one first at the hearth (not when getting away from a fire or going to fight one, nor for the evening's walk to the gathering place and home, D65: the torches for it burned the winter's fuel); it burns 2 hours and is kept for the next trip out, and put out at home before bed or once it's light.

## 5. World
- **Seamless**: one continuous walkable tile map, with no overworld and no loading screens. One tile ≈ 1.5 m.
- **Size**: the default is 16,384² tiles (~25 km across). Small and Large are options.
- **Travel**:
  - **Walking**: about 3 tiles per second. Crossing the default world takes about 1.5 real hours.
  - **Horses**: roughly halve travel times.
  - **Scheduled carts** run on specific routes, at first between neighboring settlements and later on longer routes between towns. You can ride for a fare.
    - **Riding**: you sit in the cart while it really travels the road, and you can fast-forward like waiting.
    - **Goods**: the cart also carries goods for a freight fee.
- **Contents**:
  - **Settlements and factions**: 80–150 settlements among 3–5 kingdoms plus minor factions.
  - **Uneven resources** (fertile plains, pasture, forest, ore and silver, clay, salt, fish), so every settlement has to trade (§9.3).
- **Streaming**: the map is split into 32×32-tile chunks generated from the seed on demand. A coarse world plan keeps them consistent.
- **Simulation level of detail (LOD)**: near the player, the full simulation; far away, **summary settlements** (§5.1). People always exist as records. Nothing is invented.

### 5.1 Summary settlements (used from Phase 4)
- **What a summary settlement holds**:
  - its people as lightweight records (job, household, coin)
  - stock per good
  - counts of workstations
  - its fields and local resources
- **The daily step**:
  - **Production** per trade = workers × daily rate × skill factor, limited by the inputs in stock and the local resources.
  - **Consumption** = people × needs (food, fuel) + workshop inputs.
  - Spoilage is applied, and coin moves between household records as goods sell at the local price.
- **Prices**: `price = base × clamp((4 days × daily use ÷ max(stock, 1))^0.7, 0.25, 4)`, moving at most ±25% per day.
- **Trade**: carried on with neighbors by summarized carters and merchants along the route graph.
- **Rumors**: each summary settlement keeps a **rumor pool**, and visitors pick rumors up from it.
- **Switching to full detail**:
  - **When the player approaches**: the records become full characters, placed according to their schedule, and the stock is laid out in the stores that own it.
  - **When the player leaves**: the reverse happens.
  - Nothing is created or lost either way.

## 6. Playing the game
- **Starting out**: a random generated life with family, home, trade, skills, coin, relationships and an obligation. You can reroll. *(Phase 2. Phase 1 uses a fixed start.)*
- **Work**:
  - **Live work with light minigames**: rhythm, feel, timing, aim, or a cut sequence. Skill sets the range of possible results, and how well you play moves you within it.
  - **NPCs** roll skill instead.
  - **Skipping**: tasks 8 or more levels below your skill can skip the minigame.
  - *(Phase 2. Phase 1 uses timed actions with skill rolls for everyone.)*
- **Combat**:
  - **Style**: skill-weighted action. You aim, swing, block and dodge, while skill and attributes set speed, accuracy, damage and stamina.
  - **Large battles**: on-screen battles are capped at about 150 fighters.
  - *(Phase 2. Phase 1 has the bow for hunting only.)*

## 7. Characters (player and NPCs share one model)
- **Attributes** (1–10, average 5): Strength, Dexterity, Endurance, Perception, Intellect, Charisma.
- **Faction Reputation** (attribute, −100 to +100 per faction):

| Tier | Range |
|---|---|
| Hated | ≤ −75 |
| Hostile | −74 to −40 |
| Distrusted | −39 to −10 |
| Neutral | −9 to +9 |
| Respected | +10 to +39 |
| Honored | +40 to +74 |
| Sworn | ≥ +75 |

  - **How it changes**: only through witnessed deeds or gossip, and it passes along alliances.
  - **What it affects**: prices, legal treatment, access, hiring, rank.
- **Skills** (0–20, grow with use and decay slowly when unused). Each has a primary attribute:

| Group | Skills (primary attribute) |
|---|---|
| Land & animals | Farming (End), Animal Handling (Cha), Hunting (Per), Foraging & Fishing (Per), Woodcutting (Str), Mining (Str) |
| Crafts | Cooking (Per), Leatherwork (Dex), Tailoring (Dex), Carpentry (Dex), Masonry (Str), Smithing (Str) |
| People & mind | Medicine (Int), Speech (Cha), Leadership (Cha), Literacy (Int) |
| Conflict | Melee (Str), Archery (Dex), Stealth (Dex) |

  - **XP to reach level n**: `100 × n^1.5`.
  - **XP per use**: `base_xp × difficulty × (0.7 + 0.06 × primary attribute)`.
  - **Decay**: 1% of XP per day after 3 idle days, never below 50% of the peak level.
- **Needs**: Hunger and Rest. Thirst, Hygiene, Mood and Warmth are **(deferred)**.
- **Opinions** (−100 to +100, each person about each other person they know):
  - **Starting values**:

| Relationship | Starting opinion |
|---|---|
| Family | +40 |
| Same household | +30 |
| Neighbors in the same settlement | +10 |
| People known from elsewhere | 0 |

  - **What raises it**: fair trades +1 each (up to +20 from trading), help +5 (for example, joining the bucket line at their fire), an evening together at the gathering place +2 (D64; +1 a day net of the drift, up to +15 above the starting value).
  - **What lowers it**:
    - theft from them −40 (−15 for anyone who witnessed a theft from someone else)
    - an overdue debt −10 per day
    - gossip (Phase 2)
  - **Drift**: 1 point per day back toward the starting value.
  - **Effects**:
    - People won't trade with anyone they hold at −40 or lower.
    - Asking prices shift ±5% with opinion.
    - Credit needs +20 or higher (since step 13a's evenings, D64; +10 before, D31).
- **Traits and allegiance**:
  - Traits shape AI weights. Each person has 1–2. Phase 1 traits: **Greedy** (asks 15% more, saves twice as much), **Industrious / Lazy** (works about 2 hours a day more / less), **Frugal / Spendthrift** (spends half / twice as much spare coin on wants), **Quick / Slow learner** (skill XP ×1.25 / ×0.8), **Big / Light eater** (Hunger drains ×1.25 / ×0.8).
  - Local standing works as a modifier on top of Faction Reputation.
  - Each person has a status, **free** or **serf** (§9.5), and a rank in their faction.

## 8. Inventory, equipment and hauling
- **Weight and bulk**:
  - Carry weight is 25 kg + 3 kg per point of Strength, and bulk is 10 L in your hands plus containers.
  - Packs, handcarts, pack animals and carts add capacity.
- **Equipment**: a Diablo-style paperdoll (head, body, cloak, hands, legs, feet, main and off hand, belt, neck, two rings). Worn gear is drawn on the character.
- *(Phase 1 uses weight only, plus main hand, off hand and clothing. Bulk and the full paperdoll come in Phase 2.)*

## 9. Economy
- **Data-driven**: items, recipes, workstations, buildings, plants and animals are Godot Resources. Output quality depends on skill: Poor / Plain / Good / Fine / Masterwork. Tools wear out. Food spoils.
- **Households**:
  - Each owns coin, stock and property, and plans with the **household planner** (§10).
  - Members choose moment-to-moment work with utility AI: first what the planner needs, then the **most profitable work** they have the skills, tools and access for.

### 9.1 A money economy of specialists
- **Specialists**: most people don't grow their own food.
  - **Food producers**: farmers, herders and fishers feed everyone else.
  - **Craftspeople** sell what they make from **shops** at their workplace and buy food with the money.
  - **Service workers** sell their time and skill: milling, baking, lodging, meals, carting and rides, tool repair, guarding, healing, writing letters.
- **Payment**: coin is the normal way to pay. **Payment in kind** (a share of the grain for milling, a loaf for oven use) is a fallback.
- **Credit between people who know each other** *(brought forward to Phase 1c, §C3)*: a debt is an ownership *claim*, which the debtor's planner treats as an obligation.

### 9.2 Shops (retail) and the board (bulk)
- **Shops** sell any quantity, over the counter, at the shop's **retail price**: about **1.25×** the reference price. You pay and take the goods at once. Shops open during their owner's working hours and can be robbed.
- **The board** is for **bulk lots**:
  - **What's posted**: sell offers and buy requests in whole lots (for example 10 kg of grain or 10 firewood).
  - **Matching**: at dawn each board clears at one price per good where supply meets demand: with goods to spare it is the sellers' price, with too few the buyers'. Orders that come in later in the day trade at the standing order's price. **Buying in bulk is cheaper than buying at the counter.**
  - **Who uses it**: household planners buy staples in bulk here; individuals top up at shops.
- **Services** are posted to the board with a price per job.
- **Market days**: towns hold one every 2 days. Outsiders rent a **stall** (a fee to the lord) and sell retail from it. A hamlet has only a market cross with a board.

### 9.3 Regional resources and specialization
- **Uneven resources**: world generation spreads resources unevenly:
  - plains: grain
  - pasture: wool, leather, meat
  - forest: timber, charcoal, game
  - hills: ore, stone, silver
  - also clay, salt (coast or springs) and fish
- **Each settlement's trades grow from what is near it.** Mining towns import food, farm villages export grain, and cities import almost everything and export finished goods.
- **Everyone depends on trade**: no settlement or faction has everything, so cutting trade off hurts.

### 9.4 Trade between settlements and factions
- **Who moves goods**: carters (scheduled short routes, also carrying passengers), peddlers, merchants (who buy cheap and sell dear, based on the prices they know), and caravans that hire **caravan guards**. All of these are jobs for NPCs and the player.
- **On the road**: caravans and carts are real entities. Goods in transit are real stock.
- **Between factions**: tolls, tariffs, trade treaties, embargoes in war, and **smuggling** (Stealth).
- **Trade softens local disasters**: a village whose barn burns can buy grain from its neighbors if it has coin and the roads are open. Famine bites when a whole region fails, when the poor can't pay, or when trade is cut.

### 9.5 Feudal obligations
- **Status**:
  - **Serfs** are bound to their lord's land. Leaving without permission is *running away*, a crime.
  - **Free people** can move but pay rent.
- **What people owe the lord**:
  - the **lord's share**: a tenth of the harvest, in kind. This is rent paid in grain.
  - **rent** in coin
  - **labor days** on the lord's own fields (serfs only)
  - fees for the lord's **monopoly** mill and oven. Grinding grain at home is then illegal.
  - **licences** for using the lord's forest: hunting and cutting timber
- **What people owe the Church**: the **tithe**, a tenth to the Church, collected by the parish priest *(from Phase 4)*.
- **Woodland rights**:
  - **The lord's forest**: its trees and game belong to the lord. Licence holders may hunt or fell. Anyone else who does is poaching or stealing timber.
  - **Deadwood**: residents may gather **fallen deadwood** there (a customary right), but not fell trees.
- **Lords spend**: lords keep a coffer target and spend anything above it on their household, goods, building and soldiers. Coin circulates instead of piling up.

### 9.6 Money
- **Source**: coin comes only from mined silver struck at a faction-licensed mint. Coin can be debased.
- **Crimes**: coining and clipping coins.
- **Units**: 4 farthings (f) = 1 penny (d), and 12 d = 1 shilling (s). Coins are physical items.
- **Precision**: prices are decimals per unit. Each transaction's total rounds to whole farthings, so cheap goods trade in lots.

### 9.7 Price laws
- **Free by default**: prices are free unless a faction's law adds a rule.
- **Laws a faction can add**: an Assize of Bread (fixed bread price, with the loaf weight following the grain price), a ban on forestalling (buying up goods to resell), or famine price caps.
- **Effect**: cornering the grain market is legal in one land and a crime in the next.

**When these arrive**:
- **Phase 1**: specialists, shops and the bulk board, services, the lord's dues and licences, deadwood rights, two settlements and a cart route.
- **Phase 2**: credit, planner wants (both brought forward to Phase 1c: credit in step 10a, wants in 14e2).
- **Phase 4**: the full trade network (merchants, peddlers, caravans, guards), tolls and tariffs, price laws, serf labor days, the Church's tithe, summary settlements.

## 10. Household planner
Utility AI decides what to do *right now*. The planner gives each household foresight.

- **When it runs**: every dawn, and right after major events.
- **What it knows**: only what the household knows: its own stock, the prices it has seen or heard, and the rumors it believes.
- **Horizon**: through the next harvest, and through the coming winter for fuel.
- **Targets**:

| Tier | Target |
|---|---|
| Needs | food (meals × margin), seed for its fields, fuel through the next winter, tools (mend or replace below 20% durability) |
| Obligations | the lord's share at harvest; rent, fees, licences and debts due within the horizon |
| Wants *(brought forward to Phase 1c's balance pass, 14e2; D30, §C3)* | savings of 4 days of food; tools mended or replaced at 40% once they're met; above twice that, clothes, meals at the inn, a better tool and a better table (§33); sized by traits. Status goods come later |
| Comforts *(Phase 1's stand-in, kept behind a switch)* | coin above a savings target of half a year's coin costs is spent the same way (§33) |

- **Producing for sale**: beyond its own targets, a specialist household keeps working its trade while the expected profit (known price minus input costs) beats idling. It slows down when buy requests dry up or prices fall below cost.
- **Outputs**:
  1. **Work agenda**: tasks with deadlines, which boost members' job scores.
  2. **Market orders**: bulk sell offers for surplus and bulk buy requests for shortfalls, with prices based on urgency.
  3. **Shopping**: small top-ups at shops.
  4. **Rationing**, in a fixed order:
     1. eat fewer meals
     2. buy food (borrowing from a neighbour if short of coin, §C3)
     3. eat the seed corn
     4. ask the lord's officer for alms (§33)
     5. steal (§17)
     6. *(later)* beg or leave
- **Where to buy**:
  1. The local board and shops.
  2. Otherwise, place an order with the carter, or send a member to the neighboring settlement if the need is urgent.
- **Standing rules** for officers and lords:
  - **Reeves and stewards** run the lord's reserve: sell when grain is dear, buy when it's cheap.
  - **Lords** spend anything above their coffer target.

## 11. Markets in detail
- **The board**: every settlement has one (a market cross or a square). It lists bulk sell offers, bulk buy requests, services, and every shop's current retail prices.
- **Matching**: at dawn the board clears each good at one price, where the bids it can fill meet the asks: with goods left over, the lowest price that clears (sellers compete); with buyers left wanting, the highest (buyers compete); otherwise between. Urgency decides who is served first, not what everyone pays, so prices rise only when there isn't enough to go round. An order that comes in later in the day trades against the standing orders, at their prices.
  - Ownership moves at once.
  - **Custody** moves when the goods are collected, and coin is paid at collection.
  - At a shop, payment and goods change hands on the spot. A shop sells its best tools first (the most life left), and a household works with its most worn one, so the smith's own pot isn't the one sold.
- **Reference price** (per good, updated each dawn):
  - **Weighting**: 70% yesterday's reference price, and 30% of a target:
    - yesterday's average bulk trade price, if anything traded
    - otherwise the midpoint of the best bid and ask, if both exist
    - otherwise, on a **one-sided board**, the best bid if it is above the reference (only buyers, as in a famine) or the best ask if it is below (only sellers, as in a glut)
    - with nothing posted at all, the price holds
  - **Limits**: at most ±25% per day, within 0.25×–4× base.
- **The lord's assize** (D44): grain never sells below 0.6× base (0.72f a kg) on either board, a stand-in for Phase 4's price laws.
  - No ask for it is posted below that, no deal is struck below it (not even at a friend's discount), and its reference price stays above it.
  - A bid below it isn't filled, so households bid at least the assize, and one that can't pay that for a lot buys none.
- **Urgency**:
  - It is computed as `u = clamp(1 − days_until_shortfall / 4, 0, 1)`.
  - The bid is `reference × (1 + 1.5u)`, up to 2.5× and limited by the coin on hand.
  - Asks are `reference × 1.05` normally, 0.9× when holding a large surplus, +15% if Greedy, and ±5% for opinion.
- **Retail price**: `reference × 1.25`.
- **Price knowledge**: you know a reference price only if you looked at that settlement's board that day, or heard it as a rumor (Phase 2).
- **Why famine spikes prices**: households pull food off the board and desperate buyers bid it up. Even when no one offers any food at all, their bids alone raise the reference price (the one-sided board rule), so the price reflects the scarcity before any grain changes hands.

## 12. Ownership and rights
- **Every plot, building, container, stockpile, item stack and animal** has an ownership record:
  - **Owner**: a person, a household, an organization (faction, guild, church, commons), **nobody**, or **disputed**.
  - **Holder**: who physically has it now.
  - **Use rights**: issued, lent, rented, communal, entrusted or **licensed**.
- **Claims** sit underneath: each has a basis (deed, purchase, inheritance, conquest, made it, found it, possession) and a strength. Faction law decides which basis wins, and claims nobody uses fade.
- **Knowledge**: NPCs judge ownership by what they know.
- **Storage**: ownership lives on containers, zones, buildings and plots, and items inherit it. Stacks with different owners never merge.
- **Examples**:
  - **Issued faction armor**: lawful on duty, theft after deserting.
  - **Village commons**: residents only.
  - **The lord's forest**: trees and deer are the lord's, licence holders may fell or hunt, and fallen deadwood is free for residents to gather.
  - **Battlefield loot**: disputed until claimed.

## 13. Building, property and settlements
- **Land**: plots are sold or leased, with deeds recorded as claims.
- **Construction**: blueprint → materials → labor, using Carpentry or Masonry. You can build yourself or hire a builder.
- **Rooms**: detected automatically.
- **Growth**: population changes only through births, deaths and migration.

## 14. Migration
- **Push and pull**: people are pushed out by hunger, no work, disaster, crime, war or persecution, and pulled toward food, work, land, family or a respected faction, judged by what they know.
- **Refugees**: they strain the places they reach.
- **People who don't settle**: wanderers, bandits, or founders of new hamlets.

## 15. Information and rumors
- **Channels**: news travels through tavern talk, traders, notices (which need Literacy), gossip, and seeing things yourself.
- **Rumors**: each has a subject, a claim, a source and an origin day. Rumors can go stale, get distorted, or be false.
- **Rumor journal**: records what you've heard.
- **Prices**: you know only the prices you've seen or heard.
- *(Phase 2. Phase 1 uses direct witness reports and price knowledge from visiting a board.)*

## 16. Factions, territory and war
- **Faction types**: territorial and non-territorial factions.
- **Provinces**: form around seats.
- **Faction AI** runs daily, with diplomacy states.
- **War runs on the economy.**
- **Trade between factions**: tolls, tariffs, treaties, embargoes, smuggling. A faction lacking a resource depends on its neighbors.
- **Player influence**: enlisting, trading, guarding caravans, profiteering, spying, smuggling, sabotage.

## 17. Consequences and law
- **Fire**: spreads by flammability, fuel, wind and rain.
- **Famine**: when a region fails, the poor can't pay, or trade is cut.
- **Ecology**: animal populations per region.
- **Disease**: from rotten food, corpses and fouled water.
- **Law**:
  - Crimes are known only if witnessed or deduced.
  - Each faction has its own laws and punishments.
  - Debt enforcement is **(deferred)**.
- **NPC food theft rule**:
  - **When an NPC steals**:
    - its Hunger ≤ its `theft_threshold` (default **15**)
    - its household has no edible food
    - it can't buy any
    - it believes no one can see it
  - **Desperation**: at Hunger ≤ 5 it steals even when watched.
  - **(deferred)**: a fuller system that varies the threshold per NPC and adds willingness to steal without being hungry. Phase 1 keeps one rule for everyone (D54); the options weighed were an Honest / Unscrupulous trait pair setting the threshold, a threshold that rises with each day a household goes short, and theft without hunger by trait and by opinion of the victim.

## 18. Ambitions, death and legacy
- **Ambitions**: optional goals kept in a journal.
- **Death**: permanent, with no reload. You continue in the same world as someone else, or start a new world.
- **Chronicle**: records history.

## 19. Interface
- **HUD**: needs, stamina, health, time, season, pause.
- **Panels**: inventory and equipment, trade (shop counter and board), crafting, journal, reputation, ambitions, chronicle.
- **Map**: the known-world map.

## 20. Art direction
- **Environments**: hand-painted 2D isometric art (128×64 tiles).
- **Characters**: 3D models baked into layered 8-direction sprites.
- **Phase 1**: placeholders.

---

# Part B — Phase 1: "Living Economy"

## 21. Scope

**In Phase 1**
- **The map**: one walkable map about **576 × 192 tiles** (18 × 6 chunks, ~860 × 290 m), built on the real chunk, streaming and floating-origin systems. It holds a **hamlet** in the west and **Hale Market**, a small town of about 30 people, in the east, about 600 m apart along a road.
- **Faction**: the **Barony of Hale**. The lord lives at the manor in town.
- **Production**:
  - wood, including deadwood gathering and charcoal
  - grain
  - hunting
  - cooking and salting
  - smithing: forging and repairing tools from the town's iron stock
- **Needs**: Hunger and Rest.
- **Economy and simulation**:
  - **Households and trade**: the household planner (needs and obligations, plus producing for sale), shops (retail) and the bulk board, services, and market days in town.
  - **The lord**: his dues, licences and deadwood rights.
  - **Travel**: the **cart route** between the two settlements, for goods and passengers.
  - **People**: opinions.
- **The world**: day and night with light, torches, seasons and weather, spoilage, the deer population, fire.
- **Ownership and theft**: the ownership core with licences, witnessed theft reported to the lord's officers, faction reputation, and the NPC food theft rule.
- **Player**:
  - **Character**: a fixed starting role (§40), movement and interaction.
  - **Actions**: **timed actions** with skill rolls (the same as NPCs), and a basic bow for hunting.
  - **Inventory and trading**: a weight-only inventory, the trade panel (counter and board).
  - **Time and saving**: pause, sleep, wait and ride; no-reload saving; on death, taking over another resident.
- **Dev tools**: the baseline set.

**Moved to Phase 2, "The Player's Hands"** (already drafted in Part C)
- minigames
- melee combat and the weapon table
- the full paperdoll and bulk
- the random starting life
- rumors, the rumor journal, and price knowledge through rumors
- credit between neighbors
- planner wants
- NPCs confronting thieves

**Later phases**
- **Phase 3**: construction.
- **Phase 4**: summary settlements and LOD switching, the full trade network, migration, mints, price laws, serf labor days, the Church's tithe.
- **Phase 5**: war.
- **Phase 7**: births, natural death, legacy.
- **Phase 8**: tanning and leatherwork *(brought forward to Phase 1c, step 12a, D35)*; textiles *(flax and linen brought forward to step 12b, D38; wool stays in Phase 8)*; pottery *(cooking pots brought forward to step 12c, D39)*; brewing *(after Phase 1's balance pass, D37)*.

**Deferred: to be designed later**
- Mood, Warmth, Thirst, Hygiene
- Odd jobs, hired labor and wages (needed by Phase 4 for caravan guards). *Brought forward to Phase 1c: day labour on the boards (D33, §34).*
- Debt enforcement
- The per-NPC desperation and willingness-to-steal system

**Phase 1 limits**
- **Imports run down**: the town's imported stock (iron bars, salt, cloaks) comes from world creation and runs down. Resupply arrives with the trade network in Phase 4.
- **Linen**: tunics, hoods and linen strips are made by the general shop from the farms' flax since step 12b (D38); cloaks are wool and still imported.
- **Hides**: tanned by the hunter since step 12a (D35).
- **Burned buildings** stay burned until Phase 3.
- **The whole map is simulated in full**: streaming affects only what's rendered and the tile data, not who is simulated.

## 22. The map
- **West**: a **stream** runs north–south along the west edge.
  - **The hamlet** sits just east of it: market cross and well, cottages, the bakehouse, the lord's barn and threshing floor.
  - **Its field**: about **300 tiles** of wheat in strips to the south, beside the hamlet pasture.
  - **Flax** (D38): each farm, the hamlet's and the town's three, has a plot of **25 tiles** beside its cottage, and a **retting pit** of its own on the stream's east bank, just west of the hamlet.
- **Middle**: the **road** runs east about 400 tiles (~600 m) to Hale Market.
  - **The hunter's cottage**, smokehouse and butchering block sit north of the road, at the forest's edge.
  - **The woodward's yard** (sawpit, chopping block, workbench, charcoal clamp) sits north of the hamlet.
- **North**: the **lord's forest**, about **350 mature trees**, a hunting preserve running along the whole north side: about 250 thinning out from the woodward's yard, and a stand of about 100 north of Hale Market, where the townsfolk gather deadwood.
- **East**: **Hale Market**.
  - **Center**: the market square with the board and stall spaces, and the town well.
  - **Around the square**: the manor house and the lord's barn, the smithy, the general shop, the inn, the town bakehouse (the lord's oven and mill), the carter's yard, and farm cottages.
  - **Its fields**: about **600 tiles** (three strips of 200) of wheat to the south-east, plus the town pasture.
- **Materials**: roofs are thatch everywhere except the manor (slate). Walls are timber, except the bakehouses, the smithy and the manor (stone).
- **Buildings** (compact footprints; 1 tile = 1.5 m): cottage and shop 5×3 tiles (7.5×4.5 m), bakehouse 4×3, smithy 4×4, inn 7×5, barn 8×5, manor house 9×6, smokehouse 2×2.
  - **Walls** run along the edges of the footprint, so every footprint tile is floor. Each building has **one door**; people go in and out only through it.
  - **Walls block movement, light and sight**: a theft indoors is seen only by those inside (§4).
  - **Homes** hold the household's hearth (two in the manor), its stores, a table and beds (each sleeps two). The barns, bakehouses (oven and quern), smithy (forge) and smokehouse hold their workstations. Threshing floors, wells, the market cross and square, and the woodward's sawpit, workbench, chopping block and charcoal clamp are in the open.
- **Scale**: a person is about 0.5 m across and 1.7 m tall: a third of a tile wide.

## 23. The hamlet (about 10 people)

| Household | Members | Status | Work | Sells | Buys |
|---|---|---|---|---|---|
| Farmer | 3 (couple + teen) | serfs | grows the hamlet's wheat, threshes; grows, rets and scutches a flax plot (D38); cooks its own grain as pottage | grain (bulk), straw, flax fibre | firewood, venison, tools |
| Baker | 2 (baker + apprentice) | free | runs the lord's hamlet oven and mill as tenant | bread (shop, and a stall on Hale Market's market days), flour; milling and oven use as services | grain, firewood, salt |
| Woodward | 2 (couple) | free | holds the lord's **cutting licence**: fells (stripping the bark), splits, saws, burns charcoal, makes arrows, staves, clubs and flails | firewood (also in Hale Market, from his woodpile by the cart stop, D45), planks, charcoal, arrows, staves, bark (yard shop); rents a bed | grain, bread, venison, tools |
| Hunter | 1 | free | holds the lord's **hunting licence**: hunts, butchers, smokes, salts, tans his hides | venison (smokehouse shop), leather | grain, bread, arrows, salt, firewood, bark |
| Reeve | 1 (elderly) | free | the lord's officer: collects rents and the lord's share, keeps the barn reserve, takes reports of crimes | the lord's surplus grain | food |
| **Player** | 1 | free | **lodger** at the woodward's (§40) | — | — |

- **The reeve's livelihood**: he keeps **10d a year** from the rents he collects, plus **5 kg of grain** from the lord's share, and pays no rent.
- **The barn**:
  - **Contents**: the lord's barn holds the **lord's share** and the households' own grain, which they store there for a fee in kind (included in the share). Each stack has its own owner.
  - **The lord's reserve**: the reeve keeps **20 kg** of the lord's grain as a reserve and sells the rest through the board. The coin goes to the steward in town.
- **The commons**: the well, the market cross, the threshing floor and the pasture. **Residents** may gather **deadwood** in the lord's forest.

## 24. Hale Market (about 27 people)

| Household | Members | Status | Work | Sells | Buys |
|---|---|---|---|---|---|
| The manor | 5 (lord, lady, steward, 2 servants) | noble / free | the lord's household; the steward collects town rents, stall fees and the hamlet reeve's remittances | the lord's surplus grain | food, firewood, imports, venison |
| Smith | 3 (smith, spouse, journeyman) | free | forges and repairs tools from iron bars and charcoal; makes cooking pots from clay in its yard (D39) | axes, sickles, knives, pots (shop); repairs (service) | charcoal, planks, firewood, food |
| General shop | 2 | free | sells imported goods from stock; makes shoes and packs from leather (D35); spins, weaves and sews linen tunics, hoods and strips from flax fibre (D38) | salt, linen strips, clothing, shoes, packs (shop) | food, firewood, leather, flax fibre |
| Inn | 3 | free | cooks and lodges | meals, beds (services); gossip | grain, bread, venison, firewood |
| Town baker | 2 | free | runs the lord's town oven and mill as tenant | bread, flour; milling and oven use | grain, firewood |
| Carter | 2 | free | runs the **cart route**, and trades on his own account | rides, freight; whatever he carries | straw (mule fodder), food |
| Farmers | 10 in 3 households | 2 serf households, 1 free | grow the town's wheat and a flax plot each (D38); cook their own grain as pottage | grain (bulk), straw, flax fibre | firewood, tools |

- **Market day**: every 2 days in the square. A stall costs **1f per day**, paid to the lord. Hamlet folk can sell there.
  - **Stalls**: up to 4. A stall is paid for at the manor and kept from 08:00 to 16:00 while its holder stands in the square. It sells retail (like a shop, §34) from what the holder carries. Town buyers look for stalls alongside the shops.
  - **The hamlet baker**:
    - **Going**: rides the 10:00 cart in with up to 24 loaves and keeps a stall until the 14:00 cart home.
    - **If the cart is missing**: walks both ways and stays until 15:00.
  - **Shoppers**: hamlet households with spare coin come to buy their wants (§33). The woodward's firewood and the farmers' grain reach town through the carter and the board, not stalls.
- **The lord's standing rule**: keep a coffer target of **300d** and spend anything above it on food, fuel and goods for the household. The steward runs the town barn reserve the same way the reeve does in the hamlet.

### 24.1 The cart route
- **The cart**: a mule cart (300 kg, 2 passengers) run by the carter. The mule grazes the pasture from spring to autumn and eats **3 straw a day** in winter.
- **Schedule** (every day; travel about 1.6 in-game hours each way):

| Run | Leaves town | Reaches hamlet | Leaves hamlet | Back in town |
|---|---|---|---|---|
| Morning | 07:00 | ~08:40 | 10:00 | ~11:40 |
| Afternoon | 14:00 | ~15:40 | 16:30 | ~18:10 |

- **Fares**: a ride costs **1f**. Freight costs **1f per 20 kg**.
- **His own trading**: at the hamlet cross the carter buys bulk lots he can resell in town at a profit, and the other way round, using both boards' prices. He also takes orders.
  - **What he buys** (Phase 1, hamlet to town): while the cart waits at the cross, lots whose hamlet ask is below the town's reference × 0.9 less freight (1f per 20 kg). He buys up to what the town board wants (its open bids, or its recent daily demand) less what he already holds.
  - **Fetching it**: he buys what pays best per kilogram first. He drives the cart to each seller's door (or the barn), pays, and loads it there (6 minutes per 100 kg), most valuable load first, as much as there's time for. He drives back to the stop if there's time; otherwise the cart leaves from where it stands. In town he unloads to his yard and offers the goods on the board, never below what they cost him (the hamlet's price plus freight, plus 10%).
  - **Coin**: he takes the household's coin along, leaving 5d at home.
  - **Not yet**: town-to-hamlet trading, and orders from others (with the player's trade panel, 1b).
- **The woodward's woodpiles** (D45): the woodward keeps a woodpile by each stop and sends firewood to Hale Market on the cart.
  - **How much**: each dawn (and again as he works), when the town's firewood price, as he last heard it, beats the hamlet's by more than the freight (0.25f a bundle), and while firewood in the hamlet is no dearer than its base price (0.25f; the hamlet's buyers come first): enough for 2 days of the town's bids, less what's already on either woodpile or on the cart, at most a cartload (60 bundles), in whole lots. It comes out of what he has beyond his own 4 days of fuel and a lot (10 bundles) kept for the hamlet's board, and isn't offered on the hamlet's board.
  - **The hamlet's woodpile**: his household carries it there from home. What waits there is still offered on the hamlet's board (the hamlet's buyers first) until the cart takes it.
  - **The cart**: as the cart leaves the hamlet for town (even from a seller's door, when he hasn't time to drive back to the stop), the carter loads what's waiting (whole lots, as many as there's room for after his own goods) and keeps a tab of the freight (1f per 20 kg). He sets it down on the town's woodpile when he gets there. He loads nothing more for someone who owes him more than 20f.
  - **Selling**: the woodward offers what's on the town's woodpile on Hale Market's board, priced like anyone's ask there (1.05× the reference, 10% less each day it doesn't sell), never below his own cost plus the freight, plus 10%. Buyers pay and collect at the woodpile.
  - **The takings**: as the cart leaves town, the carter takes them off the town's woodpile, keeps what he's owed, and sets the rest down on the hamlet's woodpile when he gets there, with the news of the town's board (only on a run from town, not after a drive within the hamlet). The woodward's household brings them home.
  - **Carriers** (D62): when the town's price, as he last heard it, is more than twice the hamlet's (and hamlet firewood no dearer than its base price), the woodward hires a hand on the labour board (§34) to carry firewood on foot: a load at a time, as much as one can carry (about 8 bundles), from his stock at home to his town woodpile, back and forth through the day. They carry what the cart can't: enough for 2 days of the town's bids beyond what's on either woodpile or on the cart and the load still to be stacked for it (as it stands at the time: once stacked by the stop, the load counts as on the woodpile), out of what he has beyond his own 4 days of fuel, that load and a day of the hamlet's bids (at least a lot). The cart keeps its freight: carriers that took from the cart's woodpile left the carter broke (his household starved on 2 seeds of 16) and drew the hamlet's winter fuel to town. Found in 14g: town firewood sat at its cap (1.00f) on 10 seeds of 16, 157 days in all, while the hamlet's was at 0.11f.
  - Loading and unloading at the stops take no time (a simplification).
- **The driver**:
  - **Required**: the cart leaves only with its driver aboard, so it's late if the driver is.
  - **Who drives** (step 15b, D68): an adult of the household in reach of the cart (40 tiles); with none in reach, the awake adult nearest it; half an hour after the run's hour, whichever of them comes first. So one waiting by it isn't held up by one at home in the other settlement.
  - **Called to the run**: from 18 minutes (0.3 hours) before the run's hour, the one who'd drive leaves whatever they're doing for it (a chore, a trade's work, a hire), but not sleep, a meal, a fire (fighting it or keeping clear) or the carter's own work.
  - **Away from home**: the carter stays with the cart, trading or waiting.
  - **A meal**: he takes one along, and eats by the cart: what he carries, then food bought with the coin he has along at an open counter near the cart (80 tiles; not one out along the road, like the hamlet hunter's home halfway to town), never a walk home (D68).
  - **Keeping to the cart** (D68): while the cart stands, an adult of the household takes no job that would keep them out of reach of it (40 tiles, a few minutes' walk; the walk there and back reckoned) in the 2 hours before its next run, unless another adult of the household stays in reach. Their needs, a fire and the carter's own work aren't held back.
  - **If the cart was left behind**: a carter walks to it.
- **Riding**: you sit in the cart while it travels the real road, and can fast-forward like waiting. Danger, being addressed, or a fire alarm interrupts it.
  - **Passengers**: pay the 1f fare when boarding. A passenger whose cart hasn't left an hour after its time gets off, with the fare back (D68).
  - **Aboard a moving cart**: the people of the village stay aboard until it stops; a fire alarm on the way doesn't take them (or the driver) off it (step 15b).
  - **The trip**: each way takes about 1.8 in-game hours.

## 25. Obligations, fees and licences

| What | Who pays | Amount | When / how |
|---|---|---|---|
| Lord's share | farming households | 10% of the harvest | in kind, into the lord's barn, at threshing |
| Rent | every household except the reeve, the manor and the hamlet baker (its cottage by the lord's bakehouse goes with its lease, D49) | 4d per year (farmers 6d; inn 8d) | coin, end of autumn, to the reeve or steward |
| Oven & mill lease | each baker | 2d per year (D44; was 6d) | coin |
| Cutting licence | woodward | 4d per year | coin |
| Hunting licence | hunter | 3d per year | coin |
| Milling fee | anyone milling | 1/16 of the grain | in kind, kept by the baker |
| Oven fee | anyone baking their own dough | 1 loaf in 8, or 1f per batch | kept by the baker |
| Stall fee | stallholders on market day | 1f per day | coin, to the steward |
| Lodging | lodger | 1f per night (inn: 2f) | coin |

- **Serfs**: their status is recorded now. Its effects (labor days, needing permission to move) start in Phase 4.
- **Paying**: all four dues fall on day 12 of the year. Someone from the household carries the coin to the collector: the reeve's cottage in the hamlet, the manor in town. The coin becomes the lord's.
- **Arrears**:
  - A due not paid by the end of its day is still owed, and the oldest year is paid first.
  - While it's overdue, the collector thinks 10 worse of the household's head each day, so at −40 they refuse to trade with it.
  - Nothing more is done until debt enforcement is designed.
- **The lord's share**:
  - **Taken**: a tenth of the grain becomes the lord's in the barn as the farmer puts it there after threshing.
  - **The reeve's wage**: he takes his 5 kg of grain from the hamlet's share, and his 10d from the first rents he collects.
  - **Remitting**: he carries the lord's coin beyond a 40d working fund to the manor.
- **The tenant's fees**:
  - **Who may use the lord's mill and oven**: anyone in the settlement.
  - **The fee**: when someone other than the tenant baker does, the baker keeps 1/16 of the flour milled and 1 loaf in 8 baked, in kind.

## 26. Starting state: day 1, early spring
Last year's harvest is in store, and the fields are ploughed but not yet sown.

| Holder | Food grain | Seed grain | Other food | Fuel | Coin |
|---|---|---|---|---|---|
| Hamlet farmer | 90 kg | 75 kg | — | 20 firewood | 30d |
| Hamlet baker | 25 kg | — | 10 kg flour, 8 loaves | 12 | 30d |
| Woodward | 25 kg | — | — | 40 firewood, 6 logs, 8 planks, 10 charcoal, a flail for sale | 25d |
| Hunter | 10 kg | — | 12 kg smoked venison | 12 | 15d |
| Reeve (own / lord's) | 10 kg / 20 kg | — | — | 10 | 20d / 40d (lord's working fund) |
| Town farmers (3 households) | 200 kg | 150 kg | — | 45 | 60d |
| Manor | 60 kg | — | 20 kg smoked venison | 40 | 300d coffer |
| Smith | 15 kg | — | — | 20 charcoal, 10 firewood | 40d |
| General shop | 15 kg | — | — | 15 | 60d |
| Inn | 25 kg | — | 10 kg smoked venison | 30 | 40d |
| Town baker | 30 kg | — | 15 kg flour | 20 | 30d |
| Carter | 10 kg | — | — | 10, 20 straw | 20d |
| **Player** | 3 kg | — | 4 loaves | — | 8d (and a 12d debt to the reeve) |

- **Imported stock** (runs down):
  - **Smith**: 30 iron bars.
  - **General shop**: 80 kg salt, 40 linen strips, 10 tunics, 10 hoods, 4 cloaks, 10 pairs of shoes, 2 packs.
- **Flax seed**: 600 g at each farm, for its 25-tile plot and 100 g over (D38).
- **Cooking pots** (D39): every household has one, part worn (25–100% of its life left); the smith has 4 new ones for sale.
- **Tools and clothing**: everyone has clothing and their trade's tools.
- **Buckets**: one per household, plus 2 at each well (the hunter's own well included). A household without a bucket of its own (one lost in a fire) draws water with one of the well's and leaves it there.
- **Food check** (meals the households could make from their stores, seed corn kept back; the harvest comes about 10 days in, at 2 meals a day each):
  - **Hamlet**: about 370 meals in store (and the lord's 20 kg reserve, 40 more), against about 200 needed before the harvest for its 9 people (10 with the player).
  - **Town**: about 800 meals, against about 540 for its 27.
  - The town is the tighter of the two.
- **Day 1's first plans**: the households plan before the first dawn, so their first orders can already strike deals on the boards (in seed 1, the hamlet baker buys 10 firewood from the woodward, to be fetched on day 1), and the steward hands the manor's household its coin from the lord's (110f in seed 1).

## 27. The year

| Season | Days | What happens |
|---|---|---|
| **Spring** | 1–4 | Sowing, living on stores. Deer give birth. |
| **Summer** | 5–8 | The wheat grows. Dry spells raise the fire risk. Hunting and woodcutting peak. |
| **Autumn** | 9–12 | Harvest, threshing, the lord's share, rent day. Firewood is stocked for winter. |
| **Winter** | 13–16 | Hearths burn twice as fast. Unharvested fields die. The mule eats straw. Everyone lives on stores. |

## 28. Items
Values are in farthings (4f = 1d) and are base reference prices. Retail is about 1.25×. Spoilage times are at normal temperature; winter and granaries each halve the rate.

- **Where things came from** (D23): every tool, piece of clothing and weapon remembers who made it, where and on which day, or that it came from the starting stock. Bulk goods (grain, bread, firewood...) have no record of their own; their history is the ledger's, by item: how much was made, used and lost, and why.

| Item | Weight kg | Base value | Bulk lot | Spoils after | Source | Uses |
|---|---|---|---|---|---|---|
| Log | 40 | 0.5f | 2 | — | felling | firewood, planks, charcoal |
| Firewood (bundle) | 5 | 0.25f | 10 | — | splitting, deadwood | hearths, ovens, smokehouse, torches |
| Charcoal | 2 | 2f | 10 | — | charcoal clamp | forge |
| Plank | 6 | 2f | 5 | — | sawpit | arrows, staves, clubs, flails, tool handles |
| Torch | 1 | — | — | burns 2 in-game h | lit hearth | light (radius 5), fire starting |
| Wheat sheaf | 3 | 1f | — | 16 days (stooks dry in the field; D43) | harvest | threshing |
| Grain (1 kg) | 1 | 1.2f | 10 | 32 days | threshing | seed, pottage, milling |
| Straw (bundle) | 2 | 0.25f | 10 | — | threshing | bedding, thatch repair, mule fodder |
| Flour (1 kg) | 1 | 1.4f | 10 | 16 days | quern | dough |
| Water (bucket) | 10 | 0 | — | — | well, stream | dough, pottage, firefighting |
| Dough (2 loaves' worth) | 1.2 | — | — | 6 h | kneading | baking |
| Bread loaf | 0.5 | 1.1f | 8 | 3 days | oven | 1 meal |
| Pottage (meal) | 0.5 | — | — | 1 day | hearth | 1 meal |
| Inn meal | — | 2f (service) | — | eaten on the spot | inn | 1 meal |
| Deer carcass | 40 | 24f | — | 1 day | hunting | butchery |
| Venison, raw (1 kg) | 1 | 2f | 5 | 1 day | butchery | roasting, smoking, salting |
| Roast venison (meal) | 0.5 | 1f | — | 2 days | hearth | 1 meal |
| Smoked venison (1 kg) | 1 | 4f | 5 | 16 days | smokehouse | 2 meals |
| Salted venison (1 kg) | 1 | 4f | 5 | 32 days | salting | 2 meals |
| Salt (1 kg) | 1 | 6f | 5 | — | general shop (import) | salting |
| Iron bar | 4 | 24f | — | — | smith (import) | forging |
| Hide | 4 | 4f | — | 8 days | butchery | tanning |
| Bark (1 kg) | 1 | 0.5f | 10 | — | felling (2 kg a tree) | tanning |
| Leather | 2 | 9f | 2 | — | tanning pit | shoes, packs |
| Bone | 1 | 0 | — | — | butchery | none yet |
| Clay (1 kg) | 1 | 0.1f | — | — | clay pit | pots (2 kg each) |
| Wet pot | 2 | 0.5f | — | — | potter's wheel | drying |
| Dried pot | 1.5 | 1f | — | — | drying shelf | firing |
| Flax seed (1 kg) | 1 | 1f | — | — | pulling flax (40 g a tile) | sowing flax (20 g a tile) |
| Flax straw (1 kg) | 1 | 0.3f | — | — | pulling flax | retting |
| Retted flax (1 kg) | 1 | 0.4f | — | — | retting pit | scutching |
| Flax fibre (1 kg) | 1 | 4f | 1 | — | scutching | spinning |
| Linen yarn (1 kg) | 1 | 10f | — | — | spinning | weaving |
| Linen (bolt) | 1 | 20f | — | — | loom | a tunic, 2 hoods or 20 linen strips |
| Arrow | 0.05 | 1f | 40 | — | workbench (8 per plank) | archery (50% recoverable) |

**Tools and clothing**

| Item | Slot | Weight kg | Base value | Durability | Made by |
|---|---|---|---|---|---|
| Axe | main hand | 2 | 48f | 400 | smith |
| Sickle | main hand | 0.5 | 40f | 600 | smith |
| Knife | main hand | 0.3 | 18f | 500 | smith |
| Flail | two-handed | 2 | 12f | 800 | woodward |
| Hunting bow | two-handed | 1 | 64f | 600 | starting stock (bowyer later) |
| Bucket | off hand | 1 | 8f | 1000 | starting stock |
| Quarterstaff / club | weapon | 2 / 1.5 | 4f / 2f | 300 / 200 | woodward |
| Tunic, hood, cloak | clothing | — | 40f, 16f, 96f | worn 80 / 96 / 160 days | general shop (tunics and hoods sewn from linen, D38; cloaks imported) |
| Shoes | clothing | 0.8 | 24f | worn 48 days | general shop's workbench (from leather) |
| Pack | back | 1 | 24f | — | general shop's workbench (from leather) |
| Linen strips | — | 0.1 | 2f | consumable | general shop (cut from linen) |
| Cooking pot | — | 1.5 | 3f | 60 cookings, then it breaks (never mended) | smith's kiln (D39) |

*Food has a taste (its mood tag): smoked, salted and roast venison are tasty, bread is plain, pottage is dull. Until Mood exists, taste only sets what households will pay for food (§33); then the same tags feed Mood. Warmth values on clothing are kept in the data for later.*

**Spoilage**
- **How fast**: each perishable has a life at normal temperature (the table's "Spoils after"). Every hour it uses up 1/life of it.
  - **Winter** halves the rate, and so does a **granary** (the lord's barns). Grain in a barn in winter keeps four times as long.
  - **Everywhere**: things age wherever they are: carried, at home, in a station's pile (the oven, the barn, the threshing floor), on the ground or on the cart.
- **Spoiled**: at the end of its life a batch is thrown away (the ledger records it as destroyed, "spoiled"). Hovering over a store shows how fresh each batch is.
- **Batches**: goods of one kind and owner join into one batch only when their ages are within a tenth of their life, and then their ages average. Older batches stay apart and go first: people eat, cook, sell and hand over their oldest first.
- **Starting stores** are last year's. The grain and smoked venison have aged through the winter (4 days at the winter rate, and the barn's), and the bakers' flour and bread were made the day before.
- **What people do about it**:
  - **Cooking**: a cook cooks for the members who would eat now, not a pot kept ready. Pottage keeps a day, so the second portion of a batch cooked for supper is eaten at breakfast.
  - **Baking**: dough keeps 6 hours, so the bakers knead a whole baking's worth (4 dough) and only when it can go straight into the oven.
  - **Stock for sale**: a trade keeps less of a good for sale when it has spoiled on it lately (§33).
  - **Selling**: goods that spoil and didn't sell are asked for a quarter less the next day (§34).

## 29. Workstations

| Station | Where / owner | Used for |
|---|---|---|
| Hearth | every household and the inn | cooking, torches, light (4) |
| Oven + hand quern | each bakehouse; the lord's, leased to the baker | bread, flour; services |
| Threshing floor | each settlement's commons | threshing |
| Lord's barn | hamlet (reeve) and manor (steward) | grain storage, separate stacks per owner |
| Sawpit, workbench, chopping block, charcoal clamp | woodward's yard | planks, small wooden goods, firewood, charcoal |
| Woodpiles | the woodward's, by each cart stop (D45) | firewood waiting for the cart in the hamlet, and for buyers in Hale Market |
| Smokehouse, butchering block | hunter | venison; the smokehouse takes up to 4 loads at once (a deer's worth) |
| Tanning pit | hunter's yard | leather; up to 4 hides at once |
| Workbench | general shop | shoes and packs (what's made goes straight to the counter) |
| Loom | general shop | linen (straight to its stores); the shop's table is where it spins and sews |
| Retting pit | each farm, on the stream's bank | retted flax; up to 30 kg at once |
| Clay pit | the town's pasture (commons) | clay |
| Potter's wheel, drying shelf, kiln | the smith's yard | pots: the shelf dries up to 20, the kiln fires up to 20 on 10 firewood |
| Forge + anvil | smithy | tools, repairs; light (3) |
| Inn kitchen + beds | inn | meals, lodging |
| Well | each settlement's commons | water |
| Market cross / market square | commons | the board; stalls on market day |
| Mule cart | carter | rides, freight |
| Bed | every household | sleep |

## 30. Recipes
Times are in-game. Everyone uses timed actions with skill rolls in Phase 1.

| Recipe | Where | Inputs | Tool | Skill | Time | Output |
|---|---|---|---|---|---|---|
| Fell & buck tree | lord's forest (licence) | — | axe | Woodcutting | 45 min | 3 logs + 2 kg bark; a sapling where it stood (coppice) |
| Gather deadwood | forest floor | — | — | Foraging | 15 min | 1 firewood |
| Split firewood | chopping block | 1 log | axe | Woodcutting | 20 min | 5 firewood |
| Saw planks | sawpit | 1 log | — | Carpentry | 40 min | 4 planks |
| Burn charcoal | charcoal clamp | 4 logs | — | Woodcutting | 12 h (unattended) | 8 charcoal |
| Make arrows | workbench | 1 plank | knife | Carpentry | 30 min | 8 arrows |
| Make staff / clubs / flail | workbench | 1 plank | knife | Carpentry | 15–20 min | 1 staff / 2 clubs / 1 flail |
| Make torches | lit hearth | 1 firewood | — | — | 5 min | 2 torches |
| Forge axe or sickle | forge | 1 iron bar + 2 charcoal + 1 plank | — | Smithing | 2 h | 1 tool |
| Forge knives | forge | 1 iron bar + 2 charcoal | — | Smithing | 1.5 h | 2 knives |
| Repair tool | forge | 1 charcoal | — | Smithing | 30 min | +50% durability; the tool's maximum durability drops 20% |
| Sow wheat | field tile | 0.25 kg grain | — | Farming | 5 min/tile | sown tile |
| Harvest wheat | ripe tile | — | sickle | Farming | 6 min/tile | 1 sheaf |
| Thresh | threshing floor | 1 sheaf | flail | Farming | 4 min | 1.15 kg grain + 1 straw |
| Thresh by hand (D52) | threshing floor | 1 sheaf | — | Farming | 16 min | 1.15 kg grain + 1 straw (without a flail: four times as slow) |
| Sow flax | flax plot tile | 20 g flax seed | — | Farming | 5 min/tile | sown tile |
| Pull flax | ripe flax tile | — | — | Farming | 4 min/tile | 1 kg flax straw + 40 g seed |
| Ret flax | retting pit | 1 kg flax straw, up to 30 at once | — | Farming | 2 min a kg, then 6 days (unattended) | 1 kg retted flax |
| Scutch flax | table | 1 kg retted flax | — | Farming | 12 min | 200 g flax fibre |
| Spin yarn | table | 100 g flax fibre | — | Tailoring | 1 h | 100 g linen yarn |
| Weave linen | loom | 1 kg linen yarn | — | Tailoring | 4 h | 1 bolt of linen |
| Sew a tunic / hoods | table | 1 linen | — | Tailoring | 3 h / 2 h | 1 tunic / 2 hoods |
| Cut linen strips | table | 1 linen | — | Tailoring | 1 h | 20 linen strips |
| Dig clay | clay pit | — | — | — | 30 min | 10 kg clay |
| Throw a pot | potter's wheel | 2 kg clay | — | Masonry | 30 min | 1 wet pot |
| Dry pots | drying shelf | 1 wet pot, up to 20 at once | — | — | 2 days (unattended) | 1 dried pot |
| Fire pots | kiln | 2 dried pots + 1 firewood, up to 10 at once | — | Masonry | 5 min, then 12 h (unattended) | 2 cooking pots |
| Mill flour | hand quern | 1 kg grain | — | Cooking | 15 min | 0.9 kg flour |
| Knead dough | bakehouse | 1 kg flour + 1 water | — | Cooking | 15 min | 1 dough |
| Bake bread | oven | 4 dough + 2 firewood | — | Cooking | 45 min | 8 loaves |
| Cook pottage | lit hearth | 1 kg grain + 1 water | pot | Cooking | 30 min | 2 pottage |
| Cook gruel (D51) | lit hearth | 2 kg grain + 1 water | — | Cooking | 30 min | 2 pottage (without a pot: half the meals a kilo) |
| Roast venison | lit hearth | 1 kg raw venison | — | Cooking | 20 min | 2 roast venison |
| Smoke venison | smokehouse | 4 kg venison + 2 firewood per load, up to 4 loads at once | — | Cooking | 20 min a load, then 6 h (unattended) after the last | 4 kg smoked a load |
| Salt venison | any table | 4 kg venison + 1 kg salt | knife | Cooking | 30 min | 4 kg salted |
| Butcher deer | butchering block | 1 carcass | knife | Hunting | 40 min | 15 kg venison + 1 hide + 2 bone |
| Tan a hide | tanning pit | 1 hide + 2 kg bark + 1 water, up to 4 at once | — | Leatherwork | 30 min, then 6 days (unattended) | 1 leather |
| Make shoes | workbench (shop) | 1 leather | knife | Leatherwork | 2 h | 2 pairs of shoes |
| Make a pack | workbench (shop) | 2 leather | knife | Leatherwork | 3 h | 1 pack |
| Draw water | well, stream | — | bucket | — | 2 min | 1 water |
| Hunt deer | lord's forest (licence) | arrows | bow | Hunting, Archery | stalk, then a shot every draw (§36) | 1 carcass where it falls |
| Bandage | anywhere | 1 linen strips | — | Medicine | 5 min | stops bleeding |

**Tanning and leatherwork** (D35, step 12a; starting values to tune):
- **Bark**: the woodward strips 2 kg a tree as he fells and keeps it at his chopping block; what he has beyond his use he offers on the board.
- **The hunter** tans while it pays: when the pit is empty he loads it with up to 4 hides (from the block or home), each with 2 kg of bark and a water from home, and brings the leather home when it's done. He bids for the bark his hides need.
- **The general shop** makes shoes and packs at its workbench while it has fewer than its targets (up to 6 pairs and 2 packs), and bids for the leather they take. The carter brings leather from the hamlet's board when the town's wants it.

**Flax and linen** (D38, step 12b; starting values to tune):
- **The farms**: each sows its flax plot in spring from its own seed, once its wheat is sown, and pulls it when ripe, before its threshing (so the frost doesn't take it), carrying the straw and seed home. It takes the straw to its retting pit (up to 30 kg at once), fetches the retted flax home after 6 days and scutches it at its table into fibre, toward its target: its stock space of 10 kg while there are buyers. It offers the fibre on the board. A hired farm hand does this work too.
- **The general shop** spins fibre into yarn at its table (4 hours at a time), weaves a kilo of yarn into a bolt at its loom and sews tunics, hoods and linen strips while it has fewer than its targets (6 tunics, 6 hoods, 10 strips). It bids for the fibre they take. The carter carries fibre between the boards.

**Pottery** (D39, step 12c; starting values to tune):
- **Needed since the balance pass** (D50; switched off from D40 until then): pottage needs a pot. With the need switched off (the console's `pots off`, the sim's and survey's `--no-pots`), pots are still made, sold and worn, but a household without one still cooks its pottage, and buys a pot only as it would a worn tool (not first, not on credit, not paid in grain). As first built (12c) the need cost many lives: 358 and 293 of 576 alive in 60 days on 16 seeds, against 446 and 368 without it; after the balance pass's 14a–14d, 564 with it against 567 without (with the labour board).
- **Pots**: pottage is cooked in a pot, kept at home by the hearth (it isn't carried off). Each batch wears it by 1; at 0 it breaks and is thrown away, and it's never taken to the smith.
- **Replacing it**: a household buys a new pot at the smith's counter once its pot is below 20% (like a worn tool), unless it has a good one besides. With no pot at all it buys one first, and cooks its grain as gruel meanwhile (D51).
- **Tools it can't do without**: a pot for every household (while pots are needed), and a trade's tools: a farm's sickle and flail, the woodward's axe. One a household has none of (broken, burned, lost, or worn to nothing; not one at the smith's for repair) is bought first: its price comes first in the day's plan, before its food bids. What it can't pay it borrows from a neighbour (§C3), and a farm offers grain on the board to pay for it, out of its food grain if need be (never its seed), since grain it can't cook, or a harvest it can't thresh, feeds nobody. A worn one is replaced when there's coin, like any worn tool. (Seed 3: a fire took the hamlet farm's only flail on day 4, and its whole harvest spoiled on the threshing floor.)
  - **Paid in grain** (D51): a household whose coin falls short of the counter price pays the rest in grain, at the board's price where the shop is, carried to the counter from home or from its grain in the lord's barn: as much as one person can carry (a pot's or a flail's worth, not an axe's or a sickle's). It goes into the shop's stores (the barns are only the farms' and the lord's officers', so grain left there for a shop would be stranded). In 14e1 a farm whose pot broke when it was broke starved beside a full barn: its grain in glut found no buyer, so it could neither buy a pot nor cook.
- **Threshing by hand** (D52): a farm (or its hands) without a flail beats its sheaves out with sticks, four times as slow (16 minutes a sheaf), so a harvest isn't lost for want of one; it still buys a flail first, and hires hands for the slower work. Seed 15 (in D51's survey): a broke farm without its flail at harvest couldn't pay for one, its sheaves rotted, and the town's grain ran short.
- **Gruel without a pot** (D51): a household with no pot (while pots are needed) cooks its grain on the hearth as gruel, at half the meals a kilo (2 kg of grain for 2 meals), until it has a pot again. The planner counts its grain at that rate, and keeps and buys grain to match.
- **The smith's second trade**: pottery work scores below his repairs and his forging when tools are short, so the farms' sickles aren't left waiting at the forge for pots.
- **The smith's household** keeps up to 6 pots for sale (and one of its own). It digs clay at the town's pit (20 kg a trip), throws pots at its wheel (up to 10 at a time), sets them on its shelf to dry, fires the dried pots in its kiln with a bundle of firewood for every two, and brings them home to the counter. It bids for the kiln's firewood.

**Hearth fuel**: 1 firewood every 8 hours, or every 4 hours in winter; from 21:00 to 05:00 the fire is banked and burns half as fast, so a hearth uses 2.5 bundles a day (5 in winter).

**Quality** (Phase 1, for everyone):
- `result = skill_center(skill) + roll × spread(skill)`, where `roll` is a random value in −1..+1, centered on 0.
- `skill_center` rises with skill, and `spread` narrows as skill rises.

## 31. Plants and animals

**Wheat**
- **Growth**: sown in spring, matures in 7 days.
- **Yield**: about 4.6:1 (0.25 kg of seed per tile gives 1.15 kg of grain): 15% over 4:1, a margin so a normal year feeds the region to the next harvest (D43; at 4:1 the region was 19–70 kg short a year on paper).
- **Weather**:
  - **Frost** (any hour below 0 °C) kills every field still unharvested, ripe or not. In practice that's the first night of winter.
  - **Summer dry spells**: each summer day of a dry spell takes 7.5% off the yield of every field still standing, down to 70%, so a whole summer of dry spell costs the full 30%.
  - **Harvesting a hurt field**: each tile gives its sheaf with a chance equal to its yield.

**Flax** (D38)
- **Growth**: sown in spring on the farms' plots (20 g of seed a tile), matures in 7 days, like the wheat.
- **Yield**: each tile gives 1 kg of flax straw and 40 g of seed (twice what was sown, so next year's seed is always there).
- **Weather**: as for wheat: the frost kills what's still standing, and summer dry spells cut the yield by up to 30%.

**Trees**
- **Growth**: saplings mature in 32 days, and mature trees spread saplings: each has a 3% chance a day to seed one on open forest floor within 4 tiles, unless 3 trees already stand within 2 tiles of it (about 120 a year across a forest of 250).
- **The forest**: about 350 mature trees (250 about the woodward's yard, a stand of 100 north of Hale Market). A sustainable cut is about 170 a year; both settlements together need about 80 (fuel, charcoal and planks, after deadwood). The town's stand drops about 4 bundles of deadwood a day.
- **Deadwood**: 1 bundle appears per 25 mature trees per day (about 10 a day), on random forest-floor tiles.
- **Coppice** (D72 a, step 15c): a felled tree's stump sprouts again, a sapling where it stood, which matures in 32 days like any other. So the woodward's cut grows back where he cuts it, and his walk to the trees stops lengthening (without it, the nearest mature tree to his block was 11 tiles away on day 0 and 90 by day 55). A tree that burns is gone.
- **The log drag** (D72 a): the woodward, or a hand hired to fell, brings a felled tree's three logs and its bark home to the chopping block in one trip, on the yard's drag (up to 130 kg a load, the axe with them), instead of three trips. A felling trip was about 2¾ hours, three quarters of it walking.

**Deer**
- **Population**: 16, with a capacity of 24 and +25% net growth a year. Below 4, there are no births.
  - **At the start**: 4 groups of 4, at random spots in the forest between the hamlet and the town.
  - **Births**: on each spring day at 05:00 the herd grows by a quarter of its size a year spread over the season's 4 days (16 deer: 1 a day), never above 24. A fawn is born beside a deer of the herd and counts as a deer at once (Phase 1 doesn't age animals).
- **Where**: deer only ever stand on forest floor.
- **Grazing**: a deer mostly stands; about every half hour it walks up to 6 tiles to another spot, at 2 tiles a second.
- **Behavior**: deer flee people within `(8 − Stealth)` tiles × light, at 8 tiles per second.
  - **Who**: anyone awake outdoors. The light is where the person stands, so a torch makes them easy to notice.
  - **Running**: 20 tiles straight away from them, turning if the forest ends that way. Being shot at, hit or not, does the same.
  - **Afterwards**: the deer stays alert for half an hour and doesn't wander off grazing.
- **Wounds**: a wounded deer gets its health back over a day.
- **Ownership**: the deer are the lord's, as the forest is. A deer killed with the hunting licence is the hunter's; without it, the carcass stays the lord's and it's poaching (§37).
- **The hunter's planner**: hunts while the herd is above 10, and only while his venison (smoked, salted, raw, in the smokehouse, and any carcass) is below its target: 2 days of his own meals, plus what he keeps for sale while selling it pays.
- **The hunter's day**:
  - **Hunting**: in daylight, with at least 3 hours of his work day left, no meat still waiting, and the firewood to smoke a deer at home (6 beyond the 3 kept for his hearth; otherwise he gathers deadwood first). He goes after the nearest deer and gives up after 4 hours or at the end of his work day.
  - **After the kill**: he carries the carcass (40 kg) to his butchering block, butchers it, and smokes the venison in 3 loads at once, bringing the firewood from home. The 3 kg left over, less than a load, goes home and is roasted at once (raw venison keeps a day, roast two). The smoked venison goes home to his shop. Venison butchered while the smokehouse is still busy waits at the block for it, all but what's less than a load.
  - **Arrows**: he picks up those that can be found again, and buys arrows at the woodward's counter when he's down to 12 (up to 20). The woodward keeps up to 16 arrows, made at his workbench.
  - **His Strength**: at least 6, so he can carry a carcass with his bow and arrows.

**The mule**: grazes from spring to autumn and eats 3 straw a day in winter.

## 32. Needs and food balance

| Need | Drain | Restored by | Thresholds |
|---|---|---|---|
| Hunger (0–100) | −4 / h | a meal +50 | <30 hungry; <10 starving (stamina regen −50%, −1 HP/h); 0: −2 HP/h, death in ~2 days |
| Rest (0–100) | −5 / h awake | sleep +12.5 / h | <25 tired (speed −10%, slower work); <10 exhausted (speed −25%); 0: collapse asleep |

**Food balance per year, with trade.** 1 kg of grain makes about 1.8 meals as bread, or 2 as pottage. About 4 deer a year give about 120 meals, split between the two settlements.

| | Hamlet (10 people) | Hale Market (27 people) |
|---|---|---|
| Meals needed | ~320 | ~864 |
| From venison | ~80 | ~40 |
| Grain needed for food | ~126 kg | ~434 kg |
| Field / harvest | 300 tiles → ~345 kg | 600 tiles → ~690 kg |
| Seed kept | 75 kg | 150 kg |
| Lord's share | 35 kg (reeve keeps 20, sells the rest) | 69 kg (eaten by the manor, counted in its food) |
| **Balance** | **about 110 kg surplus** | **about 105 kg surplus** |

- **The food-margin pass** made the fields about 15% bigger (from 260 and 520 tiles), so that a normal year leaves some room for spoilage (about 60 kg a year) and part of a dry spell. A third bigger left grain at its floor price all year and the farmers broke.
- **D44 (14c)** set a floor under grain (0.6× base, the lord's assize) and cut the bakers' lease from 6d to 2d: after D43 grain still sold at 0.30× base, and on paper the farms, the bakers and the woodward lost coin every year.
- **D43 (14b)** raised the yield 15% (1.15 kg a sheaf) and let sheaves keep 16 days: the budget (14a) found the region 19–70 kg short a year once buyers cook half their meals from bought grain and the inn's meals are pottage, and 1,800–2,300 sheaves a survey spoiled before they were threshed.

**Tuning target**:
- **The hamlet sells grain to the town**, and the carter carries it.
- **The town sells tools, salt and cloth to the hamlet** and buys its firewood and charcoal (the town has no woodland of its own).
- **Each needs the other.**
- **Effect on disasters**: a local disaster in one settlement is softened by the other. Losing both harvests, or the road being cut, is a real famine.

## 33. Household planner (Phase 1 numbers)
- **Targets**: food = meals over the horizon × 1.15; seed = 0.25 kg × field tiles; fuel = burning until the end of next winter × 1.1, with the winter portion in stock by the start of winter.
- **Surplus**: anything above target × 1.1 is offered in bulk lots.
- **Wants** (§C3, D30; step 14e2, D50; on by default, `WorldState.wants`): a household keeps a savings target of 4 days of its food spending (two meals a person a day at what it pays for them: grain as pottage, and half bread for those that buy their food; ×2 if its head is Greedy), with the dues due in the next 8 days and what it owes on loans on top. On each market day it spends up to half of any coin beyond twice the food part (and the rest of the target, what its tools need, its open bids, and in summer and autumn the coin for the firewood it still has to buy toward winter: all of winter's burn and 4 days' more, less what it has, D63), in this order: replacing worn-out clothes, meals at the inn, a better tool, a better table. The meals at the inn go to as many of its people as the budget allows: one who sets out for one counts against it until served. This keeps coin circulating to the shop, the inn, the smith, the bakers and the hunter instead of piling up with whoever earns most.
  - **The wants trip** (D60, D63): the hamlet has no inn, so its people take their market-day meals at Hale Market's, after the day's work: someone hungry enough for one (below 75 Hunger), setting out between the end of their work day and 18:30, takes the coin from home, walks to the town's inn, eats there and walks home, by about 21:00 (3.2–3.6 hours there and back). Not while the household rations its food. Taken by day, it cost the hamlet its working time: winter fuel was in for 66% of household-winters. Their clothes and tools were already bought in town. Before it, the hamlet's meals at the inn were never eaten, and coin piled up there: the town's households ended 5–42% down over 60 days, the hamlet's up to 91% up, mostly with the hunter and the woodward.
  - **Tools and the coin they take**:
    - **Needs first**: a tool below 20% is mended while the smith has room for it (§34, D55), or replaced at the counter when it's past mending and the household has no good one of the kind besides. What they'll cost is kept from the wants.
    - **Once the savings are met**: each kind of tool worn below 40%, with none of the kind at least that good, is seen to, the most worn first: a mend if one of the kind can be mended and the smith has room (D53); otherwise, if none of the kind is worth mending, a new one at the counter, the old ones kept and worn out first. A worn-out tool kept as a spare doesn't stop the working one being seen to.
    - **The last mend**: a mend that would leave the tool's maximum below half a new one's isn't a want (at 40% it would win only a few uses for 4f); it waits for the need, at 20%.
    - **The coin**: each goes only while the coin left after the day's bids, beyond the savings target, the dues it owes and the needs, covers the 4f fee or the price. What they take is kept from the day's wants, and from what the household lends and pays in wages.
    - A tool left with the smith 2 days unmended comes back (§34).
  - **Comforts** (Phase 1's stand-in, behind the switch: the console's `wants off`, `--no-wants` for the sim, the survey and the budget): the savings target is half a year's expected coin costs, spending starts beyond the target itself, and tools wait for 20%. Wants were first built in 10b and taken out (D32): with the producers' trades losing coin, households spent their buffer and 223 of 288 were alive in 60 days against 279.
- **Clothing and tools wear out**: clothes lose 1 durability per day worn (a tunic lasts 80 days, shoes 48); worn-out clothes can still be worn until Warmth and Mood exist, so replacing them is a want, not a need. Each tool repair lowers the tool's maximum durability by 20%, so tools are eventually replaced. A worn tool isn't replaced while the household has a good one of the kind besides. A cooking pot loses 1 for each batch of pottage and breaks at 0 (D39).
  - **Starting clothes**: last year's, with 15–100% of their life left.
  - **Changing**: someone whose clothes are worn out changes into new ones from the household's stores at home, and the old ones are thrown away.
- **Wants (and comforts), in practice**:
  - **The budget**: half the coin beyond twice the food part of the savings target (with the comforts, beyond the target), the rest of the target, any dues owed, the bids it still has open on the board and what its tools take that day, needed or wanted (with wants), × the head's comfort spending (Frugal 0.5, Spendthrift 2).
  - **What it buys**: 40% of the budget on clothes (worn-out ones first, then any below 60% of their life, one of each kind a market day), 40% on meals at the inn (one each, taken in town when hungry enough), and 20% put by toward a better tool: a new one for its trade (the farmers' sickle, the woodward's axe, everyone else's knife) once its best is below 75%, bought when enough is put by. What the clothes don't use goes to the meals.
  - **A better table**: what's left after those buys food at a shop in the household's own settlement: smoked venison if a shop there has it, otherwise bread, up to 2 days of the household's meals. Not for the hunter or the bakers, who have their own.
  - **The lord**: the steward hands the lord's household half the lord's coin beyond his 300d coffer target to spend the same way.
- **Winter fuel** (D46): through summer and autumn, households also buy toward winter's fuel, a share for each of those 8 days so far (on the nth day, n eighths of what winter's hearths burn: twice the daily need for each of its 4 days), so it's all in stock by winter's start. Spread over two seasons, summer's spare firewood goes into it, and autumn's buying isn't all at once. The woodward keeps up to 400 firewood for sale.
- **The daily rhythm** (utility AI defaults): up at 05:00, work from 06:00 for about 11 hours (Industrious about 13, Lazy about 9; the woodward's household 2 hours more on its long days, below), meals around 07:00 and 18:00 or whenever Hunger falls below 50, the hearth banked for the night in the evening, and bed at 21:00, two to a bed. Someone below 15 Hunger or 8 Rest drops their work for food or sleep.
- **Evenings** (D64, step 13a): after supper and the day's work, an adult with nothing else to do sets out between 18:30 (or the end of their work day, if later) and 19:30 for the settlement's gathering place, the hamlet's cross or Hale Market's square, stays until 20:15 with whoever comes, and walks home to bed, without a torch (D65). Not while the household eats only once a day. An evening together raises opinions (§7). Before evenings, adults waited out 76–81% of the evening at home.
- **Feast days** (D64, step 13b; `Feasts`): twice a year, Midsummer (the 3rd day of summer) and Harvest home (the 3rd day of autumn, when the harvest is in).
  - **No trade work**: nobody works at their trade but the woodward, the labour board doesn't open and no stall is kept; chores, meals, the boards' dealing, shopping, trips and the cart go on. The woodward works (D66): fuel is a need, like the cart, and both feasts fall while the winter's firewood is laid in; with him resting too, winter fuel was in for 63% of household-winters (75% before feasts).
  - **The lord feeds the village**: on the eve the steward bids on Hale Market's board for grain for a meal for everyone in the barony (as pottage, 2 meals a kilo, in whole lots), with the lord's coin beyond his coffer target, as much as that buys, before that day's comforts take any of it. On the day the manor's people fetch water and cook it as pottage at both the manor's hearths until 11:00.
  - **The feast**: from 11:00 to 15:00 anyone hungry enough for a meal (below 75 Hunger) comes to the manor and is given a bowl while there's pottage; the hamlet's people set out by 13:00, and walk home after.
- **The woodward's long days** (D47): from summer to the end of autumn, while firewood is dearer than its base price on either board (as his household knows them) and his stock, with what's at his woodpiles, is below his stock space (400), his household works 2 hours longer (to about 19:00), to lay in the region's winter fuel.
- **Who does what**: any adult cooks pottage (for the members who would eat now: awake, and below their eating threshold or at a mealtime), fetches water and grain from the barn, keeps the hearth going and gathers deadwood when the household runs low (the woodward's household only when it has no wood of its own left). Each trade works its chain: the woodward fells, splits, saws and burns charcoal; the bakers mill, knead and bake (kneading a whole baking of 4 dough only when they have 2 firewood for the oven and 2 hours of the work day left); the farmers sow in spring, then harvest and thresh. The hunter has his own well, being far from the hamlet's. Someone with nothing else to do, in their own settlement by day, takes home any of the household's tools, coin or goods they still carry, so the others can find them (a job cut short can leave the household's only axe, or its grain, in someone's hands). Someone holding another household's things (a hired day cut short: the farm's flail) takes them back to that household before their own trade work, unless the day's hire there still needs them.
- **When it plans**: every day at 05:00 (before anyone wakes), and once when the world is created. The plan is kept on the household and shown when hovering over its home.
- **Horizon**: a farming household plans its food until its next harvest (and keeps its seed corn until the fields are sown, then again from harvest for next year). Households that buy their food plan 2 days ahead.
- **Urgency**: 0 with 4 or more days of supply, rising to 1 when there's none. Buy bids rise with it, up to 2.5×.
- **Rationing**:
  - Below the need over the horizon: 1.5 meals a day (members eat once Hunger falls below 38 instead of 50, with no top-ups at mealtimes).
  - Below 0.6× the need: 1 meal a day (below 25).
  - Seed corn is eaten only when a member's Hunger is ≤ 20 and there's nothing else.
- **The woodward's fuel** (D36): it plans its fuel like everyone else, counting the firewood at home, at its chopping block, and its logs there (5 bundles each) while it has an axe to split them. With none, it rations, bids for firewood and gathers deadwood like any household.
- **Fuel rationing**: with under 2 days of fuel, the hearth is lit only to cook a meal that's needed now, not kept burning. Gathering deadwood rises with fuel urgency; at half urgency or more, people search anywhere in daylight and put it ahead of their trade.
- **Agenda priority**: `shortfall × urgency`, adding up to +50% to job scores, but never above the chores (water, grain from the barn, fuel, cooking) or meals. Pressing work orders a household's trade; it never makes people go hungry for it.
  - **Only with the makings** (D38): making a good from what the household buys or grows (fibre from retted flax; the shop's tunics, hoods and strips from fibre, yarn or linen; its shoes and packs from leather) is on its agenda only while some of that is at hand. Otherwise a farm with no flax to beat would count as busy all year and never hire out its people.
- **Producing for sale**: a specialist keeps working its trade while the expected profit (known price × output − input cost) is positive and there are buyers or stock space.
  - **Stock space**: the woodward keeps up to 400 firewood (so he cuts ahead for winter), 20 planks, 30 charcoal, 16 arrows and a flail for sale (a farm that loses its only flail buys it), the smith 2 axes, 2 sickles, 4 knives and 6 pots, the bakers 24 loaves, the hunter 10 kg of smoked venison and 6 leather, the farms 10 kg of flax fibre, the general shop 6 pairs of shoes, 2 packs, 6 tunics, 6 hoods and 10 linen strips (on top of their own use).
  - **Goods that spoil**: with no history yet, a single lot; after that, the stock space less what spoiled on the household in the last 3 days (never below a lot).
  - **Goods that keep only a few days** (bread): made to sales instead. The stock for sale is 1.5 days of what the household sold over the last 3 days (on the boards, at its counter and at its stall), at least a lot (8 loaves) and at most the stock space (24). With no days behind it yet, a lot.
  - **Buyers**: it fills that space while it has seen bids for the good on a board it knows in the last 3 days, and otherwise keeps a single lot.
- **What it buys**:
  - **Food**: households that don't farm or bake buy ready food for about half their meals and grain to cook for the rest; farm households and bakers buy grain; anyone rationing fuel buys ready food.
  - **Ready food too dear**: when a meal of the ready food (less its taste extra) costs more than 3× a meal of pottage cooked at home (half a kg of grain plus the firewood of half an hour's cooking), a household that can cook buys grain for all its meals instead.
  - **Ready food**: bread, or smoked venison when it's better value a meal and the household can get it. The hunter doesn't buy his own.
    - **Here**: some was left unsold on its board the dawn before, or a shop in the settlement has it, at the board's price.
    - **Through the carter**: someone of the household saw it offered on the other board in the last 2 days. It's worth what the carter needs to bring it, the price seen there plus his freight over 0.9 (his margin), and the household bids that on its own board, where the carter sees the bid and brings it. Only while the household isn't short of food (urgency below 0.5): it takes a day or two to come.
  - **Taste** (the stand-in for Mood): a tasty food is worth 0.5f more a meal to a household, times its head's comfort spending (Frugal 0.5, Spendthrift 2). So venison at up to 0.5f a meal more than bread is still bought.
  - **Can't cook**: a household with food it can't cook (under a day of fuel and less than a day of ready food) also bids for a day's bread.
- **Short of coin**: a household that can't pay its urgent bid for a whole lot bids all it has for one lot, down to 0.75× the reference price. Before that it tries to borrow (§C3).
- **Alms**: a household with less than a day's food at home that it can eat or cook at its hearth (ready food, grain with its seed corn, raw meat; not flour or dough, which need the oven; food bought but not yet carried home doesn't count) and too little coin to buy a day's grain, or a lot of it if that's more (the least the board sells), asks the lord's officer (the reeve, or the steward at the manor) and is given a day's grain from the lord's barn in its settlement: 1 kg a member, once a day, while the lord has grain there. Not the lord's own household or his officers. Someone goes to the officer's home to ask, then fetches it from the barn. The planner checks at dawn, and a household that runs short later in the day asks then, so alms always come before theft (§10).
- **Where to buy**:
  1. The local board or shops.
  2. A carter order, if the other settlement's last known price × 1.1 plus freight is cheaper.
  3. A walk or ride to the other settlement, if fewer than 2 days of supply are left.
- **Trips to the other board**:
  - **When**: food or firewood with urgency ≥ 0.5 that the household's own board didn't fill that morning.
  - **Winter fuel** (D57): in summer and autumn, firewood toward winter's stock that the household's own board didn't fill that morning, at any urgency, so a town household lays in its winter fuel at the hamlet when it's cheaper there with the walk (and the hamlet's from the town's woodpile, the other way round). A hand on the labour board can make the trip for it (§34). Tried in 14f: winter fuel in for 78% of household-winters (74% without), 576 of 576 alive in 60 days on 16 seeds (573), and the town's poorest earn about three times the wages, as haulers.
  - **Where**: the other board, if the price the household knows there × 1.1 is within its bid and it hasn't seen that board without sellers of it in the last 2 days.
  - **The trip**: one adult takes the coin, sets off by 14:00, bids at the board, then pays for and carries home what they bought.

## 34. Market (Phase 1 numbers)
- **Boards**: one at the hamlet cross, one in the town square. Reference prices start at base.
- **Posting**:
  - Each dawn every household posts its plan's bids and asks on its own settlement's board, replacing yesterday's.
  - All of them are matched together, then any trips are planned.
  - Orders stand until the next dawn.
- **Bulk trading**: whole lots, at one clearing price at dawn (§11). Reference prices move at most ±25% a day, within 0.25×–4× base (grain 0.6×, the lord's assize, D44).
- **Matching**: the best bid against the best ask first; at equal prices, the earlier order first. A household never trades with itself.
- **Bids and asks**:
  - **Bids**: up to 2.5× reference at full urgency, within the coin the household has free. Coin promised in unpaid deals isn't free.
  - **Asks**: normally 1.05× reference, 0.9× with a large surplus (4 lots or more), +15% if Greedy, ±5% for opinion.
  - **Sellers compete**: goods that didn't sell yesterday are asked for 10% less than yesterday's ask (25% less for goods that spoil), down to 0.25× base (grain 0.6×).
  - **Prices follow sales**: a trade with some of a board good for sale that has sold none of it for 2 days, and had no ask for it on the board (less than a lot to offer), marks it down the same way: the board's reference price drops 10% a day (25% for goods that spoil), never below its cost or 0.25× base (grain 0.6×), and its counter price (1.25× the reference) follows. A household with nobody left alive marks nothing down.
  - **Never below cost**: a trade never asks (at the board or the counter) less than what its inputs cost at its board's prices plus 10%, through the steps it does itself (a baker's flour and dough). Its check that making something pays looks through the same chain, so bread follows grain and fuel.
  - **Asks by place**: each ask names where the goods are (the seller's stores, a station's pile or the barn).
- **Deals**:
  - **Ownership** moves at once, but the goods stay with the seller.
  - **Paying and collecting**: the buyer's household sends someone with the coin. They pay at the seller's home (for the lord's goods, at the reeve's or the manor) and carry away what they can. The rest waits for another trip.
  - **Lapsing**: a deal not paid within 4 days lapses and the goods go back to the seller.
- **Retail**: shop counter = reference × 1.25.
  - **Price adjustments**: +15% if the head is Greedy, and ±5% by the seller's opinion of the buyer (no sale at −40 or worse).
  - **Payment**: any quantity, paid on the spot at the seller's home.
  - **What it sells**: only what the household has beyond its own use.
- **Shops**:
  - **Who sells what**: the woodward (firewood, planks, charcoal, arrows, staves, clubs, flails), the bakers (bread, flour), the hunter (smoked and salted venison), the smith (axes, sickles, knives), the general shop (salt, linen, clothing, packs).
  - **Opening hours**: 06:00–17:00, while an adult of the household is awake and at home or in its yard (within 10 tiles). The inn serves until 21:00.
  - **Shop before trip**: food or fuel still urgently wanted after the morning's matching is bought at a shop in the settlement first, at up to the bid × 1.25. Only if no shop there has it does someone go to the other board.
  - **The other settlement's shops** (D36): if the other board isn't known to sell it within the bid either, someone walks to a shop in the other settlement that has it at up to the bid × 1.25 (setting off by 13:00). Ready food none of those shops have is made up with another ready food there, for as many meals at the same price a meal (bread with the hunter's smoked venison, 500 g a meal). So a household with coin doesn't starve at home while the other settlement's baker or hunter has food.
  - **Ready food instead** (step 15b, D71 a): food it bids for that no shop in either settlement has (grain, in a dearth), nor another ready food in the other settlement at the same price a meal, is made up with a ready food for the meals it's short of (less ready food already on its list), at a shop in its own settlement first, then the other's, at up to what a loaf would cost a meal at the counter at its bid (its bid's multiple × the bread's reference price × 1.25). A household too short of coin to bid for any lot of food on the board buys ready food at a counter the same way, with the coin it has. So a household that bakes or cooks its own grain doesn't starve with coin in a dearth while the hunter sells venison (the hamlet's bakers, with 177f, and then the inn on seed 15).
  - **Grain when there's no bread** (step 15c): a household that buys half its food as bread, when its shopping found no ready food to be had in either settlement and its food is still urgent the next morning, bids for grain with all of it that day. On seed 15's dearth with plenty of firewood, the town's smiths bid their whole purse for bread no baker had, and starved while the lord's barn sold grain.
  - **Trips that fall short**: on a trip, what the other board can't supply is tried at a shop there.
- **Services**: milling and oven fees (§25), inn meals 2f and beds 2f, repairs 4f, rides 1f, freight 1f per 20 kg.
  - **Inn meals**:
    - **Who eats there**: someone hungry with nothing ready to eat at hand or at home eats at an open inn within 60 tiles, if they carry 2f or can fetch it from home in the same settlement.
    - **The inn's stock**: it keeps up to 6 meals cooked for sale, fewer towards closing (one for every 2 hours left until 21:00), so little is left to spoil overnight. It cooks for its own people as they get hungry, and they eat from the same pot, but a meal for each of its own people is kept back from guests (D36), so it never sells its family's last food.
  - **Repairs**:
    - **When**: a tool below 20% durability goes to the smith while its maximum is at least half a new one's, and while the smith has room for it: charcoal beyond the tools already at his forge and those others plan to bring him that day (D55). Until then it stays at home, in use. With wants, below 40% once the savings are met (§33). Past mending, it's replaced at the smith's shop.
    - **How**: the owner pays 4f at the smith's home, leaves the tool on his forge and collects it once repaired. The smith repairs before forging; a repair takes a bundle of charcoal.
    - **If the smith's household is gone** (nobody of it left alive): owners take their tools back from the forge, unmended, and nobody takes tools there.
    - **If it waits 2 days unmended** (D53: the smith has no charcoal, and no coin to buy it): the owner takes it back, unmended, and the fee stays paid. Seeds 3 and 12 (in 14e2's survey, without the labour board): the woodward's only axe waited at a broke smith for 20 days, still counted as his, so he never bought another; with no felling there was no firewood or charcoal, and the manor, the reeve, the farms and the woodward starved.
- **Trades buy their inputs** on the board (at 1.1× reference):
  - **Bakers**: grain for two bakings beyond what's needed to fill their stock, and the oven's firewood.
  - **The smith**: planks and charcoal for the tools he's short of, and firewood for the pots (a bundle fires two) beyond what his hearth needs. Tools and pots are sold only at the counter, so he keeps his stock space full (2 axes, 2 sickles, 4 knives, 6 pots).
  - **The inn**: grain for the meals it sells.
  - **The hunter**: bark for the hides he has to tan (D35).
  - **The general shop**: leather for the shoes and packs it's short of (D35), and flax fibre for the bolts of linen its tunics, hoods and strips are short of, less the fibre, yarn and linen it has (D38).
- **The lord's reserve rule** (reeve and steward): sell the lord's grain above 2× base, and buy below 0.5× base.
  - **Selling**: the lord's grain in each barn beyond a 20 kg reserve is always offered (at 1.05×). Above 2× base the reserve goes too.
  - **Buying**: below 0.5× base they bid to refill the reserve.
- **The lord's household**: each dawn the steward tops the manor's own purse up to 15d from the lord's coin, for its food and fuel. The 300d coffer target governs only the lord's spending beyond that (wants, which come with market days).
- **Price knowledge**:
  - **The player**: you know a board's prices after visiting it that day. The carter knows both boards.
  - **NPC households**: they see their own settlement's board every day. They know the other board's prices as of the last time one of them stood at it. At the start, everyone knows both boards' opening prices.
  - **The carter brings news** (until rumors, Phase 2): whenever he stands at the other settlement's board, the households of his own settlement know it as he saw it: its prices, and what's offered there.

- **Hired labour** (D33, D34, steps 11a and 11b; kept as it stands after 14f's judgement, D56): a day's work is posted and taken on each settlement's board at dawn, after the households plan, like a good, at one wage for the day.
  - **Employers**: a household with pressing work asks for hands, bidding up to what a hand's day of it is worth, within the coin it can spare beyond its savings target, the dues it owes, its own bids and its trip:
    - **A farm** whose sowing, reaping and threshing today is more than its own adults can do in an 11-hour day: up to 2 hands. A hand's day is reckoned at 6 minutes a tile sown, 9 a tile reaped and 5 a sheaf threshed, walking and carrying included, and is worth the grain it brings in (a sheaf's grain, 1.15 kg, a tile reaped, at its board's price).
    - **The woodward**, with its firewood below half its target and an axe to spare: one hand, worth the firewood a day of felling and splitting makes (a bundle every 20 minutes).
    - **A household that planned a trip to the other board** (§33): one hand makes the trip for it, so none of its own loses the day; worth what buying there saves on its own bid. The hand takes the household's coin, buys on the other board, and brings home what fits; the rest waits there for the household to fetch, as on any trip.
    - **The woodward, with firewood for his town woodpile** (D62, §24.1): one carrier, worth what the town pays more than the hamlet for a day's loads (up to 40 bundles). Setting down the first load counts as the day's work.
  - **Workers**: adults of households short of coin (below their savings target) or with nothing pressing of their own (no agenda task at 0.3 or more), all but one of the household's adults (a household of one sends its one); not the lord's household, the reeve, the carter or the inn, nor a household wanting hands itself. They ask at least a day's food: two meals at what their household pays for them.
  - **The wage**: hands are matched highest bid to lowest ask while the bid covers the ask, at one wage: with workers left over, the lowest that clears (the last hired worker's ask); with employers left wanting, the highest; otherwise halfway.
  - **The day**: the worker has the employer's rights for the day (to take and handle its goods, use its stations, and every right it holds: the barn it rents, the woodward's cutting licence) and does the employer's work as one of its own, and what they make or buy is the employer's. Their own trade waits that day; meals, sleep and chores don't.
  - **Pay**: after 17:00 the worker brings back the employer's things and is paid at its home. A day never started isn't paid. A hauler's day counts as started once it trades at the other board for the household (until 14f a haul never counted, so haulers went unpaid). What the employer can't pay, it owes the worker's household as a debt (§C3's terms: due in 4 days). A hire not settled by the next dawn is settled then.

## 35. Opinions (Phase 1)
- **Starting values, changes, drift and effects**: as in §7.
- **In use in Phase 1**: trade refusal at −40 or lower, the ±5% price shift, and the theft and help changes.

## 36. What the player can do in Phase 1
- **Move and interact**: walk, carry, open, take, drop, give, eat, sleep, wait, pause.
- **Work**: any recipe they have the station, tool, inputs and right for, as a **timed action** with a skill roll, exactly like NPCs.
- **Trade**:
  - **Buying**: buy retail at shop counters, and buy or sell bulk lots on either board.
  - **Market day**: rent a stall to sell retail.
  - **Services**: buy them (milling, oven use, meals, a bed, a ride, freight, repairs).
- **Hunt**: with a bow, hold to draw and release. NPCs use the same rules (§31).
  - **Drawing**: 1.2 s × (1 − 0.025 × Archery).
  - **Hit chance**: `50% + 3% × Archery` within 10 tiles, −2% per tile beyond 10, ×0.5 when light is below 0.3, and −15% against a moving target (5% to 95%).
  - **Vital hits**: chance `20% + 2% × Archery`, ×1.5 damage.
  - **Damage**: 22 × skill and strength factors (§C2: `(0.7 + 0.03 × Archery) × (0.8 + 0.04 × Strength)`). Full damage to 20 tiles, falling to half at the bow's 40-tile reach.
  - **Deer**: 50 HP. Every shot startles the deer and it runs.
  - **Arrows**: half of those shot break or are lost. The rest can be picked up: by the deer for a miss, or with the carcass for a hit. Arrows in a deer that gets away stay in it.
  - **NPC hunters**: close in to 10 tiles and shoot while the deer isn't running; when it runs, they follow to where it stops. They don't hunt when the sky light is below 0.5 and stop when it falls below 0.3.
  - **Skill**: Archery grows with each shot, Hunting with the hours of a hunt that ends in a kill.
  - **Licence**: hunting without the licence is poaching.
- **Ways for the lodger to earn**:
  - **Small-scale trading** between the hamlet and the town, on foot or by cart.
  - **Gathering deadwood** to sell as firewood.
  - **Paying to use** the woodward's workbench, or the oven, to make goods to sell.
- **Fire**: carry a torch, or *set alight* (3 seconds next to a flammable tile).

## 37. Theft and witnesses (Phase 1)
- **Theft**: taking something whose owner isn't you, when you hold no use right to it. Felling the lord's trees or hunting his deer without a licence counts.
- **Witnesses**:
  - **Who**: any awake person who can see you under the light rules (§4) and can infer the owner. In Phase 1 every resident can infer the owner.
  - **When**: who saw it is settled the moment the deed is done, and kept with the record of the crime.
  - **Reporting**: a witness **reports to the reeve or the steward** the next time they meet. Full rumor spread comes in Phase 2. In Phase 1 *(starting values, D27)*:
    - **Who hears reports**: the lord's officers: the reeve, the steward, and the lord himself.
    - **Meeting**: both awake, within 4 tiles of each other, with nothing between them (the same building, or both outdoors with no building in the way).
    - **Who reports**: any witness outside the criminal's own household (they won't give their own away). An officer who sees a crime knows it at once.
    - **Once**: a crime is reported once, by the first witness to meet an officer; later meetings change nothing.
    - **Every crime is kept**, with who saw it and whether and to whom it was reported.
- **Consequences**:
  - **Opinion**: for a theft (food, the lord's deer or trees, someone's harvest), each witness's opinion of you −15 at once, or −40 for a witness who was robbed. Once it's reported, those robbed who didn't see it learn who did it: −40. For goods of the lord's, the one robbed is the lord.
  - **Faction reputation**: −10 with the Barony once the report is made (poaching −15, stealing timber −10; any other crime, such as arson, −10). A bad name has no other effect yet in Phase 1.
- **NPC food theft**: the rule in §17, with a threshold of 15 for everyone (D54: no morality trait or building desperation yet). It was built in 9a and switched off (D28) so the rest of the economy was built and balanced without it; it's on since the balance pass's 14e3 (D50; `WorldState.npc_theft`, the console's `theft off`, the sim's and survey's `--no-theft`). In Phase 1 (D26):
  - **No food**: under a meal the household can eat now: ready food, or, if it can cook (its hearth lit, or fuel for it at home), ready food, grain and raw meat together. Food bought and not yet carried home counts, since it's coming.
  - **No alms**: the household has none to ask for today (§33): given already, or none to be had.
  - **Can't buy any**: its coin, less what it owes on open deals, is under the cheapest meal for sale in its settlement: a meal at the inn (2f), a meal of ready food at a counter or stall, or the smallest lot of food on the board (grain only if it can cook).
  - **Believes no one sees it**: nobody awake outside its own household that the thief can see from where it steals. Who really saw it is settled by the light rules (§4), so a thief can be seen by someone it didn't see. Its own household doesn't count: they won't give it away.
  - **What**: a day's food for its household (2 meals a member), ready food first, then grain if it can cook.
  - **Where**: the home or station pile in its settlement where it gets the most of that, and the nearest of those that give as much. Starving neighbours have a meal or two at most, so thieves go to the bigger stores (the inn, the manor, the shops, the barns) rather than rob each other.
  - **Then**: it carries the food home, where it becomes the household's: Phase 1 doesn't follow stolen goods (taking them back comes with confrontation in Phase 2).
  - **When it's watched**: it gives up and tries again an hour later; at Hunger 5 or below it steals anyway.
  - **In the dark**: a thief lights no torch, and puts out one it carries.
  - **What witnesses think**: each witness outside the thief's household −15, one of the household robbed −40, at once. Reporting comes in step 9b.
- **Fire alarm**: anyone who sees a fire raises the alarm, and everyone within 30 tiles hears it and responds: sleepers wake, adults form the bucket line, children and the old keep clear (§39).

## 38. Weather and light

| Season | Day | Night | Daylight hours |
|---|---|---|---|
| Spring | 12 °C | 4 °C | 12 |
| Summer | 22 °C | 12 °C | 15 |
| Autumn | 12 °C | 4 °C | 12 |
| Winter | 0 °C | −6 °C | 9 |

- **Daylight**: centred on noon (spring sunrise 06:00, sunset 18:00). The first hour of daylight is dawn and the last is dusk, both at sky light 0.5.
- **Temperature**:
  - **Through the day**: coldest at 05:00 (the night temperature) and warmest at 15:00 (the day temperature), on a smooth curve.
  - **Effects**: crops (frost below 0 °C) and fuel use (hearths burn twice as fast in winter) only, until Warmth is designed.
- **The day's weather** is drawn at midnight from its own random stream.
- **Rain**:
  - **How often**: a day brings rain with a chance of 35% in spring, 20% in summer, 40% in autumn and 30% in winter. Below freezing it shows as snow, with the same effects.
  - **How long**: one spell a day, 3–10 hours long, at a random time.
  - **Effects**: it puts out fires, wets fuel, slows walking 10% on dirt (the road, fields and yards), and sets the sky light to 0.7 by day. At night the clouds hide the moon.
  - **Dry spells**: the third rainless day in a row and every one after it.
- **Storms**: 10% of summer days. A storm day rains like any other and brings 0–2 lightning strikes while it rains.
- **Wind**: each day a direction (one of 8) and a strength (0–1), which bias how fire spreads.
- **Moon**: each night is moonlit or moonless, at even odds (seeded). The night lasts until sunrise.
- **Light sources** (radius in tiles): torch 5, hearth 4, burning tile 4, oven and forge 3.
  - **When**: a hearth gives light whenever it burns, banked or not; an oven or a forge only while it's in use; a torch while it's lit.
  - **How much**: full at the source, fading evenly to nothing at the radius, so a hearth adds 0.5 two tiles away (§4).
- **Torches**:
  - **Lighting one**: at a lit hearth, oven or forge, with a torch you carry or one lying by the fire (or at home, in the stores). It takes a minute.
  - **Burning**: lighting a torch uses it up. It burns in the hand for 2 hours. Putting it out early wastes the rest.
  - **Who uses them**: the player, from Phase 1b, and NPCs going out in the dark (§4).

## 39. Fire

**Tile flammability**

| Tile | Flammability |
|---|---|
| Straw stockpile | 1.0 |
| Thatch roof | 0.9 |
| Dry grass | 0.6 |
| Timber wall | 0.5 |
| Grain sacks | 0.5 |
| Wet grass | 0.1 |
| Stone, slate, water | 0 |

- **What else burns**: grass, meadow, pasture, a field with standing wheat and forest floor count as grass (0.6 dry, 0.1 wet: rain today, once it has begun, or yesterday); a tree burns as long as a building. A building burns by its roof or walls, whichever burns better, so every thatched building burns at 0.9 (stone walls or not), and the manor (slate and stone) not at all. Grain lying in the open counts as grain sacks; grain kept indoors burns with the building. Dirt yards, roads, the square and ploughed fields don't burn, nor a tile that burned out in the last 4 days.

**Spread**: every fire step (36 in-game seconds), a burning tile has a chance to ignite each of its 8 neighbors: `flammability × intensity × wind_bias × (1 − wetness) × 0.06` (×0.7 diagonally). Fuel burns down.
- **Intensity**: a tile catches at 0.3 and grows by 0.15 a step to 1; with a quarter of its fuel left it dies down (×0.8 a step).
- **Fuel**: thatch 40 minutes, straw 10, grain 30, a tree 60, grass 5.
- **Wind**: the bias is 1 + its strength straight downwind and 1 − half its strength straight upwind.
- **Rain**: wetness is 0.8 while it rains, and rain lowers every burning tile's intensity by 0.25 a step, more than a fire grows, so rain puts fires out.

**Burned out**:
- **Goods**: everything on the tile burns (on the ground, in the piles of stations there, and a household's stores kept there), except coin and metal (iron bars, axes, sickles, knives).
- **Land**: its crop, tree and deadwood are gone.
- **Buildings**: once 60% of a building's tiles have burned out it is burned; it stays so until Phase 3. A fire put out with more than half its fuel left can burn again.
- **People**: anyone on a burning tile loses 3 × intensity health a step, and dies of it at 0.
- **The light**: a burning tile lights 4 tiles round (§38).

**Ways a fire starts**:
- **Deliberate**: *set alight* with a lit torch (3 seconds, next to the tile). Setting someone else's building or field alight is **arson**, recorded with its witnesses.
- **Dropped torch**: a lit torch whose carrier collapses or dies falls where they stand and sets the tile alight with a 25% chance each in-game minute until it burns out.
- **Hearth, oven and forge sparks**: 0.02% per hour for each lit one, ×3 in a dry spell and ×(1 + wind strength). The spark sets the station's tile alight.
- **Lightning**: summer storms come 10% of days, with 0–2 strikes each. A strike hits a random tile of the map and sets it alight with a chance of its flammability × (1 − wetness).

**Keeping clear**: anyone on a burning tile, or inside a burning building, gets out at once, even from bed. A household whose home is burning keeps away from it until it's out, unless they're in the bucket line.

**The alarm and the bucket line**:
- **The alarm**: anyone awake who sees a fire raises it. A burning building is seen from inside it, and from outdoors by anyone with a clear line to its door or within 3 tiles of it. Everyone within 30 tiles hears it, and sleepers wake. It lasts while anything within 30 tiles of where it was raised still burns.
- **Who fights**: adults (14 to 54) who hear it. Children and anyone 55 or over keep clear.
- **A bucket each**: a fighter needs a bucket: the household's (unless their home is the one burning) or one of the well's (each well has 2, the hunter's too). With no bucket to be had they keep clear, so the line is as long as the buckets.
- **The line**: it runs from the well nearest the fire to its head, an open tile outdoors within 2 tiles of the burning tile nearest that well. The first to join stands at the head, the others every 2 tiles back toward the well. No line is longer than 40 tiles.
- **Water**: each bucket in the line brings water once every 30 seconds (hauling it up) plus 7 seconds a tile from the well (passed hand to hand, there and back). It's thrown on the weakest burning tile within 6 tiles of the head that a bucket can reach (within 2 tiles of an open tile outdoors), and lowers its intensity by 0.25. When nothing within reach of the head burns, the line forms again where it still burns.
- **Soaked**: a tile put out with more than half its fuel left isn't burned out, and for an hour it burns no better than wet grass (0.1), so the fire beside it doesn't set it alight again at once.
- **Thanks**: a household thinks 5 better of each person who fights its house fire (once a fire).
- **Afterwards**: borrowed buckets go back to the well they came from.
- **A bucket in hand**: someone carrying a bucket of water can also throw it on a burning tile within 2 tiles (the player's way to help, from 1b).

**Losses**: destroyed items are recorded in the ledger with the cause "fire".

## 40. Starting role and death (Phase 1)
- **The player's start**:
  - **Role**: a **lodger** at the woodward's in the hamlet.
  - **Attributes**: rolled on a normal curve around 5, clamped to 2–8.
  - **Skills**: Woodcutting 3, Foraging 2, Archery 2, others 0–1.
  - **Coin and debt**: 8d, plus a debt of 12d to the reeve (a goal, not yet enforced).
  - **Belongings**: clothing, a knife, a bucket, 3 kg of grain, 4 loaves.
  - The random life generator replaces this in Phase 2.
- **Death**: no reload. You choose any living resident of either settlement to continue as, or start a new world.

## 41. Tuning constants

| Constant | Value |
|---|---|
| Day length at 1× | 40 real min |
| Sim tick | 0.1 real s (3.6 in-game s) |
| Season / year | 4 / 16 days |
| Walk / run | 3 / 5 tiles per s |
| Mule cart speed | ~2.5 tiles per s |
| Carry weight | 25 kg + 3 × Strength |
| Hunger drain / meal | −4 per h / +50 |
| Rest drain / sleep gain | −5 per h / +12.5 per h |
| Skill XP to level n | 100 × n^1.5 |
| Wheat growth / yield | 7 days / 4:1 |
| Fields | hamlet 300 tiles, town 600 tiles |
| Forest / deadwood | 350 trees (250 + a town stand of 100) / 1 bundle per 25 trees per day |
| Tree maturity | 32 days |
| Deer start / capacity / growth | 16 / 24 / +25% per year |
| Lord's share | 10% of harvest |
| Rent | 4d per year (farmers 6d, inn 8d; none for the hamlet baker, D49) |
| Licences | cutting 4d, hunting 3d per year |
| Oven & mill lease | 2d per year (D44) |
| Milling / oven fee | 1/16 of grain / 1 loaf in 8 |
| Retail markup | 1.25× reference |
| Price limits | ±25% per day; 0.25×–4× base; grain never below 0.6× (the assize, D44) |
| Max bid | 2.5× reference |
| Cart | 2 runs a day; ride 1f; freight 1f per 20 kg |
| Stall fee | 1f per market day (every 2 days) |
| Lord's coffer target | 300d |
| NPC theft threshold | Hunger 15 (desperate at 5) |
| Sight range | (8 + Perception) × light, minimum 2 |
| Torch | 2 in-game h, radius 5 |
| Spark chance | 0.02% per hour (×3 dry, ×1–2 wind) |
| Summer storm chance | 10% per day |
| Fire alarm hearing | 30 tiles |
| Bucket line | a bucket each; one every 30 s + 7 s a tile from the well; −0.25 intensity; up to 40 tiles; the head reaches 6 tiles round |
| Soaked tile | flammability 0.1 for 1 hour |
| Fire fighters | ages 14–54 |
| Autosave | on sleep, on quit, every 10 real min |

## 42. Phase 1 acceptance tests
- **Determinism**: two headless runs from the same seed give identical daily hashes.
- **Ledger**: zero unexplained item or coin changes.
- **Stability**: a 60-day run with no player. Both settlements survive, prices stay in bounds, the deer stay above 4, and the forest isn't cut bare. The survey checks these and the trade checks below on each seed (14g): "in bounds" as never at the 4x price cap, the forest as at least half its mature trees standing all along (saplings, a felled tree's coppice among them, aren't counted), the grain prices with up to 3 days of 60 beyond 1.3x.
- **Planner**: in a normal year every household keeps its seed and has its winter fuel in stock by the start of winter (fuel bought and waiting to be fetched counts; the 10% margin doesn't). The headless sim and the survey check this at the start of each winter.
- **How the survey's checks are judged** (D70): each of the stability, planner and trade checks on 12 seeds of 16 or more (three quarters of the seeds run, as D67 judges the success test), and winter fuel in for three quarters of household-winters or more; judged after a part for fuel and coin (15c).
- **Trade**:
  - The hamlet sells grain to the town and buys tools and salt (salt left out of the check until Phase 4 brings resupply, D61: nothing in the hamlet takes it yet).
  - The two boards' grain prices stay within about 1.3× of each other, except in a bad year (D59: a harvest about 12% short empties both settlements before the next, and that dearth is let bite; the success test is about it).
  - Neither settlement's total coin drifts by more than ±30% over 60 days.
- **Retail vs. bulk**: buying a lot on the board costs less per unit than buying the same goods at a counter.
- **Cart**: runs on schedule, carries passengers and freight, and fast-forwarding while riding works and can be interrupted.
- **Success test**: burning the hamlet's barn.
  - Local grain and bread prices spike.
  - Households with coin buy from Hale Market by cart or on foot, which drains their coin.
  - Households that can't pay ration, eat their seed and steal.
  - The town's price rises too.
  - There is no scripting involved.
  - **How it's run** (step 15a, `tools\barn.cmd`): each seed runs twice in step, alike but that at noon on the 2nd day of the first autumn (the harvest in) the hamlet's barn burns down in one of them, everything in it with it; the days after (to the next harvest) are compared with the world without the fire: the highest hamlet and town grain and bread prices, the hamlet's food bought in town and the coin of the households that bought it, household-days rationing food, seed corn eaten, thefts and alms, and the hamlet farm's field sown the next spring.
  - **How it's judged** (D67): it passes when, on 12 seeds of 16 or more (three quarters of the seeds run), the hamlet buys food in town, rationing rises, the hamlet's and the town's grain or bread prices rise above the world without the fire, and the buyers' coin drains. A spike of 1.5x or more, thefts and seed corn eaten are shown but not judged: they come where hunger bites (a winter burn brings the spike and thefts on most seeds), and after an autumn burn the seed burns with the barn, so the longer consequence is a smaller sowing the next spring rather than seed eaten.
- **Seasons**: wheat sown in spring is harvested by early autumn, and unharvested fields die in winter.
- **Light**: a theft in darkness beyond any light goes unwitnessed. The same theft beside a hearth is reported. A torch doubles the distance you can be seen from.
- **Rights**: felling a tree without a licence counts as theft if witnessed. Gathering deadwood as a resident is allowed.
- **How the checks without the player are run** (step 15b, `tools\accept.cmd`): each seed runs a year in the starting village, saved and loaded back every day at noon beside a twin that's never saved. Determinism, saving (each round trip hashes the same), the ledger, the harvest, retail vs bulk and the cart are read off the run; the rest are scenes set up in copies of the run, the cause scripted and the consequences left to the sim:
  - **Light**: on spring's last night, the hunter, starving, steals food from a hamlet home while its head lies awake across the room: with the hearth out nobody sees it; with it lit the head sees it, and the report reaches the lord's officers in the days after (the thief's name with the Barony and the household's opinion of him fall). A torch is judged by how far off an observer sees its bearer in the open: twice as far by day; at night far more, since it lights its bearer too.
  - **Rights**: the hunter fells one of the lord's trees with a neighbour watching (timber theft, seen; the logs stay the lord's; whether the neighbour meets an officer to report it in the 2 days after is shown, not judged); the woodward felling it, licensed, is no crime; the hunter gathering deadwood is no crime.
  - **Seasons**: every wheat tile sown in spring is reaped by the end of autumn's 2nd day; a strip the hamlet farm leaves standing from autumn's first day dies in the first winter night's frost.
  - **Retail vs. bulk** (D69): each lot bought on a board against the cheapest counter in that settlement with that much to sell, in whole farthings as both are paid (a lot no dearer passes; goods no counter there sells, or none has enough of, aren't compared).
  - **Cart** (D68): every run leaves within half an hour of its hour (a winter day without straw for the mule excepted); a hamlet farmer pays the fare, rides and gets down in town; the woodward's firewood goes as freight. Fast-forwarding while riding waits for the player (1b), as do saving and death's no-load and takeover.
- **Saving and death**: there is no load option. A save round trip gives an identical hash. Dying offers a takeover of another resident or a new world.

---

# Part C — Drafted for Phase 2 ("The Player's Hands")

These specs were written earlier and are kept for Phase 2.

## C1. Minigames and quality

| Minigame | Used for | Mechanic | What skill changes |
|---|---|---|---|
| Rhythm | chopping, reaping, threshing, grinding, sawing | press on a pulsing beat | window 120 ms + 12 ms per level |
| Feel | sowing, kneading | keep a gauge in a band | band +4% per level |
| Timing | baking | pull at the golden zone | zone +5% per level |
| Aim | bow | draw, sway, release | draw time 1.2 s × (1 − 0.025 × Archery); sway shrinks with Archery and Perception |
| Cut sequence | butchery | trace cut points | tolerance grows with Hunting; ±20% venison yield |

- **Effect on quality**: the player's minigame score takes the place of the NPC roll in the quality formula.
- **Skipping**: allowed at 8 or more levels above the task's difficulty.
- **Darkness**: shrinks all windows by 30%.

## C2. Melee combat and weapons
- **Stamina**: `80 + 4 × Endurance`. Regenerates 15 per second. A block costs 15, a dodge 20.
- **Damage**: `base × (0.7 + 0.03 × skill) × (0.8 + 0.04 × Strength) × region × (1 − armor%)`.
  - **Region multipliers**: head ×1.5, torso ×1, limbs ×0.8.
  - **Heavy attack**: ×1.6 damage and ×1.6 wind-up.
- **Wind-up**: `weapon wind-up × (1 − 0.03 × Melee) × (1.1 − 0.02 × Strength)`.
- **Glancing hits**: chance `30% − 1.25% × skill` (minimum 5%), for 40% damage.

| Weapon | Type | Hands | Base | Wind-up s | Reach | Stamina light / heavy | Block | Notes |
|---|---|---|---|---|---|---|---|---|
| Fists | blunt | — | 4 | 0.35 | 1 | 5 / 12 | 15% | always available |
| Knife | cut / pierce | 1 | 9 | 0.40 | 1 | 6 / 15 | 25% | fastest; bleeds |
| Club | blunt | 1 | 13 | 0.60 | 1 | 9 / 22 | 45% | fractures |
| Axe | cut | 1 | 17 | 0.80 | 1 | 12 / 28 | 40% | hardest-hitting; double tool wear |
| Quarterstaff | blunt | 2 | 11 | 0.55 | 2 | 8 / 20 | 70% | reach; best block |
| Hunting bow | pierce | 2 | 22 | draw 1.2 | full damage to 20, max 40 | 8 per draw | — | partial draw 40–100% |

- **Armor** (blunt / cut / pierce): tunic 5/5/0, hood 10/5/0, cloak 5/10/5, gambeson 40/30/15.
- **Health**:
  - **HP by region**: head 30, torso 60, arms 30, legs 40.
  - **Knockdown**: head or torso at 25% or less.
  - **Death**: head or torso at 0.
- **Bleeding**: `0.05 × damage` per second, halving every 60 seconds, against a blood pool of 100.
- **Fractures**: a blunt hit of 12 or more to a limb has a 35% chance to break it.
- **Healing**: 2 HP per hour resting. Fractures take 4 days.
- **NPC morale**: NPCs flee below 40% health unless Brave. Witnesses may confront a thief (shout, grab the item back, or attack).
- **Sanity checks**:
  - **Average peasants with clubs**: about 5 light hits to knock someone down.
  - **A trained fighter**: about 3 hits.
  - **A heavy axe blow to an unprotected head**: about 32, which can kill.

## C3. Credit and wants (brought forward to Phase 1c: credit in step 10a; wants tried in 10b, taken out (D32) and built again in the balance pass, 14e2)
- **Credit**: up to 8d to someone whose opinion is +20 or higher, due within 4 days. Unpaid debts stay as claims, and the creditor's opinion drops by 10 per overdue day. Built in Phase 1c (step 10a, D29):
  - **Who borrows**: a household short of coin, at the dawn plan, for something it needs: food or fuel it bids for urgently (urgency 0.5 or more), a pot or a trade's tool it has none of (D39), or its trade's inputs (the smith's charcoal and planks, the bakers' grain and firewood, the inn's grain, the carter's straw).
  - **Who lends**: the other households of its settlement whose head thinks +20 or better of its head (§C3; D64: evenings together raise opinions, so the +10 of D31, a neighbour in good standing while Phase 1's opinions stayed near the +10 neighbours start at, is gone), the one with the most to spare first. Each lends what it can spare: its coin at home beyond its savings target, its own bids and the dues it owes. A household owes at most 8d in all.
  - **The coin**: set aside at the lender's home at once, the borrower's from then on; the household plans its bids again with it, the morning's board counts it as the household's (so the bids it was borrowed for can fill that dawn), and someone fetches it that morning, before asking for alms or paying for the day's deals. Credit comes before alms.
  - **Repaying**: from the first coin left after the day's bids and the dues it owes, oldest loan first, never on the day it was lent; someone carries it to the lender's home.
  - **Overdue**: due 4 days after it was lent; each day after, the lender's head thinks 10 worse of the borrower's head (so one overdue day takes a neighbour at +10 below it). An unpaid loan stays as the lender's claim; enforcing debts is deferred.
- **Wants** (built in Phase 1c, 14e2, D30; the numbers in §33):
  - **Savings target**: 4 days of food spending (×2 if Greedy), with dues due in 8 days and loans owed on top.
  - **Once savings are met**: mend or replace tools at 40% durability.
  - **With coin beyond twice the food part of the savings target** (and the rest of it, §33): buy better clothing or a spare tool, and (kept from Phase 1's comforts) meals at the inn and a better table, so coin still reaches the inn, the bakers and the hunter.

## C4. Rumors
- **How they spread**: when two people meet (at a meal, the well, the board or the inn), each rumor has a 30% base chance to pass, modified by Speech and opinion.
- **Contents**: subject, claim, source and origin day, with a small chance of distortion on each retelling.
- **Rumor types**: crime witnessed, price seen, fire, shortage, injury.
- **Rumor journal**: records what you heard, from whom, and when.
- **Price knowledge**: rumors carry prices from other boards.

## C5. Random starting life
- **Role**: a household member or a lodger.
- **Attributes**: rolled on a normal curve around 5, clamped to 2–8.
- **Skills**: a trade skill of 4–8, others 0–3.
- **Also**: 1–2 traits, 4–40d, a starting kit, relationships, and an obligation (a debt of 6–24d, rent owed, or an apprenticeship).
- **Reroll**: allowed before play starts.
