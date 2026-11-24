-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local treesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.treesConfig)

-- Essentials
local player = Players.LocalPlayer
local settings = treesConfig.Visibility
local hidden = { "FruitTree", "TreeChair" } -- on each plot (TreeService)

-- Helper Functions
-- Shows or hides everything in it on this screen only: parts and decals through LocalTransparencyModifier (their own
-- Transparency is left alone), labels, particles and lights switched off.
local function setShown(model: Instance, shown: boolean)
	local modifier = if shown then 0 else 1
	for _, object in model:GetDescendants() do
		if object:IsA("BasePart") or object:IsA("Decal") then
			object.LocalTransparencyModifier = modifier
		elseif object:IsA("BillboardGui") or object:IsA("SurfaceGui") then
			if shown then
				if object:GetAttribute("HiddenByVisibility") then
					object.Enabled = true
					object:SetAttribute("HiddenByVisibility", nil)
				end
			elseif object.Enabled then
				object.Enabled = false
				object:SetAttribute("HiddenByVisibility", true)
			end
		elseif object:IsA("ParticleEmitter") or object:IsA("Light") or object:IsA("Beam") or object:IsA("Trail") then
			if shown then
				if object:GetAttribute("HiddenByVisibility") then
					object.Enabled = true
					object:SetAttribute("HiddenByVisibility", nil)
				end
			elseif object.Enabled then
				object.Enabled = false
				object:SetAttribute("HiddenByVisibility", true)
			end
		end
	end
end

-->
-- Like ClimbForAnimals' treadmills (treesConfig.Visibility): your own tree, chair and label always show on your screen;
-- another player's only while they're sat watering it, gone again the moment they get up.
local TreeVisibilityController = knit.CreateController({
	Name = "TreeVisibilityController",
	Shown = setmetatable({}, { __mode = "k" }), -- [model]: whether it's showing on this screen now
})

-- Private Methods
function TreeVisibilityController:refresh()
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		local ownerId = plot:GetAttribute("OwnerUserId")
		local owner = typeof(ownerId) == "number" and Players:GetPlayerByUserId(ownerId)
		local shown = not settings.Enabled or owner == player or (owner and owner:GetAttribute("Watering") == true) or false
		for _, name in hidden do
			local model = plot:FindFirstChild(name)
			if model and self.Shown[model] ~= shown then
				self.Shown[model] = shown
				setShown(model, shown)
			end
		end
	end
end

-- LifeCycle
function TreeVisibilityController:KnitStart()
	if not settings.Enabled then
		return -- everyone's tree always shows: nothing to hide
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(self.refresh, self)
			if not ok then
				warn(`[TreeVisibilityController] {err}`)
				task.wait(5)
			end
			task.wait(settings.CheckInterval)
		end
	end)
	-- Straight away when someone sits down or gets up (not just on the next check).
	local function watch(other: Player)
		other:GetAttributeChangedSignal("Watering"):Connect(function()
			pcall(self.refresh, self)
		end)
	end
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	Players.PlayerAdded:Connect(watch)
end

return TreeVisibilityController
