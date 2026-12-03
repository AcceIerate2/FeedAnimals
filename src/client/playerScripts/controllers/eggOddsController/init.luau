-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local fitCanvas = require(ReplicatedStorage.src.utility.fitCanvas)

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local headingColor = Color3.fromRGB(255, 210, 60)

-- Helper Functions
-- A chance (0-1) as Roblox's paid random item rules want it: four or more places past its first non-zero digit.
local function percent(chance: number): string
	if chance <= 0 then
		return "0%"
	end
	local value = chance * 100
	local decimals = math.max(4, math.ceil(-math.log10(value)) + 4)
	return string.format(`%.{decimals}f%%`, value)
end

-->
-- The Lava Eggs are paid random items (shopConfig.RandomItems), so: their card only shows to players Roblox says
-- may buy them; its animal chances are this player's true odds for their next egg (the pity changes them); and the
-- full list of every egg it can give and every size, with their odds (StarterGui.Panels.Shop.OddsInfo, made in
-- Studio; its ODDS INFO button was taken off the card, so the chances on the card are what players see). All from the
-- same functions the server rolls with, so what's shown can't drift from what's real. Without OddsInfo the card stays
-- hidden.
local EggOddsController = knit.CreateController({ Name = "EggOddsController" })

-- Public Methods
function EggOddsController:Show(shown: boolean)
	if not self.Info then
		return
	end
	if shown then
		self:refresh()
		self.Info.List.CanvasPosition = Vector2.zero
	end
	self.Info.Visible = shown
end

-- Private Methods
function EggOddsController:addRow(name: string, left: string, right: string, color: Color3?): Frame
	local list = self.Info.List
	local row = self.Template:Clone()
	row.Name = "Odds"
	self.Order += 1
	row.LayoutOrder = self.Order
	row.ItemName.RichText = true -- (a mutation's word in its colour)
	row.ItemName.Text = name
	row.Left.Text = left
	row.Right.Text = right
	row.ItemName.TextColor3 = color or Color3.new(1, 1, 1)
	row.Visible = true
	row.Parent = list
	return row
end

-- Every row, made once: each animal in each mutation (final outcomes: each column adds up to 100%), then each size.
function EggOddsController:build()
	self.Order = 0
	self.Outcomes = {}
	local heading = self:addRow("IT CAN HATCH", "NEXT HATCH", `GUARANTEED #{shopConfig.EggPity.PityAt}`, headingColor)
	heading.Left.TextColor3, heading.Right.TextColor3 = headingColor, headingColor
	for index, entry in shopConfig.DullahanEgg.Odds do
		local color = rarityColors[animalsConfig.Animals[entry.Animal].Rarity]
		for _, mutation in animalsConfig.MutationOrder do
			if animalsConfig.Mutations[mutation].Chance <= 0 then
				continue -- (never rolled: Toxic only comes from the Hacker event)
			end
			local row = self:addRow(animalsConfig.RichName(entry.Animal, mutation), "", "", color)
			table.insert(self.Outcomes, { Row = row, Index = index, Mutation = mutation })
		end
	end

	local sizeHeading = self:addRow("ITS SIZE (ROLLED TOO)", "EPIC", "LEGENDARY", headingColor)
	sizeHeading.Left.TextColor3, sizeHeading.Right.TextColor3 = rarityColors.Epic, rarityColors.Legendary
	local epic, legendary = animalsConfig.SizeOdds("Epic"), animalsConfig.SizeOdds("Legendary")
	local order = table.create(#epic)
	for index in epic do
		order[index] = index
	end
	table.sort(order, function(a, b)
		return epic[a].Min < epic[b].Min
	end)
	for _, index in order do
		local tier = epic[index]
		self:addRow(`{tier.Min}x - {tier.Max}x size`, percent(tier.Chance), percent(legendary[index].Chance))
	end
	local double = percent(animalsConfig.Size.DoubleChance)
	self:addRow(`Then: size doubles (can repeat, {animalsConfig.Size.MaxSize}x max)`, double, double)
	fitCanvas(self.Info.List)
end

function EggOddsController:refresh()
	local pity = shopConfig.EggPity
	local misses = self.DataController:GetValue("ShopEggPity") or 0
	local now, guaranteed = shopConfig.EggOdds(misses), shopConfig.EggOdds(pity.PityAt - 1)
	for index, entry in now do
		local slot = self.Offer:FindFirstChild(`Pet{index}`)
		if slot then
			slot.Chance.Text = `{math.floor(entry.Chance * 10000 + 0.5) / 100}%`
		end
	end
	local mutations = animalsConfig.MutationOdds()
	for _, outcome in self.Outcomes do
		local share = mutations[outcome.Mutation]
		outcome.Row.Left.Text = percent(now[outcome.Index].Chance * share)
		outcome.Row.Right.Text = percent(guaranteed[outcome.Index].Chance * share)
	end
	local left = math.max(pity.PityAt - misses, 1)
	local lucky = {}
	for _, entry in shopConfig.DullahanEgg.Odds do
		if pity.Lucky[entry.Animal] then
			table.insert(lucky, animalsConfig.Animals[entry.Animal].Name)
		end
	end
	local names = table.concat(lucky, " or ")
	self.Info.Pity.Text = if left == 1
		then `Your next hatch is a guaranteed {names}!`
		else `Hatch {pity.PityAt} in a row without an {names} and that one is guaranteed to be one. Guaranteed in {left} more hatches.`
end

-- LifeCycle
function EggOddsController:KnitInit()
	self.DataController = knit.GetController("DataController")
	self.PanelController = knit.GetController("PanelController")
end

function EggOddsController:KnitStart()
	task.spawn(function()
		local shop = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Shop")
		local card = shop:WaitForChild("Offers"):WaitForChild("Eggs")
		card.Visible = false -- until Roblox says they may buy paid random items
		self.Offer = card:WaitForChild("Offer")
		local info = shop:WaitForChild("OddsInfo", 30)
		if not info then
			-- No odds, no sale: the rules want them shown before anyone buys.
			warn("[EggOddsController] StarterGui.Panels.Shop.OddsInfo is missing: the Lava Eggs stay hidden")
			return
		end
		self.Info = info
		info.Visible = false
		self.Template = info.List.Template
		self.Template.Visible = false
		player:WaitForChild("ClientReady")
		self:build()
		self:refresh()
		local function showCard()
			card.Visible = player:GetAttribute("PaidRandomItemsRestricted") == false
		end
		showCard()
		player:GetAttributeChangedSignal("PaidRandomItemsRestricted"):Connect(showCard)
		self.PanelController.PanelStateChanged:Connect(function(state)
			if state.PanelName == "Shop" and not state.Visible then
				self:Show(false)
			end
		end)
		self.DataController:GetValueChangedSignal("ShopEggPity"):Connect(function()
			task.defer(self.refresh, self) -- after DataController has stored the new value
		end)
	end)
end

return EggOddsController
