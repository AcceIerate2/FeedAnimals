-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.hotbarConfig).PlaceHint

-- Essentials
local player = Players.LocalPlayer

-- Helper Functions
-- Something you put down on your plot: an egg or an animal.
local function placeable(tool: Instance): boolean
	return tool:IsA("Tool") and (tool:GetAttribute("EggId") ~= nil or tool:GetAttribute("AnimalUid") ~= nil)
end

-- How they're playing right now: which of config.Text to say. (Focus and the like say nothing about it: the last
-- real one stands.)
local lastKind = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Touch" else "Mouse"
local function inputKind(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		lastKind = "Touch"
	elseif last.Name:match("^Gamepad") then
		lastKind = "Gamepad"
	elseif last == Enum.UserInputType.Keyboard or last.Name:match("^Mouse") then
		lastKind = "Mouse"
	end
	return lastKind
end

-->
-- While an egg or animal is in your hand, a small hint (StarterGui.Hud.PlaceHint) sits just above the hotbar saying
-- how to put it down: on a touch screen, tap twice (once to see it, again to place). It's in the Hud, under Satchel's
-- ScreenGui, so the opened inventory covers it.
local PlaceHintController = knit.CreateController({
	Name = "PlaceHintController",
	Held = nil, -- the placeable tool in hand
	Shown = false,
})

-- Private Methods
function PlaceHintController:label(): TextLabel?
	local hud = player.PlayerGui:FindFirstChild("Hud")
	local label = hud and hud:FindFirstChild("PlaceHint")
	if label and not label:GetAttribute("Transparency") then
		-- Its look as built in Studio, to fade back to.
		label:SetAttribute("Transparency", label.TextTransparency)
		local stroke = label:FindFirstChildOfClass("UIStroke")
		label:SetAttribute("StrokeTransparency", stroke and stroke.Transparency or 0)
	end
	return label
end

-- Just above the hotbar, wherever Satchel has put it.
function PlaceHintController:place(label: TextLabel)
	local backpack = player.PlayerGui:FindFirstChild("BackpackGui")
	local hotbar = backpack and backpack:FindFirstChild("Hotbar", true)
	local screen = label.Parent :: GuiBase2d
	if not hotbar or not screen or screen.AbsoluteSize.Y <= 0 then
		return
	end
	-- The top of its slots themselves (its frame reaches higher than they do).
	local top
	for _, slot in hotbar:GetChildren() do
		if slot:IsA("GuiObject") and slot.Visible and slot.AbsoluteSize.Y > 0 then
			top = math.min(top or math.huge, slot.AbsolutePosition.Y)
		end
	end
	if not top then
		return
	end
	-- The Hud keeps to the phone's safe area and Satchel's ScreenGui doesn't, so they don't start at the same place:
	-- measured from where the Hud really starts.
	label.Position = UDim2.fromScale(0.5, (top - screen.AbsolutePosition.Y) / screen.AbsoluteSize.Y - config.Gap)
end

-- Whether a tap has stood the preview somewhere (EggPlacementController / AnimalController keep where).
function PlaceHintController:previewOut(): boolean
	return self.EggPlacementController.TouchPointed ~= nil or self.AnimalController.TouchSpot ~= nil
end

function PlaceHintController:refresh()
	local label = self:label()
	if not label then
		return
	end
	local kind = inputKind()
	-- Once a tap has put the preview out, the next one places it.
	local text = if kind == "Touch" and self:previewOut() then config.Text.TouchAgain else config.Text[kind]
	local show = self.Held ~= nil and text ~= nil
	if show then
		label.Text = text
		self:place(label)
	end
	if show == self.Shown and label.Visible == show then
		return
	end
	self.Shown = show
	local stroke = label:FindFirstChildOfClass("UIStroke")
	local info = TweenInfo.new(config.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if show then
		label.TextTransparency = 1
		if stroke then
			stroke.Transparency = 1
		end
		label.Visible = true
		TweenService:Create(label, info, { TextTransparency = label:GetAttribute("Transparency") }):Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = label:GetAttribute("StrokeTransparency") }):Play()
		end
	else
		local fade = TweenService:Create(label, info, { TextTransparency = 1 })
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
		fade.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and not self.Shown then
				label.Visible = false
			end
		end)
		fade:Play()
	end
end

function PlaceHintController:watchCharacter(character: Model)
	self.Held = nil
	for _, tool in character:GetChildren() do
		if placeable(tool) then
			self.Held = tool
		end
	end
	self:refresh()
	character.ChildAdded:Connect(function(tool)
		if placeable(tool) then
			self.Held = tool
			self:refresh()
		end
	end)
	character.ChildRemoved:Connect(function(tool)
		if tool == self.Held then
			self.Held = nil
			self:refresh()
		end
	end)
end

-- LifeCycle
function PlaceHintController:KnitInit()
	self.EggPlacementController = knit.GetController("EggPlacementController")
	self.AnimalController = knit.GetController("AnimalController")
end

function PlaceHintController:KnitStart()
	-- The preview comes and goes with taps (theirs to handle): checked each frame while something's in hand.
	local wasOut = false
	RunService.Heartbeat:Connect(function()
		local out = self.Held ~= nil and self:previewOut()
		if out ~= wasOut then
			wasOut = out
			self:refresh()
		end
	end)
	player.CharacterAdded:Connect(function(character)
		self.Shown = false -- (the Hud is made fresh)
		self:watchCharacter(character)
	end)
	if player.Character then
		self:watchCharacter(player.Character)
	end
	UserInputService.LastInputTypeChanged:Connect(function()
		self:refresh()
	end)
end

return PlaceHintController
