-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local statUpgradeConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.statUpgradeConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local panelConfig = require(ReplicatedStorage.src.GameConfiguration.General.upgradePanelConfig)

-- Essentials
local player = Players.LocalPlayer
local robuxGlyph = utf8.char(0xE002)

-- Helper Functions
local function pop(object: GuiObject, from: number)
	local scale = object:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = object
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(panelConfig.Juice.PopTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-->
-- The Upgrade panel (made in Studio, upgradePanelConfig): a card a stat, with its boxed picture and level, its name
-- over what it does, now ▶ next, and the Robux button over the cash one (its price, $1 on its tutorial step, MAX, or what to get
-- first: tapping that takes you to it).
local StatUpgradeController = knit.CreateController({
	Name = "StatUpgradeController",
	Config = statUpgradeConfig,
	Rows = {}, -- [statName]: the stat's row in the Upgrade panel
	Shown = {}, -- [statName]: the level its row last showed
	NumberColors = {}, -- [a new-value label]: its own colour, from Studio
	Buying = {}, -- [statName]: { Level, Until } while a Robux level is being bought
})

-- Public Methods
function StatUpgradeController:Upgrade(statName: string)
	local first = self:lockedBy(statName)
	if first then
		local name = self.Config.Stats[first].DisplayName or first
		self.NotificationController:Push(notificationConfig.Make(`Upgrade {notificationConfig.Highlight(name)} First!`, "Generic"))
		self:showCard(first)
		return
	end
	self.StatUpgradeService
		:Upgrade(statName)
		:andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
		end)
		:catch(warn)
end

-- Robux for one level (statUpgradeConfig Robux). Never for what's free, locked or maxed.
function StatUpgradeController:RequestRobuxUpgrade(statName: string?)
	local stat = statName and self.Config.Stats[statName]
	if not stat then
		return
	end
	local level = self:levelOf(statName)
	if level >= stat.MaxLevel then
		return
	end
	if self:lockedBy(statName) or self.TutorialController:IsFree(`Stat:{statName}`) then
		self:Upgrade(statName)
		return
	end
	local product = self.Config.RobuxFor(statName, level + 1)
	if not product or product.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Robux Upgrades {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	if self.MonetizationController.PromptActive then
		return
	end
	-- Until the level just bought lands, the next might be the wrong tier (or past the limit).
	local buying = self.Buying[statName]
	if buying and buying.Level == level and os.clock() < buying.Until then
		return
	end
	local bought = { Level = level, Until = 0 }
	self.Buying[statName] = bought
	local closed
	closed = self.MonetizationController.PromptClosed:Connect(function(purchased: boolean)
		closed:Disconnect()
		if purchased then
			bought.Until = os.clock() + panelConfig.RobuxPendingTime
		end
	end)
	self.MonetizationController:promptPurchase("Product", product.ProductId, "StatUpgrade")
end

-- Private Methods
function StatUpgradeController:levelOf(statName: string): number
	return self.DataController:GetValue(self.Config.Stats[statName].DataKey) or 1
end

-- The stat to upgrade before this one can go higher (Health past its Health Limit), or nil.
function StatUpgradeController:lockedBy(statName: string): string?
	local stat = self.Config.Stats[statName]
	local level = self:levelOf(statName)
	if not stat.CappedBy or level >= stat.MaxLevel then
		return nil
	end
	local limit = self.Config.GetLevelLimit(statName, function(other)
		return self:levelOf(other)
	end)
	return if level >= limit then stat.CappedBy else nil
end

-- Scrolls a stat's card into the middle of the list (or as near as it goes), then flashes it and pops its picture.
function StatUpgradeController:showCard(statName: string)
	local row = self.Rows[statName]
	if not row then
		return
	end
	local content = row.Parent :: ScrollingFrame
	local focus = panelConfig.Focus
	local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
	local furthest = math.max(content.AbsoluteCanvasSize.Y - content.AbsoluteWindowSize.Y, 0)
	local target = math.clamp(top - (content.AbsoluteWindowSize.Y - row.AbsoluteSize.Y) / 2, 0, furthest)
	local scroll = TweenService:Create(content, TweenInfo.new(focus.ScrollTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CanvasPosition = Vector2.new(0, target),
	})
	scroll.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then
			return -- tapped again; that one flashes it
		end
		row.Flash.BackgroundTransparency = 1
		local blink = TweenInfo.new(focus.FlashTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, focus.Flashes - 1, true)
		TweenService:Create(row.Flash, blink, { BackgroundTransparency = focus.FlashTransparency }):Play()
		pop(row.Icon, focus.IconPop) -- not its button, which would grow from its corner and off the card
	end)
	scroll:Play()
end

-- The lock over a card that can be capped (made in Studio: "MaxHealthShadow" on Health), or nil.
function StatUpgradeController:lockOverlay(row: GuiObject, statName: string): GuiObject?
	local cappedBy = self.Config.Stats[statName].CappedBy
	return if cappedBy then row:FindFirstChild(`{cappedBy}Shadow`) :: GuiObject? else nil
end

-- Locked: the lock shows and the buttons under it can't be pressed.
function StatUpgradeController:setLocked(row: GuiObject, statName: string, locked: boolean)
	local overlay = self:lockOverlay(row, statName)
	if overlay then
		overlay.Visible = locked
	end
	row.Upgrade.Interactable = not locked
	row.Robux.Interactable = not locked
end

-- A tap on the lock (not a drag, which scrolls the list) takes them to what to upgrade first.
function StatUpgradeController:watchLock(row: GuiObject, statName: string)
	local overlay = self:lockOverlay(row, statName)
	if not overlay then
		return
	end
	overlay.Visible = false -- until their levels say it's locked
	local pressedAt: Vector3? = nil
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	overlay.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			pressedAt = input.Position
		end
	end)
	overlay.InputEnded:Connect(function(input: InputObject)
		if not isPress(input) or not pressedAt then
			return
		end
		local moved = (input.Position - pressedAt).Magnitude
		pressedAt = nil
		if moved <= panelConfig.LockTapSlop and self:lockedBy(statName) then
			self:Upgrade(statName)
		end
	end)
end

function StatUpgradeController:paintButton(row: GuiObject, state: string, text: string)
	local button = row:FindFirstChild("Upgrade")
	local look = panelConfig.Buttons[state]
	button.Gradient.Color = ColorSequence.new(look.Top, look.Bottom)
	button.Depth3D.BackgroundColor3 = look.Depth
	button.Depth3D.SquareTop.BackgroundColor3 = look.Depth
	button.Label.Text = text
	button.Label.TextColor3 = look.Text
	-- Maxed there's nothing to buy with Robux: the cash button sits alone in the middle. Moved by its AnchorPoint
	-- (AloneAnchor, in Studio), as the press animation tweens its Position and would put it back.
	local alone = state == "Maxed"
	row.Robux.Visible = not alone
	button.AnchorPoint = Vector2.new(0, if alone then button:GetAttribute("AloneAnchor") or 0 else 0)
end

function StatUpgradeController:refreshRow(statName: string)
	local row = self.Rows[statName]
	local stat = self.Config.Stats[statName]
	local level = self:levelOf(statName)
	local maxed = level >= stat.MaxLevel
	local lockedBy = self:lockedBy(statName)

	row.Title.Text = stat.DisplayName or statName
	row.Subtitle.Text = panelConfig.Subtitles[statName] or ""
	local nextColor = panelConfig.NextLevelColor:ToHex()
	row.IconBox.Level.Text = if maxed
		then `<font color="#{nextColor}">LVL {level} MAX</font>`
		else `LVL {level} &gt; <font color="#{nextColor}">LVL {level + 1}</font>`
	local bonusHealth = self.DataController:GetValue("BonusHealth")
	row.Values.Current.Text = self.Config.FormatValue(statName, level, bonusHealth)
	row.Values.Next.Text = if maxed then "MAX" else self.Config.FormatValue(statName, level + 1, bonusHealth)

	local before = self.Shown[statName]
	self.Shown[statName] = level
	if before and level > before then
		self:celebrate(row)
	end

	self:setLocked(row, statName, lockedBy ~= nil)
	if maxed then
		self:paintButton(row, "Maxed", "MAX")
		return
	end
	local product = self.Config.RobuxFor(statName, level + 1)
	local price = self.MonetizationController:PriceText("Product", product and product.ProductId)
	row.Robux.Label.Text = `{robuxGlyph} {price}`
	if self.TutorialController:IsFree(`Stat:{statName}`) then
		self:paintButton(row, "Ready", tutorialConfig.PriceText)
		return
	end
	local cost = self.Config.GetCost(statName, level)
	local cash = self.DataController:GetValue("Cash") or 0
	self:paintButton(row, if cash >= cost then "Ready" else "Poor", `${NumberShortner(cost)}`)
end

function StatUpgradeController:refreshAll()
	for statName in self.Rows do
		self:refreshRow(statName)
	end
end

-- A level bought: a small nudge, a tint and a faint sheen (upgradePanelConfig.Juice).
function StatUpgradeController:celebrate(row: GuiObject)
	local juice = panelConfig.Juice
	local fade = Enum.EasingStyle.Quad
	pop(row.Icon, juice.IconPop)

	-- Tinted, not scaled: it's anchored by its corner, so scaling would shove it sideways.
	local number = row.Values.Next
	local color = self.NumberColors[number] or number.TextColor3 -- not a half-faded one, when buying quickly
	self.NumberColors[number] = color
	number.TextColor3 = juice.NumberTint
	TweenService:Create(number, TweenInfo.new(juice.NumberTime, fade, Enum.EasingDirection.Out), { TextColor3 = color }):Play()

	row.Flash.BackgroundTransparency = juice.FlashTransparency
	TweenService:Create(row.Flash, TweenInfo.new(juice.FlashTime, fade, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

-- LifeCycle
function StatUpgradeController:KnitInit()
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.NotificationController = knit.GetController("NotificationController")
	self.DataController = knit.GetController("DataController")
	self.TutorialController = knit.GetController("TutorialController")
	self.MonetizationController = knit.GetController("MonetizationController")
end

function StatUpgradeController:KnitStart()
	self.StatUpgradeService.Notify:Connect(function(notificationData)
		if TypeCheck.table(notificationData) then
			self.NotificationController:Push(notificationData)
		end
	end)
	task.spawn(function()
		local panel = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Upgrade")
		local content = panel:WaitForChild("Content")
		local function refresh()
			task.defer(self.refreshAll, self) -- once DataController has stored the new value
		end
		for statName, stat in self.Config.Stats do
			self.Rows[statName] = content:WaitForChild(statName)
			self:watchLock(self.Rows[statName], statName)
			self:refreshRow(statName)
			-- Health Limit also unlocks more Health, so every row refreshes.
			self.DataController:GetValueChangedSignal(stat.DataKey):Connect(refresh)
		end
		self.DataController:GetValueChangedSignal("Cash"):Connect(refresh)
		self.DataController:GetValueChangedSignal("BonusHealth"):Connect(refresh) -- a Health pack
		self.MonetizationController.PriceChanged:Connect(refresh)
		panel:GetPropertyChangedSignal("Visible"):Connect(refresh)
		while panel.Parent do
			task.wait(panelConfig.Refresh)
			if panel.Visible then
				self:refreshAll()
			end
		end
	end)
end

return StatUpgradeController
