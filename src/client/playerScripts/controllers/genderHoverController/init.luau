-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.Gameplay.genderConfig)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)

-- Essentials
local player = Players.LocalPlayer

-- Helper Functions
-- How far along the ray (direction: a unit vector) it enters that box. Nil: it misses, or starts inside.
local function enterBox(origin: Vector3, direction: Vector3, boxCFrame: CFrame, boxSize: Vector3): number?
	local from, along = boxCFrame:PointToObjectSpace(origin), boxCFrame:VectorToObjectSpace(direction)
	local enter, leave = -math.huge, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local start, step, half = (from :: any)[axis], (along :: any)[axis], (boxSize :: any)[axis] / 2
		if math.abs(step) < 1e-6 then
			if math.abs(start) > half then
				return nil
			end
		else
			local near, far = (-half - start) / step, (half - start) / step
			if near > far then
				near, far = far, near
			end
			enter, leave = math.max(enter, near), math.min(leave, far)
		end
	end
	return if enter >= 0 and enter <= leave then enter else nil
end

-->
-- Pointing at an animal on any plot (tapping it on touch screens) outlines it blue or pink by its gender
-- (genderConfig), with its symbol and weight over it. Animals have CanQuery off, so the pointer's tested against
-- each one's box instead of raycast.
local GenderHoverController = knit.CreateController({
	Name = "GenderHoverController",
	Shown = nil, -- the animal it's on now
	Tapped = nil, -- the last one tapped, until TappedUntil
	TappedUntil = 0,
	OverUi = false, -- the mouse is on a button or the like
})

-- Private Methods
-- The nearest animal under that ray with nothing solid-looking in front of it.
function GenderHoverController:pick(ray: Ray): Model?
	local origin, direction = ray.Origin, ray.Direction.Unit
	local best, bestDistance = nil, config.Hover.MaxDistance
	for _, animal in CollectionService:GetTagged("PlotAnimal") do
		if not animal:IsA("Model") or not animal:IsDescendantOf(workspace) then
			continue
		end
		if not config.IsValid(animal:GetAttribute("Gender")) then
			continue
		end
		local boxCFrame, boxSize = animal:GetBoundingBox()
		local distance = enterBox(origin, direction, boxCFrame, boxSize)
		if distance and distance < bestDistance then
			best, bestDistance = animal, distance
		end
	end
	if not best then
		return nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(origin, direction * bestDistance, params)
	if hit and hit.Distance < bestDistance - 0.5 and hit.Instance.Transparency < 0.9 then
		return nil -- behind something
	end
	return best
end

-- The animal on any plot nearest your character, within gamepadConfig.GenderDistance (its box, not its middle).
function GenderHoverController:nearest(): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local best, bestDistance = nil, gamepadConfig.GenderDistance
	for _, animal in CollectionService:GetTagged("PlotAnimal") do
		if not animal:IsA("Model") or not animal:IsDescendantOf(workspace) or not config.IsValid(animal:GetAttribute("Gender")) then
			continue
		end
		local boxCFrame, boxSize = animal:GetBoundingBox()
		local inside = boxCFrame:PointToObjectSpace(root.Position)
		local outside = Vector3.new(
			math.max(math.abs(inside.X) - boxSize.X / 2, 0),
			0,
			math.max(math.abs(inside.Z) - boxSize.Z / 2, 0)
		)
		local distance = outside.Magnitude
		if distance < bestDistance then
			best, bestDistance = animal, distance
		end
	end
	return best
end

function GenderHoverController:target(): Model?
	if self.PanelController.ActivePanel then
		return nil
	end
	local tapped = self.Tapped
	if tapped and os.clock() < self.TappedUntil and tapped:IsDescendantOf(workspace) then
		return tapped
	end
	self.Tapped = nil
	-- With a controller connected: the animal you're standing next to (a controller has no pointer to hover with).
	if UserInputService.GamepadEnabled then
		return self:nearest()
	end
	local camera = workspace.CurrentCamera
	if not camera or self.OverUi or not UserInputService.MouseEnabled then
		return nil
	end
	local mouse = UserInputService:GetMouseLocation()
	return self:pick(camera:ViewportPointToRay(mouse.X, mouse.Y))
end

function GenderHoverController:show(animal: Model?)
	local highlight, label = self.Highlight, self.Label
	local root = animal and (animal.PrimaryPart or animal:FindFirstChildWhichIsA("BasePart", true))
	local data = animal and config.Genders[animal:GetAttribute("Gender") or ""]
	if not animal or not root or not data then
		animal = nil
	end

	if animal ~= self.Shown then
		self.Shown = animal
		highlight.Adornee = animal
		highlight.Enabled = animal ~= nil
		label.Enabled = animal ~= nil
		label.Adornee = if animal then root else nil
		if animal then
			highlight.OutlineColor = data.Color
			label.Icon.Image = data.Image
		end
	end

	if animal then
		-- It can grow under the pointer (feeding).
		local look = config.Label
		local height = math.clamp(animal:GetExtentsSize().Y * look.HeightShare, look.MinStuds, look.MaxStuds)
		label.Size = UDim2.new(height * look.Aspect, look.MinPixels * look.Aspect, height, look.MinPixels)
		label.Weight.Text = animalsConfig.WeightText(animal:GetAttribute("AnimalId") or "", animal:GetAttribute("Weight"))
	end

	-- Only one highlight shows on a model: the white one from walking up to it steps aside.
	local selection = self.AnimalSelectController.Highlight
	if selection then
		selection.Enabled = animal == nil or self.AnimalSelectController.Selected ~= animal
	end
end

function GenderHoverController:setup(template: BillboardGui)
	local highlight = Instance.new("Highlight")
	highlight.Name = "GenderHighlight"
	highlight.FillTransparency = config.Highlight.FillTransparency
	highlight.OutlineTransparency = config.Highlight.OutlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = workspace

	local label = template:Clone()
	label.ResetOnSpawn = false
	label.Enabled = false
	label.Parent = player:WaitForChild("PlayerGui")

	self.Highlight, self.Label = highlight, label
end

-- LifeCycle
function GenderHoverController:KnitInit()
	self.PanelController = knit.GetController("PanelController")
	self.AnimalSelectController = knit.GetController("AnimalSelectController")
end

function GenderHoverController:KnitStart()
	task.spawn(function()
		local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vfx"):WaitForChild(config.Label.Template, 30)
		if not template then
			warn(`[GenderHoverController] ReplicatedStorage.Assets.Vfx.{config.Label.Template} is missing`)
			return
		end
		self:setup(template)

		UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				self.OverUi = processed
			end
		end)
		UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processed: boolean)
			if processed then
				return
			end
			-- A TouchTapInWorld position counts the top bar (viewport space), like GetMouseLocation.
			local tapped = self:pick(workspace.CurrentCamera:ViewportPointToRay(position.X, position.Y))
			-- Tapping it again, or anywhere else, puts it away.
			self.Tapped = if tapped == self.Tapped then nil else tapped
			local keep = config.Hover.TouchTime
			self.TappedUntil = if keep > 0 then os.clock() + keep else math.huge
		end)

		local elapsed = 0
		RunService.Heartbeat:Connect(function(deltaTime: number)
			elapsed += deltaTime
			if elapsed < config.Hover.CheckInterval then
				return
			end
			elapsed = 0
			self:show(self:target())
		end)
	end)
end

return GenderHoverController
