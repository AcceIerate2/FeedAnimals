-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.celebrationConfig)

-- Essentials
local player = Players.LocalPlayer
local random = Random.new()

-->
-- Big moments made to feel big (celebrationConfig): the "+$1.2K" in the middle of the screen, and confetti.
-- Both go in their own full-screen layer over the HUD, made here (like the HUD counters' effects layer).
local CelebrationController = knit.CreateController({
	Name = "CelebrationController",
	Pieces = {}, -- confetti in the air: { Frame, Position, Velocity, Spin, Born, Life }
	Popups = {}, -- [lane]: the centre popup showing in it
})

-- Public Methods
-- text (rich text) popping up in the middle of the screen in color; a new one replaces the last in its lane.
-- lane: 0 (the default, cash) or 1, 2... for others shown at the same time (Fruits), each one popup lower.
function CelebrationController:CenterPopup(text: string, color: Color3, lane: number?)
	local settings = config.CenterPopup
	local layer = self:layer()
	local row = lane or 0
	local previous = self.Popups[row]
	if previous then
		previous:Destroy()
	end

	local height = layer.AbsoluteSize.Y * settings.Height
	local position = settings.Position + UDim2.fromScale(0, settings.Height * settings.LaneGap * row)
	local label = Instance.new("TextLabel")
	label.Name = "CenterPopup"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = UDim2.new(0.9, 0, 0, height)
	label.BackgroundTransparency = 1
	label.FontFace = settings.Font
	label.RichText = true
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.ZIndex = 50
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = math.max(height * settings.Outline, 2)
	outline.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = label
	label.Parent = layer
	self.Popups[row] = label

	TweenService:Create(scale, TweenInfo.new(settings.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local life = settings.PopTime + settings.Hold + settings.FadeTime
	TweenService:Create(label, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = position - UDim2.fromScale(0, settings.Rise),
	}):Play()
	task.delay(settings.PopTime + settings.Hold, function()
		if label.Parent then
			local fade = TweenInfo.new(settings.FadeTime)
			TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
			TweenService:Create(outline, fade, { Transparency = 1 }):Play()
		end
	end)
	task.delay(life, function()
		label:Destroy()
		if self.Popups[row] == label then
			self.Popups[row] = nil
		end
	end)
end

-- Confetti bursting up from both bottom corners, with its sound.
function CelebrationController:Confetti()
	local settings = config.Confetti
	local layer = self:layer()
	local screen = layer.AbsoluteSize
	local now = os.clock()
	for i = 1, settings.Count do
		local fromLeft = i % 2 == 0
		-- Aimed up and in from its corner (65 degrees up), spread a little.
		local angle = math.rad(65 + random:NextNumber(-settings.Spread, settings.Spread))
		local speed = random:NextNumber(settings.Speed.Min, settings.Speed.Max) * screen.Y
		local velocity = Vector2.new(math.cos(angle) * (if fromLeft then 1 else -1), -math.sin(angle)) * speed

		local piece = Instance.new("Frame")
		piece.Name = "Confetti"
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = settings.Colors[random:NextInteger(1, #settings.Colors)]
		piece.Size = UDim2.fromOffset(settings.Size.X * screen.Y, settings.Size.Y * screen.Y)
		piece.Rotation = random:NextNumber(0, 360)
		piece.ZIndex = 40
		local position = Vector2.new(if fromLeft then 0 else screen.X, screen.Y)
		piece.Position = UDim2.fromOffset(position.X, position.Y)
		piece.Parent = layer
		table.insert(self.Pieces, {
			Frame = piece,
			Position = position,
			Velocity = velocity,
			Spin = random:NextNumber(-540, 540),
			Born = now,
			Life = random:NextNumber(settings.Life.Min, settings.Life.Max),
		})
	end

	local sound = SoundService.src.Sfx
	for _, name in string.split(settings.Sound, "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	if sound and sound:IsA("Sound") then
		soundHandler:play(sound, { PlayOver = true, Parent = SoundService })
	end

	if not self.Moving then
		self.Moving = RunService.RenderStepped:Connect(function(deltaTime: number)
			self:move(deltaTime)
		end)
	end
end

-- Private Methods
function CelebrationController:layer(): ScreenGui
	if self.Layer and self.Layer.Parent then
		return self.Layer
	end
	local layer = Instance.new("ScreenGui")
	layer.Name = "Celebration"
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = true
	layer.DisplayOrder = 50
	layer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	layer.Parent = player:WaitForChild("PlayerGui")
	self.Layer = layer
	return layer
end

-- Confetti flying, slowing, falling, spinning and fading over the last third of its life.
function CelebrationController:move(deltaTime: number)
	local settings = config.Confetti
	local gravity = settings.Gravity * self.Layer.AbsoluteSize.Y
	local keep = settings.Drag ^ deltaTime
	local now = os.clock()
	for i = #self.Pieces, 1, -1 do
		local piece = self.Pieces[i]
		local age = (now - piece.Born) / piece.Life
		if age >= 1 then
			piece.Frame:Destroy()
			table.remove(self.Pieces, i)
		else
			piece.Velocity = piece.Velocity * keep + Vector2.new(0, gravity * deltaTime)
			piece.Position += piece.Velocity * deltaTime
			piece.Frame.Position = UDim2.fromOffset(piece.Position.X, piece.Position.Y)
			piece.Frame.Rotation += piece.Spin * deltaTime
			piece.Frame.BackgroundTransparency = math.clamp((age - 2 / 3) * 3, 0, 1)
		end
	end
	if #self.Pieces == 0 and self.Moving then
		self.Moving:Disconnect()
		self.Moving = nil
	end
end

return CelebrationController
