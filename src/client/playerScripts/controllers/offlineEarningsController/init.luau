-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local offlineConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.offlineConfig)

-- Essentials
local player = Players.LocalPlayer
local panelName = "OfflineEarnings"
local robuxGlyph = utf8.char(0xE002)
local timeColor = Color3.fromRGB(255, 210, 51)
local cashColor = Color3.new(1, 1, 1) -- white (its Shine gradient in Studio gives it the gold), on the green cash card
local countTween = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local pulseTween = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

-- Helper Functions
-- "2h 5m", "21m 20s", "45s"
local function awayText(seconds: number): string
	seconds = math.floor(seconds)
	local hours, minutes = seconds // 3600, (seconds % 3600) // 60
	if hours > 0 then
		return `{hours}h {minutes}m`
	elseif minutes > 0 then
		return `{minutes}m {seconds % 60}s`
	end
	return `{seconds}s`
end

local notify = notificationConfig.Make

-->
-- The Welcome Back panel (StarterGui.Panels.OfflineEarnings, made in Studio): when you join with cash your animals
-- earned while you were away (OfflineService, offlineConfig), it opens and shows how long you were gone and how much.
-- Okay! claims it; Double it! buys twice as much with Robux. Closing it any other way claims it too.
local OfflineEarningsController = knit.CreateController({
	Name = "OfflineEarningsController",
	Claiming = false,
})

-- Public Methods
function OfflineEarningsController:Claim()
	if self.Claiming or self:pending() <= 0 then
		return
	end
	self.Claiming = true
	self.OfflineService
		:Claim()
		:andThen(function(response)
			if response.Status then
				self.NotificationController:Push(notify(`Claimed {notificationConfig.Cash(response.Amount)}!`, "Accept"))
			else
				self.NotificationController:Push(notify(response.Reason, "Decline"))
			end
			self:close()
		end)
		:catch(warn)
		:finally(function()
			self.Claiming = false
		end)
end

function OfflineEarningsController:Double()
	local productId = offlineConfig.DoubleProductId
	if not productId or productId == 0 then
		self.NotificationController:Push(notify(`Doubling {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase("Product", productId, "OfflineEarnings")
end

-- Private Methods
function OfflineEarningsController:pending(): number
	return self.DataController:GetValue("PendingOfflineCash") or 0
end

function OfflineEarningsController:close()
	if self.PanelController.ActivePanel == panelName and self.Panel.Visible then
		self.PanelController:TogglePanel(panelName)
	end
end

-- "Double it! 29": with Roblox's live price.
function OfflineEarningsController:showPrice(panel: GuiObject)
	local label = panel.Double:FindFirstChild("Label")
	if not label then
		return
	end
	local price = self.MonetizationController:PriceText("Product", offlineConfig.DoubleProductId, offlineConfig.DoubleDisplayPrice)
	label.Text = `Double it! {robuxGlyph}{price}`
end

-- Fills it in and opens it (counting the amount up from 0).
function OfflineEarningsController:show()
	local amount = self:pending()
	if amount <= 0 then
		self:close()
		return
	end
	local panel = self.Panel
	local seconds = self.DataController:GetValue("LastOfflineSeconds") or 0
	panel.Subtitle.RichText = true
	panel.Subtitle.Text = `You were offline for <font color="#{timeColor:ToHex()}">{awayText(seconds)}</font>`
	local label = panel.Reward.Amount
	self.Shown.Value = 0
	TweenService:Create(self.Shown, countTween, { Value = amount }):Play()
	label.TextColor3 = cashColor
	if self.PanelController.ActivePanel ~= panelName or not panel.Visible then
		self.PanelController:TogglePanel(panelName)
	end
end

function OfflineEarningsController:setupPanel()
	local panel = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild(panelName, 30)
	if not panel then
		warn(`[OfflineEarningsController] StarterGui.Panels.{panelName} is missing`)
		return
	end
	self.Panel = panel
	local reward = panel:WaitForChild("Reward")
	local label = reward:WaitForChild("Amount")

	-- The amount counts up as it opens.
	self.Shown = Instance.new("NumberValue")
	self.Shown.Changed:Connect(function(value: number)
		label.Text = `+${NumberShortner(math.round(value))}`
	end)

	-- The rays turn slowly behind the cash; the amount and Double it! breathe.
	local rays = reward:FindFirstChild("Rays")
	if rays then
		TweenService:Create(rays, TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	end
	for _, pulse in { label:FindFirstChild("Pulse"), panel.Double:FindFirstChild("Pulse") } do
		if pulse then
			TweenService:Create(pulse, pulseTween, { Scale = 1.06 }):Play()
		end
	end

	-- Shut without pressing Okay! (another panel opened over it): they still get them.
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible and self:pending() > 0 then
			self:Claim()
		end
	end)

	self:showPrice(panel)
	self.MonetizationController.PriceChanged:Connect(function()
		self:showPrice(panel)
	end)

	self.DataController:GetValueChangedSignal("PendingOfflineCash"):Connect(function()
		self:show()
	end)
	self:show()
end

-- LifeCycle
function OfflineEarningsController:KnitInit()
	self.OfflineService = knit.GetService("OfflineService")
	self.DataController = knit.GetController("DataController")
	self.PanelController = knit.GetController("PanelController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
end

function OfflineEarningsController:KnitStart()
	self.OfflineService.Notify:Connect(function(notificationData)
		self.NotificationController:Push(notificationData)
	end)
	task.spawn(function()
		player:WaitForChild("ClientReady") -- the panel system is listening
		self:setupPanel()
	end)
end

return OfflineEarningsController
