-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local raysSpinTime = 10 -- seconds per turn of the glow behind product buttons

-->
local HudController = knit.CreateController({
	Name = "HudController",
})

-- Private Methods
-- SpinDirection = -1 on a rays image turns it the other way.
function HudController:spinRays(rays: GuiObject)
	local direction = rays:GetAttribute("SpinDirection") or 1
	rays.Rotation = 0
	TweenService:Create(
		rays,
		TweenInfo.new(raysSpinTime, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = 360 * direction }
	):Play()
end

-- LifeCycle
function HudController:KnitStart()
	for _, rays in CollectionService:GetTagged("SpinningRays") do
		self:spinRays(rays)
	end
	CollectionService:GetInstanceAddedSignal("SpinningRays"):Connect(function(rays)
		self:spinRays(rays)
	end)
end

return HudController
