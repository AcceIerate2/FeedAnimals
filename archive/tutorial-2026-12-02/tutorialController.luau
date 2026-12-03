-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local BeamHandler = require(ReplicatedStorage.src.utility.BeamHandler)
local PlotArea = require(ReplicatedStorage.src.utility.plotArea)

-- Config
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local gamepadConfig = require(ReplicatedStorage.src.GameConfiguration.General.gamepadConfig)

-- Essentials
local player = Players.LocalPlayer
local random = Random.new()
local freeColor = Color3.fromRGB(89, 255, 31)

-- Helper Functions
-- SoundService.src.Sfx/<path> ("UI/Typewriter").
local function sfx(path: string?): Sound?
	local node = SoundService:FindFirstChild("src") and SoundService.src:FindFirstChild("Sfx")
	for _, name in string.split(path or "", "/") do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Sound") then node else nil
end

local function playSound(path: string?, volume: number?, pitch: number?)
	local template = sfx(path)
	if not template then
		return
	end
	local sound = template:Clone()
	if volume then
		sound.Volume = volume
	end
	sound.PlaybackSpeed = pitch or sound.PlaybackSpeed
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

-- Whether a gui object is actually on screen: it and everything it's in visible, in an enabled ScreenGui.
local function isShown(object: GuiObject): boolean
	local node: Instance? = object
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: LayerCollector).Enabled
end

-- The first BasePart of a model or part.
local function partOf(instance: Instance?): BasePart?
	if not instance then
		return nil
	end
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Model") and instance.PrimaryPart then
		return instance.PrimaryPart
	end
	return instance:FindFirstChildWhichIsA("BasePart", true)
end

-->
-- The new-player tutorial on screen (tutorialConfig; TutorialService keeps their step): one label at the top
-- (StarterGui.Tutorial.Text) types out what to do next, a trail leads them to it with an arrow bobbing over it, and
-- inside an open panel the button to press is lit up (UIHighlighterController).
local TutorialController = knit.CreateController({
	Name = "TutorialController",
	Config = tutorialConfig,
	StepIndex = nil :: number?,
	Token = 0, -- bumped whenever the label is taken over, so an older typing stops
	Phase = nil :: string?, -- "Typing" while the objective types out, then "Objective"
	BeamTarget = nil :: BasePart?,
	Highlighting = false,
	Stopping = false, -- showing a step's StopWatering (still sat at their tree)
	Waiting = false, -- on a WaitForCash step they can't afford yet
	NotificationsY = nil :: number?, -- where it's moved notifications down to, while it has
})

-- Public Methods
function TutorialController:Skip()
	self.TutorialService:Skip()
	self:clear()
end

-- Whether this ("Stat:Damage") is free on their step and not taken yet: the Upgrade panel's button says FREE.
function TutorialController:IsFree(what: string): boolean
	local step = self:step()
	return step ~= nil and step.Free == what and not self:freeTaken(step)
end

-- Private Methods
function TutorialController:step()
	if self.DataController:GetValue("TutorialDone") ~= false then
		return nil
	end
	return self.StepIndex and self.Config.Steps[self.StepIndex]
end

-- After the tutorial (tutorialConfig.WeaponGuide): the weapon to point them at, as a step (Beam, Highlight, Weapon),
-- or nil when there's none. It's the strongest cash weapon they can afford, and only if it hits harder than every
-- weapon they already own (Robux ones included), so it never points back at a weaker one they skipped.
function TutorialController:weaponGuide()
	local guide = self.Config.WeaponGuide
	if not guide or not guide.Enabled or self.DataController:GetValue("TutorialDone") ~= true then
		return nil
	end
	local cash = self.DataController:GetValue("Cash")
	cash = if typeof(cash) == "number" then cash else 0
	local owned = self.DataController:GetValue("OwnedWeapons")
	owned = if typeof(owned) == "table" then owned else {}
	local strongestOwned = 0
	for _, weapon in weaponsConfig.Weapons do
		if owned[weapon.Id] and typeof(weapon.Damage) == "number" then
			strongestOwned = math.max(strongestOwned, weapon.Damage)
		end
	end
	local best
	for _, weapon in weaponsConfig.Weapons do
		local price, damage = weapon.Price, weapon.Damage
		if
			not weapon.Exclusive
			and typeof(price) == "number"
			and price > 0
			and price <= cash
			and not owned[weapon.Id]
			and typeof(damage) == "number"
			and damage > strongestOwned
		then
			if not best or damage > best.Damage then
				best = weapon
			end
		end
	end
	if not best then
		return nil
	end
	return { Beam = guide.Beam, Highlight = guide.Highlight, Weapon = best.Id }
end

-- Types a line into the label letter by letter (a blip every few letters, a beat after punctuation). Yields until
-- it's typed; returns false if something else took the label over meanwhile.
function TutorialController:typeLine(line: string, token: number): boolean
	local typewriter = self.Config.Typewriter
	self.Text.Text = line
	self.Text.MaxVisibleGraphemes = 0
	self.Text.Visible = true
	local plain = self.Text.ContentText
	local count = utf8.len(plain) or #plain
	for index = 1, count do
		if token ~= self.Token then
			return false
		end
		self.Text.MaxVisibleGraphemes = index
		local char = string.sub(plain, utf8.offset(plain, index) or index, (utf8.offset(plain, index + 1) or (index + 1)) - 1)
		if index % typewriter.BlipEvery == 0 and char ~= " " then
			local blip = typewriter.Blip
			playSound(blip.Sound, blip.Volume, random:NextNumber(blip.PitchMin, blip.PitchMax))
		end
		local pause = 1 / typewriter.CharsPerSecond
		if char == "." or char == "!" or char == "?" or char == "," then
			pause += typewriter.PunctuationPause
		end
		task.wait(pause)
	end
	self.Text.MaxVisibleGraphemes = -1
	return token == self.Token
end

-- A step: its objective typed out, then kept up to date (update).
function TutorialController:play(index: number)
	self.Token += 1
	local token = self.Token
	local step = self.Config.Steps[index]
	self.Phase = "Typing"
	task.spawn(function()
		if self:typeLine(self:objectiveText(step), token) then
			self.Phase = "Objective"
		end
	end)
end

-- Everything off (done or skipped).
function TutorialController:clear()
	self.Token += 1
	self.Phase = nil
	self.Text.Visible = false
	self:setBeam(nil)
	self:setMarker(nil)
	self:setHighlight(nil)
	self.StepIndex = nil
end

-- Their step changed (or their data came in).
function TutorialController:refresh()
	local done = self.DataController:GetValue("TutorialDone")
	local index = self.DataController:GetValue("TutorialStep")
	local previous = self.StepIndex and self.Config.Steps[self.StepIndex]
	if done ~= false or typeof(index) ~= "number" or not self.Config.Steps[index] then
		if self.StepIndex then
			playSound(self.Config.Sounds.StepDone)
			self:clear()
			self:restorePrices(previous)
		end
		return
	end
	if index == self.StepIndex then
		return
	end
	if self.StepIndex then
		playSound(self.Config.Sounds.StepDone)
		self:restorePrices(previous)
	end
	self.StepIndex = index
	self.Stopping = false
	self:setBeam(nil)
	self:setMarker(nil)
	self:setHighlight(nil)
	self.Waiting = self:waiting(self.Config.Steps[index])
	if self.Waiting then
		self.Token += 1
		self.Phase = nil
		self.Text.Visible = false
	else
		self:play(index)
	end
end

-- A WaitForCash step they can't afford yet (it stays hidden until they can).
function TutorialController:waiting(step): boolean
	if not step or not step.WaitForCash or self:freeTaken(step) then
		return false
	end
	local weapon = step.Weapon and weaponsConfig.Get(step.Weapon)
	local cash = self.DataController:GetValue("Cash")
	return weapon ~= nil and (if typeof(cash) == "number" then cash else 0) < (weapon.Price or 0)
end

-- "Water your tree: {Fruits}/{Amount} Fruits" (with a controller connected, and a button to press: "(Y)" after it).
function TutorialController:objectiveText(step): string
	local fruits = self.DataController:GetValue("Fruits")
	local text = string.gsub(step.Objective, "{(%w+)}", function(key)
		if key == "Fruits" then
			return NumberShortner(math.min(if typeof(fruits) == "number" then fruits else 0, step.Amount or math.huge))
		end
		local value = step[key]
		return if value ~= nil then tostring(value) else ""
	end)
	local key = UserInputService.GamepadEnabled and self:controllerKey(step)
	return if key then `{text} ({gamepadConfig.KeyLabel(key)})` else text
end

-- The controller button that does this step's job, if there's one to name: its highlighted button's, or the upgrade
-- signs' prompt.
function TutorialController:controllerKey(step): string?
	local highlight = step.Highlight
	local target = highlight and self:resolvePath(step, highlight.Path)
	local key = target and target:GetAttribute("KeycodeName")
	if typeof(key) == "string" then
		return key
	end
	if step.Goal == "UpgradeTree" then
		return gamepadConfig.UpgradePrompt.Key.Name
	end
	return nil
end

-- Any panel open (the objective steps aside for it).
function TutorialController:panelOpen(): boolean
	local inventory = player.PlayerGui:FindFirstChild("AnimalInventory")
	if inventory and inventory.Enabled then return true end
	local panels = player.PlayerGui:FindFirstChild("Panels")
	for _, panel in if panels then panels:GetChildren() else {} do
		if panel:IsA("GuiObject") and panel.Visible then
			return true
		end
	end
	return false
end

-- Notifications drop under the text while it shows, and go back up when it hides, so neither covers the other.
function TutorialController:makeRoom()
	local gui = player.PlayerGui:FindFirstChild("Notifications")
	local container = gui and gui:FindFirstChild("CanvasGroup")
	local default = container and container:GetAttribute("DefaultPosition")
	if typeof(default) ~= "UDim2" then
		return -- notifications aren't set up yet
	end
	local y: number? = nil
	local height = gui.AbsoluteSize.Y
	if height > 0 and isShown(self.Text) then
		-- Measured on screen, as the two guis keep clear of notches differently.
		local bottom = self.Text.AbsolutePosition.Y + self.Text.AbsoluteSize.Y - gui.AbsolutePosition.Y
		y = math.max(bottom / height + self.Config.NotificationGap, default.Y.Scale)
	end
	local was = self.NotificationsY
	if y == was or (y and was and math.abs(y - was) < 0.002) then
		return
	end
	self.NotificationsY = y
	if y then
		self.NotificationController:MutateCanvasPosition(UDim2.new(default.X.Scale, default.X.Offset, y, 0))
	else
		self.NotificationController:ResetCanvasPosition()
	end
end

-- Where the beam points for this step, if anywhere, and the model whose middle it ends at (a boss's or animal's
-- root is a small part down on the ground under it: the arrows would end at its feet).
function TutorialController:beamTarget(step, kind: string?): (BasePart?, Model?)
	kind = kind or step.Beam
	local plot = self.PlotController:GetPlot()
	local zones = workspace:FindFirstChild("Zones")
	local zone = step.Zone and zones and zones:FindFirstChild(step.Zone)
	local function bossPart(): BasePart?
		local boss = zone and zone:FindFirstChild("Boss")
		if boss and not boss:GetAttribute("Dead") then
			return partOf(boss:FindFirstChild("HumanoidRootPart") or boss), boss
		end
		return partOf(zone and zone:FindFirstChild("BossSpawn"))
	end

	if kind == "Boss" then
		return bossPart()
	elseif kind == "BossEgg" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local best, bestDistance = nil, math.huge
		for _, egg in CollectionService:GetTagged("BossEgg") do
			if egg:IsA("BasePart") and (not step.Zone or egg:GetAttribute("Zone") == step.Zone) then
				local distance = if root then (egg.Position - root.Position).Magnitude else 0
				if distance < bestDistance then
					best, bestDistance = egg, distance
				end
			end
		end
		return best or bossPart()
	elseif kind == "UpgradeStand" or kind == "WeaponStand" then
		local stands = workspace:FindFirstChild("Stands")
		local stand = stands and stands:FindFirstChild(if kind == "UpgradeStand" then "UpgradeStand" else "WeaponStand")
		return partOf(stand and (stand:FindFirstChild("Hitbox") or stand)), stand
	end

	if not plot then
		return nil
	end
	local spawnPart = partOf(plot:FindFirstChild("Spawn"))
	if kind == "Home" then
		return spawnPart
	elseif kind == "PlotMiddle" then
		-- An invisible spot in the middle of their plot's floor (where to put the egg).
		local area = PlotArea.Get(plot)
		if not area then
			return spawnPart
		end
		local anchor = self.TapAnchor
		if not anchor or not anchor.Parent then
			anchor = Instance.new("Part")
			anchor.Name = "TutorialTapSpot"
			anchor.Size = Vector3.one
			anchor.Transparency = 1
			anchor.Anchored = true
			anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
			anchor.Parent = workspace
			self.TapAnchor = anchor
		end
		anchor.Position = area.Center
		return anchor
	elseif kind == "ReadyEgg" then
		-- Their egg that's grown and can be hatched now (nothing while it's still growing).
		local placed = plot:FindFirstChild("PlacedEggs")
		for _, egg in if placed then placed:GetChildren() else {} do
			if egg:IsA("BasePart") and not egg:GetAttribute("Hatching")
				and (egg:GetAttribute("ReadyAt") or math.huge) <= workspace:GetServerTimeNow() then
				return egg
			end
		end
		return nil
	elseif kind == "PlacedEgg" then
		local placed = plot:FindFirstChild("PlacedEggs")
		return partOf(placed and placed:FindFirstChildWhichIsA("BasePart")) or spawnPart
	elseif kind == "TreeChair" then
		local chair = plot:FindFirstChild("TreeChair")
		local seat = partOf(chair and (chair:FindFirstChildWhichIsA("Seat", true) or chair))
		if seat then
			return seat, if chair:IsA("Model") then chair else nil -- (the arrow over the whole chair)
		end
		return spawnPart
	elseif kind == "Animal" then
		local animals = plot:FindFirstChild("Animals")
		local animal = animals and animals:FindFirstChildWhichIsA("Model")
		if animal and partOf(animal) then
			return partOf(animal), animal
		end
		return spawnPart
	elseif kind == "TreeSign" then
		local sign = plot:FindFirstChild("TreeUpgradeSign")
		return partOf(sign and (sign:FindFirstChild("UI", true) or sign)), if sign and sign:IsA("Model") then sign else nil
	elseif kind == "CashButton" then
		-- The part its "$1.2K / Collect" label hangs on (AnimalService) is the one you step on.
		local label = plot:FindFirstChild("CashButtonUI", true)
		return partOf(label and label.Parent) or spawnPart
	end
	return nil
end

-- Points the trail from them to this part (nil: none), ending in the middle of centreOn if it's given (a boss's or
-- animal's root is a small part down on the ground under it), a little below it (its belly).
function TutorialController:setBeam(target: BasePart?, centreOn: Model?)
	if not self.Beam then
		return -- (not set up yet)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if target == self.BeamTarget and (not target or self.Beam.Base == root) then
		return
	end
	if self.Beam.State == "Connected" then
		self.Beam:Disconnect()
	end
	self.BeamTarget = target
	if target and root then
		self.Beam:Connect(root, target)
		local finish = self.Beam.Beam.Attachment1
		if centreOn and finish then
			-- (on its root, so it moves with it)
			local box, size = centreOn:GetBoundingBox()
			finish.WorldPosition = box.Position - Vector3.new(0, size.Y * self.Config.Beam.AimBelowMiddle, 0)
		end
	end
end

-- The gui object at a highlight path (from PlayerGui; "?" = find the next name anywhere inside).
function TutorialController:resolvePath(step, path): GuiObject?
	local node: Instance? = player.PlayerGui
	local search = false
	for _, name in path do
		if name == "?" then
			search = true
			continue
		end
		name = string.gsub(name, "{(%w+)}", function(key)
			return tostring(step[key] or "")
		end)
		node = node and node:FindFirstChild(name, search)
		search = false
	end
	return if node and node:IsA("GuiObject") then node else nil
end

-- Scrolls whatever list it's in so it's in full view (once each time it shows up, so they can still scroll).
function TutorialController:scrollIntoView(target: GuiObject)
	local list = target:FindFirstAncestorWhichIsA("ScrollingFrame")
	if not list then
		return
	end
	local padding = self.Config.Highlight.Padding
	local top = target.AbsolutePosition - list.AbsolutePosition -- from the visible window's corner
	local bottom = top + target.AbsoluteSize
	local window = list.AbsoluteWindowSize
	local shift = Vector2.zero
	for _, axis in { "X", "Y" } do
		local over = bottom[axis] + padding - window[axis]
		local under = top[axis] - padding
		local amount = if under < 0 then under elseif over > 0 then over else 0
		shift += if axis == "X" then Vector2.new(amount, 0) else Vector2.new(0, amount)
	end
	if shift.Magnitude > 0 then
		list.CanvasPosition += shift
	end
end

-- The button to press inside an open panel, lit up (UIHighlighterController); nil: none.
function TutorialController:setHighlight(target: GuiObject?)
	if not target then
		if self.Highlighting then
			self.Highlighting = false
			self.UIHighlighterController:Destroy()
		end
		self.ScrolledTo = nil
		return
	end
	-- Its panel pops open (growing), so it keeps it in view for a moment, then leaves their scrolling alone.
	if self.ScrolledTo ~= target then
		self.ScrolledTo = target
		self.ScrollUntil = os.clock() + 0.6
	end
	if os.clock() < self.ScrollUntil then
		self:scrollIntoView(target)
	end
	self.Highlighting = true
	self.UIHighlighterController:Draw({
		AbsoluteSize = target.AbsoluteSize,
		AbsolutePosition = target.AbsolutePosition,
		Padding = self.Config.Highlight.Padding,
	})
end

-- Whether they've already got this step's free thing (so FREE comes off at once).
function TutorialController:freeTaken(step): boolean
	local data = function(key)
		return self.DataController:GetValue(key)
	end
	if step.Goal == "UpgradeTree" then
		return (data("TreeLevel") or 0) >= (step.Level or 2)
	elseif step.Goal == "UpgradeStat" then
		return (data(self.StatUpgradeController.Config.Stats[step.Stat].DataKey) or 1) >= (step.Level or 2)
	elseif step.Goal == "BuyWeapon" then
		local owned = data("OwnedWeapons")
		return typeof(owned) == "table" and owned[step.Weapon] == true
	end
	return false
end

-- Puts the real prices back on what a step showed as FREE.
function TutorialController:restorePrices(step)
	if not step or not step.Free then
		return
	end
	local plot = self.PlotController:GetPlot()
	if plot and self.TreeController.Signs[plot] then
		self.TreeController:refreshSign(plot)
	end
	self.StatUpgradeController:refreshAll()
	self.WeaponController:refreshCards()
	local entry = step.Weapon and self.WeaponController.Cards[step.Weapon]
	local weapon = entry and weaponsConfig.Get(step.Weapon)
	if weapon and entry.Card:FindFirstChild("BuyCash") then
		entry.Card.BuyCash.Label.Text = `${NumberShortner(weapon.Price or 0)}`
		entry.Card.BuyCash.Label.TextColor3 = Color3.new(1, 1, 1)
	end
end

-- Every frame: the objective, the highlight (while its panel's open) and its FREE price.
function TutorialController:update()
	local step = self:step()
	if not step then
		-- After the tutorial: the weapon guide's buy button, lit up while the Weapon panel's open.
		local guide = self:weaponGuide()
		local target = guide and self:resolvePath(guide, guide.Highlight.Path)
		self:setHighlight(if target and isShown(target) then target else nil)
		return
	end
	-- Hidden until they can afford it; then it types out and guides them there.
	local waiting = self:waiting(step)
	if waiting ~= self.Waiting then
		self.Waiting = waiting
		if waiting then
			self.Token += 1
			self.Phase = nil
		else
			playSound(self.Config.Sounds.StepDone)
			self:play(self.StepIndex)
		end
	end
	if waiting then
		self.Text.Visible = false
		self:setHighlight(nil)
		return
	end
	-- The label steps aside while a panel's open (the highlight shows what to press) and while they're at a boss
	-- (its bar is up: the damage numbers pop up where the label sits; the beam still shows the way).
	local hud = player.PlayerGui:FindFirstChild("Hud")
	local bossBar = hud and hud:FindFirstChild("BossBar")
	local atBoss = bossBar ~= nil and bossBar.Visible
	self.Text.Visible = self.Phase ~= nil and not self:panelOpen() and not atBoss

	-- A step with StopWatering, while they're still sat at their tree (Water ends the moment they have the Fruits, while
	-- they're sitting): first its StopWatering text, with the STOP button lit up; once they're up, the step's own.
	local stopping = step.StopWatering ~= nil and self:sittingAtTree()
	if stopping ~= self.Stopping then
		self.Stopping = stopping
		self.Token += 1 -- (whatever's typing stops)
		self.Text.MaxVisibleGraphemes = -1
		if stopping then
			self.Phase = "Objective"
		else
			self:play(self.StepIndex)
		end
	end
	if stopping then
		self.Text.Text = step.StopWatering.Objective
	elseif self.Phase == "Objective" then
		self.Text.Text = self:objectiveText(step)
	end

	-- Once they've bought it (the server moves them on a moment later), the real price shows again.
	local pending = not self:freeTaken(step)
	local highlight = if stopping then step.StopWatering.Highlight else step.Highlight
	local target = highlight and self:resolvePath(step, highlight.Path)
	if pending and target and isShown(target) then
		self:setHighlight(target) -- (the button in its open panel)
		local price = step.Free and highlight.PriceLabel and self:resolvePath(step, highlight.PriceLabel)
		if price and price:IsA("TextLabel") then
			price.Text = self.Config.PriceText
			price.TextColor3 = freeColor
		end
	else
		self:setHighlight(nil)
	end

	-- Their tree sign's upgrade button says $1 (and goes green) on the tree step.
	if pending and step.Free == "Tree" then
		local plot = self.PlotController:GetPlot()
		local sign = plot and self.TreeController.Signs[plot]
		if sign then
			local button = sign.Gui.Upgrade
			button.Label.Text = self.Config.PriceText
			button.Gradient.Color = sign.Green.Gradient
			button.Depth3D.BackgroundColor3 = sign.Green.Depth
			button.Depth3D.SquareTop.BackgroundColor3 = sign.Green.Depth
		end
	end
end

-- Whether they're watering their tree (sat on its chair: TreeService's Watering attribute on them).
function TutorialController:sittingAtTree(): boolean
	return player:GetAttribute("Watering") == true
end

-- Every RefreshInterval: where the trail goes (eggs land, animals wander, bosses die and respawn): to the step's Beam
-- target, until they're within HideWithin of it.
function TutorialController:updateBeam()
	-- After the tutorial: the weapon guide, while there's one they can afford.
	local step = self:step() or self:weaponGuide()
	-- Nothing while a panel's open (they're where they need to be).
	-- (HideWhileSeated: nothing once they're sitting down, e.g. watering from the tree chair)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seated = (humanoid ~= nil and humanoid.SeatPart ~= nil) or self:sittingAtTree()
	if not step or not step.Beam or self:panelOpen() or self.Waiting or (step.HideWhileSeated and seated) then
		self:setBeam(nil)
		self:setMarker(nil)
		return
	end
	local target, centreOn = self:beamTarget(step)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local far = target ~= nil and root ~= nil
		and (target.Position - root.Position).Magnitude > (step.HideBeamWithin or self.Config.Beam.HideWithin)
	self:setBeam(if far then target else nil, centreOn)
	self:setMarker(if step.Arrow then target else nil, centreOn, step.MarkerGap) -- (only on steps with Arrow)
end

-- The arrow bobbing over this part (nil: none), over the whole of centreOn if it's given (a boss's root is a small
-- part down under it).
function TutorialController:setMarker(target: BasePart?, centreOn: Model?, gap: number?)
	local marker = self.Marker
	if not marker then
		return -- (not set up yet)
	end
	-- (worked out again every time: an egg that's just dropped lands somewhere else, turned another way)
	if target ~= self.MarkerTarget or marker.Adornee ~= target then
		self.MarkerTarget = target
		marker.Adornee = target
		marker.Enabled = target ~= nil
	end
	if not target then
		return
	end
	-- Over the top of it (as an offset from the part, so it moves with it; the offset turns with the part, so it's
	-- given in the part's own axes: the cash button is a cylinder on its side).
	local box, size = target.CFrame, target.Size
	if centreOn then
		box, size = centreOn:GetBoundingBox()
	else
		-- (its height as it stands, turned however it is)
		local turned = box:VectorToWorldSpace(size)
		size = Vector3.new(math.abs(turned.X), math.abs(turned.Y), math.abs(turned.Z))
	end
	local top = box.Position + Vector3.new(0, size.Y / 2 + (gap or self.Config.Marker.Gap), 0)
	marker.StudsOffsetWorldSpace = target.CFrame:VectorToObjectSpace(top - target.Position)
end

-- Every frame: the arrow bobs.
function TutorialController:animateMarker()
	local marker = self.Marker
	if not marker or not marker.Enabled then
		return
	end
	local settings = self.Config.Marker
	local bob = math.abs(math.sin(os.clock() * settings.BounceSpeed * math.pi / 2))
	marker.Arrow.Position = UDim2.fromScale(0.5, 1 - bob * settings.BounceHeight)
end

-- LifeCycle
function TutorialController:KnitInit()
	self.TutorialService = knit.GetService("TutorialService")
	self.DataController = knit.GetController("DataController")
	self.PlotController = knit.GetController("PlotController")
	self.TreeController = knit.GetController("TreeController")
	self.StatUpgradeController = knit.GetController("StatUpgradeController")
	self.WeaponController = knit.GetController("WeaponController")
	self.NotificationController = knit.GetController("NotificationController")
	self.UIHighlighterController = knit.GetController("UIHighlighterController")
end

function TutorialController:KnitStart()
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui"):WaitForChild("Tutorial", 30)
		local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vfx"):WaitForChild(self.Config.Beam.Template, 30)
		if not gui or not template then
			warn("[TutorialController] StarterGui.Tutorial or TutorialBeam is missing")
			return
		end
		self.Gui = gui
		self.Text = gui:WaitForChild("Text")
		self.Text.Position = self.Config.TextPosition
		self.Text.Visible = false
		self.Beam = BeamHandler.Init("TutorialBeam", template)
		local markerTemplate = player.PlayerGui:WaitForChild(self.Config.Marker.Template, 30)
		if not markerTemplate then
			warn("[TutorialController] StarterGui.TutorialMarkerTemplate is missing")
			return
		end
		self.Marker = markerTemplate:Clone()
		self.Marker.Name = "TutorialMarker"
		self.Marker.Enabled = false
		self.Marker.Parent = player.PlayerGui

		player:WaitForChild("ClientReady") -- the button system is listening
		self:refresh()
		for _, key in { "TutorialStep", "TutorialDone" } do
			self.DataController:GetValueChangedSignal(key):Connect(function()
				self:refresh()
			end)
		end
		RunService.RenderStepped:Connect(function()
			self:update()
			self:animateMarker()
			self:makeRoom() -- after update, which also leaves early once the tutorial's over
		end)
		while true do
			self:refresh() -- in case their data came in after the first look
			self:updateBeam()
			task.wait(self.Config.Beam.RefreshInterval)
		end
	end)
end

return TutorialController
