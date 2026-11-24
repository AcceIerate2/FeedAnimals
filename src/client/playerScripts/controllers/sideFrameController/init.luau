-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local fitCanvas = require(ReplicatedStorage.src.utility.fitCanvas)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local feel = require(ReplicatedStorage.src.GameConfiguration.General.uiFeelConfig).SideFrames
local slideTweenInfo = TweenInfo.new(feel.Time, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local frameNames = { "Animals", "Eggs" }
local menuButtonNames = { "Animals", "Eggs" } -- HUD buttons on the right edge that slide away while a frame is open.

-- Sfx
local uiSfx = SoundService:WaitForChild("src"):WaitForChild("Sfx"):WaitForChild("UI")
local openSfx = uiSfx:WaitForChild("SideFrameOpen")
local closeSfx = uiSfx:WaitForChild("SideFrameClose")

-- Helper Functions
local function getHiddenPosition(frame: GuiObject, defaultPosition: UDim2)
	local leftEdge = frame.AbsolutePosition.X
	for _, child in frame:GetDescendants() do
		if child:IsA("GuiObject") and child.Visible then
			leftEdge = math.min(leftEdge, child.AbsolutePosition.X)
		end
	end

	local overhang = frame.AbsolutePosition.X - leftEdge
	local offset = frame.AbsoluteSize.X * frame.AnchorPoint.X + overhang + 24
	return UDim2.new(1, offset, defaultPosition.Y.Scale, defaultPosition.Y.Offset)
end

-->
local SideFrameController = knit.CreateController({
	Name = "SideFrameController",
	Frames = {},
	MenuButtons = {},
	DefaultPositions = {},
	ActiveTweens = {},
	TweenConnections = {},
	ActiveFrame = nil,
})

-- Public Methods
function SideFrameController:Open(frameName: string)
	local frame = self.Frames[frameName]
	if not frame or self.ActiveFrame == frame then
		return
	end

	self.ActiveFrame = frame
	if feel.Sound then
		soundHandler:play(openSfx, { Parent = SoundService, PlayOver = true })
	end
	for _, button in self.MenuButtons do
		self:slideFrame(button, true)
	end

	for _, other in self.Frames do
		if other ~= frame then
			self:hideFrame(other)
		end
	end

	self:slideFrame(frame, false)
end

function SideFrameController:Close()
	local frame = self.ActiveFrame
	if not frame then
		return
	end

	self.ActiveFrame = nil
	if feel.Sound then
		soundHandler:play(closeSfx, { Parent = SoundService, PlayOver = true })
	end
	for _, button in self.MenuButtons do
		self:slideFrame(button, false)
	end
	self:slideFrame(frame, true)
end

-- Private Methods
function SideFrameController:cancelTween(frame: GuiObject)
	local connection = self.TweenConnections[frame]
	if connection then
		connection:Disconnect()
		self.TweenConnections[frame] = nil
	end

	local tween = self.ActiveTweens[frame]
	if tween then
		self.ActiveTweens[frame] = nil
		tween:Cancel()
		tween:Destroy()
	end
end

function SideFrameController:hideFrame(frame: GuiObject)
	self:cancelTween(frame)

	frame.Visible = false
	frame.Position = getHiddenPosition(frame, self.DefaultPositions[frame])
end

function SideFrameController:slideFrame(frame: GuiObject, isClosing: boolean)
	self:cancelTween(frame)

	local defaultPosition = self.DefaultPositions[frame]
	if not frame.Visible and not isClosing then
		frame.Position = getHiddenPosition(frame, defaultPosition)
	end
	frame.Visible = true
	-- While it slides (and while it's away), a menu button's press animation leaves its position alone.
	frame:SetAttribute("Moving", true)

	local target = if isClosing then getHiddenPosition(frame, defaultPosition) else defaultPosition
	if feel.Time <= 0 then
		frame.Position = target
		frame.Visible = not isClosing
		frame:SetAttribute("Moving", if isClosing then true else nil)
		return
	end
	local tween = TweenService:Create(frame, slideTweenInfo, { Position = target })
	self.ActiveTweens[frame] = tween

	self.TweenConnections[frame] = tween.Completed:Once(function(playbackState)
		if self.ActiveTweens[frame] ~= tween then
			return
		end

		self.ActiveTweens[frame] = nil
		self.TweenConnections[frame] = nil
		tween:Destroy()

		if isClosing and playbackState == Enum.PlaybackState.Completed then
			frame.Visible = false
		end
		if not isClosing then
			frame:SetAttribute("Moving", nil) -- back where it rests: it can press normally again
		end
	end)

	tween:Play()
end

-- LifeCycle
function SideFrameController:KnitInit()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local sideFrames = playerGui:WaitForChild("SideFrames")
	local hud = playerGui:WaitForChild("Hud")

	for _, name in menuButtonNames do
		local button = hud:WaitForChild(name)
		table.insert(self.MenuButtons, button)
		self.DefaultPositions[button] = button.Position
		button.Visible = true
	end

	for _, name in frameNames do
		local frame = sideFrames:WaitForChild(name)
		self.Frames[name] = frame
		self.DefaultPositions[frame] = frame.Position
		self:hideFrame(frame)
		-- Its list scrolls all the way down to its last card.
		local list = frame:FindFirstChild("List")
		if list and list:IsA("ScrollingFrame") then
			fitCanvas(list)
			-- Its scrollbar scales with the list (pixels only, so set from its width), with matching room beside the cards.
			-- The gap between its cards too: a share of its width in pixels. (As a Scale it would be a share of the
			-- canvas's height, which fitCanvas sets from the content: circular, so the last card got cut off.)
			-- The padding below already leaves room for the bar, so it must not also shrink the cards: with an inset the
			-- cards (aspect-locked) get shorter when the bar shows, fit, hide the bar, grow back, and shake forever.
			list.VerticalScrollBarInset = Enum.ScrollBarInset.None
			local padding = list:FindFirstChildOfClass("UIPadding")
			local layout = list:FindFirstChildOfClass("UIListLayout")
			local function sizeBar()
				local width = list.AbsoluteSize.X
				local thickness = math.max(math.round(width * feel.ScrollBar), feel.MinScrollBar)
				list.ScrollBarThickness = thickness
				if padding then
					padding.PaddingRight = UDim.new(0, thickness)
				end
				if layout then
					layout.Padding = UDim.new(0, math.max(math.round(width * feel.CardGap), 2))
				end
			end
			sizeBar()
			list:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeBar)
		end
	end
end

return SideFrameController
