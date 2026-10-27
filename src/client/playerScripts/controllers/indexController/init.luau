-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local beeAnimationConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beeAnimationConfig)
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local indexConfig = require(ReplicatedStorage.src.GameConfiguration.General.indexConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local beeAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Bees")

-- Helper Functions
-- The rarity colour darkened, a little lighter at the top.
local function rarityGradient(rarity: string): ColorSequence
	local color = rarityColors[rarity] or rarityColors.Common
	local black = Color3.new(0, 0, 0)
	return ColorSequence.new(color:Lerp(black, indexConfig.CardShade.Top), color:Lerp(black, indexConfig.CardShade.Bottom))
end

-->
-- The Index panel: a card for every bee, in rarity order. Bees you've had (DiscoveredBees, saved by
-- BeeService) show in colour on their rarity; the rest are black silhouettes named "???".
local IndexController = knit.CreateController({
	Name = "IndexController",
	Cards = {}, -- [beeId]: its card
})

-- Private Methods
-- The sample cards are all copies of one Template: one is kept, the rest go.
function IndexController:setupPanel()
	local panel = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Index")
	local collection = panel:WaitForChild("Collection")
	local template = collection:WaitForChild("Template")
	self.Panel = panel
	self.Template = template:Clone()
	self.HiddenLook = { Background = template.BackgroundColor3, Gradient = template.Gradient.Color }
	for _, sample in collection:GetChildren() do
		if sample.Name == "Template" then
			sample:Destroy()
		end
	end

	local rank = {}
	for index, rarity in beesConfig.RarityOrder do
		rank[rarity] = index
	end
	local order = {}
	for beeId in beesConfig.Bees do
		table.insert(order, beeId)
	end
	table.sort(order, function(a, b)
		local beeA, beeB = beesConfig.Bees[a], beesConfig.Bees[b]
		if beeA.Rarity ~= beeB.Rarity then
			return (rank[beeA.Rarity] or 0) < (rank[beeB.Rarity] or 0)
		end
		return beeA.SellValue < beeB.SellValue
	end)
	for index, beeId in order do
		local card = self.Template:Clone()
		card.Name = beeId
		card.LayoutOrder = index
		card:SetAttribute("PetName", beesConfig.Bees[beeId].Name)
		card:SetAttribute("Rarity", beesConfig.Bees[beeId].Rarity)
		self:makePreview(card, beeId)
		card.Parent = collection
		self.Cards[beeId] = card
	end

	-- Linked once the button system is listening.
	player:WaitForChild("ClientReady")
	local close = panel.Header.Close
	close:SetAttribute("Type", "PanelToggler")
	close:SetAttribute("PanelName", "Index")
	close:AddTag("GuiButton")
	self.ButtonsController:Link(close)
end

function IndexController:makePreview(card: GuiObject, beeId: string)
	local viewport = card.PetPreview
	viewport.WorldModel:ClearAllChildren()
	local template = beeAssets:FindFirstChild(beesConfig.Bees[beeId].Model)
	if not template then
		return
	end
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = viewport.WorldModel
	local boxCFrame, boxSize = model:GetBoundingBox()
	model:AddTag(beeAnimationConfig.Tag) -- flies in place like the bees on plots (BeeAnimationController)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	-- Three quarters from the front, a little above.
	local direction = (Vector3.new(0.6, 0.35, -1)).Unit
	camera.CFrame = CFrame.lookAt(boxCFrame.Position + direction * boxSize.Magnitude * indexConfig.PreviewDistance, boxCFrame.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

function IndexController:refresh()
	local discovered = self.DataController:GetValue("DiscoveredBees") or {}
	local found = 0
	for beeId, card in self.Cards do
		local bee = beesConfig.Bees[beeId]
		local known = discovered[beeId] == true
		if known then
			found += 1
		end
		card:SetAttribute("Discovered", known)
		card.PetName.Text = if known then bee.Name else indexConfig.HiddenName
		card.PetPreview.ImageColor3 = if known then Color3.new(1, 1, 1) else indexConfig.SilhouetteColor
		card.BackgroundColor3 = if known then Color3.new(1, 1, 1) else self.HiddenLook.Background
		card.Gradient.Color = if known then rarityGradient(bee.Rarity) else self.HiddenLook.Gradient
	end
	local total = 0
	for _ in self.Cards do
		total += 1
	end
	self.Panel.Header.Title.Text = `Index ({found}/{total})`
end

-- LifeCycle
function IndexController:KnitInit()
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
end

function IndexController:KnitStart()
	task.spawn(function()
		self:setupPanel()
		self:refresh()
		self.DataController:GetValueChangedSignal("DiscoveredBees"):Connect(function()
			self:refresh()
		end)
	end)
end

return IndexController
