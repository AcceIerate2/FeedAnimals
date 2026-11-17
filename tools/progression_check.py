"""Offline pacing model, not a replacement for player telemetry.

Uses the checked-in Luau tables (stdlib only). A solo player collects cash on
return, chooses the best visible eggs, hatches at home, feeds their best animals,
and buys upgrades. No payments, offline rewards, friends or deaths. Travel uses
the current Studio zone lengths; 75% attack uptime and 60% incoming hits model
movement approximately. Run with --config-dir to compare a saved baseline.
"""
import argparse
import json
import math
from pathlib import Path
import random
import re
import statistics

ROOT = Path(__file__).resolve().parents[1]


def read_config(directory):
    def read(name):
        text = (directory / (name + 'Config.luau')).read_text(encoding='utf-8-sig')
        return re.sub(r'--\[\[.*?\]\]|--[^\n]*', '', text, flags=re.S).replace('_', '')

    def number(text, key):
        return float(re.search(r'\b' + key + r'\s*=\s*([\d.]+)', text)[1])

    animal_text = read('animals')
    animals = {}
    for name, body in re.findall(r'(\w+)\s*=\s*\{([^{}]*CashPerSecond[^{}]*)\}', animal_text):
        animals[name] = {key: number(body, key) for key in ('CashPerSecond', 'GrowTime', 'SellValue')}
        animals[name]['rarity'] = re.search(r'Rarity = "(\w+)"', body)[1]
    zones = []
    for body in re.split(r'\bZone = "Zone\d+"', read('zones'))[1:]:
        odds = re.search(r'Odds = \{([^}]+)', body)[1]
        zones.append(dict(hp=number(body, 'Health'), damage=number(body, 'Damage'),
                          odds=[(n, float(w)) for n, w in re.findall(r'(\w+) = ([\d.]+)', odds)]))
    weapons = []
    for body in re.split(r'\bId = "', read('weapons'))[1:]:
        if not re.search(r'\bPrice =', body) or not re.search(r'\bDamage =', body):
            continue
        weapons.append(dict(name=body.split('"')[0], damage=number(body, 'Damage'),
                            cooldown=number(body, 'Cooldown'), cost=number(body, 'Price')))
    stats = {}
    for name, body in re.findall(r'(\w+) = \{([^{}]*BaseCost[^{}]*)\}', read('statUpgrade')):
        stats[name] = dict(cost=number(body, 'BaseCost'), growth=number(body, 'CostGrowth'))
        for key in ('MaxLevel', 'MultiplierPerLevel', 'BaseHealth', 'HealthPerLevel', 'LevelsPerLevel', 'BaseCarry', 'CarryPerLevel'):
            if re.search(r'\b' + key + r'\s*=\s*[\d.]', body):
                stats[name][key] = number(body, key)
    stats['MaxCarry']['MaxLevel'] = max(number(b, 'Amount') for b in re.findall(r'Egg = \{([^\n]+)', read('zones')))
    trees = [(number(b, 'Amount'), number(b, 'Cost')) for b in re.findall(r'\{([^{}]*Amount[^{}]*Cost[^{}]*)\}', read('trees'))]
    plots = [(int(number(b, 'MaxAnimals')), number(b, 'Cost')) for b in re.findall(r'\{([^{}]*MaxAnimals[^{}]*)\}', read('plotUpgrade'))]
    feed = {n: (number(b, 'MaxFruits'), number(b, 'EatPerSecond'))
            for n, b in re.findall(r'(\w+) = \{([^{}]*EatPerSecond[^{}]*)\}', read('feeding'))}
    tiers = [(number(b, 'Min'), number(b, 'Max'), number(b, 'Chance'))
             for b in re.findall(r'\{([^{}]*Min =[^{}]*Chance[^{}]*)\}', animal_text)]
    mutations = [(number(b, 'Multiplier'), number(b, 'Chance')) for b in re.findall(r'\{([^{}]*Chance[^{}]*Multiplier[^{}]*)\}', animal_text)]
    hatch = re.search(r'HatchTime = \{([^}]+)', animal_text)[1]
    offline = re.search(r'TreesConfig.Offline = \{([^}]+)', read('trees'))[1]
    sell_file = directory.parent / 'Economy/sellConfig.luau'
    egg_share = number(sell_file.read_text(encoding='utf-8-sig'), 'EggShare') if sell_file.exists() else .5
    return dict(animals=animals, zones=zones, weapons=weapons, stats=stats, trees=trees, plots=plots,
                feed=feed, tiers=tiers, mutations=mutations, multiplier=number(animal_text, 'IncomeMultiplier'),
                full_growth=number(read('feeding'), 'FullGrowth'), size_power=number(read('feeding'), 'SizePower'),
                mutation_power=number(read('feeding'), 'MutationPower'), base_speed=number(read('walkSpeed'), 'BaseWalkSpeed'),
                max_eggs=number(read('eggs'), 'MaxPlaced'), egg_share=egg_share,
                offline_rate=number(offline, 'Rate'), offline_hours=number(offline, 'MaxHours'),
                hatch={k: number(hatch, k) for k in ('Flat', 'Mid', 'MidExponent', 'HighExponent', 'HighMultiplier', 'Max')})


def simulate(c, seed, water_share=0.25, luck=True, strategy='balanced', until_max=False, attack_uptime=.75, select_best=True, offline_break=False, incoming_hits=.6):
    rng = random.Random(seed)
    t, cash, stored, fruits = 90., 0., 0., 60.
    tree, plot, weapon = 1, 0, 0  # free tutorial Apple Tree
    levels = dict(Damage=2, Health=1, MaxHealth=1, Speed=1, MaxCarry=1)
    limits = {n: int(s['MaxLevel']) for n, s in c['stats'].items()}
    purchases, spent = {}, dict.fromkeys([*levels, 'Tree', 'Plot', 'Weapon'], 0.)
    final_hatch = None
    returned = False
    milestones = [None] * 9
    milestones[0] = 0.
    owned, eggs = [], []
    max_gap, last_reward = 0., t

    def value(size):
        return size ** 1.7 if size <= 5 else (size / 5) ** 1.2 * 5 ** 1.7

    def make_animal(name, size=1., mutation=1.):
        a = c['animals'][name]
        maximum, rate = c['feed'][a['rarity']]
        return dict(name=name, size=size, mutation=mutation, fed=0.,
                    maxfruit=max(1, round(maximum * size ** c['size_power'] * mutation ** c['mutation_power'])),
                    rate=rate * mutation ** c['mutation_power'],
                    base=a['CashPerSecond'] * value(size) * mutation * c['multiplier'])

    owned.append(make_animal('Bunny'))

    def income(a):
        return a['base'] * (1 + c['full_growth'] * a['fed'] / a['maxfruit'])

    def advance(seconds):
        nonlocal t, stored
        stored += seconds * sum(income(a) for a in sorted(owned, key=income, reverse=True)[:c['plots'][plot][0]])
        t += seconds

    def reward():
        nonlocal last_reward, max_gap
        max_gap = max(max_gap, t - last_reward)
        last_reward = t

    while t < 6 * 3600:
        # One eight-hour break at 30 active minutes; only eggs and fruit advance.
        # Animal cash is earned online, so no offline cash is invented here.
        if offline_break and not returned and t >= 1800:
            returned = True
            fruits += math.floor(c['trees'][tree][0] * c['offline_rate'] * min(8, c['offline_hours']) * 3600)
            eggs = [(ready - 8 * 3600, animal) for ready, animal in eggs]
        cash += stored
        stored = 0
        for ready, a in eggs[:]:
            if ready <= t:
                owned.append(a)
                eggs.remove((ready, a))
                reward()
                if a['name'] in dict(c['zones'][-1]['odds']) and final_hatch is None:
                    final_hatch = t / 60
        owned.sort(key=income, reverse=True)
        while len(owned) > c['plots'][plot][0]:
            a = owned.pop()
            cash += c['animals'][a['name']]['SellValue'] * value(a['size']) * a['mutation'] * (1 + c['full_growth'] * a['fed'] / a['maxfruit'])
        # Saving for the next weapon takes priority; discretionary spending uses
        # at most 35% of the available wallet per purchase decision.
        for _ in range(20):
            if strategy != 'cheapest' and weapon + 1 < len(c['weapons']) and cash >= c['weapons'][weapon + 1]['cost']:
                weapon += 1
                cash -= c['weapons'][weapon]['cost']
                spent['Weapon'] += c['weapons'][weapon]['cost']
                purchases[c['weapons'][weapon]['name']] = t / 60
                reward()
                continue
            choices = []
            for n, level in levels.items():
                cap = min(limits[n], 1 + levels['MaxHealth'] * c['stats']['MaxHealth']['LevelsPerLevel']) if n == 'Health' else limits[n]
                if level < cap:
                    s = c['stats'][n]
                    choices.append((math.floor(s['cost'] * s['growth'] ** (level - 1)), n))
            if tree + 1 < len(c['trees']) and water_share > 0:
                choices.append((c['trees'][tree + 1][1], 'Tree'))
            if plot + 1 < len(c['plots']):
                choices.append((c['plots'][plot + 1][1], 'Plot'))
            if strategy == 'cheapest' and weapon + 1 < len(c['weapons']):
                choices.append((c['weapons'][weapon + 1]['cost'], 'Weapon'))
            cost, choice = min(choices, default=(math.inf, ''))
            budget_share = {'balanced': .35, 'saver': .15, 'cheapest': 1}[strategy]
            if weapon == len(c['weapons']) - 1:
                budget_share = 1
            if cost > cash * budget_share:
                break
            cash -= cost
            spent[choice] += cost
            if choice == 'Tree': tree += 1
            elif choice == 'Plot': plot += 1
            elif choice == 'Weapon': weapon += 1
            else: levels[choice] += 1
            label = c['weapons'][weapon]['name'] if choice == 'Weapon' else f'{choice}:{tree + 1 if choice == "Tree" else plot + 1 if choice == "Plot" else levels[choice]}'
            purchases[label] = t / 60
            reward()
        for a in owned:
            eaten = min(fruits, a['maxfruit'] - a['fed'])
            if eaten > 0:
                advance(eaten / a['rate'])
                a['fed'] += eaten
                fruits -= eaten
        w = c['weapons'][weapon]
        dps = w['damage'] / w['cooldown'] * (1 + c['stats']['Damage']['MultiplierPerLevel'] * (levels['Damage'] - 1)) * attack_uptime
        hp = c['stats']['Health']['BaseHealth'] + c['stats']['Health']['HealthPerLevel'] * (levels['Health'] - 1)
        viable = [i for i, z in enumerate(c['zones']) if z['hp'] / dps <= 45 and math.floor(z['hp'] / dps / 2) * z['damage'] * incoming_hits < hp]
        zone = max(viable, default=0)
        if milestones[zone] is None:
            milestones[zone] = t / 60
        complete = all(levels[n] == limits[n] for n in levels) and plot == len(c['plots']) - 1 and weapon == len(c['weapons']) - 1 and (water_share == 0 or tree == len(c['trees']) - 1)
        if (not until_max and zone == 8) or (until_max and complete and final_hatch is not None):
            return milestones, max_gap / 60, dict(purchases=purchases, spent=spent, maxed=t / 60 if complete else None, final_hatch=final_hatch)
        distance = 100 + sum(100 + 15 * i for i in range(zone)) + (100 + 15 * zone) / 2
        travel = 2 * distance / (c['base_speed'] * (1 + c['stats']['Speed']['MultiplierPerLevel'] * (levels['Speed'] - 1)))
        cycle = travel + c['zones'][zone]['hp'] / dps + 12
        advance(cycle)
        names, weights = zip(*c['zones'][zone]['odds'])
        drops = []
        for _ in range(5):
            name = rng.choices(names, weights)[0]
            size, mutation = 1., 1.
            if luck:
                boost = dict(Common=1, Uncommon=1.25, Rare=1.6, Epic=2.2, Legendary=3)[c['animals'][name]['rarity']]
                tier = rng.choices(c['tiers'], [x[2] * (boost if x[0] > 1.05 else 1) for x in c['tiers']])[0]
                size = rng.uniform(*tier[:2])
                while rng.random() < .01 and size * 2 <= 150: size *= 2
                mutation = rng.choices(c['mutations'], [x[1] for x in c['mutations']])[0][0]
            drops.append(make_animal(name, size, mutation))
        h = c['hatch']
        chosen = sorted(drops, key=lambda a: a['base'], reverse=True) if select_best else drops
        for a in chosen[:levels['MaxCarry']]:
            s = a['size']
            scale = 1 if s <= h['Flat'] else ((s / h['Flat']) ** h['MidExponent'] if s <= h['Mid'] else min((s / h['Mid']) ** h['HighExponent'] * h['HighMultiplier'], h['Max']))
            if len(eggs) < c['max_eggs']:
                eggs.append((t + c['animals'][a['name']]['GrowTime'] * scale, a))
            else:
                cash += c['animals'][a['name']]['SellValue'] * value(s) * a['mutation'] * c['egg_share']
        water_time = cycle * water_share / max(1 - water_share, .01)
        advance(water_time)
        # Conservative: no boost-button multiplier credited.
        fruits += water_time * c['trees'][tree][0]
    return milestones, max_gap / 60, dict(purchases=purchases, spent=spent, maxed=None, final_hatch=final_hatch)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--config-dir', type=Path, default=ROOT / 'src/shared/replicatedStorage/GameConfiguration/Gameplay')
    parser.add_argument('--full', action='store_true', help='Continue through the final hatch and all relevant upgrades')
    parser.add_argument('--seeds', type=int, default=40)
    parser.add_argument('--json', type=Path, help='Write results for purchase-timing analysis')
    args = parser.parse_args()
    c = read_config(args.config_dir)
    assert len(c['animals']) == 55 and len(c['zones']) == 9 and len(c['weapons']) == 12
    assert len(c['tiers']) == 11 and len(c['mutations']) == 5
    assert all(a['GrowTime'] > 0 and a['CashPerSecond'] > 0 for a in c['animals'].values())
    output = {}
    scenarios = [(0.25, True, 'balanced', .75, True, 'balanced'), (0.25, False, 'balanced', .75, True, 'normal-only stress'), (0, True, 'balanced', .75, True, 'no watering')]
    if args.full:
        scenarios += [(0.25, True, 'cheapest', .75, True, 'cheapest purchases'), (0.25, True, 'saver', .75, True, 'weapon saver'), (.25, True, 'balanced', .55, True, '55% attack uptime'), (.25, True, 'balanced', .55, False, 'casual combat and egg selection')]
        scenarios += [(.25, True, 'balanced', .75, True, 'return after eight hours')]
        scenarios += [(.25, True, 'balanced', .55, False, 'no dodging stress')]
    for water, luck, strategy, uptime, select_best, label in scenarios:
        runs = [simulate(c, seed, water, luck, strategy, args.full, uptime, select_best, label == 'return after eight hours', 1 if label == 'no dodging stress' else .6) for seed in range(args.seeds)]
        output[label] = runs
        times = [r[0][8] for r in runs if r[0][8] is not None]
        print(label, 'finished', len(times), f'/{args.seeds} within 6h')
        print('  zone medians (minutes):', [round(statistics.median(v), 1) if (v := [r[0][i] for r in runs if r[0][i] is not None]) else None for i in range(9)])
        if times:
            times.sort()
            print('  final-zone min / median / max:', *(round(x, 1) for x in (times[0], statistics.median(times), times[-1])))
        print('  median longest hatch/purchase gap:', round(statistics.median(r[1] for r in runs), 1), 'minutes')
        if args.full:
            for key in ('final_hatch', 'maxed'):
                values = [r[2][key] for r in runs if r[2][key] is not None]
                print(' ', key, 'count', len(values), 'median', round(statistics.median(values), 1) if values else None)
    if args.json:
        args.json.write_text(json.dumps(output, indent=2), encoding='utf-8')


if __name__ == '__main__':
    main()
