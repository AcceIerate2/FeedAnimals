--[[
	The new-player tutorial (TutorialService saves which step they're on; TutorialController shows it).
	Each step: its Objective (what to do) typed out in the one label at the top of the screen
	(StarterGui.Tutorial.Text) and kept up to date there, until its Goal is done.

	Goal:
		"KillBoss": help kill Zone's boss.
		"PickUpEgg": be carrying a boss egg (CarryService).
		"BringHome": bring a carried egg out of the zones (it's in their egg inventory).
		"PlaceEgg": place an egg on their plot. That egg grows in TutorialGrowTime instead of its usual time.
		"HatchEgg": have an animal out on their plot (a hatched one lands there once its reveal's done).
		"Water": have Amount Fruits (watering their tree).
		"Feed": feed any animal (with FillWith: feed one till it's full; while on this step, FillWith Fruits fill
			any animal right up, whatever it'd normally need).
		"CollectCash": collect their plot's cash button (what their animals have earned).
		"UpgradeTree": get their tree to Level.
		"UpgradeStat": get Stat (statUpgradeConfig) to Level.
		"BuyWeapon": own Weapon (weaponsConfig id).
	Free: what costs just TutorialConfig.Price while they're on this step (TutorialService:IsFree): "Tree",
		"Stat:<name>", "Weapon:<id>". Nothing is free: its button says "$1".
	WaitForCash (BuyWeapon): the step stays hidden (no text, beam or highlight) until their Cash reaches the
		weapon's Price, then it types out and guides them to it. They pay for it.
	Beam: what the guide beam points at from their character (TutorialController):
		"Boss" (Zone's boss, or its spawn while it's dead), "BossEgg" (the nearest egg on the ground in Zone),
		"Home" (their plot's spawn), "PlacedEgg" (an egg growing on their plot), "TreeChair", "Animal" (one of theirs),
		"TreeSign", "CashButton" (their plot's cash button), "UpgradeStand", "WeaponStand".
	Highlight: a button to light up (everything else dimmed) while Panel is open: Path from StarterGui (the panel's
	ScreenGui first). "{Weapon}"/"{Stat}" in it are the step's own. PriceLabel: a label on it that reads the tutorial price ("$1").
]]
-- Config
local notificationConfig = require(script.Parent.notificationConfig)

-- Objectives are white rich text with their key words coloured like notifications: Highlight (yellow) where to go
-- or what to press, Good (green) what they get or are aiming for, Bad (red) what to beat.
local go, good, bad = notificationConfig.Highlight, notificationConfig.Good, notificationConfig.Bad

local TutorialConfig = {}

TutorialConfig.Enabled = true
TutorialConfig.SkipIfHasAnimals = true -- saves from before the tutorial (they have animals) skip it
TutorialConfig.RestartInStudio = true -- true: every Studio playtest starts the tutorial again (for testing it)
TutorialConfig.TutorialGrowTime = 5 -- seconds their tutorial egg takes to grow
TutorialConfig.CheckInterval = 0.5 -- seconds between the server's checks of their objective

-- The typewriter.
TutorialConfig.Typewriter = {
	CharsPerSecond = 45,
	PunctuationPause = 0.18, -- extra seconds after . ! ? ,
	BlipEvery = 2, -- a blip sound every this many letters
	Blip = { Sound = "UI/Typewriter", Volume = 0.25, PitchMin = 0.95, PitchMax = 1.15 }, -- SoundService.src.Sfx/<Sound>
}

TutorialConfig.Sounds = {
	StepDone = nil :: string?, -- an objective done: silent (a path under SoundService.src.Sfx would play)
}

-- The trail from them to each step's target (its Beam), until they're within HideWithin of it. How it looks is all
-- the TutorialBeam template's own (ReplicatedStorage.Assets.Vfx): set it there.
TutorialConfig.Beam = {
	Template = "TutorialBeam",
	RefreshInterval = 0.25, -- seconds between looks for its target (eggs land, animals walk around)
	HideWithin = 8, -- studs: this close, the trail goes (a step's HideBeamWithin instead)
	AimBelowMiddle = 0.2, -- at a boss or animal it ends this share of its height below its middle (its belly)
}

-- The arrow bobbing over a step's target, on steps with Arrow = true (StarterGui.TutorialMarkerTemplate: how it looks is set there).
TutorialConfig.Marker = {
	Template = "TutorialMarkerTemplate",
	Gap = 1, -- studs from the top of the target to the arrow's tip (a step's MarkerGap instead: just over a label on it)
	BounceHeight = 0.35, -- share of the arrow's height it bobs up
	BounceSpeed = 4, -- bobs a second (roughly)
}

TutorialConfig.Highlight = { Padding = 8, SignDistance = 40 }
-- Where the tutorial text sits (its TUTORIAL title rides on top of it): as high as it goes with the title on screen
-- and the text under the top bar buttons, from phones to 4K (the pixels are for that bar, the share for the title).
-- This overrides the Position of StarterGui.Tutorial.Text: move it here.
TutorialConfig.TextPosition = UDim2.new(0.5, 0, 0.026, 48)
-- While the tutorial's text shows, notifications drop to just under it, this share of the screen's height below it.
TutorialConfig.NotificationGap = 0.015

TutorialConfig.Price = 1 -- cash a step's deal costs (Free on a step, and the first tree): never free
TutorialConfig.PriceText = "$1" -- what its button says

TutorialConfig.Steps = {
	{
		Goal = "KillBoss",
		Zone = "Zone1",
		Beam = "Boss",
		HideBeamWithin = 22, -- (it's big: the trail goes before they're in its face)
		Objective = `Kill the {bad("Boss")}!`,
	},
	{
		Goal = "PickUpEgg",
		Zone = "Zone1",
		Beam = "BossEgg",
		Objective = `Grab an {good("Egg")}!`,
	},
	{
		Goal = "BringHome",
		Beam = "Home",
		Objective = `Bring the egg {go("home")}!`,
	},
	{
		Goal = "PlaceEgg",
		Beam = "PlotMiddle", -- the middle of their plot
		Arrow = true,
		Objective = `Place the egg on {go("your plot")}!`,
	},
	{
		Goal = "HatchEgg",
		Beam = "ReadyEgg", -- (only once it's ready to hatch: nothing while they wait)
		Objective = `Wait and {go("hatch")} the egg!`,
	},
	{
		Goal = "CollectCash",
		Beam = "CashButton",
		Objective = `Collect your {good("cash")}!`,
	},
	{
		Goal = "UpgradeTree",
		Level = 1, -- the Berry Bush: Cost 1 (treesConfig), the tutorial price
		Beam = "TreeSign",
		Objective = `Unlock your first {go("tree")}!`,
	},
	{
		Goal = "Water",
		Amount = 30,
		Beam = "TreeChair",
		HideWhileSeated = true, -- (once they sit down to water, the trail and arrow go: they're doing it)
		Objective = `Water your {go("tree")}! ` .. good("{Fruits}/{Amount}"),
	},
	{
		Goal = "Feed",
		FillWith = 30, -- the Fruits from the Water step fill the animal right up (just on this step)
		FeedSeconds = 4, -- ...taking about this long, whatever the animal
		Beam = "Animal",
		HideWhileSeated = true, -- (no trail while they're still sat watering)
		-- Still sat at their tree when the Fruits come in (Water's done): stop watering first, the STOP button lit up.
		StopWatering = {
			Objective = `Tap {go("Stop")} to stop watering!`,
			Highlight = { Path = { "Watering", "Stop" } },
		},
		Objective = `Feed your {go("animal")}!`,
		Highlight = { Panel = "AnimalSelect", Path = { "AnimalSelect", "Holder", "Panel", "Feed" } },
	},
	{
		Goal = "UpgradeStat",
		Stat = "Damage",
		Level = 2,
		Free = "Stat:Damage",
		Beam = "UpgradeStand",
		Objective = `Upgrade your {good("Damage")}!`,
		Highlight = {
			Panel = "Upgrade",
			-- (The button says $1 by itself: StatUpgradeController.)
			Path = { "Panels", "Upgrade", "Content", "{Stat}", "Upgrade" },
		},
	},
	{
		Goal = "BuyWeapon",
		Weapon = "WoodenClub",
		WaitForCash = true, -- hidden until they can afford it, then it shows and guides them there
		Beam = "WeaponStand",
		Objective = `Buy a stronger {good("weapon")}!`,
		Highlight = {
			Panel = "Weapon",
			Path = { "Panels", "Weapon", "?", "{Weapon}", "BuyCash" },
		},
	},
}

-- After the tutorial: whenever they can afford a cash weapon that hits harder than everything they own, the beam
-- points to the Weapon stand and, in the Weapon panel, the strongest such weapon's buy button is highlighted. No text: the tutorial's
-- BuyWeapon step above is the only time it's explained.
TutorialConfig.WeaponGuide = {
	Enabled = true,
	Beam = "WeaponStand",
	Highlight = { Panel = "Weapon", Path = { "Panels", "Weapon", "?", "{Weapon}", "BuyCash" } },
}

return TutorialConfig
