-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.Gameplay.fenceStylesConfig)

-- Types
-- Builds one part: size, where (in the piece's frame: X along the fence, Y up from the ground, Z across), colour.
type Put = (name: string, shape: string, size: Vector3, at: CFrame, color: Color3, options: { [string]: any }?) -> BasePart

-->
-- Dresses a plot's fence in a style (fenceStylesConfig): rebuilds what's inside each of its Fence pieces, leaving
-- the pieces themselves (and so the plot's floor and gate) where they are.
local Fences = {}

local half = config.PieceLength / 2
local up = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local diamond = CFrame.Angles(0, 0, math.rad(45)) -- a square turned onto its corner (a point on top)

-- Shapes -------------------------------------------------------------------------------------------------------
-- Each style: Piece(put, colors, rng) builds one 6 stud stretch (X from -3 to 3); Post(put, colors, rng) one post (at X 0).
local Styles = {}

-- No two parts here ever share a flat face (that flickers: z-fighting): posts are thicker than what runs into
-- them, long pieces stop inside the posts (so corners never overlap), and decorations sit a little off whatever
-- they're on.

local function leaf(put: Put, c, rng: Random, at: CFrame)
	put("Leaf", "Block", Vector3.new(0.55, 0.08, 0.4), at * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, math.pi), rng:NextNumber(-0.5, 0.5)), c.Leaf[rng:NextInteger(1, #c.Leaf)], { Shadow = false })
end

local function pick(list, rng: Random)
	return list[rng:NextInteger(1, #list)]
end

-- The styles, plainest first (plotUpgradeConfig.Levels[level].Fence). "Default" isn't here: it's the fence as
-- built in Studio, kept and put back as it was.

-- Weathered wooden pickets with pointed tops, two rails behind.
Styles.Picket = {
	Piece = function(put: Put, c)
		put("Rail", "Block", Vector3.new(5.2, 0.35, 0.3), CFrame.new(0, 0.9, 0.25), c.Rail, { Shadow = false })
		put("Rail", "Block", Vector3.new(5.2, 0.35, 0.3), CFrame.new(0, 2.4, 0.25), c.Rail, { Shadow = false })
		for _, x in { -1.9, 0, 1.9 } do
			put("Picket", "Block", Vector3.new(0.8, 2.85, 0.25), CFrame.new(x, 1.425, 0), c.Picket)
			put("PicketTip", "Block", Vector3.new(0.57, 0.57, 0.21), CFrame.new(x, 2.85, 0) * diamond, c.Picket)
		end
	end,
	Post = function(put: Put, c)
		put("Post", "Block", Vector3.new(0.9, 3.5, 0.9), CFrame.new(0, 1.75, 0), c.Post)
		put("PostCap", "Block", Vector3.new(1.15, 0.3, 1.15), CFrame.new(0, 3.6, 0), c.Cap)
	end,
}

-- Bamboo canes tied with rope.
Styles.Bamboo = {
	Piece = function(put: Put, c, rng: Random)
		for i = 1, 4 do
			local height = rng:NextNumber(3.1, 3.7)
			put("Cane", "Cylinder", Vector3.new(height, 0.7, 0.7), CFrame.new(-1.8 + (i - 1) * 1.2, height / 2, 0) * up, if i % 2 == 0 then c.CaneDark else c.Cane)
		end
		put("Tie", "Cylinder", Vector3.new(6, 0.28, 0.28), CFrame.new(0, 2.3, 0.4), c.Tie, { Shadow = false })
		put("Tie", "Cylinder", Vector3.new(6, 0.28, 0.28), CFrame.new(0, 0.9, 0.4), c.Tie, { Shadow = false })
	end,
	Post = function(put: Put, c)
		put("Post", "Cylinder", Vector3.new(4.1, 1.05, 1.05), CFrame.new(0, 2.05, 0) * up, c.Post)
		put("PostTop", "Cylinder", Vector3.new(0.2, 1.15, 1.15), CFrame.new(0, 4.05, 0) * up, c.CaneDark, { Shadow = false })
	end,
}

-- A fort: tall logs side by side with sharpened tops, a beam across the back.
Styles.Palisade = {
	Piece = function(put: Put, c, rng: Random)
		for i = 1, 4 do
			local height = rng:NextNumber(3.1, 3.5)
			local x = -1.8 + (i - 1) * 1.2
			put("Log", "Cylinder", Vector3.new(height, 1, 1), CFrame.new(x, height / 2, 0) * up, if i % 2 == 0 then c.LogDark else c.Log)
			put("LogTip", "Block", Vector3.new(0.62, 0.62, 0.9), CFrame.new(x, height, 0) * diamond, c.Tip)
		end
		put("Beam", "Block", Vector3.new(4.1, 0.4, 0.35), CFrame.new(0, 2.2, -0.6), c.LogDark, { Shadow = false }) -- (stops short of the posts, so corners don't cross)
	end,
	Post = function(put: Put, c)
		put("Post", "Cylinder", Vector3.new(4, 1.35, 1.35), CFrame.new(0, 2, 0) * up, c.LogDark)
		put("PostTip", "Block", Vector3.new(0.85, 0.85, 1.2), CFrame.new(0, 4, 0) * diamond, c.Tip)
		put("Rope", "Cylinder", Vector3.new(0.25, 1.45, 1.45), CFrame.new(0, 2.2, 0) * up, c.Rope, { Shadow = false })
	end,
}

-- A stone wall with a capstone, ivy hanging over it, square stone pillars.
Styles.StoneWall = {
	Piece = function(put: Put, c, rng: Random)
		put("Wall", "Block", Vector3.new(4.7, 2.42, 1.1), CFrame.new(0, 1.19, 0), c.Wall) -- (bottom just under the pillars')
		put("WallCap", "Block", Vector3.new(4.6, 0.35, 1.3), CFrame.new(0, 2.55, 0), c.Cap)
		for i = 1, 3 do
			put("Stone", "Block", Vector3.new(rng:NextNumber(0.9, 1.3), rng:NextNumber(0.45, 0.7), 1.16),
				CFrame.new(-1.5 + (i - 1) * 1.5 + rng:NextNumber(-0.25, 0.25), rng:NextNumber(0.5, 1.8), 0), c.Stone, { Shadow = false })
		end
		put("Vine", "Cylinder", Vector3.new(4.45, 0.22, 0.22), CFrame.new(0, 2.7, 0.62), c.Vine, { Shadow = false })
		for _ = 1, 3 do
			leaf(put, c, rng, CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(1.9, 2.5), 0.66) * CFrame.Angles(1.3, 0, 0))
		end
	end,
	Post = function(put: Put, c)
		put("Pillar", "Block", Vector3.new(1.4, 3.1, 1.4), CFrame.new(0, 1.55, 0), c.Wall)
		put("PillarCap", "Block", Vector3.new(1.7, 0.35, 1.7), CFrame.new(0, 3.2, 0), c.Cap)
	end,
}

-- A thick trimmed hedge with flowers in it, round topiary balls on the posts.
Styles.Hedge = {
	Piece = function(put: Put, c, rng: Random)
		put("Hedge", "Block", Vector3.new(4.4, 2.62, 1.5), CFrame.new(0, 1.29, 0), c.Hedge) -- (bottom just under the columns')
		for i = 1, 3 do
			put("HedgeTop", "Ball", Vector3.new(1.55, 1.55, 1.55), CFrame.new(-1.55 + (i - 1) * 1.55, 2.5, 0), if i == 2 then c.HedgeLight else c.Hedge)
		end
		if rng:NextNumber() < 0.6 then
			put("Flower", "Ball", Vector3.new(0.34, 0.34, 0.34), CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(0.8, 2.2), 0.78), pick(c.Flower, rng), { Shadow = false })
		end
	end,
	Post = function(put: Put, c)
		put("Column", "Block", Vector3.new(1.7, 2.9, 1.7), CFrame.new(0, 1.45, 0), c.HedgeDark)
		put("Topiary", "Ball", Vector3.new(1.7, 1.7, 1.7), CFrame.new(0, 3.5, 0), c.HedgeLight)
	end,
}

-- A wooden frame filled with criss-cross lattice, flowers climbing it and fruit hanging from the top.
Styles.Trellis = {
	Piece = function(put: Put, c, rng: Random)
		put("Rail", "Block", Vector3.new(5.2, 0.35, 0.4), CFrame.new(0, 3.4, 0), c.Wood)
		put("Rail", "Block", Vector3.new(5.2, 0.35, 0.4), CFrame.new(0, 0.45, 0), c.Wood)
		-- Two X's; the two directions sit at different depths so they never share a face where they cross.
		for _, x in { -1.45, 1.45 } do
			put("Slat", "Block", Vector3.new(3.9, 0.18, 0.14), CFrame.new(x, 1.92, -0.09) * CFrame.Angles(0, 0, math.rad(45)), c.Slat, { Shadow = false })
			put("Slat", "Block", Vector3.new(3.9, 0.18, 0.14), CFrame.new(x, 1.92, 0.09) * CFrame.Angles(0, 0, math.rad(-45)), c.Slat, { Shadow = false })
		end
		for _ = 1, 2 do
			put("Flower", "Ball", Vector3.new(0.36, 0.36, 0.36), CFrame.new(rng:NextNumber(-2.4, 2.4), rng:NextNumber(1, 3), 0.25), pick(c.Flower, rng), { Shadow = false })
		end
		if rng:NextNumber() < 0.5 then
			put("Fruit", "Ball", Vector3.new(0.45, 0.45, 0.45), CFrame.new(rng:NextNumber(-2, 2), 3.0, 0.3), pick(c.Fruit, rng), { Shadow = false })
		end
	end,
	Post = function(put: Put, c)
		put("Post", "Block", Vector3.new(0.9, 3.9, 0.9), CFrame.new(0, 1.95, 0), c.Wood)
		put("PostCap", "Ball", Vector3.new(0.85, 0.85, 0.85), CFrame.new(0, 3.95, 0), c.Wood)
	end,
}

-- Stone pillars joined by two log rails (like the plain fence), a little moss, a small lantern on each pillar.
Styles.StoneLog = {
	Piece = function(put: Put, c, rng: Random)
		put("Rail", "Cylinder", Vector3.new(4.8, 0.85, 0.85), CFrame.new(0, 2.7, 0), c.Log)
		put("Rail", "Cylinder", Vector3.new(4.8, 0.85, 0.85), CFrame.new(0, 1.3, 0), c.Log)
		if rng:NextNumber() < 0.5 then
			put("Moss", "Block", Vector3.new(rng:NextNumber(0.8, 1.4), 0.12, 0.5), CFrame.new(rng:NextNumber(-1.6, 1.6), 3.12, 0), c.Moss, { Shadow = false })
		end
	end,
	Post = function(put: Put, c)
		put("Pillar", "Block", Vector3.new(1.4, 3.3, 1.4), CFrame.new(0, 1.65, 0), c.Stone)
		put("PillarCap", "Block", Vector3.new(1.65, 0.3, 1.65), CFrame.new(0, 3.38, 0), c.Cap)
		put("Lantern", "Block", Vector3.new(0.5, 0.6, 0.5), CFrame.new(0, 3.82, 0), c.Lantern, { Material = Enum.Material.Neon, Shadow = false })
		put("LanternCap", "Block", Vector3.new(0.7, 0.14, 0.7), CFrame.new(0, 4.17, 0), c.Frame, { Shadow = false })
	end,
}

-- Building -----------------------------------------------------------------------------------------------------
-- A function that builds parts into parent, placed in that frame.
local function maker(parent: Instance, frame: CFrame): Put
	return function(name, shape, size, at, color, options)
		local o = options or {}
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = Enum.PartType[shape]
		part.Size = size
		part.CFrame = frame * at
		part.Color = color
		part.Material = o.Material or Enum.Material.Plastic
		if part.Material == Enum.Material.Plastic then
			part.MaterialVariant = config.MaterialVariant
		end
		part.Transparency = o.Transparency or 0
		part.CastShadow = o.Shadow ~= false
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = parent
		return part
	end
end

-- Each piece's own parts as built in Studio (copies), the first time it's dressed: "Default" puts them back.
-- (Held strongly, not a weak table: a weak table keyed by Instances loses them whenever no script holds the piece,
-- which left upgraded fences up after their owner left. Dropped when the piece itself is destroyed.)
local originals = {} -- [Fence piece]: { BasePart }

local function keepOriginal(piece: Model)
	if originals[piece] then
		return
	end
	local copies = {}
	for _, part in piece:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(copies, part:Clone())
		end
	end
	originals[piece] = copies
	piece.Destroying:Once(function()
		originals[piece] = nil
	end)
end

-- Dresses this plot's fence in that style (a name in fenceStylesConfig.Styles, or "Default": as built in Studio).
-- Does nothing when it already is.
function Fences.Apply(plot: Model, styleName: string)
	local fences = plot:FindFirstChild("Fences")
	local current = fences and (fences:GetAttribute("FenceStyle") or "Default")
	if not fences or current == styleName then
		return
	end
	if styleName == "Default" then
		for _, piece in fences:GetChildren() do
			local copies = piece:IsA("Model") and originals[piece]
			if copies then
				local pivot = piece:GetPivot()
				for _, old in piece:GetChildren() do
					if old:IsA("BasePart") then
						old:Destroy()
					end
				end
				for _, copy in copies do
					copy:Clone().Parent = piece
				end
				piece.WorldPivot = pivot
			end
		end
		fences:SetAttribute("FenceStyle", nil)
		return
	end
	local style = Styles[styleName]
	local colors = config.Styles[styleName]
	if not style or not colors then
		warn(`[Fences] No fence style "{styleName}"`)
		return
	end
	-- The same stones and canes on every server (from where the plot is).
	local seed = math.floor(fences:GetPivot().X * 7 + fences:GetPivot().Z * 13)
	local rng = Random.new(seed)
	local posts = {} -- [rounded position]: true, so pieces meeting share one post

	for _, piece in fences:GetChildren() do
		if not piece:IsA("Model") then
			continue
		end
		local pivot = piece:GetPivot()
		keepOriginal(piece)
		for _, old in piece:GetChildren() do
			if old:IsA("BasePart") then
				old:Destroy()
			end
		end
		-- Its frame: on the ground under its middle, X along it, Y up.
		local along = (pivot.XVector * Vector3.new(1, 0, 1)).Unit
		local ground = Vector3.new(pivot.X, pivot.Y - config.GroundBelowPivot, pivot.Z)
		local frame = CFrame.fromMatrix(ground, along, Vector3.yAxis)
		style.Piece(maker(piece, frame), colors, rng)
		for _, side in { -half, half } do
			local spot = frame * Vector3.new(side, 0, 0)
			local key = `{math.round(spot.X * 2)},{math.round(spot.Z * 2)}`
			if not posts[key] then
				posts[key] = true
				style.Post(maker(piece, CFrame.fromMatrix(spot, along, Vector3.yAxis)), colors, rng)
			end
		end
		-- (pieces have no parts of their own to keep their pivot, so it stays exactly where it was)
		piece.WorldPivot = pivot
	end
	fences:SetAttribute("FenceStyle", styleName)
end

return Fences
