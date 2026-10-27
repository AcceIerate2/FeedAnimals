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
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local sellConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.sellConfig)

-- Essentials
local player = Players.LocalPlayer
local beeAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Bees")
local eggAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Eggs")
local perRow = 4

-->
-- The Sell panel (opened at the Sell stand): a card for everything in your hotbar, bees that aren't out on
-- your plot and each egg you have. Click cards to pick them, then Sell; SellService checks and pays.
local SellController = knit.CreateController({
	Name = "SellController",
	Cards = {}, -- [key]: its card (a bee's uid, or "Egg/<eggId>/<n>" for each egg)
	Selected = {}, -- [key]: true
})

-- Public Methods
function SellController:SellSelected()
	local selection = { Bees = {}, Eggs = {} }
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
			table.insert(selection.Bees, key)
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

function SellController:makePreview(card: GuiObject, beeId: string?, eggId: string?)
	local viewport = card.PetPreview
	viewport.WorldModel:ClearAllChildren()
	local model
	if beeId then
		local template = beeAssets:FindFirstChild(beesConfig.Bees[beeId].Model)
		model = template and template:Clone()
	else
		local template = eggId and eggAssets:FindFirstChild(eggId) -- its bee's egg model
		model = template and template:Clone()
	end
	if not model then
		return
	end
	model:PivotTo(CFrame.new())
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
function SellController:makeCard(key: string, beeId: string, isEgg: boolean, weight: number?): GuiObject
	local bee = beesConfig.Bees[beeId]
	local card = self.CardTemplate:Clone()
	card.Name = key
	card:SetAttribute("Value", if isEgg then sellConfig.EggValue(beeId, weight) else sellConfig.BeeValue(beeId, weight))
	card:SetAttribute("EggId", if isEgg then beeId else nil)
	card:SetAttribute("Weight", weight or 1)
	local name = if isEgg then `{bee.Name} Egg` else bee.Name
	card.Weight.Text = `{name} ({beesConfig.WeightText(beeId, weight)})`
	card.Weight.TextColor3 = rarityColors[bee.Rarity] or rarityColors.Common
	card.Income.Text = if isEgg then "Egg" else `${NumberShortner(beesConfig.Income(beeId, weight))}/s`
	card.SaleValue.Amount.Text = `${NumberShortner(card:GetAttribute("Value"))}`
	self:makePreview(card, if isEgg then nil else beeId, if isEgg then beeId else nil)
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

-- Rebuilt from your bees and eggs whenever they change; picks stay on what's still there.
function SellController:refresh()
	local entries = {}
	for uid, bee in self.DataController:GetValue("Bees") or {} do
		if not bee.Active and beesConfig.Bees[bee.Bee] then
			table.insert(entries, {
				Key = uid,
				Bee = bee.Bee,
				Egg = false,
				Weight = bee.Weight,
				Value = sellConfig.BeeValue(bee.Bee, bee.Weight),
			})
		end
	end
	local eggs, eggWeights = self.DataController:GetValue("Eggs") or {}, self.DataController:GetValue("EggWeights")
	for eggId in eggs do
		if eggsConfig.Eggs[eggId] then
			-- One card per egg, with its own weight (in its key, so a card always shows the egg it's for).
			for index, weight in eggsConfig.HeldWeights(eggs, eggWeights, eggId) do
				table.insert(entries, {
					Key = `Egg/{eggId}/{index}/{weight}`,
					Bee = eggId,
					Egg = true,
					Weight = weight,
					Value = sellConfig.EggValue(eggId, weight),
				})
			end
		end
	end
	-- Most valuable first, bees before their eggs.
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
		local card = self.Cards[entry.Key] or self:makeCard(entry.Key, entry.Bee, entry.Egg, entry.Weight)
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
		for _, key in { "Bees", "Eggs", "EggWeights" } do
			self.DataController:GetValueChangedSignal(key):Connect(function()
				self:refresh()
			end)
		end
	end)
end

return SellController
