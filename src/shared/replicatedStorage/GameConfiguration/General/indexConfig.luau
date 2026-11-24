local IndexConfig = {}

-- Animals you've had show on their rarity colour; the rest are silhouettes with a hidden name.
IndexConfig.HiddenName = "???"
IndexConfig.SilhouetteColor = Color3.new(0, 0, 0)
-- How much darker a discovered card's rarity colour is (0 = the rarity colour, 1 = black), top and bottom.
IndexConfig.CardShade = { Top = 0.25, Bottom = 0.5 }
-- How far each card's camera sits from its animal, in animal sizes (smaller = bigger animal in the card).
IndexConfig.PreviewDistance = 1.05
IndexConfig.CommonColor = Color3.fromRGB(145, 145, 145)
-- The "Unlocked: 12/72" bar turns into a green CLAIM ALL button while any found animal's reward is waiting.
IndexConfig.ClaimAll = {
	Top = Color3.fromRGB(180, 255, 90),
	Bottom = Color3.fromRGB(50, 210, 0),
	Backing = Color3.fromRGB(40, 170, 0), -- behind the book icon
	Text = "CLAIM ALL! (%d)",
	Claiming = "CLAIMING...",
}
-- The red number on the HUD's Index button: how many found animals have a reward waiting (99+ past 99).
IndexConfig.BadgeMax = 99
-- One-time collection bonuses. Cash: like ClimbForAnimals, each animal's first discovery pays CashSeconds of its own
-- income (so a rebalance of animal income carries it along). Fruits: each zone's budget, split across its animals.
IndexConfig.CashSeconds = 100
IndexConfig.Rewards = {
	Zone1 = { Fruits = 100 },
	Zone2 = { Fruits = 300 },
	Zone3 = { Fruits = 900 },
	Zone4 = { Fruits = 2_000 },
	Zone5 = { Fruits = 5_000 },
	Zone6 = { Fruits = 10_000 },
	Zone7 = { Fruits = 25_000 },
	Zone8 = { Fruits = 60_000 },
	Zone9 = { Fruits = 150_000 },
}

IndexConfig.Zones = {
	Zone1 = { Name = "Meadow", Image = "rbxassetid://131810852546907" },
	Zone2 = { Name = "Farm", Image = "rbxassetid://76228011752279" },
	Zone3 = { Name = "Nuclear", Image = "rbxassetid://124220558496878" },
	Zone4 = { Name = "Desert", Image = "rbxassetid://80300736350650" },
	Zone5 = { Name = "Snow", Image = "rbxassetid://88672940063573" },
	Zone6 = { Name = "Candy", Image = "rbxassetid://139738468374412" },
	Zone7 = { Name = "Lava", Image = "rbxassetid://85260637467640" },
	Zone8 = { Name = "Ocean", Image = "rbxassetid://107944490540060" },
	Zone9 = { Name = "Space", Image = "rbxassetid://119364503203146" },
}

-- Each animal's first-discovery reward.
IndexConfig.AnimalRewards = {}
local zones = require(script.Parent.Parent.Gameplay.zonesConfig)
local animals = require(script.Parent.Parent.Gameplay.animalsConfig)
for _, zone in zones.Zones do
	local ids = {}
	for id in zones.EggOdds(zone) do table.insert(ids, id) end
	table.sort(ids)
	local budget = IndexConfig.Rewards[zone.Zone]
	for position, id in ids do
		IndexConfig.AnimalRewards[id] = {
			Zone = zone.Zone,
			Cash = animals.Animals[id].CashPerSecond * IndexConfig.CashSeconds,
			Fruits = math.floor(budget.Fruits / #ids) + (if position <= budget.Fruits % #ids then 1 else 0),
		}
	end
end

function IndexConfig.IsClaimed(claimed, animalId)
	local reward = IndexConfig.AnimalRewards[animalId]
	-- Old zone claims already paid the entire budget; don't grant those twice.
	return claimed[animalId] == true or (reward ~= nil and claimed[reward.Zone] == true)
end

return IndexConfig
