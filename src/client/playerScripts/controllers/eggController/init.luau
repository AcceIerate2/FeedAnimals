-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local Spring = require(ReplicatedStorage.src.utility.Spring)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)
local mutationBadge = require(ReplicatedStorage.src.utility.mutationBadge)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local eggsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eggsConfig)
local eventsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.eventsConfig)
local animalAnimationsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalAnimationsConfig)
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)
local eggIcons = require(ReplicatedStorage.src.GameConfiguration.General.eggIconsConfig)

-- Essentials
local player = Players.LocalPlayer
local font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local readyColor = Color3.fromRGB(81, 255, 0)
local robuxGlyph = utf8.char(0xE002)

-- Helper Functions
local function secondsLeft(readyAt: number): number
	return math.max(math.ceil(readyAt - workspace:GetServerTimeNow()), 0)
end

-- 45s, 3m 05s, 1h 02m
local function formatTime(seconds: number): string
	if seconds >= 3600 then
		return string.format("%dh %02dm", seconds // 3600, seconds % 3600 // 60)
	elseif seconds >= 60 then
		return string.format("%dm %02ds", seconds // 60, seconds % 60)
	end
	return `{seconds}s`
end

local function makeText(name: string, parent: Instance, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Position = position
	label.Size = size
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Parent = label
	label.Parent = parent
	return label
end

-->
-- Eggs growing on plots: their name and time left over them, the shake when they hatch, the animal reveal,
-- and the Eggs side frame (each growing egg with its progress, Open once it's ready, and Grow All).
local EggController = knit.CreateController({
	Name = "EggController",
	WorldEggs = {}, -- [egg part]: its time left label
	Growing = {}, -- [egg part]: { Placed (its size), Bottom, Gui, NextStep } while it grows over its countdown
	Rows = {}, -- [uid]: its row in the Eggs frame
	SkipPrompts = {}, -- [your egg part]: its Skip prompt
	Auras = {}, -- [egg part]: { Name, Items } the aura it's wearing (setAura)
})

-- Public Methods
function EggController:Hatch(uid: string)
	self.EggService
		:Hatch(uid)
		:andThen(function(response)
			if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
				self.NotificationController:Push(response.NotificationData)
			end
		end)
		:catch(warn)
end

function EggController:GrowAll()
	if not self:anyGrowing() then
		self.NotificationController:Push(
			notificationConfig.Make(`No Eggs {notificationConfig.Highlight("Growing")}!`, "Decline")
		)
		return
	end
	if self:skipCredits("All") > 0 then
		self.EggService:UseGrowAllCredit():catch(warn) -- one they're owed: free
		return
	end
	local productId = eggsConfig.GrowAllProductId
	if not productId or productId == 0 then
		self.NotificationController:Push(
			notificationConfig.Make(`Grow All {notificationConfig.Highlight("Coming Soon")}!`, "Generic")
		)
		return
	end
	self.MonetizationController:promptPurchase("Product", productId, "EggSkip")
end

-- Skips one growing egg for Robux (eggsConfig.Skip, priced by its rarity): it finishes and hatches on the spot.
function EggController:SkipEgg(uid: string?)
	local placed = self.DataController:GetValue("PlacedEggs") or {}
	local data = uid and placed[uid]
	local skip = data and eggsConfig.SkipFor(data.Egg)
	if not skip then
		return
	end
	if secondsLeft(data.PlacedAt + eggsConfig.GrowTimeFor(data.Egg, data.Weight, player)) <= 0 then
		self:Hatch(uid) -- finished already: nothing to pay for
		return
	end
	-- Skipping hatches it, and a mystery egg can't hatch for them: don't take their Robux for it.
	if eggsConfig.Eggs[data.Egg].Mystery and player:GetAttribute("PaidRandomItemsRestricted") ~= false then
		self.NotificationController:Push(
			notificationConfig.Make(`Mystery Eggs {notificationConfig.Bad("Unavailable")}!`, "Decline")
		)
		return
	end
	if self:skipCredits(eggsConfig.SkipKey(data.Egg)) > 0 then
		self.EggService:UseSkipCredit(uid):catch(warn) -- one they're owed: free
		return
	end
	if skip.ProductId == 0 then
		self.NotificationController:Push(
			notificationConfig.Make(`Skip {notificationConfig.Highlight("Coming Soon")}!`, "Generic")
		)
		return
	end
	-- The server needs to know which egg before the purchase goes through.
	self.EggService:SetSkipTarget(uid):await()
	self.MonetizationController:promptPurchase("Product", skip.ProductId, "EggSkip")
end

-- Free Skips they're owed (key = a rarity, or "All" for Grow All).
function EggController:skipCredits(key: string): number
	return (self.DataController:GetValue("SkipCredits") or {})[key] or 0
end

function EggController:anyGrowing(): boolean
	for _, data in self.DataController:GetValue("PlacedEggs") or {} do
		if secondsLeft(data.PlacedAt + eggsConfig.GrowTimeFor(data.Egg, data.Weight, player)) > 0 then
			return true
		end
	end
	return false
end

-- "Skip ⏣19", or "Skip FREE" while they're owed one of that rarity.
function EggController:skipText(eggId: string): string?
	local skip = eggsConfig.SkipFor(eggId)
	if not skip then
		return nil
	end
	if self:skipCredits(eggsConfig.SkipKey(eggId)) > 0 then
		return "Skip FREE"
	end
	return `Skip {robuxGlyph}{self.MonetizationController:PriceText("Product", skip.ProductId, skip.DisplayPrice)}`
end

function EggController:growAllText(): string
	if self:skipCredits("All") > 0 then
		return "Grow All FREE"
	end
	return "Grow All" -- (no price on the button; the purchase prompt shows it)
end

-- Private Methods
function EggController:setupWorldEgg(egg: Instance)
	if not egg:IsA("BasePart") then
		return
	end
	-- Only the owner can hatch it (or skip it).
	if egg:GetAttribute("OwnerUserId") ~= player.UserId then
		for _, prompt in egg:GetDescendants() do
			if prompt:IsA("ProximityPrompt") then
				prompt:Destroy()
			end
		end
	else
		local skipPrompt = egg:FindFirstChild("SkipPrompt", true) :: ProximityPrompt?
		if skipPrompt then
			self.SkipPrompts[egg] = skipPrompt -- its text is kept right by updateWorldEggs
			skipPrompt.Triggered:Connect(function()
				self:SkipEgg(egg:GetAttribute("EggUid"))
			end)
		end
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "EggInfo"
	gui.Adornee = egg
	gui.Size = UDim2.fromScale(7, 4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, egg.Size.Y / 2 + 2.7, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Parent = egg
	local rarity = egg:GetAttribute("Rarity") or "Common"
	local rarityLabel = makeText("Rarity", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25))
	rarityLabel.Text = rarity
	rarityLabel.TextColor3 = rarityColors[rarity] or rarityColors.Common
	local nameLabel = makeText("EggName", gui, UDim2.fromScale(0, 0.25), UDim2.fromScale(1, 0.3))
	nameLabel.RichText = true -- (its mutation's word in its colour)
	-- An event that turns it (EventMutation) renames it too ("Toxic Parrot").
	local function showName()
		local eggData = eggsConfig.Eggs[egg:GetAttribute("EggId") or ""]
		local turned = egg:GetAttribute("EventMutation") :: string?
		local name = if turned and eggData and eggData.Animal
			then animalsConfig.DisplayName(eggData.Animal, turned)
			else tostring(egg:GetAttribute("EggName") or "Egg")
		nameLabel.Text = animalsConfig.PaintMutation(name)
	end
	showName()
	egg:GetAttributeChangedSignal("EventMutation"):Connect(showName)
	-- Its weight (rolled when it was dropped), which its animal will have too.
	makeText("Weight", gui, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.2)).Text =
		eggsConfig.WeightText(egg:GetAttribute("EggId") or "", egg:GetAttribute("Weight") :: number?)
	self.WorldEggs[egg] = makeText("TimeLeft", gui, UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25))
	-- The clock just left of the countdown (updateWorldEggs keeps it beside the text).
	local clock = Instance.new("ImageLabel")
	clock.Name = "Clock"
	clock.BackgroundTransparency = 1
	clock.Image = eggsConfig.TimerIcon
	clock.AnchorPoint = Vector2.new(1, 0)
	clock.Size = UDim2.fromScale(1, 0.25)
	clock.Position = UDim2.fromScale(0, 0.75)
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.Parent = clock
	clock.Parent = gui
	-- The server places it at its size; here it grows from that (eggsConfig.Grow), its bottom on the floor.
	self.Growing[egg] = {
		Placed = egg.Size,
		Bottom = egg.Position - Vector3.new(0, egg.Size.Y / 2, 0),
		Gui = gui,
		NextStep = 0,
	}
	self:growEgg(egg)

	-- Its label goes once it starts hatching.
	local function checkHatching()
		if egg:GetAttribute("Hatching") then
			gui.Enabled = false
			self:growEgg(egg) -- stops growing: it hatches from the size it got to
			self:hatch(egg)
		end
	end
	egg:GetAttributeChangedSignal("Hatching"):Connect(checkHatching)
	checkHatching()
end

-- The pop: the egg puffs up as it vanishes, and a few pieces of shell in its colour are knocked up and out
-- (they fall, then fade).
local function pop(egg: BasePart)
	local hatch = eggsConfig.Hatch
	local cFrame, size = egg.CFrame, egg.Size
	local function between(min: number, max: number): number
		return min + math.random() * (max - min)
	end

	for _ = 1, hatch.Pieces do
		local piece = Instance.new("Part")
		piece.Name = "EggPiece"
		piece.Size = size
			* Vector3.new(
				between(hatch.PieceSize.Min.X, hatch.PieceSize.Max.X),
				between(hatch.PieceSize.Min.Y, hatch.PieceSize.Max.Y),
				between(hatch.PieceSize.Min.Z, hatch.PieceSize.Max.Z)
			)
		piece.Color = egg.Color
		piece.Material = egg.Material
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CFrame = cFrame
			* CFrame.new(size * Vector3.new(between(-0.35, 0.35), between(-0.15, 0.35), between(-0.35, 0.35)))
			* CFrame.Angles(math.random() * math.pi * 2, math.random() * math.pi * 2, math.random() * math.pi * 2)
		local direction = Vector3.new(between(-1, 1), between(0.8, 1.4), between(-1, 1)).Unit
		piece.AssemblyLinearVelocity = direction * between(hatch.PieceSpeed.Min, hatch.PieceSpeed.Max)
		piece.AssemblyAngularVelocity = Vector3.new(between(-10, 10), between(-10, 10), between(-10, 10))
		piece.Parent = workspace
		TweenService:Create(
			piece,
			TweenInfo.new(
				hatch.PieceFadeTime,
				Enum.EasingStyle.Linear,
				Enum.EasingDirection.In,
				0,
				false,
				hatch.PieceLife - hatch.PieceFadeTime
			),
			{ Transparency = 1 }
		):Play()
		Debris:AddItem(piece, hatch.PieceLife)
	end

	-- It puffs up as it fades away (its drawn model follows its size and Fade, EggVisualController).
	local info = TweenInfo.new(hatch.PopTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(egg, info, { Size = size * hatch.PopScale }):Play()
	local fade = Instance.new("NumberValue")
	fade.Changed:Connect(function(value: number)
		egg:SetAttribute("Fade", value)
	end)
	TweenService:Create(fade, info, { Value = 1 }):Play()
	Debris:AddItem(fade, hatch.PopTime + 0.1)
end

-- Like ClimbForAnimals: Cracks shakes, each with the crack sound: a quick jiggle tipped one random way (side to
-- side or front and back) on its base, harder and with one more jiggle each time, the pauses between them getting
-- shorter. Then it pops and the animal comes out. The server removes the egg once it's done (HatchTime).
function EggController:hatch(egg: BasePart)
	local hatch = eggsConfig.Hatch
	local shake = hatch.Shake
	local sound = Instance.new("Sound")
	sound.SoundId = hatch.CrackSound
	sound.Volume = hatch.CrackVolume
	sound.Parent = egg

	task.spawn(function()
		local origin = egg.CFrame
		local base = CFrame.new(0, -egg.Size.Y / 2, 0) -- it tips on its bottom, not its middle
		for index = 1, hatch.Cracks do
			if not egg.Parent then
				return
			end
			local angle = math.rad(
				shake.Angle.Min + math.random() * (shake.Angle.Max - shake.Angle.Min) + (index - 1) * shake.Grow
			)
			angle *= if math.random() < 0.5 then -1 else 1
			local tilt = if math.random() < 0.5 then CFrame.Angles(0, 0, angle) else CFrame.Angles(angle, 0, 0)

			sound.PlaybackSpeed = 0.9 + math.random() * 0.2
			sound:Play()
			-- There and back, index times (it repeats one fewer, reversing each time).
			local jiggle = TweenService:Create(
				egg,
				TweenInfo.new(shake.JiggleTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, index - 1, true),
				{ CFrame = origin * base * tilt * base:Inverse() }
			)
			jiggle:Play()
			jiggle.Completed:Wait()
			egg.CFrame = origin
			task.wait(math.max(shake.Pause - index * shake.PauseShrink, 0))
		end

		if not egg.Parent then
			return
		end
		local position = egg.Position - Vector3.new(0, egg.Size.Y / 2, 0) -- its bottom, where the animal stands
		local eggId, ownerUserId = egg:GetAttribute("EggId"), egg:GetAttribute("OwnerUserId")
		local weight = egg:GetAttribute("Weight") :: number?
		-- A mystery egg's result, read now as the server takes the egg away once it's popped.
		local kind = eggId and eggsConfig.Eggs[eggId]
		local result, resultWeight = egg:GetAttribute("Result"), egg:GetAttribute("ResultWeight")
		pop(egg)
		task.wait(hatch.PopTime + hatch.RevealDelay)
		if kind and kind.Mystery then
			if typeof(result) ~= "string" then
				return
			end
			self.EggRollController:Play(kind.Mystery, result, position, Players:GetPlayerByUserId(ownerUserId or 0))
			eggId, weight = result, resultWeight
		elseif typeof(result) == "string" then
			eggId = result -- (what it hatched as: an egg an event turned Toxic shows its Toxic animal)
		end
		self:reveal(eggId, ownerUserId, position, weight)
	end)
end

-- The reveal's shine for this animal (eggsConfig.Reveal.Vfx): the template part sized to its box, every
-- particle's size and speed scaled to how big it is. nil if the template's missing.
function EggController:makeRevealShine(model: Model): BasePart?
	local settings = eggsConfig.Reveal.Vfx
	local vfx = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Vfx")
	local template = vfx and vfx:FindFirstChild(settings.Template)
	if not template or not template:IsA("BasePart") then
		warn(`[EggController] Missing ReplicatedStorage.Assets.Vfx.{settings.Template}`)
		return nil
	end
	local boxCFrame, boxSize = model:GetBoundingBox()
	local scale = math.max(boxSize.X, boxSize.Y, boxSize.Z) / settings.BaseSize
	local shine = template:Clone()
	local activeEmitters = {}
	shine.Size = boxSize * settings.Spread
	shine.CFrame = boxCFrame
	for _, emitter in shine:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			activeEmitters[emitter] = emitter.Enabled
			emitter.Enabled = false
			local points = {}
			for _, point in emitter.Size.Keypoints do
				table.insert(
					points,
					NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
				)
			end
			emitter.Size = NumberSequence.new(points)
			emitter.Speed = NumberRange.new(emitter.Speed.Min * scale, emitter.Speed.Max * scale)
			emitter.Acceleration *= scale
		end
	end
	shine.Parent = workspace
	for _, emitter in shine:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			local function startEmitter()
				if not shine.Parent or shine:GetAttribute("Stopping") then
					return
				end
				emitter.Enabled = activeEmitters[emitter]
				emitter:Emit(emitter:GetAttribute("EmitCount") or 0)
			end
			local delay = emitter:GetAttribute("EmitDelay") or 0
			if delay > 0 then
				task.delay(delay, startEmitter)
			else
				startEmitter()
			end
		end
	end
	-- The opening is still a single burst. Replenish its softer layers at the peak
	-- so the floating animal stays surrounded until the landing fade starts.
	task.delay(eggsConfig.Reveal.RiseTime, function()
		if not shine.Parent or shine:GetAttribute("Stopping") then
			return
		end
		for _, emitter in shine:GetDescendants() do
			if emitter:IsA("ParticleEmitter") then
				local rate = settings.SustainRates and settings.SustainRates[emitter.Name]
				if rate and rate > 0 then
					emitter.Rate = rate
					emitter.Enabled = true
				end
			end
		end
	end)
	return shine
end

-- The hatched animal rises out of where its egg was with its shine round it, big, playing its idle and facing
-- its owner; then it comes back down onto that spot, shrinking back to its plot size, just as AnimalService puts
-- the real one out on their plot there (then this one fades away). For show only, on everyone's screen.
-- weight: its egg's, so it's as big as it'll be on the plot.
function EggController:reveal(eggId: string?, ownerUserId: number?, from: Vector3, weight: number?)
	local reveal = eggsConfig.Reveal
	local egg = eggId and eggsConfig.Eggs[eggId]
	local template = egg and animalsConfig.Template(egg.Animal, egg.Mutation)
	local owner = Players:GetPlayerByUserId(ownerUserId or 0)
	if not template then
		return
	end

	local model = template:Clone()
	local normalScale = animalsConfig.PlotScale(egg.Animal, template, weight)
	model:ScaleTo(normalScale * reveal.Scale)
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			table.insert(parts, part)
		end
	end
	-- It starts standing where its egg stood (ground: the egg's bottom), then lifts just a little. lift: its
	-- pivot's height above its feet at the big size (less as it shrinks back).
	local ground = from
	model:PivotTo(CFrame.new())
	local boxCFrame, boxSize = model:GetBoundingBox()
	local lift = -(boxCFrame.Position.Y - boxSize.Y / 2)
	from = ground + Vector3.new(0, lift, 0)
	local top = from + Vector3.new(0, reveal.Rise, 0)
	local landed = ground + Vector3.new(0, lift / reveal.Scale, 0) -- standing on the floor at its plot size
	model:PivotTo(CFrame.new(from))
	model:SetAttribute("AnimalId", egg.Animal)
	model:AddTag(animalAnimationsConfig.Tag) -- plays its idle
	model.Parent = workspace
	local sound = Instance.new("Sound")
	sound.SoundId = reveal.Sound
	sound.Volume = reveal.SoundVolume
	sound.Parent = model.PrimaryPart
	sound:Play()

	-- The shine round it (light streaks, twinkles, orbs, a glow): ReplicatedStorage.Assets.Vfx[reveal.Vfx.Template],
	-- an invisible part kept on its middle at its size, its particles scaled to how big it is.
	local shine = self:makeRevealShine(model)

	local landStart = reveal.RiseTime + reveal.FloatTime
	local landEnd = landStart + reveal.LandTime
	local fadeTime = 0.25 -- only if the real one never shows up (their plot was full): it fades away instead
	local waitForReal = 1.5 -- seconds after landing it waits for the real one before fading
	local start = os.clock()
	local landFrom

	-- The real animal AnimalService puts out on their plot where it lands (same animal, on that spot). Kept hidden
	-- if it turns up before this one's landed; once it has, this one's swapped out for it in a single frame, so
	-- the animal that came out of the egg is the one that walks off.
	local real: Model? = nil
	local function setHidden(target: Model, hidden: boolean)
		for _, part in target:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	local function claim(instance: Instance)
		if real or not instance:IsA("Model") or instance:GetAttribute("AnimalId") ~= egg.Animal then
			return
		end
		local offset = (instance:GetPivot().Position - landed) * Vector3.new(1, 0, 1)
		if offset.Magnitude > 3 then
			return
		end
		real = instance
		if os.clock() - start < landEnd then
			setHidden(instance, true)
		end
	end
	local watch = CollectionService:GetInstanceAddedSignal("PlotAnimal"):Connect(claim)

	local connection
	local function finish()
		connection:Disconnect()
		watch:Disconnect()
		model:Destroy()
	end
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local character = owner and owner.Character
		local target = character and character:FindFirstChild("HumanoidRootPart")

		local position
		if t < reveal.RiseTime then
			local alpha = TweenService:GetValue(t / reveal.RiseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			position = from:Lerp(top, alpha)
		elseif t < landStart then
			position = top + Vector3.new(0, math.sin((t - reveal.RiseTime) * 4) * reveal.Bob, 0)
		else
			-- Down onto the plot where its egg was, shrinking back to its plot size, the shine dying away.
			if not landFrom and shine then
				shine:SetAttribute("Stopping", true)
				for _, emitter in shine:GetDescendants() do
					if emitter:IsA("ParticleEmitter") then
						emitter.Enabled = false
					end
				end
				Debris:AddItem(shine, reveal.LandTime + fadeTime + 2)
			end
			landFrom = landFrom or model:GetPivot().Position
			local alpha = math.clamp((t - landStart) / reveal.LandTime, 0, 1)
			local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			position = landFrom:Lerp(landed, eased)
			model:ScaleTo(normalScale * (reveal.Scale + (1 - reveal.Scale) * eased))
			if t >= landEnd and real then
				-- Landed and the real one's here: it takes over.
				if real.Parent then
					setHidden(real, false)
				end
				finish()
				return
			end
			if t > landEnd + waitForReal then
				local fade = math.clamp((t - landEnd - waitForReal) / fadeTime, 0, 1)
				for _, part in parts do
					part.LocalTransparencyModifier = fade
				end
			end
		end

		-- Always facing its owner (level, so it doesn't tip over).
		local look = if target then (target.Position - position) * Vector3.new(1, 0, 1) else Vector3.zero
		local facing = if look.Magnitude > 0.05 then CFrame.lookAt(position, position + look) else CFrame.new(position)
		model:PivotTo(facing)
		if shine and shine.Parent then
			shine.CFrame = model:GetBoundingBox()
		end

		if t >= landEnd + waitForReal + fadeTime then
			finish()
		end
	end)
end

-- Like ClimbForAnimals: every Grow.StepTime it springs a step bigger, toward Grow.Multiplier times the size it
-- was placed at by the end of its countdown (Grow All makes it ready, so it springs to full at once). Every
-- frame its bottom stays on the floor and its label stays over it. It stops when it starts hatching (it
-- hatches from however big it got).
function EggController:growEgg(egg: BasePart)
	local growing = self.Growing[egg]
	if not growing then
		return
	end
	if not egg.Parent or egg:GetAttribute("Hatching") then
		self.Growing[egg] = nil
		Spring.stop(egg)
		return
	end

	egg.Position = growing.Bottom + Vector3.new(0, egg.Size.Y / 2, 0)
	growing.Gui.StudsOffsetWorldSpace = Vector3.new(0, egg.Size.Y / 2 + 2.7, 0)
	local spot = egg:FindFirstChild("PromptSpot")
	if spot then
		spot.Position = eggsConfig.PromptOffset(egg.Size.Y) -- its Hatch prompt stays low as it grows
	end

	local grow = eggsConfig.Grow
	local now = os.clock()
	if now < growing.NextStep then
		return
	end
	growing.NextStep = now + grow.StepTime
	local weight = egg:GetAttribute("Weight") :: number?
	-- Grown at its owner's speed (their x2 Growth pass).
	local owner = Players:GetPlayerByUserId(egg:GetAttribute("OwnerUserId") or 0)
	local growTime = eggsConfig.GrowTimeFor(egg:GetAttribute("EggId") :: string? or "", weight, owner)
	local left = (egg:GetAttribute("ReadyAt") or 0) - workspace:GetServerTimeNow()
	local progress = if growTime > 0 then math.clamp(1 - left / growTime, 0, 1) else 1
	Spring.target(egg, grow.Damping, grow.Frequency, {
		Size = growing.Placed * (1 + progress * (grow.Multiplier - 1)),
	})
end

-- An aura on an egg (ReplicatedStorage.Assets.Events.Auras[name]: its effects go into the egg, sized to it), or none.
-- The old one's effects stop and fade on their own.
function EggController:setAura(egg: BasePart, name: string?)
	local current = self.Auras[egg]
	if (current and current.Name) == name then
		return
	end
	if current then
		local longest = 0
		for _, item in current.Items do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false
				longest = math.max(longest, item.Lifetime.Max)
			elseif item:IsA("Beam") then
				item.Enabled = false
			end
		end
		task.delay(longest, function()
			for _, item in current.Items do
				item:Destroy()
			end
		end)
		self.Auras[egg] = nil
	end
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Events"):FindFirstChild("Auras")
	local template = name and folder and folder:FindFirstChild(name)
	if not template or not template:IsA("BasePart") then
		return
	end
	-- Made round a 2-stud torso: scaled to the egg.
	local scale = egg.Size.Y / template.Size.Y
	local copy = template:Clone()
	local items = {}
	for _, item in copy:GetChildren() do
		if item:IsA("ParticleEmitter") then
			local points = {}
			for _, point in item.Size.Keypoints do
				table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale))
			end
			item.Size = NumberSequence.new(points)
		elseif item:IsA("Attachment") then
			item.Position *= scale
		end
		item.Parent = egg -- (beams keep their attachments: they move over together)
		table.insert(items, item)
	end
	copy:Destroy()
	self.Auras[egg] = { Name = name, Items = items }
end

-- An event turned that egg as it was placed (EggService.EggTurned): a burst of its aura's effects (eventsConfig
-- TurnBurst) and a whoosh; then it wears the aura (updateWorldEggs).
function EggController:turnBurst(egg: BasePart?, mutation: string)
	if not egg then
		return -- (not streamed in for this player: they'll see its aura when it is)
	end
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Events"):FindFirstChild("Auras")
	local name = eventsConfig.MutationAuras[mutation]
	local template = name and folder and folder:FindFirstChild(name)
	if not template or not template:IsA("BasePart") or not egg.Parent then
		return
	end
	local burst = eventsConfig.TurnBurst
	local scale = egg.Size.Y / template.Size.Y * burst.Size
	local holder = Instance.new("Attachment")
	holder.Name = "TurnBurst"
	holder.Parent = egg
	local longest = 0
	for _, item in template:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			local copy = item:Clone()
			local points = {}
			for _, point in copy.Size.Keypoints do
				table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale))
			end
			copy.Size = NumberSequence.new(points)
			copy.Enabled = false
			copy.Parent = holder
			copy:Emit(burst.Count)
			longest = math.max(longest, copy.Lifetime.Max)
		end
	end
	Debris:AddItem(holder, longest)
	local sound = SoundService.src.Sfx
	for _, part in string.split(burst.Sound, "/") do
		sound = sound and sound:FindFirstChild(part)
	end
	if sound and sound:IsA("Sound") then
		local copy = sound:Clone()
		copy.Parent = egg
		copy:Play()
		Debris:AddItem(copy, 5)
	end
end

function EggController:updateWorldEggs()
	for egg, prompt in self.SkipPrompts do
		if not egg.Parent then
			self.SkipPrompts[egg] = nil
		else
			local left = secondsLeft(egg:GetAttribute("ReadyAt") or 0)
			-- The button itself shows the countdown it skips: "Skip 4:59 · R$19".
			local skipText = self:skipText(egg:GetAttribute("EggId") or "") or "Skip"
			prompt.ActionText = if left > 0 and not egg:GetAttribute("Hatching")
				then (string.gsub(skipText, "^Skip", `Skip {formatTime(left)} ·`, 1))
				else skipText
			prompt.ObjectText = if egg:GetAttribute("Hatching") then "Hatching!"
				elseif left > 0 then `Hatches in {formatTime(left)}` else "Ready!"
		end
	end
	for egg, label in self.WorldEggs do
		if not egg.Parent then
			self.WorldEggs[egg] = nil
			self.Auras[egg] = nil
			continue
		end
		local left = secondsLeft(egg:GetAttribute("ReadyAt") or 0)
		-- Its aura: the mutation an event turned it into (kept till it hatches), else the event's while it's growing.
		local turned = egg:GetAttribute("EventMutation")
		local aura = if egg:GetAttribute("Hatching") then nil
			elseif turned and eventsConfig.MutationAuras[turned] then eventsConfig.MutationAuras[turned]
			elseif left > 0 then self.EventController:EggAura()
			else nil
		self:setAura(egg, aura)
		-- While an EggGrowth event is on it grows faster: "6m 45s (x2)" (eventsConfig.GrowthTag).
		local tag = if left > 0 and self.EventController:BoostActive("EggGrowth")
			then ` <font color="{eventsConfig.GrowthTag.Color}">{eventsConfig.GrowthTag.Text}</font>`
			else ""
		label.RichText = true
		label.Text = if egg:GetAttribute("Hatching") then "Hatching!" elseif left > 0 then formatTime(left) .. tag else "Ready!"
		label.TextColor3 = if left > 0 then Color3.new(1, 1, 1) else readyColor
		local clock = label.Parent and label.Parent:FindFirstChild("Clock")
		if clock then
			-- The clock and the time centred together: the text moves right by half the clock (and its gap).
			local shown = left > 0 and not egg:GetAttribute("Hatching")
			clock.Visible = shown
			local gap = clock.AbsoluteSize.X * 0.15
			local shift = if shown then (clock.AbsoluteSize.X + gap) / 2 else 0
			label.Position = UDim2.new(0, shift, 0.75, 0)
			clock.Position = UDim2.new(0.5, shift - label.TextBounds.X / 2 - gap, 0.75, 0)
		end
	end
end

-- "Hatched Rare Bear!" in its rarity colour.
function EggController:revealAnimal(eggId: string)
	local egg = eggsConfig.Eggs[eggId]
	if not egg then
		return
	end
	self.NotificationController:Push(
		notificationConfig.Make(`Hatched {notificationConfig.Rarity(`{egg.Rarity} {animalsConfig.PaintMutation(egg.Name)}`, egg.Rarity)}!`, "Accept")
	)
end

-- Eggs frame ---------------------------------------------------------------------------------------------

-- The frame's sample rows become the two templates: Egg1 (ready, with Open) and Egg2 (growing, with a bar).
function EggController:setupFrame()
	local frame = player:WaitForChild("PlayerGui"):WaitForChild("SideFrames"):WaitForChild("Eggs")
	local list = frame:WaitForChild("List")
	self.Frame = frame
	self.List = list
	self.ReadyTemplate = list:WaitForChild("Egg1"):Clone()
	self.GrowingTemplate = list:WaitForChild("Egg2"):Clone()
	for _, sample in list:GetChildren() do
		if sample:IsA("GuiObject") and sample.Name:match("^Egg%d") then
			sample:Destroy()
		end
	end

	local growAll = frame.Header.GrowAll
	growAll:SetAttribute("Type", "Action")
	growAll:SetAttribute("Action", "GrowAllEggs")
	growAll:AddTag("GuiButton")
end

-- Its egg model (eggsConfig.Template), front on to the camera.
-- Its card's icon (eggIconsConfig, by its animal) with its mutation's badge in the corner (mutationBadge).
function EggController:makePreview(row: Frame, eggId: string)
	local egg = eggsConfig.Eggs[eggId]
	if not egg then
		return
	end
	row.Icon.Image = eggIcons[eggsConfig.LooksLike(eggId)] or ""
	mutationBadge.Set(row.Icon, egg.Mutation)
end

function EggController:makeRow(uid: string, data, ready: boolean): Frame
	local row = (if ready then self.ReadyTemplate else self.GrowingTemplate):Clone()
	row.Name = uid
	row:SetAttribute("Ready", ready)
	row.Burst.Visible = ready
	-- Ready: Open. Growing: Skip (for Robux, by rarity).
	local button = if ready then row:FindFirstChild("Open") else row:FindFirstChild("Skip")
	if ready then
		row.Burst:AddTag("SpinningRays")
	end
	if button then
		button:SetAttribute("Type", "Action")
		button:SetAttribute("Action", if ready then "OpenEgg" else "SkipEgg")
		button:SetAttribute("EggUid", uid)
		button:AddTag("GuiButton")
	end
	self:makePreview(row, data.Egg)
	row.Parent = self.List
	if button then
		self.ButtonsController:Link(button)
	end
	return row
end

-- Rebuilt when the placed eggs change; a row swaps to the ready style when its egg finishes growing.
function EggController:refreshFrame()
	local placed = self.DataController:GetValue("PlacedEggs") or {}
	local now = workspace:GetServerTimeNow()

	for uid, row in self.Rows do
		local data = placed[uid]
		local ready = data and now >= data.PlacedAt + eggsConfig.GrowTimeFor(data.Egg, data.Weight, player)
		if not data or row:GetAttribute("Ready") ~= ready then
			for _, name in { "Open", "Skip" } do
				local button = row:FindFirstChild(name)
				if button then
					self.ButtonsController:Destroy(button)
				end
			end
			row:Destroy()
			self.Rows[uid] = nil
		end
	end

	local order = {}
	local count = 0
	for uid, data in placed do
		local egg = eggsConfig.Eggs[data.Egg]
		if not egg then
			continue
		end
		count += 1
		local growTime = eggsConfig.GrowTimeFor(data.Egg, data.Weight, player) -- bigger eggs take longer
		local readyAt = data.PlacedAt + growTime
		table.insert(order, { Uid = uid, ReadyAt = readyAt })
		local row = self.Rows[uid]
		if not row then
			row = self:makeRow(uid, data, now >= readyAt)
			self.Rows[uid] = row
		end
		if not row:GetAttribute("Ready") then
			local grown = math.clamp(1 - (readyAt - now) / growTime, 0, 1)
			row.GrowthProgress.Fill.Size = UDim2.fromScale(grown, 1)
			row.GrowthProgress.TimeRemaining.Text = formatTime(secondsLeft(readyAt))
			local skipButton = row:FindFirstChild("Skip")
			if skipButton then
				skipButton.Label.Text = self:skipText(data.Egg) or "Skip"
			end
		end
	end

	-- Ready first, then soonest to finish.
	table.sort(order, function(a, b)
		return a.ReadyAt < b.ReadyAt
	end)
	for index, entry in order do
		self.Rows[entry.Uid].LayoutOrder = index
	end
	local max = eggsConfig.MaxPlacedFor(player)
	self.Frame.Header.Title.Text = if max == math.huge then `Growing Eggs ({count})` else `Growing Eggs ({count}/{max})`
	self.Frame.Header.GrowAll.Label.Text = self:growAllText()
end

-- LifeCycle
function EggController:KnitInit()
	self.EggService = knit.GetService("EggService")
	self.EventController = knit.GetController("EventController")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.EggRollController = knit.GetController("EggRollController")
end

function EggController:KnitStart()
	for _, egg in CollectionService:GetTagged("PlacedEgg") do
		task.spawn(self.setupWorldEgg, self, egg)
	end
	CollectionService:GetInstanceAddedSignal("PlacedEgg"):Connect(function(egg)
		self:setupWorldEgg(egg)
	end)
	self.EggService.Notify:Connect(function(notificationData)
		self.NotificationController:Push(notificationData)
	end)
	self.EggService.EggTurned:Connect(function(egg: BasePart, mutation: string)
		self:turnBurst(egg, mutation)
	end)
	self.EggService.Hatched:Connect(function(eggId: string)
		self:revealAnimal(eggId)
	end)
	-- Growing eggs grow smoothly, every frame.
	RunService.Heartbeat:Connect(function()
		for egg in self.Growing do
			self:growEgg(egg)
		end
	end)

	task.spawn(function()
		player:WaitForChild("ClientReady")
		self:setupFrame()
		self.ButtonsController:Link(self.Frame.Header.GrowAll)
		self.DataController:GetValueChangedSignal("PlacedEggs"):Connect(function()
			self:refreshFrame()
		end)
		while true do
			self:refreshFrame()
			self:updateWorldEggs()
			task.wait(0.25)
		end
	end)
end

return EggController
