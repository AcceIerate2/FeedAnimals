-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).HudBadge

-- Essentials
local player = Players.LocalPlayer

-->
-- The red badges in the top right of HUD buttons (a frame named Badge on a Hud button, e.g. Index's count): while
-- one's showing, every Interval seconds it pops up and shakes a little, so it catches the eye (uiFeelConfig.HudBadge).
local HudBadgeController = knit.CreateController({
	Name = "HudBadgeController",
})

-- Private Methods
-- Swells and rocks side to side a few times, then settles back.
function HudBadgeController:nudge(badge: GuiObject)
	local scale = badge:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = badge
	end
	local half = config.Time / 2
	local up = TweenService:Create(scale, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = config.PopScale })
	up.Completed:Once(function()
		TweenService:Create(scale, TweenInfo.new(half, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	up:Play()

	-- Rocking: left, right... smaller each time, back to straight.
	task.spawn(function()
		local step = config.Time / (config.Shakes * 2 + 1)
		for index = 1, config.Shakes * 2 do
			local fade = 1 - (index - 1) / (config.Shakes * 2)
			local angle = config.ShakeAngle * fade * (if index % 2 == 1 then -1 else 1)
			TweenService:Create(badge, TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Rotation = angle }):Play()
			task.wait(step)
		end
		TweenService:Create(badge, TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	end)
end

-- Every badge on the HUD's buttons that's showing right now.
function HudBadgeController:showingBadges(hud: Instance): { GuiObject }
	local badges = {}
	for _, button in hud:GetChildren() do
		local badge = button:FindFirstChild("Badge")
		if badge and badge:IsA("GuiObject") and badge.Visible and button:IsA("GuiObject") and button.Visible then
			table.insert(badges, badge)
		end
	end
	return badges
end

-- LifeCycle
function HudBadgeController:KnitStart()
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud", 30)
		if not hud then
			return
		end
		while hud.Parent do
			task.wait(config.Interval)
			for _, badge in self:showingBadges(hud) do
				self:nudge(badge)
			end
		end
	end)
end

return HudBadgeController
