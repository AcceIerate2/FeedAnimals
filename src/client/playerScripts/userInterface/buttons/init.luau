-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)
local Satchel = require(ReplicatedStorage.src.Packages.satchel)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)

-- Essentials
local animate = require(script.animate)
local keybinds = require(script.keybinds)
local alerts = require(script.alerts)

-->
local Buttons = {
	ButtonTag = "GuiButton",
	TypeFunctions = {
		Action = require(script.TypeFunctions.Action),
		PanelToggler = require(script.TypeFunctions.PanelToggler),
	},
	Connections = {},
	GamepadButtons = {}, -- [button]: { Key = its controller KeyCode, Press = what it does } (GamepadLinked buttons)
	ShownPrompts = {}, -- [ProximityPrompt]: true while it's on screen (its key is theirs then)
}

-- Whether a world prompt on screen right now uses that controller key (it gets it, not a button).
function Buttons:promptOn(keycode: Enum.KeyCode): boolean
	for prompt in self.ShownPrompts do
		if prompt.Parent and prompt.Enabled and prompt.GamepadKeyCode == keycode then
			return true
		end
	end
	return false
end

-- Whether the button can be seen and pressed right now: in their screen, every frame up to its ScreenGui shown,
-- and (while a panel is open) inside that panel.
function Buttons:onScreen(button: GuiButton): boolean
	if not self.PlayerGui or not button:IsDescendantOf(self.PlayerGui) or not button.Interactable then
		return false
	end
	local node: Instance? = button
	while node and node ~= self.PlayerGui do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		elseif node:IsA("LayerCollector") and not node.Enabled then
			return false
		end
		node = node.Parent
	end
	local panels = knit.GetController("PanelController")
	if panels.ActivePanel then
		local open = self.PlayerGui:FindFirstChild("Panels")
		open = open and open:FindFirstChild(panels.ActivePanel)
		return open ~= nil and button:IsDescendantOf(open)
	end
	return true
end

function Buttons:destroy(button: GuiButton)
	self:unlink(button)
	if button then
		button:Destroy()
	end
end

function Buttons:unlink(button: GuiButton)
	if not button or not button:IsA("GuiButton") then
		return
	end

	if TypeCheck.RBXScriptConnection(self.Connections[button]) then
		self.Connections[button]:Disconnect()
	end
	self.Connections[button] = nil

	alerts:clear(button)
	animate:disconnect(button)
	self.GamepadButtons[button] = nil
end

function Buttons:link(button: GuiButton)
	if not button or not button:IsA("GuiButton") then
		warn("button arg must be a GuiButton")
		return
	end

	if TypeCheck.RBXScriptConnection(self.Connections[button]) then
		return
	end

	local buttonType = button:GetAttribute("Type")
	if not TypeCheck.string(buttonType) then
		warn(`{button.Name} does not have a [Type] Attribute`)
		return
	end

	--
	keybinds(button)

	-- animate btn
	animate:connect(button)

	-- link function
	local functionToCall = typeof(self.TypeFunctions[buttonType]) == "function" and self.TypeFunctions[buttonType]
		or self.TypeFunctions[buttonType].Toggle
	if typeof(functionToCall) ~= "function" then
		warn(`[{button.Name}] - Invalid Type [{buttonType}]`)
		return
	end

	-- Connect
	self.Connections[button] = button.Activated:Connect(function()
		alerts:clear(button)
		functionToCall(button, self.Player)
	end)

	-- Its controller button (GamepadLinked + KeycodeName) presses it too.
	local keycodeName = button:GetAttribute("KeycodeName")
	local keycode = button:HasTag("GamepadLinked") and TypeCheck.string(keycodeName) and (Enum.KeyCode :: any)[keycodeName]
	if keycode then
		self.GamepadButtons[button] = {
			Key = keycode,
			Press = function()
				alerts:clear(button)
				functionToCall(button, self.Player)
			end,
		}
	end
end

function Buttons:listenToController()
	self.Controller = knit.GetController("ButtonsController")
	self.Controller.IncrementAlertLabelSignal:Connect(function(button, increment)
		alerts:manipulate(button, increment)
	end)

	self.Controller.ClearButtonAlertsSignal:Connect(function(button)
		alerts:clear(button)
	end)

	self.Controller.ToggleActionSignal:Connect(function(actionName, ...)
		self.TypeFunctions.Action(actionName, table.unpack(... or {}))
	end)

	self.Controller.LinkSignal:Connect(function(button)
		self:link(button)
	end)

	self.Controller.UnlinkSignal:Connect(function(button)
		self:unlink(button)
	end)

	self.Controller.DestroyAndUnlinkSignal:Connect(function(button)
		self:destroy(button)
	end)
end

function Buttons:Init(player: Player)
	self.Player = player

	-- load type functions
	local typeFunctionModules = script.TypeFunctions:GetChildren()
	for _, moduleScript: ModuleScript in pairs(typeFunctionModules) do
		local isAModuleScript = moduleScript:IsA("ModuleScript")
		if not isAModuleScript then
			continue
		end
		self.TypeFunctions[moduleScript.Name] = require(moduleScript)
	end

	-- link buttons
	self.PlayerGui = player.PlayerGui
	local buttons = CollectionService:GetTagged("GuiButton")
	for _, button: GuiButton in pairs(buttons) do
		self:link(button)
	end

	-- A controller button presses the first on-screen button linked to it (and tells GamepadController it's
	-- been used, so its own ButtonB fallback doesn't close something too).
	ProximityPromptService.PromptShown:Connect(function(prompt)
		self.ShownPrompts[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		self.ShownPrompts[prompt] = nil
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or input.KeyCode == Enum.KeyCode.Unknown or self:promptOn(input.KeyCode) then
			return
		end
		-- The open inventory's controls are Satchel's (B closes it, X takes from the hotbar, Y adds to it).
		if Satchel:IsOpened() then
			return
		end
		for button, entry in self.GamepadButtons do
			if entry.Key == input.KeyCode and self:onScreen(button) then
				knit.GetController("GamepadController"):MarkHandled(input.KeyCode)
				entry.Press()
				return
			end
		end
	end)

	-- GamepadController Signals
	knit.GetController("GamepadController").GamepadIconsChanged:Connect(function(enabled: boolean)
		assert(TypeCheck.boolean(enabled), "enabled arg must be a boolean")
		for button: GuiButton, _ in pairs(self.Connections) do
			local gamepadIcon = button:FindFirstChild("GamepadIcon")
			if not gamepadIcon then
				continue
			end
			gamepadIcon.Visible = enabled or (gamepadConfig.ShowIconsInStudio and game:GetService("RunService"):IsStudio())
		end
	end)

	-- PanelController Signals
	knit.GetController("PanelController").TogglePanelSignal:Connect(self.TypeFunctions.PanelToggler.Toggle)

	-- Listen to ButtonController Signals
	self:listenToController()
end

return Buttons
