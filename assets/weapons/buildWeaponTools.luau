-- One-time Studio builder for the temporary weapon tools in ServerStorage.Assets.Weapons: one plain block
-- per weaponsConfig entry, to show how a weapon is set up until the real models exist.
--
-- How a weapon tool is set up (copy this for real models):
--   ServerStorage.Assets.Weapons
--     <Id>        Tool, named exactly like the weapon's Id in weaponsConfig
--       Handle    Part the hand holds (must be called Handle). The tool's Grip sets how it sits in the hand.
--       Body      Any other parts, welded to Handle (WeldConstraint) and unanchored, Massless, CanCollide off
--
-- WeaponService clones it into the player's backpack; its stats (damage, cooldown, reach) all come from
-- weaponsConfig, never from the model.
-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")

-- Config
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local HANDLE_SIZE = Vector3.new(0.4, 1.2, 0.4)

local recording = history:TryBeginRecording("BuildWeaponTools", "Build weapon tools")

-->
local assets = ServerStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ServerStorage
local folder = assets:FindFirstChild("Weapons") or Instance.new("Folder")
folder.Name = "Weapons"
folder.Parent = assets

local built = {}
for index, weapon in weaponsConfig.Weapons do
	local old = folder:FindFirstChild(weapon.Id)
	if old then
		old:Destroy()
	end

	local tool = Instance.new("Tool")
	tool.Name = weapon.Id
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = HANDLE_SIZE
	handle.Color = Color3.fromRGB(90, 90, 96)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.CFrame = CFrame.new(0, 100, 0)
	handle.Parent = tool

	-- Stronger weapons get a bigger block, so they're easy to tell apart.
	local length = 1.5 + index * 0.75
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.6, length, 0.6)
	body.Color = rarityColors[weapon.Rarity] or rarityColors.Common
	body.Material = Enum.Material.Neon
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Massless = true
	body.CFrame = handle.CFrame * CFrame.new(0, HANDLE_SIZE.Y / 2 + length / 2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = body
	weld.Parent = body
	body.Parent = tool

	tool.Parent = folder
	table.insert(built, weapon.Id)
end

if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return built
