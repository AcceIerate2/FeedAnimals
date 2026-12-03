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

-- The guide beam (ReplicatedStorage.Assets.Vfx.TutorialBeam: a placeholder until the real texture's in).
TutorialConfig.Beam = {
	Template = "TutorialBeam",
	RefreshInterval = 0.25, -- seconds between looks for its target (eggs land, animals walk around)
	HideWithin = 8, -- studs: once they're this close to the target, the beam goes away
}

TutorialConfig.Highlight = { Padding = 8 }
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
		Objective = `Follow the {go("beam")} and defeat the {bad("Bunny")}`,
	},
	{
		Goal = "PickUpEgg",
		Zone = "Zone1",
		Beam = "BossEgg",
		Objective = `Grab an {good("Egg")} the Boss Dropped`,
	},
	{
		Goal = "BringHome",
		Beam = "Home",
		Objective = `Carry the egg {go("out of the zone")} to keep it`,
	},
	{
		Goal = "PlaceEgg",
		Beam = "Home",
		Objective = `Click on {go("your plot")} to place your egg`,
	},
	{
		Goal = "HatchEgg",
		Beam = "PlacedEgg",
		Objective = `{go("Hatch")} your egg when it's ready`,
	},
	{
		Goal = "CollectCash",
		Beam = "CashButton",
		Objective = `Your animal made {good("cash")}! Step on the {go("cash button")} to collect it`,
	},
	{
		Goal = "UpgradeTree",
		Level = 1, -- the Berry Bush: Cost 1 (treesConfig), the tutorial price
		Beam = "TreeSign",
		Objective = `{go("Unlock")} your first tree for {good("$1")}`,
	},
	{
		Goal = "Water",
		Amount = 30,
		Beam = "TreeChair",
		Objective = `Sit by {go("your tree")} to water it: ` .. good("{Fruits}/{Amount}") .. " Fruits",
	},
	{
		Goal = "Feed",
		FillWith = 30, -- the Fruits from the Water step fill the animal right up (just on this step)
		FeedSeconds = 5, -- ...taking about this long, whatever the animal
		Beam = "Animal",
		Objective = `Walk up to your animal and press {go("Feed")} until it's {good("full")}`,
		Highlight = { Panel = "AnimalSelect", Path = { "AnimalSelect", "Holder", "Panel", "Feed" } },
	},
	{
		Goal = "UpgradeStat",
		Stat = "Damage",
		Level = 2,
		Free = "Stat:Damage",
		Beam = "UpgradeStand",
		Objective = `Go to the {go("Upgrade stand")} and upgrade your {good("Damage")}`,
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
		Objective = `You can afford the {good("Wooden Club")}! Buy it at the {go("Weapon stand")}`,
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
