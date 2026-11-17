-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)

-- Essentials
local player = Players.LocalPlayer
local maxRayDistance = 400

-->
-- Holding an egg shows a see-through copy of it where you point on your plot's floor (kept inside the
-- fences); clicking plants it there for EggService to grow.
local EggPlacementController = knit.CreateController({
	Name = "EggPlacementController",
	Tool = nil, -- the egg tool in hand
	Ghost = nil,
	Spot = nil, -- where the egg would go, if it can
	LastSpot = nil, -- where the preview was last, kept while pointing at nothing (the sky)
})

-- Private Methods
-- An invisible egg part that EggVisualController draws as its egg model, see-through (Ghost), hidden
-- until it has a spot (Fade 1).
function EggPlacementController:makeGhost(eggId: string): BasePart
	local ghost = Instance.new("Part")
	ghost.Name = "EggPlacementPreview"
	ghost.Size = eggsConfig.Size
	ghost.Transparency = 1
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	ghost:SetAttribute("EggId", eggId)
	ghost:SetAttribute("Ghost", true)
	ghost:SetAttribute("Fade", 1)
	ghost:AddTag("EggVisual")
	ghost.Parent = workspace
	return ghost
end

-- How big the egg in your hand is once it's down (as placed; it needs room for as big as it grows).
function EggPlacementController:nextSize(): Vector3
	local tool = self.Tool
	return eggsConfig.ShownSize(tool and tool:GetAttribute("EggId"), tool and tool:GetAttribute("Weight") :: number?)
end

-- Where the pointer meets the world, on your plot's floor height.
function EggPlacementController:pointerSpot(area): Vector3?
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, self.Ghost }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * maxRayDistance, params)
	if not hit then
		return nil
	end
	return Vector3.new(hit.Position.X, area.Center.Y + eggsConfig.Size.Y / 2, hit.Position.Z)
end

-- Same rules EggService checks: all of it inside the fences and clear of your other eggs, each as big as it
-- grows (grown: its size once grown), and room for another.
function EggPlacementController:canPlace(plot: Model, area, spot: Vector3, grown: Vector3): boolean
	if not PlotArea.Contains(area, spot, eggsConfig.EdgeMargin + grown.X / 2) then
		return false
	end
	local folder = plot:FindFirstChild("PlacedEggs")
	local placed = if folder then folder:GetChildren() else {}
	if #placed >= eggsConfig.MaxPlaced then
		return false
	end
	for _, egg in placed do
		if not egg:IsA("BasePart") then
			continue
		end
		local otherGrown = eggsConfig.ShownSize(egg:GetAttribute("EggId"), egg:GetAttribute("Weight") :: number?)
			* eggsConfig.Grow.Multiplier
		local apart = ((egg.Position - spot) * Vector3.new(1, 0, 1)).Magnitude
		if apart < (otherGrown.X + grown.X) / 2 + eggsConfig.Spacing then
			return false
		end
	end
	return true
end

-- Follows the pointer but stays inside your plot's fences (it stops at the edge when you point past it).
function EggPlacementController:update()
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	local ghost = self.Ghost
	if not area then
		ghost:SetAttribute("Fade", 1)
		self.Spot = nil
		return
	end

	local pointed = self:pointerSpot(area) or self.LastSpot
	if not pointed then
		ghost:SetAttribute("Fade", 1)
		self.Spot = nil
		return
	end
	local size = self:nextSize()
	local grown = size * eggsConfig.Grow.Multiplier
	local spot = PlotArea.Clamp(area, pointed, eggsConfig.EdgeMargin + grown.X / 2)
	self.LastSpot = spot
	ghost:SetAttribute("Fade", 0) -- drawn see-through (eggsConfig.PreviewTransparency)
	ghost.Size = size
	-- Sitting on the floor, facing the plot's gate (as it will once it's placed).
	ghost.CFrame = CFrame.new(spot + Vector3.new(0, (size.Y - eggsConfig.Size.Y) / 2, 0)) * PlotArea.GateFacing(plot)
	self.Spot = if self:canPlace(plot, area, spot, grown) then spot else nil
end

function EggPlacementController:place()
	local tool = self.Tool
	if not tool then
		return
	end
	if not self.Spot then
		self.NotificationController:Push(notificationConfig.Make(`{notificationConfig.Bad("Can't")} Place Egg There!`, "Decline"))
		return
	end
	-- This egg (its size says which of that kind it is).
	self.EggService:PlaceEgg(tool:GetAttribute("EggId"), self.Spot, tool:GetAttribute("Weight")):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		elseif TypeCheck.table(response) and response.Status then
			self.PlaceSound:Play()
		end
	end):catch(warn)
end

function EggPlacementController:startPlacing(tool: Tool)
	self:stopPlacing()
	self.Tool = tool
	self.Ghost = self:makeGhost(tool:GetAttribute("EggId"))
	self.ActivatedConnection = tool.Activated:Connect(function()
		self:place()
	end)
	self.UpdateConnection = RunService.RenderStepped:Connect(function()
		self:update()
	end)
end

function EggPlacementController:stopPlacing()
	for _, key in { "ActivatedConnection", "UpdateConnection" } do
		if self[key] then
			self[key]:Disconnect()
			self[key] = nil
		end
	end
	if self.Ghost then
		self.Ghost:Destroy()
		self.Ghost = nil
	end
	self.Tool = nil
	self.Spot = nil
	self.LastSpot = nil
end

function EggPlacementController:watchCharacter(character: Model)
	local function check(tool: Instance)
		if tool:IsA("Tool") and tool:GetAttribute("EggId") then
			self:startPlacing(tool)
		end
	end
	for _, tool in character:GetChildren() do
		check(tool)
	end
	character.ChildAdded:Connect(check)
	character.ChildRemoved:Connect(function(tool)
		if tool == self.Tool then
			self:stopPlacing()
		end
	end)
end

-- LifeCycle
function EggPlacementController:KnitInit()
	self.EggService = knit.GetService("EggService")
	self.PlotController = knit.GetController("PlotController")
	self.DataController = knit.GetController("DataController")
	self.NotificationController = knit.GetController("NotificationController")

	-- Made once (and preloaded) so it plays straight away; replayed for each egg.
	local sound = Instance.new("Sound")
	sound.Name = "EggPlaced"
	sound.SoundId = eggsConfig.PlaceSound.Id
	sound.Volume = eggsConfig.PlaceSound.Volume
	sound.Parent = SoundService
	self.PlaceSound = sound
end

function EggPlacementController:KnitStart()
	player.CharacterAdded:Connect(function(character)
		self:stopPlacing()
		self:watchCharacter(character)
	end)
	if player.Character then
		self:watchCharacter(player.Character)
	end
end

return EggPlacementController
