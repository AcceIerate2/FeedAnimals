-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local localHide = require(ReplicatedStorage.src.utility.localHide)
local AffordBadge = require(ReplicatedStorage.src.utility.affordBadge)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local plotConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotConfig)
local plotUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.plotUpgradeConfig)

-- Essentials
local player = Players.LocalPlayer
local robuxGlyph = utf8.char(0xE002)
local red = {
	Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
	Depth = Color3.fromRGB(140, 10, 20),
}
local othersTextScale = 1.5 -- how much bigger the level and animals are on other players' signs

-- Helper Functions
local function colorButton(button: GuiButton, gradient: ColorSequence, depth: Color3)
	button.Gradient.Color = gradient
	button.Depth3D.BackgroundColor3 = depth
	button.Depth3D.SquareTop.BackgroundColor3 = depth
end

-->
local PlotController = knit.CreateController({
	Name = "PlotController",
	Plot = nil,
	UpgradeConfig = plotUpgradeConfig,
	Signs = {}, -- [plot]: { Gui, Connections }
	SignCount = 0,
	RobuxPrices = {}, -- [productId]: PriceInRobux, fetched once
})

-- Public Methods
function PlotController:GetPlot(): Model?
	return self.Plot
end

function PlotController:RequestUpgrade()
	self.PlotService
		:UpgradePlot()
		:andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
		end)
		:catch(warn)
end

-- Buys the next level with Robux.
function PlotController:RequestRobuxUpgrade()
	local level = self.Plot and self.Plot:GetAttribute("PlotLevel") or 1
	local nextLevel = self.UpgradeConfig.Levels[level + 1]
	if not nextLevel then
		return
	end
	if not nextLevel.ProductId or nextLevel.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Robux Upgrades {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase("Product", nextLevel.ProductId)
end

-- Private Methods
function PlotController:updateOverhead()
	local overhead = self.Plot:WaitForChild("OverheadUI")
	local ui = overhead:WaitForChild("UI")
	local nameLabel = ui:WaitForChild("Name")
	nameLabel.Text = "Your Plot"
end

function PlotController:loadPlot()
	local success, plot = self.PlotService:GetPlot():await()
	assert(success, `[PlotController] Failed to fetch plot: {plot}`)

	-- A remote Instance can arrive as nil before the player's plot has streamed in.
	if not plot then
		local plots = workspace:WaitForChild("Plots", 15)
		assert(plots, "[PlotController] Plots folder did not replicate.")
		local deadline = os.clock() + 15
		repeat
			for _, candidate in ipairs(plots:GetChildren()) do
				if candidate:IsA("Model") and candidate:GetAttribute("OwnerUserId") == player.UserId then
					plot = candidate
					break
				end
			end
			if not plot then
				task.wait(0.1)
			end
		until plot or os.clock() >= deadline
	end

	assert(typeof(plot) == "Instance" and plot:IsA("Model"), "[PlotController] Assigned plot did not replicate.")
	self.Plot = plot
	self:updateOverhead()
end

-- Owned plots show their sign: your own with the buy buttons, other players' with just their level and
-- max animals in the middle. Signs on empty plots are hidden on this client.
function PlotController:refreshSign(plot: Model)
	local sign = self.Signs[plot]
	local gui = sign.Gui
	local ownerId = plot:GetAttribute("OwnerUserId")
	local isMine = ownerId == player.UserId
	gui.Enabled = ownerId ~= nil
	self:refreshVisibility(plot)
	if ownerId == nil then
		return
	end

	local level = plot:GetAttribute("PlotLevel") or 1
	local current = self.UpgradeConfig.GetLevel(level)
	local nextLevel = self.UpgradeConfig.Levels[level + 1]

	-- Animals allowed at this level out of the most any level allows.
	gui.Slots.Label.Text = `{current.MaxAnimals}/{self.UpgradeConfig.GetLevel(self.UpgradeConfig.MaxLevel).MaxAnimals}`
	self:layoutSign(sign, isMine)
	if not isMine then
		gui.Title.Text = `Lvl {level}`
		gui.Upgrade.Visible = false
		gui.Robux.Visible = false
		gui.MaxLevel.Visible = false
		return
	end

	gui.Title.Text = if nextLevel then `Lvl {level} ▶ Lvl {level + 1}` else `Lvl {level}`
	gui.Upgrade.Visible = nextLevel ~= nil
	gui.Robux.Visible = nextLevel ~= nil
	gui.MaxLevel.Visible = nextLevel == nil
	if nextLevel then
		gui.Upgrade.Label.Text = `${NumberShortner(nextLevel.Cost)}`
		self:setRobuxPrice(gui, nextLevel)
	end
	self:refreshMine()
end

-- On this client: the signs only show on plots someone has, the cash button only on your own plot
-- (plotConfig). Called again as plots stream in, so late parts get hidden too.
function PlotController:refreshVisibility(plot: Model)
	local ownerId = plot:GetAttribute("OwnerUserId")
	for _, name in plotConfig.OwnedOnly do
		local model = plot:FindFirstChild(name)
		if model then
			localHide.Set(model, ownerId == nil)
		end
	end
	for _, name in plotConfig.OwnerOnly do
		local model = plot:FindFirstChild(name)
		if model then
			localHide.Set(model, ownerId ~= player.UserId)
		end
	end
end

-- Your sign keeps the template's layout; others' have the level and animals moved to the middle of the face.
function PlotController:layoutSign(sign, isMine: boolean)
	local gui = sign.Gui
	local title, slots = gui.Title, gui.Slots
	local layout = sign.Layout
	title.Position = layout.Title
	slots.Position = layout.Slots
	local scale = if isMine or not gui.Adornee then 1 else othersTextScale
	layout.TitleScale.Scale = scale
	layout.SlotsScale.Scale = scale
	if scale == 1 then
		return
	end

	-- Both grow down from their top edge, so the gap between them grows with them too.
	local height = gui.Adornee.Size.Y * gui.PixelsPerStud
	local titleTop = layout.Title.Y.Offset
	local slotsOffset = (layout.Slots.Y.Offset - titleTop) * scale
	local groupHeight = slotsOffset + slots.Size.Y.Offset * scale
	local top = (height - groupHeight) / 2
	title.Position = UDim2.new(layout.Title.X, UDim.new(0, top))
	slots.Position = UDim2.new(layout.Slots.X, UDim.new(0, top + slotsOffset))
end

-- The Robux button shows the product's real price once it's set up, otherwise the config's DisplayPrice.
function PlotController:setRobuxPrice(gui: SurfaceGui, levelData)
	local label = gui.Robux.Label
	local productId = levelData.ProductId
	gui:SetAttribute("RobuxProductId", productId)
	label.Text = `{robuxGlyph} {NumberShortner(self.RobuxPrices[productId] or levelData.DisplayPrice)}`
	if productId == 0 or self.RobuxPrices[productId] then
		return
	end

	task.spawn(function()
		local info = self.MonetizationController:getMonetizationItemInfo("Product", productId)
		if info and info.PriceInRobux then
			self.RobuxPrices[productId] = info.PriceInRobux
			if gui:GetAttribute("RobuxProductId") == productId then
				label.Text = `{robuxGlyph} {NumberShortner(info.PriceInRobux)}`
			end
		end
	end)
end

-- Your own sign: the "!" badge while you can afford the next upgrade, otherwise a red price button.
function PlotController:refreshMine()
	local plot = self.Plot
	local sign = plot and self.Signs[plot]
	local level = plot and plot:GetAttribute("PlotLevel") or 1
	local nextLevel = self.UpgradeConfig.Levels[level + 1]
	local cash = self.DataController:GetValue("Cash") or 0
	local affordable = nextLevel ~= nil and cash >= nextLevel.Cost

	if self.Badge then
		self.Badge:Show(affordable)
	end
	if sign then
		local upgrade = sign.Gui.Upgrade
		if affordable or not nextLevel then
			colorButton(upgrade, sign.Green.Gradient, sign.Green.Depth)
		else
			colorButton(upgrade, red.Gradient, red.Depth)
		end
	end
end

function PlotController:createSign(plot: Model, template: SurfaceGui)
	self.SignCount += 1
	local gui = template:Clone()
	gui.Name = `PlotSign_{self.SignCount}`
	gui.Parent = player.PlayerGui

	local connections = {}
	for _, attribute in { "OwnerUserId", "PlotLevel" } do
		table.insert(
			connections,
			plot:GetAttributeChangedSignal(attribute):Connect(function()
				self:refreshSign(plot)
			end)
		)
	end

	local titleScale = Instance.new("UIScale")
	titleScale.Parent = gui.Title
	local slotsScale = Instance.new("UIScale")
	slotsScale.Parent = gui.Slots

	self.Signs[plot] = {
		Gui = gui,
		Connections = connections,
		Green = { Gradient = gui.Upgrade.Gradient.Color, Depth = gui.Upgrade.Depth3D.BackgroundColor3 },
		Layout = {
			Title = gui.Title.Position,
			Slots = gui.Slots.Position,
			TitleScale = titleScale,
			SlotsScale = slotsScale,
		},
	}
	self.ButtonsController:Link(gui.Upgrade)
	self.ButtonsController:Link(gui.Robux)
	self:refreshSign(plot)
end

function PlotController:removeSign(plot: Model)
	local sign = self.Signs[plot]
	for _, connection in sign.Connections do
		connection:Disconnect()
	end
	self.ButtonsController:Destroy(sign.Gui.Upgrade)
	self.ButtonsController:Destroy(sign.Gui.Robux)
	sign.Gui:Destroy()
	self.Signs[plot] = nil
end

-- Plots stream in and out, so signs are created, re-attached and cleaned up as they come and go.
function PlotController:bindSigns(template: SurfaceGui)
	local plots = workspace:FindFirstChild("Plots")

	for plot in self.Signs do
		if not plot:IsDescendantOf(workspace) then
			self:removeSign(plot)
		end
	end

	for _, plot in if plots then plots:GetChildren() else {} do
		if not plot:IsA("Model") then
			continue
		end

		if not self.Signs[plot] then
			self:createSign(plot, template)
		end

		local signModel = plot:FindFirstChild("PlotUpgradeSign")
		local gui = self.Signs[plot].Gui
		local adornee = signModel and signModel:FindFirstChild("UI")
		if gui.Adornee ~= adornee then
			gui.Adornee = adornee
			self:refreshSign(plot) -- Others' signs centre on the face, which needs the adornee's size.
		end

		self:refreshVisibility(plot)
		if plot == self.Plot and adornee then
			if not self.Badge then
				self.Badge = AffordBadge.new(adornee)
			elseif self.Badge.Gui.Adornee ~= adornee then
				self.Badge:SetAdornee(adornee)
			end
			self:refreshMine()
		end
	end
end

-- LifeCycle
function PlotController:KnitInit()
	self.PlotService = knit.GetService("PlotService")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.DataController = knit.GetController("DataController")
	self:loadPlot()
end

function PlotController:KnitStart()
	self.PlotService.Notify:Connect(function(notificationData)
		if TypeCheck.table(notificationData) then
			self.NotificationController:Push(notificationData)
		end
	end)
	task.spawn(function()
		-- The button system is listening once the UI is ready.
		player:WaitForChild("ClientReady")
		local template = player.PlayerGui:WaitForChild("PlotSignTemplate")
		self.DataController:GetValueChangedSignal("Cash"):Connect(function()
			self:refreshMine()
		end)

		while true do
			self:bindSigns(template)
			task.wait(1)
		end
	end)
end

return PlotController
