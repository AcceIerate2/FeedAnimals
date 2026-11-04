-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local bossAssets = ServerStorage:WaitForChild("Assets"):WaitForChild("Bosses")
local bossCollisionGroup = "Bosses" -- collides with nothing (server/world/physics)

-- Helper Functions
-- A boss sound (zonesConfig.Sounds) that fades out to silent MaxDistance studs from the boss.
local function makeSound(name: string, config, parent: Instance): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = config.Id
	sound.Volume = config.Volume
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = config.FullVolumeDistance
	sound.RollOffMaxDistance = config.MaxDistance
	sound.Parent = parent
	return sound
end

-->
-- Each zone's boss bee: spawns on the zone's BossSpawn hovering (its idle animation), attacks every player
-- within its radius, and when its Health attribute hits 0 it plays its death animation, lays an egg and
-- respawns after the zone's timer. The client (BossController) draws the health bar, the hit flash and the
-- countdowns from attributes, and turns the boss to face the local player.
local BossService = knit.CreateService({
	Name = "BossService",
	Client = {
		DamageDealt = knit.CreateSignal(), -- (boss, amount) to the player who hit it, for the damage number
	},
	Config = zonesConfig,
	Bosses = {}, -- [zoneName]: the zone's current boss model
	LastHitBy = {}, -- [boss]: the player who hit it last
})

-- Public Methods
function BossService:GetBoss(zoneName: string): Model?
	return self.Bosses[zoneName]
end

-- Weapons call this; damage is scaled by the player's Damage upgrade.
function BossService:DamageBoss(player: Player, boss: Model, damage: number)
	if boss:GetAttribute("Dead") or self.Bosses[boss:GetAttribute("Zone")] ~= boss then
		return
	end

	local amount = damage * self.StatUpgradeService:GetMultiplier(player, "Damage")
	self.LastHitBy[boss] = player -- it's knocked away from them if this kills it
	self.Client.DamageDealt:Fire(player, boss, amount)
	boss:SetAttribute("Health", math.max(boss:GetAttribute("Health") - amount, 0))
end

-- Private Methods
-- The living players' humanoids within the boss's AttackRange (along the ground).
function BossService:targets(_zone, boss: Model): { Humanoid }
	local origin = boss:GetPivot().Position
	local range = boss:GetAttribute("AttackRange") or 0
	local humanoids = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			humanoid
			and root
			and humanoid.Health > 0
			and ((root.Position - origin) * Vector3.new(1, 0, 1)).Magnitude <= range
		then
			table.insert(humanoids, humanoid)
		end
	end
	return humanoids
end

function BossService:sting(zone, boss: Model)
	if boss:GetAttribute("Dead") then
		return
	end
	for _, humanoid in self:targets(zone, boss) do
		humanoid:TakeDamage(zone.Boss.Damage)
		self:Knockback(humanoid)
	end
end

-- Knocks back whoever gets stung, or hit by another player: KnockbackAt (server time) on their character tells
-- every player's screen to play it (CharacterMovesController).
function BossService:Knockback(humanoid: Humanoid)
	local character = humanoid.Parent
	if humanoid.Health <= 0 or not character then
		return
	end
	character:SetAttribute("KnockbackAt", workspace:GetServerTimeNow())
end

function BossService:spawnBoss(zone)
	local zoneModel = self.Zones:FindFirstChild(zone.Zone)
	if not zoneModel then
		return -- not built yet (zonesConfig can list zones ahead of the map)
	end
	local spawnPart = zoneModel:FindFirstChild("BossSpawn")
	local template = bossAssets:FindFirstChild(zone.Boss.Model)
	if not spawnPart or not template then
		warn(`[BossService] {zone.Zone} needs a BossSpawn part and ServerStorage.Assets.Bosses.{zone.Boss.Model}`)
		return
	end

	-- BossSpawn's pivot is on the ground; the boss hovers HoverHeight above it, measured from its lowest point.
	local boxCFrame, boxSize = template:GetBoundingBox()
	local pivotAboveBottom = template:GetPivot().Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)
	local boss = template:Clone()
	boss.Name = "Boss"
	boss.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the client sets it up all at once
	boss:PivotTo(spawnPart:GetPivot() * CFrame.new(0, zone.Boss.HoverHeight + pivotAboveBottom, 0))
	boss:SetAttribute("Zone", zone.Zone)
	boss:SetAttribute("DisplayName", zone.Boss.Name)
	boss:SetAttribute("MaxHealth", zone.Boss.Health)
	boss:SetAttribute("Health", zone.Boss.Health)
	boss:SetAttribute("FaceRadius", zone.Boss.FaceRadius)
	-- Its sting reaches past its body by AttackPadding (its size at rest, so the same every spawn).
	boss:SetAttribute("AttackRange", math.max(boxSize.X, boxSize.Z) / 2 + self.Config.AttackPadding)
	boss:SetAttribute("Damage", zone.Boss.Damage)
	boss:AddTag("Boss")
	-- Players walk through it. (The Humanoid forces its Torso to collide, so the collision group does it.)
	for _, part in boss:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CollisionGroup = bossCollisionGroup
		end
	end

	-- Only for Roblox's default name and health bar over its head: no physics or state (it's anchored and
	-- animated), and its joints stay together when it dies. Its health follows the Health attribute.
	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayName = zone.Boss.Name
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	humanoid.NameDisplayDistance = 150
	humanoid.HealthDisplayDistance = 150
	humanoid.MaxHealth = zone.Boss.Health
	humanoid.Health = zone.Boss.Health
	humanoid.Parent = boss
	-- Animated in code on each player's screen (BossAnimationController), so no animation player is needed.
	local controller = boss:FindFirstChildOfClass("AnimationController")
	if controller then
		controller:Destroy()
	end
	boss:GetAttributeChangedSignal("Health"):Connect(function()
		humanoid.Health = boss:GetAttribute("Health")
	end)

	-- Its buzzing (until it dies) and the swing of its sting, only heard up close.
	local root = boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart", true)
	local buzz = makeSound("Buzz", self.Config.Sounds.Buzz, root)
	buzz.Looped = true
	makeSound("AttackSound", self.Config.Sounds.Attack, root)

	boss:GetAttributeChangedSignal("Dead"):Connect(function()
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		buzz:Stop()
	end)

	boss.Parent = zoneModel
	buzz.TimePosition = math.random() * 5 -- so bosses near each other don't buzz in sync
	buzz:Play()
	self.Bosses[zone.Zone] = boss
	zoneModel:SetAttribute("RespawnAt", nil)

	boss:GetAttributeChangedSignal("Health"):Connect(function()
		if boss:GetAttribute("Health") <= 0 and not boss:GetAttribute("Dead") then
			self:killBoss(zone, boss)
		end
	end)

	-- Stings whenever someone's in range: AttackAt tells every player's screen to play the strike (and its
	-- swing sound, lunge and jolt) from that moment; the damage lands on the stab, HitAt in.
	local moves = self.Config.BossMoves
	task.spawn(function()
		while true do
			task.wait(zone.Boss.AttackInterval)
			if self.Bosses[zone.Zone] ~= boss or boss:GetAttribute("Dead") then
				break
			end
			if #self:targets(zone, boss) > 0 then
				boss:SetAttribute("AttackAt", workspace:GetServerTimeNow())
				task.delay(moves.HitAt, function()
					self:sting(zone, boss)
				end)
			end
		end
	end)
end

function BossService:killBoss(zone, boss: Model)
	local zoneModel = boss.Parent
	boss:SetAttribute("Dead", true)
	boss:SetAttribute("DiedAt", workspace:GetServerTimeNow()) -- every screen plays its death jolt from now
	zoneModel:SetAttribute("RespawnAt", workspace:GetServerTimeNow() + zone.Boss.RespawnTime)

	-- The eggs burst out of its body the moment it dies (BossController plays the reward sound).
	local boxCFrame = boss:GetBoundingBox()
	for _ = 1, zone.Egg.Amount or 1 do
		self:layEgg(zone, zoneModel, boxCFrame.Position, self.EggService.Config.Roll(self.Config.EggOdds(zone)))
	end

	-- Jolts on the spot (its death animation), breaks apart, the pieces lie a moment, then fade away.
	local killer = self.LastHitBy[boss]
	self.LastHitBy[boss] = nil
	local broken = false
	local function breakApart()
		if broken or not boss.Parent then
			return
		end
		broken = true
		self:breakApart(boss, killer)
		task.delay(self.Config.CorpseTime, function()
			self:fadeAway(boss)
		end)
	end

	task.delay(self.Config.BossMoves.DeathJolt, breakApart) -- once its jolt is over

	task.delay(zone.Boss.RespawnTime, function()
		if self.Bosses[zone.Zone] == boss then
			self:spawnBoss(zone)
		end
	end)
end

-- Like a LEGO game: it breaks into its big pieces where they join the torso: each arm (with its forearm and
-- claw), the head (with everything on it), each wing and the waist (with the abdomen and legs) come off whole,
-- and armour, spikes and bands stay on the torso. Each piece keeps the pose it was in and pops a little way
-- out from the middle (and away from the killer), tumbling, then drops and settles.
function BossService:breakApart(boss: Model, killer: Player?)
	local settings = self.Config.BreakApart
	local root = boss:FindFirstChild("HumanoidRootPart")
	local center = boss:GetBoundingBox().Position

	local character = killer and killer.Character
	local killerRoot = character and character:FindFirstChild("HumanoidRootPart")
	local away = killerRoot and (center - killerRoot.Position) * Vector3.new(1, 0, 1)
	away = if away and away.Magnitude > 0.1 then away.Unit else Vector3.zero

	-- The torso is what the root joint holds; a joint off it comes apart if something more hangs off its part
	-- (a limb) or it's a wing.
	local torso
	local hasChildren = {}
	for _, motor in boss:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			hasChildren[motor.Part0] = true
			if motor.Part0 == root then
				torso = motor.Part1
			end
		end
	end
	local pieces = { torso }
	for _, motor in boss:GetDescendants() do
		if not motor:IsA("Motor6D") or not motor.Part0 or not motor.Part1 then
			continue
		end
		local comesOff = motor.Part0 == torso and (hasChildren[motor.Part1] or motor.Part1.Name:find("Wing") ~= nil)
		if comesOff then
			table.insert(pieces, motor.Part1)
		elseif motor.Part0 ~= root then
			-- Held where it is now (as animated), so the piece keeps its pose.
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = motor.Part0, motor.Part1
			weld.Parent = motor.Part1
		end
		motor.Enabled = false
	end

	for _, part in boss:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.Anchored = false
			part.CollisionGroup = "BossRagdoll"
			part.CanCollide = true
			pcall(part.SetNetworkOwner, part, nil)
		end
	end
	if root then
		-- Joined to nothing now: it stays put, invisible, where the boss was.
		root.Anchored = true
		root.Transparency = 1
		root.CanCollide = false
	end

	for _, piece in pieces do
		if not piece then
			continue
		end
		local outward = (piece.AssemblyCenterOfMass - center) * Vector3.new(1, 0, 1)
		outward = if outward.Magnitude > 0.05
			then outward.Unit
			else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
		piece.AssemblyLinearVelocity = outward * settings.Burst
			+ Vector3.new(0, settings.Pop * (0.7 + math.random() * 0.6), 0)
			+ away * settings.Push
		piece.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			* settings.Spin
			* (0.5 + math.random() * 0.5)
	end
end

-- The scattered pieces fade out one after another, then the boss is gone.
function BossService:fadeAway(boss: Model)
	local settings = self.Config.BreakApart
	if not boss.Parent then
		return
	end
	for _, part in boss:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local fade = TweenInfo.new(settings.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, math.random() * settings.FadeStagger)
			TweenService:Create(part, fade, { Transparency = 1 }):Play()
			for _, decal in part:GetChildren() do
				if decal:IsA("Decal") or decal:IsA("Texture") then
					TweenService:Create(decal, fade, { Transparency = 1 }):Play()
				end
			end
		end
	end
	task.delay(settings.FadeStagger + settings.FadeTime, function()
		boss:Destroy()
	end)
end

-- Launches an egg from the boss's body in an arc (trailing a tapered streak) to a random spot around it;
-- it can be picked up once it lands. Its size is rolled now (beesConfig.Size), and it looks that big.
function BossService:layEgg(zone, zoneModel: Model, from: Vector3, eggId: string)
	local flight = self.Config.EggFlight
	local ground = zoneModel.Ground
	local weight = beesConfig.RollWeight(eggId)
	local normal = self.EggService.Config.BaseSize(eggId)
	local size = self.EggService.Config.ShownSize(eggId, weight) -- the same size it'll be in your hand and on your plot
	local groundY = ground.Position.Y + ground.Size.Y / 2 + size.Y / 2
	local angle = math.random() * math.pi * 2
	-- Big ones land further out, so they don't sit on the boss's spot.
	local distance = flight.MinDistance + math.random() * (flight.MaxDistance - flight.MinDistance)
		+ (size.X - normal.X) / 2
	local landing = Vector3.new(from.X + math.cos(angle) * distance, groundY, from.Z + math.sin(angle) * distance)

	local eggConfig = self.EggService.Config.Eggs[eggId]
	local egg = self.EggService:MakeEggPart(eggId, size)
	egg.Name = "Egg"
	egg.Anchored = true
	egg.Position = from
	egg:SetAttribute("Weight", weight)
	egg:SetAttribute("EggId", eggId)
	egg:SetAttribute("EggName", eggConfig.Name)
	egg:SetAttribute("Zone", zone.Zone)
	egg:SetAttribute("ExpiresAt", workspace:GetServerTimeNow() + flight.Time + zone.Egg.Lifetime)

	-- Trail between two points across the egg, thin at both ends of the streak.
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, size.Y * 0.3, 0)
	top.Parent = egg
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -size.Y * 0.3, 0)
	bottom.Parent = egg
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = flight.TrailLifetime
	trail.Color = ColorSequence.new(eggConfig.Color:Lerp(Color3.new(1, 1, 1), 0.4), eggConfig.Color)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.Parent = egg

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick Up"
	prompt.ObjectText = eggConfig.Name
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = self.Config.PickupDistance + (size.X - normal.X) / 2 -- from its side
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = egg
	prompt.Triggered:Connect(function(player: Player)
		self:pickUpEgg(player, egg, eggId, weight)
	end)

	egg:AddTag("BossEgg")
	egg.Parent = zoneModel

	-- Flies up and over, tumbling whole turns so it lands upright. Each player's screen plays the flight from
	-- these (EggVisualController), so it's smooth; here it just lands when it's over.
	local spin = Vector3.new(math.random(-2, 2), math.random(1, 2), math.random(-1, 1)) * math.pi * 2
	egg:SetAttribute("FlightFrom", from)
	egg:SetAttribute("FlightTo", landing)
	egg:SetAttribute("FlightSpin", spin)
	egg:SetAttribute("FlightHeight", flight.Height)
	egg:SetAttribute("FlightTime", flight.Time)
	egg:SetAttribute("FlightStart", workspace:GetServerTimeNow())
	task.delay(flight.Time, function()
		if egg.Parent then
			egg.CFrame = CFrame.new(landing)
			trail.Enabled = false
			prompt.Enabled = true
		end
	end)

	task.delay(flight.Time + zone.Egg.Lifetime, function()
		if egg.Parent then
			egg:Destroy()
		end
	end)
end

function BossService:pickUpEgg(player: Player, egg: Part, eggId: string, weight: number)
	if not egg.Parent or not self.DataService:GetProfile(player) then
		return
	end
	egg:Destroy() -- first, so a second prompt trigger finds it gone
	self.EggService:GiveEgg(player, eggId, 1, weight) -- it keeps its weight
end

-- LifeCycle
function BossService:KnitInit()
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.EggService = knit.GetService("EggService")
	self.DataService = knit.GetService("DataService")
	self.Zones = workspace:WaitForChild("Zones")
end

function BossService:KnitStart()
	for _, zone in self.Config.Zones do
		self:spawnBoss(zone)
	end
end

return BossService
