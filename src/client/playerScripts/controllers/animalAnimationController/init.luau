-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalAnimationsConfig)

-- Essentials
local animations = {} -- [asset id]: its Animation, made once

-- Helper Functions
local function animationFor(id: string): Animation
	if not animations[id] then
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		animations[id] = animation
	end
	return animations[id]
end

-->
-- Plays every animal's animations (animalAnimationsConfig) on this screen only: models tagged config.Tag with an
-- AnimalId attribute stand playing their idle; AnimalController switches them to walking while they move, and
-- BossAnimationController plays bosses' attacks. Animals further than MaxDistance from the camera pause.
local AnimalAnimationController = knit.CreateController({
	Name = "AnimalAnimationController",
	Animals = {}, -- [model]: { Tracks = { Idle, Move, Attacks = { [name]: track } }, Moving, Paused, InViewport }
})

-- Public Methods
-- Starts animating this model (its AnimalId attribute picks the set). Tagged models are added by themselves.
function AnimalAnimationController:Add(model: Instance)
	if self.Animals[model] or not (model:IsA("Model")) then
		return
	end
	local set = config.Get(model:GetAttribute("AnimalId") or "")
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not set or not animator then
		return
	end

	local function load(id: string, looped: boolean, priority: Enum.AnimationPriority): AnimationTrack
		local track = animator:LoadAnimation(animationFor(id))
		track.Looped = looped
		track.Priority = priority
		return track
	end
	local tracks = {
		Idle = load(set.Idle, true, Enum.AnimationPriority.Idle),
		Move = load(set.Move, true, Enum.AnimationPriority.Movement),
		Attacks = {},
	}
	for name, id in set.Attacks do
		tracks.Attacks[name] = load(id, false, Enum.AnimationPriority.Action)
	end
	-- A random start so animals side by side aren't in step.
	tracks.Idle:Play(0)
	tracks.Idle.TimePosition = math.random() * math.max(tracks.Idle.Length, 0.1)
	self.Animals[model] = {
		Tracks = tracks,
		Moving = false,
		Paused = false,
		InViewport = model:FindFirstAncestorOfClass("ViewportFrame") ~= nil,
	}
end

function AnimalAnimationController:Remove(model: Instance)
	local record = self.Animals[model]
	if not record then
		return
	end
	self.Animals[model] = nil
	record.Tracks.Idle:Stop(0)
	record.Tracks.Move:Stop(0)
	for _, track in record.Tracks.Attacks do
		track:Stop(0)
	end
end

-- Walking (moving, at speed studs/s at its size) or standing still.
function AnimalAnimationController:SetMoving(model: Model, moving: boolean, speed: number?)
	local record = self.Animals[model]
	if not record then
		return
	end
	local tracks = record.Tracks
	if moving ~= record.Moving then
		record.Moving = moving
		if moving then
			tracks.Move:Play(config.FadeTime)
			tracks.Idle:Stop(config.FadeTime)
		else
			tracks.Idle:Play(config.FadeTime)
			tracks.Move:Stop(config.FadeTime)
		end
	end
	if moving and not record.Paused then
		tracks.Move:AdjustSpeed(math.max((speed or config.MoveSpeed) / config.MoveSpeed, 0.5))
	end
end

-- Plays one of its attacks (by name, or a random one). Returns the track, or nil if it has no attacks.
function AnimalAnimationController:PlayAttack(model: Model, name: string?, speed: number?): AnimationTrack?
	local record = self.Animals[model]
	if not record then
		return nil
	end
	local attacks = record.Tracks.Attacks
	local track = name and attacks[name]
	if not track then
		local all = {}
		for _, attack in attacks do
			table.insert(all, attack)
		end
		track = all[math.random(1, math.max(#all, 1))]
	end
	if track then
		track:Play(0.05, 1, speed or 1)
	end
	return track
end

-- Stops everything where it is (a boss's death).
function AnimalAnimationController:Freeze(model: Model)
	local record = self.Animals[model]
	if not record then
		return
	end
	record.Frozen = true
	for _, track in { record.Tracks.Idle, record.Tracks.Move } do
		track:AdjustSpeed(0)
	end
	for _, track in record.Tracks.Attacks do
		track:AdjustSpeed(0)
	end
end

-- Private Methods
-- Far away ones pause (on their current frame) and pick up again when you come back.
function AnimalAnimationController:step()
	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position
	for model, record in self.Animals do
		if not model.Parent then
			self:Remove(model)
			continue
		end
		if record.InViewport or record.Frozen or not cameraPosition then
			continue
		end
		local far = (model:GetPivot().Position - cameraPosition).Magnitude > config.MaxDistance
		if far ~= record.Paused then
			record.Paused = far
			local speed = if far then 0 else 1
			record.Tracks.Idle:AdjustSpeed(speed)
			record.Tracks.Move:AdjustSpeed(speed)
		end
	end
end

-- LifeCycle
function AnimalAnimationController:KnitStart()
	for _, model in CollectionService:GetTagged(config.Tag) do
		task.spawn(self.Add, self, model)
	end
	CollectionService:GetInstanceAddedSignal(config.Tag):Connect(function(model)
		self:Add(model)
	end)
	CollectionService:GetInstanceRemovedSignal(config.Tag):Connect(function(model)
		self:Remove(model)
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		elapsed += deltaTime
		if elapsed >= 0.25 then
			elapsed = 0
			self:step()
		end
	end)
end

return AnimalAnimationController
