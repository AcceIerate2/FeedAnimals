-->
-- A plot's floor: the square inside its fences, on the ground. Plots are only ever turned in 90 degree
-- steps, so the fences' world-aligned bounds are the floor.
local PlotArea = {}

export type Area = {
	Center: Vector3, -- middle of the floor, at ground height
	Half: Vector2, -- half its size along world X and Z
}

function PlotArea.Get(plot: Model): Area?
	local fences = plot:FindFirstChild("Fences")
	if not fences then
		return nil
	end

	local boxCFrame, boxSize = fences:GetBoundingBox()
	local half = boxSize / 2
	-- Size along each world axis, whichever way the box is turned.
	local function extent(axis: Vector3): number
		return math.abs(boxCFrame.RightVector:Dot(axis)) * half.X
			+ math.abs(boxCFrame.UpVector:Dot(axis)) * half.Y
			+ math.abs(boxCFrame.LookVector:Dot(axis)) * half.Z
	end
	local center = boxCFrame.Position
	return {
		Center = Vector3.new(center.X, center.Y - extent(Vector3.yAxis), center.Z),
		Half = Vector2.new(extent(Vector3.xAxis), extent(Vector3.zAxis)),
	}
end

-- Whether a point is on the floor, at least margin studs in from the fences.
-- How far a model reaches from its middle across the ground (half its widest side), so a spot this far plus a
-- margin inside the fences keeps all of it inside.
function PlotArea.ModelReach(size: Vector3): number
	return math.max(size.X, size.Z) / 2
end

function PlotArea.Contains(area: Area, position: Vector3, margin: number?): boolean
	local offset = position - area.Center
	local inset = margin or 0
	return math.abs(offset.X) <= area.Half.X - inset and math.abs(offset.Z) <= area.Half.Y - inset
end

-- The nearest point to position that's on the floor, at least margin studs in from the fences (height kept).
function PlotArea.Clamp(area: Area, position: Vector3, margin: number?): Vector3
	local inset = margin or 0
	local offset = position - area.Center
	local halfX = math.max(area.Half.X - inset, 0)
	local halfZ = math.max(area.Half.Y - inset, 0)
	return Vector3.new(
		area.Center.X + math.clamp(offset.X, -halfX, halfX),
		position.Y,
		area.Center.Z + math.clamp(offset.Z, -halfZ, halfZ)
	)
end

-- Which way the plot's gate is from its middle (flat, unit length): the fence side with the widest gap in it.
-- Works however the plot's turned. Nil if it can't tell (no fences).
function PlotArea.GateDirection(plot: Model): Vector3?
	local area = PlotArea.Get(plot)
	local fences = plot:FindFirstChild("Fences")
	if not area or not fences then
		return nil
	end
	-- Each side: its outward direction, how far out it is, and along which axis its pieces run.
	local sides = {
		{ Out = Vector3.xAxis, Edge = area.Half.X, Along = Vector3.zAxis, Length = area.Half.Y },
		{ Out = -Vector3.xAxis, Edge = area.Half.X, Along = Vector3.zAxis, Length = area.Half.Y },
		{ Out = Vector3.zAxis, Edge = area.Half.Y, Along = Vector3.xAxis, Length = area.Half.X },
		{ Out = -Vector3.zAxis, Edge = area.Half.Y, Along = Vector3.xAxis, Length = area.Half.X },
	}
	for _, side in sides do
		side.Pieces = {}
	end
	for _, piece in fences:GetChildren() do
		if not (piece:IsA("Model") or piece:IsA("BasePart")) then
			continue
		end
		local offset = piece:GetPivot().Position - area.Center
		for _, side in sides do
			if math.abs(offset:Dot(side.Out) - side.Edge) <= 3 then
				table.insert(side.Pieces, offset:Dot(side.Along))
			end
		end
	end
	local best, widest = nil, -1
	for _, side in sides do
		local spots = side.Pieces
		table.insert(spots, -side.Length)
		table.insert(spots, side.Length)
		table.sort(spots)
		for i = 2, #spots do
			local gap = spots[i] - spots[i - 1]
			if gap > widest then
				best, widest = side, gap
			end
		end
	end
	return best and best.Out
end

-- The turn (about Y) that points a model's front (its -Z, LookVector) toward the plot's gate; none if unknown.
-- Worked out once per plot (plots don't turn).
local facings = setmetatable({}, { __mode = "k" }) -- [plot]: CFrame
function PlotArea.GateFacing(plot: Model): CFrame
	if facings[plot] then
		return facings[plot]
	end
	local direction = PlotArea.GateDirection(plot)
	if not direction then
		return CFrame.identity -- fences not streamed in yet: try again next time
	end
	local facing = CFrame.Angles(0, math.atan2(-direction.X, -direction.Z), 0)
	facings[plot] = facing
	return facing
end

-- A random point on the floor, at least margin studs in from the fences.
function PlotArea.RandomPoint(area: Area, margin: number?, random: Random?): Vector3
	local rng = random or Random.new()
	local inset = margin or 0
	local x = rng:NextNumber(-1, 1) * math.max(area.Half.X - inset, 0)
	local z = rng:NextNumber(-1, 1) * math.max(area.Half.Y - inset, 0)
	return area.Center + Vector3.new(x, 0, z)
end

return PlotArea
