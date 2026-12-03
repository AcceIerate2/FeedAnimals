-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local fitCanvas = require(ReplicatedStorage.src.utility.fitCanvas)
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local eggIcons = require(ReplicatedStorage.src.GameConfiguration.General.eggIconsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local animalIcons = require(ReplicatedStorage.src.GameConfiguration.General.animalIconsConfig)
local scrollTweenInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local sectionTopPadding = 6
local robuxGlyph = utf8.char(0xE002)

-->
local ShopController = knit.CreateController({
	Name = "ShopController",
	PanelName = "Shop",
	Config = shopConfig,
	ScrollTween = nil,
	SlotIcons = {}, -- the egg card's animal pictures
})

-- Public Methods
function ShopController:OpenSection(sectionName: string)
	if self.PanelController.ActivePanel ~= self.PanelName then
		self.PanelController:TogglePanel(self.PanelName)
	end

	self:scrollTo(sectionName)
end

function ShopController:Buy(offerId: string)
	local offer = self.Config.Offers[offerId]
	if not offer then
		warn(`[ShopController] No shop offer named {offerId}`)
		return
	end
	-- Never prompt for what they can't have: paid random items where they're restricted, a one-time pack twice.
	if offer.Grant and offer.Grant.Type == "ShopEgg" and Players.LocalPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false then
		self.NotificationController:Push(notificationConfig.Make(`Lava Eggs {notificationConfig.Bad("Unavailable")}!`, "Decline"))
		return
	end
	if offer.OneTime and self.StarterAvailable ~= true then
		self.NotificationController:Push(notificationConfig.Make(`Starter Pack {notificationConfig.Bad("Unavailable")}!`, "Decline"))
		return
	end

	local isPass = offer.PassId ~= nil
	local id = if isPass then offer.PassId else offer.ProductId
	if id == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Item {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase(if isPass then "GamePass" else "Product", id, "Shop")
end

-- Private Methods
function ShopController:getOffers(): ScrollingFrame
	local panels = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Panels")
	return panels:WaitForChild(self.PanelName):WaitForChild("Offers")
end

-- Sections are headed by the Title laid out right before them.
function ShopController:getSectionTop(offers: ScrollingFrame, section: GuiObject): GuiObject
	local header = section
	for _, child in offers:GetChildren() do
		if child.Name ~= "Title" or not child:IsA("GuiObject") or not child.Visible or child.LayoutOrder >= section.LayoutOrder then
			continue
		end

		if header == section or child.LayoutOrder > header.LayoutOrder then
			header = child
		end
	end

	return header
end

function ShopController:scrollTo(sectionName: string)
	local offers = self:getOffers()
	local section = offers:FindFirstChild(sectionName)
	if not section or not section:IsA("GuiObject") then
		warn(`[ShopController] No shop section named {sectionName}`)
		return
	end

	local top = self:getSectionTop(offers, section)
	local targetY = top.AbsolutePosition.Y - offers.AbsolutePosition.Y + offers.CanvasPosition.Y - sectionTopPadding
	local maxY = math.max(offers.AbsoluteCanvasSize.Y - offers.AbsoluteWindowSize.Y, 0)

	if self.ScrollTween then
		self.ScrollTween:Cancel()
	end

	self.ScrollTween = TweenService:Create(offers, scrollTweenInfo, {
		CanvasPosition = Vector2.new(0, math.clamp(targetY, 0, maxY)),
	})
	self.ScrollTween:Play()
end

-- Rows are aspect-locked, so the canvas follows the layout instead of a size baked at build time.
function ShopController:fitCanvas(offers: ScrollingFrame)
	fitCanvas(offers)
end

-- Roblox's live prices (each offer with no product yet shows its DisplayPrice), and the tags worked out from them.
function ShopController:loadPrices(offers: ScrollingFrame)
	local function priceOf(offer): number?
		local isPass = offer.PassId ~= nil
		return self.MonetizationController:GetBasePrice(if isPass then "GamePass" else "Product", if isPass then offer.PassId else offer.ProductId)
	end
	local priced = {}
	for _, button in offers:GetDescendants() do
		local offerId = button:GetAttribute("OfferId")
		local offer = offerId and self.Config.Offers[offerId]
		local label = offer and button:FindFirstChild("RobuxPrice")
		if not label then
			continue
		end
		local tile = button.Parent
		table.insert(priced, { Offer = offer, Label = label, Save = button:FindFirstChild("Save"), Bonus = tile and tile:FindFirstChild("Bonus") })
		-- Its tile's tag (POPULAR / BEST VALUE) comes from the config.
		local tag = tile and tile:FindFirstChild("Tag")
		if tag and tag:FindFirstChild("Label") then
			tag.Visible = offer.Tag ~= nil
			if offer.Tag then
				tag.Label.Text = offer.Tag
			end
		end
	end
	local function show()
		for _, entry in priced do
			local offer = entry.Offer
			local isPass = offer.PassId ~= nil
			local id = if isPass then offer.PassId else offer.ProductId
			local price = self.MonetizationController:PriceText(if isPass then "GamePass" else "Product", id, offer.DisplayPrice)
			entry.Label.Text = `{robuxGlyph} {price}`
			-- Bundles wear a "SAVE 25%" tag.
			if entry.Save and entry.Save:FindFirstChild("Label") then
				local save = self.Config.LiveSave(offer, priceOf)
				entry.Save.Visible = save ~= nil
				if save then
					entry.Save.Label.Text = `SAVE {save}%`
				end
			end
			-- Scaling packs show how much more they give per Robux than the cheapest ("+80% MORE!").
			if entry.Bonus and entry.Bonus:IsA("TextLabel") then
				local bonus = self.Config.LiveBonus(offer, priceOf)
				entry.Bonus.Visible = bonus ~= nil
				entry.Bonus.Text = `+{bonus or 0}% MORE!`
			end
		end
	end
	self.MonetizationController.PriceChanged:Connect(show)
	show()
end

-- Packs that scale with you (Cash, Fruits, Health) show what they'd give you right now ("+$4.2M"), kept up to date
-- while the shop is open: the same sum the server pays (shopConfig.ScaledAmount).
function ShopController:liveAmounts(offers: ScrollingFrame)
	local player = Players.LocalPlayer
	local panel = offers.Parent :: GuiObject
	local tiles = {}
	for _, button in offers:GetDescendants() do
		local offer = self.Config.Offers[button:GetAttribute("OfferId") or ""]
		local amount = offer and offer.Grant and button.Parent and button.Parent:FindFirstChild("Amount")
		if amount and amount:IsA("TextLabel") and (offer.Grant.Type == "Cash" or offer.Grant.Type == "Fruits" or offer.Grant.Type == "Health") then
			table.insert(tiles, { Label = amount, Grant = offer.Grant })
		end
	end
	task.spawn(function()
		while panel.Parent do
			if panel.Visible then
				local cps = player:GetAttribute("CashPerSecond") or 0
				local fruits = treesConfig.GetLevel(player:GetAttribute("TreeLevel") or 1).Amount
				-- From their Health upgrades only (bought health doesn't compound), like the server.
				local baseHealth = statUpgradeConfig.GetHealth(self.DataController:GetValue(statUpgradeConfig.Stats.Health.DataKey))
				for _, tile in tiles do
					local value = self.Config.ScaledAmount(tile.Grant, cps, fruits, baseHealth)
					tile.Label.Text = if tile.Grant.Type == "Cash" then `+${NumberShortner(value)}` else `+{NumberShortner(value)}`
				end
			end
			task.wait(1)
		end
	end)
end

-- The Starter Pack card shows only while it's on offer to you (your first days, until bought), with a countdown on
-- its ONE TIME badge; gone for good after.
function ShopController:watchStarterPack(offers: ScrollingFrame)
	local card = offers:FindFirstChild("StarterPack")
	if not card then
		return
	end
	local offer = card:FindFirstChild("Offer")
	local badge = offer and offer:FindFirstChild("Limited")
	local badgeLabel = badge and badge:FindFirstChild("Label")
	local state: { Available: boolean?, EndsAt: number? } = { Available = false }
	local function refresh()
		local ok, result = self.ShopService:GetStarterPack():await()
		if ok and typeof(result) == "table" then
			state = result
		end
		card.Visible = state.Available == true
		self.StarterAvailable = state.Available == true
	end
	refresh()
	self.ShopService.Purchased:Connect(function(offerId: string)
		if offerId == "StarterPack" then
			refresh()
		end
	end)
	task.spawn(function()
		while card.Parent do
			if state.Available and badgeLabel then
				local left = math.max((state.EndsAt or 0) - workspace:GetServerTimeNow(), 0)
				if left <= 0 then
					card.Visible = false
				end
				local days, hours, minutes = left // 86400, (left % 86400) // 3600, (left % 3600) // 60
				badgeLabel.Text = if days >= 1 then `ENDS {days}d {hours}h` else string.format("ENDS %d:%02d", hours, minutes)
			end
			task.wait(1)
		end
	end)
end

-- A slot's Icon (made in Studio; made here in the same spot if it's missing), with the old 3D preview hidden.
local function slotIcon(slot: GuiObject): ImageLabel
	local preview = slot:FindFirstChild("PetPreview")
	if preview then
		preview.Visible = false
	end
	local icon = slot:FindFirstChild("Icon") :: ImageLabel?
	if not icon then
		local made = Instance.new("ImageLabel")
		made.Name = "Icon"
		made.BackgroundTransparency = 1
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.Size = UDim2.fromScale(0.86, 0.86)
		made.ScaleType = Enum.ScaleType.Fit
		made.ZIndex = 9
		made.Parent = slot
		icon = made
	end
	return icon :: ImageLabel
end

-- The limited egg's card (Offers.Eggs.Offer, made in Studio): its egg's picture (EggArt), and each animal it can
-- hatch with its chance (shopConfig.DullahanEgg), shown as its picture (Pet<n>.Icon).
function ShopController:fillEggCard(offers: ScrollingFrame)
	local card = offers:FindFirstChild("Eggs")
	local offer = card and card:FindFirstChild("Offer")
	if not offer then
		return
	end
	local egg = shopConfig.DullahanEgg
	local tip = offer:FindFirstChild("Tooltip")
	if tip then
		tip.Visible = false -- until a slot is hovered (hookSlotHover)
	end
	local art = offer:FindFirstChild("EggArt")
	if art and eggIcons[egg.EggId] then
		art.Image = eggIcons[egg.EggId]
	end
	for index, entry in egg.Odds do
		local slot = offer:FindFirstChild(`Pet{index}`)
		if not slot then
			continue
		end
		-- (Its chance is the player's true one for their next egg, which the pity changes: EggOddsController.)
		-- Its picture (animalIconsConfig) in the slot's Icon.
		local icon = slotIcon(slot)
		icon.Image = animalIcons[entry.Animal] or ""
		table.insert(self.SlotIcons, icon)
		self:hookSlotHover(offer, slot, entry.Animal)
	end
	self:wobbleIcons(offers)
end

-- The animal pictures sway gently from side to side, out of step with each other (shopConfig.SlotIconWobble).
function ShopController:wobbleIcons(offers: ScrollingFrame)
	local settings = shopConfig.SlotIconWobble
	local panel = offers.Parent :: GuiObject
	RunService.RenderStepped:Connect(function()
		if not panel.Visible then
			return
		end
		local now = os.clock()
		for index, icon in self.SlotIcons do
			icon.Rotation = math.sin(now * settings.Speed + index * 1.3) * settings.Angle
			-- Its outlines are exact copies of where it is right now (sway, pop, press), so they never drift off it.
			local iconScale = icon:FindFirstChildOfClass("UIScale")
			for _, name in { "Highlight", "BlackOutline" } do
				local outline = icon.Parent and icon.Parent:FindFirstChild(name)
				if outline then
					outline.AnchorPoint = icon.AnchorPoint
					outline.Position = icon.Position
					outline.Size = icon.Size
					outline.Rotation = icon.Rotation
					local outlineScale = outline:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", outline)
					outlineScale.Scale = if iconScale then iconScale.Scale else 1
				end
			end
		end
	end)
end

-- A card's big picture (the egg, the Starter Pack's chest) floating up and down (its shadow shrinking as it rises)
-- and now and then shaking, with its corner twinkles (Offer.BigSparkles) pulsing, while the shop is open
-- (shopConfig.EggFloat / BigSparkles).
function ShopController:floatEgg(offers: ScrollingFrame, cardName: string?, artName: string?, shadowName: string?)
	local card = offers:FindFirstChild(cardName or "Eggs")
	local offer = card and card:FindFirstChild("Offer")
	local egg = offer and offer:FindFirstChild(artName or "EggArt")
	if not egg then
		return
	end
	local settings = shopConfig.EggFloat
	local shadow = offer:FindFirstChild(shadowName or "EggShadow")
	local panel = offers.Parent :: GuiObject
	local eggRest, shadowSize = egg.Position, shadow and shadow.Size
	local random = Random.new()
	-- The big corner twinkles (shopConfig.BigSparkles), each starting at a different point of its pulse.
	local twinkle = shopConfig.BigSparkles
	local bigSparkles = {}
	local folder = offer:FindFirstChild("BigSparkles")
	for index, sparkle in if folder then folder:GetChildren() else {} do
		if sparkle:IsA("GuiObject") then
			table.insert(bigSparkles, { Gui = sparkle, Size = sparkle.Size, Phase = index * 0.37 })
		end
	end
	local nextShake = os.clock() + random:NextNumber(settings.ShakeEvery.Min, settings.ShakeEvery.Max)
	local shakeStart = -math.huge
	RunService.RenderStepped:Connect(function()
		if not panel.Visible then
			return
		end
		local now = os.clock()
		-- 0 at the bottom of the bob, 1 at the top.
		local up = (math.sin(now * math.pi * 2 / settings.Period) + 1) / 2
		egg.Position = eggRest - UDim2.fromScale(0, settings.Height * up)
		if shadow then
			local shrink = 1 - 0.12 * up
			shadow.Size = UDim2.fromScale(shadowSize.X.Scale * shrink, shadowSize.Y.Scale * shrink)
			shadow.ImageTransparency = 0.55 + 0.15 * up
		end
		if now >= nextShake then
			shakeStart = now
			nextShake = now + settings.ShakeTime + random:NextNumber(settings.ShakeEvery.Min, settings.ShakeEvery.Max)
		end
		for _, sparkle in bigSparkles do
			-- 0 at its smallest, 1 at full size.
			local pulse = (math.sin((now / twinkle.Period + sparkle.Phase) * math.pi * 2) + 1) / 2
			local size = twinkle.MinScale + (1 - twinkle.MinScale) * pulse
			sparkle.Gui.Size = UDim2.fromScale(sparkle.Size.X.Scale * size, sparkle.Size.Y.Scale * size)
			sparkle.Gui.Rotation = (pulse - 0.5) * twinkle.Spin
			sparkle.Gui.ImageTransparency = twinkle.MinAlpha * (1 - pulse)
		end
		local t = (now - shakeStart) / settings.ShakeTime
		if t < 1 then
			-- Side to side, Shakes times, dying down.
			egg.Rotation = math.sin(t * math.pi * 2 * settings.Shakes) * settings.ShakeAngle * (1 - t)
		else
			egg.Rotation = 0
		end
	end)
end

-- Hovering (or tapping) an animal's slot: only its picture pops up, and the Tooltip shows what it is
-- (shopConfig.EggSlotHover).
function ShopController:hookSlotHover(offer: GuiObject, slot: GuiObject, animalId: string)
	local settings = shopConfig.EggSlotHover
	local tip = offer:FindFirstChild("Tooltip")
	local preview = slot:FindFirstChild("Icon")
	local animal = animalsConfig.Animals[animalId]
	if not tip or not preview or not animal then
		return
	end
	local scale = preview:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = preview
	local rest, restZ = preview.Position, preview.ZIndex
	local info = TweenInfo.new(settings.Time, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local fade = TweenInfo.new(settings.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local token = 0
	-- The silhouettes laid just behind it (made in Studio): its black outline (BlackOutline, always shown) and a wider
	-- white one (Highlight) that only shows while hovered, as a white ring round the black. They copy its position,
	-- size, sway and scale every frame (wobbleIcons), so here they only change layer and fade.
	local followers = {}
	for _, name in { "Highlight", "BlackOutline" } do
		local gui = slot:FindFirstChild(name) :: ImageLabel?
		if gui then
			table.insert(followers, { Gui = gui, Z = gui.ZIndex, Hover = name == "Highlight" })
			if name == "Highlight" then
				gui.ImageTransparency = 1
			end
		end
	end

	-- With a mouse: the tooltip sits just below and to the left of the cursor (x, y in screen pixels).
	-- Mouse events count from the very top of the screen; a ScreenGui that keeps clear of the top bar measures its
	-- frames from below it, so take the bar's height off.
	local screen = offer:FindFirstAncestorOfClass("ScreenGui")
	local function followMouse(x: number, y: number)
		local gap = settings.CursorGap
		local inset = if screen and not screen.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero
		tip.AnchorPoint = Vector2.new(1, 0)
		tip.Position = UDim2.fromOffset(
			x - inset.X - offer.AbsolutePosition.X - gap,
			y - inset.Y - offer.AbsolutePosition.Y + gap
		)
	end

	local function show()
		token += 1
		self.HoveredSlot = slot
		TweenService:Create(scale, info, { Scale = settings.Scale }):Play()
		TweenService:Create(preview, info, { Position = rest - UDim2.fromScale(0, settings.Lift) }):Play()
		preview.ZIndex = 20
		for _, follower in followers do
			-- Behind it, the same order as at rest (white ring under the black outline under the picture).
			follower.Gui.ZIndex = 20 - (restZ - follower.Z)
			if follower.Hover then
				TweenService:Create(follower.Gui, fade, { ImageTransparency = 0 }):Play()
			end
		end
		tip.AnimalName.Text = animal.Name
		tip.Rarity.Text = animal.Rarity
		tip.Rarity.TextColor3 = rarityColors[animal.Rarity] or rarityColors.Common
		tip.Income.Text = animalsConfig.IncomeText(animalsConfig.Income(animalId, 1, "Normal"))
		-- Beside the slot (not above, where the popped-up animal is): to its right, or its left for the last slot.
		-- (With a mouse it then follows the cursor instead: followMouse.)
		local left = slot.Position.X.Scale
		local right = left + slot.Size.X.Scale
		local middle = slot.Position.Y.Scale + slot.Size.Y.Scale / 2
		if right + tip.Size.X.Scale > 1 then
			tip.AnchorPoint = Vector2.new(1, 0.5)
			tip.Position = UDim2.fromScale(left - 0.008, middle)
		else
			tip.AnchorPoint = Vector2.new(0, 0.5)
			tip.Position = UDim2.fromScale(right + 0.008, middle)
		end
		tip.Visible = true
	end
	local function hide()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
		TweenService:Create(preview, info, { Position = rest }):Play()
		preview.ZIndex = restZ
		for _, follower in followers do
			follower.Gui.ZIndex = follower.Z
			if follower.Hover then
				TweenService:Create(follower.Gui, fade, { ImageTransparency = 1 }):Play()
			end
		end
		if self.HoveredSlot == slot then
			self.HoveredSlot = nil
			tip.Visible = false
		end
	end

	slot.MouseEnter:Connect(function(x: number, y: number)
		show()
		followMouse(x, y)
	end)
	slot.MouseMoved:Connect(function(x: number, y: number)
		if self.HoveredSlot == slot then
			followMouse(x, y)
		end
	end)
	slot.MouseLeave:Connect(hide)

	-- A click (or tap) squashes it down and springs it back up like a pressed button, with the UI click.
	local squash = TweenInfo.new(settings.PressTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local spring = TweenInfo.new(settings.ReleaseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local function press()
		for _, each in { scale } do -- (its outlines copy its scale every frame)
			local down = TweenService:Create(each, squash, { Scale = settings.Scale * settings.PressSquash })
			down.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed and self.HoveredSlot == slot then
					TweenService:Create(each, spring, { Scale = settings.Scale }):Play()
				end
			end)
			down:Play()
		end
		local click = SoundService:FindFirstChild("src")
		click = click and click:FindFirstChild("Sfx")
		click = click and click:FindFirstChild("UI")
		click = click and click:FindFirstChild("Click")
		if click and click:IsA("Sound") then
			local sound = click:Clone()
			sound.PlaybackSpeed = Random.new():NextNumber(0.95, 1.1)
			sound.Parent = SoundService
			sound:Play()
			sound.Ended:Once(function()
				sound:Destroy()
			end)
		end
	end

	slot.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if self.HoveredSlot == slot then
				press()
			end
		elseif input.UserInputType == Enum.UserInputType.Touch then
			show()
			press()
			local mine = token
			task.delay(settings.TapTime, function()
				if token == mine then
					hide()
				end
			end)
		end
	end)
end

-- Twinkles floating up around a card's big picture (Offer.EggSparkles / ChestSparkles) while the shop is open: each
-- pops in, drifts up with a little sway and spin, and fades out (shopConfig.EggSparkles).
function ShopController:runEggSparkles(offers: ScrollingFrame, cardName: string?, areaName: string?)
	local card = offers:FindFirstChild(cardName or "Eggs")
	local area = card and card:FindFirstChild(areaName or "EggSparkles", true)
	if not area then
		return
	end
	local settings = shopConfig.EggSparkles
	local panel = offers.Parent
	local random = Random.new()
	task.spawn(function()
		while area.Parent do
			task.wait(1 / settings.Rate)
			if not (panel :: GuiObject).Visible then
				continue
			end
			local life = random:NextNumber(settings.Life.Min, settings.Life.Max)
			local size = random:NextNumber(settings.Size.Min, settings.Size.Max)
			local x, y = random:NextNumber(0.05, 0.95), random:NextNumber(0.25, 0.95)
			local sparkle = Instance.new("ImageLabel")
			sparkle.Name = "Sparkle"
			sparkle.BackgroundTransparency = 1
			sparkle.Image = settings.Image
			sparkle.ImageColor3 = settings.Colors[random:NextInteger(1, #settings.Colors)]
			sparkle.AnchorPoint = Vector2.new(0.5, 0.5)
			sparkle.SizeConstraint = Enum.SizeConstraint.RelativeXX
			sparkle.Size = UDim2.fromScale(0, 0)
			sparkle.Position = UDim2.fromScale(x, y)
			sparkle.Rotation = random:NextNumber(-30, 30)
			sparkle.ZIndex = area.ZIndex
			sparkle.Parent = area
			local rise = random:NextNumber(settings.Rise.Min, settings.Rise.Max)
			local sway = random:NextNumber(-0.06, 0.06)
			TweenService:Create(sparkle, TweenInfo.new(life * 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(size, size),
			}):Play()
			TweenService:Create(sparkle, TweenInfo.new(life, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = UDim2.fromScale(x + sway, y - rise),
				Rotation = sparkle.Rotation + random:NextNumber(-90, 90),
			}):Play()
			TweenService:Create(sparkle, TweenInfo.new(life * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.6), {
				ImageTransparency = 1,
				Size = UDim2.fromScale(size * 0.4, size * 0.4),
			}):Play()
			task.delay(life + 0.05, function()
				sparkle:Destroy()
			end)
		end
	end)
end

-- LifeCycle
function ShopController:KnitInit()
	self.PanelController = knit.GetController("PanelController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.DataController = knit.GetController("DataController")
	self.NotificationController = knit.GetController("NotificationController")
	self.ShopService = knit.GetService("ShopService")
end

function ShopController:KnitStart()
	self.ShopService.Notify:Connect(function(notificationData)
		if typeof(notificationData) == "table" then
			self.NotificationController:Push(notificationData)
		end
	end)
	task.spawn(function()
		local offers = self:getOffers()
		self:fitCanvas(offers)
		self:loadPrices(offers)
		self:fillEggCard(offers)
		self:liveAmounts(offers)
		self:watchStarterPack(offers)
		self:runEggSparkles(offers)
		self:floatEgg(offers)
		-- The Starter Pack: its chest floats and sparkles the same way, and its items sway and pop.
		self:runEggSparkles(offers, "StarterPack", "ChestSparkles")
		self:floatEgg(offers, "StarterPack", "ChestArt", "ChestShadow")
		self:animateStarterItems(offers)
		self:animateCurrencyTiles(offers)
		self:clickAgainToBuy(offers)
		self:scrollToTopOnOpen(offers)
	end)
end

-- Every time the shop opens it starts at the top (a shortcut to a section, OpenSection, scrolls on from there).
function ShopController:scrollToTopOnOpen(offers: ScrollingFrame)
	self.PanelController.PanelStateChanged:Connect(function(state)
		if state.PanelName == self.PanelName and state.Visible then
			if self.ScrollTween then
				self.ScrollTween:Cancel()
			end
			offers.CanvasPosition = Vector2.zero
		end
	end)
end

-- The Health, Fruits and Cash tiles' pictures (Tile.Art, with its drop shadow Tile.ArtShadow): they sway gently out
-- of step, pop up while hovered, and squash with the UI click when pressed (shopConfig.EggSlotHover / SlotIconWobble).
function ShopController:animateCurrencyTiles(offers: ScrollingFrame)
	local settings = shopConfig.EggSlotHover
	local wobble = shopConfig.SlotIconWobble
	local pop = TweenInfo.new(settings.Time, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local squash = TweenInfo.new(settings.PressTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local spring = TweenInfo.new(settings.ReleaseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local panel = offers.Parent :: GuiObject
	local swaying = {}
	for _, sectionName in { "Health", "Fruits", "Cash" } do
		local section = offers:FindFirstChild(sectionName)
		for index = 1, 5 do
			local tile = section and section:FindFirstChild(sectionName .. index)
			local art = tile and tile:FindFirstChild("Art")
			if not art then
				continue
			end
			local shadow = tile:FindFirstChild("ArtShadow")
			local parts = { art }
			if shadow then
				table.insert(parts, shadow)
			end
			local scales, rests = {}, {}
			for _, part in parts do
				local scale = part:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
				scale.Parent = part
				table.insert(scales, scale)
				rests[part] = part.Position
			end
			table.insert(swaying, { Parts = parts, Phase = #swaying * 1.1 })
			local hovered = false
			local function setScale(info: TweenInfo, value: number)
				for _, scale in scales do
					TweenService:Create(scale, info, { Scale = value }):Play()
				end
			end
			tile.MouseEnter:Connect(function()
				hovered = true
				setScale(pop, settings.Scale)
				for part, rest in rests do
					TweenService:Create(part, pop, { Position = rest - UDim2.fromScale(0, settings.Lift) }):Play()
				end
			end)
			tile.MouseLeave:Connect(function()
				hovered = false
				setScale(pop, 1)
				for part, rest in rests do
					TweenService:Create(part, pop, { Position = rest }):Play()
				end
			end)
			-- Pressed anywhere on the tile: its picture pops in and back out.
			local lastPress = -math.huge
			local function press()
				if os.clock() - lastPress < settings.PressTime then
					return -- the same press, heard by both the tile and its Buy button
				end
				lastPress = os.clock()
				local target = if hovered then settings.Scale else 1
				for _, scale in scales do
					local down = TweenService:Create(scale, squash, { Scale = target * settings.PressSquash })
					down.Completed:Once(function(state)
						if state == Enum.PlaybackState.Completed then
							TweenService:Create(scale, spring, { Scale = if hovered then settings.Scale else 1 }):Play()
						end
					end)
					down:Play()
				end
			end
			tile.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					press()
				end
			end)
			-- The Buy button swallows its own clicks and taps, so the tile never hears those.
			local buy = tile:FindFirstChild("Buy")
			if buy and buy:IsA("GuiButton") then
				buy.MouseButton1Down:Connect(press)
			end
		end
	end
	RunService.RenderStepped:Connect(function()
		if not panel.Visible then
			return
		end
		local now = os.clock()
		for _, entry in swaying do
			local angle = math.sin(now * wobble.Speed + entry.Phase) * wobble.Angle
			for _, part in entry.Parts do
				part.Rotation = angle
			end
		end
	end)
end

-- Click again to buy (shopConfig.ClickAgain): the first tap on a Cash, Fruits or Health tile (not its price button)
-- highlights it and pops the "CLICK AGAIN TO BUY!" badge just above where you tapped; a second tap on that tile buys
-- it (the badge is a Frame, so taps on it go through to the tile). The badge pops in when it shows and out when it
-- hides, and it lives on the shop panel (not in the scrolling list), so it's never cut off at the edges.
function ShopController:clickAgainToBuy(offers: ScrollingFrame)
	local settings = shopConfig.ClickAgain
	local panel = offers.Parent :: GuiObject
	local badge = panel:FindFirstChild("ClickAgain") :: GuiObject?
	if not badge then
		warn("[ShopController] Panels.Shop.ClickAgain is missing")
		return
	end
	badge.Visible = false
	badge.AnchorPoint = Vector2.new(0.5, 1) -- its bottom (the pointer) sits on the tap
	local badgeScale = badge:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	badgeScale.Parent = badge
	local popIn = TweenInfo.new(settings.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local popOut = TweenInfo.new(settings.PopTime * 0.8, Enum.EasingStyle.Back, Enum.EasingDirection.In)

	local armed: { Tile: GuiObject, OfferId: string, Stroke: UIStroke?, Color: Color3?, Thickness: number? }? = nil
	local token = 0 -- each show and hide, so a late pop-out never hides a newer badge

	local function hideBadge()
		token += 1
		local myToken = token
		local out = TweenService:Create(badgeScale, popOut, { Scale = 0 })
		out.Completed:Once(function()
			if token == myToken then
				badge.Visible = false
			end
		end)
		out:Play()
	end

	local function disarm(quiet: boolean?)
		local current = armed
		if not current then
			return
		end
		armed = nil
		if current.Stroke then
			current.Stroke.Color = current.Color :: Color3
			current.Stroke.Thickness = current.Thickness :: number
		end
		if quiet then
			token += 1
			badge.Visible = false
		else
			hideBadge()
		end
	end

	local function buy(offerId: string)
		disarm()
		self:Buy(offerId)
	end

	-- Where a tap is, in the same pixels as the panel's frames: the tap's own position (playtested: it lines up with
	-- the frames, mouse and touch alike; the mouse's screen location is a top bar off from them in this ScreenGui).
	-- Just in case a device reports it a top bar off, it must land on the tile it tapped.
	local function tapPoint(input: InputObject, tile: GuiObject): Vector2
		local raw = Vector2.new(input.Position.X, input.Position.Y)
		local inset = GuiService:GetGuiInset()
		local topLeft, bottomRight = tile.AbsolutePosition, tile.AbsolutePosition + tile.AbsoluteSize
		for _, point in { raw, raw - inset, raw + inset } do
			if point.X >= topLeft.X and point.X <= bottomRight.X and point.Y >= topLeft.Y and point.Y <= bottomRight.Y then
				return point
			end
		end
		return raw
	end

	-- The badge just above the tap (GUI pixels), as big as BadgeSize of a small tile (ref), kept on the panel.
	local function showBadge(at: Vector2, ref: GuiObject)
		local panelPos, panelSize = panel.AbsolutePosition, panel.AbsoluteSize
		if panelSize.X <= 0 or panelSize.Y <= 0 then
			return
		end
		local width = ref.AbsoluteSize.X * settings.BadgeSize.X
		local height = ref.AbsoluteSize.Y * settings.BadgeSize.Y
		-- How far the pointer hangs below the badge (its PointerClip, sized off the badge's height), so its tip, not
		-- the badge's edge, ends BadgeGap above the cursor.
		local clip = badge:FindFirstChild("PointerClip") :: GuiObject?
		local hang = if clip then clip.Size.Y.Scale * height else 0
		local x = math.clamp(at.X - panelPos.X, width / 2, panelSize.X - width / 2)
		local y = math.max(at.Y - panelPos.Y - settings.BadgeGap * height - hang, height)
		badge.Size = UDim2.fromScale(width / panelSize.X, height / panelSize.Y)
		badge.Position = UDim2.fromScale(x / panelSize.X, y / panelSize.Y)
		token += 1
		badge.Visible = true
		badgeScale.Scale = 0
		TweenService:Create(badgeScale, popIn, { Scale = 1 }):Play()
	end

	local function arm(tile: GuiObject, offerId: string, at: Vector2, ref: GuiObject)
		disarm(true)
		-- Its outline: on the card itself, or on the frame inside it that draws the card (the Starter Pack's Offer).
		local stroke = tile:FindFirstChildOfClass("UIStroke")
		if not stroke then
			for _, child in tile:GetChildren() do
				local inner = child:IsA("GuiObject") and child:FindFirstChildOfClass("UIStroke")
				if inner then
					stroke = inner
					break
				end
			end
		end
		local current = {
			Tile = tile,
			OfferId = offerId,
			Stroke = stroke,
			Color = stroke and stroke.Color,
			Thickness = stroke and stroke.Thickness,
		}
		armed = current
		if stroke then
			stroke.Color = settings.HighlightColor
			stroke.Thickness *= settings.HighlightThickness
		end
		showBadge(at, ref)
		task.delay(settings.Timeout, function()
			if armed == current then
				disarm()
			end
		end)
	end

	-- Every card with exactly one price button (an OfferId'd button): a whole card in the list (Fast Pick, the
	-- Starter Pack), or each tile in a row of them (Cash, Fruits, Health, the pass row). A card with several (the Lava
	-- Egg's) is skipped.
	local function priceButtons(root: Instance): { GuiButton }
		local found = {}
		for _, item in root:GetDescendants() do
			if item:IsA("GuiButton") and typeof(item:GetAttribute("OfferId")) == "string" then
				table.insert(found, item)
			end
		end
		return found
	end
	local cards: { { Tile: GuiObject, Button: GuiButton } } = {}
	for _, child in offers:GetChildren() do
		if not child:IsA("GuiObject") or table.find(settings.Skip, child.Name) then
			continue
		end
		local buttons = priceButtons(child)
		if #buttons == 1 then
			table.insert(cards, { Tile = child, Button = buttons[1] })
		elseif #buttons > 1 then
			for _, tile in child:GetChildren() do
				local inner = tile:IsA("GuiObject") and priceButtons(tile) or {}
				if #inner == 1 then
					table.insert(cards, { Tile = tile, Button = inner[1] })
				end
			end
		end
	end
	-- The badge is the same size everywhere: BadgeSize of a small tile.
	local ref = offers:FindFirstChild(settings.SizeTile, true) :: GuiObject?

	for _, card in cards do
		local tile, buyButton = card.Tile, card.Button
		local offerId = buyButton:GetAttribute("OfferId") :: string
		local tileRef = ref or tile
		do
			-- A tap: pressed and let go quickly without dragging (a scroll isn't a tap).
			local downAt, downPos = nil, nil
			tile.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					downAt, downPos = os.clock(), input.Position
				end
			end)
			tile.InputEnded:Connect(function(input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				local wasDown, wasAt = downAt, downPos
				downAt, downPos = nil, nil
				if not wasDown or os.clock() - wasDown > settings.TapTime then
					return
				end
				if wasAt and (input.Position - wasAt).Magnitude > settings.TapMove then
					return
				end
				if armed and armed.Tile == tile then
					buy(offerId)
				else
					arm(tile, offerId, tapPoint(input, tile), tileRef)
				end
			end)
			-- The price button buys straight away (its own Action); the badge goes with it.
			buyButton.Activated:Connect(function()
				disarm()
			end)
		end
	end

	-- Scrolling moves the tiles out from under it, and closing the shop ends it.
	offers:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		disarm()
	end)
	self.PanelController.PanelStateChanged:Connect(function(state)
		if state.PanelName == self.PanelName and not state.Visible then
			disarm(true)
		end
	end)
end

-- What a Starter Pack item's tooltip says, by what it is (a shopConfig Grant item): a title, a coloured middle line
-- and a bottom line. Cash: its amount; an animal: its mutation and rarity, and what it earns; a weapon: its rarity and
-- damage; the x2 Fruit boost: how long, and what it does.
local function starterItemLines(grant): { Title: string, Middle: string, MiddleColor: Color3, Bottom: string, BottomColor: Color3 }?
	local white, green, gold = Color3.new(1, 1, 1), Color3.fromRGB(110, 255, 90), Color3.fromRGB(255, 215, 60)
	if grant.Type == "Cash" then
		return { Title = `${NumberShortner(grant.Amount)} Cash`, Middle = "Instant!", MiddleColor = gold, Bottom = "Spend it on upgrades", BottomColor = green }
	elseif grant.Type == "Animal" then
		local animal = animalsConfig.Animals[grant.Animal]
		if not animal then
			return nil
		end
		local mutation = grant.Mutation or "Normal"
		local mutationInfo = animalsConfig.Mutations[mutation]
		local name = animalsConfig.DisplayName(grant.Animal, mutation)
		-- Each word in its own colour (rich text): the mutation in its colour, the rarity in its.
		local rarityColor = rarityColors[animal.Rarity] or white
		local rarityText = `<font color="#{rarityColor:ToHex()}">{animal.Rarity}</font>`
		return {
			Title = name,
			Middle = if mutationInfo and mutation ~= "Normal"
				then `<font color="#{mutationInfo.Color:ToHex()}">{mutation}</font> {rarityText}`
				else rarityText,
			MiddleColor = white,
			Bottom = animalsConfig.IncomeText(animalsConfig.Income(grant.Animal, 1, mutation)),
			BottomColor = green,
		}
	elseif grant.Type == "Weapon" then
		local weapon = weaponsConfig.Get(grant.Weapon)
		if not weapon then
			return nil
		end
		return {
			Title = weapon.Name,
			Middle = weapon.Rarity,
			MiddleColor = rarityColors[weapon.Rarity] or white,
			Bottom = `{NumberShortner(weapon.Damage)} Damage`,
			BottomColor = Color3.fromRGB(255, 110, 90),
		}
	elseif grant.Type == "FruitBoostLevel" then
		local multiplier = treesConfig.FruitBoostMultiplier(grant.Level)
		return {
			Title = `x{multiplier} Fruits`,
			Middle = "Forever",
			MiddleColor = gold,
			Bottom = `{multiplier}x fruit from watering`,
			BottomColor = green,
		}
	elseif grant.Type == "FruitBoost" then
		return {
			Title = "x2 Fruits",
			Middle = `{math.floor(grant.Seconds / 60)} minutes`,
			MiddleColor = gold,
			Bottom = "Double fruit from watering",
			BottomColor = green,
		}
	end
	return nil
end

-- The Starter Pack's items (Offer.Item<n>.Icon): they sway with the egg card's animals (wobbleIcons), pop up while
-- hovered and squash with a click when pressed (shopConfig.EggSlotHover), just for fun.
function ShopController:animateStarterItems(offers: ScrollingFrame)
	local card = offers:FindFirstChild("StarterPack")
	local offer = card and card:FindFirstChild("Offer")
	if not offer then
		return
	end
	local settings = shopConfig.EggSlotHover
	local pop = TweenInfo.new(settings.Time, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local squash = TweenInfo.new(settings.PressTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local spring = TweenInfo.new(settings.ReleaseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local tip = offer:FindFirstChild("Tooltip")
	if tip then
		tip.Visible = false
	end
	local pack = shopConfig.Offers.StarterPack
	local grants = pack and pack.Grant and pack.Grant.Items or {}
	local screen = offer:FindFirstAncestorOfClass("ScreenGui")
	local hoveredSlot = nil
	local tapToken = 0
	for _, slot in offer:GetChildren() do
		local icon = slot:IsA("GuiObject") and slot.Name:match("^Item%d") and slot:FindFirstChild("Icon")
		if not icon then
			continue
		end
		-- Item<n> shows the pack's n-th item: its tooltip says what that is.
		local grant = grants[tonumber(slot.Name:match("%d+"))]
		local lines = grant and starterItemLines(grant)
		table.insert(self.SlotIcons, icon)
		local scale = icon:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = icon
		local rest = icon.Position
		local hovered = false
		local function show()
			hovered = true
			hoveredSlot = slot
			TweenService:Create(scale, pop, { Scale = settings.Scale }):Play()
			TweenService:Create(icon, pop, { Position = rest - UDim2.fromScale(0, settings.Lift) }):Play()
			if tip and lines then
				tip.AnimalName.Text = lines.Title
				tip.Rarity.RichText = true
				tip.Rarity.Text = lines.Middle
				tip.Rarity.TextColor3 = lines.MiddleColor
				tip.Income.Text = lines.Bottom
				tip.Income.TextColor3 = lines.BottomColor
				-- Beside the slot (taps); a mouse then moves it next to the cursor (followMouse).
				local right = slot.Position.X.Scale + slot.Size.X.Scale
				local middle = slot.Position.Y.Scale + slot.Size.Y.Scale / 2
				if right + tip.Size.X.Scale > 1 then
					tip.AnchorPoint = Vector2.new(1, 0.5)
					tip.Position = UDim2.fromScale(slot.Position.X.Scale - 0.008, middle)
				else
					tip.AnchorPoint = Vector2.new(0, 0.5)
					tip.Position = UDim2.fromScale(right + 0.008, middle)
				end
				tip.Visible = true
			end
		end
		local function hide()
			hovered = false
			TweenService:Create(scale, pop, { Scale = 1 }):Play()
			TweenService:Create(icon, pop, { Position = rest }):Play()
			if hoveredSlot == slot then
				hoveredSlot = nil
				if tip then
					tip.Visible = false
				end
			end
		end
		-- With a mouse: the tooltip sits just below and to the left of the cursor, like the egg card's.
		local function followMouse(x: number, y: number)
			if not tip then
				return
			end
			local inset = if screen and not screen.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero
			tip.AnchorPoint = Vector2.new(1, 0)
			tip.Position = UDim2.fromOffset(
				x - inset.X - offer.AbsolutePosition.X - settings.CursorGap,
				y - inset.Y - offer.AbsolutePosition.Y + settings.CursorGap
			)
		end
		local function press()
			local down = TweenService:Create(scale, squash, { Scale = settings.Scale * settings.PressSquash })
			down.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed then
					TweenService:Create(scale, spring, { Scale = if hovered then settings.Scale else 1 }):Play()
				end
			end)
			down:Play()
			local click = SoundService:FindFirstChild("src")
			click = click and click:FindFirstChild("Sfx")
			click = click and click:FindFirstChild("UI")
			click = click and click:FindFirstChild("Click")
			if click and click:IsA("Sound") then
				local sound = click:Clone()
				sound.PlaybackSpeed = Random.new():NextNumber(0.95, 1.1)
				sound.Parent = SoundService
				sound:Play()
				sound.Ended:Once(function()
					sound:Destroy()
				end)
			end
		end
		slot.MouseEnter:Connect(function(x: number, y: number)
			show()
			followMouse(x, y)
		end)
		slot.MouseMoved:Connect(function(x: number, y: number)
			if hoveredSlot == slot then
				followMouse(x, y)
			end
		end)
		slot.MouseLeave:Connect(hide)
		slot.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				press()
			elseif input.UserInputType == Enum.UserInputType.Touch then
				show()
				press()
				tapToken += 1
				local mine = tapToken
				task.delay(settings.TapTime, function()
					if tapToken == mine then
						hide()
					end
				end)
			end
		end)
	end
end

return ShopController
