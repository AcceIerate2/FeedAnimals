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

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)

-- Essentials
local player = Players.LocalPlayer
local maxRayDistance = 400

-- Helper Functions
-- On a touch screen there's no pointer to follow: the egg goes where they tap.
local function usingTouch(): boolean
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

-->
-- Holding an egg shows a see-through copy of it where you point on your plot's floor; clicking plants it there for
-- EggService to grow. Pointing off your plot shows nothing and plants nothing. Pointing somewhere on it with no room
-- (too close to another egg or the fence) uses the nearest free spot instead (eggsConfig.SnapRadius), so a busy plot
-- still takes eggs wherever there's room. On a touch screen the egg goes where you tap (or the nearest free spot).
local EggPlacementController = knit.CreateController({
	Name = "EggPlacementController",
	Tool = nil, -- the egg tool in hand
	Ghost = nil,
	Spot = nil, -- where the egg would go, if it can
	OnPlot = false, -- whether the pointer's on their plot's floor at all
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
		ray = camera:ScreenPointToRay(tap.X, tap.Y) -- taps are in screen space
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

-- Same rules EggService checks: all of it inside the fences and clear of your other eggs, each as big as it
-- grows (grown: its size once grown), and room for another.
-- slack: extra studs kept clear (a snapped spot keeps a hair more, so the server never finds it a touch too close).
function EggPlacementController:canPlace(plot: Model, area, spot: Vector3, grown: Vector3, slack: number?): boolean
	local extra = slack or 0
	if not PlotArea.Contains(area, spot, eggsConfig.EdgeMargin + grown.X / 2 + extra) then
		return false
	end
	local folder = plot:FindFirstChild("PlacedEggs")
	local placed = if folder then folder:GetChildren() else {}
	if #placed >= eggsConfig.MaxPlacedFor(player) then
		return false
	end
	for _, egg in placed do
		if not egg:IsA("BasePart") then
			continue
		end
		local otherGrown = eggsConfig.ShownSize(egg:GetAttribute("EggId"), egg:GetAttribute("Weight") :: number?)
			* eggsConfig.Grow.Multiplier
		local apart = ((egg.Position - spot) * Vector3.new(1, 0, 1)).Magnitude
		if apart < (otherGrown.X + grown.X) / 2 + eggsConfig.Spacing + extra then
			return false
		end
	end
	return true
end

-- The free spot nearest to pointed (rings outwards, SnapStep apart, up to SnapRadius), or nil if there's none.
function EggPlacementController:nearestFree(plot: Model, area, pointed: Vector3, grown: Vector3): Vector3?
	local step = eggsConfig.SnapStep
	for radius = step, eggsConfig.SnapRadius, step do
		local tries = math.max(8, math.floor(2 * math.pi * radius / step))
		for k = 0, tries - 1 do
			local angle = k / tries * 2 * math.pi
			local spot = pointed + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			if self:canPlace(plot, area, spot, grown, 0.1) then
				return spot
			end
		end
	end
	return nil
end

-- Where the egg would go for that pointed spot (the nearest free one if it's taken), and whether it can: nil when
-- they're pointing off their plot.
function EggPlacementController:check(plot: Model, area, pointed: Vector3?): (Vector3?, boolean)
	if not pointed or not PlotArea.Contains(area, pointed) then
		return nil, false
	end
	local grown = self:nextSize() * eggsConfig.Grow.Multiplier
	if self:canPlace(plot, area, pointed, grown) then
		return pointed, true
	end
	-- The search is cached while the pointer barely moves (this runs every frame while aiming).
	local folder = plot:FindFirstChild("PlacedEggs")
	local count = if folder then #folder:GetChildren() else 0
	local cache = self.SnapCache
	local free
	if cache and cache.Count == count and cache.Grown == grown and (cache.Pointed - pointed).Magnitude < 0.4 then
		free = cache.Free
	else
		free = self:nearestFree(plot, area, pointed, grown)
		self.SnapCache = { Pointed = pointed, Count = count, Grown = grown, Free = free }
	end
	if free then
		return free, true
	end
	return pointed, false
end

-- Follows the pointer over your plot, hidden off it (and on touch screens, where there's no pointer).
function EggPlacementController:update()
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	local ghost = self.Ghost
	local spot, ok
	if area and not usingTouch() then
		spot, ok = self:check(plot, area, self:pointerSpot(area))
	end
	self.OnPlot = spot ~= nil
	self.Spot = if ok then spot else nil
	if not spot then
		ghost:SetAttribute("Fade", 1)
		return
	end
	local size = self:nextSize()
	ghost:SetAttribute("Fade", 0) -- drawn see-through (eggsConfig.PreviewTransparency)
	ghost.Size = size
	-- Sitting on the floor, facing the plot's gate (as it will once it's placed).
	ghost.CFrame = CFrame.new(spot + Vector3.new(0, (size.Y - eggsConfig.Size.Y) / 2, 0)) * PlotArea.GateFacing(plot)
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
		local spot, ok = self:check(plot, area, self:pointerSpot(area, position))
		self:place(if ok then spot else nil, spot ~= nil)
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
	if self.Ghost then
		self.Ghost:Destroy()
		self.Ghost = nil
	end
	self.Tool = nil
	self.Spot = nil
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
