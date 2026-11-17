# Full economy pass — 2026-11-14

This supersedes the first pass in `progression-balance.md`. The goal is a lively
first session, useful intermediate purchases, and roughly 2–3 active hours for
a less efficient solo player to hatch a final-zone animal. An efficient player
can finish sooner. Collection, mutations, size records and feeding a complete
late-game plot continue beyond that. No configuration can prove enjoyment or
retention without player testing.

## Weapons

Prices buy a weapon outright; they are not trade-in differences. All eleven paid
cash weapons were repriced. Every successive cash weapon now at least doubles
base DPS, including the Sword (9,000 -> 11,000 damage, same cooldown). Late prices
leave room for buying productive upgrades between weapons.

| Weapon | Before | Now |
|---|---:|---:|
| Wooden Club | 750 | 500 |
| Bone Club | 5,000 | 4,000 |
| Shovel | 20,000 | 16,000 |
| Pitchfork | 75,000 | 60,000 |
| Machete | 250,000 | 220,000 |
| Spear | 1M | 850K |
| Axe | 3M | 2.8M |
| Sword | 9M | 8M |
| Ice Sword | 40M | 45M |
| Firebrand | 140M | 210M |
| Trident | 475M | 800M |

## Stats, trees and plot capacity

Stat cost = floor(base × growth^(current level − 1)). Saved level meanings,
benefits and caps are preserved; changing prices does not remove owned levels.

| Stat | Before base / growth | Now base / growth | Reason |
|---|---|---|---|
| Damage | 1,000 / 1.30 | 1,250 / 1.25 | Less steep late costs for small incremental gains |
| Speed | 1,000 / 1.50 | 800 / 1.55 | Accessible first boost; later boosts remain spaced out |
| Health | 500 / 1.30 | 450 / 1.30 | Defense is affordable alongside a weapon |
| Max Health | 10,000 / 1.75 | 5,000 / 1.65 | Reduce the cost of unlocking health purchases |
| Carry | 15,000 / 8 | retained | Already changed in the first pass; 15K / 120K / 960K / 7.68M |

All Damage upgrades total about 280M instead of 1.277B. All Max Health upgrades
total about 104M instead of 553M. These caps are optional optimization goals;
players do not have to max every stat before trying later bosses.

| Tree | Before fruit/s; price | Now fruit/s; price |
|---|---|---|
| Berry Bush | 3; free | retained |
| Apple | 6; 3K (free in tutorial) | retained |
| Orange | 10; 40K | 12; 25K |
| Peach | 18; 400K | 22; 220K |
| Banana | 30; 3.3M | 38; 1.8M |
| Mango | 48; 19M | 65; 12M |
| Golden Apple | 75; 120M | 105; 75M |
| Crystal | 120; 580M | 170; 1.2B |

| Plot capacity | Before price | Now price |
|---|---:|---:|
| 8 | free | free |
| 10 | 15K | 12K |
| 12 | 150K | 110K |
| 14 | 1.4M | 900K |
| 16 | 8.5M | 5.5M |
| 18 | 35M | 26M |
| 20 | 150M | 115M |
| 22 | 580M | 1B |

The last tree and plot purchases are intentionally optional goals after obtaining
the final-zone weapon. Earlier upgrades provide the productive capacity to get
there. In the balanced model, the final plot arrives around minute 112 and the
Crystal tree around minute 120; these are not enforced timers.

## Feeding, animals, hatching and selling

Eating rates by rarity (Common through Legendary) change from 20/40/80/160/320
to **30/60/110/220/450 fruit per second**. A normal common animal takes 5 seconds
to fully feed instead of 7.5; a normal legendary takes about 13.3 instead of
18.75. Fruit requirements and the permanent 3× fully-fed income benefit remain
unchanged. Better trees reduce gathering time, while faster eating reduces the
time spent feeding after the fruit has already been earned.

The following were audited and retained, rather than applying a second global
acceleration on top of the price changes:

- Animal base-income ladder and 1.5 global multiplier: all 55 animal incomes are
  ordered within their zone and the next zone offers higher base earners.
- Size/mutation probabilities and benefits: rare finds remain bonuses, with a
  separate no-bonus stress scenario checked. No new random reward mechanics.
- First-pass hatch improvements: later zones' first three animals hatch sooner;
  the later chase animals and giant eggs retain longer waits, which run offline.
- Selling: animal base sale values remain 60 × base income, equivalent to 40
  seconds of normal unfed actual income; unplanted eggs sell for half that.
  Selling duplicates helps but permanently keeping a productive animal is better
  over time. Feeding multiplies income and sale value linearly, without a
  superlinear growth resale exploit.
- Offline fruit: half the tree's base production, capped at eight hours. It
  supports return visits but grants no offline animal cash. Feeding still caps
  at the existing benefit; infinite fruit cannot increase an animal indefinitely.
- Tutorial: free Apple Tree and Damage level remain; the paid Wooden Club is now
  affordable earlier. Existing profiles and the save-store name are untouched.
- Eight placed-egg slots, five maximum carried eggs, and 8–22 active animals
  remain the three separate capacity limits.

## Combat matched to the economy

| Zone | Boss health before → now | Damage before → now |
|---|---|---|
| Meadow | 100 retained | 5 retained |
| Farm | 2,000 retained | 15 → 12 |
| Nuclear | 15,000 retained | 30 → 22 |
| Desert | 70,000 retained | 50 → 35 |
| Snow | 250,000 → 170,000 | 75 → 50 |
| Candy | 1.2M → 1.1M | 95 → 70 |
| Lava | 3M → 3.2M | 115 → 85 |
| Ocean | 8M retained | 130 → 95 |
| Space | 20M retained | 150 → 100 |

Snow is viable with the Spear instead of routinely waiting for the Axe. Late
bosses remain viable at 55% attack uptime with their intended weapon and maximum
stats, even taking every attack. This is an upper-bound viability check, not a
claim that players can stand still safely with low health upgrades. Knockback,
PvP, regeneration, player death and navigation remain real gameplay risks.

## Model and results

Run `python tools/progression_check.py --full --json results.json`. Python 3.9+,
standard library only. Use `--config-dir PATH` for a comparison snapshot. This
session's baseline is `tmp/economy-before/Gameplay`; results are in
`tmp/economy-before-results.json` and `tmp/economy-after-results.json`.

Nine scenarios, 40 fixed seeds each: **360 runs per version**. All 360 revised
runs reach the final boss, hatch a final-zone animal and finish their modeled
upgrades within six active hours. Baseline no-dodging stress runs cannot meet
the final-boss survival threshold even at maximum stats.

Median active minutes, before → after:

| Strategy | Final boss eligibility | First final-zone hatch | Upgrade completion |
|---|---|---|---|
| Balanced purchases + feeding | 112.2 → 102.1 | 125.1 → 114.0 | 130.0 → 119.6 |
| Buy cheapest first | 145.5 → 122.6 | 157.7 → 133.5 | 158.0 → 141.0 |
| Save for weapons | 100.0 → 96.8 | 112.1 → 110.1 | 126.5 → 114.1 |
| No watering | 127.3 → 122.1 | 140.0 → 133.6 | 144.9 → 136.3 |
| 55% attack uptime | 129.8 → 109.0 | 141.8 → 121.4 | 149.7 → 128.0 |
| Slower combat, first available eggs | 155.0 → 130.1 | 164.8 → 140.1 | 178.6 → 150.8 |
| No size/mutation bonuses | 218.7 → 193.0 | 231.5 → 204.0 | 250.8 → 222.5 |
| Return after an eight-hour break | 89.8 → 88.9 | 102.7 → 100.9 | 108.7 → 105.9 |
| Slower combat, no dodging, first eggs | infeasible → 133.0 | infeasible → 142.9 | infeasible → 152.7 |

The returning scenario excludes the eight offline hours from active minutes.
The no-watering scenario excludes tree upgrades from completion. No-bonus is an
artificial stress case, not a prediction for an ordinary unlucky player.

Assumptions: 90-second tutorial with one Bunny, known free upgrades, travel based
on Studio zone lengths and a 100-stud base approach, 75% attack uptime by default,
60% of boss attacks landing by default, and a 45-second fight eligibility limit.
Watering takes 25% of the travel/fighting/watering cycle (feeding is additional).
Boost-button bonuses are not credited. Purchases, selling, feeding and collecting
are reliable; the balanced strategy spends at most 35% of its wallet per
discretionary purchase, the saver 15%, and the cheapest strategy up to 100%.
The model uses current income rather than potential fed income when keeping
animals, matching the current Equip Best ordering. It buys weapons in order,
although the actual game allows skipping purchases.

This is an approximate event model: no actual movement, competition, repeated
deaths, menu delays, animation delays, server contention or player telemetry.
It is not a solver or a full-game playtest. A longest hatch/purchase gap can grow
after many stats cap; the revised full-run median is 4.3 minutes for balanced
players and 6.1 in the no-bonus stress case. Collecting cash, feeding and finding
eggs are not counted in that statistic. Do not claim every metric improved.

## Validation and scope

`tools/validate_progression.luau` runs in Studio Edit mode against disposable
configuration copies, cleans them up, and never reads or edits player profiles.
It passed 10,244 checks covering compilation, cash-weapon DPS/value ordering,
stat cost bounds, health/carry caps, offline limits, all animal/mutation/size
combinations, feeding, hatch durations, sale values and intended boss loadouts.

The current active cash economy is the scope of these changes. The shop's
unimplemented bundles/health offers, Robux price labels and zero-ID paid products
remain disabled drafts; they have not been made launch-ready or activated.
In particular, the draft 20B cash offer would overwhelm this progression if
enabled unchanged. Premium conversion/price testing is separate from balancing
the playable free progression. No player data reset, purchase refund, publish or
deployment was performed. The files are synced to the connected Studio edit
session and take effect in the next fresh play session.

Before publishing, playtest fresh profiles on desktop and mobile. Measure first
hatch/weapon, first two-egg trip, Snow and Candy arrival, deaths on return, and
gaps between meaningful purchases. Review players who never feed and those who
buy the cheapest upgrade separately. Retention and enjoyment are not established
by these simulations.
