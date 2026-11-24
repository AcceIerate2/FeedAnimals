-- Run as an Edit-mode Studio command. Uses disposable copies, never player profiles.
local root = game:GetService("ReplicatedStorage").src.GameConfiguration
local copy = root:Clone()
copy.Name = "ProgressionValidation"
copy.Parent = root.Parent
local ok, result = xpcall(function()
    local g = copy.Gameplay
    local animals = require(g.animalsConfig)
    local eggs = require(g.eggsConfig)
    local stats = require(g.statUpgradeConfig)
    local trees = require(g.treesConfig)
    local plots = require(g.plotUpgradeConfig)
    local weapons = require(g.weaponsConfig)
    local zones = require(g.zonesConfig)
    local feeding = require(g.feedingConfig)
    local sell = require(copy.Economy.sellConfig)
    local offline = require(copy.Economy.offlineConfig)
    local checks = 0
    local function check(condition, message)
        checks += 1
        assert(condition, message)
    end
    for _, name in {"animalsConfig", "eggsConfig", "statUpgradeConfig", "treesConfig", "plotUpgradeConfig", "weaponsConfig", "zonesConfig", "feedingConfig"} do
        local fn, err = loadstring(g[name].Source)
        check(fn ~= nil, name .. ": " .. tostring(err))
    end
    local previousPrice, previousDps = -1, 0
    local cashWeapons = 0
    for _, weapon in weapons.Weapons do
        if not weapon.Exclusive then
            cashWeapons += 1
            local dps = weapon.Damage / weapon.Cooldown
            check(weapon.Price > previousPrice, weapon.Id .. " price order")
            check(previousDps == 0 or dps >= previousDps * 2 - 0.001, weapon.Id .. " meaningful DPS upgrade")
            previousPrice, previousDps = weapon.Price, dps
        end
    end
    check(cashWeapons == 12, "cash weapon coverage")
    check(weapons.Get("Sword").Damage == 11000 and weapons.Get("Trident").Price == 250000000000000, "latest weapon config synced")
    for name, stat in stats.Stats do
        local previous = 0
        for level = 1, stat.MaxLevel - 1 do
            local price = stats.GetCost(name, level)
            check(price > previous and price < math.huge and price % 1 == 0, name .. " cost curve")
            previous = price
        end
    end
    check(stats.GetCost("Damage", 1) == 5300 and stats.GetCost("MaxHealth", 1) == 21000 and stats.GetCost("Speed", 1) == 5000, "latest stat config synced")
    check(stats.GetCarry(1) == 1 and stats.GetCarry(5) == 5, "saved carry levels keep their benefits")
    check(stats.GetHealth(41) == 2100 and stats.GetHealthCap(20) == 41, "health remains attainable")
    for _, levels in {trees.Levels, plots.Levels} do
        local previous = -1
        for _, level in levels do
            check(level.Cost > previous or level.Cost == 0, "tree/plot price order") -- 0 = a free upgrade (the first tree)
            previous = level.Cost
        end
    end
    check(trees.Levels[8].Amount == 170 and plots.Levels[8].Cost == 70000000000000 and trees.Levels[8].Cost == 100000000000000, "latest tree/plot config synced")
    for level = 1, trees.MaxLevel do
        check(offline.OfflineCash(1000, 59) == 0, "offline minimum")
        check(offline.OfflineCash(1000, 10 * 3600) == offline.OfflineCash(1000, 80 * 3600), "offline cap")
        local tree, lower = trees.Levels[level], trees.Levels[level - 1]
        check(typeof(tree.Interval) == "number" and tree.Interval > 0, "tree interval set")
        check(not lower or (tree.Interval < lower.Interval and tree.Amount > lower.Amount), "better trees pay faster and more")
    end
    local animalCount = 0
    for id, animal in animals.Animals do
        animalCount += 1
        check(animal.SellValue == animal.CashPerSecond * 60, id .. " sell ladder")
        check(animal.CashPerSecond >= 1, id .. " earns")
        for _, size in {0.1, 1, 2, 6, 35, 150} do
            local lastIncome = 0
            for _, mutation in {"Normal", "Gold", "Toxic", "Ruby", "Diamond"} do
                local income = animals.Income(id, size, mutation)
                check(income >= lastIncome and income < math.huge, id .. " mutation income order")
                local maxFruit = feeding.MaxFruits(id, size, mutation)
                local fedWeight = feeding.WeightAt(size, maxFruit, maxFruit)
                check(maxFruit >= 1 and feeding.EatPerSecond(id, mutation) > 0, id .. " food bounds")
                check(math.abs(fedWeight - size * 3) < 0.0011, id .. " feeding still triples size")
                check(animals.Income(id, fedWeight, mutation, size) >= income, id .. " feeding never reduces income")
                check(eggs.GrowTimeFor(eggs.EggId(id, mutation), size) >= animal.GrowTime, id .. " hatch duration")
                check(sell.AnimalValue(id, size, mutation) >= 0, id .. " valid sale")
                lastIncome = income
            end
        end
    end
    check(animalCount == 72, "animal coverage") -- 8 per zone (Animal Pack 4.0 additions)
    for _, zone in zones.Zones do
        local kinds = 0
        for id in zones.EggOdds(zone) do
            kinds += 1
            check(animals.Animals[id] ~= nil, zone.Zone .. " drops a real animal")
        end
        check(kinds == 8, zone.Zone .. " drops 8 kinds (a full index row)")
    end
    local entryWeapons = {"Stick", "BoneClub", "Pitchfork", "Machete", "Spear", "Sword", "IceSword", "Firebrand", "Trident"}
    local maximumHealth = stats.GetHealth(stats.Stats.Health.MaxLevel)
    for i, zone in zones.Zones do
        local weapon = weapons.Get(entryWeapons[i])
        local dps = weapon.Damage / weapon.Cooldown * stats.GetMultiplier("Damage", stats.Stats.Damage.MaxLevel) * 0.55
        local fightTime = zone.Boss.Health / dps
        check(fightTime <= 45, zone.Zone .. " intended weapon viable at 55% uptime")
        check(math.floor(fightTime / zone.Boss.AttackInterval) * zone.Boss.Damage < maximumHealth, zone.Zone .. " survivable with max health without dodging")
        local weight = 0
        for id, chance in zone.Egg.Odds do
            check(animals.Animals[id] ~= nil and chance > 0, zone.Zone .. " valid loot")
            weight += chance
        end
        check(weight > 0 and zone.Egg.Amount >= stats.GetCarry(stats.Stats.MaxCarry.MaxLevel), zone.Zone .. " loot capacity")
        if zone.Egg.MaxSize then
            for id in zone.Egg.Odds do
                for _ = 1, 500 do
                    check(animals.RollWeight(id, zone.Egg.MaxSize) <= zone.Egg.MaxSize, zone.Zone .. " egg size cap")
                end
            end
        end
    end
    return string.format("PASS: %d economy checks, 72 animals, 12 cash weapons, 9 viable bosses; no player profiles touched.", checks)
end, debug.traceback)
copy:Destroy()
if not ok then error(result) end
return result

