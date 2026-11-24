-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local feel = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).Buttons
local _TweenInfo = TweenInfo.new(feel.Time)

local multipliers = {
	Idle = Vector2.new(1, 1),
	Hover = Vector2.new(feel.HoverScale, feel.HoverScale),
	Hold = Vector2.new(feel.HoldScale, feel.HoldScale),
}

local imageColors = {
	OnHover = Color3.fromRGB(200, 200, 200),
	OnLeave = Color3.fromRGB(255, 255, 255),
}

-->
local function toggleImageColor(button: GuiButton, colorType: string)
	if not button:IsA("ImageButton") or button:HasTag("ColorButtonEffectDisabled") then
		return
	end
	button.ImageColor3 = imageColors[colorType]
end

local function getDefaultSize(button: GuiButton)
	local attr = button:GetAttribute("DefaultSize")
	if typeof(attr) == "UDim2" then
		return attr
	end
	local size = button.Size
	button:SetAttribute("DefaultSize", size)
	return size
end

local function scaledSize(defaultSize: UDim2, scale: Vector2)
	return UDim2.new(
		defaultSize.X.Scale * scale.X,
		defaultSize.X.Offset * scale.X,
		defaultSize.Y.Scale * scale.Y,
		defaultSize.Y.Offset * scale.Y
	)
end

-- [button]: { Base = where it sits at rest, Target = where it was last sent, Tween = its running tween }
local states = setmetatable({}, { __mode = "k" })
-- [button]: its last size-only tween (true without one), from being hovered while something else was moving it
local resized = setmetatable({}, { __mode = "k" })

local function axisRatio(from: UDim, to: UDim): number
	if from.Scale ~= 0 then
		return to.Scale / from.Scale
	end
	return if from.Offset ~= 0 then to.Offset / from.Offset else 1 -- sized by a layout
end

-- A size change grows the button away from its AnchorPoint (right and down for a top-left anchor), so its
-- position moves the other way by the rest: it always grows and shrinks around its own centre.
-- Always worked out from where it sits at rest (Base), never from where it is mid-animation, so spam
-- clicking can't add up into drift. In pixels from its real size, since an aspect ratio constraint can
-- make that differ from Size.
local function centeredPosition(button: GuiButton, defaultSize: UDim2, scale: Vector2): UDim2
	local state = states[button]
	if not state then
		state = { Base = button.Position, Target = button.Position }
		states[button] = state
	elseif not (state.Tween and state.Tween.PlaybackState == Enum.PlaybackState.Playing) and button.Position ~= state.Target then
		-- something else moved it while it was still (a layout, a script): its rest spot moves with it
		state.Base += button.Position - state.Target
	end

	local current = Vector2.new(axisRatio(defaultSize.X, button.Size.X), axisRatio(defaultSize.Y, button.Size.Y))
	local restPixels = Vector2.new(
		if current.X ~= 0 then button.AbsoluteSize.X / current.X else 0,
		if current.Y ~= 0 then button.AbsoluteSize.Y / current.Y else 0
	)
	local shift = restPixels * (Vector2.one - scale) * (Vector2.new(0.5, 0.5) - button.AnchorPoint)
	local target = state.Base + UDim2.fromOffset(math.round(shift.X), math.round(shift.Y))
	state.Target = target
	return target
end

-- A grid sizes its cells itself (the index's animal cards), so a Size tween does nothing there: those grow and
-- shrink with a UIScale instead (around their centre, and without nudging the cells beside them).
local function pressScale(button: GuiButton): UIScale?
	local existing = button:FindFirstChild("PressScale")
	if existing and existing:IsA("UIScale") then
		return existing
	end
	if not (button.Parent and button.Parent:FindFirstChildOfClass("UIGridLayout")) then
		return nil
	end
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "PressScale"
	uiScale.Parent = button
	return uiScale
end

local function tween(button: GuiButton, scale: Vector2)
	if button:HasTag("StaticBtn") then
		return
	end

	local uiScale = pressScale(button)
	if uiScale then
		if feel.Time <= 0 then
			uiScale.Scale = scale.X
		else
			TweenService:Create(uiScale, _TweenInfo, { Scale = scale.X }):Play()
		end
		return
	end

	local defaultSize = getDefaultSize(button)
	local size = scaledSize(defaultSize, scale)
	-- Another script moving it (the Moving attribute: the side menu buttons sliding, a panel's pieces popping in):
	-- only its size changes, so the press doesn't fight that over where it is.
	if button:GetAttribute("Moving") then
		if feel.Time <= 0 then
			button.Size = size
			resized[button] = true
		else
			local resize = TweenService:Create(button, _TweenInfo, { Size = size })
			resize:Play()
			resized[button] = resize
		end
		return
	end

	local position = centeredPosition(button, defaultSize, scale)
	local state = states[button]
	if state.Tween then
		state.Tween:Cancel()
		state.Tween = nil
	end
	if feel.Time <= 0 then
		button.Size = size
		button.Position = position
		return
	end
	state.Tween = TweenService:Create(button, _TweenInfo, { Size = size, Position = position })
	state.Tween:Play()
end

local function mouseEnter(button: GuiButton)
	if not button.Interactable then
		return -- switched off (under a lock): no grow or hover sound
	end
	toggleImageColor(button, "OnHover")
	tween(button, multipliers.Hover)
	soundHandler:play(SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI"):WaitForChild("Hover"), {
		Parent = SoundService,
		PlayOver = true,
	})
end

local function mouseLeave(button: GuiButton)
	toggleImageColor(button, "OnLeave")
	tween(button, multipliers.Idle)
end

local function hold(button: GuiButton)
	toggleImageColor(button, "OnLeave")
	tween(button, multipliers.Hold)
end

local function onPress(button: GuiButton)
	toggleImageColor(button, "OnHover")
	tween(button, multipliers.Hover)
	soundHandler:play(SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI"):WaitForChild("Click"), {
		Parent = SoundService,
		PlayOver = true,
	})
end

local Animate = {
	ButtonConnections = {},
}

-- Puts it straight back where and how big it rests, forgetting any hover or press: call before something else
-- reads or animates its position (panelAnimations), or a hovered spot gets taken for where it lives.
function Animate:Rest(button: GuiObject)
	local state, resize = states[button], resized[button]
	if not state and not resize then
		return -- never animated
	end
	if state then
		local playing = state.Tween ~= nil and state.Tween.PlaybackState == Enum.PlaybackState.Playing
		local base = state.Base
		if not playing and button.Position ~= state.Target then
			base += button.Position - state.Target -- something else moved it while it was still
		end
		if state.Tween then
			state.Tween:Cancel()
		end
		button.Position = base
		states[button] = nil
	end
	if resize then
		if resize ~= true then
			resize:Cancel()
		end
		resized[button] = nil
	end
	button.Size = getDefaultSize(button)
end

function Animate:connect(button: GuiButton)
	getDefaultSize(button)

	self.ButtonConnections[button] = {}
	local entry = self.ButtonConnections[button]

	table.insert(
		entry,
		button.MouseEnter:Connect(function()
			mouseEnter(button)
		end)
	)

	table.insert(
		entry,
		button.MouseLeave:Connect(function()
			mouseLeave(button)
		end)
	)

	table.insert(
		entry,
		button.MouseButton1Down:Connect(function()
			hold(button)
		end)
	)

	table.insert(
		entry,
		button.MouseButton1Up:Connect(function()
			onPress(button)
		end)
	)
end

function Animate:disconnect(button)
	if not button or not button:IsA("GuiButton") then
		return
	end

	local connections = self.ButtonConnections[button]
	if not TypeCheck.table(connections) then
		return
	end

	for _, connection: RBXScriptConnection in pairs(connections) do
		if not TypeCheck.RBXScriptConnection(connection) then
			continue
		end
		connection:Disconnect()
	end

	self.ButtonConnections[button] = nil
	mouseLeave(button)
end

return Animate
