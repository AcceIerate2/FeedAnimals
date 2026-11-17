# Progression tuning — 2026-11-14

Historical first-pass notes. The subsequent full economy pass and current results
are in [economy-balance.md](economy-balance.md). Values below describe the earlier pass.

This is a first balance pass, not a claim that the economy is perfected. The
working target is roughly 2–3 active hours to become capable of the final boss,
with collecting variants and growing animals continuing beyond that. Unlocking
the final zone is not the same as completing the collection or buying everything.

## Reference and rationale

Reviewed [ClimbForAnimals](https://github.com/AcceIerate2/ClimbForAnimals/tree/d01ecff54996b2b5e5554854debcc2181ec5967b):

- Its tutorial gives a free stamina upgrade and 2-second tutorial hatches.
- Its stamina ladder has 28 levels across ten biomes, creating purchases between
  area milestones. The first actual paid upgrade after the free level costs 4,300.
- Forest eggs range from 10 seconds to 5 minutes; the final biome's base hatches
  take 8–16 hours, before size scaling. This separates short-session rewards from
  long-term collection, but those long waits are not a fit to copy wholesale here.
- Forest animals range from 1/s for Chicken to 1,800/s for Wolf. A lucky animal
  can substantially alter purchase timing; price tables alone do not reveal a
  game's actual completion time.
- Rebirth preserves animals, cash and most infrastructure while resetting speed.
  FeedAnimals currently has a different loop; this pass does not add rebirths.

These are code observations, not evidence of that game's retention or a Roblox
industry average. [Roblox onboarding guidance](https://create.roblox.com/docs/production/game-design/onboarding)
and [retention guidance](https://create.roblox.com/docs/production/analytics/retention)
support a quick introduction to the core loop and iteration using player data;
they do not prescribe one universal completion time.

## Applied changes

| Lever | Before | After | Reason |
|---|---|---|---|
| Carry upgrade costs, in order | 100K / 500K / 2.5M / 12.5M | 15K / 120K / 960K / 7.68M | Useful first-session choice, less one-egg travel |
| Farm boss health | 2,500 | 2,000 | Gentler first transition from Meadow |
| Desert boss health | 100,000 | 70,000 | Smooth the sharp early difficulty jump |
| Snow first three hatch times | 140 / 150 / 160 seconds | 110 / 120 / 135 | Earlier return from a new zone |
| Candy first three hatch times | 210 / 225 / 240 | 150 / 165 / 180 | Same |
| Lava first three hatch times | 310 / 330 / 355 | 210 / 225 / 240 | Same |
| Ocean first three hatch times | 455 / 490 / 520 | 285 / 310 / 335 | Same |
| Space first three hatch times | 675 / 720 / 770 | 420 / 450 / 480 | Same |

Income, mutation/size odds, feeding strength, weapons, other bosses, and the
remaining hatch times are unchanged. Existing animal ownership, levels and
balances are preserved. Existing planted eggs use the shared duration function,
so affected eggs can finish sooner after loading the new configuration. No
refund/migration or paid-product changes are introduced. The code is synced to
the connected Studio edit session, not published to live servers.

## Reproducible model

Run `python tools/progression_check.py` with Python 3.9+ (standard library only).
Use `--config-dir PATH` to compare another set of gameplay config files. This
session's before-change snapshot is in `tmp/progression-baseline` and is not a
required runtime asset. The model parses prices, damage, health, income, egg
durations, drop weights, mutations, sizes, feeding amounts and upgrade tables.

40 fixed seeds per scenario, six-hour cutoff. A run begins after an assumed
90-second tutorial with one normal Bunny, the free Damage level and Apple Tree.
It collects cash and hatches on return, chooses the highest-income visible drops,
sells excess animals, feeds its best animals, and prioritizes affordable weapons.
Discretionary upgrades use at most 35% of available cash per purchase decision.
Travel uses the measured zone lengths plus a 100-stud assumed base approach.
Boss eligibility requires a fight of at most 45 seconds and enough health under
an assumed 60% incoming-hit rate; attack uptime is 75%. Feeding scenarios allocate
25% of the travel/fighting/watering cycle to watering, excluding feeding time.
The boost button is not credited. Combat, speed, feeding growth and value formulas
mirror the current mechanics; changes to those formulas require updating the model.

No premium benefits, offline gains, competition for drops, multiplayer help,
deaths, regeneration during extended dodging, menu mistakes or actual spatial
pathfinding are simulated. It assumes reliable purchases, feeding and selling.
The normal-size/mutation scenario deliberately disables all size and mutation
bonuses; it is a stress case, not a statistically ordinary unlucky player.

| Scenario | Before median final-boss eligibility | After median | After range over 40 seeds |
|---|---:|---:|---:|
| Feeding + rolled eggs | 117.1 min | 112.2 min | 98.2–127.4 min |
| Feeding + normal size/mutation only | 232.3 min | 218.7 min | 210.1–226.3 min |
| No further feeding + rolled eggs | 137.6 min | 127.3 min | 113.9–146.5 min |

All 120 runs reached the final-boss threshold before the six-hour cutoff, both
before and after. In the feeding/rolled case, median Desert eligibility moved
from 26.8 to 19.6 minutes. The median longest interval between hatches or purchases
fell from 3.7 to 2.4 minutes. This gap statistic does not count feeding feedback,
cash collection or finding an egg as a reward, and is not a measure of enjoyment.

After-change feeding/rolled zone medians (minutes):
Meadow 0, Farm 4.6, Nuclear 11.2, Desert 19.6, Snow 36.0, Candy 47.7,
Lava 67.3, Ocean 88.1, Space 112.2. Real players can be slower or faster.

## Validation and next measurements

Validated parsing/table coverage and simulated the three scenarios; compiled the
modified modules in Studio and checked their exported functions using disposable
module clones. This is not an end-to-end playtest or measured retention test.

For a release decision, measure first hatch, first paid weapon, second carry slot,
first kill in each zone, deaths/failed retrievals, and time between affordable
upgrades. Compare new solo players separately from assisted/returning players.
Watch the Desert-to-Snow transition and players who do not use feeding in
particular. Change prices only after seeing where players stall; do not stretch
every timer simply to make the total session longer.
