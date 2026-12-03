-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)

-- Essentials
local animation = eggsConfig.Animation

-->
-- Draws every egg (parts tagged EggVisual, with an EggId attribute: boss drops, eggs on plots, eggs in hand,
-- the placing preview) as its egg model (eggsConfig.Template), on this screen only. It sits still on its bottom;
-- in hand it's welded on. The model is as tall as the egg part,
-- so it grows with it, and fades with its Fade attribute (0-1).
local EggVisualController = knit.CreateController({
	Name = "EggVisualController",
	Eggs = {}, -- [egg part]: { Mesh, Size (its model's own), Held, Ghost, Scale, Fade }
})

-- Private Methods
function EggVisualController:setup(egg: Instance)
	if not egg:IsA("BasePart") or self.Eggs[egg] then
		return
	end
	local template = eggsConfig.Template(egg:GetAttribute("EggId") or "")
	if not template then
		return
	end

	local mesh = template:Clone()
	mesh.Name = "EggVisual"
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CastShadow = false
	mesh.Massless = true
	-- In hand, or carried over a player's head (CarryService): welded on, like a tool's.
	local held = egg.Parent ~= nil and egg.Parent:IsA("Tool") or egg:GetAttribute("Carried") == true
	mesh.Anchored = not held
	local record = {
		Mesh = mesh,
		Size = template.Size,
		Facing = eggsConfig.Facing(template),
		Held = held,
		Ghost = egg:GetAttribute("Ghost") == true,
		Scale = 0,
		Fade = -1,
	}
	self.Eggs[egg] = record
	self:pose(egg, record)
	mesh.Parent = egg

	if held then
		-- In hand: posed once and welded to the handle.
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = egg
		weld.Part1 = mesh
		weld.Parent = mesh
	end
	egg.Destroying:Once(function()
		self.Eggs[egg] = nil
	end)
end

function EggVisualController:fade(record, amount: number)
	record.Fade = amount
	local base = if record.Ghost then eggsConfig.PreviewTransparency else 0
	record.Mesh.LocalTransparencyModifier = math.max(amount, base)
end

-- Puts it where it goes this frame: as tall as the egg part, on its bottom.
function EggVisualController:pose(egg: BasePart, record)
	local scale = egg.Size.Y / record.Size.Y
	if math.abs(scale - record.Scale) > 0.0005 then
		record.Scale = scale
		record.Mesh.Size = record.Size * scale
	end
	local fade = egg:GetAttribute("Fade") or 0
	if fade ~= record.Fade then
		self:fade(record, fade)
	end

	-- The placement preview, tinted where it can't go (its Blocked attribute, eggsConfig.PreviewBlocked).
	if record.Ghost then
		local blocked = egg:GetAttribute("Blocked") == true
		if blocked ~= record.Blocked then
			record.Blocked = blocked
			local tint = record.Tint
			if not tint then
				tint = Instance.new("Highlight")
				tint.FillColor = eggsConfig.PreviewBlocked.Color
				tint.FillTransparency = eggsConfig.PreviewBlocked.Fill
				tint.OutlineTransparency = 1
				tint.DepthMode = Enum.HighlightDepthMode.Occluded
				tint.Adornee = record.Mesh
				tint.Parent = record.Mesh
				record.Tint = tint
			end
			tint.Enabled = blocked
		end
	end

	local bottom = egg.CFrame * CFrame.new(0, -egg.Size.Y / 2, 0)
	record.Mesh.CFrame = bottom * CFrame.new(0, record.Mesh.Size.Y / 2, 0) * record.Facing
end

-- Poses this egg now (the placement preview, the frame it moves), so it never trails a frame behind.
function EggVisualController:PoseNow(egg: BasePart)
	local record = self.Eggs[egg]
	if record and not record.Held then
		self:pose(egg, record)
	end
end

-- A boss egg flying out (its Flight attributes, set by BossService): moved along its arc here every frame, so
-- it's smooth (the server only puts it down where it lands). Returns whether it's still in the air.
function EggVisualController:fly(egg: BasePart, record): boolean
	local start = egg:GetAttribute("FlightStart")
	if not start or record.Landed then
		return false
	end
	local alpha = (workspace:GetServerTimeNow() - start) / (egg:GetAttribute("FlightTime") or 1)
	local from, to = egg:GetAttribute("FlightFrom"), egg:GetAttribute("FlightTo")
	-- It lands facing forwards (BossService: towards the last zone); the whole-turn tumble ends back on that.
	local facing = CFrame.Angles(0, egg:GetAttribute("FlightFacing") or 0, 0)
	if alpha >= 1 or not from or not to then
		record.Landed = true
		if to then
			egg.CFrame = CFrame.new(to) * facing
		end
		return false
	end
	alpha = math.max(alpha, 0)
	local spin = egg:GetAttribute("FlightSpin") or Vector3.zero
	local height = egg:GetAttribute("FlightHeight") or 0
	local position = from:Lerp(to, alpha) + Vector3.new(0, height * 4 * alpha * (1 - alpha), 0)
	egg.CFrame = CFrame.new(position) * facing * CFrame.Angles(spin.X * alpha, spin.Y * alpha, spin.Z * alpha)
	return true
end

-- LifeCycle
function EggVisualController:KnitStart()
	for _, egg in CollectionService:GetTagged("EggVisual") do
		task.spawn(self.setup, self, egg)
	end
	CollectionService:GetInstanceAddedSignal("EggVisual"):Connect(function(egg)
		self:setup(egg)
	end)

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		for egg, record in self.Eggs do
			if not egg.Parent then
				self.Eggs[egg] = nil
			elseif not record.Held then
				local flying = self:fly(egg, record)
				local near = (egg.Position - camera.CFrame.Position).Magnitude <= animation.Distance
				if flying or near or math.abs(egg.Size.Y / record.Size.Y - record.Scale) > 0.0005 then
					self:pose(egg, record)
				end
			end
		end
	end)
end

return EggVisualController
