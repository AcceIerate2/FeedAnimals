-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)
local topbarplus = require(ReplicatedStorage.src.Packages.topbarplus)

-- Utility
local ViewportFraming = require(ReplicatedStorage.src.utility.viewportFraming)
local SlotText = require(ReplicatedStorage.src.utility.inventorySlotText)
local Tooltip = require(ReplicatedStorage.src.utility.inventoryTooltip)
local MutationBadge = require(ReplicatedStorage.src.utility.mutationBadge)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local config = require(ReplicatedStorage.src.GameConfiguration.General.hotbarConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local animalIcons = require(ReplicatedStorage.src.GameConfiguration.General.animalIconsConfig)
local eggIcons = require(ReplicatedStorage.src.GameConfiguration.General.eggIconsConfig)

-- Essentials
local player = Players.LocalPlayer

-- Helper Functions
-- The tool's parts as a model to show (no sounds or scripts).
local function copyOf(tool: Tool): Model
	local model = Instance.new("Model")
	for _, child in tool:Clone():GetChildren() do
		child.Parent = model
	end
	for _, item in model:GetDescendants() do
		if item:IsA("Sound") or item:IsA("LuaSourceContainer") or item:IsA("Animation") or item:IsA("LayerCollector") then
			item:Destroy()
		end
	end
	return model
end

-->
-- Dresses the hotbar's slots (Satchel marks each with a "SlotTool" ObjectValue): weapons show in 3D instead of a
-- picture; animals and eggs are text: their name in the middle in their rarity colour, and an animal's $/s under it.
-- Animal tooltips (name and rarity) come from the tool's ToolTip, which AnimalService sets.
local HotbarController = knit.CreateController({
	Name = "HotbarController",
	Dressed = {}, -- [slot frame]: { Extras, Connections, Icon / Name looks to put back }
})

-- Private Methods
function HotbarController:undress(slot: GuiObject)
	local dressed = self.Dressed[slot]
	if not dressed then
		return
	end
	self.Dressed[slot] = nil
	for _, connection in dressed.Connections do
		connection:Disconnect()
	end
	dressed.Extras:Destroy()
	local icon, name = slot:FindFirstChild("Icon"), slot:FindFirstChild("ToolName")
	if icon then
		icon.ImageTransparency = 0
	end
	if name then
		name.TextTransparency = 0
		name.TextStrokeTransparency = dressed.NameStroke
	end
end

function HotbarController:dress(slot: GuiObject, tool: Instance?)
	self:undress(slot)
	if not tool or not tool:IsA("Tool") then
		return
	end
	local animalId, eggId = tool:GetAttribute("AnimalId"), tool:GetAttribute("EggId")
	if not animalId and not eggId and not tool:GetAttribute("WeaponId") then
		return -- not one of the game's tools: Satchel shows it as usual
	end

	-- Satchel's own picture and name step aside (it only ever toggles their Visible).
	local icon, name = slot:FindFirstChild("Icon"), slot:FindFirstChild("ToolName")
	local dressed = {
		Extras = Instance.new("Frame"),
		Connections = {},
		NameStroke = if name then name.TextStrokeTransparency else 0.5,
	}
	self.Dressed[slot] = dressed
	if icon then
		icon.ImageTransparency = 1
	end
	if name then
		name.TextTransparency = 1
		name.TextStrokeTransparency = 1
	end

	local extras = dressed.Extras
	extras.Name = "HotbarExtras"
	extras.BackgroundTransparency = 1
	extras.Size = UDim2.fromScale(1, 1)
	extras.Parent = slot

	-- Weapons: the tool itself in 3D.
	if not animalId and not eggId then
		local viewport = Instance.new("ViewportFrame")
		viewport.Name = "Preview"
		viewport.BackgroundTransparency = 1
		viewport.Size = UDim2.fromScale(1, 1)
		viewport.LightDirection = Vector3.new(-1, -2, -1)
		viewport.Ambient = Color3.fromRGB(200, 200, 200)
		viewport.Parent = extras
		local model = copyOf(tool)
		model.Parent = viewport
		ViewportFraming.Frame(viewport, model, config.ToolPreview)
		return
	end

	-- Animals and eggs: text only. The name in the middle, in its rarity colour, and under it an animal's "$5/s"
	-- and its kg (an egg just its kg).
	local egg = eggId and eggsConfig.Eggs[eggId]
	local kind = animalId or (egg and egg.Animal)
	local animal = kind and animalsConfig.Animals[kind]
	local rarity = (animal and animal.Rarity) or (egg and egg.Rarity) -- a mystery egg has no animal, just its own
	local rarityColor = rarity and rarityColors[rarity] or rarityColors.Common
	local pictured = animalId or (eggId and eggsConfig.LooksLike(eggId))
	local image = pictured and (eggId and eggIcons[pictured] or animalIcons[pictured])
	if image then
		local preview = Instance.new("ImageLabel")
		preview.Name = "AnimalIcon"
		preview.BackgroundTransparency = 1
		preview.Position = UDim2.fromScale(.04, 0)
		preview.Size = UDim2.fromScale(.92, .70)
		preview.Image = image
		preview.ScaleType = Enum.ScaleType.Fit
		preview.Parent = extras
		local label = self:makeLabel(extras, "AnimalName", {Top=.65,Bottom=.83}, 10)
		label.TextColor3 = rarityColor
		label.TextStrokeTransparency = 0
		label.RichText = true
		label.TextScaled = true
		local stats = self:makeLabel(extras, "Stats", {Top=.83,Bottom=1}, 9)
		stats.RichText = true
		stats.TextScaled = true
		stats.TextColor3 = Color3.new(1,1,1)
		stats.TextStrokeTransparency = 0
		local function update()
			label.Text, stats.Text = SlotText.ForTool(tool)
			MutationBadge.Set(extras, SlotText.Mutation(tool))
		end
		update()
		table.insert(dressed.Connections, tool:GetPropertyChangedSignal("Name"):Connect(update))
		table.insert(dressed.Connections, tool:GetAttributeChangedSignal("Weight"):Connect(update))
		table.insert(dressed.Connections, tool:GetAttributeChangedSignal("Fullness"):Connect(update))
		table.insert(dressed.Connections, tool:GetAttributeChangedSignal("Mutation"):Connect(update))
		return
	end
	local style = config.Label
	-- Eggs have no income line, so their name takes its room too.
	local nameArea = if animalId then style.NameArea else { Top = style.NameArea.Top, Bottom = style.IncomeArea.Bottom }
	local nameLabel = self:makeLabel(extras, "AnimalName", nameArea, style.NameSize)
	nameLabel.TextColor3 = rarityColor
	nameLabel.RichText = true
	-- An animal's name has how fed it is after it ("Bunny 42%").
	local function showName()
		local name = animalsConfig.PaintMutation(tool.Name) -- (its mutation's word in its colour)
		nameLabel.Text = if animalId then `{name} {feedingConfig.FedText(tool:GetAttribute("Fullness") :: number?)}` else name
	end
	showName()
	table.insert(dressed.Connections, tool:GetPropertyChangedSignal("Name"):Connect(showName))
	table.insert(dressed.Connections, tool:GetAttributeChangedSignal("Fullness"):Connect(showName))
	if animalId and animal then
		local weight = tool:GetAttribute("Weight") :: number?
		local income = self:makeLabel(extras, "Income", style.IncomeArea, style.IncomeSize)
		income.TextColor3 = style.IncomeColor
		income.Text = animalsConfig.IncomeText(animalsConfig.Income(animalId, weight, tool:GetAttribute("Mutation") :: string?, tool:GetAttribute("BaseWeight") :: number?))
		local weightLabel = self:makeLabel(extras, "Weight", style.WeightArea, style.WeightSize)
		weightLabel.TextColor3 = style.WeightColor
		weightLabel.Text = animalsConfig.WeightText(animalId, weight)
	elseif egg and animal then
		local weightLabel = self:makeLabel(extras, "Weight", style.WeightArea, style.WeightSize)
		weightLabel.TextColor3 = style.WeightColor
		weightLabel.Text = animalsConfig.WeightText(egg.Animal, tool:GetAttribute("Weight") :: number?)
	end
end

-- A line of the slot's text, centred in its area (Top / Bottom shares of the slot's height), styled like
-- Satchel's own text.
function HotbarController:makeLabel(parent: Instance, name: string, area, textSize: number): TextLabel
	local style = config.Label
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.04, area.Top)
	label.Size = UDim2.fromScale(0.92, area.Bottom - area.Top)
	label.FontFace = style.Font
	label.TextSize = textSize
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = style.StrokeTransparency
	label.ZIndex = 2
	label.Parent = parent
	return label
end

function HotbarController:watch(value: Instance)
	if not value:IsA("ObjectValue") or value.Name ~= "SlotTool" then
		return
	end
	local slot = value.Parent
	Tooltip.Bind(slot,function() return value.Value end)
	self:dress(slot, value.Value)
	value.Changed:Connect(function()
		Tooltip.Hide()
		self:dress(slot, value.Value)
	end)
end

-- LifeCycle
function HotbarController:watchTopbarAlignment()
	local viewportConnection
	local function refresh()
		local camera = workspace.CurrentCamera
		if not camera then return end
		local size = camera.ViewportSize
		local mobile = UserInputService.TouchEnabled
			and math.min(size.X, size.Y) < config.MobileTopbarMaxShortSide
		for _, name in { "Inventory", "Music" } do
			local icon = topbarplus.getIcon(name)
			if icon then icon:align(if mobile then "Right" else "Left") end
		end
	end
	local function watchCamera()
		if viewportConnection then viewportConnection:Disconnect() end
		local camera = workspace.CurrentCamera
		viewportConnection = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh) else nil
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(refresh)
	watchCamera()
end

function HotbarController:KnitStart()
	self:watchTopbarAlignment()
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui"):WaitForChild("BackpackGui")
		for _, item in gui:GetDescendants() do
			self:watch(item)
		end
		gui.DescendantAdded:Connect(function(item)
			self:watch(item)
		end)
	end)
end

return HotbarController
