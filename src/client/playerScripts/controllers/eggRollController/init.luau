-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local mysteryEggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.mysteryEggsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local look = mysteryEggsConfig.Roll
local random = Random.new()

-- Helper Functions
local function play(path: string, at: Vector3, pitch: number)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > look.Distance then
		return
	end
	local node: Instance? = SoundService:FindFirstChild("src")
	node = node and node:FindFirstChild("Sfx")
	for part in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(part)
	end
	if node and node:IsA("Sound") then
		local sound = node:Clone()
		sound.PlaybackSpeed = pitch
		sound.Parent = SoundService
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
end

-- Its model at the roll's size, with where its pivot goes to stand upright on the ground, centred (some pivots
-- are turned, like the Chupacabra's).
local function rollModel(animalId: string, mutation: string?)
	local template = animalsConfig.Template(animalId, mutation)
	if not template then
		return nil
	end
	local model = template:Clone()
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	local _, size = model:GetBoundingBox()
	local scale = model:GetScale() * look.Size / math.max(size.X, size.Y, size.Z)
	model:ScaleTo(scale)
	model:PivotTo(primary.CFrame.Rotation:Inverse() * model:GetPivot())
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf, half = part.CFrame, part.Size / 2
			local x, y, z = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
			local reach = x:Abs() + y:Abs() + z:Abs()
			low, high = low:Min(cf.Position - reach), high:Max(cf.Position + reach)
		end
	end
	local feet = Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
	return { Model = model, Scale = scale, Offset = CFrame.new(feet):Inverse() * model:GetPivot(), Height = high.Y - low.Y }
end

-->
-- A mystery egg's roll (mysteryEggsConfig.Roll), on every screen: its pack's animals flick by where it was, slowing
-- down, and land on the one the server hatched.
local EggRollController = knit.CreateController({ Name = "EggRollController" })

-- Public Methods
-- Plays the whole roll (yields until it's over). resultEggId: what it hatched ("Lindworm:Gold").
function EggRollController:Play(packId: string, resultEggId: string, ground: Vector3, owner: Player?)
	local pack = mysteryEggsConfig.Packs[packId]
	local result = eggsConfig.Eggs[resultEggId]
	if not pack or not result or not result.Animal then
		return
	end
	local endsAt = os.clock() + mysteryEggsConfig.RollDuration()
	-- On its own thread: whatever goes wrong showing it, the reveal still comes on time.
	task.spawn(self.show, self, pack, packId, result, ground, owner or Players.LocalPlayer, endsAt)
	task.wait(endsAt - os.clock())
end

-- Private Methods
function EggRollController:show(pack, packId: string, result, ground: Vector3, owner: Player, endsAt: number)
	local started = endsAt - mysteryEggsConfig.RollDuration()
	local shown = {}
	for _, entry in pack.Odds do
		shown[entry.Animal] = rollModel(entry.Animal)
	end
	local final = rollModel(result.Animal, result.Mutation)
	local sequence = mysteryEggsConfig.Sequence(packId, result.Animal, random)

	local anchor = Instance.new("Part")
	anchor.Name = "EggRoll"
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(ground)
	anchor.Parent = workspace
	local vfx = ReplicatedStorage.Assets:FindFirstChild("Vfx")
	local template = vfx and vfx:FindFirstChild(look.Template)
	-- One highlight, moved onto whichever animal is showing.
	local highlight = Instance.new("Highlight")
	highlight.FillColor, highlight.OutlineColor = look.Highlight.Color, look.Highlight.Color
	highlight.FillTransparency, highlight.OutlineTransparency = look.Highlight.Rolling, look.Highlight.Outline
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = anchor
	local gui = template and template:Clone()
	if gui then
		gui.Enabled = true
		gui.Adornee = anchor
		gui.Parent = anchor
	end

	local stepStarts, at = {}, 0
	for step = 1, #sequence do
		stepStarts[step] = at
		at += mysteryEggsConfig.StepTime(math.min(step, #sequence - 1))
	end

	local step, current, stepped = 0, nil, 0
	local connection
	local function finish()
		connection:Disconnect()
		anchor:Destroy()
		for _, entry in shown do
			entry.Model:Destroy()
		end
		if final then
			final.Model:Destroy()
		end
	end
	connection = RunService.RenderStepped:Connect(function()
		if os.clock() >= endsAt then
			finish()
			return
		end
		local now = os.clock() - started
		local was = step
		while step < #sequence and now >= stepStarts[step + 1] do
			step += 1
		end
		local landed = step == #sequence
		if step ~= was then
			if current then
				current.Model.Parent = nil
			end
			current = if landed then final else shown[sequence[step]]
			stepped = os.clock()
			if current then
				current.Model.Parent = workspace
				highlight.Adornee = current.Model
			end
			if gui then
				local animal = animalsConfig.Animals[sequence[step]]
				local color = rarityColors[animal.Rarity] or rarityColors.Common
				gui.AnimalName.Text = if landed then animalsConfig.DisplayName(result.Animal, result.Mutation) else animal.Name
				gui.Rarity.Text = animal.Rarity
				gui.Rarity.TextColor3 = color
				gui.AnimalName.TextColor3 = if landed and result.Mutation ~= "Normal"
					then animalsConfig.Mutations[result.Mutation].Color
					else Color3.new(1, 1, 1)
			end
			local pitch = look.TickPitch.Min + (look.TickPitch.Max - look.TickPitch.Min) * step / #sequence
			play(if landed then look.LandSound else look.TickSound, ground, if landed then 1 else pitch)
		end
		if not current then
			return
		end

		local settle = TweenService:GetValue(
			math.clamp((os.clock() - stepped) / look.PopTime, 0, 1),
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		)
		if landed then
			local shown = math.clamp((os.clock() - stepped) / look.Highlight.RevealTime, 0, 1)
			highlight.FillTransparency = look.Highlight.Rolling + (1 - look.Highlight.Rolling) * shown
		end
		local from = if landed then look.LandPop else look.Pop
		local pop = from + (1 - from) * settle
		current.Model:ScaleTo(current.Scale * pop)
		local feet = ground + Vector3.new(0, look.Lift, 0)
		local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
		local toward = if root then (root.Position - feet) * Vector3.new(1, 0, 1) else Vector3.zero
		local facing = if toward.Magnitude > 0.05 then CFrame.lookAt(feet, feet + toward) else CFrame.new(feet)
		local offset = current.Offset
		current.Model:PivotTo(
			facing * CFrame.Angles(0, math.rad(look.Turn), 0) * (offset.Rotation + offset.Position * pop)
		)
		-- The label on top of whatever's showing (not bobbing about with each one's height).
		anchor.CFrame = CFrame.new(feet + Vector3.new(0, look.Size + 0.5, 0))
	end)
end

return EggRollController
