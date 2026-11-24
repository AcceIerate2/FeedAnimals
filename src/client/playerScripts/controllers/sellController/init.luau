-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local sellConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.sellConfig)

-- Essentials
local player = Players.LocalPlayer
local perRow = 4

-->
-- The Sell panel (opened at the Sell stand): a card for everything in your hotbar, animals that aren't out on
-- your plot and each egg you have. Click cards to pick them, then Sell; SellService checks and pays.
local SellController = knit.CreateController({
	Name = "SellController",
	Cards = {}, -- [key]: its card (an animal's uid, or "Egg/<eggId>/<n>" for each egg)
	Selected = {}, -- [key]: true
})

-- Public Methods
function SellController:SellSelected()
	local selection = { Animals = {}, Eggs = {} }
	for key in self.Selected do
		local card = self.Cards[key]
		if not card then
			continue
		end
		local eggId = card:GetAttribute("EggId")
		if eggId then
			-- Eggs go by their weights, so the server sells exactly the ones picked.
			selection.Eggs[eggId] = selection.Eggs[eggId] or {}
			table.insert(selection.Eggs[eggId], card:GetAttribute("Weight"))
		else
			table.insert(selection.Animals, key)
		end
	end
	self.SellService:Sell(selection):andThen(function(response)
		if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
			self.NotificationController:Push(response.NotificationData)
		end
		if TypeCheck.table(response) and response.Status then
			table.clear(self.Selected)
			self:refreshTotal()
		end
	end):catch(warn)
end

-- Private Methods
-- Row1's sample cards are the templates: Item1 shows the picked look (with its tick), Item2 the unpicked one.
function SellController:setupPanel()
	local panel = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Sell"):WaitForChild("Pets")
	local inventory = panel:WaitForChild("Inventory")
	local sampleRow = inventory:WaitForChild("Row1")
	local picked, unpicked = sampleRow:WaitForChild("Item1"), sampleRow:WaitForChild("Item2")
	self.Panel = panel
	self.Inventory = inventory
	self.CardTemplate = picked:Clone()
	self.Looks = {
		Picked = { Outline = picked.Outline.Color, Background = picked.BackgroundColor3 },
		Unpicked = { Outline = unpicked.Outline.Color, Background = unpicked.BackgroundColor3 },
	}
	self.CardPositions = {}
	for index = 1, perRow do
		self.CardPositions[index] = sampleRow[`Item{index}`].Position
	end
	self.RowTemplate = sampleRow:Clone()
	for _, child in self.RowTemplate:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, child in inventory:GetChildren() do
		if child:IsA("Frame") and child.Name:match("^Row%d") then
			child:Destroy()
		end
	end
	self.Rows = {}
	self:setupTotal()

	-- Linked once the button system is listening.
	player:WaitForChild("ClientReady")
	local close = panel.Header.Close
	close:SetAttribute("Type", "PanelToggler")
	close:SetAttribute("PanelName", "Sell")
	close:AddTag("GuiButton")
	self.ButtonsController:Link(close)
	local sell = panel.Footer.Sell
	sell:SetAttribute("Type", "Action")
	sell:SetAttribute("Action", "SellSelected")
	sell:AddTag("GuiButton")
	self.ButtonsController:Link(sell)
end

-- The animal (with its mutation's model) or its egg.
function SellController:makePreview(card: GuiObject, entry)
	local viewport = card.PetPreview
	viewport.WorldModel:ClearAllChildren()
	local model
	if entry.Egg then
		local template = eggsConfig.Template(entry.Id)
		if template then
			model = Instance.new("Model")
			local egg = template:Clone()
			egg.Anchored = true
			egg.CFrame = eggsConfig.Facing(template)
			egg.Parent = model
		end
	else
		local template = animalsConfig.Template(entry.Id, entry.Mutation)
		model = template and template:Clone()
	end
	if not model then
		return
	end
	-- Upright by its main part (some pivots are turned, like the Chupacabra's, which would tip it over).
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	model:PivotTo(if primary and not entry.Egg then primary.CFrame:Inverse() * model:GetPivot() else CFrame.new())
	model.Parent = viewport.WorldModel
	local boxCFrame, boxSize = model:GetBoundingBox()
	local camera = viewport.CurrentCamera or Instance.new("Camera")
	camera.FieldOfView = 40
	-- Three quarters from the front, a little above.
	local direction = (Vector3.new(0.6, 0.35, -1)).Unit
	camera.CFrame = CFrame.lookAt(boxCFrame.Position + direction * boxSize.Magnitude * 1.35, boxCFrame.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

-- The Weight label shows its name and weight (in its rarity colour).
function SellController:makeCard(entry): GuiObject
	local egg = entry.Egg and eggsConfig.Eggs[entry.Id]
	local animalId = if egg then egg.Animal else entry.Id
	local mutation = if egg then egg.Mutation else entry.Mutation
	local animal = animalsConfig.Animals[animalId]
	local card = self.CardTemplate:Clone()
	card.Name = entry.Key
	card:SetAttribute("Value", entry.Value)
	card:SetAttribute("EggId", if egg then entry.Id else nil)
	card:SetAttribute("Weight", entry.Weight or 1)
	local displayName = animalsConfig.DisplayName(animalId, mutation)
	-- An animal's name has how fed it is after it ("Bunny 42% (1.00 kg)").
	local name = if egg then `{displayName} Egg` else `{displayName} {feedingConfig.FedText(entry.Fullness)}`
	card.Weight.RichText = true
	card.Weight.Text = `{name} ({animalsConfig.WeightText(animalId, entry.Weight)})`
	card.Weight.TextColor3 = rarityColors[animal.Rarity] or rarityColors.Common
	card.Income.Text = if egg then "Egg" else animalsConfig.IncomeText(animalsConfig.Income(animalId, entry.Weight, mutation, entry.BaseWeight))
	card.SaleValue.Amount.Text = `${NumberShortner(entry.Value)}`
	self:makePreview(card, entry)
	-- A real button (hover and click sounds, the press), picking or unpicking it (ToggleCard).
	card:SetAttribute("Type", "Action")
	card:SetAttribute("Action", "ToggleSellCard")
	card:AddTag("GuiButton")
	return card
end

-- Picks or unpicks a card (its button, Action ToggleSellCard).
function SellController:ToggleCard(key: string)
	if not self.Cards[key] then
		return
	end
	self.Selected[key] = if self.Selected[key] then nil else true
	self:paintCard(key)
	self:refreshTotal()
end

function SellController:paintCard(key: string)
	local card = self.Cards[key]
	local look = if self.Selected[key] then self.Looks.Picked else self.Looks.Unpicked
	card.Outline.Color = look.Outline
	card.BackgroundColor3 = look.Background
	card:FindFirstChild("Selected").Visible = self.Selected[key] == true -- the tick (card.Selected is a GuiObject property)
end

-- Rebuilt from your animals and eggs whenever they change; picks stay on what's still there.
function SellController:refresh()
	local entries = {}
	for uid, animal in self.DataController:GetValue("Animals") or {} do
		if not animal.Active and animalsConfig.Animals[animal.Animal] then
			table.insert(entries, {
				Key = uid,
				Id = animal.Animal,
				Mutation = animal.Mutation,
				Egg = false,
				Weight = animal.Weight,
				BaseWeight = animal.BaseWeight,
				Fullness = feedingConfig.Fullness(animal),
				Value = sellConfig.AnimalValue(animal.Animal, animal.Weight, animal.Mutation, animal.BaseWeight),
			})
		end
	end
	local eggs, eggWeights = self.DataController:GetValue("Eggs") or {}, self.DataController:GetValue("EggWeights")
	for eggId in eggs do
		if eggsConfig.Eggs[eggId] and not eggsConfig.Eggs[eggId].Mystery then -- (those can't be sold)
			-- One card per egg, with its own weight (in its key, so a card always shows the egg it's for).
			for index, weight in eggsConfig.HeldWeights(eggs, eggWeights, eggId) do
				table.insert(entries, {
					Key = `Egg/{eggId}/{index}/{weight}`,
					Id = eggId,
					Egg = true,
					Weight = weight,
					Value = sellConfig.EggValue(eggId, weight),
				})
			end
		end
	end
	-- Most valuable first, animals before their eggs.
	table.sort(entries, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		if a.Egg ~= b.Egg then
			return not a.Egg
		end
		return a.Key < b.Key
	end)

	local keep = {}
	for _, entry in entries do
		keep[entry.Key] = true
	end
	for key, card in self.Cards do
		if not keep[key] then
			self.ButtonsController:Destroy(card)
			card:Destroy()
			self.Cards[key] = nil
			self.Selected[key] = nil
		end
	end

	-- perRow cards to a row. Rows left empty go only once every card has moved out of them.
	local rowCount = math.ceil(#entries / perRow)
	for index = 1, rowCount do
		if not self.Rows[index] then
			local row = self.RowTemplate:Clone()
			row.Name = `Row{index}`
			row.LayoutOrder = index
			row.Parent = self.Inventory
			self.Rows[index] = row
		end
	end
	for index, entry in entries do
		local isNew = self.Cards[entry.Key] == nil
		local card = self.Cards[entry.Key] or self:makeCard(entry)
		self.Cards[entry.Key] = card
		card.Position = self.CardPositions[(index - 1) % perRow + 1]
		card.Parent = self.Rows[math.ceil(index / perRow)]
		if isNew then
			self.ButtonsController:Link(card) -- once it's on screen, so the button system can size and animate it
		end
		self:paintCard(entry.Key)
	end
	for index = #self.Rows, rowCount + 1, -1 do
		self.Rows[index]:Destroy()
		self.Rows[index] = nil
	end
	self:refreshTotal()
end

function SellController:refreshTotal()
	local total, count = 0, 0
	for key in self.Selected do
		local card = self.Cards[key]
		if card then
			total += card:GetAttribute("Value")
			count += 1
		end
	end
	self:countTotalTo(total)
	self.Panel.Footer.Sell.Label.Text = `Sell ({count})`
end

function SellController:setupTotal()
	self.ShownTotal = 0
	self:showTotal(0)
end

function SellController:showTotal(amount: number)
	self.Panel.Footer.TotalValue.Text = `${NumberShortner(math.floor(amount + 0.5))}`
end

-- Counts the shown total up or down to target over CountTime (easing out), from wherever it is now.
function SellController:countTotalTo(target: number)
	if not self.ShownTotal then
		return
	end
	if self.TotalCount then
		self.TotalCount:Disconnect()
		self.TotalCount = nil
	end
	local from = self.ShownTotal
	local seconds = sellConfig.TotalDisplay.CountTime
	local elapsed = 0
	self.TotalCount = RunService.RenderStepped:Connect(function(deltaTime: number)
		elapsed += deltaTime
		local alpha = math.clamp(elapsed / seconds, 0, 1)
		self.ShownTotal = from + (target - from) * TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		self:showTotal(self.ShownTotal)
		if alpha >= 1 then
			self.TotalCount:Disconnect()
			self.TotalCount = nil
		end
	end)
end

-- LifeCycle
function SellController:KnitInit()
	self.SellService = knit.GetService("SellService")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
end

function SellController:KnitStart()
	task.spawn(function()
		self:setupPanel()
		self:refresh()
		for _, key in { "Animals", "Eggs", "EggWeights" } do
			self.DataController:GetValueChangedSignal(key):Connect(function()
				self:refresh()
			end)
		end
	end)
end

return SellController
