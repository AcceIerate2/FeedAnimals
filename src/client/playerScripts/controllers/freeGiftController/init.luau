-- Roblox Services
local AvatarEditorService = game:GetService("AvatarEditorService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local config = require(ReplicatedStorage.src.GameConfiguration.Economy.freeGiftConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Essentials
local player = Players.LocalPlayer
local panelName = "FreeFruits"

-->
-- The Free Fruits panel (StarterGui.Panels.FreeFruits, made in Studio). Claim asks them to join the group if they
-- haven't, then claims. The Favorite and Join cards open Roblox's own prompts. Its pad on the map
-- (walk onto it: PartPanelTogglerController) stays once it's claimed: it and the panel's button say Claimed!
local FreeGiftController = knit.CreateController({
	Name = "FreeGiftController",
	Busy = false,
})

-- Public Methods
function FreeGiftController:Claim()
	if self.Busy or self.Claimed or not self.Panel then
		return
	end
	self:work(function()
		local response = self:request()
		if response and response.NeedsJoin then
			self:joinThenClaim()
		elseif response then
			self:finish(response)
		end
	end)
end

function FreeGiftController:Join()
	if self.Busy or self.Claimed or not self.Panel then
		return
	end
	self:work(function()
		self:joinThenClaim()
	end)
end

function FreeGiftController:Favorite()
	local ok, err = pcall(AvatarEditorService.PromptSetFavorite, AvatarEditorService, game.PlaceId, Enum.AvatarItemType.Asset, true)
	if not ok then
		warn(`[FreeGiftController] Couldn't open the favorite prompt: {err}`)
	end
end

-- Private Methods
-- One at a time, with the button saying so.
function FreeGiftController:work(job: () -> ())
	self.Busy = true
	self.ClaimLabel.Text = "Checking..."
	local ok, err = pcall(job)
	if not ok then
		warn(`[FreeGiftController] {err}`)
	end
	self.Busy = false
	self.ClaimLabel.Text = if self.Claimed then config.Claimed.Text else "Claim!"
end

function FreeGiftController:request()
	local ok, response = self.FreeGiftService:Claim():await()
	if ok then
		return response
	end
	self.NotificationController:Push(notificationConfig.Make(`Try Again {notificationConfig.Highlight("Soon")}!`, "Decline"))
	return nil
end

function FreeGiftController:joinThenClaim()
	local ok, status = pcall(GroupService.PromptJoinAsync, GroupService, config.GroupId)
	if not ok then
		warn(`[FreeGiftController] Couldn't open the join prompt: {status}`)
	end
	if ok and status == Enum.GroupMembershipStatus.JoinRequestPending then
		self.NotificationController:Push(notificationConfig.Make(`Join Request {notificationConfig.Highlight("Sent")}!`, "Generic"))
		return
	end
	if not ok or (status ~= Enum.GroupMembershipStatus.Joined and status ~= Enum.GroupMembershipStatus.AlreadyMember) then
		self.NotificationController:Push(notificationConfig.Make(`{notificationConfig.Highlight("Join The Group")} To Claim!`, "Decline"))
		return
	end

	local response
	for _, seconds in config.JoinChecks do
		task.wait(seconds)
		response = self:request()
		if not response or not (response.NeedsJoin or response.TooSoon) then
			break
		end
	end
	if response and (response.NeedsJoin or response.TooSoon) then
		-- Joined, but Roblox hasn't told the server yet.
		self.NotificationController:Push(notificationConfig.Make(`Joined! Claim Again {notificationConfig.Highlight("Soon")}!`, "Generic"))
	elseif response then
		self:finish(response)
	end
end

function FreeGiftController:finish(response)
	self.NotificationController:Push(response.NotificationData)
	if not response.Status then
		return
	end
	self:setClaimed(true)
	if self.PanelController.ActivePanel == panelName then
		self.PanelController:TogglePanel(panelName)
	end
end

function FreeGiftController:setClaimed(claimed: boolean)
	self.Claimed = claimed
	self:showPad()
	self:showButton()
end

-- "Get 500 Fruits!", or Claimed! in green.
function FreeGiftController:showPad()
	local line = self.PadLine
	if not line then
		return
	end
	line.Text = if self.Claimed then config.Claimed.Text else `Get {NumberShortner(config.Fruits)} Fruits!`
	line.TextColor3 = if self.Claimed then config.Claimed.PadColor else self.PadLineColor
end

-- Claim!, or a grey Claimed! that can't be pressed. Its colours when unclaimed are whatever it has in Studio.
function FreeGiftController:showButton()
	local claimed = self.Claimed
	self.ClaimLabel.Text = if claimed then config.Claimed.Text else "Claim!"
	self.ClaimButton.Interactable = not claimed
	for piece, color in self.ButtonColors do
		if piece:IsA("UIGradient") then
			piece.Color = if claimed then config.Claimed.Button else color
		else
			piece.BackgroundColor3 = if claimed then config.Claimed.ButtonDepth else color
		end
	end
end

function FreeGiftController:setupButton(button: GuiButton)
	self.ClaimButton, self.ButtonColors = button, {}
	self.ClaimLabel = button:WaitForChild("Label")
	local gradient = button:FindFirstChild("Gradient")
	if gradient then
		self.ButtonColors[gradient] = gradient.Color
	end
	local depth = button:FindFirstChild("Depth3D")
	if depth then
		self.ButtonColors[depth] = depth.BackgroundColor3
		local top = depth:FindFirstChild("SquareTop")
		if top then
			self.ButtonColors[top] = top.BackgroundColor3
		end
	end
end

function FreeGiftController:setupPad()
	local stands = workspace:WaitForChild("Stands", 30)
	local pad = stands and stands:WaitForChild(config.Pad.Name, 30)
	if not pad then
		warn(`[FreeGiftController] workspace.Stands.{config.Pad.Name} is missing`)
		return
	end
	local info = pad:WaitForChild("Sign"):WaitForChild("Info")
	local line = info:WaitForChild("Subtitle")
	self:spin(pad:WaitForChild("Rays"):WaitForChild("Sunrays"):WaitForChild("Rays"))

	self.PadLine, self.PadLineColor = line, line.TextColor3
	self:showPad()
end

function FreeGiftController:spin(rays: GuiObject)
	local turn = TweenInfo.new(config.RayTime, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1)
	TweenService:Create(rays, turn, { Rotation = 360 }):Play()
end

function FreeGiftController:setupPanel()
	local gui = player:WaitForChild("PlayerGui")
	local panel = gui:WaitForChild("Panels"):WaitForChild(panelName, 30)
	if not panel then
		warn(`[FreeGiftController] StarterGui.Panels.{panelName} is missing`)
		return
	end
	local content = panel:WaitForChild("Content")
	local prize = content:WaitForChild("Prize")
	self:setupButton(content:WaitForChild("Claim"))

	prize:WaitForChild("Amount").Text = `{NumberShortner(config.Fruits)} FRUITS!`
	local rays = prize:FindFirstChild("Rays")
	if rays then
		self:spin(rays)
	end
	self.Panel = panel

	self.DataController:GetValueChangedSignal("FreeGiftClaimed"):Connect(function(claimed: boolean)
		self:setClaimed(claimed == true)
	end)
	self:setClaimed(self.DataController:GetValue("FreeGiftClaimed") == true)
end

-- LifeCycle
function FreeGiftController:KnitInit()
	self.FreeGiftService = knit.GetService("FreeGiftService")
	self.DataController = knit.GetController("DataController")
	self.PanelController = knit.GetController("PanelController")
	self.NotificationController = knit.GetController("NotificationController")
end

function FreeGiftController:KnitStart()
	task.spawn(function()
		player:WaitForChild("ClientReady") -- the panel system is listening
		self:setupPanel()
	end)
	task.spawn(function()
		self:setupPad()
	end)
end

return FreeGiftController
