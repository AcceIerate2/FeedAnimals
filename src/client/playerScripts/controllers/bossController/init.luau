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
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local bossEffectsConfig = require(ReplicatedStorage.src.GameConfiguration.General.bossEffectsConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)

-- Essentials
local player = Players.LocalPlayer
local robuxGlyph = utf8.char(0xE002)
local font = bossEffectsConfig.Font
local hitFlash = bossEffectsConfig.HitFlash
local hitReaction = bossEffectsConfig.HitReaction
local attackEffects = bossEffectsConfig.Attack
local sfx = SoundService:WaitForChild("src"):WaitForChild("Sfx")
local timerColor = bossEffectsConfig.EggTimerColor
local respawnTimerHeight = bossEffectsConfig.RespawnTimerHeight
local damageNumber = bossEffectsConfig.DamageNumber
local hitBurst = bossEffectsConfig.HitBurst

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

-- "45s", or "12:05" once it's a minute or more (the later zones' bosses take up to 45 minutes to come back).
local function timeText(seconds: number): string
	if seconds < 60 then
		return `{seconds}s`
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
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
	if hitFlash.FadeTime <= 0 then -- a blink: on, then straight off
		task.delay(hitFlash.HoldTime, function()
			highlight.FillTransparency = 1
			highlight.OutlineTransparency = 1
		end)
		return
	end
	TweenService:Create(
		highlight,
		TweenInfo.new(hitFlash.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, hitFlash.HoldTime),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
end

-- How many times bigger the hit burst is on this boss (it was made for smaller enemies).
local function effectScale(boxSize: Vector3): number
	local scale = bossEffectsConfig.Scale
	return math.clamp(boxSize.Y / scale.Reference, 1, scale.MaxScale)
end

-- Where along a ray (from origin, direction: a unit vector) it enters that box; nil if it misses.
local function enterBox(origin: Vector3, direction: Vector3, boxCFrame: CFrame, boxSize: Vector3): number?
	local from, along = boxCFrame:PointToObjectSpace(origin), boxCFrame:VectorToObjectSpace(direction)
	local enter, leave = -math.huge, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local start, step, half = (from :: any)[axis], (along :: any)[axis], (boxSize :: any)[axis] / 2
		if math.abs(step) < 1e-6 then
			if math.abs(start) > half then
				return nil
			end
		else
			local near, far = (-half - start) / step, (half - start) / step
			if near > far then
				near, far = far, near
			end
			enter, leave = math.max(enter, near), math.min(leave, far)
		end
	end
	return if enter <= leave and leave >= 0 then math.max(enter, 0) else nil
end

-- Where your hit landed: the spot on the boss's outside facing you, at about your height (kept on its body).
local function hitSpot(boss: Model, boxCFrame: CFrame, boxSize: Vector3): Vector3
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local center = boxCFrame.Position
	if not root then
		return center
	end
	local bottom, top = center.Y - boxSize.Y / 2, center.Y + boxSize.Y / 2
	local height = math.clamp(root.Position.Y + 0.5, bottom + boxSize.Y * 0.15, top - boxSize.Y * 0.15)
	local aim = Vector3.new(center.X, height, center.Z)
	local from = Vector3.new(root.Position.X, height, root.Position.Z)
	local toward = aim - from
	if toward.Magnitude < 0.05 then
		return aim
	end
	-- On its body itself: the first of its visible parts in the way (not an invisible hitbox around it).
	local visible = {}
	for _, part in boss:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(visible, part)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = visible
	local hit = workspace:Raycast(from, toward, params)
	if hit then
		return hit.Position
	end
	local distance = enterBox(from, toward.Unit, boxCFrame, boxSize)
	-- (a little short of the box's side, which sits out past the body itself)
	return if distance then from + toward.Unit * math.min(distance + boxSize.X * 0.1, toward.Magnitude) else aim
end

-- A BillboardGui's StudsOffsetWorldSpace turns with its adornee: this is the offset that puts it at that world spot.
local function offsetTo(adornee: BasePart, spot: Vector3): Vector3
	return adornee.CFrame:VectorToObjectSpace(spot - adornee.Position)
end

-- Your hit: an impact burst where it landed (from Kill To Save Brainrot) and the damage you dealt in the middle
-- of the boss, pulled out to its surface on the camera's side so the body doesn't hide it.
function BossController:showDamage(boss: Model, amount: number)
	local root = boss:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local boxCFrame, boxSize = boss:GetBoundingBox()

	-- The burst: grows quickly from small, fading out smoothly as it does (no sudden vanish).
	local burst = makeBillboard("HitBurst", root, UDim2.fromScale(0, 0), 0)
	burst.StudsOffsetWorldSpace = offsetTo(root, hitSpot(boss, boxCFrame, boxSize))
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency = 1
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(1, 1)
	picture.Rotation = math.random(0, 359) -- each one a little different
	picture.Image = hitBurst.Image
	picture.Parent = burst
	local size = hitBurst.Size * effectScale(boxSize)
	burst.Size = UDim2.fromScale(size * hitBurst.StartShare, size * hitBurst.StartShare)
	TweenService:Create(burst, TweenInfo.new(hitBurst.GrowTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(size, size),
	}):Play()
	TweenService:Create(picture, TweenInfo.new(hitBurst.FadeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
		ImageTransparency = 1,
	}):Play()
	task.delay(math.max(hitBurst.GrowTime, hitBurst.FadeTime), function()
		burst:Destroy()
	end)

	-- The number.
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
	local spot = center + outward
	local offset = offsetTo(root, spot)

	local gui = makeBillboard("DamageNumber", root, damageNumber.Size, 0)
	gui.StudsOffsetWorldSpace = offset
	local label = makeText("Amount", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	label.Text = `-{NumberShortner(math.floor(amount))}`
	label.TextColor3 = damageNumber.Color
	if damageNumber.Gradient then
		local gradient = Instance.new("UIGradient")
		gradient.Color = damageNumber.Gradient
		gradient.Rotation = 90
		gradient.Parent = label
	end
	-- Its outline scaled with the text.
	local outline = label.UIStroke
	outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	outline.Thickness = damageNumber.Outline

	-- Shows straight away, a little big, snapping down to its size (a punch: no overshoot, no grow-in).
	local numberSize = damageNumber.Size
	local pop = damageNumber.Pop or 1
	gui.Size = UDim2.new(numberSize.X.Scale * pop, numberSize.X.Offset * pop, numberSize.Y.Scale * pop, numberSize.Y.Offset * pop)
	TweenService:Create(gui, TweenInfo.new(damageNumber.PopTime or 0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = numberSize }):Play()

	-- Shoots up and stops dead, then holds.
	local life = damageNumber.Life
	TweenService:Create(gui, TweenInfo.new(damageNumber.RiseTime or life, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = offsetTo(root, spot + Vector3.new(0, damageNumber.Rise, 0)),
	}):Play()
	-- Solid for a while, then a quick fade.
	local hold = life * (damageNumber.HoldShare or 0)
	local fade = TweenInfo.new(life - hold, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, hold)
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
		Base = pivot.Position, -- where it stands; lunges and hit reactions go out from here and come back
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

	-- Its attack (from AttackAt, server time; BossAnimationController animates it) lunges it at you, as
	-- far as you are, with its swing sound just before the hit and the jolt on it.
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

-- The hit landed: if it got you (the server's AttackRange check), your screen jolts with the impact sound.
function BossController:stung(boss: Model, facing)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local range = boss:GetAttribute("AttackRange") or 0
	if not root or ((root.Position - facing.Base) * Vector3.new(1, 0, 1)).Magnitude > range then
		return
	end
	self.EffectController:PlayEffect("cameraShaker", { Shake = attackEffects.Shake })
	local impact = sfx
	for _, name in string.split(attackEffects.ImpactSound, "/") do
		impact = impact and impact:FindFirstChild(name)
	end
	if impact and impact:IsA("Sound") then
		local sound = impact:Clone()
		sound.Volume = attackEffects.ImpactVolume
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

-- Freezes its animation for a moment on impact.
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

-- How far it lunges: up to the player, less its reach (so 0 when they're on top of it).
function BossController:startLunge(facing, attackAt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local offset = (root.Position - facing.Base) * Vector3.new(1, 0, 1)
	if offset.Magnitude < 0.1 or offset.Magnitude > facing.Radius then
		return
	end
	local lunge = zonesConfig.Lunge
	-- Right up close it pounces on the spot (rearing and dipping), with no step.
	local distance = math.clamp(offset.Magnitude - lunge.Reach, 0, lunge.Max)
	facing.Lunge = { Start = attackAt, Direction = offset.Unit, Distance = distance }
end

-- The pounce right now, on the strike's timings (zonesConfig.BossMoves, the hit at HitAt): its offset from its
-- Base, and how far its front is lifted (degrees, + up). It rears back, drives in dipping its head on the hit,
-- holds a moment, then settles back onto its spot.
local function lungeOffset(lunge, time: number): (Vector3, number)
	local function smooth(a: number): number
		return a * a * (3 - 2 * a)
	end
	local function out(a: number): number
		return 1 - (1 - a) ^ 3
	end
	local settings = zonesConfig.Lunge
	local hitAt = zonesConfig.BossMoves.HitAt
	local rearEnd = hitAt * 0.7 -- reared back by here, then drives in until the hit
	local holdEnd = hitAt + 0.1
	local length = zonesConfig.BossMoves.AttackLength
	local distance = lunge.Distance
	local windUp = math.min(settings.WindUp, math.max(distance, 1) * 0.4)
	local amount, pitch
	if time < rearEnd then
		local a = out(time / rearEnd)
		amount, pitch = -windUp * a, settings.Rear * a
	elseif time < hitAt then
		local a = ((time - rearEnd) / (hitAt - rearEnd)) ^ 2 -- speeding up into the hit
		amount = -windUp + (distance + windUp) * a
		pitch = settings.Rear + (-settings.Dip - settings.Rear) * a
	elseif time < holdEnd then
		amount, pitch = distance, -settings.Dip
	elseif time < length then
		local a = smooth((time - holdEnd) / (length - holdEnd))
		amount, pitch = distance * (1 - a), -settings.Dip * (1 - a)
	else
		amount, pitch = 0, 0
	end
	return lunge.Direction * amount, pitch
end

-- Only on this client: each boss follows its walk around its zone (zonesConfig.RoamPosition, the same everywhere),
-- facing the way it walks; standing, it turns toward the local player while they're within its FaceRadius. The
-- server never turns it, so this doesn't fight it.
function BossController:turnBosses(deltaTime: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local maxStep = math.rad(zonesConfig.TurnSpeed) * deltaTime
	local serverNow = workspace:GetServerTimeNow()

	for boss, facing in self.Facing do
		if not boss.Parent then
			self.Facing[boss] = nil
			continue
		end

		-- Where it is on its walk (the same on every screen and the server); lunges and hit reactions go out from
		-- here.
		facing.Base = zonesConfig.RoamPosition(boss, serverNow) or facing.Base
		local heading = zonesConfig.RoamHeading(boss, serverNow)

		-- Walking: it faces the way it's going. Standing: it turns to you while you're within its FaceRadius.
		local look = facing.Rotation.LookVector * Vector3.new(1, 0, 1)
		local goal = heading or look.Unit
		if not heading and root then
			local offset = (root.Position - facing.Base) * Vector3.new(1, 0, 1)
			if offset.Magnitude > 0.1 and offset.Magnitude <= facing.Radius then
				goal = offset.Unit
			end
		end
		local angle = math.atan2(look:Cross(goal).Y, look:Dot(goal))
		local step = math.clamp(angle, -maxStep, maxStep)
		facing.Rotation = CFrame.Angles(0, step, 0) * facing.Rotation

		local position = facing.Base
		local pitch = 0
		local lunge = facing.Lunge
		if lunge then
			local time = serverNow - lunge.Start
			if time < zonesConfig.BossMoves.AttackLength then
				local offset
				offset, pitch = lungeOffset(lunge, math.max(time, 0))
				position += offset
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

		-- Every frame: the server moves it too (to where its walk is), and this keeps it smooth and facing the
		-- right way here.
		-- Pitched on its feet (its pivot), + lifting its front.
		boss:PivotTo(CFrame.new(position) * tilt * facing.Rotation * CFrame.Angles(math.rad(pitch), 0, 0))

		-- Its walk only while it's roaming somewhere (zonesConfig.Roam; kept on a moment after so it doesn't
		-- flicker); turning to face you and lunging play over its idle.
		local now = os.clock()
		if heading then
			facing.WalkUntil = now + bossEffectsConfig.Animation.WalkHold
		end
		-- Every frame (it only switches when it changes), so it's right even if its animations loaded after it
		-- started walking.
		local walking = now < (facing.WalkUntil or 0)
		self.BossAnimationController:SetMoving(
			boss,
			walking,
			zonesConfig.Roam.Speed
		)
	end
end

-- Hud.BossBar only shows a living boss while inside its zone.
function BossController:updateBossBar()
	local bossBar = self.BossBar
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local nearest, nearestDistance = nil, math.huge
	if root then
		for boss, facing in self.Facing do
			local zone = boss.Parent
			local ground = zone and zone:FindFirstChild("Ground")
			if not ground or not ground:IsA("BasePart") or (boss:GetAttribute("Health") or 0) <= 0 then
				continue
			end
			local offset = ground.CFrame:PointToObjectSpace(root.Position)
			if math.abs(offset.X) > ground.Size.X / 2 or math.abs(offset.Z) > ground.Size.Z / 2 then
				continue
			end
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
	nameLabel.RichText = true -- (its mutation's word in its colour)
	nameLabel.Text = animalsConfig.PaintMutation(egg:GetAttribute("EggName") or "Egg")
	-- Its weight, which it keeps when it's picked up.
	makeText("Weight", gui, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.2)).Text =
		animalsConfig.WeightText(
			(eggsConfig.Eggs[egg:GetAttribute("EggId") or ""] or { Animal = "" }).Animal,
			egg:GetAttribute("Weight") :: number?
		)
	local timer = makeText("TimeLeft", gui, UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25))
	timer.TextColor3 = timerColor
	self.Eggs[egg] = timer
end

-- The Skip button under a respawn countdown (zonesConfig.BossSkip): asks the server to note the zone, then prompts
-- that zone's price tier.
function BossController:skipRespawn(zoneName: string)
	local _, tier = zonesConfig.BossSkipFor(zoneName)
	if not tier then
		return
	end
	if tier.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Boss Skip {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.BossService:RequestSkip(zoneName):andThen(function(ok: boolean)
		if ok then
			self.MonetizationController:promptPurchase("Product", tier.ProductId, "BossSkip")
		end
	end)
end

-- Shown on a zone's BossSpawn once the dead boss has disappeared, until the next one spawns: the countdown, and
-- under it a Skip button (Robux) on zones that can be skipped. It lives in PlayerGui (aimed at the spawn) so the
-- button can be clicked.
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

	local _, tier = zonesConfig.BossSkipFor(zoneModel.Name)
	if not gui or not gui.Parent then
		local timerSize = bossEffectsConfig.RespawnTimerSize
		local skipHeight = if tier then zonesConfig.BossSkip.Height else 0
		local total = timerSize.Y + skipHeight
		gui = makeBillboard("RespawnTimer", spawnPart, UDim2.fromScale(timerSize.X, total), respawnTimerHeight)
		gui.ResetOnSpawn = false
		gui.Active = true -- (a BillboardGui ignores clicks without this: the Skip button)
		gui.Parent = player:WaitForChild("PlayerGui")
		makeText("TimeLeft", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, timerSize.Y / total))
		local template = player.PlayerGui:FindFirstChild("BossSkipTemplate")
		local skip = tier and template and template:FindFirstChild("Skip")
		if skip then
			skip = skip:Clone()
			-- Under the countdown, as wide as the template is against the countdown's width.
			skip.AnchorPoint = Vector2.new(0.5, 1)
			skip.Position = UDim2.fromScale(0.5, 1)
			skip.Size = UDim2.fromScale(
				template.Size.X.Scale / timerSize.X * 1.25,
				skipHeight / total * 0.9
			)
			-- Its rest size is this one, not the template's (the hover grows it from DefaultSize, which the copy
			-- brought along: it filled the whole billboard over the countdown).
			skip:SetAttribute("DefaultSize", nil)
			skip.Parent = gui
			-- Its Action (SkipBossRespawn) reads which zone from this; linked like every button (hover, press).
			skip:SetAttribute("Zone", zoneModel.Name)
			knit.GetController("ButtonsController"):Link(skip)
		end
		self.RespawnLabels[zoneModel] = gui
	end
	gui.Enabled = true
	gui.TimeLeft.Text = timeText(secondsLeft(respawnAt))
	local skip = gui:FindFirstChild("Skip")
	if skip and tier then
		skip.Label.Text = `Skip {robuxGlyph}{self.MonetizationController:PriceText("Product", tier.ProductId, tier.DisplayPrice)}`
	end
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
	self.MonetizationController = knit.GetController("MonetizationController")
	self.NotificationController = knit.GetController("NotificationController")
	self.EffectController = knit.GetController("EffectController")
	self.BossAnimationController = knit.GetController("BossAnimationController")
end

function BossController:KnitStart()
	self.Zones = workspace:WaitForChild("Zones")
	-- "King Bunny Respawned!" when someone skips a boss's respawn.
	self.BossService.Notify:Connect(function(data)
		if typeof(data) == "table" then
			self.NotificationController:Push(data)
		end
	end)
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
