-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)

-- Essentials
local eggAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Eggs")
local animation = eggsConfig.Animation
local tau = math.pi * 2
local tailNames = { Belly2 = 1, Belly3 = 2, Stinger = 2 } -- which tail joint each turns at

-- Helper Functions
-- The egg model's parts, each with where it sits from the egg's bottom middle (at the model's own size), its
-- own size, and which bit of it it is (the shell, the baby, or a tail segment).
local function measure(template: Model)
	local root = template:FindFirstChild("Root")
	local bottom = (root and root.CFrame or template:GetPivot()) * CFrame.new(0, -0.1, 0)
	local _, size = template:GetBoundingBox()
	local baby = template:FindFirstChild("Baby")
	local function at(name: string): Vector3?
		local part = baby and baby:FindFirstChild(name)
		return part and bottom:PointToObjectSpace(part.Position)
	end
	-- the tail turns where each segment meets the one before it
	local belly1, belly2, belly3 = at("Belly1"), at("Belly2"), at("Belly3")
	return {
		Bottom = bottom,
		Height = size.Y,
		BabyMiddle = at("Torso") or Vector3.new(0, size.Y * 0.45, 0),
		Joints = {
			if belly1 and belly2 then (belly1 + belly2) / 2 else nil,
			if belly2 and belly3 then (belly2 + belly3) / 2 else nil,
		},
	}
end

-->
-- Draws every egg (parts tagged EggVisual, with an EggId attribute: boss drops, eggs on plots, eggs in hand,
-- the placing preview) as its bee's egg model, on this screen only. On the ground and on plots the egg rocks
-- and the baby inside floats, sways and curls its tail, every frame; in hand it's welded on and keeps still.
-- The model is as tall as the egg part, so it grows with it, and fades with its Fade attribute (0-1).
local EggVisualController = knit.CreateController({
	Name = "EggVisualController",
	Templates = {}, -- [eggId]: measure()
	Eggs = {}, -- [egg part]: its drawn model and parts
})

-- Private Methods
function EggVisualController:template(eggId: string)
	if self.Templates[eggId] == nil then
		local template = eggAssets:FindFirstChild(eggId)
		self.Templates[eggId] = if template then measure(template) else false
	end
	return self.Templates[eggId] or nil
end

function EggVisualController:setup(egg: Instance)
	if not egg:IsA("BasePart") or self.Eggs[egg] then
		return
	end
	local eggId = egg:GetAttribute("EggId")
	local info = eggId and self:template(eggId)
	local template = eggId and eggAssets:FindFirstChild(eggId)
	if not info or not template then
		return
	end

	local model = template:Clone()
	model.Name = "EggVisual"
	local entries = {}
	local emitters = {}
	local held = egg.Parent ~= nil and egg.Parent:IsA("Tool")
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.CanCollide, child.CanQuery, child.CanTouch = false, false, false
			child.CastShadow = false
			child.Anchored = not held
			child.Massless = true
			local inBaby = child:IsDescendantOf(model:FindFirstChild("Baby") or model)
				and model:FindFirstChild("Baby") ~= nil
			table.insert(entries, {
				Part = child,
				Offset = info.Bottom:ToObjectSpace(child.CFrame),
				Size = child.Size,
				Baby = inBaby,
				Tail = if inBaby then tailNames[child.Name] else nil,
				Transparency = child.Transparency,
			})
		elseif child:IsA("ParticleEmitter") then
			table.insert(emitters, { Emitter = child, Size = child.Size, Speed = child.Speed, Acceleration = child.Acceleration })
		elseif child:IsA("PointLight") then
			table.insert(emitters, { Light = child, Range = child.Range })
		end
	end
	local record = {
		Model = model,
		Info = info,
		Entries = entries,
		Emitters = emitters,
		Held = held,
		Ghost = egg:GetAttribute("Ghost") == true,
		Phase = math.random() * tau, -- so eggs side by side don't rock in step
		Scale = 0,
		Fade = -1,
	}
	self.Eggs[egg] = record
	self:pose(egg, record, 0)
	model.Parent = egg

	if held then
		-- In hand: posed once and welded to the handle.
		for _, entry in entries do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = egg
			weld.Part1 = entry.Part
			weld.Parent = entry.Part
		end
	end
	egg.Destroying:Once(function()
		self.Eggs[egg] = nil
	end)
end

-- Its particles and light grow with it.
function EggVisualController:rescale(record, scale: number)
	record.Scale = scale
	for _, entry in record.Entries do
		entry.Part.Size = entry.Size * scale
	end
	for _, item in record.Emitters do
		if item.Emitter then
			local keys = {}
			for _, key in item.Size.Keypoints do
				table.insert(keys, NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale))
			end
			item.Emitter.Size = NumberSequence.new(keys)
			item.Emitter.Speed = NumberRange.new(item.Speed.Min * scale, item.Speed.Max * scale)
			item.Emitter.Acceleration = item.Acceleration * scale
		else
			item.Light.Range = item.Range * scale
		end
	end
end

function EggVisualController:fade(record, amount: number)
	record.Fade = amount
	local base = if record.Ghost then eggsConfig.PreviewTransparency else 0
	for _, entry in record.Entries do
		entry.Part.LocalTransparencyModifier = math.max(amount, base)
	end
	for _, item in record.Emitters do
		local on = amount < 0.5 and not record.Ghost
		if item.Emitter then
			item.Emitter.Enabled = on
		else
			item.Light.Enabled = on
		end
	end
end

-- Puts every part where it goes this frame: on the egg's bottom, rocking (unless held or hatching), the baby
-- floating and swaying, its tail curling.
function EggVisualController:pose(egg: BasePart, record, now: number)
	local info = record.Info
	local scale = egg.Size.Y / info.Height
	if math.abs(scale - record.Scale) > 0.0005 then
		self:rescale(record, scale)
	end
	local fade = egg:GetAttribute("Fade") or 0
	if fade ~= record.Fade then
		self:fade(record, fade)
	end

	local bottom = egg.CFrame * CFrame.new(0, -egg.Size.Y / 2, 0)
	local still = record.Held or egg:GetAttribute("Hatching") or (egg:GetAttribute("FlightStart") and not record.Landed)
	local t = now + record.Phase
	if not still then
		bottom *= CFrame.Angles(0, 0, math.rad(animation.RockAngle) * math.sin(t * tau / animation.RockTime))
	end
	local middle = info.BabyMiddle * scale
	local baby = CFrame.new(middle)
		* CFrame.new(0, if still then 0 else animation.Bob * scale * math.sin(t * tau / animation.BobTime), 0)
		* CFrame.Angles(0, if still then 0 else math.rad(animation.Sway) * math.sin(t * tau / (animation.BobTime * 1.7)), 0)
		* CFrame.new(-middle)
	local curl = if still then 0 else math.rad(animation.TailCurl) * (0.5 + 0.5 * math.sin(t * tau / animation.TailTime))
	local tails = {}
	local turned = CFrame.identity
	for index, joint in info.Joints do
		if joint then
			local at = CFrame.new(joint * scale)
			turned *= at * CFrame.Angles(-curl, 0, 0) * at:Inverse()
		end
		tails[index] = turned
	end

	local parts, cframes = {}, {}
	for _, entry in record.Entries do
		local offset = CFrame.new(entry.Offset.Position * scale) * entry.Offset.Rotation
		local cf
		if not entry.Baby then
			cf = bottom * offset
		elseif entry.Tail then
			cf = bottom * baby * (tails[entry.Tail] or CFrame.identity) * offset
		else
			cf = bottom * baby * offset
		end
		table.insert(parts, entry.Part)
		table.insert(cframes, cf)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
	if alpha >= 1 or not from or not to then
		record.Landed = true
		if to then
			egg.CFrame = CFrame.new(to)
		end
		return false
	end
	alpha = math.max(alpha, 0)
	local spin = egg:GetAttribute("FlightSpin") or Vector3.zero
	local height = egg:GetAttribute("FlightHeight") or 0
	local position = from:Lerp(to, alpha) + Vector3.new(0, height * 4 * alpha * (1 - alpha), 0)
	egg.CFrame = CFrame.new(position) * CFrame.Angles(spin.X * alpha, spin.Y * alpha, spin.Z * alpha)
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
		local now = os.clock()
		for egg, record in self.Eggs do
			if not egg.Parent then
				self.Eggs[egg] = nil
			elseif not record.Held then
				local flying = self:fly(egg, record)
				local near = (egg.Position - camera.CFrame.Position).Magnitude <= animation.Distance
				if flying or near or math.abs(egg.Size.Y / record.Info.Height - record.Scale) > 0.0005 then
					self:pose(egg, record, now)
				end
			end
		end
	end)
end

return EggVisualController
