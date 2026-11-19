# Decisions

Design calls waiting on the designer, and the ones already made.

**How to answer**: write your choice under the question, or just say "D3: b" in a session. Claude then moves the question to **Decided** with the answer and a date, and updates `docs/GDD.md` to match. Claude adds new questions here as they come up, rather than at the end of a report only.

Each open question lists its options with the recommended one first. Values marked **starting value** are in the game now and stay until you decide.

## Open

### D1. Room for bad years (the food margin)
With summer dry spells and spoilage, 60-day runs end with 9–13 of 36 alive (see STATUS.md). The region has no spare grain before harvest.
- **a. (Recommended) Park dry-spell losses until a food-margin pass after 6d.** Turn the wheat's dry-spell loss off for now. Hunting (6d) adds food, and D3–D4 change spoilage, so tune the margin once all three are in.
- **b. Give a normal year a surplus now.** Raise yields or field sizes so a normal year leaves about 15–20% spare, enough for one bad summer.
- **c. Milder dry spells.** For example, at most a 15% loss instead of 30%.

### D2. Rain chances by season
**Starting value**: 35% spring, 20% summer, 40% autumn, 30% winter (the chance a day has rain).
- **a. (Recommended) Keep them.** They read right for lowland England, and rain only slows walking on dirt for now.
- **b. Wetter**: 45 / 30 / 50 / 40.
- **c. Other values.**

### D3. How long bread keeps
Bread is the biggest single loss: 100–300 loaves per 60 days. It keeps 3 days now.
- **a. (Recommended) Bread keeps 5 days.** Stale bread was still eaten (sops, trenchers); this cuts the waste without changing how bakers work.
- **b. Bakers bake closer to sales.** Keep 3 days; bakers plan each baking from what sold in the last few days.
- **c. Both.**

### D4. Pottage overnight
Pottage keeps 12 hours, so the second meal of a 2-meal batch often spoils (85–180 per 60 days).
- **a. (Recommended) Pottage keeps overnight (24 hours).** A pot kept on the banked hearth was usual.
- **b. Cook 1-meal batches.** More cooking time, no leftovers.
- **c. Both.**

### D5. What darkness does to work
In winter about a third of outdoor time is in the dark, mostly walking (about 14 h of actual work in the dark over 4 winter days, seed 1). Nothing slows it now.
- **a. (Recommended) Outdoor work slows in poor light.** Below a light of 0.5 it goes slower in step with the light (half speed at 0.25), and stops below 0.1 unless the worker has a torch. Walking is unaffected.
- **b. Outdoor work stops in the dark.** Below a light of 0.25 nobody works outdoors without a torch.
- **c. No effect.** Darkness matters only for sight and crime.

### D6. Do NPCs light torches after dark?
The GDD says not for now. A torch burns 2 hours and is made from firewood (1 bundle makes 2 torches).
- **a. (Recommended) Only to walk outdoors in deep dark (light below 0.15)**, and only if the household has torches. Households make a few in autumn and winter.
- **b. No, only the player** (as now), until crimes and the watch arrive in 1c.
- **c. Also for outdoor work after dark** (goes with D5 a or b).

### D7. Light starting values
**Starting values**: indoors gets half the sky's light; light from a fire fades evenly to 0 at its radius; a banked hearth gives its full light.
- **a. (Recommended) Keep the first two; a banked hearth gives a quarter of its light.** Banked embers glow but barely light a room, so sleepers are hard to see.
- **b. Keep all three.**
- **c. Other values.**

## Decided
- **Phase 1 balance pass** (before 2026-11-18): one clearing price at dawn; households never sell below cost; the forest regrows; hearths are banked at night; 5 bundles of firewood a log; comforts split 40/40/20; non-farm households eat about half bread.
- **Tried and reverted in 6b**: the carter not trading bread (it starved the town of bread); a 3x spoilage cut, and selling stale goods below cost (no less waste, no better survival).
- **Earlier, wider decisions**: see "Decisions so far" in PLAN.md.
