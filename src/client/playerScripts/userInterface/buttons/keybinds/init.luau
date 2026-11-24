-- Roblox Services
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Utility
local InstanceCreator = require(ReplicatedStorage.src.utility.InstanceCreator)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)
local forceIcons = gamepadConfig.ShowIconsInStudio and game:GetService("RunService"):IsStudio()

-->
local function createImageLabel(parent, props)
	local frame = InstanceCreator("Frame", "GamepadIcon", parent, {
		BackgroundTransparency = 0.08 * GuiService.PreferredTransparency,
		BackgroundColor3 = Color3.fromRGB(18, 18, 21),

		Size = props["Size"] or UDim2.fromScale(0.55, 0.55),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,

		-- A badge sitting on the button's top-right corner, like a notification dot (clear of its text), on top.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.9, 0.08),
		ZIndex = 50,

		Visible = props["Visible"],

		Tags = {
			"PreferredTransparency",
		},
	})

	InstanceCreator("UICorner", "UICorner", frame, {
		CornerRadius = UDim.new(1, 0),
	})

	InstanceCreator("UIStroke", "UIStroke", frame, {
		Thickness = 1,
		Color = Color3.fromRGB(255, 255, 255),
	})

	InstanceCreator("ImageLabel", "Vector", frame, {
		Image = props["Image"] or "",
		BackgroundTransparency = 1,
		ZIndex = 51,
		Size = UDim2.fromScale(0.8, 0.8),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
	})

	return frame
end

return function(button: GuiButton)
	local gamepadLinked = button:HasTag("GamepadLinked")
	if not gamepadLinked then
		return
	end

	local keycodeName = button:GetAttribute("KeycodeName") :: string
	if not TypeCheck.string(keycodeName) then
		return
	end

	local keycode = Enum.KeyCode[keycodeName]
	if not TypeCheck.EnumItem(keycode) then
		return
	end

	-- (the badge pokes over the edge; the button's shine clips itself, so nothing else shows outside)
	button.ClipsDescendants = false
	createImageLabel(button, {
		Image = UserInputService:GetImageForKeyCode(keycode),
		Size = UDim2.fromScale(0.55, 0.55),
		Visible = UserInputService.GamepadEnabled or forceIcons, -- (GamepadController shows and hides it as controllers come and go)
	})
end
