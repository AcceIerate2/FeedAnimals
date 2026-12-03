local AnalyticsConfig = {}

--[[
	Funnels for the Creator Dashboard (MetricsService logs them, server only; nothing sends from Studio). Roblox allows
	the onboarding funnel plus 9 more, 100 steps each. Once live, DON'T renumber or reuse a step: the dashboard keeps
	its history by number. Add new steps on the end.

	Onboarding: step 1 is joining with the tutorial ahead of them; then one step per tutorialConfig.Steps entry (in
	order, named by its Goal below), so the last is the tutorial done. It's tagged with their device (Phone, Tablet,
	PC, Console), which the dashboard can split it by.
]]
AnalyticsConfig.Enabled = true
AnalyticsConfig.PrintInStudio = true -- prints each event in Studio's output instead (Roblox drops Studio events)
AnalyticsConfig.DeviceWait = 10 -- seconds onboarding's first step waits for their screen to say what device it is
AnalyticsConfig.AffordCheckInterval = 10 -- seconds between checks of what each player can afford (Could Afford steps)
AnalyticsConfig.BossEggWindow = 120 -- seconds after a boss kill that grabbing an egg counts for its Boss Fight
AnalyticsConfig.ReportsPerMinute = 40 -- most client reports (panels, prompts) the server takes from one player

-- Onboarding step names, by tutorial Goal (step 1 is "Joined").
AnalyticsConfig.TutorialStepNames = {
	KillBoss = "Boss Defeated",
	PickUpEgg = "Egg Picked Up",
	BringHome = "Egg Brought Home",
	PlaceEgg = "Egg Placed",
	HatchEgg = "Egg Hatched",
	CollectCash = "Cash Collected",
	UpgradeTree = "Tree Unlocked",
	Water = "Tree Watered",
	Feed = "Animal Fed",
	UpgradeStat = "Damage Upgraded",
	BuyWeapon = "First Weapon Bought",
}

-- The 9 repeating funnels: their dashboard names and steps (in order).
AnalyticsConfig.Funnels = {
	-- Each boss egg, from grabbing it to hatching it (eggs carried over from an earlier session aren't followed).
	EggLoop = { Name = "Egg Loop", Steps = { "Picked Up", "Brought Home", "Placed", "Hatched" } },
	-- Each player in each boss fight. Split by zone.
	BossFight = { Name = "Boss Fight", Steps = { "Hit Boss", "Boss Killed", "Grabbed Egg" } },
	-- Each tree level: having the one before, having the cash for it, buying it (split by Cash or Robux).
	TreeUpgrade = { Name = "Tree Upgrade", Steps = { "Reached Previous Level", "Could Afford", "Upgraded" } },
	PlotUpgrade = { Name = "Plot Upgrade", Steps = { "Reached Previous Level", "Could Afford", "Upgraded" } },
	-- Each weapon: first having the cash for it, opening the weapon stand after, buying it.
	WeaponUnlock = { Name = "Weapon Unlock", Steps = { "Could Afford", "Opened Weapon Stand", "Bought" } },
	-- Each Robux prompt. Split by where it was opened (Source) and the product.
	RobuxPrompt = { Name = "Robux Prompt", Steps = { "Prompt Shown", "Purchased" } },
	-- Each Welcome Back panel (offline earnings) and its Double It! offer.
	WelcomeBack = { Name = "Welcome Back", Steps = { "Panel Shown", "Pressed Double", "Double Bought" } },
	-- Each time they sit down to water: earning Fruits, then feeding an animal with them.
	Watering = { Name = "Watering", Steps = { "Sat Down", "Earned Fruits", "Fed An Animal" } },
	-- The one-time Free Fruits gift (join the group to claim).
	FreeFruits = { Name = "Free Fruits", Steps = { "Saw Gift", "Pressed Claim", "Claimed" } },
}

--[[
	Economy dashboard: every Cash and Fruits gain (Source) and spend (Sink), with what it was for (its SKU, e.g.
	"Tree Upgrade", "Animal Income"). Don't rename currencies or SKUs once live: the dashboard keeps history by name.
	Batched: SKUs that tick in all the time (every second or every bite) are added up and logged once every
	BatchSeconds per player (and when they leave), so they stay inside Roblox's rate limit (120 + 20 per player a
	minute, shared by every analytics event).
]]
AnalyticsConfig.Economy = {
	Enabled = true,
	BatchSeconds = 60,
	Batched = {
		["Animal Income"] = true,
		Watering = true,
		Feeding = true,
	},
}

-- What a client may report (anything else is ignored).
AnalyticsConfig.Devices = { Phone = true, Tablet = true, PC = true, Console = true }
AnalyticsConfig.Panels = {
	Weapon = true,
	Sell = true,
	Upgrade = true,
	Shop = true,
	OfflineEarnings = true,
	Index = true,
	FreeFruits = true,
}
-- Where a Robux prompt can be opened from (the controller that opened it).
AnalyticsConfig.PromptSources = {
	Shop = true,
	TreeSign = true,
	PlotSign = true,
	WeaponStand = true,
	StatUpgrade = true,
	FruitBoost = true,
	BoostDisplay = true, -- the bottom-right Fruit Boost entry
	BossSkip = true, -- the Skip button under a boss respawn countdown
	OfflineEarnings = true,
	EggSkip = true,
	Gift = true,
	Other = true,
}

return AnalyticsConfig
