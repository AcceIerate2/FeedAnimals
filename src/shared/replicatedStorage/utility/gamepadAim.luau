-- Roblox Services
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

-->
-- Controller helpers shared by the placement controllers: whether a controller is what's being used, and the spot in
-- front of the character to put things down at (there's no mouse to point with).
local GamepadAim = {}

local gamepads = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

function GamepadAim.IsGamepad(inputType: Enum.UserInputType): boolean
	return gamepads[inputType] == true
end

-- Whether the last thing they used was a controller.
function GamepadAim.Using(): boolean
	return gamepads[UserInputService:GetLastInputType()] == true
end

-- The ground spot distance studs in front of their character (flat), or nil without one.
function GamepadAim.Spot(distance: number): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return nil
	end
	return root.Position + look.Unit * distance
end

return GamepadAim
