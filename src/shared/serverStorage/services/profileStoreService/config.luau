return {
	-- Renaming a store starts everyone over with fresh data, so only change these on purpose.
	StoreName = "PlayerData",
	StudioStoreName = "PlayerData_Studio2",

	DataTemplate = {
		Cash = 0,
		Health = 100,

		PlotLevel = 1,
		DamageLevel = 1,
		SpeedLevel = 1,
		HealthLevel = 1, -- statUpgradeConfig.Stats.Health
		MaxHealthLevel = 1, -- statUpgradeConfig.Stats.MaxHealth (how many Health levels they can buy)
		OwnedWeapons = { Stick = true },
		EquippedWeapon = "Stick",
		Eggs = {}, -- egg inventory: [eggId] = count (eggsConfig ids: "Bear", "Bear:Gold")
		EggWeights = {}, -- each held egg's weight: [eggId] = { weight, ... } (eggsConfig.HeldWeights)
		PlacedEggs = {}, -- growing on the plot: [uid] = { Egg, Offset = { x, y, z } from the plot pivot, PlacedAt, Weight }
		Animals = {}, -- [uid] = { Animal, Active, Weight, Mutation } (Weight: its size, animalsConfig.Size; missing = 1)
		AnimalCash = 0, -- what their animals have earned, waiting on the plot's cash button to be collected
		DiscoveredAnimals = {}, -- the Index: [animalId] = true for every animal they've ever had

		TreeLevel = 1, -- their fruit tree (treesConfig.Levels)
		TreeFruit = 0, -- Fruits on their tree when TreeUpdatedAt was saved (it grows from there: treesConfig.Filled)
		TreeUpdatedAt = 0, -- server time; 0 = starts growing when their plot loads
		Fruits = 0, -- the Fruits currency: harvested from their tree, spent feeding animals (treesConfig)

		LastSeen = 0,
		JoinedBefore = false,

		PurchaseHistory = {},
	},
}
