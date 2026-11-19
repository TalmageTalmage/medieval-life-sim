# Decisions

Design calls waiting on the designer, and the ones already made.

**How to answer**: write your choice under the question, or just say "D3: b" in a session. Claude then moves the question to **Decided** with the answer and a date, and updates `docs/GDD.md` to match. Claude adds new questions here as they come up, rather than at the end of a report only.

Each open question lists its options with the recommended one first. Values marked **starting value** are in the game now and stay until you decide.

## Open
- **D25. Which economy content from later phases comes before the player side, and in what order?** (asked 2026-11-19; needed after step 12, not before.) Options:
  - **a (recommended)**: what fits the two settlements as they are, in this order: (1) Phase 2's credit between neighbours and planner wants (the comforts stand-in goes); (2) the deferred hired labour and wages (odd jobs, the reeve hiring at harvest); (3) Phase 8 chains that use what the map already has: tanning and leatherwork from the deer's hides, brewing from the grain, then textiles (a flax or wool chain) and pottery. Phase 4's trade network waits for the bigger world.
  - **b**: a, then Phase 4's trade network (merchants, peddlers, more settlements, tolls), which needs the bigger world and its streaming first.
  - **c**: only Phase 2's credit and wants, and wages: new rules for the goods we have, no new goods.
  - **d**: decide after the balance pass (step 11), when we know what the economy lacks.
- **D26. What a starving NPC steals, and from whom** (asked 2026-11-19, after 9a). The GDD gives when an NPC steals (§17) but not what or where. **Starting values** (built in 9a, GDD §37): a day's food for the household (2 meals a member), ready food first, then grain if it can cook, from the place in its settlement where it gets the most of that (the nearest of equals); carried home, where it becomes the household's; the thief's own household never counts as watching; a watched thief tries again an hour later. Taking from the **nearest** place was tried first: starving neighbours then stole the same one or two portions of pottage back and forth (11 times in a day on seed 4) and more died. Options:
  - **a (recommended)**: keep the starting values.
  - **b**: the nearest place instead (what was tried first).
  - **c**: only a **meal**, eaten on the spot: smaller thefts, more of them (each hungry member steals for themselves), and nothing carried home.
  - **d**: as a, but stolen food **stays the victim's, marked stolen**: the thief's household can eat it but not sell it, and Phase 2's confrontation can take it back. More bookkeeping now.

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
- **Phase 1 balance pass** (before 2026-11-18): one clearing price at dawn; households never sell below cost; the forest regrows; hearths are banked at night; 5 bundles of firewood a log; comforts split 40/40/20; non-farm households eat about half bread.
- **Tried and reverted in 6b**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut, and selling stale goods below cost (no less waste, no better survival).
- **Earlier, wider decisions**: see "Decisions so far" in PLAN.md.
