# Status

Where the build stands and what each finished part found. The newest is at the top of each list. Open design questions live in [DECISIONS.md](DECISIONS.md); the phases and steps in [PLAN.md](PLAN.md).

## Now (2026-12-09)
- **Phase 1a** (steps 1–8) is done; its 60-day stability goal waits for the balance pass. **D24 and D28 set the order**: the player side (1b) waits until the economy is built and balanced, and the content comes before the balance pass. Next in 1c: 12 the new chains (12a tanning and leatherwork, 12b0's fixes, 12b flax and linen and 12c pottery done; brewing after the balance pass, D37), 14 the balance pass (with theft, wants and pots), then 13 NPC routines (D41), 15 the burned-barn test without the player. Then 1b. See PLAN.md.
- **Step 9** (theft and witnesses) is built; NPC food theft was switched off (D28) until the balance pass and **is on since 14e3** (`WorldState.npc_theft`, the console's `theft off`, `--no-theft` for the sim and the survey), the same rule for everyone (D54).
- **Step 10** is done: credit between neighbours (lenders need +10, D31); wants were built and taken out again (D32), and came back in 14e2.
- **Step 11** is done: the labour board (D33, kept on by D34): farm hands, the woodward's hands, haulers.
- **Step 12a** is done: tanning and leatherwork (D35). **12b0** (D36 a) fixed the two known causes of collapse. **12b** is done: flax and linen (D38 a). **12c** is done: cooking pots made by the smith (D39 a), the need switched off until the balance pass (D40 a). **Step 14, the balance pass** (D42 a): 14a, the budget, 14b, a grain margin (D43 b), 14c, the trades that pay (D44 a: the lord's assize under grain, the bakers' lease at 2d; and the woodward's flail), and 14d, the woodward's woodpiles (D45 a), winter fuel laid in over summer and autumn (D46 a) and the woodward's long days (D47 a), and the hamlet baker's rent (D49 a), are done; winter fuel is rechecked at 14f (D48 a). **14e** (D50 a: pots, then wants, then theft): 14e1, pots needed by default, is built, with grain for a pot and gruel without one (D51 a) and threshing by hand without a flail (D52 a). **14e2, wants (D30), is done and on by default** (`WorldState.wants`; the console's `wants off`, `--no-wants`), with a tool left with a smith who can't mend it taken back after 2 days (D53 a). **14e3, theft on by default, is done** (D54 a: the same rule for everyone), with the review of #9's fixes (D55 a: a badly worn tool waits at home for a smith with room). **14f is done**: the labour board judged (kept, D56 a; hired haulers are paid at last) and winter fuel rechecked. **14g's first part is done**: trips for winter fuel (D57 a) and the survey makes GDD §42's stability and trade checks (D58 a). **14g's second part is done**: the wants trip (D60 b), the woodward's carriers (D62 a, carrying only what the cart can't), salt out of the check (D61 a), bad years let bite (D59 b). **14g ends with D63 a** (the wants trip after work, winter fuel before wants), **and so does the balance pass**: 576 of 576 alive. **Step 13 has begun** (D64 a: evenings, then feast days). **13a, evenings, is done**: friendships form (80% of neighbouring heads at +20), credit asks +20 again, and the evening's walk goes without a torch (D65 a); 576 of 576 alive. **13b, feast days, is done**: about 30 bowls a feast, and the woodward works on feast days (D66 a), so winter fuel is in for 79%. **Step 13 is done.** **15a, the burned-barn test, is built** (`tools\barn.cmd`): the chain runs on its own (the hamlet buys in town on 16 seeds, rationing and the town's price rise on 15, its buyers' coin drains on 13), but the hamlet's price spikes 1.5x on only 7 and no seed corn is eaten (it burns with the barn). **15a ends with D67 a**: the autumn burn passes when each judged check holds on 12 seeds of 16 or more, and it passes. **15b's first part is done** (`tools\accept.cmd`): GDD §42's checks without the player, made in the real village; every one passes on all 16 seeds but the cart's (its schedule on 1, passengers on 15), and the carter's drive now goes to the adult nearest the cart, at a cost in winter fuel (77% to 70%). **15b's second part is done** (D68 a): the carter's household keeps to the cart (one adult in reach of it before each run, his meals by the cart, the one in reach drives, called to the run from a chore; nobody off a moving cart; the fare back to a passenger who gets off), and every run leaves within 9 minutes on all 16 seeds; D69 a keeps retail vs bulk as it's judged. With it, a fix the survey found: a household that buys grain, in a dearth with none for sale, buys ready food instead rather than starve with coin. **15b is done.** **15c, fuel and coin (D70 a)**: its first part is done (a kit tool worn to nothing bought again; grain when there's no bread; the town's firewood traced to the woodward's walk to ever more distant trees), and so is its second (D72 a: coppice and a log drag), with winter fuel in for 92% of household-winters. Judged as D67 judges the barn test, every check passes but grain within 1.3x (10 of 16) and acceptance's freight (15 of 16). **Next: D73–D75's answers** (the grain gap, the woodward's firewood to town, the hamlet's coin), then the survey's checks are judged again.
- **Tests**: 406 pass (run one suite at a time: two at once share Godot's user folder and clash over the test saves). Twin runs are clean (16 days: 36/36), also with a save and reload every day and with --churn; 24 days with loans; and 40 days on seed 4 with thefts.
- **Balance** (60 days, seeds 1–16, the survey, pots needed, wants, theft on, the labour board, trips for winter fuel, the wants trip after work, winter fuel before wants, carriers, evenings without torches, credit at +20, feast days with the woodward working, the review of PR 10's fixes, 15b's carter (D68 a), ready food instead of grain, 15c's first part, and coppice and the log drag (D72 a)): 576 of 576 alive; every farm keeps its seed every winter; thefts 10, alms 168, loans 436. GDD §42 (seeds passing of 16): both settlements 16, deer 16, forest (mature trees) 16, tools to the hamlet 16, hamlet grain to town 15, never at the cap 14, coin within 30% 12, grain within 1.3x 10. Winter fuel is in for 92% of household-winters (50 winter household-days rationing fuel); town firewood reaches its cap on 2 seeds (10 days). Grain sits at its floor (0.72f a kg) in the hamlet nearly all the time; the town's runs above it after a rise before the harvest, and on seed 16 the carter is too poor to carry grain (D73). The hamlet's coin rises more than 30% on 4 seeds, all of it with the hunter (D75). Single seeds still swing by 20 or more between near-identical builds.
- **Left for the balance pass** (step 14): the food supply (regional grain shortages before the harvest, when neither board has grain and the bakers, the town farms, the smiths and sometimes the inn starve; the hamlet bakers' last flour, less than a baking, counted as food but never baked; 2,000–2,700 sheaves a survey spoiling before they're threshed, up to 580 on a bad seed); the inn's household still starving on a few seeds when the only food left sits behind a shut counter; town winter fuel (D22); the producers whose trades don't pay, who end at their 8d credit limit, overdue, while coin pools at the inn, the shop, the hunter and the carter; the woodward's household nearly broke with firewood at its floor price; the leather and linen chains' tuning (fibre piling up at the farms, few clothes bought, since replacing them is a comfort); pots (D40: switched on again once the trades pay and the smith keeps up).
- **Balance numbers**: `tools\survey.cmd` (60 days, seeds 1–4) gives the alive counts, deaths, price ranges, spoilage, alms, thefts, loans, hires (by task and by household, with each task's wages), the leather and linen chains' output, pots fired and broken, the winter fuel check (with who was short and the winter days rationing fuel), and the most and least coin in one report; `--no-theft` turns NPC theft off (on by default since 14e3), `--no-pots` lets pottage be cooked without a pot (needed by default since D50), `--no-wants` keeps the comforts in place of wants (on by default since 14e2), `--credit-opinion=N` tries another lending threshold, `--no-labour` turns hiring off. Run it before and after any change that touches food, prices or work.
- **Open**: D27 (reports; live now that theft is on), D73 (grain within 1.3x), D74 (the woodward's firewood to town while the hamlet's is above base), D75 (something for the hamlet's coin).

## The food margin (as found in 6a–6c; the follow-ups below answered it)
- **Before 6a** (no weather): the 60-day run (seed 1) ended with 30 of 36 alive. The hunter starves (no hunting until 6d), and the smith and the hamlet bakers go broke while coin pools with the carter, shop, inn and reeve.
- **After 6a, with dry-spell losses**: the region has no spare grain. 60 days end with 7 (seed 1, a 30% year), 26 (seed 2, 6–8% losses), 12 (seed 3) and 15 (seed 4) of 36 alive. The market works (grain bids reach 3–4f/kg); there is simply no grain left before harvest.
- **After 6b, spoilage made it worse** (60 days, seeds 1–4):
  - With dry spells: 13, 9, 9, 9 alive (before 6b: 7, 26, 12, 15). Without dry-spell losses: 24, 24, 7, 13 (before: 30, 17, 19, 31).
  - Per 60 days about 100–300 loaves, 85–180 pottage (leftovers of 2-meal batches) and, in collapsing runs, 20–230 unthreshed sheaves spoil: roughly 60 kg of grain a year before the sheaves, most of the margin. Bread is the biggest item (bakers and the carter).
  - Town bread runs dearer (2–2.7f around days 8–14, before 1.6–1.8f) because it can't pile up.
  - "eat: the food was gone" failures rose (about 10 a day): people walk home for a portion someone else just ate. Time lost, not food.

## Done

### 15c, second part: coppice and the log drag (D72 a), the checks judged
- **Built** (D72 a, decided 2026-12-09):
  1. **Coppice** (`JobSystem._apply_effect`, `fell_tree`): a felled tree leaves a sapling where it stood, maturing in 32 days like any other (GDD §31), so the woodward's cut stays near his yard. A tree that burns is gone.
  2. **The log drag** (a take marked `"drag"` may load its taker up to `JobSystem.DRAG_KG`, 130 kg; `TradeJobs.Woodward`'s felling): the woodward, or a hand hired to fell, brings a tree's three logs and its bark to the chopping block in one trip, instead of three.
  3. **The survey's forest check counts mature trees** (`survey.gd`'s `_mature_trees`; GDD §42, README): with coppice, counting every tree would keep it at 100% however much was felled. The lowest is 177–227 of 350 (51–65%), seed 4 the closest to half.
- **Tests**: `test_the_woodward_drags_a_trees_logs_home_in_one_trip`; the felling tests now find a sapling where the tree stood and count mature trees.
- **The survey** (60 days, seeds 1–16; the first part's in brackets): **576 of 576 alive** (576); thefts 10, 6 reported (19); alms 168 (203); loans 436 (621); **winter fuel in for 92% of household-winters** (73%), 50 winter household-days rationing fuel (304). Town firewood at its cap on 2 seeds for 10 days (11 seeds, 192 days). GDD §42 (seeds passing of 16): both settlements, deer, forest (mature trees) and tools to the hamlet 16; hamlet grain to town 15; never at the cap 14 (5); coin within 30% 12 (5); grain within 1.3x 10 (12). The copy in the first part (573 alive) differed: there the drag was a carrying allowance, here a take; seed 15's smiths live.
- **The burned-barn test** (autumn burn, seeds 1–16): **PASS**, above the bar: the hamlet buys in town, rationing and the hamlet's price 16; the town's price 15 (12); the buyers' coin 14 (16; not 1, 16); every judged check on 13 seeds (12). Shown: a 1.5x spike 9, thefts 7, seed corn eaten 2.
- **Acceptance** (16 seeds, a year each): every check passes on all 16 seeds but **the cart's freight on seed 16**: no run carried anyone's goods in the year (D74).
- **The checks judged as D67 judges the barn test** (D70 a: each on 12 seeds of 16 or more; winter fuel in for three quarters of household-winters or more): winter fuel (92%) and every survey check pass but **grain within 1.3x (10)**; acceptance's freight passes on 15. The coin check passes at the bar (12).
- **Found**:
  - **Grain within 1.3x** (D73): it's always the town's grain that's dear, the hamlet's at its 0.72f floor. Seeds 3, 6 and 10: after a rise before the harvest the town's price comes down 30% of the way to the best ask a day while its sellers ask near it, so it stays at 0.94–1.45f for a week with nobody bidding, while the hamlet's grain is in glut. Seed 16: the carter is broke from day 12 (carrying firewood stopped paying once it was off its cap; before D72 he was among the five richest households on 6 seeds, now on 1), so in the 4th year's spring the town's grain reaches 2.6f a kg (bids at 5.2f) with 250 kg asked at 0.72f in the hamlet. Seed 1: both boards short before the 2nd harvest. Seed 15: its bad year (D59 b).
  - **The cart's freight on seed 16** (D74): the woodward had 50–190 bundles, but town households laying in winter fuel at the hamlet (D57) kept its price at 1.1–1.3x base all year, and D45's rule sends nothing while the hamlet's price is above base, though the town's reached 3.9x.
  - **The hamlet's coin** (D75): it's the hunter's purse, 60f to 300–410f on each seed where the hamlet rises more than 30% (6, 7, 10, 11). He lives alone and his wants find little to buy.
  - **Trials in copies** (60 days, 16 seeds; alive, winter fuel, then §42's grain within 1.3x / coin within 30% / never at the cap): the town's households walking to the hamlet for grain at any urgency when it's 1.3x cheaper there: 576, 93%, 10/12/14 (the widest gap on seed 16 down from 3.6x to 1.8x). The check read on the cheapest grain standing on each board: 10. The carter carrying grain on the price gap alone: 572 (the hamlet woodward's household on seed 10 and one of them on 13, the carter on 14), 86%, 13/14/11, thefts 55. A one-sided board's price falling to the best ask in a day: 576, 91%, 11/14/14 (the hamlet's grain to town 13). The woodward shipping on the price gap alone (D74 a): 576, 92%, 11/11/15, and acceptance passes on all 16 seeds. The lord's share of the deer, 10f a deer (D75 a): 576, 93%, 12/16/15, thefts 3. Both D74 a and D75 a: **576, 94%, 12/16/16**: every survey check passes the bar, town firewood never at its cap, thefts 3.
- **Tests and runs**: 406 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.
- **The questions**: D73 (grain within 1.3x), D74 (the woodward's firewood to town while the hamlet's is above base), D75 (something for the hamlet's coin).

### 15c, first part: fuel diagnosed, two fixes, the woodward's walk asked (D72)
- **Built**:
  1. **A tool worn to nothing is as good as none** (`HouseholdPlanner.plan_household`'s kit check): on seeds 3 and 12 the woodward's only axe wore to 0 at home. It was still "mendable" (its top at 51%), but the smith, broke and without charcoal, had no room, so the planner neither mended nor replaced it, and with 200–300f at home and two axes on the smith's counter the woodward stopped felling. Now a kit tool at 0 counts as missing and is bought first (GDD §33). The 4th winter on those seeds: winter fuel in for 4 and 7 households of 14, against none.
  2. **Grain when there's no bread** (`HouseholdPlanner._orders`, `plan_shopping`; GDD §34): a household that buys half its food as bread, when its shopping found no ready food anywhere and its food is still urgent the next morning, bids grain with all of it. Found on seed 15's dearth once firewood was plentiful: the town's smiths bid their whole purse for 8 loaves no baker had, and starved with 47–68f while the lord's barn sold grain. It bought them 9 days. On this build it changes nothing (dearths with empty counters don't happen with firewood at its cap).
- **Tests**: `test_an_axe_worn_to_nothing_is_bought_again`, `test_no_bread_anywhere_means_grain_for_all_of_it_the_next_day`.
- **Found** (the town's firewood):
  - **The woodward's walk**: he fells the mature tree nearest his block, and the near forest is cut out within weeks: on seed 2 the nearest is 11 tiles away on day 0, 45 by day 12, 70 by day 36 and 90 by day 52 (saplings only spread from mature trees within 4 tiles, so the clearing fills in from its edge). A felling trip (45 minutes' work and three round trips with a 40 kg log) takes about 2¾ hours, three quarters of it walking. He fells all day, about 11.6 logs, while the one who splits them rests 6½ hours.
  - **Supply and use** (seed 2, 60 days, a day): 56 bundles split and 10 of deadwood gathered; 44 burned in hearths, 6 baking, 9 for torches, 1 smoking, 4 lost to fires. So his stock never builds toward its 400, the town (which needs the cart or carriers) is short first, and the shipping rule sends nothing while the hamlet's own price is above base.
  - **Trials in copies** (60 days, 16 seeds; alive, winter fuel, town firewood at its cap, §42's never at the cap / coin within 30% / grain within 1.3x): this build 576, 73%, 11 seeds 192 days, 5/5/12. A second feller with a spare axe 576, 76%, 10 seeds 160 days, 6/6/12. Coppice (a felled tree's stump sprouts again) 576, 80%, 9 seeds 113 days, 7/7/11. A log drag (a tree's three logs home in one trip) 570, 92%, 3 seeds 19 days, 12/13/10 (the inn's family and a smith on seed 15, the shop's couple on seed 6). Coppice and the drag 573, 93%, 2 seeds 11 days, 13/9/11 (with the bread fix); with the second feller as well 573, 93%, 2 seeds 10 days, 13/12/11 (before it). The question is D72.
  - **The bad year with plenty of firewood**: with the drag, seed 15's dearth runs deeper in town (grain to 4.2f a kg, against 2.5f), as the town's households keep the coin they no longer spend on firewood. The smiths (3), who earn nothing in a dearth, starve on days 52–53 once their coin is gone (43–44 before the bread fix). Two ways of giving alms in a dearth made it worse: the lord keeping his 20 kg reserve for alms (565 alive; the manor's household starved too, with that grain off the market) and alms in the lord's coin when his barn is empty (570; the inn's family too). D59 b lets bad years bite, so it's left there.
  - **The hamlet's coin**: it rises on 15 seeds, by up to 60% (more than 30% on 11), mostly with the hunter and the woodward selling venison and firewood to the town at up to its cap. With coppice and the drag it rises −11 to +38% (more than 30% on 7): the second item of D70 a (something for the hamlet to spend in town) is measured again once D72 is built.
  - **Torches** burn about 9 bundles a day, a sixth of the hearths' use (GDD §38: a torch for every walk out in the dark).
- **The survey** (this build, 60 days, seeds 1–16): **576 of 576 alive**; thefts 19, 11 reported; alms 203; loans 621; winter fuel in for 73% of household-winters, 304 winter days rationing. GDD §42: both settlements, deer, forest and tools to the hamlet 16; hamlet grain to town 15; grain within 1.3x 12; coin within 30% 5; never at the cap 5 (town firewood at its cap on 11 seeds, 192 days; town bread on seed 6, 7 days).
- **The burned-barn test** (autumn burn, seeds 1–16): **PASS** at the bar, as at 15b: the hamlet buys in town, rationing, the hamlet's price and the buyers' coin 16; the town's price 12 (not 5, 7, 11, 12); all five on 12 seeds. Shown: a 1.5x spike 9, thefts 8, seed corn eaten 1.
- **Acceptance** (16 seeds, a year each): **PASS**, every check on all 16 seeds; the cart's latest run 9 minutes behind its hour.
- **Tests and runs**: 405 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.
- **The question**: D72 (the woodward's walk to the trees).

### 15b, second part: the carter keeps to the cart (D68 a)
- **Built** (D68 a, D69 a, D70 a decided on 2026-12-09):
  1. **Keeping to the cart** (`MarketJobs.Carter.keeps_away`, checked for every job in `AISystem.choose`): while the cart stands and a run is still due today, an adult of the carter's household takes no job whose walk (there and back, with half an hour's slack) keeps them more than 40 tiles from the cart in the 2 hours before the run, unless another adult of the household stays in reach. Sleep, meals, a fire and the carter's own work aren't held back. The inspector's why reads "keeps to the cart".
  2. **A meal by the cart** (`MarketJobs.Carter.meal_by_cart`, from `NeedsJobs.Eat`): the meal carried first, then food bought with the coin carried at an open counter within 80 tiles of the cart, never a walk home. The inn treat, the wants trip and the feast are skipped when they'd keep him away. A meal bought to eat isn't the plan's shopping (`"meal": true` on the buy).
  3. **Who drives** (`MarketJobs.Carter.may_drive`, in place of the first part's `nearest_driver`): an adult in reach of the cart; with none in reach, the awake adult nearest it; anyone half an hour after the hour. **The call to the run** (`MarketJobs.Carter.drive_due`, an interrupt in `AISystem._should_interrupt`): from 18 minutes before the hour, the one who'd drive leaves a chore, a trade's work or a hire for it (not sleep, a meal, a fire or the carter's own work).
  4. **Nobody off a moving cart**: `AISystem._should_interrupt` leaves a rider, the driver too, aboard while the cart is on the road. On seed 1 a fire alarm took the driver off and the cart went on alone.
  5. **The fare back** (`CartSystem.refund`, from the `ride` action): a passenger who gets off a cart that hasn't left within the hour gets the 1f back, from the cart's coin, else the driver's purse.
  6. **The rights check** now judges what the GDD says (the felling is timber theft and seen, the logs stay the lord's, the licensed felling is no crime) and shows the report and the name lost. On seed 11 the neighbour saw the felling but hadn't reported it within 2 days.
  7. **The starving with coin** (a fix the survey found, in D36's spirit): on seed 15 the hamlet's bakers starved on day 38 with 177f at home, while the hunter next door sold smoked venison. Their plan bids for grain (a baker's household bakes its own bread), nobody sold any in the dearth, and the shopping list made up for a missing food with another only when the food was itself a ready food, and only in the other settlement. Once they rationed, the wants trip to the town's inn (their only meals for days) stopped too. Now a food bid that no shop in either settlement can fill is made up with a ready food for the meals short (less ready food already on the list), at a shop in the household's own settlement first, at up to a loaf's counter price a meal at its bid (`HouseholdPlanner._food_instead`; the price kept by D71 a). With that fixed, the town's inn starved on day 52 instead: 12f, short of any lot of grain on the board, so it bid for none and bought nothing. A household too short of coin to bid for any lot of food now buys ready food at a counter the same way, with what it has. Tests: `test_a_baker_with_no_grain_to_buy_buys_venison_at_home`, `test_too_little_coin_for_a_lot_buys_food_at_a_counter`.
- **Tests**: `test_one_of_the_carters_stays_by_the_cart`, `test_the_carter_eats_by_the_cart_away_from_home`, `test_a_rider_gets_the_fare_back_if_the_cart_doesnt_leave`, `test_the_run_due_calls_the_one_by_the_cart_from_a_chore`, `test_nobody_gets_off_a_moving_cart`, and the two above.
- **Found** (acceptance, 16 seeds, a year each):
  - **Every check passes on all 16 seeds**, the cart's too. **The cart's schedule**: all 1,024 runs left, the latest 9 minutes behind its hour (3 minutes on 10 seeds). Late runs over 30 minutes fell from 43 (the first part's fix) to 11 with keeping to the cart and the meal by the cart (6 seeds passing), to 2 with who may drive and the call to the run (14 seeds), to none with the counter near the cart. The causes on the way: a fire alarm taking the driver off the moving cart (seed 1); two adults both near the cart handing the drive back and forth (seed 16); a meal bought at the hunter's home, halfway to town (seeds 8 and 11). **Passengers**: on all 16 seeds the farmer pays 1f, rides and gets down in town 1.6–1.8 hours later; 42 rides on their own (1 or 2 people a seed). **Freight**: 124 runs carried 2,800 bundles of others' firewood.
  - **Rights**: the felling is timber theft and seen on all 16 seeds, and reported 6–32 hours later on 15 (on seed 11 not within 2 days, so the name isn't lost there). **Light**, **seasons**, **retail vs bulk** (1,757 lots, 868 compared: 798 cheaper, 70 the same, none dearer) and **determinism, saving, the ledger** as before.
- **The survey** (60 days, seeds 1–16; the first part's in brackets): **576 of 576 alive** (576; 574 on the D68 build before the starvation fix: the hamlet's bakers on seed 15); thefts 19, 11 reported (33, 27); alms 198 (237); loans 651 (586); winter fuel in for 72% of household-winters (70%; 75% on the D68 build), the first winter 187 households of 224 (174), 303 winter days rationing fuel (312). GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; hamlet grain to town 15 (16); grain within 1.3x 12 (12); coin within 30% 6 (9: the hamlet's coin rises 12–60% on 14 seeds, more than 30% on 10; the town's falls 8–33%, more than 30% on 1); never at the cap 5 (5): town firewood at its cap on 11 seeds, 185 days (11, 173), town bread on 1 (seed 6, 7 days). On seeds 3 and 12 the woodward runs out of firewood by the 4th winter and nobody has their fuel in (5 and 12 before).
- **The burned-barn test** (autumn burn, seeds 1–16): **PASS**, at the bar. The hamlet buys in town 16, rationing 16, the hamlet's price 16, the town's price 12 (not 5, 7, 11, 12), the buyers' coin 16; all five on 12 seeds. Two lanes of 4 (seeds 5–8 and 9–12) fail on their own. Shown: a 1.5x spike 9, thefts 8, seed corn eaten on 1. On the D68 build before the starvation fix it failed: the town's price on 11 (not 3, 4, 5, 7, 11), the buyers' coin on 14. The town's price is the closest check: the hamlet's food bought in town is bought at counters, which don't raise the board's price, so the highest town price with and without the fire is often the same (seed 4: grain 0.80, bread 1.51 in both).
- **Tests and runs**: 403 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.
- **The question**: D71 (what the starving with coin pay for ready food in place of grain); a, as built (2026-12-09).
- **15b is done.** Next, 15c (D70 a): fuel and coin before the survey's checks are judged.

### 15b, first part: GDD §42's checks without the player (`tools\accept.cmd`)
- **Built**:
  1. **The acceptance run** (`tests/acceptance.gd`, `tools\accept.cmd`): each seed runs a year (16 days) in the starting village, saved and loaded back every day at noon (through `SaveManager`, to a file) and run on from the loaded world, beside a twin from the same seed that's never saved. Read off the run: determinism (the twins' daily hashes), saving (each round trip hashes the same), the ledger (the run, its twin and every scene), the harvest, retail vs bulk (every lot bought on a board against the counters in that settlement) and the cart (every run's departure, its riders and freight). Scenes, each in a copy of the run: a hamlet farmer rides the cart to town (the 3rd day); the hunter fells one of the lord's trees with a neighbour watching, the woodward fells it licensed, the hunter gathers deadwood (the 3rd day); the hunter, starving, steals food from a hamlet home at night with its head awake across the room, the hearth out and then lit (spring's last night); how far off a torch's bearer is seen, by day and by night; the hamlet farm leaves a strip of 20 wheat tiles standing from autumn's first day. Each scene's cause is scripted; the witnesses, reports, opinions and the frost are the sim's. Prints each check per seed, the seeds passing each and a verdict (exit code 1 on any failure).
  2. **The carter's driver** (a fix it found): the drive went to whichever adult of the carter's household asked first, often the one at home in town while the other waited by the cart in the hamlet, who then walked 1.5 hours to it. Now the household's adult nearest the cart drives (`MarketJobs.Carter.nearest_driver`), or any of them once the run is half an hour late. Test: `test_the_one_by_the_cart_drives_it`.
- **Found** (16 seeds, a year each; about 2 minutes a seed):
  - **On all 16 seeds**: determinism, saving (16 round trips a seed, plus the scenes' copies), the ledger, light (all three), rights (both), seasons (both), retail vs bulk and freight.
  - **Light**: in the dark (light 0.05–0.12, the head 2.8 tiles off, seeing 2 tiles) the theft is never seen or reported; by the lit hearth (light 0.80–0.88, seeing 9–14 tiles) the head sees it and it reaches the reeve (or the lord) 8–45 hours later: the thief's name with the Barony −10 and his victims' opinion of him 36–41 lower than after the dark theft. A torch doubles how far off its bearer is seen by day (10–16 tiles, 20–32 with it); by night it does far more (2–3 tiles, 20–32 with it), because it lights its bearer too.
  - **Rights**: the hunter's felling is timber theft, seen by the neighbour and reported 6–33 hours later; the logs stay the lord's and the hunter's name falls 10. The woodward's felling, licensed, is no crime and the logs are his. Gathering deadwood is no crime.
  - **Seasons**: all the wheat sown in spring (about 900 tiles) is reaped by autumn's first day; the strip left standing stands until winter and the first night's frost kills all 20 tiles.
  - **Retail vs bulk**: 1,767 lots bought on the boards, 819 compared with a counter: 755 cheaper, 64 the same in whole farthings (small lots, a loaf or a bundle), none dearer. Grain, firewood and planks aren't sold at a counter (948 lots not compared, with those whose counter had sold out).
  - **The cart's schedule**: fails. Before the fix 92 of 1,024 runs left more than half an hour late (none missed; seeds passing 0); after it 43 (4%, up to 3 hours late; 0–6 a seed; it passes on seed 5 alone). Why the 43: the cart in late from the run before 10; the driver walked home to town to eat, leaving the cart in the hamlet, 9 (GDD §24.1 says he stays with it); both adults away on foot in the hamlet at 07:00 (a trip for fuel, or bread) 7; the driver slow to the cart where it stands 5; both gathering deadwood 4; walking over from the other stop 4; other 4.
  - **Passengers**: on 15 seeds the farmer pays 1f, rides and gets down in town 1.6–1.8 hours later. On seed 11 the run was more than an hour late and the rider got off as the GDD says, without the fare back. Few NPCs ride on their own: 26 rides in 1,024 runs, none on 5 seeds (the hamlet baker's stall run is the only ride a job makes, and the baker mostly walks).
  - **Not checked here**: fast-forwarding while riding, the lack of a load option and death's takeover wait for the player (1b). The stability, planner and trade checks are the survey's (below).
- **The questions**: D68 (the cart's schedule), D69 (how retail vs bulk is judged), D70 (the survey's checks that fall short).
- **The survey with the fix** (60 days, seeds 1–16; before it in brackets): **576 of 576 alive**; thefts 33 (8; 9 on seed 16, 7 on 15, 6 on 1), 27 reported; alms 237 (231); loans 586 (545); winter fuel in for 70% of household-winters (77%; the first winter 174 households ready of 224, against 185), 312 winter days rationing fuel (220). A near-identical build (anyone drives after 0.75 hours) gives 71% and 33 thefts, so it's the rule, not chance. The firewood the town buys at the hamlet is the same (14,932 bundles against 14,992), though each seed's year differs (seed 9: 876 against 1,381; seed 10: 1,272 against 717), and most of the short are 1–5 bundles short; no single cause found (in D68). GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; hamlet grain to town 16 (15); grain within 1.3x 12 (12); coin within 30% 9 (8; the hamlet's coin rises 20–73% on 11 seeds, the town's falls more than 30% on 4); never at the cap 5 (6): town firewood at its cap on 11 seeds, 173 days (9, 130), town bread on 1, 4 days (3, 13). On seeds 5 and 12 the woodward runs out of firewood by the 4th winter and nobody has their fuel in (on seed 3 before).
- **The burned-barn test with the fix** (autumn burn, seeds 1–16): **PASS**. The hamlet buys in town 16, rationing 16, the hamlet's price 16, the town's price 14 (not seeds 5, 12), the buyers' coin 15 (not 15); all five on 13 seeds. Shown: a 1.5x spike 11 (7), thefts 8, seed corn eaten on 1.
- **Tests and runs**: 395 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### The review of PR 10: two fixes
- **Found by a code review of the branch** (14f to 15a), and fixed:
  1. **Carriers given nothing to carry**: the woodward's carriers (D62) counted the cart's load twice once he'd stacked it by the stop (it was under way on the woodpile and still the dawn plan's load to stack), so by mid-morning a hired carrier had nothing to take. `Woodpiles.to_carry` now takes the load still to be stacked as it stands (`to_ship`). A carrier's load that lands before the cart's load is stacked counts toward that load (the cart tops the town's stock up to a cartload); in a day the woodward stacks first. Seed 1, 30 days: carriers took 166 bundles in 23 loads over 7 hired days (52 in 8 over 5 before). Test: `test_the_carriers_load_once_the_cart_load_is_stacked`.
  2. **More inn meals than the budget**: every hungry member of a household went for a market-day meal at the inn while its comforts allowed one, so on the wants trip (D60) a whole hamlet household walked to town for one meal's budget. `NeedsJobs.Eat.inn_meals_left` counts a member on their way to one (a meal queued, not yet served) against the budget. Test: `test_one_inn_meal_allowed_one_goes`.
  3. `--burn-day` is a day index from 0 (the default, 9, is the 10th day); the README said "day 10".
- **Not changed**: the coin kept back for winter fuel counts a firewood bid still open (or firewood bought that dawn) twice before the wants (the review's #3); a design call, left for later.
- **Found** (60 days, seeds 1–16, against 13b's end): **576 of 576 alive**; thefts 8 (35), alms 231 (268), loans 545 (457); winter fuel in for 77% of household-winters (79%), 220 winter days rationing fuel (180); 80% of neighbouring heads at +20; every farm keeps its seed. Carrier days 168 (264), wages 1,970f (2,033f). GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; hamlet grain to town 15 (14); grain within 1.3x 12 (14; not seeds 1, 6, 11, 15); coin within 30% 8 (10); never at the cap 6 (7): town firewood at its cap on 9 seeds, 130 days (8, 102; better on seeds 3, 5 and 16, worse on 12, and new on 1 and 4), town bread on 3 seeds, 13 days.
- **The burned-barn test** (autumn burn, seeds 1–16): **PASS**. The hamlet buys in town 16, rationing 16, the hamlet's price 16, the town's price 15 (not seed 5), the buyers' coin 16; all five on 15 seeds. Shown: a 1.5x spike 7, thefts 7 (0 / 41), seed corn eaten on 1 (seed 8, 10 kg), alms 2 / 7, household-days rationing food 156 / 443. On seed 1 one of the hamlet baker's household starves on day 24 in the world with the fire (nobody did in 15a).
- **Tests and runs**: 394 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 15a ends: how the burned-barn test is judged (D67)
- **Built** (D67 a): `tests/barn_test.gd` prints a verdict. The judged checks: the hamlet buys food in town, rationing rises, the hamlet's price rises, the town's price rises (grain or bread, above the world without the fire) and the buyers' coin drains, each on three quarters of the seeds run or more (12 of 16). A 1.5x spike, thefts and seed corn eaten are shown, not judged. Exit code 1 if the verdict fails (or a ledger finds unexplained changes).
- **Found** (the autumn burn, seeds 1–16; the same runs as 15a): **PASS**. The hamlet buys in town 16, rationing 15 (not seed 4), the hamlet's price 16, the town's price 15 (not seed 4), the buyers' coin 13 (not seeds 1, 12, 14); all five on 12 seeds (not 1, 4, 12, 14). Each lane of 4 seeds passes on its own too (3 of 4). Shown: a 1.5x spike 7, thefts 5, seed eaten 0.
- **Step 15a is done.**

### 15a: the burned-barn test (GDD §42's success test)
- **Built**:
  1. **The test** (`tests/barn_test.gd`, `tools\barn.cmd`): each seed runs twice in step, alike but that at noon on `--burn-day` (a day index from 0; the default, 9, is the 10th day, the 2nd of the first autumn, the harvest in) the hamlet's barn burns down in one of them: every tile of it burns out, and everything in it with them (`FireSystem.burn_out`). Nothing else is scripted. To `--days` (default 24, through the next harvest) it compares the highest hamlet and town grain and bread prices; the hamlet's food bought in town, and the coin of the households that bought it; household-days rationing food; seed corn eaten; thefts and alms; the hamlet farm's field sown the next spring. Each seed is marked on the GDD's checks: local prices spike (1.5x), the hamlet buys in town, its buyers' coin drains, rationing, seed eaten, thefts, the town's price rises.
  2. Dev counts for it (not state): seed corn fetched to eat (`seed_corn` on the barn job's take, `stats["seed_eaten_g"]`) and goods bought in the other settlement by household (`stats["bought_away"]`).
- **Found** (16 seeds; without the fire / with it):
  - **The chain runs on its own**: the barn held 115–354 kg of grain. The hamlet buys food in town on all 16 seeds (140–288 meals, against 0–40); household-days rationing food 172 / 475 (more on 15 seeds); the town's price rises on 15 (town grain up to 4.80f on seed 1, against 1.27f); the hamlet's grain price is higher on all 16 (a median of 1.45x, 1.09–2.79x); the households that bought in town end with less coin on 13 (-718f / -1,306f in all); thefts 3 / 26 (more on 5 seeds); alms 2 / 8. Nobody died.
  - **What doesn't show**: a spike of 1.5x or more in the hamlet on only 7 seeds (the hamlet's buyers turn to the town at once, and the town's price rises instead); and no seed corn is eaten on any seed, because the hamlet farm's seed was in the barn and burned with it, and no other farm starves.
  - **The longer consequence**: the hamlet farm sows 0–300 of its 300 tiles the next spring (about 125 on most seeds; all 300 on 2), so the next year's harvest is smaller.
  - **A winter burn** (day 14, the 2nd day of the first winter, stores lowest): a 1.5x spike on 13 seeds (a median of 2.22x), the buyers' coin drains on 14, rationing 193 / 644, thefts 3 / 52 (on 9 seeds), alms 7 / 23; 6 people die (seeds 1, 2 and 15); the hamlet farm sows nothing.
- **The question**: D67 (how the test is judged; answered a, see above).
- **Tests and runs**: 392 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 13b ends: the woodward works on feast days (D66); step 13 ends
- **Built** (D66 a): the woodward works on feast days (`Feasts.STILL_WORKS`): fuel is a need, like the cart. Test: `test_feasts.gd`.
- **Found** (60 days, seeds 1–16; exactly the trial's numbers): **576 of 576 alive**; winter fuel in for 79% of household-winters (75% before the feasts; 63% with the woodward resting too); 180 winter days rationing fuel (253 before the feasts), the fewest of any build so far; alms 268 (269); thefts 35 (16; on a few seeds' food shortages, 11 on seed 1); loans 457 (596). About 30 bowls a feast (3,641 in all); 870 kg of grain bought for the feasts. About 1,750 evenings together a seed; 80% of neighbouring heads at +20. GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; grain within 1.3x 14; coin within 30% 10; never at the cap 7 (town firewood on 8 seeds, 102 days).
- **Step 13 ends here** (D64 a: 13a evenings, 13b feast days).
- **Tests and runs**: 392 tests pass; twins clean over 16 days (both feasts), with `--reload` and with `--churn --reload`.

### 13b: feast days (D64)
- **Built** (D64 a, step 13b; `sim/feasts.gd`, `Feasts`):
  1. **Two feast days a year**: Midsummer (the 3rd day of summer) and Harvest home (the 3rd day of autumn, when the harvest is normally in).
  2. **No trade work**: the trade jobs, hired work and stalls wait (`Feasts.rests`, in `AISystem.choose`), and the labour board doesn't open (`Labour.clear`); chores, meals, the boards' dealing, shopping, trips and the cart go on.
  3. **The lord feeds the village**: on the eve the steward bids on Hale Market's board for grain for a meal for everyone (as pottage, 2 meals a kilo, in whole lots) with the lord's coin beyond his coffer target, before that day's comforts (`Feasts.plan_eve`, in `HouseholdPlanner.plan_all`); on the morning the manor's people fetch water and cook pottage at both its hearths until 11:00 (`HouseholdJobs.Cook` and `Water` on a feast morning, counting only the feast's pottage); from 11:00 to 15:00 anyone below 75 Hunger comes to the manor for a bowl (`NeedsJobs.Eat._feast`, the `feast` action, `Feasts.serve`), the hamlet's people setting out by 13:00.
  4. The survey counts the bowls served and the grain bought for the feasts. Tests: `test_feasts.gd` (5).
- **Found** (60 days, seeds 1–16, against 13a):
  - **The feasts happen**: about 30 bowls a feast (3,564 in all), so most of the village comes, the hamlet's people too.
  - **The lord pays little of it**: his coin sits a few farthings above his coffer target (1,205–1,231f; the comforts spend half the excess each market day), so the eve buys 0–20 kg a feast (800 kg in all, against about 18 kg a feast wanted); most bowls are cooked from the manor's own grain, which it buys back with the lord's keep.
  - **A day off costs the region its winter fuel**: two days in a 16-day year are an eighth of the work, and both fall in summer and autumn, when the winter's firewood is laid in. Winter fuel in for 63% of household-winters (75%), 500 winter days rationing fuel (253), town firewood at its cap on 13 seeds, 269 days (9, 129); thefts 33 (16), alms 341 (269), coin within 30% on 6 seeds (9). 576 alive.
- **Trials** (in copies; D66):

| 60 days, 16 seeds | alive | winter fuel | rationing days | alms | thefts | coin within 30% | firewood at cap |
|---|---|---|---|---|---|---|---|
| before feasts (13a) | 576 | 75% | 253 | 269 | 16 | 9 | 9 seeds, 129 days |
| **built**: two feasts, no trade work | 576 | 63% | 500 | 341 | 33 | 6 | 13 seeds, 269 days |
| the woodward works on feast days | 576 | 79% | 180 | 268 | 35 | 10 | 8 seeds, 102 days |
| Harvest home only | 574 | 72% | 307 | 284 | 17 | 7 | 10 seeds, 161 days |

  - With the woodward working, the thefts are on a few seeds' food shortages (11 on seed 1, 8 on seed 3), where town bread reached 2.75f; single seeds swing that much between near-identical builds.
- **Tests and runs**: 392 tests pass; twins clean over 16 days (both feasts), with `--reload` and with `--churn --reload`.

### 13a ends: no torch for the evening's walk (D65)
- **Built** (D65 a): the evening's walk to the gathering place and home goes without a torch (`AISystem.with_torch` skips a job with a `gather` action); any other walk out in the dark still takes one. Test: `test_light.gd`.
- **Found** (60 days, seeds 1–16; exactly the trial's numbers): **576 of 576 alive**; winter fuel in for 75% of household-winters (75% before evenings; 67% with the torches); 253 winter days rationing fuel (211; 393); alms 269 (322); thefts 16 (19); loans 596 at +20; about 1,760 evenings together a seed, and 80% of neighbouring household heads at +20 or more of each other by the end. GDD §42 (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; grain within 1.3x 14; coin within 30% 9; never at the cap 7 (town firewood on 9 seeds, 129 days).
- **Tests and runs**: 387 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 13a: evenings together (D64)
- **Built** (D64 a, step 13a):
  1. **Evenings** (`HouseholdJobs.Evening`, the `gather` action in `JobSystem._gather`): after supper and the day's work, an adult with nothing else to do sets out between 18:30 (or the end of their work day) and 19:30 for the settlement's gathering place (the hamlet's cross, Hale Market's square), stays until 20:15 with whoever comes, and walks home to bed. Not while the household eats once a day.
  2. **Opinions** (`OpinionSystem.evening_together`): at the end of the evening each one's opinion of each other one there (still gathering, or just setting off home from the same evening, so the order people are seen in doesn't matter) rises by 2, while it's less than 15 above where it started; with the drift of 1 a day back, that's +1 a day for someone out every evening. Starting values to tune.
  3. **Credit asks +20 again** (§C3; `Credit.MIN_OPINION`; D31's +10 is gone).
  4. The survey counts the evenings spent together and the household heads at the credit's +20 or more of a neighbouring head. Tests: `test_evenings.gd` (4).
- **Found** (60 days, seeds 1–16; against the build before, D63):
  - **Friendships form**: about 1,750 evenings together a seed (most adults most evenings); by the end 76% of neighbouring heads think +20 or more of each other. Loans 646 (580 at +10 before); with credit kept at +10, 703.
  - **But the evenings burn the winter's fuel, through torches**: everyone setting out after dark lights one at the hearth (D6), and a bundle of firewood makes two. On seed 1's first 16 days torches took 267 bundles against 174, about 6 more a day, where the region's winter margin is a few dozen bundles. Over 16 seeds: winter fuel in for 67% of household-winters (75%), 393 winter days rationing fuel (211), town firewood at its cap on 10 seeds, 217 days (7, 113); 574 alive (the shop's household on seed 10); thefts 27 (19), alms 300 (322); coin within 30% on 7 seeds (10).
- **Trials** (in copies, credit at +20; D65):

| 60 days, 16 seeds | alive | winter fuel | alms | thefts | loans | heads at +20 | firewood at cap | rationing days |
|---|---|---|---|---|---|---|---|---|
| before evenings (D63) | 576 | 75% | 322 | 19 | 580 (at +10) | - | 7 seeds, 113 days | 211 |
| **built**: evenings, torches as for any walk | 574 | 67% | 300 | 27 | 646 | 76% | 10 seeds, 217 days | 393 |
| no torch for the evening's walk | 576 | 75% | 269 | 16 | 596 | 80% | 9 seeds, 129 days | 253 |
| evenings only while it's light | 573 | 72% | 521 | 38 | 27 | 0% | 8 seeds, 137 days | 301 |

  - Evenings only while it's light leave too few evenings in autumn and winter for anyone to reach +20, so lending all but stops at the new bar.
- **GDD §42 with the build** (seeds passing of 16): both settlements, deer, forest and tools to the hamlet 16; grain within 1.3x 14; coin within 30% 7; never at the cap 6.
- **Tests and runs**: 386 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### Step 13 begins: the daily round measured (D41, D64)
- **Measured** (a scratch sampler, not kept: every half hour over days 16–47 on seeds 1 and 5, each living person counted as asleep, idle or by their job's kind):
  - **Adults**: in the work day (06:00–17:00) about 65% "rest" (the filler: waiting where they are), 6% farming, 3–4% the woodward's work, 3–4% deadwood, 3% eating, 2% each baking and the shop; idle by trade 1–4%. In the evening (17:00–21:00) 76–81% waiting at home, 5–11% eating (more on market days, the inn), 3–4% cooking.
  - **Children** (2 of 36) wait 96% of their waking time; the **old** (1) keep the shop and do chores.
  - Every day is the same but for market days; nothing in the round brings neighbours together, and opinions move only with trade and help.
- **The question**: D64 (evenings, feast days, children's chores, or on to step 15). Nothing was built.

### 14g ends: the wants trip after work, winter fuel before wants (D63); the balance pass ends
- **Built** (D63 a):
  1. **The wants trip after the day's work** (`NeedsJobs.Eat._wants_trip`): setting out between the end of the work day and 18:30, home by about 21:00. Test: `test_cart.gd` (not in the work day; after it; not after 18:30).
  2. **Winter fuel before wants** (`HouseholdPlanner.winter_fuel_f`, in `plan_comforts`): in summer and autumn the coin for the firewood still to buy toward winter (all of winter's burn and 4 days' more, less what the household has, at its board's price) is kept back before any wants, as a needed tool's is (D55). Not the woodward's. Test: `test_wants.gd`.
- **Found** (60 days, seeds 1–16, pots needed, wants, theft on, the labour board, trips for winter fuel, the wants trip, carriers; exactly the trial's numbers):
  - **Nobody died**: 576 of 576 alive. Thefts 19, alms 322, loans overdue 1,287f.
  - **Winter fuel in for 75% of household-winters** (the trip by day: 66%; trips for winter fuel alone: 78%); 211 of 2,688 winter household-days rationing fuel, the fewest of any build in 14f–14g. Short most often: the town farms (Akerman 30 of 64, Bond 28), the smith (25), the town baker (23).
  - **GDD §42** (seeds passing of 16): both settlements lived in 16; the deer above 4 16 (at least 12); the forest 16 (at least 98%); tools to the hamlet 16; the hamlet's grain to the town 14; coin within 30% 10 (the town's from 26% down to 1% up, the hamlet's from 17% down to 49% up); never at the cap 9 (town firewood on 7 seeds, 113 days); grain within 1.3x 11 (seed 15's bad year on 27 days, let bite by D59; seed 6 on 18).
  - **The carriers** carry 338 days' loads a survey; the carter ends among the five richest on 6 seeds (72–261f), the inn on all 16 (205–729f), the woodward on 16, the hunter on 13.
- **The balance pass ends here** (D58 a). Against its target (D42: GDD §42 on all 16 seeds with theft, wants and pots on, and nobody starving in an ordinary run): nobody starves on any seed; every farm keeps its seed; §42's winter fuel (75%), coin (10 of 16), price cap (9 of 16) and grain (11 of 16, seed 15's bad year let bite) checks are short of all 16. Left as known: the town's poorest (the town farms, the smith, the shop) short of coin and winter fuel; town firewood at its cap on some seeds; grain at its floor in glut; the leather and linen chains' tuning; seed 5's woodward, who can lose his firewood altogether.
- **Tests and runs**: 382 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 14g, second part: the wants trip (D60), carriers (D62), salt and bad years (D59, D61)
- **Built**:
  1. **The wants trip** (D60 b; `NeedsJobs.Eat._wants_trip`, `Shops.open_inn_elsewhere`): on a market day a household's meals at the inn (its wants) are eaten at the other settlement's inn when its own has none: someone below 75 Hunger, setting out by 13:00, takes the coin from home, walks to Hale Market's inn, eats and walks home. Not while the household rations its food (my addition: a household short of food doesn't walk to town for a treat). Test: `test_cart.gd`.
  2. **Carriers** (D62 a; `Woodpiles.to_carry`, `Labour._carry_request`, `MarketJobs.Carry`; the `drop` action notes the hire): when the town's firewood price, as the woodward knows it, is more than twice the hamlet's (and the hamlet's no dearer than base), he takes on a hand who carries loads (as much as one can carry) from his stock at home to his town woodpile, back and forth until 17:00. **Changed from the option's wording** ("from his hamlet woodpile"): carriers that took from that woodpile took the cart's load, and the carter went broke (among the poorest households on most seeds, his household starving on seeds 6 and 12) while the hamlet's winter fuel went to town (seed 1: 7 of 14 households in, against 13). So they carry only what the cart can't: 2 days of the town's bids beyond what's on either woodpile or the cart and the load being stacked for it, out of what he has beyond his own use, that load and a day of the hamlet's bids. Test: `test_woodpile.gd`.
  3. **Salt left out of §42's trade check** (D61 a): the survey's check is now "tools to the hamlet". **Bad years let bite** (D59 b): the grain margin stays at 1.15 kg a sheaf; noted in GDD §42.
  4. `test_ai.gd`'s first day allows one more kind of failed job: the hunter's one-person shop is shut while he's at the inn in town.
- **Found** (60 days, seeds 1–16; against the build with D57):
  - **The wants trip costs the hamlet its working time and its winter fuel.** A trip takes 3.2–3.6 hours there and back (1.7 hours each way; the hunter 2.2), every market day, for each hamlet adult with a meal in its budget. With it and the carriers: winter fuel in for 66% of household-winters (78%), alms 401 (246), thefts 49 (19), loans overdue 1,583f (1,176f), winter days rationing fuel 398 (259); the woodward took on 120 felling hands (114) and 249 carriers' days, and town firewood still sat at its cap on 11 seeds, 233 days (157). 575 alive (the smith on seed 5).
  - **It does move the coin**: each settlement's coin within 30% on 11 seeds of 16 (6). The town's households end 34% down to 7% up, the hamlet's 21% down to 71% up.
  - **The hamlet's unspent wants were its winter fuel**: before the trip, the hamlet's meals at the inn were never eaten and that coin later paid for firewood. With the trip after the day's work (17:00 to 18:30, home by about 21:00) the time cost goes, but winter fuel still fell (71% against 79% on 8 seeds, with or without carriers); keeping back the coin for winter fuel still to buy before any wants recovered most of it.
  - **The carriers alone** (corrected): 573 alive, winter fuel 77%, town firewood at its cap on 9 seeds, 125 days; thefts 11; but the coin drifts further to the hamlet (within 30% on 5 seeds).
- **Trials** (in copies; the choice is D63):

| 60 days, 16 seeds | alive | winter fuel | coin within 30% | firewood at cap | alms | thefts | rationing days |
|---|---|---|---|---|---|---|---|
| D57 (before) | 576 | 78% | 6 | 10 seeds, 157 days | 246 | 19 | 259 |
| carriers only | 573 | 77% | 5 | 9 seeds, 125 days | 322 | 11 | 240 |
| **built**: the wants trip and carriers | 575 | 66% | 11 | 11 seeds, 233 days | 401 | 49 | 398 |
| built, and winter fuel kept before wants | 574 | 71% | 11 | 10 seeds, 173 days | 408 | 42 | 313 |
| the trip after work, carriers, winter fuel kept | 576 | 75% | 10 | 7 seeds, 113 days | 322 | 19 | 211 |

- **GDD §42 with the build** (seeds passing of 16): both settlements 16, deer 16, forest 16, tools to the hamlet 16, grain within 1.3x 12 (seed 15 on 27 days, the bad year D59 lets bite), coin within 30% 11, never at the cap 4.
- **Tests and runs**: 381 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 14g, first part: trips for winter fuel (D57) and GDD §42 measured (D58)
- **Built**:
  1. **Trips for winter fuel** (D57 a; `HouseholdPlanner.plan_trip`'s `for_winter`): in summer and autumn, firewood toward winter that a household's own board didn't fill is sought at the other board at any urgency, when it's cheaper there with the walk (x1.1); a hand on the labour board can go for it. Test: `test_market.gd` (no trip in spring for fuel that isn't urgent; a trip to the hamlet on summer's last day; none to a board seen without firewood).
  2. **The survey makes GDD §42's stability and trade checks** on each seed and counts the seeds passing each: both settlements still lived in; each settlement's households' coin within ±30% of its start; the two boards' grain prices within 1.3x of each other (passing with up to 3 days of 60 beyond); no staple at its 4x price cap (my reading of "prices stay in bounds"); the deer above 4; at least half the trees standing all along; the hamlet's grain bought by the town; tools and salt bought in town by the hamlet. Goods bought across the settlements are counted as they're bought (`Market.note_between`, a dev count in `world.stats["between"]`, not part of the state).
- **Found** (60 days, seeds 1–16, pots needed, wants, theft on, the labour board):
  - **D57 as tried in 14f**: 576 of 576 alive (573 without it), winter fuel in for 78% of household-winters (74%), alms 246 (294), thefts 19 (18). The survey with it gives exactly trial E's numbers.
  - **GDD §42, seeds passing of 16** (with D57 / without it): both settlements lived in 16 / 16; the deer above 4 16 / 16 (at least 10); the forest 16 / 16 (at least 98% standing: the woodward fells about as fast as it regrows); the hamlet's grain to the town 15 / 15; tools to the hamlet 16 / 16; **grain within 1.3x 13 / 14** (seed 15 beyond on 10 days, seeds 6 and 10 on 4); **coin within 30% 6 / 7**; **never at the cap 6 / 5** (town firewood at 1.00f on 10 seeds, 157 / 138 days in all, up to 24 on a seed; town bread 2–4 days on one); **salt to the hamlet 0 / 0**.
  - **The town's grain before the harvest is a regional shortfall, not grain in the wrong place.** Seed 15's grain day by day: before each harvest both settlements run nearly dry (day 38: the hamlet's households 21 kg, the town's 27 kg, the lord's 44 kg, with 70–150 kg of town bids unfilled). Year 2's harvest was about 12% smaller (686 kg in the region after it, against 777 and 761 after years 1 and 3), and that was enough: the margin carried from one harvest to the next is about 15% (D43's 1.15 kg a sheaf), where D1 wanted a normal year to cover a 30% dry spell. In winter 100–220 kg of town grain sits unsold at the floor, but it's eaten by summer.
  - **Coin drifts from the town to the hamlet** (it did before D57 too): the town's households end 5–42% down, the hamlet's up to 91% up (they start with 1,110f and 480f). The hamlet sells the town firewood (560–1,200 bundles a run with D57), bread, grain, venison and leather, and buys tools, pots and clothes. The gain sits with the hunter (among the five richest on 15 seeds, median 348f) and the woodward (12 seeds, 246f), who have little to spend it on in the hamlet; the town's coin pools at the inn (median 453f).
  - **Nothing in the hamlet uses salt**: only salted venison takes it, and the hunter smokes his. The general shop's 80 kg of imported salt has no resupply until Phase 4.
  - **Seed 5's woodward is fragile**: with D57, only 2 of 14 households had their fuel in year 3; in trial G1, firewood stopped altogether by year 4 (no household had its fuel, the woodward included, and no axe was sold all run) and one of the smith's household starved.
- **Trials** (in copies of the game, on top of D57; not built):
  - **G1, a bigger grain margin** (1.3 kg a sheaf, from 1.15): grain within 1.3x on 16 of 16 seeds (on seed 15 the town's grain peaks at 1.20f, against 2.10f); thefts 12 (19), alms 269 (246); 575 alive (seed 5's firewood collapse); winter fuel 73% (78%) and town firewood at its cap on 11 seeds (180 days). D59.
  - **G2, the lord's granary** (the reeve and steward keep up to 150 kg of the lord's grain, buy below 0.65x base, sell above 1.5x): worse: grain within 1.3x on 7 of 16 (the lord buying at one board's floor opens a gap with the other), 573 alive (on seed 15 the hamlet baker's household and the smith).
- **Survey** (60 days, seeds 1–16; alive, winter fuel in, and grain within 1.3x on how many days beyond):

| | alive | winter fuel in | grain beyond 1.3x (days, seeds 1–16) | coin within 30% | thefts | alms |
|---|---|---|---|---|---|---|
| without D57 | 573 | 74% | 9/0/0/0/0/0/0/0/0/0/0/0/0/0/21/1 | 7 of 16 | 18 | 294 |
| with D57 (built) | 576 | 78% | 1/0/0/0/0/4/0/1/0/4/0/0/0/0/10/0 | 6 of 16 | 19 | 246 |
| G1: 1.3 kg a sheaf | 575 | 73% | all 0 | 6 of 16 | 12 | 269 |
| G2: the lord's granary | 573 | 76% | 20/1/20/1/0/15/0/12/4/0/5/1/13/0/35/17 | 6 of 16 | 17 | 278 |

- **Tests and runs**: 379 tests pass (the D57 test added); twins clean over 16 days, with `--reload` and with `--churn --reload`.

### 14f: the labour board judged, winter fuel rechecked (D34, D48)
- **Built**:
  1. **Haulers are paid.** A hired hauler's trip never counted as the day's work (only a `work` action noted it), so since 11b every haul went unpaid: 90 a survey. The `trade` action now notes the hire (`JobSystem._trade`), and the hauler is paid at the employer's after 17:00 like any hand. Test: `test_labour.gd`'s trip test now checks the pay.
  2. **The survey shows more** (`tests/survey.gd`): the hires by household (who took on hands for which tasks and paid what, whose people worked for others and earned what), each task's range of wages and the hired days never started; the share of household-winters with their fuel in over all the seeds and who was short how often; the winter days households spent rationing fuel (under 2 days of it left: the hearth let go out between meals); the living households with the least coin. "Most coin" now lists living households only.
- **Found: the labour board** (with hauls paid, 16 seeds, 60 days):
  - **It neither saves nor costs lives**: 573 of 576 alive with it and 573 without (the last survey said 574 without, a miscount: seed 6 at 34 and 10 at 35). With it, the smith's household on seed 15 (days 56–58, the town's grain shortage before the harvest, grain at 3.54f; before the fix, one of the shop's there); without it, the shop's on seed 6 and the smith on seed 10, broke. Thefts 18 against 20, alms 294 against 323, loans overdue 1,482f against 1,378f.
  - **What it does**: 324 hired days a survey, 1,386f in wages. The hamlet farm takes on 98 harvest hands (1,056f), the woodward 116 felling hands (1f a day), and households send a hand on 99 trips (1–7f). 36 hired days are never started (nothing for the hand to do), unpaid.
  - **Who it feeds**: the hamlet baker's household does 146 of the 324 days and earns 781f, more than half of all wages: its living, since its trade loses about 41f a year on paper. Then the hunter (32 days, 219f) and the woodward's spouse (15 farm days, 147f). The town's poor, who die when anyone does, earn little (the town baker 74f, the shop 53f, the town farms 89f): the town has few employers.
  - **A farm day's wage swings from 1f to 32f** (median 9–17f): when two hands are wanted and one offers, the wage is the farm's whole bid, reckoned as all the grain a hand brings in rather than what a day sooner is worth.
  - D34's worry is gone: in 11a the board cost lives (449 of 576 alive with it, 507 without). D56.
- **Found: winter fuel** (D48's recheck):
  - **In for 74% of household-winters** with the board, 75% without (before the fix 72%). By household: the town farms Bond 36 of 64, Akerman 35, Wheeler 26, the smith 25, the reeve 18, the hunter 17; 49 of the 225 short winters had less than half their fuel.
  - **The region makes enough**: on seed 9 the households other than the woodward's held 285, 401 and 424 bundles at the start of winters 1–3 against 280 needed, the woodward 136–319 more; the short came to 35, 7 and 10 bundles in all.
  - **Who's short, and why**: the hamlet's households in year 1 (the woodward's stock still building while he ships to town); after that mostly the town's poorest, while town firewood reaches its cap (1.00f, 4x base) on 8 seeds of 16 and the hamlet's sits at 0.11f. The cart carries at most 60 bundles a trip (its 300 kg, with the carter's own goods), and winter's bids (1.0x the reference price, never urgent) sit just under the woodward's asks (1.05x); a town household never walks to the hamlet for it, since trips are only for urgent needs.
  - **A short stock seldom runs cold**: 258 of 2,688 winter household-days were spent rationing fuel with the board (210 without).
- **Trials** (in copies of the game; not built; all with the board on, 60 days):
  - **A**: winter's bids rising to 1.5x the reference by the last day of autumn: 78% against 79% on 5 seeds; alms 70 → 105, thefts 0 → 7. The dearer fuel goes to whoever has coin.
  - **B**: A, with the woodward keeping a day of the hamlet's bids before shipping: 74% on 5 seeds (year 1 better, the town worse).
  - **C**: A, with a household gathering deadwood for what it can't pay for: 74% against 72% on 16 seeds; thefts 15 → 32; the shop's household died on seed 6.
  - **D**: shipping 4 days of the town's bids, up to 120 bundles: 71% against 75% on 8 seeds (the cart is full at 60).
  - **E**: trips for winter fuel: in summer and autumn a household whose firewood bid goes unfilled buys it on the other board when it's cheaper there with the walk (x1.1), going itself or hiring a hauler (`plan_trip` with `for_winter`). 576 of 576 alive; winter fuel 78% (74% without it); alms 246, loans overdue 1,176f; hauls 352 a survey, and the town's poor earn 723f as haulers (the town farms 385f, the town baker 162f, the shop 102f, the smith 74f). Hamlet firewood is dearer (up to 0.68f on seed 5), and on seed 5 year 3 only 2 of 14 households had their fuel in; the winter days rationing fuel don't change (259). D57.
  - **F**: E, with the woodward also taking on a felling hand while he works long days (D47): 77%, no better than E.
- **Survey** (60 days, seeds 1–16, pots needed, wants, theft on; alive and winter fuel in with the labour board, without it, and with trial E):

| seed | with | without | trial E | fuel in (with / without / E) | seed | with | without | trial E | fuel in (with / without / E) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 36 | 36 | 36 | 47 / 50 / 52 of 56 | 9 | 36 | 36 | 36 | 44 / 42 / 44 of 56 |
| 2 | 36 | 36 | 36 | 37 / 38 / 42 | 10 | 36 | 35 | 36 | 39 / 43 / 46 |
| 3 | 36 | 36 | 36 | 32 / 25 / 39 | 11 | 36 | 36 | 36 | 37 / 51 / 44 |
| 4 | 36 | 36 | 36 | 50 / 51 / 54 | 12 | 36 | 36 | 36 | 35 / 26 / 43 |
| 5 | 36 | 36 | 36 | 38 / 32 / 36 | 13 | 36 | 36 | 36 | 53 / 48 / 52 |
| 6 | 36 | 34 | 36 | 34 / 32 / 27 | 14 | 36 | 36 | 36 | 45 / 47 / 53 |
| 7 | 36 | 36 | 36 | 53 / 51 / 47 | 15 | 33 | 36 | 36 | 45 / 46 / 44 |
| 8 | 36 | 36 | 36 | 40 / 42 / 41 | 16 | 36 | 36 | 36 | 34 / 43 / 39 |
| 1–8 | 288 | 286 | 288 | | 9–16 | 285 | 287 | 288 | |

- **Tests and runs**: 378 tests pass; twins clean over 16 days, with `--reload` and with `--churn --reload`.

### The review of #9: D55 and six fixes
- **Built** (from a code review of the PR):
  1. **D55 a: a badly worn tool waits for a smith with room** (`HouseholdPlanner.plan_shopping`, `Services.repair_room`, `repairs_planned`): a tool below 20% goes to the smith only while he has charcoal beyond the tools already at his forge and those others plan to bring him that day; until then it stays at home in use. Before, with a smith short of charcoal, it went every time it was at home, came back unmended after 2 days (D53) and went again with a fresh 4f fee: one tool 7 times on seed 3 and 8 times on seed 12 (without the labour board).
  2. **A worn-out spare no longer blocks a mend**, and a mend is chosen over a new tool (`_tools_wanted`, now a kind at a time): an old tool past mending, kept to be worn out, stopped the working one being mended at 40%, or got it replaced for 60f where 4f would do.
  3. **Needs before wants**: what a needed tool will cost (a 4f mend, or a new one past mending) is kept from the wants (`tools_f`), so a household doesn't spend on clothes and the inn the coin its sickle needs.
  4. **No last mend at 40%**: a mend that would leave the tool's maximum below half a new one's isn't a want (`MEND_LEAVES`; it won 5–8 uses for 4f); it waits for the need, at 20%.
  5. **The smith's room counts the queue** (`Services.repair_room`): charcoal less the tools waiting, so several households don't count on the same bundle.
  6. **Tool coin isn't lent or paid in wages** (`Credit.lendable_f`, `Labour._spare_f` keep `tools_f` back).
  7. **A due on its day is counted once**: it's owed (`plan["owed"]`), not also in the savings target.
  - Also: the open bids kept back from the wants are summed order by order, each at its price; the survey counts mends and tools taken back unmended (before, drop-offs); the hover text shows a tool past its 2 days as "to take back unmended"; the budget's tool model follows the last-mend rule (with wants a tool does 1.96 times a new one's work; before this fix 1.76; the comforts 2.18).
  - Tests: `test_services.gd` (D55 and the shared bundle), `test_wants.gd` (findings 2, 3, 4, 6, 7; D55's wait at home).
- **Found**:
  - **Tools taken back unmended**: 2 a survey with the labour board and 2 without (the review found 6–9 on a single seed). 179 and 154 mends.
  - **Seed 15 with the labour board: one death** (Roger Mercer of the shop, day 42). The household held 213–243f, but in the town's grain shortage before the harvest (days 39–41) the town board offered no grain or bread, its bids (bread at up to 5.75f) went unfilled and it planned no trip to the hamlet. The known regional shortage, not the tools; on the build before, the same seed came through it with 9 thefts.
  - Without the labour board, the shop's household on seed 6 (day 51) and one of the smith's on seed 10 (day 57), broke, as before.
  - **Winter fuel** in for 72% of household-winters with the labour board, 75% without. Every farm kept its seed. Thefts: 15 (14 seen, 13 reported) and 20 (15 seen, 14 reported).
- **Survey** (60 days, seeds 1–16, pots needed, wants, theft on; alive with the labour board / without): 575 / 574 (before the fixes: 576 / 574). With the board seed 15 at 35, every other 36; without, seed 6 at 34 and 10 at 35, every other 36.
- **The budget** (today's prices; net coin a year before / after wants): smith -28 / +35, shop -63 / +32, inn -102 / 0, hamlet baker -41 / -41, town baker -9 / -9, hamlet farmer -19 / -9, town farms C -64 / -11, woodward +12 / +1. A year wears out 0.8 sickles.
- **Tests and runs**: 378 tests pass; twins clean over 16 days with `--reload` and with `--churn --reload`.

### 14e3: theft on (D50, D54)
- **Built**: NPC food theft is on by default (`WorldState.npc_theft`, on in a new world and in saves without it; the console's `theft off`, `--no-theft` for the sim and the survey, replacing `--theft`), with the same rule for everyone (D54 a: Hunger 15, desperate at 5; no morality trait or building desperation, which stay deferred). The budget's sampling runs note it. Tests updated (`test_theft.gd`, `test_console.gd`).
- **Found**:
  - **Theft costs nothing, and helps a little**: 576 of 576 alive with the labour board (theft off: 576), 574 without (theft off: 571). Without the board the smith's household on seed 10 now lives (3 thefts on that seed), and the shop's on seed 6 holds out to day 55 instead of 47.
  - **It's rare**: 21 thefts on 7 seeds with the labour board (13 seen, 10 reported), 28 on 9 seeds without (22 seen, 21 reported). It fires only when a household has no food, no alms left and no coin for a meal.
  - **Who steals**: the households whose trades pay least, in a shortage. Seed 15 with the board: in the town's grain shortage before the harvest (days 38–40), the two bakers, the inn and the shop take grain from the farms and the lord's barn, and bread and venison from the carter. Seed 6 without it: the broke shop's household steals five times in days 44–49, seen by three people each time (at Hunger 5 or below a thief steals even when watched), and still starves on day 55. Theft buys time; it doesn't save a trade that doesn't pay.
  - **Reports**: nearly every theft seen is reported (31 of 35), as in 9b. Their only effects are opinion (the robbed won't trade at −40) and the Barony's −10; D27 (what else a report does) is for the balance pass and can be answered now.
  - **Winter fuel** in for 75% of household-winters with the board, 73% without; every farm kept its seed.
- **Survey** (60 days, seeds 1–16, pots needed, wants; alive with the labour board / without): 576 / 574. With the board every seed 36; without, seed 6 at 34, every other 36.
- **Tests and runs**: 372 tests pass; twins clean over 16 days with `--reload` and with `--churn --reload` (no thefts in those), and over 60 days on seed 15 with `--reload` (9 thefts, 4 seen and reported).

### 14e2, D53: a tool left with a smith who can't mend it
- **Built** (D53 a): a wanted mend (at 40%) waits until the smith could do it now, with a bundle of charcoal at his forge or at home (`Services.ready_to_repair`, in `HouseholdPlanner._tools_wanted`); any tool left at the forge 2 days unmended is taken back by its owner (`Services.can_be_done`, `REPAIR_WAIT_DAYS`), as from a smith whose household is gone (D11); the fee stays paid. A need (below 20%) still goes whatever the smith has. Tests: `test_services.gd` (taken back after 2 days), `test_wants.gd` (the want waits for charcoal).
- **Found** (the trial's survey, run on exactly this code): 576 of 576 alive with the labour board, 571 without (wants as first built: 576 and 552; the comforts: 573 and 570). Seeds 3 and 12 without the board are back to 36: on seed 12 the woodward takes his axe back after 2 days, buys a second, and firewood holds. The deaths left without the board are the shop's household (seed 6, day 47) and the smith's (seed 10, days 53–54), broke as before. Winter fuel in for 74% of household-winters either way; every farm kept its seed.
- **Survey** (60 days, seeds 1–16, theft off, pots needed, wants; alive with the labour board / without): 576 / 571. With the board every seed 36; without, seed 6 at 34 and 10 at 33, every other 36. Repairs 448 / 454 a survey (comforts: 304 / 314), loans 486 / 520, alms 289 / 279.
- **Tests and runs**: 372 tests pass; twins clean over 16 days with `--reload` and with `--churn --reload`.

### 14e2: wants (D30, D50)
- **Built**:
  - **Wants in place of the comforts** (§C3, D30; `WorldState.wants`, on in a new world and in saves without it; the console's `wants off`, `--no-wants` for the sim, the survey and the budget). The savings target is 4 days of the household's food spending (`Labour.day_food_f`: grain as pottage, and half bread for those that buy their food; ×2 if Greedy), with the dues due in 8 days and loans owed on top. On market days a household spends half the coin beyond twice the food part (and the rest of the target), less the dues it owes, its bids still open and the day's tool costs, × its comfort spending, on the comforts' clothes, inn meals, better tool and better table. Lending (what a lender can spare) and the labour board (who's short, what an employer can spare) use the new target.
  - **Tools at 40% once the savings are met** (`HouseholdPlanner._tools_wanted`): mended (4f) or, past mending, replaced, when the coin left after the day's bids, beyond the target, covers it; one of each kind a day, the most worn first. Below 20% it's a need, as before.
  - **The switches before the first plan**: the sim and the survey set `--theft`, `--no-pots` and `--no-wants` before the villagers are placed (the households make their first plan then). Before, `--no-pots` planned its first day with pots needed. `--no-wants` now gives exactly the comforts' recorded runs (573 and 570).
  - **The survey** prints what the counters sold (tools, clothes), the repairs and the inn's meals (`Shops.count_sale`, a dev count).
  - **The budget** follows the planner's repair rule: a tool is mended while its maximum is at least half a new one's (4 repairs), from 40% with wants (it does 1.76 times a new one's work) or 20% with the comforts (2.18 times); before, it allowed up to 9 repairs (2.8 times). `--no-wants` models the comforts.
  - The plan's hover text shows where the wants begin.
  - Tests: `test_wants.gd` (6), `test_console.gd` (1).
- **Found**:
  - **With the labour board, wants cost nothing**: 576 of 576 alive (the comforts: 573, the smith's household on seed 5). Winter fuel is in for 74% of household-winters either way, and every farm kept its seed. More repairs (434 against 304), pots (437 against 388) and flails (23 against 14) are sold; clothes and inn meals about the same (10,469 inn meals against 10,674); a few more loans (482 against 425; 1,283f overdue at the end against 1,203f) and alms (297 against 239). Coin still pools at the inn, the hunter and the shop.
  - **Without the labour board, 552** (the comforts: 570). Two causes:
    1. **The woodward's axe at a smith who can't mend it** (seeds 3 and 12, 11 and 8 dead). The woodward sends his only axe to be mended at 40% (days 40–41). The smith, broke for 10 days, has no charcoal for the repair and never does it. While it waits the axe counts as his, so he never buys another, though he holds 120–270f. With no felling there's no firewood and no charcoal: firewood reaches its cap on both boards by day 50, nobody has their winter fuel, and the manor, the reeve, the farms and the woodward starve (days 52–60). With the comforts the axe went at 20%, later, while the woodward could still sell charcoal.
    2. **The shop and the smith broke** (seeds 6 and 10: the shop's household on day 47, the smith's on days 53–54). Nobody bought clothes on those seeds; the shop's trade loses 63f a year before wants, the smith's 21f.
  - **Tried**: a want waits for a smith who could mend the tool now (charcoal at its forge or home), and a tool left at the forge 2 days unmended is taken back. 576 with the labour board, 571 without: seeds 3 and 12 at 36 (on seed 12 the woodward takes his axe back, buys a second, and firewood holds); seeds 6 and 10 as before. Winter fuel 74%. D53 asked; built as D53 a (above).
- **Survey** (60 days, seeds 1–16, theft off, pots needed; alive):

| seed | comforts, board | wants, board | wants + trial, board | comforts, no board | wants, no board | wants + trial, no board |
|---|---|---|---|---|---|---|
| 1–2 | 36, 36 | 36, 36 | 36, 36 | 36, 36 | 36, 36 | 36, 36 |
| 3 | 36 | 36 | 36 | 36 | 25 | 36 |
| 4 | 36 | 36 | 36 | 36 | 36 | 36 |
| 5 | 33 | 36 | 36 | 36 | 36 | 36 |
| 6 | 36 | 36 | 36 | 36 | 34 | 34 |
| 7–9 | 36 each | 36 each | 36 each | 36 each | 36 each | 36 each |
| 10 | 36 | 36 | 36 | 36 | 33 | 33 |
| 11 | 36 | 36 | 36 | 36 | 36 | 36 |
| 12 | 36 | 36 | 36 | 36 | 28 | 36 |
| 13–14 | 36, 36 | 36, 36 | 36, 36 | 36, 36 | 36, 36 | 36, 36 |
| 15 | 36 | 36 | 36 | 30 | 36 | 36 |
| 16 | 36 | 36 | 36 | 36 | 36 | 36 |
| all | 573 | 576 | 576 | 570 | 552 | 571 |

- **The budget** (today's prices, sampled with wants; net coin a year before / after wants): hamlet farmer -21 / -10, hamlet baker -41 / -41, woodward +11 / +1, hunter +27 / +2, smith -21 / +36 (with the comforts and the old tool model: -38 / +34), shop -63 / +32, inn -102 / 0, town baker -9 / -9, town farms A +7 / 0, B +3 / 0, C -65 / -11, carter +104 / 0. A year wears out 0.9 sickles with wants (0.7 with the comforts).
- **Tests and runs**: 370 tests pass; twins clean over 16 days with `--reload` and with `--churn --reload`. The Linux build gives the same survey as the Windows one (the comforts' 573 and 570, seed by seed).

### The review of #8: seven fixes
- **Built** (from a code review of the PR, findings 1–7):
  1. **Coin lent counts at dawn**: coin set aside at a lender's is the borrower's in `Market.coin_held`, so the bids it was borrowed for can fill that dawn (before, the match counted only the coin at home, dropped the bids, and the loan bought nothing that day). The planner's purse, alms and theft no longer add it again.
  2. **A shop sells its best tools** (`Shops._hand_over_best`) and a household works with its most worn one (`JobSystem._work_tool`): the smith no longer sells the pot it cooks in.
  3. **The shopping job tests coin as the counter does**: a tool bought with coin just at the rounded price (15 coin for a 15.075f flail) no longer fails every day.
  4. **No bread bid for want of a pot**: a household without one cooks gruel (D51); only a household short of fuel bids for a day's bread.
  5. **The woodpiles and the cart**: the carter loads the woodward's firewood (or his takings) as he leaves, even from a seller's door; the woodward hears the town's news only when the cart comes from town (`Cart.came_from`, saved).
  6. **The hamlet's woodpile is offered at home**: what waits there for the cart stays on the hamlet's board (its buyers first) until the cart takes it.
  7. **Tests**: `test_credit.gd` (the loan's bids fill), `test_pottery.gd` (the best pot sold, the worst cooked in; coin at the rounded price; no bread for want of a pot), `test_woodpile.gd` (the cart on the road loads and sets down; takings short of the tab; news only from town; the hamlet's woodpile offered at home). The credit and pottery tests fail on the old code.
- **Survey** (60 days, seeds 1–16, theft off, pots needed; alive with the labour board / without): 573 / 570 (before: 572 / 572). With the board: the smith's household on seed 5 (days 54–55), every other seed 36; without: seed 15 at 30 (grain at its cap in town: the hamlet baker, the smith, the inn), every other 36. Every farm kept its seed; winter fuel in for 74%. Twins clean with --reload and --churn --reload; 363 tests pass.

### 14e1, D52: threshing by hand
- **Built**: without a flail a farm (or its hands) beats its sheaves out with sticks (`thresh_by_hand`: no tool, 16 minutes a sheaf, four times as slow; `TradeJobs.Farmer`), so a harvest isn't lost for want of one; it still buys a flail first (KIT), and the labour board counts the slower work (`Labour.HAND_THRESH_TIMES`). Test: `test_pottery.gd`.
- **Found**:
  - **Every farm kept its seed** at the start of every winter, on all 16 seeds, with and without the labour board (256 and 253 farm-winters), and no sheaves rotted unthreshed with the labour board (24 without).
  - **The only deaths left are the hamlet baker's household** (seeds 1 and 15 with the labour board; 9 and 15 without, days 38–59: its coin lasts about 2.9 years on paper, at -41f a year) and the smith's on seed 12 without the labour board (day 58).
  - **Grain** still sits at its floor; seed 15 still runs short in town (to 2.30f a kg with the labour board, 4.27 without).
  - **Winter fuel**: in for 76% of household-winters.
- **Survey** (60 days, seeds 1–16, theft off, pots needed; alive with the labour board / without): 572 / 572 (D51: 561 / 570). With the board: seeds 1 and 15 at 34, every other 36; without: seed 9 at 34, 12 and 15 at 35, every other 36.
- **The budget** (today's prices, net coin a year before / after comforts): hamlet baker -41 / -41, town baker -6 / -6, smith -38 / +34, shop -65 / +31, inn -105 / 0, woodward +28 / +1, hamlet farmer -17 / -7, town farms A +7 / 0, B +3 / 0, C -64 / -13, carter +102 / 0.

### 14e1, D51: grain for a pot, gruel without one
- **Built**:
  - **Grain for a tool it can't do without** (`Shops.buy`'s `grain_ok`, `Shops._pay_in_grain`; the planner's KIT shopping entries carry `"kit"`; `MarketJobs.Shopping`): a household whose coin falls short of the counter price pays the rest in grain at the shop's board price, carried to the counter from home or from its grain in the lord's barn, as much as one person can carry (a pot's or a flail's worth, not an axe's or a sickle's). The first version let barn grain become the shop's where it lay, but only the farms and the lord's officers may use the barns, so the smith never fetched it (seed 1: it starved with 4 kg there).
  - **Gruel without a pot** (`cook_gruel`: 2 kg of grain and a water for 2 pottage, no tool; `AIContext.grain_recipe`, `HouseholdPlanner.grain_meals_per_kg`): a household with no pot cooks its grain at half the meals a kilo, and the planner counts, keeps and buys its grain at that rate. Theft's `can_cook` no longer needs a pot.
  - Tests: `test_pottery.gd` (a broke farm pays for a pot in grain; gruel without a pot).
- **Found**:
  - **No farm starves beside a full barn** now, and the smith lives on every seed but one: with the labour board 15 seeds of 16 end with all 36 alive.
  - **Seed 15's famine is the flail again**: the Bond farm had no flail at its second harvest, no coin and its credit used, and only 1–3 kg of grain, since its harvest (150 sheaves) lay unthreshed for want of the flail. It couldn't pay in coin or grain, the sheaves rotted, it had no seed for year 3, and the town's grain ran short (to its 4.80 cap): the town bakers, the smith and the carter starved (days 37–39). D52.
  - **Without the labour board**: the Bond farm and the shop's household on seed 6 (days 47–50), the hamlet baker on seed 15 (day 40).
  - **Pots**: 422 fired, 346 broken a survey. **Winter fuel**: in for 73–75% of household-winters.
- **Survey** (60 days, seeds 1–16, theft off, pots needed; alive with the labour board / without): 561 / 570 (14e1 before D51: 564 / 545). With the board: seed 15 at 21, every other 36; without: seed 6 at 32, seed 15 at 34, every other 36.
- **The budget** (today's prices, net coin a year before / after comforts): smith -36 / +34, shop -64 / +31, hamlet baker -42 / -42, woodward +19 / +1, town baker -4 / -4, town farms A +7 / 0, B +3 / 0, C -64 / -13, hamlet farmer -18 / -8.

### 14e1: pots needed (D50)
- **Built**: pottage needs a pot again by default (`WorldState.pots_needed` on in a new world, and in saves without it); the console's `pots off` and `--no-pots` for the sim and the survey turn it off. Tests updated (`test_console.gd`, `test_pottery.gd`).
- **Found**:
  - **With the labour board it costs little**: 564 alive (pots off: 567). **Without it, 545** (pots off: 573): town farms (Bond, Wheeler, Akerman) on 6 seeds and the smith's household on 2.
  - **Farms starve beside a full barn.** Seed 4: the Wheeler farm's pot broke on day 20; it had 157 kg of grain in the barn, no coin and its 8d of credit used, and its 150 kg asked at the floor found no buyer (grain is in glut at 0.72f), so it couldn't buy a 3f pot, couldn't cook its grain, and starved by day 24 with 320 meals of grain on hand. Nobody takes grain for a pot.
  - **The smith's trade doesn't pay, and its fall takes the pots with it.** Seed 6 without the labour board: the smith sold no axe, sickle or knife in 38 days, only a few 3f pots; its coin ran out by day 29, its credit by day 30; with no fuel it couldn't fire the pots it had dried, its own pot broke, and it starved on day 38. With no smith, the farms' pots broke one by one and they starved after it (14 fired, 19 broken on that seed). On paper the smith lives on comfort spending on tools (+33f a year after comforts, -37 before); in the runs hardly anyone buys a tool as a comfort.
  - **Pots**: 410–442 fired a survey, 333–352 broken.
  - **Winter fuel**: in for 74–75% of household-winters.
- **Survey** (60 days, seeds 1–16, theft off, pots needed; alive with the labour board / without): 564 / 545 (pots off: 567 / 573). With the board: seeds 4 and 15 at 33, 6 at 32, 10 at 34; without: 3, 4, 9 and 15 at 33, 6 at 22, 11 at 35, 14 at 32; every other seed 36.
- **The budget** (today's prices, net coin a year before / after comforts): smith -37 / +33, shop -64 / +30, hamlet baker -41 / -41, woodward +20 / +1, town baker -4 / -4, town farms A +7 / 0, B +3 / 0, C -64 / -13, hamlet farmer -18 / -8. Grain 0.72 and 0.74, firewood 0.17 and 0.45, pots 3f.

### 14d ends (D48, D49): the hamlet baker's rent
- **Built**: the hamlet baker pays no rent; its cottage by the lord's bakehouse goes with its lease (D49 a; `StartingVillage._set_dues`, the budget). Its people were already offered on the labour board on its quiet days or when it's short of coin (on seed 15, 29 days of 40; hired on 5): the hamlet has little hired work. D48 a: winter fuel is rechecked at the end of the balance pass (14f); step 14d ends with it in for about three-quarters.
- **Found**:
  - **No hamlet baker died** in either survey (before: on 1–3 seeds in each since 14c); it ends among the five richest on 2–3 seeds. On paper it loses 39f a year (before: 51f).
  - **The town's comfort trades die instead**: the shop's household on seeds 6 and 10 (days 47–52), the smith's on seed 10 (day 55) with the labour board and on seed 15 without (days 40–41). On paper both lose 37–65f a year before comforts and live on what others spend on clothes and tools; the shop died with 1–5 of 20 winter bundles. Coin pools at the inn (up to 622f) and the woodward (up to 471f). For 14e's wants.
  - **A farm without seed**: the Bond farm on seed 10 kept 8 of 50 kg of seed in year 2 and starved in year 3 (days 49–50).
  - **Winter fuel** is in for 77% of household-winters with the labour board, 76% without.
  - **Pots needed** (`--pots`, with the labour board): 564 alive (with pots off: 567; in 12c with pots needed: 358). Deaths: two town farms on three seeds and the smith's household on one; 20–36 pots fired a seed, 19–28 broken. D50.
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 567 / 573 (after D47: 571 / 572). With the board: seed 6 at 34, seed 10 at 29; without: seed 15 at 33; every other seed 36.
- **The budget** (today's prices, net coin a year before / after comforts): hamlet baker -39 / -39 (before: -51), woodward +32 / +1, town baker -9 / -9, hamlet farmer -18 / -7, town farms A +6 / 0, B +2 / 0, C -65 / -13, smith -37 / +35, shop -65 / +31, inn -104 / 0, carter +102 / 0. Grain 0.72 and 0.74, bread 0.72 and 0.91, firewood 0.17 and 0.47.

### 14d, D47: the woodward's long days
- **Built**: from summer to the end of autumn, while firewood is dearer than its base price on either board (as his household knows them) and his stock, with what's at his woodpiles, is below his stock space, the woodward's household works 2 hours longer (`HouseholdPlanner.long_days`, `plan["long_days"]`, `AIContext.work_end`). Test: `test_planner.gd`.
- **Found**:
  - **Winter fuel is in for three-quarters**: 76% of household-winters with the labour board, 74% without (after D46: 68% and 66%); by year with the board: 179, 174, 163 and 161 of 224. Many of those short are nearly there (14–19 of 20); a few have almost none, mostly households running out of coin.
  - **Firewood is cheaper**: town firewood reaches its cap on 4 seeds with the board (before: 7) and 7 without; its median is 0.43f a bundle (1.72x; before: 0.55), the hamlet's 0.16.
  - **The woodward** ends with 75–508f (before: up to 656) and pays his way on paper (+4f a year before comforts).
  - **Deaths**: the hamlet baker's household on seed 15 with the board and on seeds 3 and 15 without (days 41–56); the smith's household on seed 3 with the board (days 50–53; 3 of 20 bundles in its third winter). D48, D49.
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 571 / 572 (after D46: 576 / 562). With the board: seed 3 at 33, seed 15 at 34; without: seeds 3 and 15 at 34; every other seed 36.
- **The budget** (today's prices, net coin a year before / after comforts): woodward +4 / +1, hamlet baker -51 / -51, town baker +5 / 0, hamlet farmer -18 / -7, town farms A +9 / 0, B +5 / 0, C -63 / -10, smith -39 / +34, shop -66 / +31, inn -107 / 0, carter +101 / 0, hunter +31 / +2, manor +171 / 0. Firewood 0.16 (hamlet) and 0.43 (town); grain 0.73 and 0.75; bread 0.77 and 1.01.

### 14d, D46: winter fuel laid in over summer and autumn
- **Built**: households buy toward winter's fuel from the start of summer, a share for each of those 8 days so far (`HouseholdPlanner.winter_stock`: on the nth day, n eighths of what winter's hearths burn), instead of over the 4 days of autumn only. Test: `test_planner.gd`.
- **Found**:
  - **Winter fuel is in for a few more**: 68% of household-winters with the labour board, 66% without (before: 62% and 63%); by year: 144, 167, 158 and 141 of 224 with the board. Many of the short are nearly there (16–19 of 20); some are far short (0–8).
  - **Town firewood still reaches its cap** on 7 seeds (before: 6–7), and sits higher in summer now that the buying starts then (its median 0.55f a bundle, from 0.44). The region makes about 65 bundles a day against 45–55 burned plus about 40 a day laid in for winter. D47.
  - **The woodward ends among the five richest** on 10–11 seeds (59–656f).
  - **Deaths**: none with the labour board. Without it: the hamlet baker on seeds 1 and 15 (days 55 and 41), the shop's household on seed 5 (day 47; no fuel in its third winter), and on seed 16 the Bond farm (it kept 1 of 50 kg of seed in year 2) and the smith's household (days 43–53).
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 576 / 562 (before: 572 / 574). Without the board: seeds 1, 5 and 15 at 34, seed 16 at 28; every other seed 36.
- **The budget** (today's prices, net coin a year before / after comforts): woodward +73 / +1, hamlet baker -54 / -54, town baker -14 / -14, hamlet farmer -18 / -6, town farms A +2 / 0, B -2 / 0, C -68 / -7. Firewood 0.19 (hamlet) and 0.55 (town, 2.19x); grain 0.73 on both.

### 14d: the woodward's woodpiles (D45)
- **Built** (`sim/woodpiles.gd`, `Woodpiles`; the `woodpile` workstation):
  - **A woodpile by each cart stop**, the woodward's: the hamlet's by the cross, Hale Market's in the square. Storage stations count where they stand (`WorldState.settlement_of_inventory`).
  - **Shipping** (`Woodpiles.to_ship`, `plan["ship"]`): when the town's price, as he last heard it, beats the hamlet's by more than the freight (0.25f a bundle), and while hamlet firewood is no dearer than its base price, his household carries firewood to the hamlet's woodpile (`TradeJobs.Woodward`, `ww:ship`): 2 days of the town's bids, less what's on the woodpiles or the cart, at most a cartload, whole lots, out of what he has beyond his own use and a lot for the hamlet's board. What's sent isn't offered on the hamlet's board.
  - **The cart** (`CartSystem.depart`, `_advance`): leaving the hamlet the carter loads it on a freight tab (`Cart.freight_owed`, saved; 1f per 20 kg; nothing more past 20f) and sets it down on the town's woodpile; leaving town he takes the takings off it, keeps his freight, and sets the rest down on the hamlet's woodpile, with the news of the town's board. The household brings the takings home (`ww:takings`).
  - **Selling** (`Woodpiles.asks_away`, `orders["sell_away"]`, `HouseholdPlanner.ask_price`): asks on Hale Market's board from the woodpile, never below his cost plus the freight, plus 10%; buyers pay at the woodpile (`Market.pay_place`).
  - The budget sells the town's firewood from the woodpile at the town's price, the woodward paying the freight.
  - Tests: `test_woodpile.gd` (7).
- **Found**:
  - **The first rule drew the hamlet short.** Shipping whenever the town paid more pulled hamlet firewood up to its 4x cap on 4 seeds, and the hamlet baker's household starved on 2–3 (it spent its coin on fuel). Hence the rule that the hamlet's buyers come first (no shipping while hamlet firewood is above base) and whole lots only (odd bundles stranded on the town's woodpile could never be sold).
  - **Town firewood comes off its cap on most seeds**: it reaches 1.00 on 6–7 seeds of 16 (before: 15–16); the hamlet's stays at 0.11–0.66.
  - **The woodward pays now**: +15f a year before comforts at today's prices (before: -37), and ends among the five richest households on 10–11 seeds (57–624f). The carter's freight on it is about 140f a year.
  - **Winter fuel is still short**: in at the start of winter for 62% of household-winters with the labour board and 63% without (before: 64% and 59%). The region doesn't make enough before winter: the woodward's two fell and split 10–13 hours a day between them (40–65 bundles), the town's bids go unfilled (50–180 bundles a day in autumn), and households buy their winter fuel only over the 4 days of autumn, while the woodward's stock builds up unsold in summer. D46.
  - **Deaths**: seed 7 with the board, the Akerman farm (4, days 57–59; it kept 7 of 50 kg of seed in year 3); without, the hamlet baker on seeds 9 and 15 (days 41 and 60: its coin lasts about 2.1 years on paper).
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 572 / 574 (before: 570 / 576). Seeds with deaths: with the board, 7 (32); without, 9 (35) and 15 (35); every other seed 36.
- **The budget after 14d** (today's prices, net coin a year before / after comforts): woodward +15 / +1 (before: -37 / -29), hamlet farmer -18 / -7, hamlet baker -58 / -58, town baker -1 / -1, town farms A +7 / 0, B +3 / 0, C -63 / -8, smith -36 / +37, shop -64 / +34, inn -103 / 0, carter +103 / 0, hunter +28 / +2, manor +170 / 0. Firewood 0.17 (hamlet, 0.68x) and 0.44 (town, 1.78x; before: 0.11 and 0.54); grain 0.72 and 0.73.

### 14c: the trades that pay (D44)
- **Built**:
  - **The lord's assize** (D44 a; `Market.ASSIZE`, `Market.price_floor`): grain never sells below 0.6x base (0.72f a kg) on either board. No ask for it is posted below that, no deal is struck below it (not even at a friend's discount), its reference price stays above it, and the planner bids at least that (`_bid`, `_short`), its asks and markdowns stop there (`_ask`, `mark_down_unsold`).
  - **The bakers' oven and mill lease** falls from 6d to 2d a year (`StartingVillage._set_dues`).
  - **The woodward keeps a flail on its shelf** (found by tracing; `STOCK_SPACE`, `MADE_BY`, `TradeJobs.Woodward._at_bench`): it starts with one for sale and makes another at the workbench from a plank when that sells.
  - Tests: the assize (`test_market.gd`), the lease (`test_planner.gd`), the woodward's flail (`test_pottery.gd`).
- **Found**:
  - **Fires burned the farms' only flails, and nobody made flails.** The woodward sold flails but never stocked any, so the KIT rule (12c) had nothing to buy: on seed 3 a house fire burned a town farm's flail on day 17, its next harvest (143 sheaves) rotted on the threshing floor, and its household starved. With the woodward's flail the farm buys it the next day. This was most of the farms' deaths in every survey since 12c, and most of the spoiled sheaves.
  - **The assize alone** (before the flail fix) gave 511 alive with the labour board against 519 before it: within the swing between near-identical builds. The gain is the flail's.
  - **Grain sits at the floor**: 0.72–0.74f a kg nearly all the time on both boards, at most 1.20 except seed 15 (2.59 in town, 4.66 in the hamlet without the board). On paper the region has 131 kg of grain to spare a year, so the farm last in line sells little.
  - **Remaining deaths**: seed 4, the town smith (day 53); seed 11, the Akerman farm (4, days 58–60) and a Wheeler (day 54); all starvation, with the labour board. None without it.
  - **Spoilage**: 515 sheaves with the board and 13 without (before: 2,641 and 2,329); grain 747 and 540 kg; bread 4,052 and 4,142 loaves.
  - **Winter fuel**: in for 64% of household-winters with the board and 59% without; town firewood at its 4x cap (1.00f a bundle) on 15–16 seeds, the hamlet's at 0.11. Nobody dies of cold (only hunger and fire kill), but grain can't be cooked without fuel.
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 570 / 576 (before: 519 / 523).

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 36 | 36 | 9 | 36 | 36 |
| 2 | 36 | 36 | 10 | 36 | 36 |
| 3 | 36 | 36 | 11 | 31 | 36 |
| 4 | 35 | 36 | 12 | 36 | 36 |
| 5 | 36 | 36 | 13 | 36 | 36 |
| 6 | 36 | 36 | 14 | 36 | 36 |
| 7 | 36 | 36 | 15 | 36 | 36 |
| 8 | 36 | 36 | 16 | 36 | 36 |
| 1–8 | 287 | 288 | 9–16 | 283 | 288 |

- **The budget after 14c** (today's prices, net coin a year before / after comforts): hamlet farmer -17 / -4 (before: -47 / -15), town farms A +12 / 0, B +8 / 0, C -59 / 0 (last in line to sell), town baker +12 / 0 (before: -11 / -11), hamlet baker -53 / -53 (bread 48f against grain 47f, rent and lease 24f, its town stall 24f: too few buyers in the hamlet), woodward -37 / -29 (firewood 0.11 in the hamlet), hunter +33 / +2, smith -35 / +43, shop -62 / +40, inn -103 / +1 (dearer grain), carter +105 / 0, manor +180 / 0. Grain 0.73 (hamlet) and 0.74 (town), bread 0.74 and 1.02, firewood 0.11 and 0.54.

### 14b: a grain margin (D43)
- **Built**: threshing gives 1.15 kg of grain a sheaf (about 4.6:1; `thresh.tres`), and sheaves keep 16 days (`wheat_sheaf.tres`; stooks dry in the field). The farmer takes the recipe's grain off the threshing floor, and the labour board values a hand's day by it (both assumed 1 kg). `test_content.gd` checks the yield. The budget's buyers now take the hunter's venison as part of their ready food: farms and bakers eat their own (it had charged the hamlet farmer 37f a year for venison).
- **Found**:
  - **The famines before the harvest are mostly gone**: grain stays within 0.30–1.20f a kg on 13–14 seeds of 16 (it reached its 4.80 cap on most collapsed seeds before). Seed 15 with the labour board (13 alive) and seed 3 without (10) still collapse.
  - **Sheaves still spoil**: 2,641 and 2,329 a survey even keeping twice as long, so threshing (one floor a settlement, one thresher a household at a time) is the limit, not the keeping.
  - **On paper the region now has 73 kg of grain to spare a year**, but grain still sells at 0.30x base, and the farms, the bakers and the woodward still lose coin (D44).
  - **First deaths listed**: farmers 16 and 18, bakers 12 and 4, smiths 5 and 7.
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 519 / 523 (before: 450 / 469).

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 36 | 36 | 9 | 34 | 30 |
| 2 | 36 | 34 | 10 | 30 | 36 |
| 3 | 36 | 10 | 11 | 28 | 36 |
| 4 | 36 | 36 | 12 | 36 | 30 |
| 5 | 30 | 33 | 13 | 36 | 36 |
| 6 | 34 | 30 | 14 | 36 | 36 |
| 7 | 36 | 36 | 15 | 13 | 35 |
| 8 | 33 | 33 | 16 | 29 | 36 |
| 1–8 | 277 | 248 | 9–16 | 242 | 275 |

- **The budget after 14b** (today's prices, net coin a year before / after comforts): hamlet farmer -47 / -15, hamlet baker -60 / -60, woodward -26 / -12, hunter +33 / +4, reeve +19 / 0, manor +214 / 0, smith -11 / +82, shop -46 / +78, inn -75 / +1, town baker -11 / -11, carter +121 / 0, town farms -25 to -60 / -21 to -24. Grain 0.35–0.36f a kg (0.30x), bread 0.51 (hamlet) and 0.68 (town), firewood 0.12 and 0.58.

### 14a: the budget (D42)
- **Built**: `game/tests/economy_budget.gd` (`tools\budget.cmd`) rewritten for today's economy: the planner's diet (buyers eat bread for half their meals and cook bought grain for the rest; the inn's meals are pottage), hearths banked at night (50 bundles a year), the hunter's tanning with the woodward's bark, the farms' flax fibre and the shop's linen and shoes (made in the mix people wear clothes out, from fibre and leather as far as they go), pots worn by every batch of pottage and bought at the smith's. It runs the year twice, at base prices and at today's (each board's median reference price over 32 days on seeds 1–4, labour on, theft and pots off), and lists the trades that can't pay. Report: `docs/economy-budget.md`.
- **Found** (one normal year, net coin before / after comforts):

| Household | Base prices | Today's prices |
|---|---|---|
| Hamlet farmer | -27 / +10 | -78 / -32 |
| Hamlet baker | -85 / -85 | -51 / -51 |
| Woodward | +50 / +6 | -24 / -9 |
| Hunter | +143 / +4 | +69 / +5 |
| Reeve | +3 / 0 | +19 / 0 |
| Manor | +180 / 0 | +220 / 0 |
| Smith | -80 / +52 | -16 / +98 |
| General shop | -85 / +57 | -48 / +97 |
| Inn | -138 / 0 | -80 / 0 |
| Town baker | -44 / -44 | -8 / -8 |
| Carter | +81 / 0 | +118 / 0 |
| Town farmers A / B / C | +4 / +24 / -25 before; about 0 after | -39 / -33 / -49 before; -35 / -33 / -33 after |

  - **Grain is too cheap and too short at once**: today it sells at 0.32–0.33x base (0.38–0.40f a kg), so every farm loses 33–78f a year and would be broke in 2–4 years; yet on paper the region is 19 kg short a year at base prices and 70 kg at today's (more comfort spending, more inn meals), before 1,800–2,300 sheaves a survey spoil. Each farm posts all its surplus after the harvest, the unsold asks drag the price to its floor, and the grain runs out before the next harvest.
  - **The bakers can't pay even by design**: buyers eat bread for only half their meals now, and the bakers' rent and oven lease (40f a year) haven't moved. The hamlet baker loses 85f a year at base prices, 51f at today's.
  - **The smith, the shop and the inn live on comforts**: before comforts they lose 16–138f; the coin comes from the manor (+220f), the carter (+118f) and the hunter (+69f), who spend their surplus on clothes, inn meals and tools.
  - **Firewood splits by settlement**: 0.11f a bundle in the hamlet (0.45x), 0.58f in town (2.3x); the woodward, selling in the hamlet, loses 24f before comforts.
  - **Flax and leather are made but little used**: the farms scutch 20 kg of fibre a year and the shop's clothes take 4–6 kg; the hunter tans 4 leather and the shop's shoes take 2–3.5.
- **Not modelled**: the labour board's wages, loans, alms, theft, the carter's own trading, the lord's reserve rule.

### D41: the balance pass before the routines
- **Decided** (2026-11-24): step 14, the balance pass, comes before step 13, the NPC routines. D42 asks the pass's target and order. Nothing was built.

### D40: pots not needed until the balance pass
- **Built**: `WorldState.pots_needed` (off by default, saved), like theft (D28): pots are still made, sold and worn, but a household without one still cooks its pottage (`JobSystem.tool_needed`, `AIContext.can_cook_pottage`; a pot there still wears) and buys one only as it would a worn tool (not first, not on credit, not paid in grain; the farms' sickle and flail and the woodward's axe stay tools they can't do without). The console's `pots on|off`, `--pots` for the sim and the survey. Tests: `test_pottery.gd` runs its rules with the need on and checks it off (cooking without a pot, a pot still bought, kept in the save); `test_console.gd` the switch.
- **Survey** (60 days, seeds 1–16, theft and pots off; alive with the labour board / without): 450 / 469 (12b: 427 / 486; with pots needed: 358 / 293). Farmers among the first deaths: 16 and 16 (with pots needed: 66 and 53). Sheaves spoiled: 2,266 / 1,779. Pots: 390 and 398 fired, 327 and 341 broken over the 16 seeds.

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 16 | 36 | 9 | 36 | 34 |
| 2 | 36 | 20 | 10 | 34 | 36 |
| 3 | 36 | 14 | 11 | 14 | 33 |
| 4 | 6 | 36 | 12 | 36 | 36 |
| 5 | 36 | 23 | 13 | 36 | 36 |
| 6 | 32 | 25 | 14 | 32 | 25 |
| 7 | 28 | 33 | 15 | 8 | 14 |
| 8 | 34 | 36 | 16 | 30 | 32 |
| 1–8 | 224 | 223 | 9–16 | 226 | 246 |

### 12c: pottery (D39)
- **Built**:
  - **Content**: clay, wet and dried pots, the cooking pot (a tool: 1.5 kg, 3f, 60 uses; `ItemDef.breaks`: worn out, it's thrown away and never mended). A clay pit on the town's pasture; a potter's wheel, a drying shelf (20 at once, 2 days) and a kiln (20 at once, a bundle of firewood for two, 12 hours) in the smith's yard. Recipes: dig clay (10 kg, 30 minutes), throw a pot (2 kg, 30 minutes), dry pots, fire pots. Cook pottage takes a pot.
  - **The pot at home**: a tool kept at home is used where it is when the work is at home (`JobSystem._work_tool`), so nobody carries off the household's pot; each batch of pottage wears it by 1, and at 0 it breaks (destroyed, "broken").
  - **Households**: each starts with a pot, 25–100% worn (its own RNG stream); the smith has 4 new ones for sale (and keeps one). The cook and the innkeeper cook pottage only with a pot (`AIContext.has_pot`); without one the plan buys a day's bread. A worn pot is replaced at the counter like a worn tool, and no worn tool is replaced while the household has a good one of the kind besides (`"spare"`; repairs are unchanged).
  - **Tools it can't do without** (`HouseholdPlanner.KIT`: a pot for all; a farm's sickle and flail; the woodward's axe): one a household has none of (not one at the smith's for repair) is shopped for first, its price kept aside before the food bids, borrowed for (Credit) and, for a farm, paid in grain from its food grain if need be.
  - **The smith** (`TradeJobs.Potter`, kind "pottery"): fired pots home, dried pots into the kiln, wet pots onto the shelf, pots thrown toward the target (6), clay dug for them; all at most 55, below his repairs (56) and finished tools going home (57). He bids for the kiln's firewood.
- **Found**:
  - **The chain runs**: 12–32 pots fired a seed and 15–30 broken (754 and 655 over 32 runs in one build). The inn goes through a pot every 5–6 days; bakers and the carter barely wear theirs.
  - **A broke household can't replace its pot**: seed 11: the rent took the Akermans' coin, their pot broke on day 16 and they starved by day 21 with grain they couldn't cook. Hence a missing pot first, borrowed for or paid in grain.
  - **A household with none of a tool never replaced it** (an old gap): seed 3 without labour: a fire burned the hamlet farm's cottage on day 4 with its only flail (and its pot); its 274 sheaves spoiled on the floor and it ate its seed. Hence the kit rule.
  - **Pottery outscored the smith's repairs** (throwing boosted to 62): his household made pots while the farms' sickles waited at the forge. Capped at 55.
  - **Survival fell, and only part of it is the pot** (alive with the labour board / without): 12b 427 / 486; 12c first build 366 / 363; with pottage needing no pot 446 / 368; with the score cap and a pot first only when there's none 338 / 340; with the kit rule (final) 358 / 293. Farmers lead the first deaths (53–66, against 16 in 12b), and sheaves spoiled rose to 2,837 / 4,367 (12b: 2,701 / 1,989). With the board on, needing a pot costs about 80–90. Without it, every 12c build sits 120–190 below 12b whether pots are needed or not, which I couldn't pin on one change (seed 3: 36 alive in 12b, 2–12 in every 12c build). D40 asks how to go on.
- **Survey** (final build; 60 days, seeds 1–16, theft off; alive with the labour board / without):

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 13 | 16 | 9 | 31 | 33 |
| 2 | 22 | 33 | 10 | 36 | 0 |
| 3 | 15 | 2 | 11 | 6 | 9 |
| 4 | 29 | 33 | 12 | 20 | 23 |
| 5 | 29 | 8 | 13 | 30 | 27 |
| 6 | 32 | 22 | 14 | 33 | 5 |
| 7 | 31 | 29 | 15 | 1 | 20 |
| 8 | 19 | 27 | 16 | 11 | 6 |
| 1–8 | 190 | 170 | 9–16 | 168 | 123 |

- **Tests** (`test_pottery.gd`, 8): the chain in the content; everyone starts with a pot, the smith with 4 to sell; cooking wears the pot by the hearth (not carried) and a worn-out one breaks and is never mended; without a pot, bread and a pot at the smith's; a worn pot replaced before it breaks, not with a new one at hand; the smith digs, throws, dries and fires pots and brings them home; a broke farm borrows and offers grain for a pot; a lost flail is bought again, sickles at the smith's for repair aren't missing. `test_spoilage.gd`'s cook gets a pot; `test_content.gd` counts the new content.

### 12b: flax and linen (D38)
- **Built**:
  - **Content**: flax (a plant like the wheat: sown in spring, 20 g of seed a tile, ripe in 7 days, hurt by frost and dry spells), flax seed, flax straw, retted flax, flax fibre (4f a kg, lots of 1 kg), linen yarn and linen (a bolt, 20f). A retting pit (30 kg at once) and a loom. Recipes: sow flax, pull flax (1 kg of straw and 40 g of seed a tile), ret flax (6 days), scutch flax (1 kg of retted flax to 200 g of fibre, 12 minutes), spin yarn (100 g an hour), weave linen (a kilo of yarn to a bolt in 4 hours), sew a tunic (3 hours), sew hoods (two, 2 hours), cut linen strips (20, 1 hour). Tunics, hoods and strips are made now; cloaks stay imported.
  - **Map**: a 25-tile flax plot beside each farm's cottage (field tiles kept for flax: `WorldState.field_plants`, saved; `Household.flax_tiles`), each farm's retting pit on the stream's bank, the shop's loom, and 600 g of flax seed at each farm.
  - **Generic crops**: sowing and harvesting recipes name their plant (`RecipeDef.plant`; site `ripe_crop`, effects `sow` and `harvest`), so flax uses the wheat's rules: seasons, frost, dry spells, the owner's rights.
  - **The farms** (`TradeJobs.Farmer._pull_flax`, `_flax`): pull ripe flax before threshing; when the wheat leaves time, sow the plot in spring, take the straw to the pit, fetch the retted flax home and scutch it at the table toward the plan's fibre target (stock space 10 kg), which they offer on the board.
  - **The shop** (`TradeJobs.Weaver`, kind "weaving"): spins, weaves and sews toward its targets (6 tunics, 6 hoods, 10 strips) and bids for the fibre the bolts it's short of take. The carter carries fibre.
  - **Only with the makings** (`HouseholdPlanner.MAKINGS`): making fibre, the shop's linen clothes, its shoes and its packs is on the agenda only while some of what they're made from is at hand.
- **Found**:
  - **The chain runs**: 4–45 kg of fibre scutched a seed in 60 days (863 kg over the 32 runs), 0–16 bolts woven (96), 0–9 tunics (51) and 0–12 hoods (88). Fibre piles up at the farms (6–9 kg each by day 40 on seed 1), since the shop needs little: it starts above its targets, and clothes are bought only as a comfort.
  - **Every farm counted as busy all year, until the makings rule**: a fibre target with no fibre put "make fibre" on its agenda at nearly 1.0 even with nothing to scutch, so its people weren't offered on the labour board (which takes only households with nothing pressing). With the board on, survival fell to 358 of 576 (12b0: 419) and 4,049 sheaves spoiled before threshing (12b0: 2,726). The same build with no flax ever sown gave 434 and 2,493. With the makings rule: 427 and 2,701, and 286 hires (before: 228; 12b0: 297). Without the board the rule changes almost nothing (487 before, 486 after).
  - **A fire can end a farm's flax**: on seed 1 the Bonds' cottage burned on day 5 with 100 g of their seed. A farm whose seed burns between the harvest and spring can never sow flax again: nobody sells flax seed.
  - **Seed 16 collapsed to 0 with the board on** (12b0: 13; with no flax: 14): the hamlet bakers starved on day 24 and the hamlet farm on days 28–29 after eating its seed, with 528 sheaves spoiled and grain at its 4.80 cap. Seed 16 spoils 400–580 sheaves in nearly every build.
  - **The README** listed the leather chain's output under the sim; it's the survey's (fixed).
- **Survey** (60 days, seeds 1–16, theft off; alive with the labour board / without):

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 19 | 34 | 9 | 36 | 36 |
| 2 | 29 | 36 | 10 | 26 | 36 |
| 3 | 33 | 36 | 11 | 18 | 33 |
| 4 | 32 | 36 | 12 | 36 | 30 |
| 5 | 31 | 12 | 13 | 36 | 36 |
| 6 | 12 | 34 | 14 | 27 | 36 |
| 7 | 36 | 36 | 15 | 29 | 17 |
| 8 | 27 | 25 | 16 | 0 | 13 |
| 1–8 | 219 | 249 | 9–16 | 208 | 237 |

- **Tests** (`test_linen.gd`, 7): the chain in the content; a farm sows its plot and pulls it (25 kg of straw and twice its seed home); it rets 10 kg in its pit by the stream, fetches it after 6 days and scutches it toward its target; the shop spins, weaves and sews a tunic; the shop bids for fibre and a farm offers its fibre; the flax plots survive a save; the fibre task is on the agenda only with retted flax at home. `test_village.gd` and `test_world_map.gd` count the flax plots (1,000 field tiles); `test_content.gd` the new items, recipes, stations and plant.

### D37: brewing after the balance pass
- **Decided** (2026-11-21): brewing waits until after the balance pass, since grain already runs short before the harvest; 12b is textiles instead (D38 asks how). Nothing was built for it.

### 12b0: the woodward's fuel and the inn's food (D36)
- **Built**:
  - **The woodward's fuel** (`HouseholdPlanner.woodward_wood`): its household counts its fuel like everyone else's, with the firewood at its chopping block and its logs there (5 bundles each, while it has an axe) as well as at home. With none it rations, bids for firewood and gathers deadwood (`HouseholdJobs.Deadwood`, which skipped the woodward before).
  - **The inn's own people first** (`Shops.meals_for_sale`, `Shops.inn_family`): a meal for each of its own people is kept back from guests, and the innkeeper cooks for them as well as for sale.
  - **The other settlement's shops** (`HouseholdPlanner._shop_elsewhere`): food or fuel still wanted urgently, with no shop at home and the other board not known to have it within the bid, is bought at a shop in the other settlement (up to the bid × 1.25). Ready food none of those shops have is made up with another (the hunter's smoked venison, 500 g a meal) at the same price a meal. The trip's test is shared (`_trip_buys`), so the two never go for the same thing.
  - **Goods left in hand go home** (`HouseholdJobs.PutAway`): the score-2 chore now takes home any of the household's goods someone carries, not only tools and coin.
- **Found**:
  - **The inn starved with coin in a town with no food for sale**: on seeds 1 and 10 neither board had grain for days before the harvest, and the town baker had no bread. The inn (2 days of food, like every buyer) sold its last pottage to hungry guests while the hamlet baker's counter had 7–13 loaves at a third of its bid (seed 1: 338f, seed 10: 600f). Its plan sent no one, since shopping looked only at its own town and a trip only at the other board, which had no bread.
  - **The woodward's household dies late now** (days 37–57, during regional famines), not first. On seed 12 without labour it starved on day 54 with 10 kg of its grain in one member's hands after a carry failed: the plan counted it as food, the cook finds grain only at home. The put-away fix answers that.
  - **What still kills**: of the first deaths listed (up to 6 a seed), the inn's fell from 34 to 13 (7 before the last fix); the manor's from 5 to 0. The rest are the town farms (27), the smiths (32) and the bakers (39), in regional grain shortages (grain at its 4.40–4.80 cap in town on the collapsed seeds). The hamlet bakers are among the first deaths on 11 runs of 32 (11b: 8; 12a: 6), as early as day 17 (seed 16 without labour: no grain on either board from day 12, and 2.5 kg of flour, less than a baking, counted as 5 meals but never baked).
  - **A shut counter**: on seed 1 without labour the inn's member walked to the hunter's for venison, found the counter shut (the hunter out hunting), and the household starved on day 24.
- **Survey** (60 days, seeds 1–16, theft off; alive with the labour board / without):

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 16 | 26 | 9 | 25 | 36 |
| 2 | 29 | 29 | 10 | 31 | 35 |
| 3 | 21 | 28 | 11 | 5 | 25 |
| 4 | 36 | 18 | 12 | 31 | 23 |
| 5 | 31 | 36 | 13 | 32 | 18 |
| 6 | 31 | 36 | 14 | 36 | 36 |
| 7 | 36 | 36 | 15 | 10 | 31 |
| 8 | 36 | 36 | 16 | 13 | 6 |
| 1–8 | 236 | 245 | 9–16 | 183 | 210 |

  - **In all**: 419 and 455 of 576 (12a: 385 and 427; 11b: 453 and 507). Before the put-away fix, 429 and 478. Single seeds moved by up to 20 between those two builds (seed 1 with labour 34 → 16; seed 16 without 13 → 6, seed 14 21 → 36), so the survey still can't judge a small change seed by seed; only the totals over 16 seeds mean much.
  - **Leather**: 2–6 tanned a seed, 0–12 pairs of shoes, no packs; 200–500 kg of bark stripped.
- **Tests** (4 new): `test_services.gd`: the inn keeps its family's meal. `test_planner.gd`: a starving household buys bread at the other settlement's baker when its board there has none; with no bread anywhere it buys the hunter's venison (500 g a meal, at the bread's price a meal); the woodward counts its block's logs and, with no wood at all, rations, bids for firewood and gathers deadwood. `test_ai.gd`'s put-away test also sends grain home.

### 12a: tanning and leatherwork (D35)
- **Built**: content: bark (by weight, 0.5f a kg, lots of 10 kg; felling gives 2 kg after its 3 logs), leather (2 kg, 9f, lots of 2), the tanning pit (up to 4 loads), `tan_hide` (a hide, 2 kg of bark and a water; 30 minutes, then 6 days), `make_shoes` (1 leather, 2 pairs, 2 hours, knife) and `make_pack` (2 leather, 3 hours); hides are worth 4f (12f before: at 12f tanning wouldn't pay); shoes and packs are made now, not only starting stock. Map: a tanning pit in the hunter's yard, a workbench in the shop (on its home tile, so what's made goes straight to the stores). Planner: stock space for the woodward's bark (20 kg), the hunter's leather (6) and the shop's shoes (6) and packs (2); the hunter bids for the bark his hides need, the shop for the leather its shoes and packs need. The woodward's felling drops the bark at his block with the logs; the hunter loads the empty pit with up to 4 hides (`TradeJobs.Hunter._tan`) and brings the leather home; `TradeJobs.Leatherworker` (kind "leatherwork") makes shoes and packs at the shop. Counters sell bark (woodward) and leather (hunter); the carter carries leather.
- **Fix**: a hired day cut short could leave the farm's flail with the hand (seed 1: Matilda Pistor kept the Bonds' flail from day 8, and their 133 sheaves spoiled). `HouseholdJobs.ReturnGoods` (score 63) takes another household's things back unless today's hire there still needs them, and the Wages job comes for a day never started if the hand holds the employer's things. With it, seed 1 spoiled no sheaves.
- **Found**:
  - **The chain runs, slowly**: 2–5 leather tanned a seed in 60 days (from about 10 deer), shoes made on one seed only (the shop starts with 10 pairs, above its target of 6, and leather reaches town by the carter), no packs; 280–470 kg of bark stripped a seed, nearly all of it left at the woodward's block (the hunter takes 2 kg a hide).
  - **Survival fell**: with the labour board, 385 of 576 alive (453 after 11b); without it, 427 (507).
  - **No single change explains it** (seeds 1–8 without labour; 11b: 279): no bark from felling 245, hides at 12f 248, no bark offered 245 (these three stop tanning: 229 against about 246 is tanning's own cost), the carter not carrying leather 230, the shop making no leather goods 248, no new stations 250, the shop's bench moved off its home tile 231, the new return chore taken out 229 (it never fired). Seeds swap between surviving and collapsing from variant to variant (seed 3: 20 in most, 36 without the stations).
- **Survey** (60 days, seeds 1–16, theft off; alive with the labour board / without):

| seed | with | without | seed | with | without |
|---|---|---|---|---|---|
| 1 | 31 | 33 | 9 | 34 | 29 |
| 2 | 30 | 36 | 10 | 14 | 35 |
| 3 | 12 | 20 | 11 | 6 | 9 |
| 4 | 34 | 36 | 12 | 36 | 26 |
| 5 | 9 | 24 | 13 | 36 | 36 |
| 6 | 35 | 25 | 14 | 34 | 29 |
| 7 | 34 | 36 | 15 | 16 | 26 |
| 8 | 9 | 19 | 16 | 15 | 8 |
| 1–8 | 194 | 229 | 9–16 | 191 | 198 |

- **Tests** (`test_leather.gd`, 5): the chain in the content; the hunter tans two hides in one batch and brings the leather home after 6 days; the shop makes two pairs of shoes from a leather; the hunter bids for bark and the shop for leather; someone else's flail goes back. `test_content.gd` counts the new items, recipes and station; `test_planner.gd` the woodward's bark target; `test_labour.gd`'s woodward's hand may note a skipped bark drop.

### 11b: the woodward's hands and haulers (D34)
- **Built** (`sim/labour.gd`): `Labour.requests` lists a household's tasks, each bidding within what's left of its spare coin: "farm" (11a), "fell" (the woodward with its firewood below half its target and a second axe: one hand, worth a day of firewood at a bundle every 20 minutes) and "haul" (a household with a trip to the other board planned: one hand makes it, worth what buying there saves on its own bid; `Labour.hired_for` keeps its own members from going too). The hire now copies every right the employer holds (the woodward's cutting licence). Hiring moved to the end of the dawn plan, after the trips are planned. `HiredWork` gives "fell" the woodward's job and "haul" the household's `Trip`. The `trade` action trades for the employer when marked `"for"` (bids, pay and collect follow-ups marked too; no shop buys), and `stash` puts away the employer's goods too. Hires are counted by task (`stats["hires_by_task"]`, the sim's Labour line, the survey).
- **Found**:
  - **Hauls are the most hires**: 11–22 hires a seed in 60 days, 4–12 of them hauls, 4–8 farm hands and up to 7 woodward's hands; 6–65f a seed in wages, none owed. A hauler carries what fits (8 of 10 bundles in the test); the rest waits on the other board for the household.
  - **Labour still leans negative**: 453 of 576 alive with it against 507 without (seeds 1–8: 246 against 279; 9–16: 207 against 228), with 7 seeds collapsing against 4; 11a's board gave 449. Twice in the same direction, about one spread apart: for the balance pass (D34).
- **Survey** (60 days, theft off; alive, and with the board the hires, by task, and wages):

| seed | with | without | hires (haul/farm/fell) | wages | seed | with | without | hires (haul/farm/fell) | wages |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 31 | 34 | 15 (6/6/3) | 6 | 9 | 36 | 24 | 16 (12/4/0) | 51 |
| 2 | 30 | 36 | 22 (8/7/7) | 65 | 10 | 34 | 36 | 14 (6/8/0) | 16 |
| 3 | 29 | 31 | 11 (7/4/0) | 22 | 11 | 9 | 35 | 17 (12/5/0) | 20 |
| 4 | 35 | 36 | 12 (5/7/0) | 22 | 12 | 36 | 36 | 15 (9/6/0) | 12 |
| 5 | 36 | 34 | 13 (5/8/0) | 33 | 13 | 23 | 36 | 17 (10/7/0) | 8 |
| 6 | 23 | 36 | 14 (6/8/0) | 22 | 14 | 36 | 27 | 11 (4/7/0) | 10 |
| 7 | 26 | 36 | 12 (5/7/0) | 48 | 15 | 26 | 19 | 20 (12/7/1) | 45 |
| 8 | 36 | 36 | 15 (9/6/0) | 29 | 16 | 7 | 15 | 13 (7/6/0) | 13 |
| 1–8 | 246 | 279 | | | 9–16 | 207 | 228 | | |

- **Tests** (`test_labour.gd`, 2 more): the woodward's hand fells under its licence (the logs the woodward's, no timber theft); a hand makes a town household's trip to the hamlet's board, buying with its coin, bringing home what fits (the rest waiting for it) while none of its own goes. `test_market.gd`'s trip test clears the day's hires so one of the household's own goes.

### 11a: the labour board and the farms' hands (D33)
- **Built** (`sim/labour.gd`, GDD §34): at the dawn plan, after credit, `Labour.clear` settles yesterday's hires and clears each settlement's board. Employers (11a: farms) ask for up to 2 hands when today's sowing, reaping and threshing (6, 9 and 5 minutes a tile or sheaf) is more than their adults' 11-hour day, bidding up to a hand's day of grain within the coin they can spare. Workers (all but one adult of households short of coin or with nothing pressing; not the manor, the reeve, the carter, the inn or a household wanting hands) ask two meals' worth. One wage by §11's rule. A hire gives the worker the employer's rights for the day (handle its goods; use its stations and what it rents: day grants, revoked when it ends). `MarketJobs.HiredWork` (kind "hired") gives the worker the employer's trade job (`TradeJobs.Farmer` with the employer as household), its actions marked `"for"` the employer and with `"hire"`: what's made is the employer's (`JobSystem._finish_work`), takes and inputs are the employer's only, and a barn drop's lord's share is the employer's (`Obligations.lords_share`). The worker's own trade jobs wait (`AISystem.TRADE_KINDS`). `MarketJobs.Wages` (after 17:00, score 66): back to the employer's with its things, paid there (`wage` action); what it can't pay becomes a debt (`Credit.record_debt`). `WorldState.hires` is saved and hashed; the day's board in `stats["labour"]`.
- **Tried and undone**: letting anyone entrusted with an owner's goods use its stations (for the hands); that covered the reeve's and the manor's households for all the lord's stations. The hire now grants the employer's stations by name. (It made no difference to the survey.)
- **Shown**: the inspector's "Hired today" (a person) and "Hands today" / "Working for others today" (a household); the sim's Labour line; the survey's hires and wages; `--no-labour` for both.
- **Found**:
  - **Farm work is rarely short of hands**: a farm reaps its 200–300 tiles in about 2 days and threshes in 2–3 more, with nothing spoiling (seed 1). So hires come at harvest: 1–9 a seed in 60 days.
  - **Wages**: 2–56f a seed in all, none left owed; on average from under 1f to about 9f a hire, depending on how many offer (seed 8's two: 13f and 7f, against a day's food of about 1–2f).
  - **Survival is unclear**: seeds 1–8, 208 alive with the board against 279 without; seeds 9–16, 241 against 228 (449 against 507 of 576; 6 seeds collapse against 4). On seed 8 two hires by day 24 (a hamlet baker reaping for the hamlet farm) and the town collapses on day 40, which it doesn't without them; nobody kept another household's tools and no wage went unpaid. A run is that sensitive to who works when (D34).
- **Survey** (60 days, theft off; alive, and with the board the hires and wages):

| seed | with | without | hires | wages | seed | with | without | hires | wages |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 31 | 34 | 8 | 44 | 9 | 31 | 24 | 6 | 56 |
| 2 | 32 | 36 | 7 | 30 | 10 | 35 | 36 | 8 | 13 |
| 3 | 31 | 31 | 7 | 6 | 11 | 32 | 35 | 6 | 29 |
| 4 | 23 | 36 | 7 | 28 | 12 | 36 | 36 | 5 | 50 |
| 5 | 21 | 34 | 5 | 2 | 13 | 36 | 36 | 9 | 10 |
| 6 | 26 | 36 | 6 | 45 | 14 | 34 | 27 | 6 | 7 |
| 7 | 36 | 36 | 5 | 47 | 15 | 27 | 19 | 9 | 27 |
| 8 | 8 | 36 | 3 | 29 | 16 | 10 | 15 | 1 | 15 |
| 1–8 | 208 | 279 | | | 9–16 | 241 | 228 | | |

- **Tests** (`test_labour.gd`, 7): the one wage (workers left over, employers left wanting, neither); a farm short of hands asks for them within its coin; who offers (short of coin, all but one; not the inn or the reeve; a household of one); a hand reaps for the farm (the sheaves the farm's, no theft) and is paid after 17:00, the day's rights ending and the sickle going back; an unpaid wage becomes a debt; a hand doesn't work their own trade that day; yesterday's hires settle at dawn (the wage owed) and hires survive a save.

### 10b: wants, built and taken out (D30, D32)
- **Built, then reverted**: `HouseholdPlanner.plan_wants` in place of the comforts (the commit "Step 10b: wants in place of the comforts", reverted after D32). The savings target was 4 days of the household's food spending (grain as pottage, half bread for those who buy their food; ×2 for a Greedy head), with dues due in 8 days, dues owed and loans kept aside on top; once savings were met, tools went at 40%; above twice the target, on market days, clothes, meals at the inn, a spare trade tool and a better table.
- **Found**:
  - **Wants cost lives**: 223 of 288 alive, against 279 with the comforts (both with the tools fix). Seeds 5 and 8 collapsed (15 and 7 alive) when the woodward's household starved and firewood ran out.
  - **Neither part alone explains it**: 16 days of food as savings instead of 4 gave 228; keeping tools until 20% gave 242. With wants, households borrowed more: 341 loans on 8 seeds, 3260f lent, 1452f overdue at the end, against 292, 2837f and 1236f with the comforts. The households whose trades pay least spent their buffer and had nothing for a bad stretch.
  - **The tools fix** was found while tracing it (below) and stays.
  - **Tests and Godot's user folder**: two test suites run at once (two checkouts) share the user folder and clash over `test_save`'s files; one at a time, all pass.
- **Survey** (60 days, seeds 1–8, theft off; alive):

| seed | comforts + fix (kept) | wants + fix | wants, 16 days' savings | wants, tools at 20% |
|---|---|---|---|---|
| 1 | 34 | 29 | 32 | 31 |
| 2 | 36 | 35 | 35 | 34 |
| 3 | 31 | 33 | 9 | 27 |
| 4 | 36 | 36 | 36 | 36 |
| 5 | 34 | 15 | 24 | 22 |
| 6 | 36 | 32 | 36 | 36 |
| 7 | 36 | 36 | 36 | 35 |
| 8 | 36 | 7 | 20 | 21 |
| all | 279 | 223 | 228 | 242 |

### Fix: tools and coin left in someone's hands
- **Found while building 10b**: on seed 4, Agnes Woodward collected the axe from its repair, but her job was cut short before she put it away. Tools are fetched from home, so Ralph, who could fell, never found it; Agnes can't fell (a log needs 40 kg of room, she has 38). Firewood stopped, the household starved on days 29–30 and firewood ran out for everyone.
- **Built**: `HouseholdJobs.PutAway` (score 2, just above resting): someone with nothing else to do, in their own settlement by day, takes the household's tools and coin home (tools by stack, the rest by `stash`).
- **Survey** (60 days, seeds 1–8, theft off, on 10a and D31): 279 of 288 alive (259 without it): 34, 36, 31, 36, 34, 36, 36, 36.
- **Tests** (`test_ai.gd`, 1): an idle person with the woodward's axe and coin puts them away, and the woodward can fetch the axe from home.

### D31: lenders need +10
- `Credit.MIN_OPINION` is 10 (it was §C3's 20, at which no loan was ever made). The alms tests in `test_planner.gd` and `test_services.gd` now have every neighbour think less of the household, since a trusted household borrows before it asks for alms. The survey at +10 is 10a's: 259 of 288 alive, 308 loans.

### 10a: credit between neighbours (D29)
- **Built** (`sim/credit.gd`, GDD §C3): at the dawn plan, a household short of coin for urgent food or fuel (urgency 0.5 or more) or its trade's inputs borrows from the other households of its settlement whose head thinks +20 or better of its head (`Credit.min_opinion`), the one with the most to spare first. A lender spares its coin at home beyond its savings target, its own bids and its dues. At most 8d owed in all. The coin is set aside at the lender's home as the borrower's, the borrower plans its bids again with it, and someone fetches it (`MarketJobs.Borrow`, score 69, before alms at 68 and paying deals at 65). Repaid from coin left after the day's bids and owed dues, oldest first, never the day it was lent (`MarketJobs.Repay`, score 63; the `repay` action). Due in 4 days; each overdue day the lender's head thinks 10 worse of the borrower's. Loans are kept in `WorldState.loans` (saved and hashed). Coin lent and waiting counts as the household's for its plan, its alms and the theft rule. The planner's `_orders` now reports `short_f` (coin short of what it needs) and `left_f` (coin left after its bids).
- **Shown**: the household inspector's Credit line (owes, is owed, waiting at the lender's); the sim's Credit line; the survey's loans, lent, repaid and overdue. `--credit-opinion=N` for the sim and the survey.
- **Found**:
  - **At +20 nobody lends.** Opinions between neighbours stay near their starting +10: a fair trade adds 1 and the daily drift takes 1 back, so only a pair trading more than once a day climbs. On seed 1 every possible lender stood at +10 or +11 toward those short of coin, and in 60 days on 8 seeds not one loan was made (D31).
  - **At +10, credit saves lives**: 259 alive against 229. Seed 5's firewood famine keeps 34 of 36 (4 without), seed 4 36 (25).
  - **Who lends and who borrows**: coin goes from the shop (Mercer), the inn (Tavener), the carter and the hunter to the town farmers, the smith and the bakers. By day 60 about five of them are at the 8d limit and overdue (144–163f overdue on every seed): their trades don't pay, so credit delays rather than fixes it. That's for the balance pass.
  - **Seed 6 does worse at +10** (18, against 30): the woodward's household, with no loans at all, loses its firewood (likely a fire) on day 26 and starves on day 34 with grain and 74f at home, since its planner never counts it short of fuel; firewood runs out everywhere a year earlier than without credit. The trajectories differ, the cause doesn't: a balance-pass item.
- **Survey** (60 days, seeds 1–8, theft off; alive at +20 and at +10; at +10 the loans, coin lent, repaid and overdue at the end):

| seed | +20 | +10 | loans | lent | repaid | overdue |
|---|---|---|---|---|---|---|
| 1 | 30 | 34 | 59 | 475 | 279 | 156 |
| 2 | 34 | 36 | 36 | 285 | 128 | 156 |
| 3 | 35 | 36 | 40 | 379 | 171 | 159 |
| 4 | 25 | 36 | 36 | 356 | 201 | 155 |
| 5 | 4 | 34 | 22 | 254 | 108 | 144 |
| 6 | 30 | 18 | 47 | 505 | 357 | 148 |
| 7 | 36 | 35 | 19 | 214 | 56 | 158 |
| 8 | 35 | 30 | 49 | 388 | 158 | 163 |
| all | 229 | 259 | 308 | 2856 | 1458 | 1239 |

- **Prices** at +10: grain mostly 0.30–1.20 on both boards (seed 3 reaches 2.67 in the hamlet and 1.72 in town); town bread at its 4.40 cap only on seed 6.
- **Tests** (`test_credit.gd`, 7; `test_inspector.gd`, 1): borrowing when short and trusted (and not at +10), the coin set aside and bids planned with it; credit before alms; fetching the coin; repaying from spare coin, never the same day; an overdue day costs 10 and ends the lending; the 8d limit and the lender's savings; loans survive a save; the household inspector shows loans.

### D28: theft switched off; content before the balance pass
- **Built**: `WorldState.npc_theft` (saved and hashed; off in a new world, and in saves from before it), checked first by `Theft.wants_to_steal`. The console's `theft [on|off]`; `--theft` for `headless_sim.gd` and the survey (it replaces the survey's `--no-theft`). The rest of 9a and 9b stays as it was: alms through the day, the crime records and reports.
- **Survey** (60 days, seeds 1–8, theft off): 229 of 288 alive (seeds 30, 34, 35, 25, 4, 30, 36, 35); 9a's run with theft off gave 230. The first deaths (the survey lists six a seed): bakers 8, farmers 8, the inn 3, the manor 3, smiths 3, the woodward's 2, the hunter 1; the earliest on day 24 (seed 1). Seed 5 falls to 4 of 36 once firewood runs out.
- **Tests** (2 more): theft switched off stops even a desperate thief, is off in a new world and is kept in a save; the console's switch.

### 9b: reports to the lord's officers
- **Built** (`sim/law.gd`, GDD §37): every crime is kept in `WorldState.crimes` (saved and hashed; the record has who saw it, the owner wronged, whether and to whom it was reported). `WorldState.record_crime` goes through `Law.record`. Each theft (food, the lord's deer or trees, a harvest; not arson) turns its witnesses against the thief at once: −15, or −40 for one who was robbed (moved from 9a's `Theft` and now for every kind of theft). A witness outside the criminal's household reports to the reeve, the steward or the lord on meeting one: both awake, within 4 tiles, nothing between them; checked every 10 ticks by the `Law` system (after fire). An officer who sees a crime knows at once. Once reported: the criminal's reputation with the Barony falls by its `crime_reputation` (theft −10, poaching −15, timber −10, any other −10), and those robbed who didn't see it think 40 worse of the thief. `WorldState.unreported` lists the crimes still to tell (worked out again on loading).
- **Shown**: the inspector's crimes say whether and to whom each was reported, and the faction panel counts crimes reported and waiting; the sim's crime line and the survey count reports. A save from before 9b loads with a warning (no state for the law system) and no crimes.
- **Found**:
  - **Nearly every seen theft is reported** (312 of 332, 94%): the settlements are small, and the steward and the reeve are about.
  - **Names fall fast in a famine**: on seed 5, 11 people end Hated (−90 to −100) with the Barony, 8 of them dead by day 60; the reeve himself stole 19 times and ends Hostile (−40): an officer's own crimes go to the other officers. Up to 14 people won't trade with a repeat thief (opinion −40 or worse), and a shop that won't serve them leaves them no way to buy, so they steal again. On seed 4 the worst are the Bonds, town farmers with grain and no firewood: −60 to −90.
  - **Survival**: 268 alive, within the noise of 9a's 265 (opinions shift a few prices and refusals).
- **Survey** (60 days, seeds 1–8; alive, alms given, food thefts seen/all, reported):

| seed | alive | alms | thefts | reported |
|---|---|---|---|---|
| 1 | 34 | 45 | 23/30 | 22 |
| 2 | 36 | 26 | 11/13 | 10 |
| 3 | 36 | 44 | 6/6 | 6 |
| 4 | 33 | 50 | 43/50 | 43 |
| 5 | 26 | 47 | 201/212 | 186 |
| 6 | 31 | 71 | 33/44 | 32 |
| 7 | 36 | 54 | 8/10 | 8 |
| 8 | 36 | 59 | 7/9 | 5 |
| all | 268 | | 332/374 | 312 |

- **Tests** (`test_law.gd`, 8): a witness's opinion at once and nothing more until the report; the report on meeting the reeve (not at 6 tiles), its reputation and the robbed learning, once only; meeting needs both awake and no wall; an officer who sees it; the thief's household never reports; poaching −15 and the lord learns; arson is reported but isn't theft; crimes and reports survive a save.

### 9a: the NPC food theft rule
- **Built** (`sim/theft.gd`, GDD §17, §37): someone at Hunger 15 or less (`Pawn.theft_threshold`) whose household has no food it can eat now (ready food, or grain and raw meat if it can cook; food bought but not yet home counts), no alms to ask for today, and too little free coin for the cheapest meal for sale in its settlement steals a day's food for the household (2 meals a member, ready food first, then grain if it can cook). It goes to the place in its settlement with the most of that food (a home or a station pile; the nearest of equals), takes it if it believes nobody outside its household sees it (anyone awake it can see), or anyway at Hunger 5, and carries it home, where it becomes the household's. A watched thief tries again an hour later. Thieves light no torch and put out one they carry.
- **The record**: one crime per owner robbed, with the place, the goods and who really saw it (`WorldState.record_crime` now takes details and returns the record). Each witness outside the thief's household thinks 15 worse of the thief, one of the household robbed 40 worse. The inspector shows a theft's goods and victim. Dev counters: `stats["thefts"]`, `["thefts_seen"]`, `["alms"]`.
- **The job**: `NeedsJobs.Steal` (score 95, after Eat); "steal" can interrupt work as eating can; the `steal` action in `JobSystem`.
- **Alms through the day**: `HouseholdPlanner.alms_due` asks for alms as soon as a household runs short, not only at the dawn plan, so alms come before theft (GDD §10's order). The Alms job and `give_alms` use it.
- **Found**:
  - **Nearest first was wrong**: taking from the nearest place sent starving neighbours to steal the same one or two portions of pottage back and forth (Akerman and Bond 11 times on seed 4's day 44); seeds 4 and 5 had 320 and 342 thefts and the total was 243. Going where the most food is sends thieves to the inn, the manor, the shops and the carter's bread: 6–48 thefts a seed, 214 on seed 5's collapse, 265 alive.
  - **Theft spreads food in a famine; it doesn't cause one**: with the rule off (`--no-theft`), 230 alive, and seed 5 falls to 4 of 36.
  - **The collapses are a firewood collapse**: on seed 4 by day 42 no household had fuel and the woodward's had 1–5f, so farm households with 170–350 meals of grain couldn't cook and stole ready food. The baseline has the same on seeds 5 and 8. For the balance pass.
  - **Most thefts are seen** (331 of 374, about 9 in 10): they happen by day, at the inn and the shops, by people desperate enough to steal while watched.
- **Survey** (60 days, seeds 1–8; alive, alms given, thefts seen/all):

| seed | before 9a | 9a, theft off | 9a, nearest | 9a (built) | alms | thefts |
|---|---|---|---|---|---|---|
| 1 | 23 | 30 | 34 | 34 | 45 | 23/30 |
| 2 | 36 | 34 | 35 | 36 | 26 | 11/13 |
| 3 | 32 | 36 | 36 | 36 | 44 | 6/6 |
| 4 | 31 | 25 | 22 | 32 | 49 | 41/48 |
| 5 | 23 | 4 | 18 | 24 | 48 | 202/214 |
| 6 | 28 | 30 | 28 | 31 | 71 | 33/44 |
| 7 | 36 | 36 | 34 | 36 | 54 | 8/10 |
| 8 | 31 | 35 | 36 | 36 | 59 | 7/9 |
| all | 240 | 230 | 243 | 265 | | |

- **Deaths** (9a as built, 23 in all): bakers 6, smiths 6, the woodward's household 4, the shop 2, farmers 2, the carter 1, the inn 1, the hunter 1; the first on days 39–46.
- **Prices**: grain stays 0.30–1.33 on both boards; town bread reaches its 4.40 cap only on the two seeds whose firewood ran out.
- **Tests** (`test_theft.gd`, 8): the rule's four conditions (and grain that can't be cooked is no meal), alms before theft after dawn, a day's food stolen unseen and carried home with the crime recorded and the ledger clean, the bigger store over a neighbour's last meal, a watched thief waits until desperate and the witness's opinion falls, the household isn't a watcher, a thief keeps to the dark, the threshold saved.

### Review fixes (PR #7)
- **`tp` indoors**: the outdoor pathfinder counts buildings as solid, so teleporting to a household or to someone indoors always failed. People can now be put on any floor tile inside a building (`DevConsole.can_stand`), and "this" as a place is a household's home tile or a building's door.
- **The cart**: teleporting a carter driving on the road is refused before anything changes (it used to take them off and leave the cart driving on with nobody). A passenger gets off where the cart is.
- **`set <who> health 0`** kills as `kill` does (cause "dev"; it used to be "starvation" on the next tick), and `set` refuses the dead.
- **Keys**: while the console is open, typing goes to it even after a click elsewhere (an inspector link took the keyboard, and digits, Space and Backspace reached the game); only the F keys reach the game. With the dashboard open, Esc closes it and Backspace does nothing (they acted on the inspector behind it). The help reads "F9: go back to the snapshot".
- **`advance`** runs on the game's thread, about 3 s a day: it now takes up to 10 days (was 60, a few minutes' wait); longer runs belong to the headless sim.
- **The dashboard**: its charts redraw after each new sample by the sample's day (they froze once the 120-day history was full); a household's coin change is between midnights over the same closed days as the goods' flows (it was a day short). The inspector's "On that tile" list clears once a link leads off the tile.
- **Left as it is**: a save made before 8d, loaded mid-day, has no record of where that day's flows happened, so the dashboard's "today" undercounts until midnight.
- **Tests** (`test_console.gd`, 2 more): teleporting into a house and someone indoors, the driver on the road refused with the world unchanged, a passenger let off; `set` health 0 and the dead; `advance` capped at 10 days.

### 8d: the economy dashboard
- **Code**: `dev/economy_stats.gd` (`EconomyStats`: the nightly sample, the series, flows by settlement, the report table); `dev/dashboard_panel.gd` and `dev/dashboard_chart.gd` (the panel and its line charts). F6 or the console's `dashboard [hamlet|town]`.
- **Where the numbers come from**:
  - **Samples**: at each midnight `WorldState.economy_history` gets one sample per settlement: who's alive, its goods (everything its households, their people and their stations hold, and its ground), each household's coin; and the lord's coin. 120 days kept; saved, not hashed.
  - **Flows by settlement**: beside each ledger record, `Ledger.note_place` notes the settlement whose goods it happened in (`WorldState.settlement_of_inventory`: a person's or household's own settlement, a station's household's or where it stands, the ground's, the cart's and the deer's by where they are; `settlement_at` takes the nearer of the two). Each closed day keeps its "places" beside its "flows". Saved, not hashed.
  - **Prices**: the boards' own history.
- **The panel**: four charts per settlement (the board's grain, bread and firewood prices; the living; the households' coin; food in store in days at 2 meals a day, seed corn included) and a table: goods in stock, made, used and lost over the last 7 days, and the board price; each household's coin with its change over the week; the lord's coffer; the dead. Hover for a day's values.
- **Charts**: one y-axis from zero; at most three series, in the first three colours of a palette validated for colour blindness and contrast on the panel's surface (`#1a1a19`: blue, orange, aqua; all pairs pass); a legend and end values with two or more series; text in neutral ink.
- **Seen in seed 1 over 8 days**: the hamlet's grain falls 1.20 to 0.47f as the harvest comes in and its food dips to about 11 days before it; the town's firewood climbs from 0.25 to its 1.00f cap and its bread to 1.52f; the Mercers gain 101f in the week, the Smiths lose 41f.
- **Cost**: the 16-day twin run takes 50 s, as before.
- **Tests** (`test_economy.gd`, 3): every ledger event lands in one known settlement, and the settlements' flows add up to the ledger's, every day; the samples add up to the world (people, and every item held); the report, and reading it changes nothing; the samples and today's flows by place survive a save.

### 8c: the map overlays
- **Code**: `dev/map_overlay.gd` (`MapOverlay.colors`: each tile's colour in a mode over an area, from the world, changing nothing; the legends); `dev/overlays.gd` paints them: each chunk on view into a 32x32 image (a pixel a tile) drawn skewed onto the diamond grid, repainted in turn within 8 ms a frame and again every half second; routes and reputation markers drawn over the top. The overlays moved to a canvas layer of their own above the night's tint. F4 steps through them, the console has `overlay <mode>`, `--overlay=mode` starts with one; the HUD shows a legend.
- **The modes**:
  - **Fertility**: Phase 1 has no soil fertility of its own (the GDD names "fertile plains" only), so this shows what the land gives: fields ploughed, growing (deeper as they grow), ripe, and red as a dry spell takes yield; the forest's trees, saplings and deadwood.
  - **Ownership**: buildings, stations, fields (their holders) and the forest (the lord's), a colour per owner; the legend names the owners on view.
  - **Fire**: burning (by intensity), burned out, soaked, and how readily everything else would burn.
  - **Light**: light added by hearths, ovens, forges, fires and torches; the blue where it's too dark to work well (below 0.3).
  - **Paths**: what can't be walked (water, walls), roads, rough ground (fields, forest), and the rest of every walk and the cart's route.
  - **Reputation**: a marker on each person, red to green by their standing with their own faction.
  - Provinces and the level of detail come with the phases that bring them.
- **Cost**: 1-5 ms a chunk (fire is the dearest); a round over the 14 chunks on view at zoom 0.25 is about 70 ms, spread over frames.
- **Tests** (`test_overlays.gd`, 5): every mode paints only its area, shows something round the hamlet, has a legend and changes nothing; ownership (homes, fields, the forest, colours stable and distinct); fertility through a crop's life and a dry spell; fire, light (lit hearths at night, the dark outside) and paths (water, walls, road); the console's `overlay`.

### 8b: the console, and D23
- **Code**: `dev/console.gd` (`DevConsole.run`: one typed line in, `{"ok", "text", "ui"}` out, so every command is tested headless); `dev/console_panel.gd` (the panel: ` opens and closes it, Enter runs, Up and Down for earlier commands, Esc closes; the camera's keys are off while it's open). `--console="a;b"` runs commands at the start (and opens the panel).
- **Commands**: time (`advance N[m|h|d]` up to 60 days, `until hh:mm`, `pause`, `speed`); people and places (`tp`, `look`, `follow`, `inspect`); the world (`rep`, `fire`, `fire out`, `drought`, `spawn`, `kill`, `heal`, `set` hunger, rest or health); `hash`; `help`.
- **Through the world's own rules**: spawned goods are created through the ledger with the cause `dev_spawn` (the ledger stays clean); fires start through `FireSystem.ignite` with the cause "dev"; teleporting stops the person's job (`JobSystem.abort`), goes indoors or out, and refuses water and a carter driving on the road; a drought (`Weather.drought_until`, saved with the weather) makes each day's draws as usual and then takes the rain away, so the wind and moon go on as they would have; the dry spell starts at once. Every command that changes the world is recorded as an event (`{"type": "dev"}`) and counted (`stats.dev_commands`, shown on the HUD).
- **D23** (answered a): tools, clothing and weapons record where they came from when they're created (`ItemStack.made`: the cause, the day, the maker and the tile; saved with the stack, only on durable goods). The inspector shows it on the stack ("Made: forge knives by Walter Smith at the forge on day 2", or "the starting stock"); bulk goods point to their item's ledger history. GDD §28.
- **Tests** (`test_console.gd`, 8; `test_inspector.gd`, 1 more): time; the view commands change nothing; spawning through the ledger (clean at midnight too); teleporting; reputation, kill, heal and needs; fire and putting it out; the drought (no rain for 10 days, saved, the other draws unchanged); finding people and places; a durable item's maker.

### 8a: the inspector
- **Code**: `dev/inspector.gd` (`Inspector`: the text, with links, for any reference: "pawn:12", "household:3", "building:5", "station:9", "animal:4", "cart:1", "tile:x,y", "settlement:hamlet", "faction:barony_of_hale", "item:grain", "stack:123"); `dev/inspector_panel.gd` (the panel on the right: left click, links, Backspace back, Esc closes, rebuilt 4 times a second); `dev/describe.gd` (the hover text, moved out of `main.gd` so both use it); `AISystem.offers` and `AISystem.claims_and_sites` (shared with the AI's own choosing). `--inspect=x,y` or `--inspect=pawn:12` opens it on start (for screenshots); a yellow outline marks what's inspected.
- **What it shows**:
  - **A person**: needs, attributes, skills with xp, traits, what they carry and wear (each stack a link), the action queue, every job giver's answer as the AI would score it now (best first; `>` is what it would pick; the givers that offer nothing; any cooling down after a failure), opinions, reputation, what they own and claim, the rights they hold (by grant: to them, their household, their settlement's residents, their faction, everyone) and their crimes.
  - **A household**: members, coin, places (buildings, stations, the cart), stores, shop, plan, dues, the boards it knows, what it owns and its grants.
  - **Buildings, stations, the cart, animals, tiles**: owner, what's inside or on it, fuel and batch, the pile; a tile's terrain, light, fire state, tree, deadwood, field and ground.
  - **A settlement**: households with their living members and coin, the population, the board. **The faction**: leader, coin, subjects, what it owns and the grants it issued.
  - **An item type**: its definition, the recipes making and using it, board prices, where all of it is now (by holder) and the ledger's record (all time; made, used and lost by cause today and over the last 7 days). **A stack**: owner, quality, durability, freshness, worth, holder.
- **Inspecting changes nothing**: the AI's scores come from the same job givers, which neither draw random numbers nor change the world (checked: a world inspected all over every hour for 30 hours hashes the same as its twin).
- **Tests** (`test_inspector.gd`, 5): every kind of thing opens with its sections; a crawl of 400 references from the settlements and the faction finds no broken link and reaches every kind; the AI breakdown's first entry is what `AISystem.choose` picks, for everyone; inspecting changes nothing; a tile's targets come most specific first.
- **Not yet**: an item's production history beyond the ledger's record by type (D23).

### Review fixes (PR #6)
- **The save file**: Godot's compressed files write out only when closed, and close() reports nothing, so a full disk could leave a cut-short save that then replaced the good one. Saves now go through `SaveManager._pack`: a 4-byte mark, the data's size and its compressed size, then the zstd data, written to the temporary file and read back byte for byte before it's moved into place. A file cut short won't load ("not a whole save"); a save that can't be written leaves the old one as it was. (Reading back through Godot's compressed reader was tried first: a cut file still decoded, sometimes from stale memory.) Saves in the first format (Godot's compressed file) are still read when they can be.
- **A save `--continue` can't load is kept**: the game starts a new world with the autosave off (through F9 too), instead of writing the new world over it.
- **The map fingerprint**: the header holds a hash of the map generation (the plan's stream, forest edge, road and sites, and the generated ground of 6 chunks); a save from different map code loads with a warning, as D19 does for content.
- **Missing content refuses the load**: a save holding an item, workstation, building, animal or recipe the content no longer has won't load, and the message names what's missing (`WorldState.missing_content`), instead of failing on null later.
- **Systems**: `from_save_state` takes a `setup` callable for systems beyond the game's own (the headless sim's tile churn), and the load warns about a saved system the world doesn't run or one the save has nothing for. TileChurnSystem got its `set_state`; `--churn --reload` now runs clean.
- **The game**: the HUD keeps a Loading line for a failed or warning load (the success note used to overwrite it); F9 loads the snapshot before reloading the scene, so a bad snapshot leaves the world running; quitting right after F9 saves the snapshot's world; F9 keeps the pause as it was; `--advance-hours` works with `--continue`.
- **Tools**: each `--reload` run uses its own file (seed and process id) and removes it; the survey's "ready each winter" column moved to the end of the table.
- **Tests** (`test_save.gd`, 5 more): a cut-short file and an unwritable save; a save in the first format; the churn system through `setup`, and the warning without it; the map warning; the refusal of unknown content.

### 7c: the starting state
- **Starting state checked against GDD §26** (`test_village.gd`): every holder's goods row by row (before the people arrive: their first plans can already strike deals), the lord's grain, working fund and coffer, the seed for every field tile, the buckets; day 1 is 06:00 in spring with the fields ploughed and unsown; last year's grain and smoked venison aged through the winter; everyone dressed, every household with its trade's tools; the food check.
- **The food check, corrected in the GDD**: the hamlet has about 370 meals in store (and the lord's 20 kg) against about 200 needed before the harvest; the town about 800 against about 540 (the GDD said 360 and 720).
- **Found**: the households' first plans, before the first dawn, already trade (seed 1: the hamlet baker buys 10 firewood from the woodward) and the steward hands the manor's household 110f of the lord's coin. Noted in the GDD.
- **The planner check** (GDD §42; `HouseholdPlanner.winter_readiness`): at the start of each winter, has each household kept its seed and got its winter's fuel in stock (its stores, fuel bought and waiting, its hearths; against its hearths' burning to the end of winter, without the 10% margin)? The headless sim prints it each winter and at the end; the survey prints it per seed and a "ready each winter" column.
- **Results** (survey, 60 days, seeds 1–8; unchanged otherwise: 23, 36, 32, 31, 23, 28, 36, 31 alive, 240, ledgers clean):
  - Seed kept in 30 of 32 farm-winters (Croft 73 of 75 kg once, Bond 28 of 50 kg once).
  - Households ready each winter: 6/14 10/11 7/11 5/10; 13/14 8/14 10/14 9/14; 13/14 10/14 8/13 7/13; 10/14 9/14 8/13 8/12; 8/14 11/14 0/10 0/8; 6/14 9/14 7/12 7/11; 11/14 9/14 9/14 9/14; 11/14 9/14 5/14 0/12.
  - The town households are short almost every winter: the farm households (Akerman, Bond, Wheeler: often 0–8 of 20), the smith and the town baker; sometimes the manor (6–26 of 40), shop, inn and carter. The hamlet is short only in the two regional collapses (seed 5 year 3, seed 8 year 4: no household ready). See D22.

### 7b: the save in the game and dev snapshots (D20)
- **Autosave** (`main.gd`): the world goes to its seed's slot (`SaveManager.slot_path`: `user://saves/world-<seed>/autosave.save`) when the game quits, however it quits, and every 10 real minutes (`SaveManager.AUTOSAVE_SECONDS`), unless nothing has happened since the last save. Off for screenshot runs, `--empty` and `--no-save`.
- **`--continue`** goes on with the slot's world; a plain start makes a new world, which replaces the slot at its first autosave. A save that can't be loaded starts a new world and says why on the HUD.
- **Dev snapshots**: F5 keeps the world's save in memory; F9 reloads the scene around it, keeping the camera, zoom and pause.
- **HUD**: a Save line (autosave on or off, the snapshot, the last save or load and any warning); the help lists F3, F5 and F9.
- **Checked in the game** (Linux, xvfb): a run with `--advance-hours=3` wrote a 58 KB save on quit; `--continue` went on from 09:02 on day 1 with 36 living; a scripted F5, 3,000 ticks on, then F9 came back to the snapshot's tick with the same state hash.

### 7a: saving and loading
- **Code**: `save/save_manager.gd` (`SaveManager`); `WorldState.get_save_state` / `from_save_state`; a `from_state` or `set_state` beside every `get_state` (pawns, households, inventories, stations, buildings, animals, the cart, factions, the market, ownership, services, the ledger, the map, the systems).
- **A save**: a header (format, version, content hash, seed, tick, date, alive count), then the world's whole state: the hashed state plus the dev records (the ledger's daily flows, the daily hashes, dev counters, AI job statistics). The map is generated again from the seed and only changed tiles are stored (none change in a normal run yet). Godot's own variant encoding, so ints, floats to the last bit, vectors and the order of every dictionary come back exactly. zstd-compressed, written to a temporary file and moved into place (a finished temporary file is read if the move didn't happen).
- **Checks**: a newer version or something that isn't a save won't load; different content loads with a warning (D19).
- **Fixes on the way**: the cart's route (`path`) and stops weren't in its state: now hashed and saved (daily hashes change from this build; behaviour doesn't).
- **Tests** (`test_save.gd`, 7): a round trip mid-afternoon gives the same hash and re-saves to the same bytes; a loaded world runs on for a day and a half with the same daily hashes; the file round trip with its header; only changed tiles saved; no object references anywhere in the state; refusals; the content warning.
- **The headless sim's `--reload`**: saves to a file and loads back halfway through every day, then goes on with the loaded world; with `--twin` the twin runs unsaved.
- **Results**: 60 days on seed 2, saved and reloaded every day: twin ok on all 60 days, ledger clean, 36 of 36 alive (the same as without saving). 16 days on seed 1: the same, 36/36. Saves are 60–90 KB and take about 25 ms to write and 22 ms to load.

### Review fixes (PR #5)
- **Prices**: a household with nobody left alive no longer marks its goods down (`mark_down_unsold`). A dead woodward's firewood used to drag the board's reference down 10% a day to the floor.
- **The hunter**: venison butchered while the smokehouse is still smoking waits at the block for it; only what's short of a load goes home to roast. Before, a second deer killed within the 6 hours went home whole (15 kg) and mostly spoiled as roast.
- **Bucket lines**: places are counted per line (per well), not across the map; a borrowed bucket goes back to the well whose bucket it is, not the nearest.
- **Burned-out tiles** are forgotten once they can burn again (4 days), so `world.burnt` no longer grows forever.
- **Batches of several loads** are as good as their worst load (no effect yet: smoked venison has no quality).
- **Results** (survey, 60 days, seeds 1–8): 23, 36, 32, 31, 23, 28, 36, 31 alive: 240 (before the fixes: 240). Ledgers clean on every seed. First deaths days 24–45, still broke producers (the town smiths and bakers). Town grain 0.30–1.60f, town bread 0.38–4.40f, town firewood 0.25–1.00f; hamlet grain 0.30–1.20f, firewood 0.11–0.25f. 16 days: 36/36, clean twin.

### 6e2: the alarm and bucket lines
- **Code**: `FireSystem` and `ai/job_givers/fire_jobs.gd`.
- **Alarm** (`raise_alarms`, `world.alarms`): anyone awake who sees a fire (a burning building from inside, or from outdoors with a clear line to its door or within 3 tiles) raises it; everyone within 30 tiles hears it and sleepers wake; it lasts while anything within 30 tiles of it burns. `AISystem._should_interrupt` drops other work for it (adults).
- **Bucket line** (`Fight` at 98, the `bucket_line` action): adults 14–54 (`fights`); each takes a bucket (the household's unless that home is burning, else one of the line's well's) and stands in the line from the well nearest the fire (`line_well`) to its head (`fire_to_fight`, `stand_by`), every 2 tiles back (`line_spot`). Each bucket brings water every `8 + 2 × length` ticks (`line_ticks`: 30 s to haul it up, 7 s a tile there and back), thrown by `line_throw` on the weakest burning tile within 6 tiles of the head (`HEAD_RANGE`) reachable from outdoors: −0.25 intensity (water created and consumed through the ledger, "firefighting"). No line over 40 tiles. Children and the old keep clear. `ReturnBucket` (55) takes well buckets back; `_thank` +5 opinion once a fire.
- **Soaked** (`world.soaked`, in the hash): a tile put out with water has flammability 0.1 for an hour, so the fire beside it doesn't relight it at once. Without this the line only chased re-lit tiles.
- **Fixes found on the way**: fire jobs never stop for a torch (the town bakers on seed 1 walked to their burning hearth to light one); an interrupt that picks the same kind of job leaves it running (starving people restarted their escape every round); a household without a bucket draws water with one of the well's and leaves it there (`HouseholdJobs.Water`; no recipe makes buckets, so a household whose bucket burned could never cook again: this was most of the fires' cost).
- **`throw_water`** (a bucket of water in hand, within 2 tiles) stays for the player in 1b.
- **Results** (60 days, 8 seeds, with the hunter's well buckets): 23, 36, 32, 31, 23, 28, 36, 31 alive: 240 (without them: 243; with fires off: 248, the part 3 numbers exactly; 6e1 without firefighting: 132). 46 fires (2–8 a run), 11 burned a household's building (6e1: 35 of 37; the hunter's homestead now never burns, was 4 of 8), 0 killed by fire, 5 deaths in a household after its home burned (6e1: 75), about 2,000 buckets thrown. The woodward's cottage burns most often and its fires take 190–350 firewood with them. Day 60 prices: town grain 0.30–0.60f, town bread 0.57–4.40f, town firewood at its 1.00f cap on every seed; hamlet grain 0.30–0.39f, firewood 0.11f. 16 days: 36/36, 3 fires, 2 cottages burned (Woodwards, Smiths), clean twin.
- **Spark rate**: half the rate (0.01%/h, measured before the bucket fix) gave 24 fires and 178 alive against 185 at the full rate on the same build: the run-to-run swing is bigger than the rate's effect.

### 6e1: fire (no firefighting yet)
- **Built**: `sim/fire_system.gd` (`FireSystem`, a step every 10 ticks): `world.fires` (tile → kind, intensity, fuel), `world.burnt` (tile → day burned out), `world.dropped_torches`, `Building.burned`. Flammability by kind (thatch 0.9 for any thatched building, straw 1.0, grain in the open 0.5, grass/meadow/pasture/standing wheat/forest floor 0.6 dry or 0.1 wet, trees burn 60 min); spread `fl × intensity × wind bias × (1 − wetness) × 0.06` to 8 neighbors; rain −0.25 intensity a step; burn-out destroys goods (not coin or metal) through the ledger ("fire"), crops, trees, deadwood; 60% burned → building burned; people on a burning tile lose 3 × intensity health a step. Starts: hearth/oven/forge sparks 0.02%/h (×3 dry spell, ×(1 + wind)), lightning strikes, dropped torches (on collapse or death; 25% a minute), the `set_alight` action (arson crime on others' buildings or fields). Burning tiles light 4 tiles (`Light.sources`). Keeping clear: `ai/job_givers/fire_jobs.gd` (`Escape` at 200 interrupts anything, sleep included, when on/beside a fire or inside a burning building; `KeepAway` at 95 while the home burns). Dev view: flames, charred tiles and buildings, hover readout; the headless sim prints each fire's start and a fire summary.
- **Results** (60 days, 8 seeds, no firefighting): 22, 24, 12, 9, 19, 15, 28, 3 alive: 132 (part 3: 248). 3–6 fires a run, all hearth sparks; each burns a thatched house down in about 15 minutes, with its stores; none spread past its building (dirt yards); nobody died in a fire, but the lost stores starve households later. No lightning or torch fires happened. 16 days: 36/36, one house fire (the Carters' on day 14).

### Part 3: darkness and NPC torches
- **Built**: work begun below light 0.3 takes 1.5× as long and loses 0.05 of quality value (`WorkRules.DARK_*`, in `JobSystem._work`; the action keeps `"dark"`); households keep 2 torches (`HouseholdJobs.Torches`, score 48, make_torches at the lit hearth, not when fuel-rationing); `AISystem.with_torch` lights one at the home hearth before a job that leaves home while the sky is below 0.3, keeps it for the next trip, and douses it before bed or once it's light. Dev counters in `WorldState.stats` (not hashed); the headless sim prints dark work rounds and torches lit.
- **Results** (60 days, 8 seeds): 33, 34, 30, 16, 32, 31, 36, 36 alive: 248 (2f: 239). The hunter lives on all 8. About 400–620 rounds of work begun in the dark and 530–920 torches lit per run (about 9 bundles of firewood a day across the region). 16 days: 36/36, 302 torches, 81 dark rounds.

### Follow-up part 2f: a stand of trees by Hale Market
- **Built** (D14, option a): a stand of 100 trees in the forest north of Hale Market (`StartingVillage.TOWN_STAND`, thinning out as exp(-d/30) around a spot 12 tiles inside the forest edge above the square), so townsfolk have deadwood near home; 350 trees in all.
- **Results** (60 days, 8 seeds): 32, 19, 36, 32, 31, 22, 34, 33 alive: 239 (2e: 212). Seed 3 keeps all 36. First deaths come at days 35–59, mostly the bakers' households (Baxter in the hamlet, Pistor in town), broke. Town firewood still ends at its cap (1.00f) on every seed; the stand helps through gathering, not the price.

### Follow-up part 2e: fields back halfway, comforts and a better table
- **Built** (D13, option c): fields back halfway (hamlet 300 tiles, town 600 in strips of 200; seed 75 and 150 kg); comforts spend half the spare coin (`COMFORT_SHARE` 0.5, was 0.25) and what clothes, inn meals and the tool don't use goes on a better table (`TABLE_DAYS` 2: smoked venison if a shop in the settlement has it, else bread; not for the hunter or bakers).
- **Results** (60 days, 8 seeds): 32, 34, 27, 26, 14, 27, 21, 31 alive: 212 (2d: 194; 2c: 210). The hunter lives on 7 of 8.
- **Left**: a town farm household (the Bonds, on 6 of 8) dies first, around days 31–50, broke and **with grain in the barn** (seed 8: 165 kg) but **no firewood**: its grain won't sell even at the floor price, and town firewood costs 3–4× base. Forest near the town is sparse (trees thin out with distance from the woodward's yard), so there's little deadwood to gather there.

### Follow-up part 2d: prices follow sales
- **Built**: prices follow sales (`HouseholdPlanner.mark_down_unsold`, at dawn before planning: a trade with a board good for sale, none sold in 2 days and no ask of its own standing → the board's reference drops like an unsold ask, 25% a day if it spoils, 10% otherwise, not below its cost or 0.25× base); alms count only food eatable or cookable now (`eatable_meals`: ready food, grain with seed, raw meat; not flour or dough).
- **Results** (60 days, 8 seeds): 32, 15, 26, 29, 26, 10, 30, 26 alive: 194 (2c: 210; the swing between runs is large). Bread prices are sane again (0.28–0.70f). The town baker is first to die on 1 of 8 (was 7 of 8).
- **What's left: coin**. The first deaths are now broke producers: town farm households (Bond, Akerman), the bakers, the shop, the smith, all with 0–1f, while coin pools (the inn died with 896f, the carter with 312f on seed 6, after the farmers were gone and no grain was grown). Grain sits at its floor price all year with the bigger fields, so farmers earn almost nothing; town firewood stays at 3–4× base.

### Follow-up part 2c: ready food too dear
- **Built**: ready food too dear (user's option a): when the chosen ready food's meal (less taste) costs over 3× a pottage meal cooked at home (`HouseholdPlanner.pottage_meal_cost`: half a kg of grain plus 1/32 of a firewood bundle; `READY_FOOD_DEAR`), households that can cook buy grain for all their meals.
- **Results** (60 days, 8 seeds): 32, 18, 29, 29, 14, 27, 32, 29 alive: 210 (2b: 181). The hunter lives on 6 of 8.
- **New first casualty**: the town baker's household dies first on 7 of 8 seeds (days 28–36, broke). With grain at its floor, pottage costs about 0.18f a meal, so bread at 1.38f is "too dear" and nobody buys it; the baker keeps less than a lot (8) beyond his own use, so he never posts an ask and bread's reference price never falls (seed 7: no bread sold days 14–28). He starves with 2 kg of flour he can't bake (no firewood for the oven) that the alms rule counts as food.

### Follow-up part 2b: alms, tools back, the carter's news
- **Built**: alms (`HouseholdPlanner.alms_wanted`, `Obligations.officer_of` / `give_alms`, the `alms` action, `MarketJobs.Alms` at 68: less than a day's food at home, seed counted, and coin short of a day's grain or a lot of it, whichever is more → a day's grain, 1 kg a member, from the lord's barn via the reeve or the manor, once a day); owners take back tools from a forge whose household is gone (`Services.is_going`, `can_be_done`; `repairer` skips a dead smith); the carter brings news (`CarterTrade.bring_news`: his settlement's households know the other board as he saw it); venison through the carter only when food urgency is below 0.5 (it takes a day or two). The headless sim prints alms given by trade.
- **Results** (60 days, dry spells on, 8 seeds): 32, 6, 21, 27, 28, 28, 24, 15 alive: 181 (part 2: 144; part 1: 142; 6d: 116). The hunter lives on 7 of 8. First deaths come later (days 31–40, were 21–33). Alms: 10–90 kg a run, mostly to the smith.
- **Left**: town bread sits at its 4.40f cap for most of years 2–3 and town firewood at 3–4× base while grain is at its floor: town households (the smith, farm households, even the manor) starve with coin, because they still buy half their meals as bread whatever it costs. The smith still dies on most seeds, later. Farm households go broke (grain at the floor price).

### Follow-up part 2: bigger fields and venison through the carter
- **Built** (survival not better): fields are about a third bigger (hamlet 351 tiles, town 697: `WorldPlan`, strips 233/232/232, seed 0.25 kg a tile in the starting stores); venison through the carter (`HouseholdPlanner.ready_food`: venison seen on the other board in the last 2 days counts at (price + freight) / 0.9 and is bid at that on the household's own board; `_bid` takes a reference); the headless sim lists who died, when, of what and with what coin.
- **Results** (60 days, dry spells on, 8 seeds): 32, 0, 13, 11, 14, 27, 24, 23 alive: 144 (part 1: 142; 6d: 116). Grain is now plentiful: at its floor price (0.30f/kg) in both settlements from the first winter.
- **The real cause of the collapses**: the smith's household is the first to die on all 8 seeds (days 21–33, with 0–1f): no income (tools sell rarely, repairs are few) while coin pools elsewhere (the inn died with 860f on seed 2). Then the woodward's axe, left at the dead smith's forge for repair (seed 2, day 21), never comes back and no tools can be bought: no felling, firewood drains over the next winter, and households starve with coin and cheap grain (no fuel to cook). Farm households go broke too, selling grain at the floor price. Town bread sits at its 4.40f cap from year 2.
- **Venison through the carter barely happens**: on seed 1, town households bid for 5 kg once in 24 days and none was traded in town; they rarely saw the hamlet board within the last 2 days.
- **Hunter**: dies in 4 of 8 runs, in the same collapses.

### Follow-up part 1: food changes
- **Built**: pottage keeps 24 h (`pottage.tres`); bread is baked to sales (`HouseholdPlanner.sales_target`: 1.5 days of what the household sold over the last 3 days, on boards, counter and stall, at least a lot, at most the space; `Household.sold`, noted in `Market._make_deal` and `Shops.buy`; goods keeping ≤ 4 days only); taste stand-in (`mood_tags`: venison smoked/salted/roast "tasty", bread "plain", pottage "dull"; `HouseholdPlanner.taste_extra`: 0.5f a meal for tasty food × the head's comfort spending, used in `ready_food_to_buy`); the hunter hunts for his own table (2 days of venison) even when selling doesn't pay.
- **Results** (60 days, dry spells on, 8 seeds): 21, 15, 20, 27, 12, 13, 18, 16 alive (6d: 14, 24, 12, 15, 10, 20, 10, 11): 142 against 116 in total, but seeds swing a lot. Pottage spoiled 2–10 per run (was 75–150); bread about 15% less (80–282 loaves). The hunter's coin at day 60 is 30–82 where he lives (6d: 3–25); venison sells in the hamlet, never in town (the carter doesn't carry it). The hunter dies in 3 of 8 runs (6d: 2 of 8), each time in a regional firewood collapse (hamlet firewood at its 4× cap), unable to cook or smoke. The 16-day twin run: 36/36, clean.
- **Tried and reverted**: counting unfilled board bids into the bread target (town bread hit its cap on seed 2): fewer survivors (73 against 83 on seeds 1–4).
- **Bread still spoiling**, seed 4 by holder: the hamlet baker 79, the carter 75 (bought to resell in town), the manor 64 (lots of 8 for 5 people), the rest small.

### 6d: deer and hunting
- **Deer** (`entities/animal.gd`, `sim/fauna_system.gd`): 16 on the map in 4 groups, only on forest floor. They graze, wander a few tiles about every half hour, and run 20 tiles (8 tiles/s) from anyone awake outdoors within `(8 − Stealth) × light`, or when shot at; then stay alert half an hour. Wounds heal in a day. Spring births at 05:00: +25% a year spread over the 4 spring days, cap 24, none below 4. Arrows in a deer are its inventory (the ledger counts them).
- **Hunting** (`sim/hunting.gd`, the `hunt` action): close in to 10 tiles, draw (1.2 s × (1 − 0.025 × Archery)), shoot by GDD §36 (C2 damage factors; half damage at 40 tiles). Half the arrows break; the rest land by the deer or stay in it. The kill leaves a carcass where it fell: the hunter's with the licence, else the lord's plus a poaching crime with witnesses (`Ownership.check_right`).
- **The hunter** (`TradeJobs.Hunter`): hunts while the plan's agenda says so (herd > 10 and venison held below target, `HouseholdPlanner.venison_held`), in daylight with 3 h of work left, no meat waiting and 9 firewood at home; carries the carcass to the block, butchers, smokes 3 loads at once (the smokehouse now takes up to 4 loads: `WorkstationDef.batch_loads`), takes the 3 kg left home where the cook roasts it at once (`Cook` roasts raw venison first); picks up arrows; buys arrows at the woodward's counter below 12. His Strength is at least 6 (a carcass with his bow).
- **Also**: the woodward makes arrows (stock space 16, at the workbench, puts the knife back after). Ready food is bread or smoked venison, whichever is cheaper a meal on the household's board, venison only if some was left unsold there yesterday or a shop has it (`HouseholdPlanner.ready_food_to_buy`).
- **Results** (60 days, dry spells on): 14, 24, 12, 15 of 36 alive (before 6d: 13, 9, 9, 9). The herd ends at 21–24; 6–7 deer killed in 60 days (about 1.7 a year, against the GDD's ~4); 220–260 meals of venison eaten; the hunter is alive at day 60 on all four seeds. The 16-day run: 36/36 alive, 1 deer killed.
- **Venison barely sells in a normal year**: bread is cheaper a meal than smoked venison at its cost floor (about 2.26f/kg, 1.13f a meal), and the carter never brings any to town because town households only bid for it once it's on their board. The hunter feeds himself, but his coin runs down (to 1–25f by day 60).
- **Confirmed by the user**: the smokehouse's 4 loads; wander chance and radius, the 20-tile run and the half-hour alert; wounds healing in a day; NPCs shooting from 10 tiles and not below sky light 0.5; half damage at 40 tiles; the hunter's Strength of 6; the woodward making arrows (16 kept, the hunter buying at 12, up to 20). Not asked: the hunter's firewood rule.

### 6c: light and sight
- **Code**: `sim/light.gd` and `sim/sight.gd`, worked out on demand.
- **Light**: the sky outdoors, half of it indoors; a lit hearth, an oven or forge in use, and a lit torch add light fading evenly to 0 at their radius; it adds up to 1. Walls stop it (a building's fire lights only that building; buildings shade the outdoors).
- **Sight**: `(8 + Perception) x light`, min 2, doubled for a torch carrier; only the awake; walls block it (same building or a clear outdoor line).
- **Witnesses**: `WorldState.record_crime` stores who saw it (`"witnesses"` on the crime event). Reporting, opinions and reputation come in 1c. No crimes happen in a normal year yet.
- **Torches**: `Pawn.torch_until`. JobSystem actions `light_torch` (at a lit fire, 1 min, uses the torch up through the ledger, burns 2 h) and `douse_torch`. NPCs use them since part 3 (D6); the player in 1b.
- **Dev view**: the night map glows where fires and torches add light (`dev/light_layer.gd`, additive, on its own canvas layer); hover starts with the tile's light and sight range; people with a lit torch hold a flame.
- **Behaviour is unchanged**: the 16-day run's daily lines match 6b exactly (hashes differ only by the new pawn field).
- **Finding**: in winter about a third of outdoor time is in the dark, mostly walking: about 14 h of actual work in the dark over the 4 winter days (seed 1). See D5 (answered: part 3).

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
