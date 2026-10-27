-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local raysSpinTime = 10 -- seconds per turn of the glow behind product buttons
local healthFeel = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).HealthBar
local healthTweenInfo = TweenInfo.new(healthFeel.Time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Essentials
local player = Players.LocalPlayer

-->
local HudController = knit.CreateController({
	Name = "HudController",
	HealthConnections = {},
})

-- Private Methods
-- SpinDirection = -1 on a rays image turns it the other way.
function HudController:spinRays(rays: GuiObject)
	local direction = rays:GetAttribute("SpinDirection") or 1
	rays.Rotation = 0
	TweenService:Create(
		rays,
		TweenInfo.new(raysSpinTime, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = 360 * direction }
	):Play()
end

-- Hud.Stats.Health shows the character's Health/MaxHealth, following it through every respawn.
function HudController:bindHealth(character: Model)
	for _, connection in self.HealthConnections do
		connection:Disconnect()
	end
	table.clear(self.HealthConnections)

	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end

	local bar = self.HealthBar
	local function refresh()
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		local health = math.clamp(humanoid.Health, 0, maxHealth)
		bar.Value.Text = `{NumberShortner(math.ceil(health))}/{NumberShortner(math.ceil(maxHealth))}`
		local size = UDim2.fromScale(health / maxHealth, 1)
		if healthFeel.Time <= 0 then
			bar.Fill.Size = size
		else
			TweenService:Create(bar.Fill, healthTweenInfo, { Size = size }):Play()
		end
	end
	refresh()
	table.insert(self.HealthConnections, humanoid.HealthChanged:Connect(refresh))
	table.insert(self.HealthConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh))
end

-- LifeCycle
function HudController:KnitStart()
	for _, rays in CollectionService:GetTagged("SpinningRays") do
		self:spinRays(rays)
	end
	CollectionService:GetInstanceAddedSignal("SpinningRays"):Connect(function(rays)
		self:spinRays(rays)
	end)

	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		self.HealthBar = hud:WaitForChild("Stats"):WaitForChild("Health"):WaitForChild("Bar")
		player.CharacterAdded:Connect(function(character)
			self:bindHealth(character)
		end)
		if player.Character then
			self:bindHealth(player.Character)
		end
	end)
end

return HudController
