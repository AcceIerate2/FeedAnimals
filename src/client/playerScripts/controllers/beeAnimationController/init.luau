-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beeAnimationConfig)

-- Essentials
local tau = math.pi * 2
local rad = math.rad
local motorNames = {
	"Torso",
	"Head",
	"LeftAntenna",
	"RightAntenna",
	"LeftArm",
	"RightArm",
	"LeftLeg",
	"RightLeg",
}

-- Helper Functions
local function wave(time: number, speed: number, lag: number?): number
	return math.sin(time * speed * tau - (lag or 0))
end

local function setTransform(motors, name: string, transform: CFrame)
	local motor = motors[name]
	if motor then
		motor.Transform = transform
	end
end

-->
-- Hovers every bee tagged config.Tag in place: wings flapping, body bobbing, head, antennae and limbs
-- following behind. Client-side only, by setting the bee's Motor6D transforms each frame.
local BeeAnimationController = knit.CreateController({
	Name = "BeeAnimationController",
	Bees = {}, -- [model]: { Motors, Phase }
})

-- Private Methods
function BeeAnimationController:addBee(model: Instance)
	if not model:IsA("Model") or self.Bees[model] then
		return
	end

	local motors, wings = {}, {}
	for _, motor in model:GetDescendants() do
		if not motor:IsA("Motor6D") then
			continue
		end
		local name = motor.Name
		-- Every wing joint (LeftWing, RightFrontWing, LeftBackWing...); tips and ribs ride along with theirs.
		local side = if name:sub(1, 4) == "Left" then -1 elseif name:sub(1, 5) == "Right" then 1 else nil
		if side and name:find("Wing") and not name:find("Tip") and not name:find("Rib") then
			table.insert(wings, { Motor = motor, Side = side })
		elseif table.find(motorNames, name) then
			motors[name] = motor
		end
	end

	-- A random start so bees side by side don't flap in sync. Bees in a ViewportFrame (UI previews) sit at the
	-- world origin, so they animate wherever the camera is.
	self.Bees[model] = {
		Motors = motors,
		Wings = wings,
		Phase = math.random() * 10,
		InViewport = model:FindFirstAncestorOfClass("ViewportFrame") ~= nil,
	}
end

function BeeAnimationController:removeBee(model: Instance)
	local bee = self.Bees[model]
	if not bee then
		return
	end

	self.Bees[model] = nil
	for _, motor in bee.Motors do
		if motor.Parent then
			motor.Transform = CFrame.identity
		end
	end
	for _, wing in bee.Wings do
		if wing.Motor.Parent then
			wing.Motor.Transform = CFrame.identity
		end
	end
end

function BeeAnimationController:animate(bee, time: number)
	local motors = bee.Motors
	local wings, hover = config.Wings, config.Hover
	local t = time + bee.Phase

	-- Wings flap around their roots; left wings point the other way, so they turn the other way.
	local flap = rad(wings.Raise + wings.Angle * wave(t, wings.Speed))
	for _, wing in bee.Wings do
		wing.Motor.Transform = CFrame.Angles(0, 0, wing.Side * flap)
	end

	-- Body bobs and sways; the parts on it trail the bob a little.
	local bob = wave(t, hover.Speed)
	setTransform(
		motors,
		"Torso",
		CFrame.new(0, hover.Height * bob, 0)
			* CFrame.Angles(rad(hover.Pitch * bob), 0, rad(hover.Roll * wave(t, hover.Speed * 0.5)))
	)
	setTransform(motors, "Head", CFrame.Angles(rad(config.Head.Angle * wave(t, hover.Speed, config.Head.Lag)), 0, 0))

	local antennae = config.Antennae
	local sway = rad(antennae.Angle * wave(t, hover.Speed, antennae.Lag))
	setTransform(motors, "LeftAntenna", CFrame.Angles(sway, 0, sway * 0.3))
	setTransform(motors, "RightAntenna", CFrame.Angles(sway, 0, -sway * 0.3))

	local limbs = config.Limbs
	local dangle = CFrame.Angles(rad(limbs.Angle * wave(t, hover.Speed, limbs.Lag)), 0, 0)
	for _, name in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		setTransform(motors, name, dangle)
	end
end

function BeeAnimationController:step()
	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position
	local time = os.clock()

	for model, bee in self.Bees do
		if not model.Parent then
			self.Bees[model] = nil
			continue
		end
		if not bee.InViewport and cameraPosition and (model:GetPivot().Position - cameraPosition).Magnitude > config.MaxDistance then
			continue
		end
		self:animate(bee, time)
	end
end

-- LifeCycle
function BeeAnimationController:KnitStart()
	for _, model in CollectionService:GetTagged(config.Tag) do
		self:addBee(model)
	end
	CollectionService:GetInstanceAddedSignal(config.Tag):Connect(function(model)
		self:addBee(model)
	end)
	CollectionService:GetInstanceRemovedSignal(config.Tag):Connect(function(model)
		self:removeBee(model)
	end)

	-- Motor transforms set before the physics step show the same frame.
	RunService.PreSimulation:Connect(function()
		self:step()
	end)
end

return BeeAnimationController
