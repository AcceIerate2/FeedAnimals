return {
	-- Renaming a store starts everyone over with fresh data, so only change these on purpose.
	StoreName = "PlayerData3",
	StudioStoreName = "PlayerData_Studio2",

	DataTemplate = {
		Cash = 0,
		Health = 100,

		PlotLevel = 1,
		DamageLevel = 1,
		SpeedLevel = 1,
		HealthLevel = 1, -- statUpgradeConfig.Stats.Health
		MaxHealthLevel = 1, -- statUpgradeConfig.Stats.MaxHealth (how many Health levels they can buy)
		MaxCarryLevel = 1, -- statUpgradeConfig.Stats.MaxCarry (how many boss eggs they can carry home at once)
		OwnedWeapons = { Stick = true },
		EquippedWeapon = "Stick",
		Eggs = {}, -- egg inventory: [eggId] = count (eggsConfig ids: "Bear", "Bear:Gold")
		EggWeights = {}, -- each held egg's weight: [eggId] = { weight, ... } (eggsConfig.HeldWeights)
		PlacedEggs = {}, -- growing on the plot: [uid] = { Egg, Offset = { x, y, z } from the plot pivot, PlacedAt, Weight }
		Animals = {}, -- [uid] = { Animal, Active, Weight, Mutation } (Weight: its size, animalsConfig.Size; missing = 1)
		AnimalCash = 0, -- what their animals have earned, waiting on the plot's cash button to be collected
		DiscoveredAnimals = {}, -- the Index: [animalId] = true for every animal they've ever had
		ClaimedIndexRewards = {}, -- [animalId] = true after its first-discovery cash and fruit reward

		TreeLevel = 1, -- their fruit tree (treesConfig.Levels)
		Fruits = 0, -- the Fruits currency: from watering their tree, spent feeding animals (treesConfig; no limit)
		FruitBarGoal = 0, -- the most Fruits they've ever held: the top of the HUD Fruits bar (only ever goes up)
		PendingOfflineFruits = 0, -- earned while away, waiting on the Welcome Back panel to be claimed
		LastOfflineSeconds = 0, -- how long they were away last time (for that panel)

		LastSeen = 0,
		JoinedBefore = false,
		TutorialStep = 1, -- which tutorialConfig.Steps they are on
		TutorialDone = false,

		PurchaseHistory = {},
	},
}
