# Feed A Mosquito: reference numbers

Read off in-game screenshots taken by the user (2026-11-28) unless marked otherwise. For comparing curves only.

## Weapons (shop order)

Q = quadrillion (10^15).

| # | Weapon | Damage | Cash | Robux |
|---|---|---|---|---|
| 1 | Slap | 1 | start | - |
| 2 | Shoe | 5 | 1K | 4 |
| 3 | Turner | 20 | 5K | 9 |
| 4 | Broom | 80 | 35K | 15 |
| 5 | Baseball Bat | 150 | 50K | 30 |
| 6 | Pan | 750 | 500K | 79 |
| 7 | Sword | 1.5K | 1.5M | 129 |
| 8 | Electric Swatter | 5K | 10M | 179 |
| 9 | Kukri | 10K | 30M | 229 |
| 10 | Axe | 30K | 150M | 259 |
| 11 | Katana | 80K | 1B | 349 |
| 12 | Sickle | 150K | 18B | 449 |
| 13 | Firebrand Sword | 500K | 72B | 529 |
| - | Mosquito Spray (Robux only) | 10M | - | 1,300 |
| 14 | Ban Hammer | 1M | 200B | 629 |
| 15 | Halberd | 5M | 900B | 999 |
| 16 | Saw Sword | 10M | 2.5T | 1,360 |
| 17 | Fairy Axe | 20M | 7T | 1,450 |
| 18 | Ice Sword | 60M | 15T | 1,540 |
| 19 | Gold Halberd | 100M | 150T | 1,600 |
| 20 | Crescent Blade | 300M | 360T | 1,660 |
| 21 | Durandal Sword | 500M | 850T | 1,730 |
| 22 | Blood Sword | 1B | 2Q | 1,800 |
| 23 | Dragon Sword | 2B | 3Q | 1,840 |
| 24 | Mechanical Sword | 5B | 7.5Q | 1,900 |
| 25 | Dark Sword | 10B | 15Q | 1,940 |
| 26 | God Sword | 24B | 45Q | 2,000 |

Every cash weapon can also be bought outright with Robux (4 R$ up to 2,000 R$).
Gaps: a card starting "D" showed after Durandal, possibly one weapon between Durandal and Blood Sword not captured.

## Bosses (user's notes)

| Zone | HP | Damage | Respawn |
|---|---|---|---|
| 1 | 20 | 8 | 15s |
| 2 | 150 | 50 | 15s |
| 3 | 2K | 250 | 20s |
| 4 | 12.5K | 2.5K | 20s |
| 5 | 350K | 15K | 25s |
| 6 | 2M | 150K | 25s |
| 7 | 12M | 1.8M | ~30s |
| 8 | 360M | 15M | 30s |
| 9 | 2.7B | 120M | 30s |
| 10 | 30B | 900M | 30s |

Boss names (fan wikis): Mosquito Mom, Housewife, Crazy Scientist, The Fremen, Yeti, Cerberus, Poseidon (Divine), UFO (Secret), Cursed Captain (Cosmic); zone 10 is newer.

## Model (worked out 2026-11-28 from the numbers above)

- Weapons: each step x2-5 damage for x2-10 price. Over the shop, price ~ damage^1.5 (ours: ^2.5).
- Cash per damage: 200 (Shoe) -> ~1.5M-2M from the Gold Halberd on, i.e. it flattens late: the last 8 weapons all
  cost about the same per damage, so late weapons keep feeling worth it.
- Robux price ~ logarithmic in cash price: 4 R$ (1K) -> 129 (1.5M) -> 349 (1B) -> 999 (900B) -> 2,000 (45Q).
  The R$ value of a cash point explodes late (250 cash per R$ for the Shoe, 2.25e13 for the God Sword).
- Bosses: HP x6-30 per zone (x28 into 5, x30 into 8), boss hit x5-12 per zone, respawn 15-30s.
  Boss HP / boss hit = 2.5 -> 33: later bosses take relatively longer and hurt relatively less per HP.
- Gear per zone (cheapest weapon killing the boss in <=10 hits): Shoe 1K, Turner 5K, Pan 500K, Sword 1.5M,
  Katana 1B, Firebrand 72B, Halberd 900B, Ice Sword 15T, Crescent 360T, Mechanical 7.5Q.
  Gear cost per zone grows ~x27 on average, so income has to grow ~x27 per zone (new mosquitoes from each zone).
- "Damage" in the boss table is most likely the boss's hit on the player (health anecdotes: ~500 HP for zone 2,
  150K HP makes the Yeti harmless, 1M+ late), so health must climb ~x10 per zone too: two exponential ladders
  (weapon damage for killing, health for surviving and feeding).

## Health seat and plot (fan wikis, no full numbers anywhere)

- Health station: starts as a chair showing "level 1". Paying at its prompt replaces it with the next furniture,
  which regenerates health faster while sitting. Feeding drains health; it also regenerates slowly off the seat.
- Furniture seen: chair -> toilet -> hot tub / bathtub -> bench -> couch -> bed (order differs between runs).
- Numbers: first step ~15K cash; bench ~40 health/s; couch ~80 health/s. Nothing else priced.
- Unclear whether seats raise regen only or max health too (wikis disagree).
- Health anecdotes: ~184 before a large larva; ~500 for the zone 2 boss; 1M not enough to fill a Kraken.
- Plot expansion: adds mosquito slots when the base is full. No price or slot count published. V3 "expanded the
  base fence area".

## From the web (less reliable)

- Gamepasses (Rolimons): Fast Pick 799, Fast Hatch 389, Double Income 329.
- Blood boost 3x for 3 R$ (also 5x, 8x).
- 51.4M visits, peak 42K CCU (2026-10-24), avg session 16 min, 7 players/server, version V8.
- Mosquito pay starts ~10% of max, feeding to 100% unlocks the rest.
