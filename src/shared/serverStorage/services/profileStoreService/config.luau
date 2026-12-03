return {
	-- Renaming a store starts everyone over with fresh data, so only change these on purpose.
	StoreName = "PlayerData",
	StudioStoreName = "PlayerData_Studio",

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
		PendingHatches = {}, -- mystery eggs mid-roll: [uid] = { Animal, Mutation, Weight }, theirs once it lands (or they rejoin)
		Animals = {}, -- [uid] = { Animal, Active, Weight, Mutation } (Weight: its size, animalsConfig.Size; missing = 1)
		AnimalCash = 0, -- what their animals have earned, waiting on the plot's cash button to be collected
		DiscoveredAnimals = {}, -- the Index: [animalId] = true for every animal they've ever had
		ClaimedIndexRewards = {}, -- [animalId] = true after its first-discovery cash and fruit reward

		TreeLevel = 0, -- their fruit tree (treesConfig.Levels; 0 = none yet: the tutorial unlocks the first for free)
		Fruits = 0, -- the Fruits currency: from watering their tree, spent feeding animals (treesConfig; no limit)
		FruitBarGoal = 0, -- the most Fruits they've ever held: the top of the HUD Fruits bar (only ever goes up)
		FruitBoostUntil = 0, -- (old single x2 Fruits boost: counted as one stack until it ends)
		FruitBoostLevel = 0, -- the permanent Fruit Boost level they own (treesConfig.FruitBoost.Levels; 0 = none)
		FruitBoostStacks = {}, -- (old timed x2 Fruits) each purchase's unix end time, running out
		CashBoostUntil = 0, -- the x2 Cash boost (Robux) runs until this unix time
		BonusHealth = 0, -- max health added for good by Health packs (Robux), on top of their Health level
		StarterPackBought = false, -- the one-time Starter Pack
		FreeGiftClaimed = false, -- the once-only Free Fruits for group members (freeGiftConfig)
		FirstPlayed = 0, -- unix time they first joined (the Starter Pack shows for their first shopConfig WindowHours)
		ShopEggPity = 0, -- Lava Eggs hatched in a row without a Lucky animal (mysteryEggsConfig Pity) -- the x2 Fruit boost (Robux) runs until this unix time; it keeps counting down while they're away
		PendingOfflineCash = 0, -- cash their animals earned while they were away, waiting on the Welcome Back panel
		PendingOfflineFruits = 0, -- (old) offline Fruits from before offline earnings were cash: handed over on join
		LastOfflineClaim = 0, -- the offline cash they last claimed, which a Double It paid for just after still doubles
		LastOfflineSeconds = 0, -- how long they were away last time (for that panel)

		LastSeen = 0,
		JoinedBefore = false,
		TutorialStep = 1, -- which tutorialConfig.Steps they are on
		TutorialDone = false,

		SkipCredits = {}, -- [rarity or "All"] = free Skips (or Grow Alls) owed from paid ones that had nothing left to skip
		PurchaseHistory = {},
	},
}
