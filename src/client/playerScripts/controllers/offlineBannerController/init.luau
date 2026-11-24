-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local offlineConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.offlineConfig)

-- Essentials
local player = Players.LocalPlayer
local settings = offlineConfig.Banner

-->
-- The offline banner at the top (StarterGui.Hud.OfflineEarnings, offlineConfig.Banner): "You earn $X/Day offline!"
-- (X: the OfflineCashMax attribute AnimalService keeps), fading smoothly in while they're on their own plot and out
-- when they leave it. Hidden during the tutorial and while it would say $0.
local OfflineBannerController = knit.CreateController({
	Name = "OfflineBannerController",
	Shown = false,
})

-- Private Methods
function OfflineBannerController:onPlot(): boolean
	local plot = self.PlotController:GetPlot()
	local area = plot and PlotArea.Get(plot)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not area or not root then
		return false
	end
	local height = root.Position.Y - area.Center.Y
	return PlotArea.Contains(area, root.Position) and height >= -5 and height <= settings.AboveFloor
end

function OfflineBannerController:setText(amount: number)
	local cash = `<font color="{settings.CashColor}">${NumberShortner(math.round(amount))}</font>`
	self.Label.Text = (string.gsub(settings.Text, "{Cash}", function()
		return cash
	end))
end

function OfflineBannerController:setShown(shown: boolean)
	if shown == self.Shown then
		return
	end
	self.Shown = shown
	local info = TweenInfo.new(settings.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if shown then
		self.Label.Visible = true
	end
	TweenService:Create(self.Label, info, { TextTransparency = if shown then self.TextTransparency else 1 }):Play()
	if self.Stroke then
		TweenService:Create(self.Stroke, info, { Transparency = if shown then self.StrokeTransparency else 1 }):Play()
	end
	if not shown then
		task.delay(settings.FadeTime, function()
			if not self.Shown then
				self.Label.Visible = false
			end
		end)
	end
end

function OfflineBannerController:refresh()
	local amount = player:GetAttribute("OfflineCashMax")
	amount = if typeof(amount) == "number" then amount else 0
	if amount > 0 then
		self:setText(amount)
	end
	local tutorialDone = self.DataController:GetValue("TutorialDone") == true
	self:setShown(amount > 0 and tutorialDone and self:onPlot())
end

-- LifeCycle
function OfflineBannerController:KnitStart()
	self.PlotController = knit.GetController("PlotController")
	self.DataController = knit.GetController("DataController")
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local label = hud:WaitForChild("OfflineEarnings", 30)
		if not label then
			warn("[OfflineBannerController] StarterGui.Hud.OfflineEarnings is missing")
			return
		end
		self.Label = label
		self.Stroke = label:FindFirstChildOfClass("UIStroke")
		-- How see-through it's made in Studio is what it fades in to.
		self.TextTransparency = label.TextTransparency
		self.StrokeTransparency = if self.Stroke then self.Stroke.Transparency else 0
		label.TextTransparency = 1
		if self.Stroke then
			self.Stroke.Transparency = 1
		end
		label.Visible = false
		while label.Parent do
			local ok, err = pcall(self.refresh, self)
			if not ok then
				warn(`[OfflineBannerController] {err}`)
			end
			task.wait(settings.CheckInterval)
		end
	end)
end

return OfflineBannerController
