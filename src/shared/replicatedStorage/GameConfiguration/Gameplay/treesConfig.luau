local TreesConfig = {}

--[[
	The fruit tree: every plot's owner has one, on their plot's TreeSpot (just outside its front fence), with a chair
	in front of it facing it. It only gives fruit while they water it: sitting on its chair, they water it with a
	watering can and get its Amount of Fruits every second, straight into their Fruits (the one fruit currency; no
	limit to how many they hold). While they're away (offline) it keeps going at Offline.Rate of that, and when they
	come back a Welcome Back panel lets them claim it (or double it with Robux). Feeding an animal (its Feed button)
	spends them (feedingConfig).

	Levels: one entry per tree level, in order (level 1 is what everyone starts with). Upgrading swaps the tree's
	model and its chair for the next level's: it gives more a second.
	Name: shown on the sign and the label.
	Model: the tree's model in ReplicatedStorage.Assets.Trees (its pivot is the bottom of its trunk; FruitSpot
	attachments show its fruit, a Label attachment is where its label goes).
	Chair: its chair's model in ServerStorage.Assets.TreeChairs (a Model with a Seat in it, its front facing -Z).
	Fruit: which fruit hangs on it (TreesConfig.FruitLooks; just for show, they're all Fruits).
	Amount: Fruits a second while watering it (its rate; offline earnings and the progression checks use it).
	Interval: seconds between each lot while watering: better trees pay out more often (each lot is Amount x
	Interval, any fraction carried over to the next so the rate is exact).
	Cost: cash to upgrade TO this level (level 1 is what you start with; 0 = a free upgrade: the sign says FREE and
	has no Robux button).
	ProductId: Developer Product that buys the upgrade TO this level with Robux. 0 = not set up yet: the sign
	shows DisplayPrice and the Robux button says "coming soon".
]]
TreesConfig.Levels = {
-- Midgame trees support feeding while progressing; Crystal is an optional final-zone collection upgrade.
	{ Name = "Berry Bush", Model = "BerryBush", Chair = "StumpStool", Fruit = "Berry", Amount = 3, Interval = 1.6, Cost = 0, ProductId = 0, DisplayPrice = 0 },
	{ Name = "Apple Tree", Model = "AppleTree", Chair = "WoodenChair", Fruit = "Apple", Amount = 6, Interval = 1.4, Cost = 0, ProductId = 0, DisplayPrice = 49 },
	{ Name = "Orange Tree", Model = "OrangeTree", Chair = "WoodenArmchair", Fruit = "Orange", Amount = 12, Interval = 1.2, Cost = 25_000, ProductId = 0, DisplayPrice = 79 },
	{ Name = "Peach Tree", Model = "PeachTree", Chair = "CushionChair", Fruit = "Peach", Amount = 22, Interval = 1.05, Cost = 220_000, ProductId = 0, DisplayPrice = 99 },
	{ Name = "Banana Palm", Model = "BananaPalm", Chair = "BambooChair", Fruit = "Banana", Amount = 38, Interval = 0.9, Cost = 1_800_000, ProductId = 0, DisplayPrice = 149 },
	{ Name = "Mango Tree", Model = "MangoTree", Chair = "RoyalChair", Fruit = "Mango", Amount = 65, Interval = 0.8, Cost = 12_000_000, ProductId = 0, DisplayPrice = 199 },
	{ Name = "Golden Apple Tree", Model = "GoldenAppleTree", Chair = "GoldenThrone", Fruit = "GoldenApple", Amount = 105, Interval = 0.7, Cost = 75_000_000, ProductId = 0, DisplayPrice = 249 },
	{ Name = "Crystal Tree", Model = "CrystalTree", Chair = "CrystalThrone", Fruit = "CrystalFruit", Amount = 170, Interval = 0.6, Cost = 1_200_000_000, ProductId = 0, DisplayPrice = 349 },
}
TreesConfig.MaxLevel = #TreesConfig.Levels

-- The fruit on each tree (just for show): its model in ReplicatedStorage.Assets.Fruits, hung on its FruitSpots.
TreesConfig.FruitLooks = {
	Berry = { Model = "Berry", Color = Color3.fromRGB(150, 70, 200) },
	Apple = { Model = "Apple", Color = Color3.fromRGB(225, 50, 50) },
	Orange = { Model = "Orange", Color = Color3.fromRGB(255, 150, 30) },
	Peach = { Model = "Peach", Color = Color3.fromRGB(255, 170, 130) },
	Banana = { Model = "Banana", Color = Color3.fromRGB(255, 225, 60) },
	Mango = { Model = "Mango", Color = Color3.fromRGB(255, 120, 50) },
	GoldenApple = { Model = "GoldenApple", Color = Color3.fromRGB(255, 200, 40) },
	CrystalFruit = { Model = "CrystalFruit", Color = Color3.fromRGB(90, 230, 255) },
}

-- The Fruits currency.
TreesConfig.Currency = {
	Name = "Fruits",
	Icon = "rbxassetid://88066683912661", -- the apple (also on the HUD bar, StarterGui.Hud.Stats.Fruits.Icon)
	Color = Color3.fromRGB(255, 75, 90),
}

-- Where the tree stands: each plot's TreeSpot part (in Studio; its middle is half a stud above the ground), facing
-- the way the part does. Its upgrade sign is the plot's TreeUpgradeSign.
TreesConfig.Spot = "TreeSpot"

-- Its chair. It goes on the plot's ChairSpot part if it has one (in Studio, anywhere you like), otherwise out past
-- the tree on the side away from the plot's gate, Gap studs from the edge of its leaves. Either way it faces the
-- tree. Only the plot's owner can sit on it (anyone else is stood back up).
TreesConfig.Chair = {
	Folder = "TreeChairs", -- in ServerStorage.Assets
	Spot = "ChairSpot",
	Scale = 1.15, -- every chair is put down this many times its model's size
	Gap = 2.5,
	LeaveOffset = Vector3.new(-3.5, 0, 0), -- where the STOP button puts you, from the chair (X = to its right, Z = behind)
	Tick = 0.1, -- seconds between the server's checks of who's due their next lot (each tree has its own Interval)
}

-- The watering (on every screen, while someone sits on their own chair): their right arm holds out a watering can
-- (ReplicatedStorage.Assets.WateringCan: its pivot is the handle where the hand holds it, its spout points -Z, and
-- its Spout attachment has a Water ParticleEmitter) tipped over the tree, pouring the whole time, sweeping slowly from
-- side to side as if watering all round it. Its Pour sound (SoundService.src.Sfx.Watering.Pour) loops from the spout.
TreesConfig.Watering = {
	Model = "WateringCan",
	Cycle = 4, -- seconds per sweep (one side, the other, back)
	BlendTime = 0.4, -- seconds the arm takes to come up (and the can to tip) when they sit
	-- Through the loop (At: 0-1 of the way through), eased between; the first and last are the same so it never
	-- stops. Degrees: Shoulder is the upper arm forward from hanging down, Elbow bends the forearm up, Tilt tips the
	-- can forward (spout down; minus), Sweep turns the arm and can to their left (minus: right).
	Poses = {
		{ At = 0, Shoulder = 76, Elbow = 12, Tilt = -46, Sweep = 0 },
		{ At = 0.25, Shoulder = 80, Elbow = 9, Tilt = -52, Sweep = 14 },
		{ At = 0.5, Shoulder = 76, Elbow = 12, Tilt = -46, Sweep = 0 },
		{ At = 0.75, Shoulder = 80, Elbow = 9, Tilt = -52, Sweep = -14 },
		{ At = 1, Shoulder = 76, Elbow = 12, Tilt = -46, Sweep = 0 },
	},
	PourTilt = -30, -- water comes out while it's tipped more than this (so not while it's still coming up)
	Grip = Vector3.new(0, -0.6, 0), -- studs from the middle of the hand to where it holds the handle
	PourSound = "Watering/Pour", -- under SoundService.src.Sfx
	-- The STOP button sits centred across the screen, low down: ButtonGap pixels over the toolbar (or the backpack,
	-- while it's open), or ButtonMargin pixels up from the bottom if there's no toolbar. The x2 status sits over it.
	-- Its size is what it's made in Studio, but never smaller than ButtonMinSize pixels (so it can still be tapped).
	ButtonGap = 10,
	ButtonMargin = 16,
	ButtonMinSize = Vector2.new(90, 28),
}

-- While they water, an "x2" button (StarterGui.Watering.BoostTemplate, copied from the treadmill's) pops up somewhere
-- on their screen every Interval seconds; clicking it multiplies what they get by Multiplier for Duration seconds.
-- It stays up until it's clicked; the next one comes Interval seconds after that.
TreesConfig.Boost = {
	Interval = 4,
	Multiplier = 2,
	Duration = 3,
	Area = { X = NumberRange.new(0.25, 0.75), Y = NumberRange.new(0.22, 0.48) }, -- where on screen it can pop up (above STOP, so they're never mixed up on a phone)
	Squash = 0.85, -- clicked, it squashes to this size for a beat, then bursts

	-- Feedback stays on the watering can and fruit. No character aura or camera kick.
	Sound = "Watering/Boost", -- under SoundService.src.Sfx
	SoundVolume = 0.35,
	WaterColor = ColorSequence.new(Color3.fromRGB(100, 205, 255), Color3.fromRGB(195, 240, 255)),
	WaterRate = 1.4,
	SplashCount = 8,
	-- The same fruit currency, brighter green text while double production is active.
	Popup = { Icon = "rbxassetid://106225748156708", Color = Color3.fromRGB(255, 205, 40) },
	-- The "x2 FRUIT" label over the STOP button while it's on, with a bar under it running down its time left.
	-- Pixels.
	-- Width / Height: shares of the screen, so it's the same size on a phone and a PC; text no bigger than MaxTextSize.
	-- BarWidth / BarHeight: shares of the label.
	Status = {
		Width = 0.3,
		Height = 0.065,
		MaxTextSize = 40,
		Outline = 3,
		BarWidth = 0.6,
		BarHeight = 0.22,
		BarGap = 2, -- pixels between the label and the bar
	},
}

-- The Fruits bar on the HUD ("412/600"): its top is the most Fruits they've ever held (saved as FruitBarGoal). At
-- their record it's full; feeding drains it, and a new record raises the top with it. It never shrinks.

-- While they're away. They get Rate of their tree's Amount for every second they were gone (at most MaxHours), saved
-- for them to claim when they come back (the Welcome Back panel, StarterGui.Panels.OfflineEarnings): Okay! takes
-- it, Double it! buys twice as much with Robux (DoubleProductId; 0 = not set up yet, says "coming soon").
TreesConfig.Offline = {
	Rate = 0.5,
	MaxHours = 8,
	MinSeconds = 60, -- away for less than this, nothing to claim
	DoubleProductId = 0,
}

TreesConfig.CollectSound = { Id = "rbxassetid://72264591133889", Volume = 0.5 } -- plays for them as each lot lands

-- Each lot they get from watering (on their screen): the apple and "+6" pop up over their head, then fly into the
-- Fruits bar on the HUD (StarterGui.Hud.Stats.Fruits, a copy of the health bar made in Studio), which bumps as it lands.
TreesConfig.Popup = {
	Height = 0.075, -- share of the screen's height: the apple is this big, "+340" beside it on the same line...
	MinHeight = 24, -- ...but no smaller than this many pixels...
	MaxHeight = 64, -- ...or bigger (big screens)
	TextSize = 1.1, -- times its height, the "+340" (so its letters stand as tall as the apple)
	Outline = 0.065, -- times its height, its black outline, matching the apple's
	Gap = 0.1, -- times its height, between the apple and "+340"
	HeadHeight = 2.5, -- studs over their head it pops up
	Spread = 0.5, -- times its height, how far it lands off from there, at random
	PopTime = 0.18, -- seconds to pop up to full size
	HoldTime = 0.3, -- seconds it waits there
	FlyTime = 0.45, -- seconds to fly into the bar (shrinking as it goes)
	Bump = 1.08, -- the bar grows to this much as it lands
	FillTime = 0.2, -- seconds the bar takes to fill or drain to its new amount
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
}

-- Fruits claimed as a reward (Welcome Back offline earnings, index rewards), like collecting cash: a big
-- "+120 Fruits" in the middle of the screen (CelebrationController, under the cash one if both come at once), apples
-- bursting out of them (Burst: a ParticleEmitter in ReplicatedStorage.Assets.Vfx, made in Studio), the HUD's
-- Fruits bar popping, and Sound (under SoundService.src.Sfx).
TreesConfig.Reward = {
	Burst = "FruitBurst",
	BurstCount = 15,
	BurstLife = 3, -- seconds before the burst's copy is removed
	Bump = 1.22, -- the Fruits bar pops to this much...
	BumpTime = 0.35, -- ...and springs back over this many seconds
	PopupLane = 1, -- under the cash popup
	Sound = "Cash/Gain",
}

-- The label over the tree: its name and how many it gives a second while watered.
TreesConfig.Label = {
	Size = UDim2.fromScale(9, 2.4), -- studs
	Height = 1, -- studs over its Label attachment
	MaxDistance = 90,
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	NameColor = Color3.fromRGB(255, 255, 255),
	RateColor = Color3.fromRGB(120, 235, 80),
}

-- Public Methods
function TreesConfig.GetLevel(level: number)
	return TreesConfig.Levels[math.clamp(level, 1, TreesConfig.MaxLevel)]
end

-- "+2 Fruits / s"
function TreesConfig.RateText(level: number): string
	return `+{TreesConfig.GetLevel(level).Amount} {TreesConfig.Currency.Name} / s`
end

-- The top of the HUD's Fruits bar: their saved top (at least Start), grown until it's above what they hold.
function TreesConfig.BarGoal(count: number, savedGoal: number?): number
	return math.max(if typeof(savedGoal) == "number" then savedGoal else 0, count)
end

-- What they get for being away this many seconds at this tree level.
function TreesConfig.OfflineFruits(level: number, seconds: number): number
	local offline = TreesConfig.Offline
	if seconds < offline.MinSeconds then
		return 0
	end
	seconds = math.min(seconds, offline.MaxHours * 3600)
	return math.floor(TreesConfig.GetLevel(level).Amount * offline.Rate * seconds)
end

return TreesConfig
