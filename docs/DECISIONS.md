# Decisions

Design calls waiting on the designer, and the ones already made.

**How to answer**: write your choice under the question, or just say "D3: b" in a session. Claude then moves the question to **Decided** with the answer and a date, and updates `docs/GDD.md` to match. Claude adds new questions here as they come up, rather than at the end of a report only.

Each open question lists its options with the recommended one first. Values marked **starting value** are in the game now and stay until you decide.

## Open
- **D27. Reports to the lord's officers** (asked 2026-11-19, after 9b). **Starting values** (built in 9b, GDD §37): the reeve, the steward and the lord hear reports; a witness reports on meeting one (both awake, within 4 tiles, nothing between them); the criminal's own household never reports; a crime is reported once; the robbed who didn't see it learn who did it at the report (−40); arson and other crimes not in the Barony's table cost −10; a bad name with the Barony does nothing else yet. In the survey 94% of seen thefts were reported, so witnesses don't need to go out of their way. (Theft is switched off until the balance pass, D28, so this can wait until then.) Options:
  - **a (recommended)**: keep the starting values. The opinions already bite: the robbed refuse to trade with a thief at −40, so on seed 5's famine up to 14 people won't trade with a repeat thief.
  - **b**: a, and a bad name costs alms: the officers refuse alms to anyone Hostile (−40) or worse with the Barony. Harsher on repeat thieves' households.
  - **c**: a, and a report reaches the whole settlement (a stand-in for Phase 2's rumours): everyone in the thief's settlement thinks 15 worse of them.
  - **d**: the robbed learn only what they saw; who did it reaches them with Phase 2's rumours. Milder.
- **D29. Credit between neighbours** (asked 2026-11-20, for step 10a). §C3 gives the terms: up to 8d to someone the lender thinks +20 or better of, due within 4 days; an overdue debt costs 10 opinion a day and stays as a claim (enforcing debts is deferred). It doesn't say who asks, why, or who lends. Options:
  - **a (recommended)**: a household short of coin for something it needs (food or fuel it bids for urgently, or its trade's inputs, such as the smith's iron or the bakers' grain) asks the households of its settlement, richest first, and the first whose head thinks +20 or better of its head lends what it lacks, up to 8d, keeping its own savings. Repaid from the borrower's first coin above its day's needs; due in 4 days. Credit comes before alms.
  - **b**: as a, but only for food and fuel: a trade's inputs aren't lent for.
  - **c**: shops sell on the slate instead of lending coin: up to 8d of goods at a counter, on the same terms.
  - **d**: as a, and the reeve and the steward lend the lord's coin too, to anyone who isn't Distrusted.
- **D30. Wants in place of the comforts** (asked 2026-11-20, for step 10b). §C3's wants: a savings target of 4 days of food spending (×2 if Greedy); once it's met, tools are replaced at 40% durability; with coin over twice the target, better clothing or a spare tool. The Phase 1 comforts (§33) are broader: half a year's costs as savings, then half the coin above it on worn clothes, meals at the inn, a better tool and a better table, so coin keeps moving to the shop, the inn, the smith and the bakers. Options:
  - **a (recommended)**: §C3's savings target and tool rules, and the comforts' inn meals and better table kept as wants above twice the target, so coin still reaches the inn, the bakers and the hunter.
  - **b**: §C3 as written: the inn meals and the better table go.
  - **c**: keep the comforts as they are, and only add §C3's rule of replacing tools at 40%.

## Decided
- **D1. Room for bad years** (2026-11-18): a food-margin pass now, so a normal year leaves a surplus that covers spoilage and a 30% dry spell; dry spells stay as designed. Done as follow-up parts 1–2f (see STATUS.md).
- **D2. Rain chances** (2026-11-18): a, keep 35 / 20 / 40 / 30%.
- **D3. How long bread keeps** (2026-11-18): b, bread keeps 3 days and bakers bake to what they sold recently (1.5 days of the last 3 days' sales, confirmed after part 1).
- **D4. Pottage overnight** (2026-11-18): a, pottage keeps 24 hours, still 2-meal batches.
- **D5. Darkness and work** (2026-11-18): below light 0.3, work is about 1.5× slower and its quality a little lower (−0.05); walking is unchanged; a torch or a fire nearby lifts the light. Built in part 3.
- **D6. NPC torches** (2026-11-18): an NPC lights a torch for walks outdoors after dark when the household has one; households keep a few, made at the hearth. After part 3 (2026-11-19): kept as built (lit for any walk out in the dark, kept until bed).
- **D7. Light values** (2026-11-18): b, keep all three (indoors half the sky; light fades evenly to 0 at the radius; a banked hearth gives full light).
- **D8. Venison and food mood** (2026-11-18, asked for by the user): a taste stand-in now, with no Mood stat: foods get mood tags (venison and roast "tasty", bread "plain", pottage "dull"), and households pay up to 0.5f a meal extra for tasty food (confirmed after part 1). When Mood is designed, the same tags feed it.
- **D9. Kept as built after 6d** (2026-11-18): the 6d deer and hunting values, the smokehouse's 4 loads, the hunter's Strength of 6 and the woodward's arrows.
- **D10. After follow-up part 1** (2026-11-18): the food-margin lever is bigger fields (about +30–40%, yield stays 4:1); venison to town: town households count venison they know is on the hamlet's board (price ×1.1 plus freight) and bid for it on their own board.
- **D11. After follow-up part 2** (2026-11-18): alms from the lord (a day's grain from the lord's barn for a household with no food and no coin; the rationing order becomes eat less, buy, eat seed, alms, then theft in 1c); owners take back tools left for a repair that can't happen; keep the bigger fields for now; the carter brings news of the other board (a stand-in for Phase 2 rumors).
- **D12. After follow-up parts 2b–2d** (2026-11-18 and 19): ready food too dear (over 3× a pottage meal) means buying grain instead (a); a board good that hasn't sold in 2 days drops in price like an unsold ask; alms count only food eatable or cookable now.
- **D13. After follow-up part 2d** (2026-11-19): c, fields back halfway (hamlet 300 tiles, town 600), comforts spend half the spare coin and the rest goes on a better table.
- **D14. After follow-up part 2e** (2026-11-19): a, a stand of trees in the forest by Hale Market.
- **D15. After follow-up part 2f** (2026-11-19): move on to part 3 (darkness and NPC torches), then 6e fire; the bakers going broke, town firewood at its cap and the seeds that still collapse wait for the 1c balance pass.
- **D16. After part 3** (2026-11-19): a, torches kept as built; start 6e fire.
- **D17. After 6e1** (2026-11-19): the alarm wakes sleepers within 30 tiles; adults form the bucket line, children and the old keep clear; a fighter needs a bucket (the household's or a well's), so the line is as long as the buckets; a burned house stays usable (only its contents lost) until Phase 3.
- **D18. After 6e2** (2026-11-19): the spark rate stays at 0.02% an hour (a); the hunter's own well gets 2 buckets like the others (a); the woodward's firewood burning with his cottage waits for the 1c balance pass (a); the bucket-line numbers are confirmed: a bucket every 30 s plus 7 s a tile from the well, the head reaching 6 tiles, a soaked tile at 0.1 for an hour, lines up to 40 tiles, a burning house seen from outdoors along a clear line to its door or within 3 tiles (a).
- **D19. A save made with different content** (2026-11-19): a, it loads with a warning; revisit before release.
- **D20. The save in the dev game** (2026-11-19): a, the dev game autosaves on quit and every 10 real minutes to one slot per seed and continues it only with `--continue`; a plain start makes a new world. Dev snapshots: F5 takes one, F9 goes back to it. The full no-reload rule comes with 1b's menu.
- **D21. Where a household's stores are** (2026-11-19): a, they stay one store at the home until Phase 2 brings bulk and containers.
- **D22. Town households without their winter fuel** (2026-11-19): a, left for the 1c balance pass, with the winter check (seed kept and winter fuel in, at the start of each winter) as its measure. Step 7 ends here.
- **D23. An item's production history** (2026-11-19): a, durable goods (tools, clothing, weapons) keep who made them, where and on which day, or "the starting stock"; bulk goods keep only the ledger's history by item.
- **D24. The order of the build** (2026-11-19): the player side (Phase 1b) waits until the whole economy is built and balanced: first Phase 1c's economy work (steps 9–12: theft and witnesses, NPC routines, the balance pass, the burned-barn test without the player), then economy content from later phases (D25), then 1b.
- **D25. Economy content before the player side** (2026-11-19): a, what fits the two settlements as they are, in this order (after step 12 at first; D28 moved it to steps 10–12): (1) Phase 2's credit between neighbours and planner wants (the comforts stand-in goes); (2) the deferred hired labour and wages; (3) Phase 8 chains that use what the map already has: tanning and leatherwork from the deer's hides, brewing from the grain, then textiles (a flax or wool chain) and pottery. Phase 4's trade network waits for the bigger world.
- **D26. What a starving NPC steals, and from whom** (2026-11-19): a, as built in 9a: a day's food for the household (ready food first, then grain if it can cook), from the place in its settlement where it gets the most (the nearest of equals), carried home and the household's from then on; the thief's own household never counts as watching; a watched thief tries again an hour later.
- **D28. Theft and the order of 1c** (2026-11-20): build the rest of the economy before stealing. NPC food theft (9a) and the reports (9b) stay built but theft is switched off (`WorldState.npc_theft`, the console's `theft on`, `--theft` for the sim and the survey) until the balance pass. The content comes first: 10 credit and wants, 11 hired labour and wages, 12 the new chains, 13 NPC routines, 14 the balance pass with theft back on, 15 the burned-barn test. D25's steps 13–15 became 10–12.
- **Phase 1 balance pass** (before 2026-11-18): one clearing price at dawn; households never sell below cost; the forest regrows; hearths are banked at night; 5 bundles of firewood a log; comforts split 40/40/20; non-farm households eat about half bread.
- **Tried and reverted in 6b**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut, and selling stale goods below cost (no less waste, no better survival).
- **Earlier, wider decisions**: see "Decisions so far" in PLAN.md.
