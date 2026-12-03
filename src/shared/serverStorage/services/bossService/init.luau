-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local carryConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.carryConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local bossEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.bossEffectsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Essentials
local bossCollisionGroup = "Bosses" -- collides with nothing (server/world/physics)

-- Helper Functions
-- A boss sound (zonesConfig.Sounds) that fades out to silent MaxDistance studs from the boss. nil without an Id.
local function makeSound(name: string, config, parent: Instance): Sound?
	if not config.Id or config.Id == "" then
		return nil
	end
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

-- An invisible, anchored part in the boss model that nothing touches.
local function makeHelperPart(name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CollisionGroup = bossCollisionGroup
	return part
end

-->
-- Each zone's boss, a giant animal: spawns on the zone's BossSpawn (playing its idle), attacks every player
-- within its radius, and when its Health attribute hits 0 it disappears, drops its eggs and respawns after the
-- zone's timer. The client (BossController, BossAnimationController) draws the health bar, the hit flash, the
-- countdowns and its animations from attributes, and turns the boss to face the local player.
local BossService = knit.CreateService({
	Name = "BossService",
	Client = {
		DamageDealt = knit.CreateSignal(), -- (boss, amount) to the player who hit it, for the damage number
		Notify = knit.CreateSignal(), -- (notification data) "King Bunny Respawned!" when a skip brings a boss back, to everyone
	},
	SkipRequests = {}, -- [player]: the zone they last asked to skip the respawn of (zonesConfig.BossSkip)
	Config = zonesConfig,
	Bosses = {}, -- [zoneName]: the zone's current boss model
	LastHit = {}, -- [boss]: os.clock() it was last hit (its regen waits for a lull)
	Hitters = {}, -- [boss]: { [player]: true } everyone who's hit it
	BossKilled = Signal.new(), -- (zone, { players who hit it })
})

-- Client Exposed Methods
-- The Skip button under a respawn countdown: remembers which zone they're about to pay to skip (the purchase only
-- says which price tier). Returns whether that zone can be skipped right now.
function BossService.Client:RequestSkip(player: Player, zoneName: any): boolean
	local server = self.Server
	if typeof(zoneName) ~= "string" or not server.Config.BossSkipFor(zoneName) or not server:IsRespawning(zoneName) then
		return false
	end
	server.SkipRequests[player] = zoneName
	return true
end

-- Public Methods
-- Whether this zone's boss is dead and counting down to its respawn.
function BossService:IsRespawning(zoneName: string): boolean
	local zoneModel = self.Zones and self.Zones:FindFirstChild(zoneName)
	return zoneModel ~= nil and zoneModel:GetAttribute("RespawnAt") ~= nil
end

-- A Skip bought (zonesConfig.BossSkip tier tierIndex): brings back the boss of the zone they asked to skip, for the
-- whole server, and tells everyone it respawned. Returns false if there's nothing of that tier to skip (the purchase pays cash
-- instead).
function BossService:SkipRespawn(player: Player, tierIndex: number): boolean
	local zoneName = self.SkipRequests[player]
	local index = zoneName and self.Config.BossSkipFor(zoneName)
	if not zoneName or index ~= tierIndex or not self:IsRespawning(zoneName) then
		return false
	end
	local zone
	for _, data in self.Config.Zones do
		if data.Zone == zoneName then
			zone = data
		end
	end
	if not zone then
		return false
	end
	self.SkipRequests[player] = nil
	self:spawnBoss(zone) -- (the countdown's own respawn then finds a newer boss and does nothing)
	local bossName = zone.Boss.Name or "Boss"
	self.Client.Notify:FireAll(notificationConfig.Make(`{notificationConfig.Bad(bossName)} {notificationConfig.Good("Respawned")}!`, "Accept"))
	return true
end

function BossService:GetBoss(zoneName: string): Model?
	return self.Bosses[zoneName]
end

-- Weapons call this; damage is scaled by the player's Damage upgrade.
function BossService:DamageBoss(player: Player, boss: Model, damage: number)
	if boss:GetAttribute("Dead") or self.Bosses[boss:GetAttribute("Zone")] ~= boss then
		return
	end

	local amount = damage
		* self.StatUpgradeService:GetMultiplier(player, "Damage")
		* knit.GetService("EventService"):Multiplier("BossDamage") -- (a BossDamage event)
	self.Client.DamageDealt:Fire(player, boss, amount)
	boss:SetAttribute("Health", math.max(boss:GetAttribute("Health") - amount, 0))
	self.LastHit[boss] = os.clock() -- holds off its regen
	self.Hitters[boss] = self.Hitters[boss] or {}
	if not self.Hitters[boss][player] then
		knit.GetService("MetricsService"):BossHit(player, boss, boss:GetAttribute("Zone")) -- their Boss Fight funnel
	end
	self.Hitters[boss][player] = true
end

-- Private Methods
-- Damaged bosses nobody's hit for a while heal back up (Config.BossRegen), every Interval seconds.
function BossService:regenerate(deltaTime: number)
	local regen = self.Config.BossRegen
	local now = os.clock()
	for _, boss in self.Bosses do
		local health, maxHealth = boss:GetAttribute("Health"), boss:GetAttribute("MaxHealth")
		if
			boss.Parent
			and not boss:GetAttribute("Dead")
			and health and maxHealth
			and health > 0
			and health < maxHealth
			and now - (self.LastHit[boss] or 0) >= regen.Delay
		then
			boss:SetAttribute("Health", math.min(health + maxHealth * regen.PerSecond * deltaTime, maxHealth))
		end
	end
	for boss in self.LastHit do
		if not boss.Parent then
			self.LastHit[boss] = nil
		end
	end
end

-- The living players' humanoids within the boss's AttackRange (along the ground).
function BossService:targets(_zone, boss: Model): { Humanoid }
	local origin = self:Position(boss)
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

function BossService:hit(zone, boss: Model)
	if boss:GetAttribute("Dead") then
		return
	end
	for _, humanoid in self:targets(zone, boss) do
		humanoid:TakeDamage(zone.Boss.Damage)
		self:Knockback(humanoid)
	end
end

-- Knocks back whoever gets hit by a boss, or by another player: KnockbackAt (server time) on their character
-- tells every player's screen to play it (CharacterMovesController).
function BossService:Knockback(humanoid: Humanoid)
	local character = humanoid.Parent
	if humanoid.Health <= 0 or not character then
		return
	end
	character:SetAttribute("KnockbackAt", workspace:GetServerTimeNow())
end

-- The zone's animal at its boss Size, with an invisible HumanoidRootPart on the ground under its middle (its
-- pivot) and a Head on top (for its name and health bar).
function BossService:buildBoss(zone): Model?
	local settings = zone.Boss
	local template = animalsConfig.Template(settings.Animal) -- always the Normal model
	if not template or not template.PrimaryPart then
		return nil
	end
	local boss = template:Clone()
	local box = template:GetExtentsSize()
	boss:ScaleTo(template:GetScale() * settings.Size / math.max(box.X, box.Y, box.Z))
	boss:PivotTo(CFrame.new())
	for _, part in boss:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CollisionGroup = bossCollisionGroup
		end
	end

	local boxCFrame, boxSize = boss:GetBoundingBox()
	-- Its body at rest, from its pivot (it's at the origin here): what weapons reach from (zonesConfig.DistanceToBoss).
	boss:SetAttribute("HitBoxOffset", boxCFrame)
	boss:SetAttribute("HitBoxSize", boxSize)
	local bottom = Vector3.new(boxCFrame.Position.X, boxCFrame.Position.Y - boxSize.Y / 2, boxCFrame.Position.Z)
	local root = makeHelperPart("HumanoidRootPart", Vector3.new(2, 2, 2), CFrame.new(bottom) * boss:GetPivot().Rotation)
	root.Parent = boss
	local head = makeHelperPart(
		"Head",
		Vector3.new(1, 1, 1),
		CFrame.new(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2 + 0.5, 0))
	)
	head.Parent = boss
	boss.PrimaryPart = root
	return boss
end

function BossService:spawnBoss(zone)
	local zoneModel = self.Zones:FindFirstChild(zone.Zone)
	if not zoneModel then
		return -- not built yet (zonesConfig can list zones ahead of the map)
	end
	local spawnPart = zoneModel:FindFirstChild("BossSpawn")
	local boss = self:buildBoss(zone)
	if not spawnPart or not boss then
		warn(`[BossService] {zone.Zone} needs a BossSpawn part and the animal {zone.Boss.Animal} in ReplicatedStorage.Assets.Animals`)
		if boss then
			boss:Destroy()
		end
		return
	end

	-- BossSpawn's pivot is on the ground; the boss stands HoverHeight above it.
	local _, boxSize = boss:GetBoundingBox()
	boss.Name = "Boss"
	boss.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the client sets it up all at once
	boss:PivotTo(spawnPart:GetPivot() * CFrame.new(0, zone.Boss.HoverHeight or 0, 0))
	boss:SetAttribute("Zone", zone.Zone)
	boss:SetAttribute("AnimalId", zone.Boss.Animal) -- its animations (animalAnimationsConfig)
	boss:SetAttribute("Attack", zone.Boss.Attack)
	boss:SetAttribute("DisplayName", zone.Boss.Name)
	boss:SetAttribute("MaxHealth", zone.Boss.Health)
	boss:SetAttribute("Health", zone.Boss.Health)
	boss:SetAttribute("FaceRadius", zone.Boss.FaceRadius)
	-- Its attack reaches past its body by AttackPadding (its size at rest, so the same every spawn).
	boss:SetAttribute("AttackRange", self.Config.BossRadius(boss) + self.Config.AttackPadding)
	boss:SetAttribute("Damage", zone.Boss.Damage)
	boss:AddTag("Boss")

	-- Roblox's own name and health bar over its head (the bar once it's been hit).
	local overhead = self:makeOverhead(boss, zone.Boss.Name)

	-- Its sound while it's alive and the swing of its attack, only heard up close.
	local root = boss.PrimaryPart
	local ambient = makeSound("Ambient", self.Config.Sounds.Ambient, root)
	if ambient then
		ambient.Looped = true
	end
	makeSound("AttackSound", self.Config.Sounds.Attack, root)

	boss:GetAttributeChangedSignal("Dead"):Connect(function()
		overhead.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		if ambient then
			ambient:Stop()
		end
	end)

	-- It starts standing on its spawn; roam() walks it around from there.
	local home = boss:GetPivot().Position
	boss:SetAttribute("RoamFrom", home)
	boss:SetAttribute("RoamTo", home)
	boss:SetAttribute("RoamStart", 0)
	boss:SetAttribute("RoamTime", 0)

	boss.Parent = zoneModel
	if self.Config.Roam.Enabled then
		task.defer(self.roam, self, zone, boss, home, math.max(boxSize.X, boxSize.Z) / 2) -- once it's the zone's boss
	end
	if ambient then
		ambient.TimePosition = math.random() * 5 -- so bosses near each other aren't in sync
		ambient:Play()
	end
	self.Bosses[zone.Zone] = boss
	zoneModel:SetAttribute("RespawnAt", nil)

	boss:GetAttributeChangedSignal("Health"):Connect(function()
		if boss:GetAttribute("Health") <= 0 and not boss:GetAttribute("Dead") then
			self:killBoss(zone, boss)
		end
	end)

	-- Attacks whenever someone's in range: AttackAt tells every player's screen to play the attack (and its
	-- swing sound, lunge and jolt) from that moment; the damage lands on the hit, HitAt in.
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
					self:hit(zone, boss)
				end)
			end
		end
	end)
end

-- Roblox's own name and health bar (the bar once it's been hit) over its Head, from a Humanoid straight in the
-- boss, like BeeGame's bosses. Only for those: no physics or state (it's anchored), and it stays together when it
-- dies. Its animal's Animator moves under the Humanoid: with a Humanoid in the model, Roblox only plays the
-- Humanoid's Animator (AnimalAnimationController finds it wherever it is).
function BossService:makeOverhead(boss: Model, name: string): Humanoid
	local look = bossEffectsConfig.Overhead
	local head = boss:FindFirstChild("Head")
	if head then
		head.Transparency = 0.99 -- Roblox doesn't draw the name over a fully see-through Head
		head.CanQuery = true -- nor over one that can't be queried (with CanCollide off, CanQuery false takes effect)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = name
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.NameOcclusion = Enum.NameOcclusion.NoOcclusion -- its own body doesn't hide it
	humanoid.NameDisplayDistance = look.MaxDistance
	humanoid.HealthDisplayDistance = look.MaxDistance
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	humanoid.MaxHealth = boss:GetAttribute("MaxHealth")
	humanoid.Health = boss:GetAttribute("Health")

	local controller = boss:FindFirstChildOfClass("AnimationController")
	local animator = controller and controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	if controller then
		controller:Destroy()
	end
	humanoid.Parent = boss

	boss:GetAttributeChangedSignal("Health"):Connect(function()
		humanoid.Health = math.max(boss:GetAttribute("Health") or 0, 0)
	end)
	return humanoid
end

-- Keeps a spot inside the zone's Ground, far enough from its edge for the boss's body (halfSize) to fit.
function BossService:clampToGround(zone, point: Vector3, halfSize: number): Vector3
	local zoneModel = self.Zones:FindFirstChild(zone.Zone)
	local ground = zoneModel and zoneModel:FindFirstChild("Ground")
	if not ground or not ground:IsA("BasePart") then
		return point
	end
	local margin = self.Config.Roam.EdgeMargin + halfSize
	local localPoint = ground.CFrame:PointToObjectSpace(point)
	local limitX = math.max(ground.Size.X / 2 - margin, 0)
	local limitZ = math.max(ground.Size.Z / 2 - margin, 0)
	localPoint = Vector3.new(math.clamp(localPoint.X, -limitX, limitX), localPoint.Y, math.clamp(localPoint.Z, -limitZ, limitZ))
	local clamped = ground.CFrame:PointToWorldSpace(localPoint)
	return Vector3.new(clamped.X, point.Y, clamped.Z)
end

-- A random spot it can wander to: within Roam.Radius of its spawn and inside its zone's Ground.
function BossService:roamTarget(zone, home: Vector3, halfSize: number): Vector3
	local radius = self.Config.Roam.Radius
	local angle = math.random() * math.pi * 2
	local distance = math.sqrt(math.random()) * radius
	return self:clampToGround(zone, home + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance), halfSize)
end

-- Starts a walk from where it is now to there at that speed (easing in and out). Returns how long it takes.
function BossService:walkTo(boss: Model, to: Vector3, speed: number): number
	local now = workspace:GetServerTimeNow()
	local from = self.Config.RoamPosition(boss, now) or boss:GetPivot().Position
	local length = (to - from).Magnitude / speed
	boss:SetAttribute("RoamFrom", from)
	boss:SetAttribute("RoamTo", to)
	boss:SetAttribute("RoamTime", length)
	boss:SetAttribute("RoamStart", now)
	return length
end

-- Stops its walk where it is now.
function BossService:stopRoaming(boss: Model)
	local now = workspace:GetServerTimeNow()
	local here = self.Config.RoamPosition(boss, now)
	boss:SetAttribute("RoamFrom", here)
	boss:SetAttribute("RoamTo", here)
	boss:SetAttribute("RoamStart", now)
	boss:SetAttribute("RoamTime", 0)
end

-- Wanders until it dies, checked every Roam.Tick (its Roam attributes say where it walks, so every screen walks it
-- the same way): stands a moment, walks somewhere near its spawn, and so on. While anyone's in its attack range it
-- stops where it is to fight (Roam.StopToFight).
function BossService:roam(zone, boss: Model, home: Vector3, halfSize: number)
	local roam = self.Config.Roam
	local function alive(): boolean
		return self.Bosses[zone.Zone] == boss and not boss:GetAttribute("Dead") and boss.Parent ~= nil
	end
	local function pause(): number
		return roam.Pause.Min + math.random() * (roam.Pause.Max - roam.Pause.Min)
	end

	local nextWander = workspace:GetServerTimeNow() + pause()
	while alive() do
		local now = workspace:GetServerTimeNow()
		local walking = self.Config.RoamHeading(boss, now) ~= nil
		local fighting = roam.StopToFight and #self:targets(zone, boss) > 0

		if fighting then
			if walking then
				self:stopRoaming(boss)
			end
			nextWander = now + pause()
		elseif not walking and now >= nextWander then
			local length = self:walkTo(boss, self:roamTarget(zone, home, halfSize), roam.Speed)
			nextWander = now + length + pause()
		end
		task.wait(roam.Tick)
	end
end

-- Where the boss is now: on its walk (zonesConfig.RoamPosition). The server leaves the model where it spawned;
-- every player's screen moves it along its walk, so this is where it is for range checks.
function BossService:Position(boss: Model): Vector3
	return self.Config.RoamPosition(boss, workspace:GetServerTimeNow()) or boss:GetPivot().Position
end

function BossService:killBoss(zone, boss: Model)
	local zoneModel = boss.Parent
	boss:SetAttribute("DiedAt", workspace:GetServerTimeNow()) -- (first: screens read it when Dead changes)
	boss:SetAttribute("Dead", true)
	zoneModel:SetAttribute("RespawnAt", workspace:GetServerTimeNow() + zone.Boss.RespawnTime)

	-- The eggs burst out of its body the moment it dies (BossController plays the reward sound). Each rolls its
	-- own animal, mutation and size.
	local _, boxSize = boss:GetBoundingBox()
	local middle = self:Position(boss) + Vector3.new(0, boxSize.Y / 2, 0)
	for _ = 1, zone.Egg.Amount or 1 do
		local animalId = self.EggService.Config.Roll(self.Config.EggOdds(zone))
		local eggId = self.EggService.Config.EggId(animalId, animalsConfig.RollMutation())
		self:LayEgg(zone, zoneModel, middle, eggId, animalsConfig.RollWeight(animalId, zone.Egg.MaxSize))
	end
	local hitters = {}
	for player in self.Hitters[boss] or {} do
		if player.Parent then
			table.insert(hitters, player)
		end
	end
	self.Hitters[boss] = nil
	knit.GetService("MetricsService"):BossKilled(boss, zone.Zone, hitters)
	self.BossKilled:Fire(zone, hitters)

	-- Then it's gone (a moment later, so every screen gets its last hit: the flash and the defeat sound).
	task.delay(self.Config.DisappearDelay, function()
		boss:Destroy()
	end)

	task.delay(zone.Boss.RespawnTime, function()
		if self.Bosses[zone.Zone] == boss then
			self:spawnBoss(zone)
		end
	end)
end

-- Launches an egg (this egg id, at this weight: its size, animalsConfig.Size) from a spot in an arc (trailing a
-- tapered streak) to a random spot around it; it can be picked up (carried, CarryService) once it lands.
-- Boss drops come from its body; eggs dropped by a dying carrier from where they died (lifetime: theirs).
-- The turn (radians about up) that faces a dropped egg forwards: from the first zone towards the last, the way
-- players run through them. Worked out once from the zones' Grounds in workspace.Zones.
function BossService:eggFacing(): number
	if self.EggFacing then
		return self.EggFacing
	end
	local zones = workspace:FindFirstChild("Zones")
	local first = self.Config.Zones[1]
	local last = self.Config.Zones[#self.Config.Zones]
	local firstGround = zones and zones:FindFirstChild(first.Zone) and zones[first.Zone]:FindFirstChild("Ground")
	local lastGround = zones and zones:FindFirstChild(last.Zone) and zones[last.Zone]:FindFirstChild("Ground")
	local direction = Vector3.new(1, 0, 0)
	if firstGround and lastGround then
		local flat = (lastGround.Position - firstGround.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0 then
			direction = flat.Unit
		end
	end
	-- An egg's front is its -Z (LookVector), so turn that onto the direction.
	self.EggFacing = math.atan2(-direction.X, -direction.Z)
	return self.EggFacing
end

function BossService:LayEgg(zone, zoneModel: Model, from: Vector3, eggId: string, weight: number, lifetime: number?, placeImmediately: boolean?)
	local flight = self.Config.EggFlight
	local ground = zoneModel.Ground
	lifetime = lifetime or zone.Egg.Lifetime
	local normal = self.EggService.Config.BaseSize(eggId)
	local size = self.EggService.Config.ShownSize(eggId, weight) -- the same size it'll be in your hand and on your plot
	local groundY = ground.Position.Y + ground.Size.Y / 2 + size.Y / 2
	local angle = math.random() * math.pi * 2
	-- Big ones land further out, so they don't sit on the boss's spot.
	local distance = flight.MinDistance + math.random() * (flight.MaxDistance - flight.MinDistance)
		+ (size.X - normal.X) / 2
	local landing = Vector3.new(from.X + math.cos(angle) * distance, groundY, from.Z + math.sin(angle) * distance)
	if placeImmediately then
		landing = Vector3.new(from.X, groundY, from.Z)
	end
	local flightTime = if placeImmediately then 0 else flight.Time

	local eggConfig = self.EggService.Config.Eggs[eggId]
	local egg = self.EggService:MakeEggPart(eggId, size)
	egg.Name = "Egg"
	egg.Anchored = true
	egg.Position = from
	egg:SetAttribute("Weight", weight)
	egg:SetAttribute("EggId", eggId)
	egg:SetAttribute("EggName", eggConfig.Name)
	egg:SetAttribute("Zone", zone.Zone)
	egg:SetAttribute("ExpiresAt", workspace:GetServerTimeNow() + flightTime + lifetime)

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
	prompt.ObjectText = `{eggConfig.Name} Egg`
	prompt.HoldDuration = carryConfig.PickupTime
	prompt:AddTag(carryConfig.PickupPromptTag) -- owners of the Fast Pick pass hold it for less (CarryController)
	prompt.MaxActivationDistance = self.Config.PickupDistance + (size.X - normal.X) / 2 -- from its side
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	-- Low on it (eggsConfig.PromptHeight), so it's in reach however big it is.
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = self.EggService.Config.PromptOffset(size.Y)
	spot.Parent = egg
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player: Player)
		self.CarryService:PickUp(player, egg, eggId, weight)
	end)

	if placeImmediately then
		egg.CFrame = CFrame.new(landing) * CFrame.Angles(0, self:eggFacing(), 0)
		trail.Enabled = false
		prompt.Enabled = true
	end
	egg:AddTag("BossEgg")
	egg.Parent = zoneModel

	if placeImmediately then
		-- No Flight attributes: EggVisualController leaves this egg exactly where it was placed.
		task.delay(lifetime, function()
			if egg.Parent then egg:Destroy() end
		end)
		return
	end

	-- Flies up and over, tumbling whole turns so it lands upright. Each player's screen plays the flight from
	-- these (EggVisualController), so it's smooth; here it just lands when it's over.
	local spin = Vector3.new(math.random(-2, 2), math.random(1, 2), math.random(-1, 1)) * math.pi * 2
	local facing = self:eggFacing()
	egg:SetAttribute("FlightFacing", facing)
	egg:SetAttribute("FlightFrom", from)
	egg:SetAttribute("FlightTo", landing)
	egg:SetAttribute("FlightSpin", spin)
	egg:SetAttribute("FlightHeight", flight.Height)
	egg:SetAttribute("FlightTime", flight.Time)
	egg:SetAttribute("FlightStart", workspace:GetServerTimeNow())
	task.delay(flight.Time, function()
		if egg.Parent then
			egg.CFrame = CFrame.new(landing) * CFrame.Angles(0, facing, 0)
			trail.Enabled = false
			prompt.Enabled = true
		end
	end)

	task.delay(flight.Time + lifetime, function()
		if egg.Parent then
			egg:Destroy()
		end
	end)
end

-- LifeCycle
function BossService:KnitInit()
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.EggService = knit.GetService("EggService")
	self.DataService = knit.GetService("DataService")
	self.CarryService = knit.GetService("CarryService")
	self.Zones = workspace:WaitForChild("Zones")
end

function BossService:KnitStart()
	for _, zone in self.Config.Zones do
		self:spawnBoss(zone)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		self.SkipRequests[player] = nil
	end)
	task.spawn(function()
		local interval = self.Config.BossRegen.Interval
		while true do
			self:regenerate(task.wait(interval))
		end
	end)
end

return BossService
