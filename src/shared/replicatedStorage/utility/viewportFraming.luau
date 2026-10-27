-->
-- Points a ViewportFrame's camera at a model so it fills the frame: looking at its broadest side (turned a
-- little so it looks 3D), with its long side leaning diagonally. The box is lined up with the model's biggest
-- part, so a small Handle at an odd angle doesn't throw it off.
local ViewportFraming = {}

export type Settings = {
	FieldOfView: number, -- degrees
	Padding: number, -- room around the model (1 = its long side just fits)
	Tilt: number, -- degrees the long side leans off upright
	Turn: number, -- how far the camera turns off looking straight at the broadest side (0 = straight on)
}

function ViewportFraming.Frame(viewport: ViewportFrame, model: Model, settings: Settings): Camera
	local biggest, biggestVolume = nil, 0
	for _, part in model:GetDescendants() do
		local volume = if part:IsA("BasePart") then part.Size.X * part.Size.Y * part.Size.Z else 0
		if volume > biggestVolume then
			biggest, biggestVolume = part, volume
		end
	end
	model.PrimaryPart = biggest

	-- Its box's sides, smallest to longest: look along the smallest, lean the longest.
	local boxCFrame, boxSize = model:GetBoundingBox()
	local axes = {
		{ Direction = boxCFrame.RightVector, Length = boxSize.X },
		{ Direction = boxCFrame.UpVector, Length = boxSize.Y },
		{ Direction = boxCFrame.LookVector, Length = boxSize.Z },
	}
	table.sort(axes, function(a, b)
		return a.Length < b.Length
	end)
	local thin, middle, long = axes[1], axes[2], axes[3]
	local tilt = math.rad(settings.Tilt)
	local view = (thin.Direction + middle.Direction * settings.Turn).Unit
	local up = long.Direction * math.cos(tilt) + middle.Direction * math.sin(tilt)
	local fov = math.rad(settings.FieldOfView)
	local distance = (long.Length / 2) / math.tan(fov / 2) * settings.Padding + thin.Length

	local camera = viewport.CurrentCamera or Instance.new("Camera")
	camera.FieldOfView = settings.FieldOfView
	camera.CFrame = CFrame.lookAt(boxCFrame.Position + view * distance, boxCFrame.Position, up)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return camera
end

return ViewportFraming
