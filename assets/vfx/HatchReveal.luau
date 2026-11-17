-- Run in Studio's edit DataModel to rebuild the layered hatch reveal template.
-- EggController scales this four-stud effect to each animal and stops it on landing.
-- Custom source PNGs and generation prompts live beside this script.
local STAR = "139920899044928"
local STREAK = "119561993328958"
local MOTE = "100075942476239"
local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets")
local folder = assets:FindFirstChild("Vfx")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Vfx"
	folder.Parent = assets
end
local part = folder:FindFirstChild("HatchReveal")
if not part then
	part = Instance.new("Part")
	part.Name = "HatchReveal"
	part.Parent = folder
end
assert(part:IsA("BasePart"), "HatchReveal must be a BasePart")
part.Anchored = true
part.CanCollide = false
part.CanTouch = false
part.CanQuery = false
part.CastShadow = false
part.Transparency = 1
part.Size = Vector3.new(4, 4, 4)
local center = part:FindFirstChild("RayCenter")
if not center then
	center = Instance.new("Attachment")
	center.Name = "RayCenter"
	center.Parent = part
end

local function sequence(points)
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keys)
end

local function emitter(name, texture, rate, count, delay, lifetime, speed, size, transparency)
	local effect = part:FindFirstChild(name, true)
	if not effect then
		effect = Instance.new("ParticleEmitter")
		effect.Name = name
		effect.Parent = part
	end
	assert(effect:IsA("ParticleEmitter"))
	effect.Texture = "rbxassetid://" .. texture
	effect.Color = ColorSequence.new(Color3.new(1, 1, 1))
	effect.LightEmission = 1
	effect.LightInfluence = 0
	effect.Brightness = 1
	effect.Rate = rate
	effect.Enabled = rate > 0
	effect:SetAttribute("EmitCount", count)
	effect:SetAttribute("EmitDelay", delay)
	effect.Lifetime = lifetime
	effect.Speed = speed
	effect.Size = sequence(size)
	effect.Squash = NumberSequence.new(0)
	effect.Transparency = sequence(transparency)
	effect.Shape = Enum.ParticleEmitterShape.Box
	effect.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	effect.SpreadAngle = Vector2.new(180, 180)
	effect.EmissionDirection = Enum.NormalId.Top
	effect.Orientation = Enum.ParticleOrientation.FacingCamera
	effect.Rotation = NumberRange.new(-20, 20)
	effect.RotSpeed = NumberRange.new(-12, 12)
	effect.Acceleration = Vector3.zero
	effect.Drag = 0
	effect.LockedToPart = true
	effect.ZOffset = 0.15
	return effect
end

-- Short oversized glints as the animal pops out, then smaller staggered twinkles.
emitter("Shine", STAR, 0, 2, 0, NumberRange.new(0.22, 0.38), NumberRange.new(0.5, 1.5),
	{ { 0, 0 }, { 0.16, 1.3 }, { 0.45, 0.9 }, { 1, 0 } },
	{ { 0, 0.3 }, { 0.16, 0.12 }, { 0.6, 0.25 }, { 1, 1 } })
local twinkles = emitter("Twinkle", STAR, 0, 9, 0.06, NumberRange.new(0.55, 1), NumberRange.new(0.65, 1.6),
	{ { 0, 0 }, { 0.22, 0.8 }, { 0.55, 0.55 }, { 1, 0 } },
	{ { 0, 0.5 }, { 0.22, 0.12 }, { 0.6, 0.3 }, { 1, 1 } })
twinkles.RotSpeed = NumberRange.new(-6, 6)
local orbs = emitter("Orbs", MOTE, 0, 10, 0.04, NumberRange.new(0.4, 0.85), NumberRange.new(1.5, 3),
	{ { 0, 0 }, { 0.15, 0.65 }, { 0.65, 0.4 }, { 1, 0 } },
	{ { 0, 0.3 }, { 0.12, 0 }, { 0.55, 0.1 }, { 1, 1 } })
orbs.Acceleration = Vector3.new(0, 0.5, 0)
orbs.Rotation = NumberRange.new(0)
local glow = emitter("Glow", "5076152048", 0, 1, 0, NumberRange.new(0.28), NumberRange.new(0),
	{ { 0, 1 }, { 0.2, 3 }, { 1, 4 } },
	{ { 0, 0.95 }, { 0.15, 0.9 }, { 1, 1 } })
glow.Parent = center
glow.Brightness = 0.6
glow.ZOffset = -0.5

-- All shafts share an origin behind the animal: a radial flash, not scattered lines.
local streaks = emitter("Streaks", STREAK, 0, 6, 0, NumberRange.new(0.65, 0.9), NumberRange.new(0),
	{ { 0, 2.5 }, { 0.15, 5 }, { 0.7, 6 }, { 1, 6.5 } },
	{ { 0, 1 }, { 0.12, 0.65 }, { 0.5, 0.78 }, { 1, 1 } })
streaks.Parent = center
streaks.Rotation = NumberRange.new(0, 180)
streaks.RotSpeed = NumberRange.new(-3, 3)
streaks.Brightness = 0.8
streaks.ZOffset = -0.5

-- Broader translucent shafts underpin the fine lines without washing out the animal.
local rays = emitter("Rays", STREAK, 0, 4, 0.025, NumberRange.new(0.75, 1), NumberRange.new(0),
	{ { 0, 3 }, { 0.2, 6 }, { 1, 7 } },
	{ { 0, 1 }, { 0.15, 0.85 }, { 0.5, 0.9 }, { 1, 1 } })
rays.Parent = center
rays.Squash = NumberSequence.new(-0.4)
rays.Rotation = NumberRange.new(0, 180)
rays.RotSpeed = NumberRange.new(-3, 3)
rays.Brightness = 0.7
rays.ZOffset = -0.5

return part:GetFullName()
