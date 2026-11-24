-- Roblox Services
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.topbarHealthConfig)

local player = Players.LocalPlayer

-->
-- Your health and max health ("85.2K / 98.9K") in white under Roblox's own health bar in the top-right corner
-- (topbarHealthConfig), shown while that bar is (once you're hurt).
local TopbarHealthController = knit.CreateController({ Name = "TopbarHealthController" })

-- Private Methods
function TopbarHealthController:makeLabel(): TextLabel
	local gui = Instance.new("ScreenGui")
	gui.Name = "TopbarHealth"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	local label = Instance.new("TextLabel")
	label.Name = "Health"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(1, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	local outline = Instance.new("UIStroke")
	outline.Thickness = config.Outline
	outline.Color = Color3.new(0, 0, 0)
	outline.Parent = label
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return label
end

-- Lined up under the bar: its position follows the top bar's height (it differs between devices).
function TopbarHealthController:place(label: TextLabel)
	local inset = GuiService:GetGuiInset().Y
	local top = inset - config.BarBottomAboveInset + config.Gap
	label.Position = UDim2.new(1, -config.RightMargin, 0, top)
	label.Size = UDim2.fromOffset(config.BarWidth, config.TextHeight)
end

function TopbarHealthController:watch(label: TextLabel, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	local function refresh()
		local health, max = math.max(humanoid.Health, 0), humanoid.MaxHealth
		label.Text = `{NumberShortner(math.ceil(health))} / {NumberShortner(math.ceil(max))}`
		label.Visible = config.ShowWhenFull or health < max
	end
	refresh()
	humanoid.HealthChanged:Connect(refresh)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh)
end

-- LifeCycle
function TopbarHealthController:KnitStart()
	local label = self:makeLabel()
	self:place(label)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		self:place(label)
	end)
	if player.Character then
		task.spawn(self.watch, self, label, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		self:watch(label, character)
	end)
end

return TopbarHealthController
