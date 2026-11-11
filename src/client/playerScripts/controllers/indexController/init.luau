-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local animalAnimationsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalAnimationsConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local indexConfig = require(ReplicatedStorage.src.GameConfiguration.General.indexConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer

-- Helper Functions
-- The rarity colour darkened, a little lighter at the top.
local function rarityGradient(rarity: string): ColorSequence
	local color = rarityColors[rarity] or rarityColors.Common
	local black = Color3.new(0, 0, 0)
	return ColorSequence.new(color:Lerp(black, indexConfig.CardShade.Top), color:Lerp(black, indexConfig.CardShade.Bottom))
end

-->
-- The Index panel: a card for every animal, in rarity order. Animals you've had (DiscoveredAnimals, saved by
-- AnimalService) show in colour on their rarity; the rest are black silhouettes named "???".
local IndexController = knit.CreateController({
	Name = "IndexController",
	Cards = {}, -- [animalId]: its card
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
	for index, rarity in animalsConfig.RarityOrder do
		rank[rarity] = index
	end
	local order = {}
	for animalId in animalsConfig.Animals do
		table.insert(order, animalId)
	end
	table.sort(order, function(a, b)
		local animalA, animalB = animalsConfig.Animals[a], animalsConfig.Animals[b]
		if animalA.Rarity ~= animalB.Rarity then
			return (rank[animalA.Rarity] or 0) < (rank[animalB.Rarity] or 0)
		end
		return animalA.SellValue < animalB.SellValue
	end)
	for index, animalId in order do
		local card = self.Template:Clone()
		card.Name = animalId
		card.LayoutOrder = index
		card:SetAttribute("PetName", animalsConfig.Animals[animalId].Name)
		card:SetAttribute("Rarity", animalsConfig.Animals[animalId].Rarity)
		self:makePreview(card, animalId)
		card.Parent = collection
		self.Cards[animalId] = card
	end

	-- Linked once the button system is listening.
	player:WaitForChild("ClientReady")
	local close = panel.Header.Close
	close:SetAttribute("Type", "PanelToggler")
	close:SetAttribute("PanelName", "Index")
	close:AddTag("GuiButton")
	self.ButtonsController:Link(close)
end

function IndexController:makePreview(card: GuiObject, animalId: string)
	local viewport = card.PetPreview
	viewport.WorldModel:ClearAllChildren()
	local template = animalsConfig.Template(animalId)
	if not template then
		return
	end
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = viewport.WorldModel
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	local boxCFrame, boxSize = model:GetBoundingBox()
	model:SetAttribute("AnimalId", animalId)
	model:AddTag(animalAnimationsConfig.Tag) -- plays its idle (AnimalAnimationController)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	-- Three quarters from the front, a little above.
	local direction = (Vector3.new(0.6, 0.35, -1)).Unit
	camera.CFrame = CFrame.lookAt(boxCFrame.Position + direction * boxSize.Magnitude * indexConfig.PreviewDistance, boxCFrame.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

function IndexController:refresh()
	local discovered = self.DataController:GetValue("DiscoveredAnimals") or {}
	local found = 0
	for animalId, card in self.Cards do
		local animal = animalsConfig.Animals[animalId]
		local known = discovered[animalId] == true
		if known then
			found += 1
		end
		card:SetAttribute("Discovered", known)
		card.PetName.Text = if known then animal.Name else indexConfig.HiddenName
		card.PetPreview.ImageColor3 = if known then Color3.new(1, 1, 1) else indexConfig.SilhouetteColor
		card.BackgroundColor3 = if known then Color3.new(1, 1, 1) else self.HiddenLook.Background
		card.Gradient.Color = if known then rarityGradient(animal.Rarity) else self.HiddenLook.Gradient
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
		self.DataController:GetValueChangedSignal("DiscoveredAnimals"):Connect(function()
			self:refresh()
		end)
	end)
end

return IndexController
