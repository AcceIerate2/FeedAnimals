-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local bossEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.bossEffectsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local look = bossEffectsConfig.Animation

-->
-- Animates the zone bosses on this screen only, with their animal's animations (AnimalAnimationController): its
-- idle while it stands, its walk while it moves (turning to face you or lunging, SetMoving from BossController),
-- and its attack from AttackAt (server time, so every screen attacks together).
local BossAnimationController = knit.CreateController({
	Name = "BossAnimationController",
	Bosses = {}, -- [boss]: true
})

-- Public Methods
-- Walking while it moves (speed: studs/s), its idle while it stands.
function BossAnimationController:SetMoving(boss: Model, moving: boolean, speed: number?)
	self.AnimalAnimationController:SetMoving(boss, moving, speed, look.WalkRate)
end

-- Holds its animation still for a moment (a hit's freeze).
function BossAnimationController:Freeze(boss: Model, seconds: number)
	local animator = boss:FindFirstChildWhichIsA("Animator", true)
	if not animator or boss:GetAttribute("Dead") then
		return
	end
	local frozen = {}
	for _, track in animator:GetPlayingAnimationTracks() do
		frozen[track] = track.Speed
		track:AdjustSpeed(0)
	end
	task.delay(seconds, function()
		for track, speed in frozen do
			if track.IsPlaying and track.Speed == 0 then
				track:AdjustSpeed(speed)
			end
		end
	end)
end

-- Private Methods
function BossAnimationController:addBoss(boss: Instance)
	if not boss:IsA("Model") or self.Bosses[boss] then
		return
	end
	self.Bosses[boss] = true
	self.AnimalAnimationController:Add(boss)

	boss:GetAttributeChangedSignal("AttackAt"):Connect(function()
		local attackAt = boss:GetAttribute("AttackAt")
		-- Late (it streamed in mid-attack, or lag): skip it rather than play it out of step.
		if attackAt and not boss:GetAttribute("Dead") and workspace:GetServerTimeNow() - attackAt < zonesConfig.BossMoves.HitAt then
			self.AnimalAnimationController:PlayAttack(boss, boss:GetAttribute("Attack"), look.AttackSpeed)
		end
	end)
end

-- LifeCycle
function BossAnimationController:KnitInit()
	self.AnimalAnimationController = knit.GetController("AnimalAnimationController")
end

function BossAnimationController:KnitStart()
	for _, boss in CollectionService:GetTagged("Boss") do
		task.spawn(self.addBoss, self, boss)
	end
	CollectionService:GetInstanceAddedSignal("Boss"):Connect(function(boss)
		self:addBoss(boss)
	end)
	CollectionService:GetInstanceRemovedSignal("Boss"):Connect(function(boss)
		self.Bosses[boss] = nil
		self.AnimalAnimationController:Remove(boss)
	end)
end

return BossAnimationController
