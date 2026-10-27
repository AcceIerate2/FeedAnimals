-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local beesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.beesConfig)
local bossEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.bossEffectsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local player = Players.LocalPlayer
local font = bossEffectsConfig.Font
local hitFlash = bossEffectsConfig.HitFlash
local hitReaction = bossEffectsConfig.HitReaction
local stingEffects = bossEffectsConfig.Sting
local sfx = SoundService:WaitForChild("src"):WaitForChild("Sfx")
local timerColor = bossEffectsConfig.EggTimerColor
local respawnTimerHeight = bossEffectsConfig.RespawnTimerHeight
local damageNumber = bossEffectsConfig.DamageNumber

-- Helper Functions
local function makeText(name: string, parent: Instance, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Position = position
	label.Size = size
	label.ZIndex = 3
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Parent = label
	label.Parent = parent
	return label
end

-- Parented under what it floats over, so it goes away with it.
local function makeBillboard(name: string, adornee: BasePart, size: UDim2, height: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = adornee
	gui.Size = size
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.AlwaysOnTop = true
	gui.Parent = adornee
	return gui
end

local function secondsLeft(timestamp: number): number
	return math.max(math.ceil(timestamp - workspace:GetServerTimeNow()), 0)
end

-->
-- Draws the zone bosses from the attributes BossService sets: the health bar at the top of the HUD, the red
-- flash when they're hit, the damage numbers from your hits, the time left on their eggs and each zone's
-- respawn countdown. Also turns each boss to face this player.
local BossController = knit.CreateController({
	Name = "BossController",
	BarBoss = nil, -- the boss Hud.BossBar is showing
	Facing = {}, -- [boss]: { Home = its spawn LookVector, Radius = its FaceRadius }
	Eggs = {}, -- [egg]: its time left label
	RespawnLabels = {}, -- [zoneModel]: its countdown billboard
})

-- Private Methods
function BossController:flash(highlight: Highlight)
	highlight.FillTransparency = hitFlash.FillTransparency
	highlight.OutlineTransparency = hitFlash.OutlineTransparency
	TweenService:Create(
		highlight,
		TweenInfo.new(hitFlash.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, hitFlash.HoldTime),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
end

-- The damage you just dealt shows in the middle of the boss, floats up and fades away.
function BossController:showDamage(boss: Model, amount: number)
	local root = boss:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	-- The middle of the boss (or somewhere around it, with Spread), pulled out to its surface on the camera's
	-- side so the body doesn't hide it (AlwaysOnTop billboards don't render here).
	local boxCFrame, boxSize = boss:GetBoundingBox()
	local spread = boxSize * damageNumber.Spread
	local center = boxCFrame.Position
		+ Vector3.new(
			(math.random() - 0.5) * spread.X,
			math.random() * spread.Y * 0.5,
			(math.random() - 0.5) * spread.Z
		)
	local toCamera = workspace.CurrentCamera.CFrame.Position - center
	local outward = if toCamera.Magnitude > 0
		then toCamera.Unit * math.min(boxSize.X, boxSize.Z) * 0.6
		else Vector3.zero
	local offset = center + outward - root.Position

	local gui = makeBillboard("DamageNumber", root, damageNumber.Size, 0)
	gui.StudsOffsetWorldSpace = offset
	local label = makeText("Amount", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	label.Text = `-{NumberShortner(math.floor(amount))}`
	label.TextColor3 = damageNumber.Color
	-- Full size from the start (no grow-in), its outline scaled with the text; it fades out the whole way up.
	local outline = label.UIStroke
	outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	outline.Thickness = damageNumber.Outline

	local life = damageNumber.Life
	TweenService:Create(gui, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = offset + Vector3.new(0, damageNumber.Rise, 0),
	}):Play()
	local fade = TweenInfo.new(life, Enum.EasingStyle.Linear)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	task.delay(life, function()
		gui:Destroy()
	end)
end

function BossController:setupBoss(boss: Instance)
	local root = boss:WaitForChild("HumanoidRootPart", 5)
	if not boss:IsA("Model") or not root then
		return
	end

	-- Red flash, only where the boss is visible.
	local highlight = Instance.new("Highlight")
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = hitFlash.Color
	highlight.OutlineColor = hitFlash.Color
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.Adornee = boss
	highlight.Parent = boss

	-- Turns toward you until it dies; it falls over from wherever it's facing.
	local pivot = boss:GetPivot()
	local facing = {
		Home = pivot.LookVector,
		Base = pivot.Position, -- where it hovers; lunges and hit reactions go out from here and come back
		Rotation = pivot.Rotation, -- which way it faces, without a hit's tilt
		Radius = boss:GetAttribute("FaceRadius") or 0,
	}
	self.Facing[boss] = facing

	-- The reward sound for killing it, made (and loaded) now so it plays the instant it dies. On its zone's
	-- BossSpawn, so it isn't cut off when the body goes.
	local defeatSound
	local spawnPart = boss.Parent and boss.Parent:FindFirstChild("BossSpawn")
	if spawnPart and not boss:GetAttribute("Dead") then
		local settings = zonesConfig.Sounds.Defeat
		defeatSound = Instance.new("Sound")
		defeatSound.Name = "DefeatSound"
		defeatSound.SoundId = settings.Id
		defeatSound.Volume = settings.Volume
		defeatSound.RollOffMode = Enum.RollOffMode.Linear
		defeatSound.RollOffMinDistance = settings.FullVolumeDistance
		defeatSound.RollOffMaxDistance = settings.MaxDistance
		defeatSound.Parent = spawnPart
		boss.Destroying:Once(function()
			if not defeatSound.IsPlaying then
				defeatSound:Destroy()
			end
		end)
	end

	local lastHealth = boss:GetAttribute("Health") or 0
	boss:GetAttributeChangedSignal("Health"):Connect(function()
		local health = boss:GetAttribute("Health") or 0
		if health < lastHealth then
			self:flash(highlight)
			self:hitReact(boss, facing)
			if health <= 0 and defeatSound and not defeatSound.IsPlaying then
				defeatSound.Ended:Once(function()
					defeatSound:Destroy()
				end)
				defeatSound:Play()
			end
		end
		lastHealth = health
	end)
	local function checkDead()
		if boss:GetAttribute("Dead") and self.Facing[boss] then
			self.Facing[boss] = nil
			boss:PivotTo(CFrame.new(facing.Base) * facing.Rotation)
		end
	end
	boss:GetAttributeChangedSignal("Dead"):Connect(checkDead)
	checkDead()

	-- Its stinger strike (from AttackAt, server time; BossAnimationController animates it) lunges it at you, as
	-- far as you are, with its swing sound just before the snap and the jolt on the stab.
	local moves = zonesConfig.BossMoves
	boss:GetAttributeChangedSignal("AttackAt"):Connect(function()
		local attackAt = boss:GetAttribute("AttackAt")
		if not attackAt or boss:GetAttribute("Dead") then
			return
		end
		self:startLunge(facing, attackAt)
		local now = workspace:GetServerTimeNow()
		task.delay(math.max(attackAt + moves.SwingAt - now, 0), function()
			local swing = boss:FindFirstChild("AttackSound", true)
			if swing and not boss:GetAttribute("Dead") then
				swing:Play()
			end
		end)
		task.delay(math.max(attackAt + moves.HitAt - now, 0), function()
			if not boss:GetAttribute("Dead") then
				self:stung(boss, facing)
			end
		end)
	end)
end

-- The stab landed: if it got you (the server's AttackRange check), your screen jolts with the impact sound.
function BossController:stung(boss: Model, facing)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local range = boss:GetAttribute("AttackRange") or 0
	if not root or ((root.Position - facing.Base) * Vector3.new(1, 0, 1)).Magnitude > range then
		return
	end
	self.EffectController:PlayEffect("cameraShaker", { Shake = stingEffects.Shake })
	local impact = sfx
	for _, name in string.split(stingEffects.ImpactSound, "/") do
		impact = impact and impact:FindFirstChild(name)
	end
	if impact and impact:IsA("Sound") then
		local sound = impact:Clone()
		sound.Volume = stingEffects.ImpactVolume
		soundHandler:play(sound, { Parent = SoundService, PlayOver = true })
		sound:Destroy()
	end
end

-- Its reaction to a hit from you (turnBosses moves it): starts at full strength on this frame. Hits in quick
-- succession each restart it.
function BossController:hitReact(boss: Model, facing)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local away = root and (facing.Base - root.Position) * Vector3.new(1, 0, 1)
	if not away or away.Magnitude < 0.1 then
		away = -facing.Rotation.LookVector * Vector3.new(1, 0, 1) -- not from you: straight back
	end
	facing.Hit = { Start = os.clock(), Away = away.Unit }
	self:hitStop(boss, facing)
end

-- Freezes its hovering for a moment on impact.
function BossController:hitStop(boss: Model, _facing)
	if hitReaction.HitStop > 0 then
		self.BossAnimationController:Freeze(boss, hitReaction.HitStop)
	end
end

-- The hit's offset and tilt right now: both at their strongest the instant it's hit, dying away from there.
-- The tilt springs back and forth as it goes; the rattle is random each frame for its first moments.
local function hitOffset(hit): (Vector3, CFrame, boolean)
	local settings = hitReaction
	local time = os.clock() - hit.Start
	local decay = math.exp(-time * settings.Settle)
	if decay < 0.01 then
		return Vector3.zero, CFrame.identity, false
	end
	local wobble = math.cos(time * settings.Wobble * 2 * math.pi)
	local tilt = CFrame.fromAxisAngle(Vector3.new(0, 1, 0):Cross(hit.Away), math.rad(settings.Tilt) * decay * wobble)
	local offset = hit.Away * settings.Push * decay
	if time < settings.ShakeTime then
		local shake = settings.Shake * (1 - time / settings.ShakeTime)
		offset += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * shake
	end
	return offset, tilt, true
end

-- How far it lunges: up to the player, less the stinger's reach (so 0 when they're on top of it).
function BossController:startLunge(facing, attackAt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local offset = (root.Position - facing.Base) * Vector3.new(1, 0, 1)
	local lunge = zonesConfig.Lunge
	local distance = math.clamp(offset.Magnitude - lunge.Reach, 0, lunge.Max)
	if distance <= 0 or offset.Magnitude > facing.Radius then
		return
	end
	facing.Lunge = { Start = attackAt, Direction = offset.Unit, Distance = distance }
end

-- The lunge's offset from its Base, on the strike's timings (BossAnimationController's attackKeys):
-- pulls back fast and holds coiled, snaps out past the player's distance in 0.05s on the stab, bounces back off
-- the impact, holds, then eases home.
local function lungeOffset(lunge, time: number): Vector3
	local function smooth(a: number): number
		return a * a * (3 - 2 * a)
	end
	local function out(a: number): number
		return 1 - (1 - a) ^ 3
	end
	local distance = lunge.Distance
	local windUp = math.min(zonesConfig.Lunge.WindUp, distance * 0.3)
	local coiled = windUp * 1.15
	local amount
	if time < 0.18 then
		amount = -windUp * out(time / 0.18)
	elseif time < 0.3 then
		amount = -windUp - (coiled - windUp) * (time - 0.18) / 0.12
	elseif time < 0.35 then
		amount = -coiled + (distance * 1.08 + coiled) * (time - 0.3) / 0.05
	elseif time < 0.39 then
		amount = distance * (1.08 - 0.1 * out((time - 0.35) / 0.04))
	elseif time < 0.5 then
		amount = distance * (0.98 - 0.03 * (time - 0.39) / 0.11)
	elseif time < 0.8 then
		amount = distance * 0.95 * (1 - smooth((time - 0.5) / 0.3))
	else
		amount = 0
	end
	return lunge.Direction * amount
end

-- Only on this client: each boss turns toward the local player while they're within its FaceRadius, and
-- back the way it spawned facing when they leave. The server never turns it, so this doesn't fight it.
function BossController:turnBosses(deltaTime: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local maxStep = math.rad(zonesConfig.TurnSpeed) * deltaTime

	for boss, facing in self.Facing do
		if not boss.Parent then
			self.Facing[boss] = nil
			continue
		end

		local goal = facing.Home
		if root then
			local offset = (root.Position - facing.Base) * Vector3.new(1, 0, 1)
			if offset.Magnitude > 0.1 and offset.Magnitude <= facing.Radius then
				goal = offset.Unit
			end
		end

		local look = facing.Rotation.LookVector * Vector3.new(1, 0, 1)
		local angle = math.atan2(look:Cross(goal).Y, look:Dot(goal))
		local step = math.clamp(angle, -maxStep, maxStep)
		facing.Rotation = CFrame.Angles(0, step, 0) * facing.Rotation

		local position = facing.Base
		local lunge = facing.Lunge
		if lunge then
			local time = workspace:GetServerTimeNow() - lunge.Start
			if time < zonesConfig.BossMoves.AttackLength then
				position += lungeOffset(lunge, math.max(time, 0))
			else
				facing.Lunge = nil
			end
		end
		local tilt = CFrame.identity
		if facing.Hit then
			local offset, hitTilt, active = hitOffset(facing.Hit)
			position += offset
			tilt = hitTilt
			if not active then
				facing.Hit = nil
			end
		end

		-- Moved while it's turning, lunging or reacting, and once more when that stops (to land back home).
		local moving = math.abs(step) > 0.001 or facing.Lunge ~= nil or facing.Hit ~= nil
		if moving or facing.Moving then
			boss:PivotTo(CFrame.new(position) * tilt * facing.Rotation)
		end
		facing.Moving = moving
	end
end

-- Hud.BossBar shows the nearest living boss whose FaceRadius you're in; the fill snaps to its health.
function BossController:updateBossBar()
	local bossBar = self.BossBar
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local nearest, nearestDistance = nil, math.huge
	if root then
		for boss, facing in self.Facing do
			local distance = ((root.Position - boss:GetPivot().Position) * Vector3.new(1, 0, 1)).Magnitude
			if distance <= facing.Radius and distance < nearestDistance then
				nearest, nearestDistance = boss, distance
			end
		end
	end

	bossBar.Visible = nearest ~= nil
	if not nearest then
		self.BarBoss = nil
		return
	end

	local health = nearest:GetAttribute("Health") or 0
	local maxHealth = nearest:GetAttribute("MaxHealth") or 1
	local fill = bossBar.Bar.Fill
	local goal = math.clamp(health / maxHealth, 0, 1)
	if self.BarBoss ~= nearest then
		self.BarBoss = nearest
		bossBar.BossName.Text = nearest:GetAttribute("DisplayName") or "Boss"
		bossBar.Damage.Value.Text = NumberShortner(nearest:GetAttribute("Damage") or 0)
	end
	fill.Size = UDim2.fromScale(goal, 1)
	bossBar.Bar.Value.Text = `{NumberShortner(math.ceil(health))}/{NumberShortner(maxHealth)}`
end

function BossController:setupEgg(egg: Instance)
	if not egg:IsA("BasePart") then
		return
	end

	local gui = makeBillboard("EggInfo", egg, UDim2.fromScale(7, 4), egg.Size.Y / 2 + 2.7)
	local rarity = egg:GetAttribute("Rarity") or "Common"
	local rarityLabel = makeText("Rarity", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25))
	rarityLabel.Text = rarity
	rarityLabel.TextColor3 = rarityColors[rarity] or rarityColors.Common
	local nameLabel = makeText("EggName", gui, UDim2.fromScale(0, 0.25), UDim2.fromScale(1, 0.3))
	nameLabel.Text = egg:GetAttribute("EggName") or "Egg"
	-- Its weight, which it keeps when it's picked up.
	makeText("Weight", gui, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.2)).Text =
		beesConfig.WeightText(egg:GetAttribute("EggId") :: string? or "", egg:GetAttribute("Weight") :: number?)
	local timer = makeText("TimeLeft", gui, UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25))
	timer.TextColor3 = timerColor
	self.Eggs[egg] = timer
end

-- Shown on a zone's BossSpawn once the dead boss has disappeared, until the next one spawns.
function BossController:updateRespawn(zoneModel: Instance)
	local respawnAt = zoneModel:GetAttribute("RespawnAt")
	local spawnPart = zoneModel:FindFirstChild("BossSpawn")
	local waiting = respawnAt ~= nil and spawnPart ~= nil and not zoneModel:FindFirstChild("Boss")

	local gui = self.RespawnLabels[zoneModel]
	if not waiting then
		if gui then
			gui.Enabled = false
		end
		return
	end

	if not gui or not gui.Parent then
		gui = makeBillboard("RespawnTimer", spawnPart, UDim2.fromScale(10, 3.5), respawnTimerHeight)
		makeText("TimeLeft", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		self.RespawnLabels[zoneModel] = gui
	end
	gui.Enabled = true
	gui.TimeLeft.Text = `{secondsLeft(respawnAt)}s`
end

function BossController:updateCountdowns()
	for egg, timer in self.Eggs do
		if not egg.Parent then
			self.Eggs[egg] = nil
			continue
		end
		timer.Text = `{secondsLeft(egg:GetAttribute("ExpiresAt") or 0)}s`
	end

	for _, zoneModel in self.Zones:GetChildren() do
		self:updateRespawn(zoneModel)
	end
end

-- LifeCycle
function BossController:KnitInit()
	self.BossService = knit.GetService("BossService")
	self.EffectController = knit.GetController("EffectController")
	self.BossAnimationController = knit.GetController("BossAnimationController")
end

function BossController:KnitStart()
	self.Zones = workspace:WaitForChild("Zones")
	self.BossService.DamageDealt:Connect(function(boss: Model, amount: number)
		if typeof(boss) == "Instance" and boss.Parent then
			self:showDamage(boss, amount)
		end
	end)

	for tag, setup in { Boss = self.setupBoss, BossEgg = self.setupEgg } do
		for _, instance in CollectionService:GetTagged(tag) do
			task.spawn(setup, self, instance)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			setup(self, instance)
		end)
	end

	self.BossBar = player:WaitForChild("PlayerGui"):WaitForChild("Hud"):WaitForChild("BossBar")
	RunService.RenderStepped:Connect(function(deltaTime: number)
		self:turnBosses(deltaTime)
		self:updateBossBar()
	end)

	task.spawn(function()
		while true do
			self:updateCountdowns()
			task.wait(0.2)
		end
	end)
end

return BossController
