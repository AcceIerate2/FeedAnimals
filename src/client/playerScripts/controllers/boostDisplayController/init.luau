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
-- multiplier and how long until it next drops, popping in when it starts and gone when it ends.
local BoostDisplayController = knit.CreateController({
	Name = "BoostDisplayController",
	Entries = {}, -- [boost name]: its entry
})

-- Private Methods
function BoostDisplayController:refresh()
	local now = workspace:GetServerTimeNow()
	for index, boost in config.Boosts do
		local untilTime = player:GetAttribute(boost.Until)
		local left = if typeof(untilTime) == "number" then math.ceil(untilTime - now) else 0
		local entry = self.Entries[boost.Name]
		if left <= 0 then
			if entry then
				entry:Destroy()
				self.Entries[boost.Name] = nil
			end
			continue
		end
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
		end
		local multiplier = boost.Multiplier and player:GetAttribute(boost.Multiplier)
		entry.Multiplier.Text = `x{if typeof(multiplier) == "number" then multiplier else boost.Default}`
		entry.Timer.Text = if left >= 3600
			then string.format("%d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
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
