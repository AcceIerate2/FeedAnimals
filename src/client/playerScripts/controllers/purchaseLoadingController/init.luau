-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.General.purchaseLoadingConfig)

local player = Players.LocalPlayer

-->
-- The black "Loading..." screen while a Robux purchase happens (purchaseLoadingConfig; StarterGui.PurchaseLoading
-- made in Studio: Dim, Dots{Dot1-3}, Title). Opens with every purchase prompt (MonetizationController.PromptOpened),
-- closes if they cancel, or once they've paid and the reward has been given (MonetizationService.UserPurchased).
local PurchaseLoadingController = knit.CreateController({
	Name = "PurchaseLoadingController",
	State = "Closed", -- "Closed" | "Waiting" (prompt open) | "Processing" (paid, reward on its way)
	Session = 0, -- bumps every open/close, so stale delays do nothing
})

-- Fades everything on the screen in (shown = true) or out: the dim, the squares, the text, and every outline.
function PurchaseLoadingController:fade(shown: boolean, instant: boolean?)
	local info = TweenInfo.new(if instant then 0 else config.FadeTime)
	local function set(object: Instance, props)
		if instant then
			for key, value in props do
				(object :: any)[key] = value
			end
		else
			TweenService:Create(object, info, props):Play()
		end
	end
	set(self.Gui.Dim, { BackgroundTransparency = if shown then config.DimTransparency else 1 })
	for _, object in self.Gui:GetDescendants() do
		if object:IsA("UIStroke") then
			set(object, { Transparency = if shown then 0 else 1 })
		elseif object:IsA("TextLabel") then
			set(object, { TextTransparency = if shown then 0 else 1 })
		elseif object:IsA("Frame") and object.Parent == self.Gui.Dots then
			set(object, { BackgroundTransparency = if shown then 0 else 1 })
		end
	end
end

-- Public Methods
function PurchaseLoadingController:Open()
	local gui = self.Gui
	self.Session += 1
	self.State = "Waiting"
	self.Label = config.Text.Waiting
	self:fade(false, true)
	gui.Enabled = true
	self:fade(true)
	self:animate()
end

-- They paid: wait for the reward (up to Timeout).
function PurchaseLoadingController:Processing()
	if self.State ~= "Waiting" then
		return
	end
	self.State = "Processing"
	self.Label = config.Text.Processing
	local session = self.Session
	task.delay(config.Timeout, function()
		if session == self.Session then
			self:Close()
		end
	end)
end

function PurchaseLoadingController:Close()
	if self.State == "Closed" then
		return
	end
	self.State = "Closed"
	self.Session += 1
	local session = self.Session
	local gui = self.Gui
	self:fade(false)
	task.delay(config.FadeTime, function()
		if session == self.Session then
			gui.Enabled = false
		end
	end)
end

-- Private Methods
-- The squares bounce one after another and the dots after the label count up, while it's showing.
function PurchaseLoadingController:animate()
	if self.Loop then
		return
	end
	local gui = self.Gui
	local dots = { gui.Dots.Dot1, gui.Dots.Dot2, gui.Dots.Dot3 }
	local rests = {}
	for index, dot in dots do
		rests[index] = dot.Position
	end
	local clock = 0
	self.Loop = RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then
			self.Loop:Disconnect()
			self.Loop = nil
			for index, dot in dots do
				dot.Position = rests[index]
			end
			return
		end
		clock += dt
		for index, dot in dots do
			local hop = math.max(math.sin(clock * config.BounceSpeed - index * 0.9), 0)
			dot.Position = rests[index] - UDim2.fromScale(0, hop * config.BounceHeight)
		end
		gui.Title.Text = self.Label .. string.rep(".", math.floor(clock * 3) % 4)
	end)
end

-- LifeCycle
function PurchaseLoadingController:KnitInit()
	self.MonetizationController = knit.GetController("MonetizationController")
end

function PurchaseLoadingController:KnitStart()
	self.Gui = player:WaitForChild("PlayerGui"):WaitForChild("PurchaseLoading", 30)
	if not self.Gui then
		warn("[PurchaseLoadingController] StarterGui.PurchaseLoading is missing")
		return
	end
	self.Gui.Enabled = false
	self.MonetizationController.PromptOpened:Connect(function()
		self:Open()
	end)
	self.MonetizationController.PromptClosed:Connect(function(purchased: boolean)
		if purchased then
			self:Processing()
		else
			self:Close()
		end
	end)
	-- The reward has been given (every product and pass), or the shop is about to show what they got.
	knit.GetService("MonetizationService").UserPurchased:Connect(function()
		self:Close()
	end)
	knit.GetService("ShopService").Purchased:Connect(function()
		self:Close()
	end)
end

return PurchaseLoadingController
