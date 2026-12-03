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
local GamepadAim = require(ReplicatedStorage.src.utility.gamepadAim)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local touchDrag = require(ReplicatedStorage.src.utility.touchDrag)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)

-- Essentials
local player = Players.LocalPlayer
local maxRayDistance = 400

-- Helper Functions
-- On a touch screen there's no pointer to follow: the preview follows a dragging finger, and a tap places it.
local function usingTouch(): boolean
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

-->
-- Holding an egg shows a see-through copy of it where you point on your plot's floor; clicking plants it there for
-- EggService to grow. Pointing off your plot shows nothing and plants nothing. It goes right where you point (no
-- snapping): where there's no room (too close to another egg or the fence) the preview is tinted red and clicking says
-- so. On a touch screen dragging a finger moves it, and a tap places it where it's tapped (hotbarConfig.TouchDrag).
local EggPlacementController = knit.CreateController({
	Name = "EggPlacementController",
	Tool = nil, -- the egg tool in hand
	Ghost = nil,
	Spot = nil, -- where the egg would go, if it can
	OnPlot = false, -- whether the pointer's on their plot's floor at all
	TouchPointed = nil, -- on a touch screen: where they last dragged it (the preview stands there)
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

-- Where the pointer (or a tap, at that screen point) meets the world, on your plot's floor height.
function EggPlacementController:pointerSpot(area, tap: Vector2?): Vector3?
	-- A controller has no pointer: just in front of them.
	if not tap and GamepadAim.Using() then
		local ahead = GamepadAim.Spot(gamepadConfig.PlaceDistance)
		return ahead and Vector3.new(ahead.X, area.Center.Y + eggsConfig.Size.Y / 2, ahead.Z)
	end
	local camera = workspace.CurrentCamera
	local ray
	if tap then
		ray = camera:ViewportPointToRay(tap.X, tap.Y) -- a TouchTapInWorld position counts the top bar (viewport space), like GetMouseLocation
	else
		local mouse = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	end
	-- Straight onto the plot's floor, through anything standing on it (animals, eggs, players), so a busy plot
	-- still points where you mean.
	if ray.Direction.Y >= -1e-3 then
		return nil
	end
	local along = (area.Center.Y - ray.Origin.Y) / ray.Direction.Y
	if along < 0 or along > maxRayDistance then
		return nil
	end
	local floor = ray.Origin + ray.Direction * along
	return Vector3.new(floor.X, area.Center.Y + eggsConfig.Size.Y / 2, floor.Z)
end

-- Same rules EggService checks: clear of your other eggs (by their widths, eggsConfig.Footprint: their thinnest
-- side as you see them; animals don't count), and room for another. width: this egg's.
function EggPlacementController:canPlace(plot: Model, spot: Vector3, width: number): boolean
	local folder = plot:FindFirstChild("PlacedEggs")
	local placed = if folder then folder:GetChildren() else {}
	if #placed >= eggsConfig.MaxPlacedFor(player) then
		return false
	end
	for _, egg in placed do
		if not egg:IsA("BasePart") then
			continue
		end
		local otherId = egg:GetAttribute("EggId")
		local other = if typeof(otherId) == "string"
			then eggsConfig.Footprint(otherId, egg:GetAttribute("Weight") :: number?)
			else egg.Size.X
		local apart = ((egg.Position - spot) * Vector3.new(1, 0, 1)).Magnitude
		if apart < (other + width) / 2 + eggsConfig.Spacing then
			return false
		end
	end
	return true
end

-- Where the egg would go (right where they point, no snapping; near the fence it stops at the edge, so its body (its
-- width) never reaches past it) and whether it can. nil when they're pointing off their plot.
function EggPlacementController:check(plot: Model, area, pointed: Vector3?): (Vector3?, boolean)
	if not pointed or not PlotArea.Contains(area, pointed) then
		return nil, false
	end
	local tool = self.Tool
	local width = eggsConfig.Footprint(tool and tool:GetAttribute("EggId"), tool and tool:GetAttribute("Weight") :: number?)
	local spot = PlotArea.Clamp(area, pointed, eggsConfig.EdgeMargin + width / 2)
	return spot, self:canPlace(plot, spot, width)
end

-- Follows the pointer over your plot, hidden off it; on a touch screen it stands where they last tapped.
function EggPlacementController:update()
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	local ghost = self.Ghost
	local spot, ok
	if area then
		local pointed = if usingTouch() then self.TouchPointed else self:pointerSpot(area)
		spot, ok = self:check(plot, area, pointed)
	end
	self.OnPlot = spot ~= nil
	self.Spot = if ok then spot else nil
	if not spot then
		ghost:SetAttribute("Fade", 1)
		return
	end
	local size = self:nextSize()
	ghost:SetAttribute("Fade", 0) -- drawn see-through (eggsConfig.PreviewTransparency)
	ghost:SetAttribute("Blocked", not ok) -- tinted red where it can't go (EggVisualController)
	ghost.Size = size
	-- Sitting on the floor, facing the plot's gate (as it will once it's placed).
	ghost.CFrame = CFrame.new(spot + Vector3.new(0, (size.Y - eggsConfig.Size.Y) / 2, 0)) * PlotArea.GateFacing(plot)
	self.EggVisualController:PoseNow(ghost) -- its model moves this same frame (no trailing a frame behind: no jitter)
end

-- spot: where it goes (nil: it can't). onPlot: whether they were pointing at their plot at all.
function EggPlacementController:place(spot: Vector3?, onPlot: boolean)
	local tool = self.Tool
	if not tool then
		return
	end
	if not spot then
		local message = if onPlot
			then `{notificationConfig.Bad("No Room")} For This Egg!`
			else `Place It On {notificationConfig.Highlight("Your Plot")}!`
		self.NotificationController:Push(notificationConfig.Make(message, "Decline"))
		return
	end
	-- This egg (its size says which of that kind it is).
	self.EggService:PlaceEgg(tool:GetAttribute("EggId"), spot, tool:GetAttribute("Weight")):andThen(function(response)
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
		if not usingTouch() then -- (a tap is handled where it landed, below)
			self:place(self.Spot, self.OnPlot)
		end
	end)
	self.TapConnection = UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processed: boolean)
		local plot = self.PlotController:GetPlot()
		local area = plot and PlotArea.Get(plot)
		if processed or not area then
			return
		end
		-- A tap places it right where it lands (off their plot, or no room there: says so).
		local spot, ok = self:check(plot, area, self:pointerSpot(area, position))
		self.TouchPointed = nil
		self:place(if ok then spot else nil, spot ~= nil)
	end)
	-- Dragging a finger across the world moves the preview under it (it stays where it's left).
	self.StopDrag = touchDrag(function(position: Vector2)
		local plot = self.PlotController:GetPlot()
		local area = plot and PlotArea.Get(plot)
		if area then
			self.TouchPointed = self:pointerSpot(area, position)
		end
	end)
	self.UpdateConnection = RunService.RenderStepped:Connect(function()
		self:update()
	end)
end

function EggPlacementController:stopPlacing()
	for _, key in { "ActivatedConnection", "TapConnection", "UpdateConnection" } do
		if self[key] then
			self[key]:Disconnect()
			self[key] = nil
		end
	end
	if self.StopDrag then
		self.StopDrag()
		self.StopDrag = nil
	end
	if self.Ghost then
		self.Ghost:Destroy()
		self.Ghost = nil
	end
	self.Tool = nil
	self.Spot = nil
	self.TouchPointed = nil
	self.OnPlot = false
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
	self.EggVisualController = knit.GetController("EggVisualController")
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
