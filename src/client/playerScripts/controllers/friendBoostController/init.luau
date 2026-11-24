-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local friendBoostConfig = require(ReplicatedStorage.src.GameConfiguration.Economy.friendBoostConfig)

-- Essentials
local player = Players.LocalPlayer

-->
-- The Friend Boost beside the health bar (StarterGui.Hud.FriendBoost: the friends Icon and Label, "+20%") from the
-- FriendBoost attribute FriendBoostService sets. Tapping it opens Roblox's invite-friends menu (the InviteFriends
-- button action).
local FriendBoostController = knit.CreateController({
	Name = "FriendBoostController",
})

-- Public Methods
function FriendBoostController:Invite()
	local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and canInvite then
		pcall(SocialService.PromptGameInvite, SocialService, player)
	end
end

-- Private Methods
function FriendBoostController:refresh()
	if not self.Label then
		return
	end
	local multiplier = player:GetAttribute("FriendBoost")
	multiplier = if typeof(multiplier) == "number" then multiplier else 1
	self.Label.Text = string.format(friendBoostConfig.Text, math.floor((multiplier - 1) * 100 + 0.5))
end

-- LifeCycle
function FriendBoostController:KnitStart()
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("Hud")
		local boost = hud:WaitForChild("FriendBoost", 30)
		if not boost then
			warn("[FriendBoostController] StarterGui.Hud.FriendBoost is missing")
			return
		end
		self.Label = boost:WaitForChild("Label")
		player:GetAttributeChangedSignal("FriendBoost"):Connect(function()
			self:refresh()
		end)
		self:refresh()
	end)
end

return FriendBoostController
