-- Roblox Services
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.counterEffectsConfig)

-- Essentials
local player = Players.LocalPlayer
local sfx = SoundService:WaitForChild("src"):WaitForChild("Sfx")
local alignments = {
	[Enum.TextXAlignment.Left] = 0,
	[Enum.TextXAlignment.Center] = 0.5,
	[Enum.TextXAlignment.Right] = 1,
}

-- Helper Functions
local function tween(instance: Instance, seconds: number, goal, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function findSound(path: string?): Sound?
	local sound = sfx
	for _, name in string.split(path or "", "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	return if sound and sound:IsA("Sound") then sound else nil
end

local function playSound(sound: Sound?)
	if sound and sound.SoundId ~= "" then
		soundHandler:play(sound, { Parent = SoundService, PlayOver = true })
	end
end

-->
local CounterDisplayController = knit.CreateController({
	Name = "CounterDisplayController",
	Counters = {}, -- [name]: counter state
})

-- Private Methods
function CounterDisplayController:format(counter, amount: number): string
	return counter.Settings.Prefix .. NumberShortner(math.floor(amount))
end

function CounterDisplayController:setDisplayed(counter, amount: number)
	counter.Displayed = amount
	counter.Value.Text = self:format(counter, amount)
end

-- Where the counter's text actually sits inside its label, relative to the effects layer.
function CounterDisplayController:textBounds(counter): (Vector2, Vector2)
	local value = counter.Value
	local size = value.TextBounds
	local free = value.AbsoluteSize - size
	local corner = value.AbsolutePosition
		- self.Effects.AbsolutePosition
		+ Vector2.new(free.X * alignments[value.TextXAlignment], free.Y / 2)
	return corner, size
end

-- Rolls the shown number toward the real value over a time window.
function CounterDisplayController:countTo(counter, target: number, seconds: number)
	if counter.CountConnection then
		counter.CountConnection:Disconnect()
	end

	local from = counter.Displayed
	local elapsed = 0
	counter.CountConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
		elapsed += deltaTime
		local alpha = math.clamp(elapsed / seconds, 0, 1)
		local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		self:setDisplayed(counter, from + (target - from) * eased)
		if alpha >= 1 then
			counter.CountConnection:Disconnect()
			counter.CountConnection = nil
		end
	end)
end

function CounterDisplayController:pop(counter, scale: number)
	counter.Scale.Scale = scale
	tween(counter.Scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

function CounterDisplayController:glow(counter)
	local color = counter.Settings.GainColor
	local glow = counter.Value:Clone()
	glow.Name = "Glow"
	glow.ZIndex = counter.Value.ZIndex - 1
	glow.TextColor3 = color
	glow.TextTransparency = 0.35
	for _, child in glow:GetChildren() do
		if child:IsA("UIScale") then
			child:Destroy()
		end
	end
	local outline = glow:FindFirstChildOfClass("UIStroke")
	if outline then
		outline.Color = color
		outline.Thickness *= 5
		outline.Transparency = 0.35
		tween(outline, 0.5, { Transparency = 1 })
	end
	local scale = Instance.new("UIScale")
	scale.Parent = glow
	glow.Parent = counter.Value.Parent

	tween(scale, 0.5, { Scale = 1.25 })
	tween(glow, 0.5, { TextTransparency = 1 }).Completed:Once(function()
		glow:Destroy()
	end)
end

function CounterDisplayController:makeText(text: string, color: Color3, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.FontFace = config.Font
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Size = UDim2.fromOffset(size * 3, size)
	label.ZIndex = 20

	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = math.max(size * 0.08, 1.5)
	outline.Parent = label
	return label
end

-- The counter's sparkle symbol bursts out of it and drifts away.
function CounterDisplayController:sparkle(counter)
	local origin, size = self:textBounds(counter)
	local height = size.Y

	for _ = 1, config.Sparkles do
		local start = origin + Vector2.new(math.random() * size.X, math.random() * size.Y)
		local direction = Vector2.new(math.random() * 2 - 1, -math.random() - 0.3).Unit
		local distance = height * (0.9 + math.random() * 0.9)

		local symbolSize = height * (0.45 + math.random() * 0.25)
		local sign = self:makeText(counter.Settings.Sparkle, counter.Settings.GainColor, symbolSize)
		sign.Size = UDim2.fromOffset(symbolSize, symbolSize)
		sign.Position = UDim2.fromOffset(start.X, start.Y)
		sign.Rotation = math.random(-30, 30)
		local scale = Instance.new("UIScale")
		scale.Scale = 0.3
		scale.Parent = sign
		sign.Parent = self.Effects

		local life = 0.55 + math.random() * 0.3
		local finish = start + direction * distance
		tween(sign, life, { Position = UDim2.fromOffset(finish.X, finish.Y), Rotation = sign.Rotation + math.random(-90, 90) })
		tween(scale, life * 0.35, { Scale = 1.1 }, Enum.EasingStyle.Back).Completed:Once(function()
			tween(scale, life * 0.65, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		task.delay(life, function()
			sign:Destroy()
		end)
	end
end

-- "+1.5K" rising next to the number, or "-500" dropping away.
function CounterDisplayController:floatAmount(counter, change: number)
	local gained = change > 0
	local origin, size = self:textBounds(counter)
	local height = size.Y

	local label = self:makeText(
		(gained and "+" or "-") .. self:format(counter, math.abs(change)),
		gained and counter.Settings.GainColor or counter.Settings.LossColor,
		height * 0.6
	)
	-- Just right of the number.
	local width = label.Size.X.Offset
	local start = origin + Vector2.new(size.X + height * 0.35 + width / 2, height * 0.5)
	label.Position = UDim2.fromOffset(start.X, start.Y)
	label.Parent = self.Effects

	local finish = start + Vector2.new(0, gained and -height * 0.8 or height * 0.8)
	tween(label, 0.9, { Position = UDim2.fromOffset(finish.X, finish.Y) })
	tween(label, 0.9, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(label.UIStroke, 0.9, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Once(function()
		label:Destroy()
	end)
end

-- The counter's particles (config.Burst) bursting out of your character.
function CounterDisplayController:burst(counter)
	local name = counter.Settings.Burst
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("Vfx")
	local template = name and vfx and vfx:FindFirstChild(name)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not template or not template:IsA("ParticleEmitter") or not root then
		return
	end
	local emitter = template:Clone()
	emitter.Parent = root
	emitter:Emit(config.Burst.Count)
	Debris:AddItem(emitter, config.Burst.Life)
end

-- All at once: the sound, the number popping and glowing, sparkles, particles and the "+1.5K", while it counts up.
function CounterDisplayController:gain(counter, change: number)
	playSound(counter.GainSound)
	self:burst(counter)
	knit.GetController("CelebrationController"):CenterPopup(`+{self:format(counter, change)}`, counter.Settings.GainColor)
	self:pop(counter, 1.22)
	self:glow(counter)
	self:sparkle(counter)
	self:floatAmount(counter, change)
	self:countTo(counter, counter.Current, config.Gain.CountTime)
end

function CounterDisplayController:lose(counter, change: number)
	playSound(counter.LossSound)
	self:countTo(counter, counter.Current, config.CountTime)
	self:floatAmount(counter, change)

	-- Flash and shake.
	counter.Value.TextColor3 = counter.Settings.LossColor
	tween(counter.Value, 0.45, { TextColor3 = counter.BaseColor })

	if counter.ShakeConnection then
		counter.ShakeConnection:Disconnect()
	end
	local base = counter.BasePosition
	local strength = counter.Value.AbsoluteSize.Y * 0.12
	local elapsed = 0
	counter.ShakeConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
		elapsed += deltaTime
		local decay = math.max(1 - elapsed / 0.35, 0)
		counter.Value.Position = base + UDim2.fromOffset(math.sin(elapsed * 60) * strength * decay, 0)
		counter.Value.Rotation = math.sin(elapsed * 45) * 4 * decay
		if decay <= 0 then
			counter.ShakeConnection:Disconnect()
			counter.ShakeConnection = nil
			counter.Value.Position = base
			counter.Value.Rotation = 0
		end
	end)
end

-- passive: income that ticks in by itself; it just counts up, the effects are for gains you earned.
function CounterDisplayController:onChanged(counter, value: number, passive: boolean?)
	local change = value - counter.Current
	counter.Current = value
	-- Infinite (or not a number) amounts can't count up: infinity minus infinity is nothing. Shown as they are.
	if change ~= change or math.abs(value) == math.huge then
		if counter.CountConnection then
			counter.CountConnection:Disconnect()
			counter.CountConnection = nil
		end
		self:setDisplayed(counter, value)
		return
	end
	if change == 0 then
		return
	end

	if change < 0 then
		self:lose(counter, change)
		return
	end

	if passive then
		self:countTo(counter, value, config.CountTime)
		return
	end

	-- Gains in quick succession skip the effects and just count up, for as long as they keep coming.
	local now = os.clock()
	local sinceLastGain = now - counter.LastGain
	counter.LastGain = now
	if sinceLastGain < config.Gain.Cooldown then
		playSound(counter.GainSound) -- every earned gain is heard (each its own copy, so they overlap)
		self:countTo(counter, value, config.CountTime)
		self:pop(counter, 1.1)
		return
	end

	self:gain(counter, change)
end

function CounterDisplayController:setupCounter(name: string, settings, value: TextLabel)
	local dataController = knit.GetController("DataController")

	-- Grow the number from its vertical middle so pops don't push it downward.
	local anchor = value.AnchorPoint
	local shift = 0.5 - anchor.Y
	value.Position += UDim2.new(0, 0, value.Size.Y.Scale * shift, value.Size.Y.Offset * shift)
	value.AnchorPoint = Vector2.new(anchor.X, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = value

	-- A text size cap would stop the text growing with the UIScale, so it grows along with it.
	local limit = value:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		local baseMax = limit.MaxTextSize
		scale:GetPropertyChangedSignal("Scale"):Connect(function()
			limit.MaxTextSize = math.max(1, math.round(baseMax * scale.Scale))
		end)
	end

	local counter = {
		Settings = settings,
		Value = value,
		Scale = scale,
		BaseColor = value.TextColor3,
		BasePosition = value.Position,
		GainSound = findSound(settings.GainSound),
		LossSound = findSound(settings.LossSound),
		Current = dataController:GetValue(settings.DataKey),
		Displayed = 0,
		LastGain = 0,
	}
	self.Counters[name] = counter
	self:setDisplayed(counter, counter.Current)

	-- A service signal that also says whether the change was passive (CashService.CashChanged), or the data.
	local source = settings.ChangedSignal
	if source then
		knit.GetService(source.Service)[source.Signal]:Connect(function(newValue: number, _, passive: boolean?)
			self:onChanged(counter, newValue, passive)
		end)
	else
		dataController:GetValueChangedSignal(settings.DataKey):Connect(function(newValue: number)
			self:onChanged(counter, newValue)
		end)
	end
end

-- LifeCycle
function CounterDisplayController:KnitStart()
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")

		-- A full-screen layer for the sparkles and floating amounts, matching the HUD's coordinate space.
		self.Effects = Instance.new("ScreenGui")
		self.Effects.Name = "CounterEffects"
		self.Effects.ResetOnSpawn = false
		self.Effects.IgnoreGuiInset = hud.IgnoreGuiInset
		self.Effects.ScreenInsets = hud.ScreenInsets
		self.Effects.DisplayOrder = hud.DisplayOrder + 20
		self.Effects.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		self.Effects.Parent = player.PlayerGui

		-- Counters can sit anywhere in the Hud (Cash is in Hud.Stats, over the health bar).
		local function findCounter(name: string): TextLabel
			local label = hud:FindFirstChild(name, true)
			while not label do
				hud.DescendantAdded:Wait()
				label = hud:FindFirstChild(name, true)
			end
			return label
		end
		for name, settings in config.Counters do
			task.spawn(function()
				self:setupCounter(name, settings, findCounter(name))
			end)
		end
	end)
end

return CounterDisplayController
