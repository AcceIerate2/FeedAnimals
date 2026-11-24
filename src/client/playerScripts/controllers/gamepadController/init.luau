-- Roblox Services
local GamepadService = game:GetService("GamepadService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)
local Satchel = require(ReplicatedStorage.src.Packages.satchel)

-- Utility
local GamepadAim = require(ReplicatedStorage.src.utility.gamepadAim)

-- Config
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)

-->
-- Controllers (gamepadConfig): the live cursor, on once (enableCursorOnce); whether one's connected (Connected: button icons show while one is, on PC too,
-- GamepadIconsChanged), whether one's being used right now (UsingGamepad: where held eggs and animals go), Close
-- (ButtonB) shutting the open panel or side frame, and the older per-key shortcuts (gamepadShortcutKeysConfig).
local GamepadController = knit.CreateController({
	Name = "GamepadController",
	Connected = UserInputService.GamepadEnabled,
	UsingGamepad = GamepadAim.Using(),

	GamepadIconsChanged = Signal.new(), -- (showing: boolean)
	GamepadKeyPressed = Signal.new(),
	Config = require(ReplicatedStorage.src.GameConfiguration.General.gamepadShortcutKeysConfig),
})

-- Private Methods
function GamepadController:setUsing(using: boolean)
	self.UsingGamepad = using
end

-- Button icons follow whether any controller is plugged in.
function GamepadController:setConnected(connected: boolean)
	if connected == self.Connected then
		return
	end
	self.Connected = connected
	self.GamepadIconsChanged:Fire(connected)
end

-- A linked on-screen button just took this key (the buttons system): the fallback below leaves it alone.
function GamepadController:MarkHandled(keycode: Enum.KeyCode)
	self.Handled = { Key = keycode, At = os.clock() }
end

-- ButtonB with no X button to press: shuts whatever's open (a panel first, then a side frame). Returns whether it
-- closed something.
function GamepadController:closeOpen(): boolean
	local panels = knit.GetController("PanelController")
	if panels.ActivePanel then
		panels:TogglePanel(panels.ActivePanel)
		return true
	end
	local sideFrames = knit.GetController("SideFrameController")
	if sideFrames.ActiveFrame then
		sideFrames:Close()
		return true
	end
	return false
end



-- Roblox's live controller cursor (the stick moves it anywhere, A presses what's under it): turned on once, when the
-- game starts with a controller connected, or when one's first connected later. Never turned off or moved after.
function GamepadController:enableCursorOnce()
	if self.CursorOn or not UserInputService.GamepadEnabled then
		return
	end
	self.CursorOn = true
	pcall(GamepadService.EnableGamepadCursor, GamepadService)
end

-- LifeCycle
-- CursorToggle: the live cursor on if it's off, off if it's on (any time).
function GamepadController:toggleCursor()
	if GamepadService.GamepadCursorEnabled then
		pcall(GamepadService.DisableGamepadCursor, GamepadService)
	else
		pcall(GamepadService.EnableGamepadCursor, GamepadService)
	end
end

function GamepadController:KnitStart()
	self:enableCursorOnce()
	UserInputService.InputBegan:Connect(function(input: InputObject)
		-- (even mid-menu: it's how they get the cursor back)
		if input.KeyCode == gamepadConfig.CursorToggle then
			self:toggleCursor()
		end
	end)
	UserInputService.GamepadConnected:Connect(function()
		self:enableCursorOnce()
	end)
end

function GamepadController:KnitInit()
	UserInputService.GamepadConnected:Connect(function()
		self:setConnected(true)
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		-- (another one may still be plugged in)
		local stillOne = #UserInputService:GetConnectedGamepads() > 0
		self:setConnected(stillOne)
		if not stillOne then
			self:setUsing(false)
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
		-- (moving the mouse a hair, or a key, switches back; the thumbsticks count as the controller)
		if GamepadAim.IsGamepad(inputType) then
			self:setUsing(true)
		elseif inputType ~= Enum.UserInputType.Focus and inputType ~= Enum.UserInputType.None then
			self:setUsing(false)
		end
	end)

	UserInputService.InputEnded:Connect(function(inputObject: InputObject, gpe: boolean)
		if gpe then
			return
		end
		-- The open inventory's controls are Satchel's (it closes itself on B).
		if Satchel:IsOpened() then
			return
		end
		local handled = self.Handled
		local justPressed = handled and handled.Key == inputObject.KeyCode and os.clock() - handled.At < 1
		if justPressed then
			self.Handled = nil
			return
		end
		if inputObject.KeyCode == gamepadConfig.Keys.Close and self:closeOpen() then
			return
		end
		local functionToCall = self.Config[inputObject.KeyCode]
		if typeof(functionToCall) == "function" then
			functionToCall()
		end
	end)
end

return GamepadController
