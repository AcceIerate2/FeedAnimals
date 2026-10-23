-- One-time Studio asset builder for the Shop panel.
-- Sections follow the reference layout (Eggs, packs, Passes, Health, Cash); every piece is from
-- EscapeRisingLavaForAnimals' Shop, copied into ServerStorage.ShopReference first
-- (SerializationService -> DeserializeInstancesAsync). Ids and prices live in GameConfiguration.Economy.shopConfig.
-- Roblox Services
local sg = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)
local I = {
	Shop = "rbxassetid://89918664389001",
	Heart = "rbxassetid://95671968467036",
	Sword = "rbxassetid://101585840843592",
	Pet = "rbxassetid://106402586612397", -- Placeholder (bee) until the Clown Mosquito has art.
	Grab = "rbxassetid://107911367615326",
	Gamepass = "rbxassetid://118594567209787",
}
local function gradient(top, bottom)
	return ColorSequence.new(top, bottom)
end
local C = {
	Starter = gradient(Color3.fromRGB(255, 176, 66), Color3.fromRGB(232, 92, 28)),
	Master = gradient(Color3.fromRGB(196, 116, 255), Color3.fromRGB(118, 38, 212)),
	Pass = gradient(Color3.fromRGB(255, 126, 178), Color3.fromRGB(222, 48, 118)),
	Health = gradient(Color3.fromRGB(255, 110, 120), Color3.fromRGB(205, 26, 48)),
	CashTile = gradient(Color3.fromRGB(125, 235, 55), Color3.fromRGB(40, 165, 18)),
	PetTile = gradient(Color3.fromRGB(255, 140, 220), Color3.fromRGB(196, 60, 170)),
	HealthTile = gradient(Color3.fromRGB(110, 210, 255), Color3.fromRGB(20, 120, 225)),
	SwordTile = gradient(Color3.fromRGB(255, 221, 64), Color3.fromRGB(240, 150, 12)),
	HealthTitle = Color3.fromRGB(255, 80, 95),
}

local reference = ServerStorage:FindFirstChild("ShopReference")
assert(reference, "Copy Escape's Shop into ServerStorage.ShopReference first")
local recording = history:TryBeginRecording("CreateShopPanel", "Create Shop panel")

-- Helper Functions
local function short(n: number): string
	for _, unit in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		if n >= unit[1] then
			local value = n / unit[1]
			return (if value % 1 == 0 then tostring(value) else string.format("%.1f", value)) .. unit[2]
		end
	end
	return tostring(n)
end
local function clearAttributes(o)
	for key in o:GetAttributes() do
		if not key:match("^Pre") and key ~= "DepthPx" then
			o:SetAttribute(key, nil)
		end
	end
end
local function buyButton(button, offerId)
	clearAttributes(button)
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", "ShopBuy")
	button:SetAttribute("OfferId", offerId)
	button:AddTag("GuiButton")
	local price = button:FindFirstChild("RobuxPrice")
	if price then
		price.Text = `{utf8.char(0xE002)} {shopConfig.Offers[offerId].DisplayPrice}`
	end
end
-- Section titles colour their text through the Shine gradient; swap every non-white key for the new colour.
local function recolorTitle(title, color)
	local shine = title.Label:FindFirstChild("Shine")
	local keys = {}
	for _, key in shine.Color.Keypoints do
		local v = key.Value
		local isWhite = math.min(v.R, v.G, v.B) > 0.9
		table.insert(keys, ColorSequenceKeypoint.new(key.Time, if isWhite then v else color))
	end
	shine.Color = ColorSequence.new(keys)
end
local function findTitle(offers, text)
	for _, child in offers:GetChildren() do
		if child.Name == "Title" and child.Label.Text:find(text) then
			return child
		end
	end
end
-- Reward tile for packs: an Escape cash tile without its buy button, name on top, amount underneath.
local function rewardTile(template, parent, name, amount, image, colors, pos, size)
	local tile = template:Clone()
	tile.Name = name:gsub("%s", "")
	tile.Buy:Destroy()
	tile.Frame:Destroy() -- Backing for the buy button; without the button it only dims the art.
	tile.UIGradient.Color = colors
	tile.Position = pos
	tile.Size = size
	tile.AnchorPoint = Vector2.zero
	tile.Art.Image = image
	tile.Art.Position = UDim2.fromScale(0.5, 0.5)
	tile.Art.Size = UDim2.fromScale(0.72, 0.56)
	tile.Art.ScaleType = Enum.ScaleType.Fit
	tile.Rays.Position = UDim2.fromScale(0.5, 0.5)
	tile.Rays.Size = UDim2.fromScale(1.6, 1.6)
	local title = tile.Amount:Clone()
	title.Name = "ItemName"
	title.Text = name
	title.Position = UDim2.fromScale(0.5, 0.11)
	title.Size = UDim2.fromScale(0.92, 0.15)
	title.Parent = tile
	tile.Amount.Text = amount
	tile.Amount.Position = UDim2.fromScale(0.5, 0.86)
	tile.Amount.Size = UDim2.fromScale(0.92, 0.17)
	tile.Parent = parent
	return tile
end

-->
local panels = sg:WaitForChild("Panels")
local old = panels:FindFirstChild("Shop")
if old then
	old:Destroy()
end

local panel = reference:Clone()
panel.Name = "Shop"
panel.Visible = true -- Measured on screen for the canvas and studs, closed at the end.
panel.Position = UDim2.fromScale(0.5, 0.5)
-- Every panel shares Escape's panel size.
panel:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = 1.5
panel.Size = UDim2.fromScale(0.538, 0.599)
panel.Header.Title.Text = "Shop"
panel.Header.Icon.Image = I.Shop

local offers = panel.Offers
local templates = {
	Wide = offers.DoubleSpeed,
	Grid = offers.Cash,
	Tile = offers.Cash.CashPack1,
}
for _, name in { "MysteryEggs", "Gamepasses", "ServerLuck", "LavaSlapper", "Speed" } do
	offers[name]:Destroy()
end
templates.Wide.Parent = nil
for _, child in offers:GetChildren() do
	if child.Name == "Title" and child.Label.Text:find("SPEED") then
		child.Name = "HealthTitle"
	end
end

-- Tabs: a column of icons with their name underneath, just outside the panel's right edge.
local TAB_ICONS = {
	Eggs = "rbxassetid://76825504541288",
	Passes = I.Gamepass,
	Health = I.Heart,
	Cash = templates.Tile.Art.Image,
}
local tabs = Instance.new("Frame")
tabs.Name = "Tabs"
tabs.BackgroundTransparency = 1
tabs.AnchorPoint = Vector2.new(0, 0.5)
tabs.Position = UDim2.fromScale(1.015, 0.55)
tabs.Size = UDim2.fromScale(0.11, 0.8)
tabs.Parent = panel
local tabList = Instance.new("UIListLayout")
tabList.SortOrder = Enum.SortOrder.LayoutOrder
tabList.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabList.Padding = UDim.new(0.03, 0)
tabList.Parent = tabs
for index, section in { "Eggs", "Passes", "Health", "Cash" } do
	local tab = Instance.new("TextButton")
	tab.Name = section
	tab.Text = ""
	tab.AutoButtonColor = false
	tab.BackgroundTransparency = 1
	tab.LayoutOrder = index
	tab.Size = UDim2.fromScale(1, 0.225)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.Image = TAB_ICONS[section]
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.fromScale(0.5, 0)
	icon.Size = UDim2.fromScale(0.9, 0.72)
	icon.Parent = tab
	local label = templates.Tile.Amount:Clone()
	label.Name = "Label"
	label.Text = section
	label.TextColor3 = Color3.new(1, 1, 1)
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 1)
	label.Size = UDim2.fromScale(1.3, 0.34)
	label.ZIndex = icon.ZIndex + 1
	label.Parent = tab
	tab:SetAttribute("Type", "Action")
	tab:SetAttribute("Action", "OpenShopSection")
	tab:SetAttribute("ShopSection", section)
	tab:AddTag("GuiButton")
	tab.Parent = tabs
end

-- Eggs: Escape's featured egg with Buy 1 / 3 / 10.
local eggTitle = findTitle(offers, "FEATURED")
eggTitle.Label.Text = "-- EGGS --"
eggTitle.LayoutOrder = 1
local eggs = offers.FeaturedEgg
eggs.Name = "Eggs"
eggs.LayoutOrder = 2
local featured = eggs.Offer
clearAttributes(featured)
featured.Title.Text = "Secret Eggs!"
featured.New.Text = "BEST!"
for index, offer in shopConfig.Eggs do
	buyButton(featured["Buy" .. index], offer.Id)
	featured["Bundle" .. index].Text = offer.Label
end

-- Packs: wide Escape row, reward tiles across, one buy button.
local packTiles = {
	StarterPack = {
		{ "Cash", "+$50K", nil, C.CashTile },
		{ "Clown Mosquito", "x1", I.Pet, C.PetTile },
		{ "Health", "+2K", I.Heart, C.HealthTile },
	},
	MasterPack = {
		{ "Sword", "x1", I.Sword, C.SwordTile },
		{ "Health", "+18K", I.Heart, C.HealthTile },
	},
}
for index, pack in shopConfig.Packs do
	local row = templates.Wide:Clone()
	row.Name = pack.Id
	row.LayoutOrder = 2 + index
	row.AspectRatio.AspectRatio = 2.3
	row.UIGradient.Color = if pack.Id == "StarterPack" then C.Starter else C.Master
	row.Multiplier:Destroy()
	row.Art:Destroy()
	row.Rays.Position = UDim2.fromScale(0.5, 0.5)
	row.Rays.Size = UDim2.fromScale(1.2, 1.2)
	row.Title.Text = string.upper(pack.Name)
	row.Title.Position = UDim2.fromScale(0.5, 0.11)
	row.Title.Size = UDim2.fromScale(0.62, 0.15)
	local tiles = packTiles[pack.Id]
	for t, tile in tiles do
		rewardTile(
			templates.Tile,
			row,
			tile[1],
			tile[2],
			tile[3] or templates.Tile.Art.Image,
			tile[4],
			UDim2.fromScale(0.03 + (t - 1) * 0.225, 0.23),
			UDim2.fromScale(0.205, 0.7)
		)
	end
	row.Buy.AnchorPoint = Vector2.new(1, 0.5)
	row.Buy.Position = UDim2.fromScale(0.97, 0.58)
	row.Buy.Size = UDim2.fromScale(0.25, 0.26)
	buyButton(row.Buy, pack.Id)
	row.Parent = offers
end

-- Passes: Escape's x1 ▶ x2 row as "3s ▶ 1s".
local passTitle = findTitle(offers, "GAME PASSES")
passTitle.Label.Text = "-- PASSES --"
passTitle.LayoutOrder = 5
local fastPick = shopConfig.Offers.FastPick
local passes = templates.Wide:Clone()
passes.Name = "Passes"
passes.LayoutOrder = 6
passes.UIGradient.Color = C.Pass
passes.Title.Text = `<font color="#FFE14D">FAST</font> PICK`
passes.Multiplier.From.Text = `{fastPick.PickUpTime.From}s`
passes.Multiplier.To.Text = `{fastPick.PickUpTime.To}s!`
passes.Art.Image = I.Grab
buyButton(passes.Buy, "FastPick")
passes.Parent = offers

-- Health and Cash: Escape's cash grid (3 + 2 tiles).
local healthTitle = offers.HealthTitle
healthTitle.Name = "Title"
healthTitle.Label.Text = "-- HEALTH --"
healthTitle.LayoutOrder = 7
recolorTitle(healthTitle, C.HealthTitle)
local health = templates.Grid:Clone()
health.Name = "Health"
health.LayoutOrder = 8
-- Bigger packs show more hearts, fanned out, so each step up reads as worth more.
local gridRatio = health.AspectRatio.AspectRatio
for index, offer in shopConfig.Health do
	local tile = health["CashPack" .. index]
	tile.Name = offer.Id
	tile.UIGradient.Color = C.Health

	local tileRatio = tile.Size.X.Scale * gridRatio / tile.Size.Y.Scale
	local count = index
	local art = tile.Art
	art.Image = I.Heart
	art.ScaleType = Enum.ScaleType.Fit
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.SizeConstraint = Enum.SizeConstraint.RelativeYY
	art.Size = UDim2.fromScale(0.42 - 0.03 * (count - 1), 0.42 - 0.03 * (count - 1))
	for h = 1, count do
		local heart = if h == 1 then art else art:Clone()
		heart.Name = "Art"
		local offset = h - (count + 1) / 2
		heart.Position = UDim2.fromScale(0.5 + offset * 0.17 / tileRatio, 0.32 + math.abs(offset) * 0.025)
		heart.Rotation = offset * 14
		heart.ZIndex = art.ZIndex + count - math.abs(offset) * 2
		heart.Parent = tile
	end

	tile.Amount.Text = `+{short(offer.Grant.Amount)}`
	tile.Amount.ZIndex = art.ZIndex + count + 1
	buyButton(tile.Buy, offer.Id)
end
health.Parent = offers

local cashTitle = findTitle(offers, "CASH")
cashTitle.LayoutOrder = 9
local cash = offers.Cash
cash.LayoutOrder = 10
for index, offer in shopConfig.Cash do
	local tile = cash["CashPack" .. index]
	tile.Name = offer.Id
	tile.Amount.Text = `${short(offer.Grant.Amount)}`
	buyButton(tile.Buy, offer.Id)
end

panel.Parent = panels
task.wait() -- let the layout and AbsoluteSize update
local padding = offers:FindFirstChildOfClass("UIPadding")
offers.CanvasSize = UDim2.fromOffset(
	0,
	offers.Rows.AbsoluteContentSize.Y + padding.PaddingTop.Offset + padding.PaddingBottom.Offset
)
offers.CanvasPosition = Vector2.zero
for _, studs in panel:GetDescendants() do
	if studs:IsA("ImageLabel") and studs.Name == "Studs" and studs.ScaleType == Enum.ScaleType.Tile then
		local size = studs.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			studs.TileSize = UDim2.fromScale(108 / size.X, 108 / size.Y)
		end
	end
end

-- Closed state that PanelToggler animates in from.
panel.Visible = false
panel.Position = UDim2.fromScale(0.5, 1.25)
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return { panel = panel:GetFullName(), descendants = #panel:GetDescendants() }
