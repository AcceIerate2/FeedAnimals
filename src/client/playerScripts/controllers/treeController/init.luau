-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Essentials
local player = Players.LocalPlayer
local robuxGlyph = utf8.char(0xE002)
local random = Random.new()
local red = {
	Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
	Depth = Color3.fromRGB(140, 10, 20),
}

-- Helper Functions
local function colorButton(button: GuiButton, gradient: ColorSequence, depth: Color3)
	button.Gradient.Color = gradient
	button.Depth3D.BackgroundColor3 = depth
	button.Depth3D.SquareTop.BackgroundColor3 = depth
end

local function colorText(color: Color3, text: string): string
	return `<font color="rgb({math.floor(color.R * 255)}, {math.floor(color.G * 255)}, {math.floor(color.B * 255)})">{text}</font>`
end

-->
-- The fruit tree's upgrade sign (StarterGui.TreeSignTemplate, a copy of the plot sign made in Studio) on each
-- plot's TreeUpgradeSign: your own shows the next tree and its cash / Robux buttons, other players' just their
-- tree's level. Also shows what you claim from your tree (TreeService).
local TreeController = knit.CreateController({
	Name = "TreeController",
	Config = treesConfig,
	Signs = {}, -- [plot]: { Gui, Green, Connection }
	SignCount = 0,
	RobuxPrices = {}, -- [productId]: PriceInRobux, fetched once
	TreeCounters = {}, -- [FruitCounter gui]: { Gui, Shown, From, To, Started, BaseSize, Popping }
})

-- Public Methods
function TreeController:RequestUpgrade()
	self.TreeService
		:Upgrade()
		:andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
		end)
		:catch(warn)
end

function TreeController:RequestRobuxUpgrade()
	local plot = self.PlotController:GetPlot()
	local level = plot and plot:GetAttribute("TreeLevel") or 1
	local nextLevel = self.Config.Levels[level + 1]
	if not nextLevel then
		return
	end
	if not nextLevel.ProductId or nextLevel.ProductId == 0 then
		self.NotificationController:Push({
			Message = "Robux upgrades are coming soon!",
			Color = Color3.new(1, 1, 1),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		})
		return
	end
	self.MonetizationController:promptPurchase("Product", nextLevel.ProductId)
end

-- Private Methods
-- How many Fruits you have (saves from before it was one currency are added up on the server first).
function TreeController:fruits(): number
	local saved = self.DataController:GetValue("Fruits")
	return if typeof(saved) == "number" then saved else 0
end

-- Your tree's level (your plot says, once it's loaded) and so how many Fruits you can hold.
function TreeController:capacity(): number
	local plot = self.PlotController:GetPlot()
	local level = plot and plot:GetAttribute("TreeLevel") or self.DataController:GetValue("TreeLevel") or 1
	return self.Config.GetLevel(level).Capacity
end

-- Each time you claim from your tree: an apple pops up and flies into the HUD's Fruits bar, with a little
-- sound. When your basket's full, a notification says so (once in a while, not every harvest).
function TreeController:onHarvested(amount: number)
	local currency = self.Config.Currency
	if amount <= 0 then
		local now = os.clock()
		if now - (self.LastFullWarning or -math.huge) >= 10 then
			self.LastFullWarning = now
			self.NotificationController:Push({
				Message = `Your {colorText(currency.Color, currency.Name)} are full! Feed your animals or upgrade your tree to hold more.`,
				Color = Color3.fromRGB(255, 255, 255),
				Sound = SoundService.src.Sfx.NotificationSounds.Decline,
			})
		end
		return
	end
	self:popup(amount)
	local settings = self.Config.CollectSound
	if settings.Id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = settings.Id
		sound.Volume = settings.Volume
		sound.Parent = SoundService
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
end

-- The HUD's Fruits bar (StarterGui.Hud.Stats.Fruits, a copy of the health bar with the apple as its Icon):
-- "412/600", filled that far. It fills as you harvest and drains as you feed.
function TreeController:showCount(count: number)
	local counter = self.Counter
	local capacity = self:capacity()
	counter.Shown = count
	counter.Value.Text = `{NumberShortner(count)}/{NumberShortner(capacity)}`
	local size = UDim2.fromScale(math.clamp(count / math.max(capacity, 1), 0, 1), 1)
	TweenService:Create(counter.Fill, TweenInfo.new(self.Config.Popup.FillTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size }):Play()
end

-- While some are still flying in, it counts up as each one lands instead.
function TreeController:refreshCounter()
	local counter = self.Counter
	if counter and counter.Flying == 0 then
		self:showCount(self:fruits())
	end
end

function TreeController:setupCounter()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
	local stats = hud:WaitForChild("Stats", 30)
	local frame = stats and stats:WaitForChild("Fruits", 30)
	local bar = frame and frame:WaitForChild("Bar", 10)
	if not bar then
		warn("[TreeController] StarterGui.Hud.Stats.Fruits (with its Bar) is missing")
		return
	end
	local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = frame
	self.Counter = {
		Frame = frame,
		Value = bar:WaitForChild("Value"),
		Fill = bar:WaitForChild("Fill"),
		Icon = frame:FindFirstChild("Icon") or frame,
		Hud = hud,
		Scale = scale,
		Flying = 0,
		Shown = 0,
	}
	self:refreshCounter()
	self.DataController:GetValueChangedSignal("Fruits"):Connect(function()
		self:refreshCounter()
	end)
end

-- The apple and "+2" pop up over your head, wait a moment, then fly into the HUD counter, which bumps and counts up.
function TreeController:popup(amount: number)
	local counter = self.Counter
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local camera = workspace.CurrentCamera
	if not counter or not head or not camera then
		self:refreshCounter()
		return
	end
	local look = self.Config.Popup
	local currency = self.Config.Currency
	local hud = counter.Hud
	local inset = if hud.IgnoreGuiInset then Vector2.zero else GuiService:GetGuiInset()
	local screen, visible = camera:WorldToViewportPoint(head.Position + Vector3.new(0, look.HeadHeight, 0))
	local start = if visible then Vector2.new(screen.X, screen.Y) - inset else hud.AbsoluteSize / 2
	start += Vector2.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * look.Spread
	local target = counter.Icon.AbsolutePosition + counter.Icon.AbsoluteSize / 2

	-- One row, centred where it pops up: the apple, then "+5", both the same height, lined up on their middles.
	local holder = Instance.new("Frame")
	holder.Name = "FruitPop"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, look.Height)
	holder.Position = UDim2.fromOffset(start.X, start.Y)
	holder.ZIndex = 50
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, look.Gap)
	layout.Parent = holder
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = currency.Icon
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(look.Height, look.Height)
	icon.LayoutOrder = 1
	icon.ZIndex = 50
	icon.Parent = holder
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, look.Height)
	label.FontFace = look.Font
	label.TextSize = look.TextSize
	label.TextColor3 = currency.Color
	label.Text = `+{NumberShortner(amount)}`
	label.LayoutOrder = 2
	label.ZIndex = 51
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = look.Outline
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	label.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = holder
	holder.Parent = hud

	counter.Flying += 1
	TweenService:Create(scale, TweenInfo.new(look.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(look.PopTime + look.HoldTime, function()
		local fly = TweenInfo.new(look.FlyTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(holder, fly, { Position = UDim2.fromOffset(target.X, target.Y) }):Play()
		TweenService:Create(scale, fly, { Scale = 0.5 }):Play()
		TweenService:Create(label, fly, { TextTransparency = 1 }):Play()
		TweenService:Create(icon, fly, { ImageTransparency = 0.4 }):Play()
		TweenService:Create(stroke, fly, { Transparency = 1 }):Play()
		task.wait(look.FlyTime)
		holder:Destroy()
		counter.Flying -= 1
		-- It lands: the counter counts it in and bumps.
		local held = self:fruits()
		self:showCount(if counter.Flying == 0 then held else math.min(counter.Shown + amount, held))
		counter.Scale.Scale = look.Bump
		TweenService:Create(counter.Scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
end

-- The count in the middle of each tree (TreeService's FruitCounter, tagged Counter.Tag): it counts up (or down)
-- to its Count attribute whenever that changes, popping a little as it goes up; gold while it's Full, hidden at 0.
function TreeController:bindCounter(gui: Instance)
	if not gui:IsA("BillboardGui") or self.TreeCounters[gui] then
		return
	end
	local count = gui:GetAttribute("Count") or 0
	local record = { Gui = gui, Shown = count, From = count, To = count, Started = 0, BaseSize = gui.Size }
	self.TreeCounters[gui] = record
	self:drawCounter(record)
	gui:GetAttributeChangedSignal("Count"):Connect(function()
		record.From = record.Shown
		record.To = gui:GetAttribute("Count") or 0
		record.Started = os.clock()
		record.Popping = record.To > record.From
	end)
	gui:GetAttributeChangedSignal("Full"):Connect(function()
		self:drawCounter(record)
	end)
	gui.AncestryChanged:Connect(function()
		if not gui:IsDescendantOf(game) then
			self.TreeCounters[gui] = nil
		end
	end)
end

function TreeController:drawCounter(record)
	local gui = record.Gui
	local label = gui:FindFirstChild("Count")
	if not label then
		return
	end
	local look = self.Config.Label
	local text = NumberShortner(record.Shown)
	label.Text = text
	label.TextColor3 = if gui:GetAttribute("Full") then look.FullColor else look.CountColor
	-- Wide enough for its characters (scaled text can't size itself), so the apple sits right beside it.
	local size = record.BaseSize
	local perCharacter = 0.6 * size.Y.Scale / size.X.Scale
	label.Size = UDim2.fromScale(math.min(#text * perCharacter, 0.65), 1)
	gui.Enabled = record.Shown > 0 or record.To > 0
end

function TreeController:stepCounters()
	local now = os.clock()
	local settings = self.Config.Counter
	for gui, record in self.TreeCounters do
		if record.Shown == record.To and not record.Popping then
			continue
		end
		local t = math.clamp((now - record.Started) / settings.CountTime, 0, 1)
		local eased = 1 - (1 - t) ^ 3
		local value = if t >= 1 then record.To else math.round(record.From + (record.To - record.From) * eased)
		if value ~= record.Shown then
			record.Shown = value
			self:drawCounter(record)
		end
		if record.Popping then
			local pop = if t >= 1 then 1 else 1 + (settings.Pop - 1) * math.sin(math.pi * t)
			gui.Size = UDim2.fromScale(record.BaseSize.X.Scale * pop, record.BaseSize.Y.Scale * pop)
			record.Popping = t < 1
		end
	end
end

function TreeController:refreshSign(plot: Model)
	local sign = self.Signs[plot]
	local gui = sign.Gui
	local level = plot:GetAttribute("TreeLevel")
	local isMine = plot:GetAttribute("OwnerUserId") == player.UserId
	gui.Enabled = level ~= nil
	if not level then
		return
	end
	local current = self.Config.GetLevel(level)
	local nextLevel = self.Config.Levels[level + 1]

	gui.Slots.Label.Text = if nextLevel and isMine then nextLevel.Name else current.Name
	if not isMine then
		gui.Title.Text = `Tree Lvl {level}`
		gui.Upgrade.Visible = false
		gui.Robux.Visible = false
		gui.MaxLevel.Visible = false
		return
	end
	gui.Title.Text = if nextLevel then `Tree Lvl {level} ▶ {level + 1}` else `Tree Lvl {level}`
	gui.Upgrade.Visible = nextLevel ~= nil
	gui.Robux.Visible = nextLevel ~= nil
	gui.MaxLevel.Visible = nextLevel == nil
	if nextLevel then
		gui.Upgrade.Label.Text = `${NumberShortner(nextLevel.Cost)}`
		self:setRobuxPrice(gui, nextLevel)
	end
	self:refreshMine()
end

-- The Robux button shows the product's real price once it's set up, otherwise the config's DisplayPrice.
function TreeController:setRobuxPrice(gui: SurfaceGui, levelData)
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

-- Your own sign's cash button: green while you can afford the next tree, red otherwise.
function TreeController:refreshMine()
	local plot = self.PlotController:GetPlot()
	local sign = plot and self.Signs[plot]
	if not sign then
		return
	end
	local level = plot:GetAttribute("TreeLevel") or 1
	local nextLevel = self.Config.Levels[level + 1]
	local cash = self.DataController:GetValue("Cash") or 0
	if not nextLevel or cash >= nextLevel.Cost then
		colorButton(sign.Gui.Upgrade, sign.Green.Gradient, sign.Green.Depth)
	else
		colorButton(sign.Gui.Upgrade, red.Gradient, red.Depth)
	end
end

function TreeController:createSign(plot: Model, template: SurfaceGui)
	self.SignCount += 1
	local gui = template:Clone()
	gui.Name = `TreeSign_{self.SignCount}`
	gui.Enabled = false
	for button, action in { [gui.Upgrade] = "UpgradeTree", [gui.Robux] = "RobuxUpgradeTree" } do
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", action)
		button:AddTag("GuiButton")
	end
	gui.Parent = player.PlayerGui
	self.Signs[plot] = {
		Gui = gui,
		Green = { Gradient = gui.Upgrade.Gradient.Color, Depth = gui.Upgrade.Depth3D.BackgroundColor3 },
		Connection = plot:GetAttributeChangedSignal("TreeLevel"):Connect(function()
			self:refreshSign(plot)
			self:refreshCounter() -- an upgrade holds more
		end),
	}
	self.ButtonsController:Link(gui.Upgrade)
	self.ButtonsController:Link(gui.Robux)
	self:refreshSign(plot)
end

function TreeController:removeSign(plot: Model)
	local sign = self.Signs[plot]
	sign.Connection:Disconnect()
	self.ButtonsController:Destroy(sign.Gui.Upgrade)
	self.ButtonsController:Destroy(sign.Gui.Robux)
	sign.Gui:Destroy()
	self.Signs[plot] = nil
end

-- Plots stream in and out (and trees come and go with their owners), so signs follow them.
function TreeController:bindSigns(template: SurfaceGui)
	for plot in self.Signs do
		if not plot:IsDescendantOf(workspace) then
			self:removeSign(plot)
		end
	end
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if not plot:IsA("Model") then
			continue
		end
		if not self.Signs[plot] then
			self:createSign(plot, template)
		end
		local signModel = plot:FindFirstChild("TreeUpgradeSign")
		local adornee = signModel and signModel:FindFirstChild("UI", true)
		local gui = self.Signs[plot].Gui
		if gui.Adornee ~= adornee then
			gui.Adornee = adornee
			self:refreshSign(plot)
		end
	end
end

-- LifeCycle
function TreeController:KnitInit()
	self.TreeService = knit.GetService("TreeService")
	self.PlotController = knit.GetController("PlotController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.DataController = knit.GetController("DataController")
end

function TreeController:KnitStart()
	self.TreeService.Harvested:Connect(function(amount: number)
		self:onHarvested(amount)
	end)
	for _, gui in CollectionService:GetTagged(self.Config.Counter.Tag) do
		self:bindCounter(gui)
	end
	CollectionService:GetInstanceAddedSignal(self.Config.Counter.Tag):Connect(function(gui)
		self:bindCounter(gui)
	end)
	RunService.RenderStepped:Connect(function()
		self:stepCounters()
	end)
	task.spawn(function()
		self:setupCounter()
	end)
	task.spawn(function()
		player:WaitForChild("ClientReady") -- the button system is listening
		local template = player.PlayerGui:WaitForChild("TreeSignTemplate", 30)
		if not template then
			warn("[TreeController] StarterGui.TreeSignTemplate is missing")
			return
		end
		self.DataController:GetValueChangedSignal("Cash"):Connect(function()
			self:refreshMine()
		end)
		while true do
			self:bindSigns(template)
			task.wait(1)
		end
	end)
end

return TreeController
