-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local shopConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.shopConfig)
local scrollTweenInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tabTweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local sectionTopPadding = 6
local activeTabScale = 1.15
local activeTabColor = Color3.fromRGB(255, 210, 31)
local robuxGlyph = utf8.char(0xE002)

-->
local ShopController = knit.CreateController({
	Name = "ShopController",
	PanelName = "Shop",
	Config = shopConfig,
	ScrollTween = nil,
	ActiveTab = nil :: string?,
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

	local isPass = offer.PassId ~= nil
	local id = if isPass then offer.PassId else offer.ProductId
	if id == 0 then
		self.NotificationController:Push({
			Message = "This item is coming soon!",
			Color = Color3.new(1, 1, 1),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		})
		return
	end
	self.MonetizationController:promptPurchase(if isPass then "GamePass" else "Product", id)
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

-- The section being looked at: the last one whose title has scrolled to the top, or the last one once the list hits the bottom.
function ShopController:getCurrentSection(offers: ScrollingFrame, tabs: { GuiButton }): string?
	local maxY = math.max(offers.AbsoluteCanvasSize.Y - offers.AbsoluteWindowSize.Y, 0)
	if offers.CanvasPosition.Y >= maxY - 1 then
		return tabs[#tabs].Name
	end

	local current = tabs[1].Name
	for _, tab in tabs do
		local section = offers:FindFirstChild(tab.Name)
		if section then
			local top = self:getSectionTop(offers, section)
			if top.AbsolutePosition.Y - offers.AbsolutePosition.Y <= sectionTopPadding + 1 then
				current = tab.Name
			end
		end
	end
	return current
end

function ShopController:setActiveTab(tabs: { GuiButton }, sectionName: string?)
	if sectionName == self.ActiveTab then
		return
	end
	self.ActiveTab = sectionName

	for _, tab in tabs do
		local active = tab.Name == sectionName
		local scale = tab:FindFirstChildOfClass("UIScale")
		if not scale then
			scale = Instance.new("UIScale")
			scale.Parent = tab
		end
		TweenService:Create(scale, tabTweenInfo, { Scale = if active then activeTabScale else 1 }):Play()
		TweenService:Create(tab.Label, tabTweenInfo, { TextColor3 = if active then activeTabColor else Color3.new(1, 1, 1) }):Play()
	end
end

-- Highlights the tab for the section in view as the list scrolls.
function ShopController:bindTabs(offers: ScrollingFrame)
	local tabsFrame = offers.Parent:WaitForChild("Tabs")
	local tabs = {}
	for _, tab in tabsFrame:GetChildren() do
		if tab:IsA("GuiButton") then
			table.insert(tabs, tab)
		end
	end
	table.sort(tabs, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)

	local function refresh()
		self:setActiveTab(tabs, self:getCurrentSection(offers, tabs))
	end
	offers:GetPropertyChangedSignal("CanvasPosition"):Connect(refresh)
	offers:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(refresh)
	refresh()
end

-- Rows are aspect-locked, so the canvas follows the layout instead of a size baked at build time.
function ShopController:fitCanvas(offers: ScrollingFrame)
	local layout = offers:FindFirstChildOfClass("UIListLayout")
	local padding = offers:FindFirstChildOfClass("UIPadding")
	local function fit()
		local extra = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
		offers.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + extra)
	end
	fit()
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
end

-- Shows the real Robux price once the product/pass is set up, otherwise the config's DisplayPrice.
function ShopController:loadPrices(offers: ScrollingFrame)
	for _, button in offers:GetDescendants() do
		local offerId = button:GetAttribute("OfferId")
		local offer = offerId and self.Config.Offers[offerId]
		local label = offer and button:FindFirstChild("RobuxPrice")
		if not label then
			continue
		end

		label.Text = `{robuxGlyph} {NumberShortner(offer.DisplayPrice)}`
		local isPass = offer.PassId ~= nil
		local id = if isPass then offer.PassId else offer.ProductId
		if id ~= 0 then
			task.spawn(function()
				local info = self.MonetizationController:getMonetizationItemInfo(if isPass then "GamePass" else "Product", id)
				if info and info.PriceInRobux then
					label.Text = `{robuxGlyph} {NumberShortner(info.PriceInRobux)}`
				end
			end)
		end
	end
end

-- LifeCycle
function ShopController:KnitInit()
	self.PanelController = knit.GetController("PanelController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.NotificationController = knit.GetController("NotificationController")
end

function ShopController:KnitStart()
	task.spawn(function()
		local offers = self:getOffers()
		self:fitCanvas(offers)
		self:loadPrices(offers)
		self:bindTabs(offers)
	end)
end

return ShopController
