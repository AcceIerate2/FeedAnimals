-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local carryConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.carryConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local steady = carryConfig.Steady
local heldShoulder = CFrame.Angles(math.rad(steady.HeldShoulder), 0, 0)

-- Helper Functions
local function lock(character: Model, partName: string, jointName: string, pose: CFrame, amount: number)
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		joint.Transform = joint.Transform:Lerp(pose, amount)
	end
end

-- The egg or animal in their hand, if any.
local function heldTool(character: Model): Tool?
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and (tool:GetAttribute("EggId") or tool:GetAttribute("AnimalId")) then
		return tool
	end
	return nil
end

-->
-- Roblox plays the run animation faster the faster you go (several times over at high Speed levels), and whatever
-- you're holding rides on that bobbing torso and swinging arm, so it shook like mad. While you run fast holding an
-- egg or animal, those joints are held straight instead (carryConfig.Steady).
local SteadyHoldController = knit.CreateController({
	Name = "SteadyHoldController",
	Amounts = {}, -- [character]: 0-1, how locked it is
})

-- Private Methods
-- How locked it should be: 0 unless they're holding something, then by how fast they're going.
function SteadyHoldController:wanted(other: Player, character: Model, root: BasePart): (number, boolean)
	local inHand = heldTool(character) ~= nil
	if not inHand and (other:GetAttribute("CarriedEggs") or 0) <= 0 then
		return 0, false
	end
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	return math.clamp((speed - steady.From) / math.max(steady.Full - steady.From, 1e-3), 0, 1), inHand
end

function SteadyHoldController:pose(character: Model, amount: number, inHand: boolean, now: number)
	lock(character, "LowerTorso", "Root", CFrame.identity, amount)
	lock(character, "HumanoidRootPart", "RootJoint", CFrame.identity, amount) -- R6
	-- Not through a boss's knockback, which leans the waist.
	local knockedAt = character:GetAttribute("KnockbackAt")
	if not knockedAt or now - knockedAt >= zonesConfig.Knockback.Length then
		lock(character, "UpperTorso", "Waist", CFrame.identity, amount)
	end
	if inHand then
		lock(character, "RightUpperArm", "RightShoulder", heldShoulder, amount)
		lock(character, "RightLowerArm", "RightElbow", CFrame.identity, amount)
		lock(character, "RightHand", "RightWrist", CFrame.identity, amount)
	end
end

function SteadyHoldController:update(deltaTime: number)
	local camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()
	local step = deltaTime / math.max(steady.BlendTime, 0.01)
	local seen = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end
		if other ~= Players.LocalPlayer and (root.Position - camera.CFrame.Position).Magnitude > steady.Distance then
			continue
		end
		seen[character] = true
		local goal, inHand = self:wanted(other, character, root)
		local amount = self.Amounts[character] or 0
		amount += math.clamp(goal - amount, -step, step)
		self.Amounts[character] = if amount > 0 then amount else nil
		if amount > 0 then
			self:pose(character, amount, inHand, now)
		end
	end
	for character in self.Amounts do
		if not seen[character] then
			self.Amounts[character] = nil
		end
	end
end

-- LifeCycle
function SteadyHoldController:KnitStart()
	-- After the animations, before physics.
	RunService.PreSimulation:Connect(function(deltaTime: number)
		self:update(deltaTime)
	end)
end

return SteadyHoldController
