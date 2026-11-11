local TreesConfig = {}

--[[
	The fruit tree: every plot's owner has one, on their plot's TreeSpot (just outside its front fence). It grows its
	Amount of Fruits every second, by itself (even while they're away), up to its Capacity: they show up on its
	branches as it fills, and a label over it shows how many. Walking into the tree claims them into their Fruits,
	the one fruit currency (as much as they can hold, up to the same Capacity; the rest stays on the tree). Feeding
	an animal (its Feed button) spends them (feedingConfig).

	Levels: one entry per tree level, in order (level 1 is what everyone starts with). Upgrading swaps the tree's
	model for the next level's: it grows faster and holds more.
	Name: shown on the sign and the label.
	Model: the tree's model in ReplicatedStorage.Assets.Trees (its pivot is the bottom of its trunk; FruitSpot
	attachments show its fruit, a Label attachment is where its label goes).
	Fruit: which fruit hangs on it (TreesConfig.FruitLooks; just for show, they're all Fruits).
	Amount: Fruits it grows a second.
	Capacity: the most it holds, and the most Fruits they can hold (the HUD's Fruits bar shows how full).
	Cost: cash to upgrade TO this level (level 1 is free).
	ProductId: Developer Product that buys the upgrade TO this level with Robux. 0 = not set up yet: the sign
	shows DisplayPrice and the Robux button says "coming soon".
]]
TreesConfig.Levels = {
	{ Name = "Berry Bush", Model = "BerryBush", Fruit = "Berry", Amount = 3, Capacity = 450, Cost = 0, ProductId = 0, DisplayPrice = 0 },
	{ Name = "Apple Tree", Model = "AppleTree", Fruit = "Apple", Amount = 6, Capacity = 1_100, Cost = 3_000, ProductId = 0, DisplayPrice = 49 },
	{ Name = "Orange Tree", Model = "OrangeTree", Fruit = "Orange", Amount = 10, Capacity = 2_250, Cost = 40_000, ProductId = 0, DisplayPrice = 79 },
	{ Name = "Peach Tree", Model = "PeachTree", Fruit = "Peach", Amount = 18, Capacity = 4_500, Cost = 400_000, ProductId = 0, DisplayPrice = 99 },
	{ Name = "Banana Palm", Model = "BananaPalm", Fruit = "Banana", Amount = 30, Capacity = 9_000, Cost = 4_000_000, ProductId = 0, DisplayPrice = 149 },
	{ Name = "Mango Tree", Model = "MangoTree", Fruit = "Mango", Amount = 48, Capacity = 18_000, Cost = 30_000_000, ProductId = 0, DisplayPrice = 199 },
	{ Name = "Golden Apple Tree", Model = "GoldenAppleTree", Fruit = "GoldenApple", Amount = 75, Capacity = 37_500, Cost = 250_000_000, ProductId = 0, DisplayPrice = 249 },
	{ Name = "Crystal Tree", Model = "CrystalTree", Fruit = "CrystalFruit", Amount = 120, Capacity = 75_000, Cost = 1_500_000_000, ProductId = 0, DisplayPrice = 349 },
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
-- The glowing ring round its base (ReplicatedStorage.Assets.TreeRing: the stands' ring, coloured green in Studio),
-- as wide as its canopy plus Padding studs (scaled between MinScale and MaxScale of the model's own size).
TreesConfig.Ring = { Model = "TreeRing", Padding = 2, MinScale = 0.5, MaxScale = 1.3 }
TreesConfig.CollectCooldown = 0.5 -- seconds between claims (so standing in it doesn't claim every frame)
-- Standing inside the tree's glowing ring claims its fruit as it grows, every Interval seconds (no need to keep
-- walking in and out). Height: how far above the ground you can be and still count (a jump, not a tower).
TreesConfig.AutoCollect = { Interval = 1, Height = 15 }

TreesConfig.CollectSound = { Id = "rbxassetid://9113959343", Volume = 0.5 } -- plays for them as they claim

-- When they claim (on their screen): the apple and "+340" pop up over their head, then fly into the Fruits bar
-- on the HUD (StarterGui.Hud.Stats.Fruits, a copy of the health bar made in Studio: it fills up to their
-- Capacity), which bumps as it lands.
TreesConfig.Popup = {
	Height = 36, -- pixels: the apple is this big, and "+340" sits beside it on the same line
	TextSize = 40, -- the "+340" (a little over Height, so its letters stand as tall as the apple)
	Outline = 3, -- its black outline, matching the apple's
	Gap = 4, -- pixels between the apple and "+340"
	HeadHeight = 2.5, -- studs over their head it pops up
	Spread = 30, -- pixels it lands off from there, at random
	PopTime = 0.18, -- seconds to pop up to full size
	HoldTime = 0.3, -- seconds it waits there
	FlyTime = 0.45, -- seconds to fly into the bar (shrinking as it goes)
	Bump = 1.08, -- the bar grows to this much as it lands
	FillTime = 0.2, -- seconds the bar takes to fill or drain to its new amount
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
}

-- The count in the middle of the tree: the Fruits icon and how many are on it right now ("5", gold once it's
-- full), drawn on top so its leaves don't hide it; hidden while there are none. Uses the Label's Font,
-- CountColor and FullColor.
TreesConfig.Counter = {
	Size = UDim2.fromScale(7, 2.2), -- studs (the apple is as big as it is tall; the number takes up the rest)
	CountTime = 0.45, -- seconds it takes to count up (or down) to its new number, slowing as it gets there
	Pop = 1.12, -- it grows to this much and back as it counts up
	Tag = "FruitCounter",
	MaxDistance = 90,
}

-- The label over the tree: its name and how fast it grows them.
TreesConfig.Label = {
	Size = UDim2.fromScale(9, 2.4), -- studs
	Height = 1, -- studs over its Label attachment
	MaxDistance = 90,
	Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	NameColor = Color3.fromRGB(255, 255, 255),
	CountColor = Color3.fromRGB(255, 255, 255),
	FullColor = Color3.fromRGB(255, 214, 63), -- the count once it's full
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

-- What's on the tree now, from what was on it at updatedAt (server time) and how long it's grown since.
-- Returns the count and the time to save as its new updatedAt (keeping the part-grown second's progress).
function TreesConfig.Filled(level: number, stored: number, updatedAt: number, now: number): (number, number)
	local data = TreesConfig.GetLevel(level)
	stored = math.clamp(math.floor(stored or 0), 0, data.Capacity)
	if stored >= data.Capacity or not updatedAt or updatedAt <= 0 then
		return stored, now
	end
	local seconds = math.floor(math.max(now - updatedAt, 0))
	local count = math.min(stored + seconds * data.Amount, data.Capacity)
	if count >= data.Capacity then
		return count, now
	end
	return count, updatedAt + seconds
end

return TreesConfig
