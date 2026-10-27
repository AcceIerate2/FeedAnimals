-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local PvpArea = require(ReplicatedStorage.src.utility.pvpArea)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.zoneSignConfig)

-- Essentials
local player = Players.LocalPlayer
local sfx = SoundService:WaitForChild("src"):WaitForChild("Sfx")

-- Helper Functions
-- A path under Sfx ("UI/Whoosh") or an asset id.
local function findSound(source: string): Sound?
	if source:find("^rbxassetid://") then
		local sound = Instance.new("Sound")
		sound.SoundId = source
		return sound
	end
	local sound = sfx
	for _, name in string.split(source, "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	return if sound and sound:IsA("Sound") then sound else nil
end

-->
-- The Safe Zone / PVP Zone sign at the top right: follows whether you're in the PvP area (PvpArea), and on
-- each change pops the new board up in the middle of the screen and flies it into the sign's place.
local ZoneSignController = knit.CreateController({
	Name = "ZoneSignController",
	InPvp = false,
	Transition = nil, -- the board flying in right now, if any
})

-- Private Methods
-- The board's look for a state: its text, its face gradient and its 3D edge.
function ZoneSignController:style(board: GuiObject, inPvp: boolean)
	local look = if inPvp then config.Pvp else config.Safe
	board:FindFirstChild("Text").Text = look.Text -- the label (board.Text is the button's own text)
	board.Gradient.Color = if inPvp then look.Gradient else self.SafeLook.Gradient
	local depth = if inPvp then look.Depth else self.SafeLook.Depth
	board.Depth3D.BackgroundColor3 = depth
	board.Depth3D.SquareTop.BackgroundColor3 = depth
end

-- Finishes any text still flying, straight to where it was going.
function ZoneSignController:finishTransition()
	local transition = self.Transition
	if transition then
		self.Transition = nil
		transition.Label:Destroy()
		self:style(self.Board, transition.InPvp)
	end
end

function ZoneSignController:changeTo(inPvp: boolean)
	self:finishTransition()
	self.InPvp = inPvp

	local look = if inPvp then config.Pvp else config.Safe
	local sound = self.Sounds[look]
	if sound then
		soundHandler:play(sound, { Parent = SoundService, PlayOver = true })
	end

	-- Just the sign's text ("PVP Zone" / "Safe Zone"), popping up big in the middle of the screen.
	local signText = self.Board:FindFirstChild("Text")
	local label = signText:Clone()
	for _, limit in label:GetDescendants() do
		if limit:IsA("UITextSizeConstraint") then
			limit:Destroy() -- it would stop the text growing with the label
		end
	end
	label.Text = look.Text
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(signText.AbsoluteSize.X * config.PopScale, signText.AbsoluteSize.Y * config.PopScale)
	label.Position = UDim2.fromScale(0.5, config.PopHeight)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = label
	label.Parent = self.Layer

	local transition = { Label = label, InPvp = inPvp }
	self.Transition = transition
	TweenService:Create(scale, TweenInfo.new(config.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	-- Then into the sign's text, and the sign takes its new look (text and colour) as it lands.
	task.delay(config.PopTime + config.HoldTime, function()
		if self.Transition ~= transition then
			return
		end
		local center = signText.AbsolutePosition + signText.AbsoluteSize / 2 - self.Layer.AbsolutePosition
		local fly = TweenService:Create(label, TweenInfo.new(config.FlyTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = UDim2.fromOffset(signText.AbsoluteSize.X, signText.AbsoluteSize.Y),
		})
		fly:Play()
		fly.Completed:Once(function()
			if self.Transition == transition then
				self:finishTransition()
			end
		end)
	end)
end

function ZoneSignController:check()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local inPvp = root ~= nil and PvpArea.Contains(root.Position)
	if inPvp ~= self.InPvp then
		self:changeTo(inPvp)
	end
end

-- LifeCycle
function ZoneSignController:KnitStart()
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local board = hud:WaitForChild("SafeZone"):WaitForChild("Board")
		self.Board = board
		self.SafeLook = { Gradient = board.Gradient.Color, Depth = board.Depth3D.BackgroundColor3 }
		self.Sounds = { [config.Safe] = findSound(config.Safe.Sound), [config.Pvp] = findSound(config.Pvp.Sound) }

		-- Above the HUD, in the same screen space, for the board while it's popping and flying.
		local layer = Instance.new("ScreenGui")
		layer.Name = "ZoneSign"
		layer.ResetOnSpawn = false
		layer.IgnoreGuiInset = hud.IgnoreGuiInset
		layer.ScreenInsets = hud.ScreenInsets
		layer.DisplayOrder = hud.DisplayOrder + 25
		layer.Parent = player.PlayerGui
		self.Layer = layer

		local elapsed = 0
		RunService.Heartbeat:Connect(function(deltaTime: number)
			elapsed += deltaTime
			if elapsed >= config.CheckInterval then
				elapsed = 0
				self:check()
			end
		end)
	end)
end

return ZoneSignController
