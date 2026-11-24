-- Roblox Services
local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local SafeFunctionCaller = require(ReplicatedStorage.src.utility.SafeFunctionCaller)

-->
-- Badges (badgeConfig): Welcome on joining, one for helping defeat each zone's boss, First Hatch and Fully Fed.
local badgeService = knit.CreateService({
	Name = "BadgeService",
	Config = require(ReplicatedStorage.src.GameConfiguration.General.badgeConfig),
	Awarded = {}, -- [player]: { [badgeId]: true } (asked this session already: each is awarded at most once)
})

function badgeService:ownsBadge(player: Player, badgeId: number)
	assert(TypeCheck.Instance(player) and player:IsA("Player"), "player arg must be a Player")
	assert(TypeCheck.number(badgeId), "badgeId arg must be a number")

	local userId = player.UserId
	local status: boolean, response = SafeFunctionCaller(BadgeService.UserHasBadgeAsync, BadgeService, userId, badgeId)
	return status and response or false
end

function badgeService:awardBadge(player: Player, badgeId: number)
	assert(TypeCheck.Instance(player) and player:IsA("Player"), "player arg must be a Player")
	assert(TypeCheck.number(badgeId), "badgeId arg must be a number")

	if RunService:IsStudio() or badgeId <= 0 then
		return -- (0: that badge isn't made yet)
	end
	local awarded = self.Awarded[player]
	if not awarded then
		awarded = {}
		self.Awarded[player] = awarded
	end
	if awarded[badgeId] then
		return
	end
	awarded[badgeId] = true

	local userId = player.UserId
	SafeFunctionCaller(BadgeService.AwardBadgeAsync, BadgeService, userId, badgeId)
end

function badgeService:awardWelcomeBadges(player: Player)
	assert(TypeCheck.Instance(player) and player:IsA("Player"), "player arg must be a Player")
	for _, badgeId: number in pairs(self.Config.WelcomeBadges) do
		self:awardBadge(player, badgeId)
	end
end

-- A named badge from badgeConfig ("FirstHatch", "FullyFed"), if it's made.
function badgeService:Award(player: Player, name: string)
	local badgeId = self.Config[name]
	if typeof(badgeId) == "number" then
		self:awardBadge(player, badgeId)
	end
end

function badgeService:KnitInit() end

function badgeService:KnitStart()
	-- Everyone who helped defeat a zone's boss gets that zone's badge.
	knit.GetService("BossService").BossKilled:Connect(function(zone, hitters: { Player })
		local badgeId = self.Config.Bosses[zone.Zone]
		if typeof(badgeId) ~= "number" then
			return
		end
		for _, player in hitters do
			task.spawn(self.awardBadge, self, player, badgeId)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		self.Awarded[player] = nil
	end)
end

return badgeService
