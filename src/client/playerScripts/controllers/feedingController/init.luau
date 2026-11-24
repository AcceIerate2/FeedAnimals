-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)
local Satchel = require(ReplicatedStorage.src.Packages.satchel)

-- Utility
local soundHandler = require(ReplicatedStorage.src.utility.soundHandler)

-- Config
local feedingConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.feedingConfig)

-- Essentials
local hand = feedingConfig.Hand
local random = Random.new()
local GRAVITY = Vector3.new(0, -workspace.Gravity * 0.6, 0)

-- Helper Functions
-- A copy of the apple (Assets.FeedingApple) at scale, welded into hand (a character's RightHand / Right Arm): its
-- pivot goes at the bottom of the hand, where the palm is.
local function holdFruit(handPart: BasePart, scale: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild(hand.Model)
	if not template or not template:IsA("Model") then
		return nil
	end
	local fruit = template:Clone()
	if scale ~= 1 then
		fruit:ScaleTo(scale)
	end
	fruit:PivotTo(handPart.CFrame * CFrame.new(0, -handPart.Size.Y / 2, 0))
	for _, part in fruit:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handPart
			weld.Part1 = part
			weld.Parent = part
		end
	end
	fruit.Parent = handPart
	return fruit
end

-- A joint the pose can drive: classic Motor6Ds and the newer AnimationConstraints both take a Transform.
local function jointOf(character: Model, partName: string, jointName: string): Instance?
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

-- The arm's pose phase (0-1) of the way through the loop: hand.Poses, eased between.
local function armAt(phase: number): (number, number, number)
	local poses = hand.Poses
	for i = 1, #poses - 1 do
		local from, to = poses[i], poses[i + 1]
		if phase <= to.At then
			local u = if to.At > from.At then (phase - from.At) / (to.At - from.At) else 1
			u = u * u * (3 - 2 * u)
			return from.Shoulder + (to.Shoulder - from.Shoulder) * u,
				from.Elbow + (to.Elbow - from.Elbow) * u,
				from.Wrist + (to.Wrist - from.Wrist) * u
		end
	end
	local last = poses[#poses]
	return last.Shoulder, last.Elbow, last.Wrist
end

-->
-- While someone feeds an animal (their FeedingUid attribute, FeedingService), on every screen, their right hand
-- loops (feedingConfig.Hand): into their pocket, out with an apple, held out to the animal, which eats it in a
-- couple of bites (it shrinks, crumbs fly), and back for another. The pose goes on top of their own animations
-- each frame (the joints' Transform, after the Animator, like CharacterMovesController).
local FeedingController = knit.CreateController({
	Name = "FeedingController",
	Feeders = {}, -- [player]: { Character, Hand, Fruit, Started, Loop (which apple it's on), Done (events this loop) }
	Crumbs = {}, -- { Part, Velocity, Spin, Born }
})

-- Private Methods
function FeedingController:start(feeder: Player)
	local character = feeder.Character
	local handPart = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not handPart then
		return
	end
	self.Feeders[feeder] = {
		Character = character,
		Hand = handPart,
		Started = os.clock(),
		Loop = -1,
		Done = {},
	}
end

function FeedingController:dropFruit(feeding)
	if feeding.Fruit then
		feeding.Fruit:Destroy()
		feeding.Fruit = nil
	end
end

function FeedingController:stop(feeder: Player)
	local feeding = self.Feeders[feeder]
	if feeding then
		self.Feeders[feeder] = nil
		self:dropFruit(feeding)
	end
end

-- What happens with the apple at this point in the loop: it comes out of their pocket at GrabAt, and each of
-- BitesAt takes a bite (the last one finishes it).
function FeedingController:fruitAt(feeding, phase: number)
	local done = feeding.Done
	if not done.Grab and phase >= hand.GrabAt then
		done.Grab = true
		self:dropFruit(feeding)
		feeding.Fruit = holdFruit(feeding.Hand, 1)
	end
	local bites = #hand.BitesAt
	for i, at in hand.BitesAt do
		if not done[i] and phase >= at then
			done[i] = true
			self:bite(feeding, i, bites)
		end
	end
end

function FeedingController:bite(feeding, number: number, bites: number)
	local fruit = feeding.Fruit
	if not fruit or not fruit.Parent then
		return
	end
	self:crumbs(fruit:GetBoundingBox().Position)
	if hand.Sound then
		local sound = SoundService.src.Sfx.General:FindFirstChild(hand.Sound)
		if sound then
			soundHandler:play(sound, { Parent = feeding.Hand, PlayOver = true })
		end
	end
	self:dropFruit(feeding)
	if number < bites then
		-- Rebuilt smaller (so its welds stay right).
		local share = number / math.max(bites - 1, 1)
		feeding.Fruit = holdFruit(feeding.Hand, 1 - (1 - hand.MinFruitScale) * share)
	end
end

function FeedingController:crumbs(at: Vector3)
	for _ = 1, hand.Crumbs do
		local crumb = Instance.new("Part")
		crumb.Name = "FeedingCrumb"
		crumb.Anchored = true
		crumb.CanCollide, crumb.CanQuery, crumb.CanTouch = false, false, false
		crumb.CastShadow = false
		crumb.Material = Enum.Material.SmoothPlastic
		crumb.Size = Vector3.one * hand.CrumbSize * random:NextNumber(0.6, 1.3)
		crumb.Color = hand.CrumbColors[random:NextInteger(1, #hand.CrumbColors)]
		crumb.CFrame = CFrame.new(at) * CFrame.Angles(random:NextNumber(0, 6.3), random:NextNumber(0, 6.3), 0)
		crumb.Parent = workspace
		local out = random:NextUnitVector() * Vector3.new(1, 0, 1)
		table.insert(self.Crumbs, {
			Part = crumb,
			Velocity = out * random:NextNumber(0.3, 1) * hand.CrumbSpeed + Vector3.new(0, random:NextNumber(2, 5), 0),
			Spin = CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(-0.3, 0.3), 0),
			Born = os.clock(),
		})
	end
end

-- Flies, falls and fades.
function FeedingController:moveCrumbs(now: number, deltaTime: number)
	for i = #self.Crumbs, 1, -1 do
		local crumb = self.Crumbs[i]
		local age = (now - crumb.Born) / hand.CrumbLife
		if age >= 1 then
			crumb.Part:Destroy()
			table.remove(self.Crumbs, i)
		else
			crumb.Velocity += GRAVITY * deltaTime
			crumb.Part.CFrame = (crumb.Part.CFrame + crumb.Velocity * deltaTime) * crumb.Spin
			crumb.Part.Transparency = math.max(age * 2 - 1, 0)
		end
	end
end

-- Their arm where it is in the loop (eased in over BlendTime when they start), and the apple with it.
function FeedingController:pose(feeding, now: number)
	local elapsed = now - feeding.Started
	local loop = math.floor(elapsed / hand.Cycle)
	local phase = (elapsed / hand.Cycle) % 1
	if loop ~= feeding.Loop then
		feeding.Loop = loop
		feeding.Done = {}
		self:dropFruit(feeding)
	end
	self:fruitAt(feeding, phase)

	local character = feeding.Character
	local weight = math.clamp(elapsed / hand.BlendTime, 0, 1)
	weight = weight * weight * (3 - 2 * weight)
	local shoulderDeg, elbowDeg, wristDeg = armAt(phase)
	local shoulderAngle, elbowAngle, wristAngle = math.rad(shoulderDeg), math.rad(elbowDeg), math.rad(wristDeg)

	local shoulder = jointOf(character, "RightUpperArm", "RightShoulder")
	if shoulder then
		shoulder.Transform = shoulder.Transform:Lerp(CFrame.Angles(shoulderAngle, 0, 0), weight)
		local elbow = jointOf(character, "RightLowerArm", "RightElbow")
		if elbow then
			elbow.Transform = elbow.Transform:Lerp(CFrame.Angles(elbowAngle, 0, 0), weight)
		end
		local wrist = jointOf(character, "RightHand", "RightWrist")
		if wrist then
			wrist.Transform = wrist.Transform:Lerp(CFrame.Angles(wristAngle, 0, 0), weight)
		end
		return
	end
	-- R6: one stiff arm from a joint in the Torso turned on its side, so it lifts forward round its Z.
	local r6 = jointOf(character, "Torso", "Right Shoulder")
	if r6 then
		r6.Transform = r6.Transform:Lerp(CFrame.Angles(0, 0, shoulderAngle + elbowAngle / 2), weight)
	end
end

function FeedingController:update(deltaTime: number)
	local now = os.clock()
	for _, feeder in Players:GetPlayers() do
		local feeding = self.Feeders[feeder]
		local wants = feeder:GetAttribute("FeedingUid") ~= nil and feeder.Character ~= nil
		if feeding and (not wants or feeding.Character ~= feeder.Character) then
			self:stop(feeder)
			feeding = nil
		end
		if wants and not feeding then
			self:start(feeder)
			feeding = self.Feeders[feeder]
		end
		if feeding then
			-- One character going wrong mustn't stop the others.
			local ok, err = pcall(self.pose, self, feeding, now)
			if not ok and not self.Warned then
				self.Warned = true
				warn(`[FeedingController] {feeder.Name}: {err}`)
			end
		end
	end
	for feeder in self.Feeders do
		if feeder.Parent ~= Players then
			self:stop(feeder)
		end
	end
	self:moveCrumbs(now, deltaTime)
end

-- LifeCycle
-- While feeding, keep tools put away but leave the hotbar visible.
function FeedingController:watchOwnFeeding()
	local player = Players.LocalPlayer
	local locked = false
	local watchedCharacter
	local toolWatch
	local function refresh()
		local feeding = player:GetAttribute("FeedingUid") ~= nil
		local character = player.Character
		if feeding == locked and character == watchedCharacter then
			return
		end
		if feeding and not locked then
			knit.GetController("InventoryController"):CancelDrag()
			if Satchel:IsOpened() then
				Satchel.OpenClose()
			end
		end
		locked = feeding
		watchedCharacter = character
		if toolWatch then
			toolWatch:Disconnect()
			toolWatch = nil
		end
		if feeding and character then
			local function unequip()
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if locked and player.Character == character and humanoid then
					humanoid:UnequipTools()
				end
			end
			unequip()
			-- Anything equipped meanwhile (a key, a controller button) goes straight back.
			toolWatch = character.ChildAdded:Connect(function(child)
				if child:IsA("Tool") or child:IsA("Humanoid") then
					task.defer(unequip)
				end
			end)
		end
	end
	player:GetAttributeChangedSignal("FeedingUid"):Connect(refresh)
	player.CharacterAdded:Connect(refresh)
	refresh()
end

function FeedingController:KnitStart()
	if feedingConfig.LockTools then
		self:watchOwnFeeding()
	end
	-- After the characters' own animations, before physics, so the pose is on top of them this frame.
	RunService.PreSimulation:Connect(function(deltaTime: number)
		self:update(deltaTime)
	end)
end

return FeedingController
