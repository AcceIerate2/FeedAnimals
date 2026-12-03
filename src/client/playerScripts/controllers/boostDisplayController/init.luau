-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.boostDisplayConfig)

-- Essentials
local player = Players.LocalPlayer

-->
-- Running boosts, bottom right (boostDisplayConfig, StarterGui.Hud.Boosts): an entry per boost with its icon, its
-- multiplier and how long until it next drops (no timer for one bought for good), popping in when it starts and gone
-- when it ends.
local BoostDisplayController = knit.CreateController({
	Name = "BoostDisplayController",
	Entries = {}, -- [boost name]: its entry
	Last = {}, -- [boost name]: { Multiplier, Until } as last shown, to see it go up
})

-- Private Methods
-- Tapping the entry prompts its purchase (boostDisplayConfig Buy), with a little squash.
function BoostDisplayController:makeTappable(entry: GuiObject, scale: UIScale, buy: string)
	local button = Instance.new("TextButton")
	button.Name = "Tap"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = entry.ZIndex + 10
	button.Parent = entry
	local press = TweenInfo.new(config.PressTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local spring = TweenInfo.new(config.PressTime * 2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, press, { Scale = config.PressScale }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, spring, { Scale = 1 }):Play()
	end)
	button.Activated:Connect(function()
		TweenService:Create(scale, spring, { Scale = 1 }):Play()
		if buy == "FruitBoost" then
			knit.GetController("TreeController"):BuyFruitBoost("BoostDisplay")
		end
	end)
end

-- It went up: swells and springs back (boostDisplayConfig UpdatePop).
function BoostDisplayController:pop(entry: GuiObject)
	local scale = entry:FindFirstChildOfClass("UIScale")
	if not scale then
		return
	end
	local pop = config.UpdatePop
	local up = TweenService:Create(scale, TweenInfo.new(pop.Time * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = pop.Scale })
	up.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			TweenService:Create(scale, TweenInfo.new(pop.Time * 0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	up:Play()
end

function BoostDisplayController:refresh()
	local now = workspace:GetServerTimeNow()
	for index, boost in config.Boosts do
		local untilTime = player:GetAttribute(boost.Until)
		local left = if typeof(untilTime) == "number" then math.ceil(untilTime - now) else 0
		local multiplier = boost.Multiplier and player:GetAttribute(boost.Multiplier)
		local forGood = boost.Permanent and typeof(multiplier) == "number" and multiplier > 1
		local entry = self.Entries[boost.Name]
		-- Always: with nothing running it still shows, as x1.
		if boost.Always and left <= 0 and not forGood then
			multiplier = 1
		elseif left <= 0 and not forGood then
			if entry then
				entry:Destroy()
				self.Entries[boost.Name] = nil
			end
			continue
		end
		local isNew = entry == nil
		if not entry then
			entry = self.Template:Clone()
			entry.Name = boost.Name
			entry.LayoutOrder = index
			entry.Icon.Image = boost.Icon
			entry.Visible = true
			entry.Parent = self.Box
			self.Entries[boost.Name] = entry
			local scale = Instance.new("UIScale")
			scale.Scale = 0
			scale.Parent = entry
			TweenService:Create(scale, TweenInfo.new(config.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			if boost.Buy then
				self:makeTappable(entry, scale, boost.Buy)
			end
		end
		-- Bought: a bigger multiplier, or its end jumped later (more than the timer's own ticking).
		local last = self.Last[boost.Name]
		local shownMultiplier = if typeof(multiplier) == "number" then multiplier else 1
		local shownUntil = if typeof(untilTime) == "number" then untilTime else 0
		if last and not isNew and (shownMultiplier > last.Multiplier or shownUntil > last.Until + 1) then
			self:pop(entry)
		end
		self.Last[boost.Name] = { Multiplier = shownMultiplier, Until = shownUntil }
		local multiplierText = `x{if typeof(multiplier) == "number" then multiplier else boost.Default}`
		entry.Multiplier.Text = multiplierText
		-- No timer (bought for good): the multiplier shows big where the timer goes ("x32" beside the icon), and the
		-- entry is only as wide as that, so it sits right in the corner.
		local timed = left > 0
		entry.Multiplier.Visible = timed
		local aspect = entry:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect then
			local full = aspect:GetAttribute("FullAspect") or aspect.AspectRatio
			aspect:SetAttribute("FullAspect", full)
			aspect.AspectRatio = if timed then full else config.NoTimerAspect
		end
		entry.Timer.Text = if not timed
			then multiplierText
			elseif left >= 3600 then string.format("%d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
			else string.format("%d:%02d", left // 60, left % 60)
	end
end

-- LifeCycle
function BoostDisplayController:KnitStart()
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local box = hud:WaitForChild("Boosts", 30)
		local template = box and box:WaitForChild("BoostTemplate", 10)
		if not template then
			warn("[BoostDisplayController] StarterGui.Hud.Boosts.BoostTemplate is missing")
			return
		end
		self.Box, self.Template = box, template
		template.Visible = false
		local preview = box:FindFirstChild("Preview") -- (only there to see it in Studio)
		if preview then
			preview:Destroy()
		end
		while box.Parent do
			local ok, err = pcall(self.refresh, self)
			if not ok then
				warn(`[BoostDisplayController] {err}`)
			end
			task.wait(config.UpdateInterval)
		end
	end)
end

return BoostDisplayController
