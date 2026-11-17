from pathlib import Path
import re

root = Path('src/shared/replicatedStorage/GameConfiguration/Gameplay')

def edit(filename, transform):
    path = root / (filename + 'Config.luau')
    source = path.read_text(encoding='utf-8-sig')
    path.write_text(transform(source), encoding='utf-8')

def fields(body, values):
    for key, value in values.items():
        text = f'{value:_}' if isinstance(value, int) else str(value)
        body, count = re.subn(r'(\b' + key + r'\s*=\s*)[\d_.]+', lambda m: m[1] + text, body)
        assert count == 1, (key, count)
    return body

stats = {
    'Damage': dict(BaseCost=1250, CostGrowth=1.25),
    'Speed': dict(BaseCost=800, CostGrowth=1.55),
    'Health': dict(BaseCost=450, CostGrowth=1.3),
    'MaxHealth': dict(BaseCost=5000, CostGrowth=1.65),
}
def stat_edit(s):
    for name, values in stats.items():
        s = re.sub(r'(\b' + name + r' = \{)([^{}]*)(\})', lambda m: m[1] + fields(m[2], values) + m[3], s)
    return s
edit('statUpgrade', stat_edit)

prices = dict(WoodenClub=500, BoneClub=4000, Shovel=16000, Pitchfork=60000, Machete=220000,
              Spear=850000, Axe=2800000, Sword=8000000, IceSword=45000000, Firebrand=210000000, Trident=800000000)
def weapon_edit(s):
    # Bound by the next Id so nested animation tables do not end the match.
    for name, price in prices.items():
        pattern = r'(\bId = "' + name + r'".*?)(?=\bId = "|\Z)'
        s = re.sub(pattern, lambda m: fields(m[1], dict(Price=price, **({'Damage':11000} if name == 'Sword' else {}))), s, flags=re.S)
    return s
edit('weapons', weapon_edit)

tree_values = {'OrangeTree':(12,25000),'PeachTree':(22,220000),'BananaPalm':(38,1800000),
               'MangoTree':(65,12000000),'GoldenAppleTree':(105,75000000),'CrystalTree':(170,1200000000)}
def tree_edit(s):
    for name, (amount,cost) in tree_values.items():
        s = re.sub(r'\{[^\n]*Model = "'+name+r'"[^\n]*\}', lambda m: fields(m[0],dict(Amount=amount,Cost=cost)), s)
    return s
edit('trees',tree_edit)

plot_costs = {10:12000,12:110000,14:900000,16:5500000,18:26000000,20:115000000,22:1000000000}
def plot_edit(s):
    for capacity,cost in plot_costs.items():
        s = re.sub(r'\{ MaxAnimals = '+str(capacity)+r',[^\n]*\}', lambda m: fields(m[0],dict(Cost=cost)), s)
    return s
edit('plotUpgrade',plot_edit)

def feeding_edit(s):
    for rarity,rate in dict(Common=30,Uncommon=60,Rare=110,Epic=220,Legendary=450).items():
        s = re.sub(r'\b'+rarity+r' = \{[^{}]*\}',lambda m:fields(m[0],dict(EatPerSecond=rate)),s)
    return s
edit('feeding',feeding_edit)

def zone_edit(s):
    health={1:100,2:2000,3:15000,4:70000,5:170000,6:1100000,7:3200000,8:8000000,9:20000000}
    damage={1:5,2:12,3:22,4:35,5:50,6:70,7:85,8:95,9:100}
    for zone in health:
        s=re.sub(r'(\bZone = "Zone'+str(zone)+r'".*?)(?=\bZone = "|\n}\n)',lambda m:fields(m[1],dict(Health=health[zone],Damage=damage[zone])),s,flags=re.S)
    return s
edit('zones',zone_edit)
