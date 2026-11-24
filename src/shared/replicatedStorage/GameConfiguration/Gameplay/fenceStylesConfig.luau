local FenceStylesConfig = {}

--[[
	Every plot's fence is dressed in its owner's plot level's style (plotUpgradeConfig.Levels[level].Fence; an
	empty plot wears level 1's). The fence pieces in Studio (each plot's Fences: 6 stud long Fence models) stay where
	they are, so the plot's floor, its gate and everything that uses them are unchanged: PlotService rebuilds what's
	inside each piece (plotService/fences), with a post wherever pieces meet.
	Colours here; the shapes are in plotService/fences (one builder per style, by name). They're kept subtle, to
	look like part of the map.
]]
-- Natural colours so they sit in the map. Lists (Leaf, Flower, Fruit) are picked from at random, the same on
-- every server. Level 1 is "Default": the fence exactly as built in Studio (no colours needed).
local leaves = { Color3.fromHex("4f9e3c"), Color3.fromHex("5aae44"), Color3.fromHex("43893a") }
local flowers = { Color3.fromHex("f2a6c4"), Color3.fromHex("fbf3ea"), Color3.fromHex("f3d36b") }
FenceStylesConfig.Styles = {
	Picket = { Picket = Color3.fromHex("d8c3a0"), Rail = Color3.fromHex("bfa682"), Post = Color3.fromHex("c9b28d"), Cap = Color3.fromHex("a88d68") },
	Bamboo = { Cane = Color3.fromHex("9ccc4f"), CaneDark = Color3.fromHex("84b33f"), Tie = Color3.fromHex("8a6a3e"), Post = Color3.fromHex("6f9a35") },
	Palisade = { Log = Color3.fromHex("8c6240"), LogDark = Color3.fromHex("75502f"), Tip = Color3.fromHex("b08a62"), Rope = Color3.fromHex("cdb489") },
	StoneWall = { Wall = Color3.fromHex("9b9a96"), Cap = Color3.fromHex("b3b1ab"), Stone = Color3.fromHex("85847f"), Vine = Color3.fromHex("3f7f34"), Leaf = leaves },
	Hedge = { Hedge = Color3.fromHex("3f8a3a"), HedgeLight = Color3.fromHex("4a9a42"), HedgeDark = Color3.fromHex("357a31"), Flower = flowers },
	Trellis = { Wood = Color3.fromHex("9a6a42"), Slat = Color3.fromHex("b2845a"), Flower = flowers, Fruit = { Color3.fromHex("d8463a"), Color3.fromHex("e8902c") } },
	StoneLog = { Stone = Color3.fromHex("9b9a96"), Cap = Color3.fromHex("b3b1ab"), Log = Color3.fromHex("a05f35"), Moss = Color3.fromHex("5b9a43"), Lantern = Color3.fromHex("ffd58a"), Frame = Color3.fromHex("4a3a2c") },
}

FenceStylesConfig.PieceLength = 6 -- studs: each Fence piece in Studio, centred on its pivot
FenceStylesConfig.GroundBelowPivot = 2 -- studs from a piece's pivot down to the ground
FenceStylesConfig.MaterialVariant = "Studs" -- on every plastic part (like the plots' own)

return FenceStylesConfig
