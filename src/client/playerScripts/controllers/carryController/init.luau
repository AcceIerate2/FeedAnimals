-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local carryConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.carryConfig)
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)

-- Helper Functions
-- A joint the pose can drive: classic Motor6Ds and the newer AnimationConstraints both take a Transform.
local function jointOf(character: Model, partName: string, jointName: string): Instance?
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

-->
-- Shows CarryService's messages (picked up 2/3, too many, brought home, dropped) as notifications, and poses
-- everyone who's carrying eggs (their CarriedEggs attribute) with both arms out in front, round the egg.
local CarryController = knit.CreateController({
	Name = "CarryController",
	Config = carryConfig,
	Weights = {}, -- [character]: 0-1, how far their arms are raised
})

-- Private Methods
-- Their arms at weight (0 = as the animations have them, 1 = all the way round the egg).
function CarryController:pose(character: Model, weight: number)
	local arms = self.Config.Arms
	for _, side in { "Right", "Left" } do
		local inward = math.rad(arms.Inward) * (if side == "Right" then 1 else -1)
		local shoulder = jointOf(character, `{side}UpperArm`, `{side}Shoulder`)
		if shoulder then
			-- Turned in, then lifted forward, so the raised arms meet in front of them.
			local arm = CFrame.Angles(0, inward, 0) * CFrame.Angles(math.rad(arms.Shoulder), 0, 0)
			shoulder.Transform = shoulder.Transform:Lerp(arm, weight)
			local elbow = jointOf(character, `{side}LowerArm`, `{side}Elbow`)
			if elbow then
				elbow.Transform = elbow.Transform:Lerp(CFrame.Angles(math.rad(arms.Elbow), 0, 0), weight)
			end
		else
			-- R6: one stiff arm from a joint in the Torso turned on its side, so it lifts forward round its Z
			-- (the left one's turned the other way).
			local r6 = jointOf(character, "Torso", `{side} Shoulder`)
			if r6 then
				local lift = math.rad(arms.Shoulder) * (if side == "Right" then 1 else -1)
				r6.Transform = r6.Transform:Lerp(CFrame.Angles(0, 0, lift), weight)
			end
		end
	end
end

-- Every frame, after the animations: carriers' arms ease up, and ease back down once they've put the eggs away.
function CarryController:update(deltaTime: number)
	local step = deltaTime / math.max(self.Config.Arms.BlendTime, 0.01)
	local seen = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if not character then
			continue
		end
		seen[character] = true
		local carrying = (other:GetAttribute("CarriedEggs") or 0) > 0
		local weight = math.clamp((self.Weights[character] or 0) + (if carrying then step else -step), 0, 1)
		self.Weights[character] = if weight > 0 then weight else nil
		if weight > 0 then
			local eased = weight * weight * (3 - 2 * weight)
			self:pose(character, eased)
		end
	end
	for character in self.Weights do
		if not seen[character] then
			self.Weights[character] = nil
		end
	end
end

-- LifeCycle
function CarryController:KnitInit()
	self.CarryService = knit.GetService("CarryService")
	self.NotificationController = knit.GetController("NotificationController")
end

-- The Drop Egg button (an Action button: DropEgg): drops the egg picked up last.
function CarryController:DropEgg()
	self.CarryService:DropOne():catch(warn)
end

-- The Drop Egg button (StarterGui.Hud.DropEgg) shows only while they're carrying eggs.
function CarryController:watchDropButton()
	local player = Players.LocalPlayer
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local button = hud:WaitForChild("DropEgg", 30)
		if not button then
			warn("[CarryController] StarterGui.Hud.DropEgg is missing")
			return
		end
		local settings = carryConfig.DropButton
		local minSize = button:FindFirstChild("MinSize") or Instance.new("UISizeConstraint")
		minSize.Name = "MinSize"
		minSize.MinSize = settings.MinSize
		minSize.Parent = button
		local gui = button:FindFirstAncestorOfClass("ScreenGui")
		local watering = knit.GetController("WateringController")
		-- Centred, just over the hotbar (or the open inventory), so they never cover it.
		local placing
		local function place()
			local screen = gui.AbsoluteSize
			local bottom = screen.Y - settings.Margin
			local top = watering:toolbarTop()
			if top then
				bottom = top - gui.AbsolutePosition.Y - settings.Gap
			end
			button.AnchorPoint = Vector2.new(0.5, 1)
			button.Position = UDim2.fromOffset(math.floor(screen.X / 2), math.floor(bottom))
		end
		local function refresh()
			local carried = player:GetAttribute("CarriedEggs")
			button.Visible = typeof(carried) == "number" and carried > 0
			if button.Visible and not placing then
				placing = RunService.RenderStepped:Connect(place)
				place()
			elseif not button.Visible and placing then
				placing:Disconnect()
				placing = nil
			end
		end
		player:GetAttributeChangedSignal("CarriedEggs"):Connect(refresh)
		refresh()
	end)
end

function CarryController:KnitStart()
	self:watchDropButton()
	self.CarryService.Notify:Connect(function(notificationData)
		if TypeCheck.table(notificationData) then
			self.NotificationController:Push(notificationData)
		end
	end)
	RunService.PreSimulation:Connect(function(deltaTime: number)
		self:update(deltaTime)
	end)
	self:keepHandsFree()
	self:applyFastPick()
end

-- The Fast Pick pass: boss eggs' Pick Up prompts (tagged carryConfig.PickupPromptTag) take its PickupTime to hold on
-- this screen instead of carryConfig.PickupTime. (Prompts are held on the holder's screen, so this is all it needs.)
function CarryController:applyFastPick()
	local player = Players.LocalPlayer
	local pass = shopConfig.Offers.FastPick
	local function holdFor(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.HoldDuration = if player:GetAttribute("FastPick") == true and pass then pass.PickupTime else carryConfig.PickupTime
		end
	end
	local function refreshAll()
		for _, prompt in CollectionService:GetTagged(carryConfig.PickupPromptTag) do
			holdFor(prompt)
		end
	end
	CollectionService:GetInstanceAddedSignal(carryConfig.PickupPromptTag):Connect(holdFor)
	player:GetAttributeChangedSignal("FastPick"):Connect(refreshAll)
	refreshAll()
end

-- While you carry eggs (your CarriedEggs attribute), every tool is put away and pressing a hotbar slot does
-- nothing, until the eggs are home or dropped. (The server enforces it too; this makes it instant on your screen.)
function CarryController:keepHandsFree()
	if not carryConfig.HandsFull then
		return
	end
	local player = Players.LocalPlayer
	local function carrying(): boolean
		return (player:GetAttribute("CarriedEggs") or 0) > 0
	end
	local function putAway()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and carrying() then
			humanoid:UnequipTools()
		end
	end
	local function watch(character: Model)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Tool") and carrying() then
				task.defer(putAway)
			end
		end)
	end
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(watch)
	player:GetAttributeChangedSignal("CarriedEggs"):Connect(putAway)
end

return CarryController
