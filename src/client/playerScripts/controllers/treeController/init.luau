-- Roblox Services
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local Spring = require(ReplicatedStorage.src.utility.Spring)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)
local eventsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eventsConfig)

-- Essentials
local player = Players.LocalPlayer
local random = Random.new()
local robuxGlyph = utf8.char(0xE002)
local red = {
	Gradient = ColorSequence.new(Color3.fromRGB(255, 92, 92), Color3.fromRGB(214, 30, 40)),
	Depth = Color3.fromRGB(140, 10, 20),
}

-- Helper Functions
-- The sign's tree name on one line: at its Studio text size, or smaller when it's too long for the room beside the
-- icon ("Dragon Fruit Cactus ▶ Cherry Blossom Tree"). Widths are measured once per text.
local nameSizes: { [string]: number } = {}
local function setSignName(label: TextLabel, text: string)
	local maxSize = label:GetAttribute("MaxTextSize") or label.TextSize
	label:SetAttribute("MaxTextSize", maxSize)
	label.Text = text
	local cached = nameSizes[text]
	if cached then
		label.TextSize = cached
		return
	end
	label.TextSize = maxSize
	task.spawn(function()
		local slots = label.Parent
		local icon = slots and slots:FindFirstChild("Icon")
		local layout = slots and slots:FindFirstChildWhichIsA("UIListLayout")
		if not slots or not slots:IsA("GuiObject") then
			return
		end
		local room = slots.Size.X.Offset
			- (if icon and icon.Visible then icon.Size.X.Offset else 0)
			- (if layout then layout.Padding.Offset else 0)
		local params = Instance.new("GetTextBoundsParams")
		params.Text = text
		params.Font = label.FontFace
		params.Size = maxSize
		params.Width = math.huge
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		if not ok or bounds.X <= 0 or room <= 0 then
			return
		end
		local size = math.min(maxSize, math.floor(maxSize * room * 0.95 / bounds.X)) -- (a little spare: rendering runs a hair wider)
		nameSizes[text] = size
		if label.Text == text then
			label.TextSize = size
		end
	end)
end
local function colorButton(button: GuiButton, gradient: ColorSequence, depth: Color3)
	button.Gradient.Color = gradient
	button.Depth3D.BackgroundColor3 = depth
	button.Depth3D.SquareTop.BackgroundColor3 = depth
end

-->
-- The fruit tree's upgrade sign (StarterGui.TreeSignTemplate, a copy of the plot sign made in Studio) on each
-- plot's TreeUpgradeSign: your own shows the next tree and its cash / Robux buttons, other players' just their
-- tree's level. Also shows what you get from watering your tree (TreeService).
local TreeController = knit.CreateController({
	Name = "TreeController",
	Config = treesConfig,
	Signs = {}, -- [plot]: { Gui, Green, Connection, Level }
	SignCount = 0,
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
	-- Never Robux for what's free to them right now.
	if nextLevel.Cost <= 0 or self.TutorialController:IsFree("Tree") then
		self:RequestUpgrade()
		return
	end
	if not nextLevel.ProductId or nextLevel.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Robux Upgrades {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase("Product", nextLevel.ProductId, "TreeSign")
end

-- The Fruit Boost's next level (the HUD apple button): prompts its product.
function TreeController:BuyFruitBoost(source: string?)
	local _, data = self.Config.NextFruitBoost(player:GetAttribute("FruitBoostLevel"))
	if not data then
		self.NotificationController:Push(notificationConfig.Make(`Fruit Boost {notificationConfig.Highlight("Maxed")}!`, "Generic"))
		return
	end
	if data.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`x{data.Multiplier} Fruits {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase("Product", data.ProductId, source or "FruitBoost")
end

-- The Fruit Boost button (StarterGui.Hud.FruitBoost): the next level's price, and its multiplier on a Multiplier
-- label if it has one ("x3"); hidden once they own the last level. What they own shows bottom right
-- (BoostDisplayController).
function TreeController:setupFruitBoost()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
	local button = hud:WaitForChild("FruitBoost", 10)
	if not button then
		warn("[TreeController] StarterGui.Hud.FruitBoost is missing")
		return
	end
	local price = button:WaitForChild("Price")
	local boost = self.Config.FruitBoost
	task.spawn(function()
		while button.Parent do
			local level = player:GetAttribute("FruitBoostLevel") or 0
			local _, data = self.Config.NextFruitBoost(level)
			button.Visible = data ~= nil
			if data then
				price.Text = `{robuxGlyph} {self.MonetizationController:PriceText("Product", data.ProductId, data.DisplayPrice)}`
				local label = button:FindFirstChild("Label")
				if label and label:IsA("TextLabel") then
					label.Text = `x{data.Multiplier}`
				end
			end
			task.wait(1) -- (Roblox's live price can arrive late; a level bought shows the next within a second)
		end
	end)
	-- The apple shakes every few seconds (FruitBoost.Shake): a quick wiggle, settling back upright.
	local apple = button:FindFirstChild("Button")
	local shake = boost.Shake
	if apple and shake then
		task.spawn(function()
			local swings = { shake.Angle, -shake.Angle, shake.Angle * 0.6, -shake.Angle * 0.3, 0 }
			local step = shake.Time / #swings
			while apple.Parent do
				task.wait(shake.Every)
				for _, angle in swings do
					TweenService:Create(apple, TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Rotation = angle }):Play()
					task.wait(step)
				end
			end
		end)
	end
end

-- Private Methods
-- How many Fruits you have (saves from before it was one currency are added up on the server first).
function TreeController:fruits(): number
	local saved = self.DataController:GetValue("Fruits")
	return if typeof(saved) == "number" then saved else 0
end

-- Each lot you get from watering your tree, split into several smaller popups (Popup.PerSecond) spread over the
-- time until the next lot, so they come thick and fast; the amounts add up to the lot.
function TreeController:onHarvested(amount: number, boosted: boolean?, event: string?)
	if amount <= 0 then
		return
	end
	-- Their own x2 boost: the golden apple (treesConfig.Boost.Popup); a Fruit event: its look (eventsConfig FruitPopup).
	local eventLook = event and eventsConfig.Events[event] and eventsConfig.Events[event].FruitPopup
	local look = if boosted then self.Config.Boost.Popup else eventLook
	-- The tree reacts to every lot: a bounce, and sometimes a fruit popping off at you.
	local juice = self.Config.Juice
	self:bounceTree(juice.Bounce)
	if random:NextNumber() < juice.FruitChance then
		self:popFruit()
	end
	local interval = self.Config.GetLevel(player:GetAttribute("TreeLevel") or 1).Interval
	local pieces = math.clamp(math.round(interval * self.Config.Popup.PerSecond), 1, math.floor(amount))
	local each, extra = math.floor(amount / pieces), amount - math.floor(amount / pieces) * pieces
	for index = 1, pieces do
		local share = each + (if index <= extra then 1 else 0)
		task.delay((index - 1) * interval / pieces, function()
			self:collectPopup(share, look)
		end)
	end
end

-- One popup: an apple pops up and flies into the HUD's Fruits bar, with a plink (a little random pitch, so a run of
-- them doesn't sound the same).
function TreeController:collectPopup(amount: number, look: { Icon: string, Color: Color3 }?)
	self:popup(amount, look)
	local settings = self.Config.CollectSound
	if settings.Id ~= "" then
		local juice = self.Config.Juice
		local sound = Instance.new("Sound")
		sound.SoundId = settings.Id
		sound.Volume = settings.Volume
		sound.PlaybackSpeed = random:NextNumber(juice.PitchMin, juice.PitchMax)
		sound.Parent = SoundService
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
end

-- Your fruit tree (TreeService puts it in your plot).
function TreeController:myTree(): Model?
	local plot = self.PlotController:GetPlot()
	local tree = plot and plot:FindFirstChild("FruitTree")
	return if tree and tree:IsA("Model") then tree else nil
end

-- Your tree swells to size times as big and springs back (on your screen only; its pivot is the bottom of its trunk,
-- so it grows up from the ground).
function TreeController:bounceTree(size: number, duration: number?)
	local tree = self:myTree()
	if not tree then
		return
	end
	local base = tree:GetAttribute("BaseScale")
	if typeof(base) ~= "number" then
		base = tree:GetScale()
		tree:SetAttribute("BaseScale", base)
		tree:SetAttribute("BaseHeight", tree:GetExtentsSize().Y)
	end
	local height = tree:GetAttribute("BaseHeight") or 1
	local juice = self.Config.Juice
	if height > juice.BounceMaxHeight then
		return
	end
	size = math.min(size, 1 + juice.BounceRise / math.max(height, 1))
	local time = duration or self.Config.Juice.BounceTime
	local value = Instance.new("NumberValue")
	value.Value = size
	value.Changed:Connect(function(scale: number)
		if tree.Parent then
			tree:ScaleTo(base * scale)
		end
	end)
	tree:ScaleTo(base * size)
	local tween = TweenService:Create(value, TweenInfo.new(time, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	tween.Completed:Once(function()
		value:Destroy()
	end)
	tween:Play()
end

-- A fruit pops off your tree's branches, flies to you, and grows back.
function TreeController:popFruit()
	local tree = self:myTree()
	local folder = tree and tree:FindFirstChild("Fruit")
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not folder or not head then
		return
	end
	local ripe = {}
	for _, piece in folder:GetChildren() do
		if not piece:GetAttribute("Picked") then
			table.insert(ripe, piece)
		end
	end
	if #ripe == 0 then
		return
	end
	local piece = ripe[random:NextInteger(1, #ripe)]
	local parts = if piece:IsA("BasePart") then { piece } else piece:GetDescendants()
	piece:SetAttribute("Picked", true)
	local juice = self.Config.Juice
	-- A copy flies off in a hop to you while the real one hides...
	local flyer = piece:Clone()
	flyer.Parent = workspace
	local start = if flyer:IsA("Model") then flyer:GetPivot() else flyer.CFrame
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(t: number)
		local finish = head.Position
		local at = start.Position:Lerp(finish, t) + Vector3.new(0, math.sin(t * math.pi) * 3, 0)
		local cframe = CFrame.new(at) * start.Rotation * CFrame.Angles(t * 6, t * 4, 0)
		if flyer:IsA("Model") then
			flyer:PivotTo(cframe)
		else
			flyer.CFrame = cframe
		end
	end)
	local fly = TweenService:Create(value, TweenInfo.new(juice.FlyTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 })
	fly.Completed:Once(function()
		flyer:Destroy()
		value:Destroy()
	end)
	fly:Play()
	for _, part in parts do
		if part:IsA("BasePart") then
			part:SetAttribute("Shown", part.Transparency)
			part.Transparency = 1
		end
	end
	-- ...then grows back.
	task.delay(juice.RegrowTime, function()
		for _, part in parts do
			if part:IsA("BasePart") and part.Parent then
				TweenService:Create(part, TweenInfo.new(0.4), { Transparency = part:GetAttribute("Shown") or 0 }):Play()
			end
		end
		piece:SetAttribute("Picked", nil)
	end)
end

-- Fruits claimed as a reward (treesConfig.Reward), like collecting cash: "+120 Fruits" big in the middle of the
-- screen, apples bursting out of you, the Fruits bar popping, and a sound.
function TreeController:onRewarded(amount: number)
	local settings = self.Config.Reward
	local currency = self.Config.Currency
	knit.GetController("CelebrationController"):CenterPopup(
		`+{NumberShortner(amount)} {currency.Name}`,
		currency.Color,
		settings.PopupLane
	)

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("Vfx")
	local template = vfx and vfx:FindFirstChild(settings.Burst)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if template and template:IsA("ParticleEmitter") and root then
		local emitter = template:Clone()
		emitter.Parent = root
		emitter:Emit(settings.BurstCount)
		Debris:AddItem(emitter, settings.BurstLife)
	end

	local counter = self.Counter
	if counter then
		counter.Scale.Scale = settings.Bump
		TweenService:Create(counter.Scale, TweenInfo.new(settings.BumpTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	local sound = SoundService.src.Sfx
	for _, name in string.split(settings.Sound, "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	if sound and sound:IsA("Sound") then
		soundHandler:play(sound, { PlayOver = true, Parent = SoundService })
	end
end

-- The HUD's Fruits bar (StarterGui.Hud.Stats.Fruits, a copy of the health bar with the apple as its Icon):
-- "412/600", filled that far: its top is the most Fruits you've ever held (saved as FruitBarGoal), so it's full at
-- your record, drains as you feed, and a new record raises the top with it.
function TreeController:showCount(count: number)
	local counter = self.Counter
	local saved = self.DataController:GetValue("FruitBarGoal")
	local goal = self.Config.BarGoal(count, math.max(if typeof(saved) == "number" then saved else 0, counter.Top or 0))
	counter.Top = goal
	counter.Shown = count
	-- No record yet (a new player): just "0", not "0/0".
	counter.Value.Text = if goal > 0 then `{NumberShortner(count)}/{NumberShortner(goal)}` else NumberShortner(count)
	local size = UDim2.fromScale(if goal > 0 then math.clamp(count / goal, 0, 1) else 0, 1)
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
	-- Pop from its middle (a UIScale grows from the anchor), staying exactly where it was put in Studio.
	local anchor = frame.AnchorPoint
	local shift = Vector2.new(0.5, 0.5) - anchor
	frame.Position += UDim2.new(frame.Size.X.Scale * shift.X, frame.Size.X.Offset * shift.X, frame.Size.Y.Scale * shift.Y, frame.Size.Y.Offset * shift.Y)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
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
-- Lots earned during x2 use a golden apple and gold text (treesConfig.Boost.Popup); during a Fruit event, its look.
function TreeController:popup(amount: number, style: { Icon: string, Color: Color3 }?, grow: number?)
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
	local gold = style
	local hud = counter.Hud
	-- Sized from the screen (so it's not huge on a phone), within MinHeight..MaxHeight pixels.
	local height = math.clamp(hud.AbsoluteSize.Y * look.Height, look.MinHeight, look.MaxHeight) * (grow or 1)
	local inset = if hud.IgnoreGuiInset then Vector2.zero else GuiService:GetGuiInset()
	local screen, visible = camera:WorldToViewportPoint(head.Position + Vector3.new(0, look.HeadHeight, 0))
	local start = if visible then Vector2.new(screen.X, screen.Y) - inset else hud.AbsoluteSize / 2
	-- Somewhere random round there: a random direction, Scatter heights away.
	local angle = random:NextNumber(0, math.pi * 2)
	start += Vector2.new(math.cos(angle), math.sin(angle)) * random:NextNumber(look.Scatter.Min, look.Scatter.Max) * height
	local target = counter.Icon.AbsolutePosition + counter.Icon.AbsoluteSize / 2

	-- One row, centred where it pops up: the apple, then "+5", both the same height, lined up on their middles.
	local holder = Instance.new("Frame")
	holder.Name = "FruitPop"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.Size = UDim2.fromOffset(0, height)
	holder.Position = UDim2.fromOffset(start.X, start.Y)
	holder.ZIndex = 50
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, height * look.Gap)
	layout.Parent = holder
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = if gold then gold.Icon else currency.Icon
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(height, height)
	icon.LayoutOrder = 1
	icon.ZIndex = 50
	icon.Parent = holder
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, height)
	label.FontFace = look.Font
	label.TextSize = math.round(height * look.TextSize)
	label.TextColor3 = if gold then gold.Color else currency.Color
	label.Text = `+{NumberShortner(amount)}`
	label.LayoutOrder = 2
	label.ZIndex = 51
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = math.max(height * look.Outline, 1.5)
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

	-- The tree the plot has now ("Pumpkin Patch"; the sign's own Icon is beside it), or "No Tree Yet".
	setSignName(gui.Slots.Label, if level <= 0 then "No Tree Yet" else current.Name)
	if not isMine then
		gui.Title.Text = `Tree Lvl {level}`
		gui.Upgrade.Visible = false
		gui.Robux.Visible = false
		gui.MaxLevel.Visible = false
		return
	end
	gui.Title.Text = if level <= 0 then "Unlock Tree" elseif nextLevel then `Tree Lvl {level} ▶ {level + 1}` else `Tree Lvl {level}`
	-- A free upgrade (Cost 0) says FREE and has no Robux button.
	local free = nextLevel ~= nil and nextLevel.Cost <= 0
	gui.Upgrade.Visible = nextLevel ~= nil
	-- (no Robux button for a tree with no Robux price: the $1 Berry Bush)
	gui.Robux.Visible = nextLevel ~= nil and not free and ((nextLevel.ProductId or 0) ~= 0 or (nextLevel.DisplayPrice or 0) > 0)
	gui.MaxLevel.Visible = nextLevel == nil
	if nextLevel then
		gui.Upgrade.Label.Text = if free then "FREE" else `${NumberShortner(nextLevel.Cost)}`
		if not free then
			self:setRobuxPrice(gui, nextLevel)
		end
	end
	self:refreshMine()
end

-- The Robux button shows Roblox's live price, or the config's DisplayPrice while there's no product.
function TreeController:setRobuxPrice(gui: SurfaceGui, levelData)
	gui:SetAttribute("RobuxProductId", levelData.ProductId)
	local price = self.MonetizationController:PriceText("Product", levelData.ProductId, levelData.DisplayPrice)
	gui.Robux.Label.Text = `{robuxGlyph} {price}`
end

function TreeController:refreshRobuxPrices()
	for _, sign in self.Signs do
		local productId = sign.Gui:GetAttribute("RobuxProductId")
		if productId and productId ~= 0 then
			sign.Gui.Robux.Label.Text = `{robuxGlyph} {self.MonetizationController:PriceText("Product", productId)}`
		end
	end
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
			-- Upgraded (not just streamed in): the new tree and chair pop in.
			local sign = self.Signs[plot]
			local level = plot:GetAttribute("TreeLevel") or 0
			if sign and sign.Level and level > sign.Level and level > 0 then
				task.spawn(self.popUpgrade, self, plot)
			end
			if sign then
				sign.Level = level
			end
		end),
		Level = plot:GetAttribute("TreeLevel"),
	}
	self.ButtonsController:Link(gui.Upgrade)
	self.ButtonsController:Link(gui.Robux)
	self:refreshSign(plot)
end

-- The new tree and chair pop in (treesConfig.UpgradePop): from a little smaller, springing up to their size, under
-- a white flash fading out.
function TreeController:popUpgrade(plot: Model)
	local pop = self.Config.UpgradePop
	for _, name in { "FruitTree", "TreeChair" } do
		local model = plot:WaitForChild(name, 3)
		if model and model:IsA("Model") then
			local size = model:GetScale()
			model:ScaleTo(size * pop.StartScale)
			Spring.target(model, pop.Damping, pop.Frequency, { Scale = size })
			local look = pop.Highlight
			local highlight = Instance.new("Highlight")
			highlight.FillColor = look.Color
			highlight.FillTransparency = look.Transparency
			highlight.OutlineTransparency = 1
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = model
			local fade = TweenService:Create(highlight, TweenInfo.new(look.FadeTime), { FillTransparency = 1 })
			fade.Completed:Connect(function()
				highlight:Destroy()
			end)
			fade:Play()
		end
	end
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
	self.TutorialController = knit.GetController("TutorialController")
	self.DataController = knit.GetController("DataController")
end

function TreeController:KnitStart()
	self.MonetizationController.PriceChanged:Connect(function()
		self:refreshRobuxPrices()
	end)
	self.TreeService.Notify:Connect(function(notificationData)
		if TypeCheck.table(notificationData) then
			self.NotificationController:Push(notificationData)
		end
	end)
	self.TreeService.Harvested:Connect(function(amount: number, boosted: boolean?, event: string?)
		self:onHarvested(amount, boosted, event)
	end)
	self.TreeService.FruitsRewarded:Connect(function(amount: number)
		self:onRewarded(amount)
	end)
	task.spawn(function()
		self:setupCounter()
	end)
	task.spawn(function()
		self:setupFruitBoost()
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
