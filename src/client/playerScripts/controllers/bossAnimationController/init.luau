-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local bossEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.bossEffectsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local moves = zonesConfig.BossMoves
local look = bossEffectsConfig.Animation
local rad = math.rad
local tau = math.pi * 2
local linear = function(a: number): number
	return a
end
local out = function(a: number): number
	return 1 - (1 - a) ^ 3
end
local inOut = function(a: number): number
	return if a < 0.5 then 4 * a ^ 3 else 1 - (-2 * a + 2) ^ 3 / 2
end

-- The stinger strike: { time, lift (studs up), lean (degrees, + is back), curl (degrees per abdomen segment, + whips
-- the stinger forward), arms, easing into the next }. Rears back fast, coils, snaps forward in 0.05s past its
-- target, knocks back off the impact, holds and eases home. BossController's lunge is on the same timings.
local attackKeys = {
	{ 0, 0, 0, 0, 0, out },
	{ 0.18, 1.2, 18, -14, -26, linear },
	{ 0.28, 1.3, 20, -16, -28, linear },
	{ 0.3, 1.3, 20, -16, -28, linear },
	{ 0.35, -1.8, -18, 24, 30, out },
	{ 0.39, -1.4, -13, 19, 24, linear },
	{ 0.5, -1.3, -12, 18, 22, inOut },
	{ 0.8, 0, 0, 0, 0, linear },
}
-- The killing hit's jolt: { time, lift, tip (degrees back), roll, curl, kick, flap, head }, rattling hard.
local deathKeys = {
	{ 0, 0, 0, 0, 0, 0, 0, 0 },
	{ 0.03, 0.6, -16, 10, -0.6, 0.5, 40, -0.9 },
	{ 0.06, 0.7, -13, -9, -0.5, -0.5, -40, -0.7 },
	{ 0.09, 0.75, -15, 8, -0.5, 0.45, 38, -0.8 },
	{ 0.12, 0.8, -12, -6, -0.4, -0.4, -30, -0.6 },
}

-- Helper Functions
-- Where it is between the keys at time t: the key before, the key after and how far between, eased by the
-- function at easeIndex in the key before (linear without one).
local function between(keys, t: number, easeIndex: number?)
	if t <= keys[1][1] then
		return keys[1], keys[1], 0
	end
	for index = 1, #keys - 1 do
		local a, b = keys[index], keys[index + 1]
		if t < b[1] then
			local ease = if easeIndex then a[easeIndex] or linear else linear
			return a, b, ease((t - a[1]) / (b[1] - a[1]))
		end
	end
	return keys[#keys], keys[#keys], 0
end

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function side(name: string): number
	return if name:sub(1, 4) == "Left" then -1 else 1
end

-- Which part of the body a joint moves (by its part's name), like the old keyframe builder grouped them.
local function group(name: string, parent: string): string?
	if name:find("Vein") or name:find("Tip") then
		return nil
	elseif name:find("Wing") then
		return "Wing"
	elseif name:find("UpperArm") or name:find("ScytheArm") or name:find("Hip") then
		return "UpperLimb"
	elseif name:find("Forearm") or name:find("ScytheBlade") or name:find("Thigh") then
		return "LowerLimb"
	elseif name:find("Antenna") then
		return "Antenna"
	elseif name:find("^Abdomen%d") or name == "Waist" then
		return "Abdomen"
	elseif name == "Stinger" then
		return "Stinger"
	elseif name == "Neck" or (name == "Head" and parent == "Torso") then
		return "Head"
	end
	return nil
end

-->
-- Animates the zone bosses in code, on this screen only, by setting their joints every frame (no animations
-- to publish): hovering with fast wingbeats and drifting limbs; the stinger strike from its AttackAt (server
-- time, so every screen strikes together); the death jolt from its DiedAt. Bosses further than
-- Animation.Distance from your camera hold still.
local BossAnimationController = knit.CreateController({
	Name = "BossAnimationController",
	Bosses = {}, -- [boss]: { Root = its root joint, Joints = { { Motor, Kind, Side } }, Clock }
})

-- Public Methods
-- Holds its idle still for a moment (a hit's freeze); its strike and death go on.
function BossAnimationController:Freeze(boss: Model, seconds: number)
	local record = self.Bosses[boss]
	if record then
		record.FrozenUntil = os.clock() + seconds
	end
end

-- Private Methods
function BossAnimationController:addBoss(boss: Instance)
	if not boss:IsA("Model") or self.Bosses[boss] then
		return
	end
	local record = { Joints = {}, Clock = math.random() * 10 }
	for _, motor in boss:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			if motor.Part0.Name == "HumanoidRootPart" then
				record.Root = motor
			else
				local kind = group(motor.Part1.Name, motor.Part0.Name)
				if kind then
					table.insert(record.Joints, { Motor = motor, Kind = kind, Side = side(motor.Part1.Name) })
				end
			end
		end
	end
	self.Bosses[boss] = record
end

-- Its pose this frame.
function BossAnimationController:animate(boss: Model, record, now: number, deltaTime: number)
	if os.clock() >= (record.FrozenUntil or 0) then
		record.Clock += deltaTime
	end

	-- Hovering: the body bobs and sways, wings beat, limbs, head, antennae and abdomen drift behind it.
	local phase = tau * record.Clock / look.HoverTime
	local function wave(lag: number): number
		return math.sin(phase - lag)
	end
	local flap = math.sin(tau * record.Clock * look.Wingbeats)
	local root = CFrame.new(0, look.Bob * wave(0), 0) * CFrame.Angles(rad(3) * math.cos(phase), 0, rad(2) * wave(0))
	local poses = {}
	for index, joint in record.Joints do
		local kind, s = joint.Kind, joint.Side
		poses[index] = if kind == "Wing"
			then CFrame.Angles(0, s * rad(8) * flap, s * rad(look.WingAngle) * flap)
			elseif kind == "UpperLimb" then CFrame.Angles(rad(6) * wave(0.8), 0, 0)
			elseif kind == "LowerLimb" then CFrame.Angles(rad(8) * wave(1.2), 0, 0)
			elseif kind == "Head" then CFrame.Angles(rad(3) * wave(0.5), 0, 0)
			elseif kind == "Antenna" then CFrame.Angles(rad(10) * wave(1), 0, 0)
			elseif kind == "Abdomen" then CFrame.Angles(rad(4) * wave(0.9), 0, 0)
			else CFrame.identity
	end

	-- The death jolt takes over everything.
	local diedAt = boss:GetAttribute("DiedAt")
	if diedAt then
		local a, b, alpha = between(deathKeys, now - diedAt)
		local lift, tip, roll = lerp(a[2], b[2], alpha), lerp(a[3], b[3], alpha), lerp(a[4], b[4], alpha)
		local curl, kick = lerp(a[5], b[5], alpha), lerp(a[6], b[6], alpha)
		local flapAngle, head = lerp(a[7], b[7], alpha), lerp(a[8], b[8], alpha)
		root = CFrame.new(0, lift, 0) * CFrame.Angles(rad(tip), 0, rad(roll))
		for index, joint in record.Joints do
			local kind, s = joint.Kind, joint.Side
			local legCurl = curl + kick * s
			poses[index] = if kind == "Wing"
				then CFrame.Angles(0, 0, s * rad(flapAngle))
				elseif kind == "UpperLimb" then CFrame.Angles(rad(45) * legCurl, 0, s * -rad(22) * legCurl)
				elseif kind == "LowerLimb" then CFrame.Angles(rad(65) * legCurl, 0, 0)
				elseif kind == "Head" then CFrame.Angles(rad(18) * head, 0, 0)
				elseif kind == "Antenna" then CFrame.Angles(rad(30) * head, 0, s * rad(10) * kick)
				else CFrame.Angles(rad(9) * curl, 0, 0) -- abdomen and stinger
		end
	else
		-- The stinger strike, blended in quickly and out over its last moments (back into the hover).
		local attackAt = boss:GetAttribute("AttackAt")
		local t = if attackAt then now - attackAt else math.huge
		if t >= 0 and t < moves.AttackLength then
			local weight = math.min(t / look.BlendIn, 1) * math.min((moves.AttackLength - t) / look.BlendOut, 1)
			local a, b, alpha = between(attackKeys, t, 6)
			local lift, lean = lerp(a[2], b[2], alpha), lerp(a[3], b[3], alpha)
			local curl, arms = lerp(a[4], b[4], alpha), lerp(a[5], b[5], alpha)
			root = root:Lerp(CFrame.new(0, lift, 0) * CFrame.Angles(rad(lean), 0, 0), weight)
			for index, joint in record.Joints do
				local kind, s = joint.Kind, joint.Side
				local strike = if kind == "Abdomen"
					then CFrame.Angles(rad(curl), 0, 0)
					elseif kind == "Stinger" then CFrame.Angles(rad(curl * 0.6), 0, 0)
					elseif kind == "UpperLimb" then CFrame.Angles(rad(arms), 0, s * rad(math.abs(arms) * 0.4))
					else nil
				if strike then
					poses[index] = poses[index]:Lerp(strike, weight)
				end
			end
		end
	end

	if record.Root then
		record.Root.Transform = root
	end
	for index, joint in record.Joints do
		joint.Motor.Transform = poses[index]
	end
end

-- LifeCycle
function BossAnimationController:KnitStart()
	for _, boss in CollectionService:GetTagged("Boss") do
		self:addBoss(boss)
	end
	CollectionService:GetInstanceAddedSignal("Boss"):Connect(function(boss)
		self:addBoss(boss)
	end)
	CollectionService:GetInstanceRemovedSignal("Boss"):Connect(function(boss)
		self.Bosses[boss] = nil
	end)

	-- Before physics, so the joints are posed this frame.
	RunService.PreSimulation:Connect(function(deltaTime: number)
		local camera = workspace.CurrentCamera
		local now = workspace:GetServerTimeNow()
		for boss, record in self.Bosses do
			if not boss.Parent then
				self.Bosses[boss] = nil
			elseif (boss:GetPivot().Position - camera.CFrame.Position).Magnitude <= look.Distance then
				-- One boss going wrong mustn't stop the others animating.
				local ok, err = pcall(self.animate, self, boss, record, now, deltaTime)
				if not ok and not record.Warned then
					record.Warned = true
					warn(`[BossAnimationController] {boss:GetFullName()}: {err}`)
				end
			end
		end
	end)
end

return BossAnimationController
