-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).DamageFlash

-- Essentials
local player = Players.LocalPlayer

-->
-- Getting hurt flashes a red glow round the screen (StarterGui.DamageFlash.Vignette; uiFeelConfig.DamageFlash),
-- like Roblox's own low-health one but on every hit: stronger the bigger the hit.
local DamageFlashController = knit.CreateController({
	Name = "DamageFlashController",
	Tween = nil, -- the fade playing
})

-- Private Methods
function DamageFlashController:flash(vignette: ImageLabel, lost: number, maxHealth: number)
	local share = if maxHealth > 0 then lost / maxHealth else 1
	local strength = config.Min + (config.Max - config.Min) * math.clamp(share / config.Share, 0, 1)
	if self.Tween then
		self.Tween:Cancel()
	end
	-- (a hit while it's still showing never makes it dimmer)
	local start = math.min(vignette.ImageTransparency, 1 - strength)
	local comeIn = TweenService:Create(vignette, TweenInfo.new(config.FlashTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		ImageTransparency = start,
	})
	local fade = TweenService:Create(vignette, TweenInfo.new(config.FadeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
		ImageTransparency = 1,
	})
	comeIn.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			self.Tween = fade
			fade:Play()
		end
	end)
	self.Tween = comeIn
	comeIn:Play()
end

function DamageFlashController:watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("DamageFlash", 10)
	local vignette = gui and gui:FindFirstChild("Vignette")
	if not humanoid or not humanoid:IsA("Humanoid") or not vignette or not vignette:IsA("ImageLabel") then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last and health > 0 then
			self:flash(vignette, last - health, humanoid.MaxHealth)
		end
		last = health
	end)
end

-- LifeCycle
function DamageFlashController:KnitStart()
	if player.Character then
		task.spawn(self.watch, self, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		self:watch(character)
	end)
end

return DamageFlashController
