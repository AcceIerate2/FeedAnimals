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

-- A random point on the floor, at least margin studs in from the fences.
function PlotArea.RandomPoint(area: Area, margin: number?, random: Random?): Vector3
	local rng = random or Random.new()
	local inset = margin or 0
	local x = rng:NextNumber(-1, 1) * math.max(area.Half.X - inset, 0)
	local z = rng:NextNumber(-1, 1) * math.max(area.Half.Y - inset, 0)
	return area.Center + Vector3.new(x, 0, z)
end

return PlotArea
