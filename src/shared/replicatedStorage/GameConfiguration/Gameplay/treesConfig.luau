local TreesConfig = {}

--[[
	The fruit tree: every plot's owner has one, on their plot's TreeSpot (just outside its front fence), with a chair
	in front of it facing it. It only gives fruit while they water it: sitting on its chair, they water it with a
	watering can and get its Amount of Fruits every second, straight into their Fruits (the one fruit currency; no
	limit to how many they hold). It gives nothing while they're away (offline earnings are cash: offlineConfig).
	Feeding an animal (its Feed button)
	spends them (feedingConfig).

	Levels: one entry per tree level, in order (level 1 is what everyone starts with). Upgrading swaps the tree's
	model and its chair for the next level's: it gives more a second.
	Name: shown on the sign and the label.
	Model: the tree's model in ReplicatedStorage.Assets.Trees (its pivot is the bottom of its trunk; FruitSpot
	attachments show its fruit, a Label attachment is where its label goes). They get taller every level (5 studs up
	to 62). Attributes on the model: Footprint (what its chair stands back from, so a wide crown up high doesn't push
	it away) and FruitScale (times its fruit's size). On the Label attachment: TowardCamera (studs its label is drawn
	nearer the camera, so a thick trunk doesn't hide it).
	Chair: its chair's model in ServerStorage.Assets.TreeChairs (a Model with a Seat in it, its front facing -Z).
	Fruit: which fruit hangs on it (TreesConfig.FruitLooks; just for show, they're all Fruits).
	Amount: Fruits a second while watering it (its rate; the progression checks use it).
	Interval: seconds between each lot while watering: better trees pay out more often (each lot is Amount x
	Interval, any fraction carried over to the next so the rate is exact).
	Cost: cash to upgrade TO this level (level 1 is what you start with; 0 = a free upgrade: the sign says FREE and
	has no Robux button).
	ProductId: Developer Product that buys the upgrade TO this level with Robux. 0 = not set up yet: the sign
	shows DisplayPrice and the Robux button says "coming soon".
]]
-- New players have no tree (level 0: an empty spot with its sign); the Berry Bush (Cost 1: the tutorial price, never
-- free) is unlocked in the tutorial, every tree after it is bought.
TreesConfig.Levels = {
-- 13 levels, each about 5-20x the cost of the last, so there's always a next tree in reach (no long dead waits).
	{ Name = "Berry Bush", Model = "BerryBush", Chair = "StumpStool", Fruit = "Berry", Amount = 3, Interval = 1.6, Cost = 1, ProductId = 0, DisplayPrice = 0 },
	{ Name = "Apple Tree", Model = "AppleTree", Chair = "WoodenChair", Fruit = "Apple", Amount = 6, Interval = 1.4, Cost = 7_500, ProductId = 3735592338, DisplayPrice = 49 },
	{ Name = "Pumpkin Patch", Model = "PumpkinPatch", Chair = "PumpkinChair", Fruit = "Pumpkin", Amount = 9, Interval = 1.3, Cost = 50_000, ProductId = 3735298102, DisplayPrice = 65 },
	{ Name = "Dragon Fruit Cactus", Model = "DragonFruitCactus", Chair = "WoodenArmchair", Fruit = "DragonFruit", Amount = 12, Interval = 1.2, Cost = 250_000, ProductId = 3734584528, DisplayPrice = 79 },
	{ Name = "Cherry Blossom Tree", Model = "CherryBlossomTree", Chair = "CushionChair", Fruit = "Cherry", Amount = 22, Interval = 1.05, Cost = 5_000_000, ProductId = 3734584556, DisplayPrice = 99 },
	{ Name = "Giant Sunflower", Model = "GiantSunflower", Chair = "SunflowerChair", Fruit = "SunflowerSeed", Amount = 29, Interval = 0.98, Cost = 40_000_000, ProductId = 3735298131, DisplayPrice = 119 },
	{ Name = "Banana Palm", Model = "BananaPalm", Chair = "BambooChair", Fruit = "Banana", Amount = 38, Interval = 0.9, Cost = 300_000_000, ProductId = 3734584585, DisplayPrice = 149 },
	{ Name = "Snowy Pine", Model = "SnowyPine", Chair = "PineChair", Fruit = "PineCone", Amount = 50, Interval = 0.85, Cost = 3_500_000_000, ProductId = 3735298155, DisplayPrice = 175 },
	{ Name = "Mango Tree", Model = "MangoTree", Chair = "RoyalChair", Fruit = "Mango", Amount = 65, Interval = 0.8, Cost = 40_000_000_000, ProductId = 3734584606, DisplayPrice = 199 },
	{ Name = "Lollipop Tree", Model = "LollipopTree", Chair = "CandyChair", Fruit = "Candy", Amount = 83, Interval = 0.75, Cost = 350_000_000_000, ProductId = 3735298177, DisplayPrice = 225 },
	{ Name = "Golden Apple Tree", Model = "GoldenAppleTree", Chair = "GoldenThrone", Fruit = "GoldenApple", Amount = 105, Interval = 0.7, Cost = 3_000_000_000_000, ProductId = 3734584632, DisplayPrice = 249 },
	{ Name = "Glowshroom", Model = "Glowshroom", Chair = "MushroomThrone", Fruit = "GlowMushroom", Amount = 135, Interval = 0.65, Cost = 18_000_000_000_000, ProductId = 3735298199, DisplayPrice = 299 },
	{ Name = "Crystal Tree", Model = "CrystalTree", Chair = "CrystalThrone", Fruit = "CrystalFruit", Amount = 170, Interval = 0.6, Cost = 100_000_000_000_000, ProductId = 3734584658, DisplayPrice = 349 },
}
TreesConfig.MaxLevel = #TreesConfig.Levels

-- The fruit on each tree (just for show): its model in ReplicatedStorage.Assets.Fruits, hung on its FruitSpots.
TreesConfig.FruitLooks = {
	Berry = { Model = "Berry", Color = Color3.fromRGB(150, 70, 200) },
	Apple = { Model = "Apple", Color = Color3.fromRGB(225, 50, 50) },
	DragonFruit = { Model = "DragonFruit", Color = Color3.fromRGB(255, 45, 122) },
	Cherry = { Model = "Cherry", Color = Color3.fromRGB(214, 31, 58) },
	Banana = { Model = "Banana", Color = Color3.fromRGB(255, 225, 60) },
	Mango = { Model = "Mango", Color = Color3.fromRGB(255, 120, 50) },
	GoldenApple = { Model = "GoldenApple", Color = Color3.fromRGB(255, 200, 40) },
	CrystalFruit = { Model = "CrystalFruit", Color = Color3.fromRGB(90, 230, 255) },
	Pumpkin = { Model = "Pumpkin", Color = Color3.fromRGB(255, 138, 30) },
	SunflowerSeed = { Model = "SunflowerSeed", Color = Color3.fromRGB(58, 51, 44) },
	PineCone = { Model = "PineCone", Color = Color3.fromRGB(122, 74, 36) },
	Candy = { Model = "Candy", Color = Color3.fromRGB(255, 79, 154) },
	GlowMushroom = { Model = "GlowMushroom", Color = Color3.fromRGB(155, 92, 255) },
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
	Gap = 2.5, -- room between it and the leaves, so you can see the water pour across (it's aimed at the tree: Watering.Aim)
	LeaveOffset = Vector3.new(-3.5, 0, 0), -- where the STOP button puts you, from the chair (X = to its right, Z = behind)
	-- A prompt on your own chair that sits you down (walking onto it does too, but only if your body touches its
	-- seat, which can miss: right after standing up, mid-jump...). Only you see it, on your own chair.
	SitPrompt = { ActionText = "Water", ObjectText = "Tree", Distance = 10 },
	Tick = 0.1, -- seconds between the server's checks of who's due their next lot (each tree has its own Interval)
}

-- The watering (on every screen, while someone sits on their own chair): their right arm holds out a watering can
-- (ReplicatedStorage.Assets.WateringCan: its pivot is the handle where the hand holds it, its spout points -Z, and
-- its Spout attachment has a Water ParticleEmitter) tipped over the tree, pouring the whole time, sweeping slowly from
-- side to side as if watering all round it. Its Pour sound (SoundService.src.Sfx.Watering.Pour) loops from the spout.
TreesConfig.Watering = {
	Model = "WateringCan",
	Cycle = 4, -- seconds per loop (up to one side, down through the middle, up to the other, back)
	BlendTime = 0.4, -- seconds the arm takes to come up (and the can to tip) when they sit
	-- Through the loop (At: 0-1 of the way through), eased between; the first and last are the same so it never
	-- stops. Degrees: Shoulder is the upper arm forward from hanging down (higher = arm raised up), Elbow bends the
	-- forearm up, Tilt tips the can forward (spout down; minus), Sweep turns the arm and can to their left (minus:
	-- right). The can swings in a U: low in the middle, lifting UP as it goes out to each side (tipping further as it
	-- rises, so it keeps pouring), like showering the whole tree.
	Poses = {
		{ At = 0, Shoulder = 68, Elbow = 14, Tilt = -44, Sweep = 0 },
		{ At = 0.125, Shoulder = 80, Elbow = 10, Tilt = -50, Sweep = 9 },
		{ At = 0.25, Shoulder = 96, Elbow = 6, Tilt = -58, Sweep = 15 },
		{ At = 0.375, Shoulder = 80, Elbow = 10, Tilt = -50, Sweep = 9 },
		{ At = 0.5, Shoulder = 68, Elbow = 14, Tilt = -44, Sweep = 0 },
		{ At = 0.625, Shoulder = 80, Elbow = 10, Tilt = -50, Sweep = -9 },
		{ At = 0.75, Shoulder = 96, Elbow = 6, Tilt = -58, Sweep = -15 },
		{ At = 0.875, Shoulder = 80, Elbow = 10, Tilt = -50, Sweep = -9 },
		{ At = 1, Shoulder = 68, Elbow = 14, Tilt = -44, Sweep = 0 },
	},
	PourTilt = -30, -- water comes out while it's tipped more than this (so not while it's still coming up)
	Grip = Vector3.new(0, -0.6, 0), -- studs from the middle of the hand to where it holds the handle
	PourSound = "Watering/Pour", -- under SoundService.src.Sfx; played flat (in SoundService), for your own can only
	PourVolume = 2, -- loud enough for phone speakers (above 1 is louder than the file itself; max 10)
	Thickness = 1.6, -- the stream and its droplets this many times the size they're made in Studio
	Splash = "WaterSplash", -- ReplicatedStorage.Assets.Vfx: where the water lands on the tree (droplets bouncing up, mist)
	-- The stream always lands at the tree, wherever the chair is, poured like a real can (no pump: it never rises): it
	-- leaves the spout DownSpeed studs/s downwards and falls under Gravity (studs/s^2). Where it lands follows the can:
	-- arm down, the soil Near studs out from the trunk on the can's side, Height above the ground; arm up, climbed up
	-- the tree's side to TopDrop studs under the spout (SurfaceGap off its surface). Each degree of Sweep carries it
	-- SweepTurn degrees round the tree. MinDrop: the least it ever falls (keep it under TopDrop).
	Aim = {
		Near = 1.2,
		Height = 0.2,
		TopDrop = 0.8,
		SurfaceGap = 0.1,
		SweepTurn = 2,
		MinDrop = 0.5,
		DownSpeed = 1.5,
		Gravity = 35,
		Spread = 5,
		DropletSpread = 2.5,
	},
	-- The can's design for each tree level, in order (upgrade = a new design; keep one per level). Body: Body, Base and Spout; Trim: Rim, the
	-- handle parts and the Rose. Material (optional) replaces its Universal look (Foil = shiny metal, Glass = gem);
	-- Rainbow cycles the body through every colour (RainbowSpeed turns a second).
	RainbowSpeed = 0.35,
	TrimParts = { Rim = true, Handle = true, HandleFront = true, HandleBack = true, Rose = true },
	CanStyles = {
		{ Name = "Green", Body = Color3.fromRGB(70, 200, 80), Trim = Color3.fromRGB(35, 120, 45) },
		{ Name = "Yellow", Body = Color3.fromRGB(255, 215, 50), Trim = Color3.fromRGB(205, 140, 20) },
		{ Name = "Orange", Body = Color3.fromRGB(255, 140, 35), Trim = Color3.fromRGB(150, 80, 30) },
		{ Name = "Red", Body = Color3.fromRGB(235, 55, 55), Trim = Color3.fromRGB(140, 25, 30) },
		{ Name = "Blue", Body = Color3.fromRGB(55, 135, 255), Trim = Color3.fromRGB(25, 70, 170) },
		{ Name = "Pink", Body = Color3.fromRGB(255, 120, 190), Trim = Color3.fromRGB(190, 50, 120) },
		{ Name = "Teal", Body = Color3.fromRGB(40, 200, 185), Trim = Color3.fromRGB(240, 250, 255) },
		{ Name = "Gold", Body = Color3.fromRGB(255, 195, 40), Trim = Color3.fromRGB(255, 240, 150), Material = Enum.Material.Foil, Reflectance = 0.25 },
		{ Name = "Silver", Body = Color3.fromRGB(200, 210, 225), Trim = Color3.fromRGB(120, 130, 150), Material = Enum.Material.Foil, Reflectance = 0.3 },
		{ Name = "Diamond", Body = Color3.fromRGB(150, 235, 255), Trim = Color3.fromRGB(240, 255, 255), Material = Enum.Material.Glass, Reflectance = 0.35, Transparency = 0.1 },
		{ Name = "Glow", Body = Color3.fromRGB(110, 60, 230), Trim = Color3.fromRGB(95, 246, 255), TrimMaterial = Enum.Material.Neon },
		{ Name = "Purple", Body = Color3.fromRGB(155, 70, 240), Trim = Color3.fromRGB(230, 175, 255), Material = Enum.Material.Foil, Reflectance = 0.15 },
		{ Name = "Rainbow", Body = Color3.fromRGB(255, 0, 0), Trim = Color3.fromRGB(255, 255, 255), Rainbow = true, TrimMaterial = Enum.Material.Neon },
	},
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
	-- Where on screen it can pop up (shares of the screen): anywhere across within one of the Sides (left or right of
	-- the middle, never the dead centre) and anywhere up the screen within Y.
	Area = { Sides = { NumberRange.new(0.12, 0.38), NumberRange.new(0.62, 0.88) }, Y = NumberRange.new(0.2, 0.68) },
	Scale = 0.7, -- times the size it's made in Studio (StarterGui.Watering.BoostTemplate)
	Pop = { Grow = 1.5, Time = 0.15 }, -- clicked: grows to Grow times its size while fading out, over Time seconds (ClimbForAnimals treadmill bonus)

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

TreesConfig.CollectSound = { Id = "rbxassetid://72264591133889", Volume = 0.5 } -- plays for them as each lot lands

-- The Fruit Boost (Robux): a PERMANENT multiplier on the Fruits from watering, bought a level at a time, in order.
-- Levels[n] is level n (saved as FruitBoostLevel, 0 = none). The HUD apple button (StarterGui.Hud.FruitBoost, made
-- in Studio) offers the next level; at the last level it's hidden. The level owned
-- shows bottom right with no timer (boostDisplayConfig). It multiplies with the free x2 button that pops up while
-- watering. The Starter Pack gives level 1. ProductId 0 = not set up yet (the button says "coming soon").
TreesConfig.FruitBoost = {
	Levels = {
		{ Multiplier = 2, ProductId = 3737960724, DisplayPrice = 9 },
		{ Multiplier = 3, ProductId = 3737960773, DisplayPrice = 19 },
		{ Multiplier = 5, ProductId = 3737960779, DisplayPrice = 49 },
		{ Multiplier = 8, ProductId = 3737960787, DisplayPrice = 99 },
		{ Multiplier = 12, ProductId = 3737960796, DisplayPrice = 199 },
		{ Multiplier = 16, ProductId = 3737960801, DisplayPrice = 349 },
		{ Multiplier = 24, ProductId = 3737960804, DisplayPrice = 599 },
		{ Multiplier = 32, ProductId = 3737960808, DisplayPrice = 999 },
	},
	-- The old timed x2 Fruits (no longer sold): time already bought runs out as before, multiplying on top of their
	-- level (each live stack adds OldMultiplier - 1, up to OldMaxMultiplier), with its timer showing while it lasts.
	-- A late receipt for its product still gives OldDuration seconds.
	OldProductId = 3734583527,
	OldDuration = 5 * 60,
	OldMultiplier = 2,
	OldMaxMultiplier = 10,
	-- The apple on the button (Hud.FruitBoost.Button) gives a little shake every Every seconds to draw the eye:
	-- tipping Angle degrees each way, over Time seconds.
	Shake = { Every = 4, Angle = 14, Time = 0.5 },
}

-- The Fruit Boost's multiplier at this level (1 with none).
function TreesConfig.FruitBoostMultiplier(level: number?): number
	local data = TreesConfig.FruitBoost.Levels[level or 0]
	return if data then data.Multiplier else 1
end

-- The level after this one, and its data (nil at the last).
function TreesConfig.NextFruitBoost(level: number?)
	local nextLevel = (level or 0) + 1
	local data = TreesConfig.FruitBoost.Levels[nextLevel]
	if data then
		return nextLevel, data
	end
	return nil, nil
end

-- What makes watering satisfying (WateringController / TreeController show it all).
TreesConfig.Juice = {
	-- Each lot (on your screen): your tree bounces (Bounce times its size, for BounceTime seconds) and, FruitChance of
	-- the time, a fruit pops off its branches, flies to you (FlyTime) and grows back (RegrowTime).
	Bounce = 1.05,
	BounceTime = 0.25,
	BounceRise = 0.55, -- studs at most a bounce lifts the top (so a tall tree doesn't lurch)...
	BounceMaxHeight = 35, -- ...and taller than this they don't bounce at all (hundreds of parts to move on a phone)
	FruitChance = 0.6,
	FlyTime = 0.45,
	RegrowTime = 1.6,
	-- The collect plink plays at a random pitch between these, so a run of them doesn't sound the same.
	PitchMin = 0.95,
	PitchMax = 1.15,
	-- On every screen while someone waters: the stream widens (up to StreamWiden more) as the can tips furthest, and
	-- the leaves get darker where wet (Wet of the way, over WetTime seconds; they dry when the watering stops).
	StreamWiden = 0.4,
	Wet = 0.2,
	WetTime = 3,
	PourBoostVolume = 1.35, -- the pour sound this many times louder while their x2 is on
}

-- Each lot they get from watering (on their screen): the apple and "+6" pop up over their head, then fly into the
-- Fruits bar on the HUD (StarterGui.Hud.Stats.Fruits, a copy of the health bar made in Studio), which bumps as it lands.
-- Upgrading (as ClimbForAnimals' treadmill does): the new tree and chair pop in, from StartScale of their size
-- springing up to it (Damping / Frequency: a little overshoot), under a white Highlight fading out over FadeTime.
TreesConfig.UpgradePop = {
	StartScale = 0.85,
	Damping = 0.5,
	Frequency = 6,
	Highlight = { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.75, FadeTime = 0.8 },
}

TreesConfig.Popup = {
	-- Each lot is shown as several smaller popups spread out until the next one (just on screen: what they earn is
	-- the same), about this many a second however big the lot (a +1M lot is still a few popups of +333K, not a flood),
	-- so watering feels busy: "+2 +2 +2" instead of one "+6".
	PerSecond = 3,
	Height = 0.075, -- share of the screen's height: the apple is this big, "+340" beside it on the same line...
	MinHeight = 24, -- ...but no smaller than this many pixels...
	MaxHeight = 64, -- ...or bigger (big screens)
	TextSize = 1.1, -- times its height, the "+340" (so its letters stand as tall as the apple)
	Outline = 0.065, -- times its height, its black outline, matching the apple's
	Gap = 0.1, -- times its height, between the apple and "+340"
	HeadHeight = 2.5, -- studs over their head it pops up
	-- Each pops up somewhere random round there (a little to the left, top left, bottom right...): this far off in a
	-- random direction, in times its height.
	Scatter = NumberRange.new(0.6, 2.4),
	PopTime = 0.18, -- seconds to pop up to full size
	HoldTime = 0.3, -- seconds it waits there
	FlyTime = 0.45, -- seconds to fly into the bar (shrinking as it goes)
	Bump = 1.08, -- the bar grows to this much as it lands
	FillTime = 0.2, -- seconds the bar takes to fill or drain to its new amount
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
}

-- Fruits claimed as a reward (index rewards), like collecting cash: a big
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

-- Enabled: like ClimbForAnimals' treadmills, another player's tree, chair and label only show while they're sat
-- watering it (TreeVisibilityController, on each screen). Off: everyone's tree and chair always show to everyone, so
-- players can see how big other people's trees get.
TreesConfig.Visibility = {
	Enabled = false,
	CheckInterval = 0.5, -- seconds between checks (sitting down and getting up also show/hide it straight away)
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

return TreesConfig
