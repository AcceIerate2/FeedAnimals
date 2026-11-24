-- Roblox Services
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local analyticsConfig = require(ReplicatedStorage.src.GameConfiguration.General.analyticsConfig)

-- Helper Functions
-- What they're playing on (the onboarding funnel splits by it).
local function device(): string
	if GuiService:IsTenFootInterface() then
		return "Console"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local camera = workspace.CurrentCamera
		local size = camera and camera.ViewportSize or Vector2.new(0, 0)
		return if math.min(size.X, size.Y) >= 700 then "Tablet" else "Phone"
	end
	return "PC"
end

-->
-- Tells MetricsService what only this screen knows (analyticsConfig): the device, panels opening (the Weapon stand,
-- Welcome Back, Free Fruits) and each Robux prompt with where it was opened from.
local MetricsController = knit.CreateController({
	Name = "MetricsController",
})

-- LifeCycle
function MetricsController:KnitStart()
	if not analyticsConfig.Enabled then
		return
	end
	local service = knit.GetService("MetricsService")
	local function report(kind: string, data: any)
		service:Report(kind, data):catch(function() end)
	end
	report("Device", device())

	knit.GetController("PanelController").PanelStateChanged:Connect(function(state)
		if typeof(state) == "table" and state.Visible and typeof(state.PanelName) == "string" then
			report("Panel", state.PanelName)
		end
	end)
	knit.GetController("MonetizationController").PromptOpened:Connect(function(kind: string, id: number, source: string?)
		report("Prompt", { Kind = kind, Id = id, Source = source or "Other" })
	end)
end

return MetricsController
