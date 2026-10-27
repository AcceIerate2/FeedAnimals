-- Roblox Services
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")

-- Config
local soundPreloadConfig = require(ReplicatedStorage.src.GameConfiguration.General.soundPreloadConfig)

-- Helper Functions
-- Downloads the game's sounds up front, so the first play of each isn't silent or late.
local function preloadSounds()
	local assets = {}
	for _, path in soundPreloadConfig.Folders do
		local folder = SoundService
		for _, name in string.split(path, "/") do
			folder = folder:WaitForChild(name)
		end
		for _, sound in folder:GetDescendants() do
			if sound:IsA("Sound") then
				table.insert(assets, sound)
			end
		end
	end
	for _, id in soundPreloadConfig.Ids do
		local sound = Instance.new("Sound") -- as a Sound, so it's loaded as audio
		sound.SoundId = id
		table.insert(assets, sound)
	end
	ContentProvider:PreloadAsync(assets)
end

-->
return function()
	task.spawn(preloadSounds)

	-- Satchel replaces Roblox's backpack: its hotbar shows the player's tools (their weapon) on screen.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	require(ReplicatedStorage.src.Packages.satchel)
end
