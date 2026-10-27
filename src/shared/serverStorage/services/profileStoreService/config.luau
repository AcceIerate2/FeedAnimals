return {
	-- Renaming a store starts everyone over with fresh data, so only change these on purpose.
	StoreName = "PlayerData",
	StudioStoreName = "PlayerData_Studio2",

	DataTemplate = {
		Cash = 500000,
		Health = 100,

		PlotLevel = 1,
		DamageLevel = 1,
		SpeedLevel = 1,
		OwnedWeapons = { Slap = true },
		EquippedWeapon = "Slap",
		Eggs = {}, -- egg inventory: [eggId] = count
		EggWeights = {}, -- each held egg's weight: [eggId] = { weight, ... } (eggsConfig.HeldWeights)
		PlacedEggs = {}, -- growing on the plot: [uid] = { Egg, Offset = { x, y, z } from the plot pivot, PlacedAt, Weight }
		Bees = {}, -- [uid] = { Bee, Active, Weight } (Weight: its size, beesConfig.Size; missing = 1)
		BeeCash = 0, -- what their bees have earned, waiting on the plot's cash button to be collected
		DiscoveredBees = {}, -- the Index: [beeId] = true for every bee they've ever had

		LastSeen = 0,
		JoinedBefore = false,

		PurchaseHistory = {},
	},
}
