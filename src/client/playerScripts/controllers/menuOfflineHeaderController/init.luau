-- Roblox Services
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local offlineConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.offlineConfig)

-- Essentials
local player = Players.LocalPlayer
local settings = offlineConfig.MenuHeader

-->
-- Opening the Roblox menu (maybe to leave): a header at the top (StarterGui.MenuOfflineHeader, offlineConfig
-- MenuHeader) saying what they earn offline ("You earn $X/Day offline!", X: the OfflineCashMax attribute
-- AnimalService keeps; NoCashText before they earn any), popping in with a cha-ching; it goes when the menu closes.
local MenuOfflineHeaderController = knit.CreateController({
	Name = "MenuOfflineHeaderController",
	Open = false,
	Hidden = {}, -- the UI it hid while the menu's open (put back as it was when it closes)
})

-- Private Methods
function MenuOfflineHeaderController:playSound()
	local sound = SoundService.src.Sfx
	for _, name in string.split(settings.Sound, "/") do
		sound = sound and sound:FindFirstChild(name)
	end
	if sound and sound:IsA("Sound") then
		soundHandler:play(sound, { Parent = SoundService, PlayOver = true })
	end
end

-- The black tint over the whole screen behind it (Tint: as dark as it's made in Studio), fading in or out.
function MenuOfflineHeaderController:fadeTint(shown: boolean)
	local tint = self.Tint
	if not tint then
		return
	end
	if shown then
		tint.BackgroundTransparency = 1
		tint.Visible = true
	end
	local fade = TweenService:Create(tint, TweenInfo.new(settings.PopTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = if shown then self.TintTransparency else 1,
	})
	fade.Completed:Connect(function()
		if not self.Open then
			tint.Visible = false
		end
	end)
	fade:Play()
end

-- Everything else on screen steps aside while the menu's open (every other screen UI: the HUD, the tutorial, the boss
-- bar...; and the labels in the world: the plot's cash, the eggs' timers...), so the header stands alone; only what
-- was showing is put back when it closes.
function MenuOfflineHeaderController:hideOthers()
	local own = self.Header:FindFirstAncestorOfClass("ScreenGui")
	local function hide(gui: Instance)
		if gui ~= own and (gui:IsA("LayerCollector")) and gui.Enabled then
			gui.Enabled = false
			table.insert(self.Hidden, gui)
		end
	end
	for _, gui in player:WaitForChild("PlayerGui"):GetDescendants() do
		hide(gui)
	end
	for _, gui in workspace:GetDescendants() do
		if gui:IsA("BillboardGui") or gui:IsA("SurfaceGui") then
			hide(gui)
		end
	end
end

function MenuOfflineHeaderController:restoreOthers()
	for _, gui in self.Hidden do
		if gui.Parent then
			(gui :: LayerCollector).Enabled = true
		end
	end
	table.clear(self.Hidden)
end

function MenuOfflineHeaderController:show()
	local amount = player:GetAttribute("OfflineCashMax")
	amount = if typeof(amount) == "number" then amount else 0
	local cash = `<font color="{offlineConfig.Banner.CashColor}">${NumberShortner(math.round(amount))}</font>`
	-- (nothing to earn yet: what animals do for them while they're away)
	self.Title.Text = if amount > 0
		then (string.gsub(settings.Text, "{Cash}", function()
			return cash
		end))
		else settings.NoCashText
	self.Open = true
	self:hideOthers()
	self.Header.Visible = true
	self:fadeTint(true)
	self.Scale.Scale = settings.PopFrom
	TweenService:Create(self.Scale, TweenInfo.new(settings.PopTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
	self:playSound()
end

function MenuOfflineHeaderController:hide()
	self.Open = false
	self:restoreOthers()
	self:fadeTint(false)
	local shrink = TweenService:Create(self.Scale, TweenInfo.new(settings.HideTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Scale = 0,
	})
	shrink.Completed:Connect(function()
		if not self.Open then
			self.Header.Visible = false
		end
	end)
	shrink:Play()
end

-- LifeCycle
function MenuOfflineHeaderController:KnitStart()
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui"):WaitForChild("MenuOfflineHeader", 30)
		local header = gui and gui:FindFirstChild("Header")
		if not header then
			warn("[MenuOfflineHeaderController] StarterGui.MenuOfflineHeader.Header is missing")
			return
		end
		self.Header = header
		self.Tint = gui:FindFirstChild("Tint")
		if self.Tint then
			self.TintTransparency = self.Tint.BackgroundTransparency
			self.Tint.Visible = false
		end
		self.Title = header:WaitForChild("Title")
		self.Scale = header:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", header)
		header.Visible = false
		GuiService.MenuOpened:Connect(function()
			self:show()
		end)
		GuiService.MenuClosed:Connect(function()
			if self.Open then
				self:hide()
			end
		end)
	end)
end

return MenuOfflineHeaderController
