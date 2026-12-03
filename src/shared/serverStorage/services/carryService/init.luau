-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local Signal = require(ReplicatedStorage.src.Packages.Signal)
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local animalsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.animalsConfig)
local carryConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.carryConfig)
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Helper Functions
local notification = notificationConfig.Make

-- The jingle layered on "Egg Secured!" (SoundService.src.Sfx.Eggs.Home).
local function homeSound(): Sound?
	local eggSounds = SoundService.src.Sfx:FindFirstChild("Eggs")
	return eggSounds and eggSounds:FindFirstChild("Home") :: Sound?
end

local function eggs(count: number): string
	return `{count} {if count == 1 then "Egg" else "Eggs"}`
end

-->
-- Boss eggs you've picked up but not brought home yet (carryConfig): held in your arms while you're in the
-- zones, into your egg inventory once you're out of them (the last one picked up goes in your hand), dropped
-- where you die. As many at once as they can grab (dropped eggs vanish after a while, so that's the limit).
local CarryService = knit.CreateService({
	Name = "CarryService",
	Client = {
		Notify = knit.CreateSignal(), -- (notificationData) for the local player's NotificationController
	},
	LastDrop = {}, -- [player]: os.clock() of their last Drop Egg press
	Config = carryConfig,
	Carried = {}, -- [player]: { { EggId, Weight, Part } } in the order they were picked up
	PickedUp = Signal.new(), -- (player, eggId)
	Delivered = Signal.new(), -- (player, count)
})

-- Client Exposed Methods
function CarryService.Client:DropOne(player: Player)
	return self.Server:DropOne(player)
end

-- Public Methods
-- The Drop Egg button: the egg they picked up last goes straight onto the ground at their position (in the zone, where it
-- can be picked up again until it vanishes). Returns whether it dropped one.
function CarryService:DropOne(player: Player): boolean
	local carried = self.Carried[player]
	local settings = self.Config.DropButton
	local now = os.clock()
	if not carried or #carried == 0 or now - (self.LastDrop[player] or 0) < settings.Cooldown then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local spot = root.Position
	local zone, model = self:zoneAt(spot)
	if not zone or not model then
		return false
	end
	self.LastDrop[player] = now
	local entry = carried[#carried]
	self.BossService:LayEgg(zone, model, spot, entry.EggId, entry.Weight, self.Config.DroppedLifetime, true)
	table.remove(carried) -- the most recent one
	entry.Part:Destroy()
	if #carried == 0 then
		self.Carried[player] = nil
	end
	self:restack(player)
	self:refresh(player)
	local config = self.EggService.Config.Eggs[entry.EggId]
	self.Client.Notify:Fire(player, notification(
		`{notificationConfig.Rarity(animalsConfig.PaintMutation(`{config.Name} Egg`), config.Rarity)} {notificationConfig.Bad("Dropped")}!`,
		"Generic"
	))
	return true
end

function CarryService:GetCarried(player: Player): number
	return #(self.Carried[player] or {})
end

-- Picks up a boss egg (from its prompt). Returns whether it did.
function CarryService:PickUp(player: Player, egg: BasePart, eggId: string, weight: number): boolean
	if not egg.Parent or not self.DataService:GetProfile(player) then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not humanoid or humanoid.Health <= 0 or not head then
		return false
	end
	local carried = self.Carried[player] or {}
	self.Carried[player] = carried
	local zoneName = egg.Parent and egg.Parent.Name
	egg:Destroy() -- first, so a second trigger finds it gone

	local entry = { EggId = eggId, Weight = weight, Part = self:makeStackEgg(eggId, weight) }
	entry.Session = knit.GetService("MetricsService"):EggPickedUp(player, eggId, zoneName) -- its Egg Loop funnel
	table.insert(carried, entry)
	if self.Config.HandsFull then
		humanoid:UnequipTools() -- hands full: no weapon or pet out while carrying (watchCharacter keeps it that way)
	end
	self:restack(player)
	self:refresh(player)
	self.PickedUp:Fire(player, eggId)

	local config = self.EggService.Config.Eggs[eggId]
	self.Client.Notify:Fire(player, notification(
		`{notificationConfig.Rarity(animalsConfig.PaintMutation(`{config.Name} Egg`), config.Rarity)} Grabbed! {notificationConfig.Highlight(`x{#carried}`)}`,
		"Accept"
	))
	return true
end

-- Private Methods
function CarryService:makeStackEgg(eggId: string, weight: number): BasePart
	local size = self.EggService.Config.ShownSize(eggId, weight) * self.Config.Stack.Scale
	local part = self.EggService:MakeEggPart(eggId, size)
	part.Name = "CarriedEgg"
	part.Anchored = false
	part.Massless = true
	part.CanQuery = false
	part.CanTouch = false
	part:SetAttribute("Carried", true) -- EggVisualController moves its model every frame
	return part
end

-- Holds their carried eggs in front of their chest, welded on: the first one low against them, the rest piled on it.
function CarryService:restack(player: Player)
	local character = player.Character
	local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
	if not torso then
		return
	end
	local folder = character:FindFirstChild("CarriedEggs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CarriedEggs"
		folder.Parent = character
	end
	local stack = self.Config.Stack
	local lowerTorso = character:FindFirstChild("LowerTorso")
	-- The bottom of their body (R15: the lower torso's), from the upper torso's middle.
	local bottom = -torso.Size.Y / 2
	if lowerTorso then
		bottom = torso.CFrame:PointToObjectSpace(lowerTorso.Position).Y - lowerTorso.Size.Y / 2
	end
	local height = bottom + stack.Bottom
	for _, entry in self.Carried[player] or {} do
		local part = entry.Part
		local weld = part:FindFirstChild("StackWeld") or Instance.new("Weld")
		weld.Name = "StackWeld"
		weld.Part0 = torso
		weld.Part1 = part
		-- In front of them (a character faces -Z), as far out as half the egg so big ones don't sink in.
		weld.C0 = CFrame.new(0, height + part.Size.Y / 2, -(torso.Size.Z / 2 + stack.Forward + part.Size.Z / 2))
		weld.Parent = part
		part.Parent = folder
		height += part.Size.Y + stack.Gap
	end
end

-- How many they carry, on the player.
function CarryService:refresh(player: Player)
	player:SetAttribute("CarriedEggs", self:GetCarried(player))
end

function CarryService:clear(player: Player): { any }
	local carried = self.Carried[player] or {}
	self.Carried[player] = nil
	for _, entry in carried do
		entry.Part:Destroy()
	end
	if player.Parent then
		self:refresh(player)
	end
	return carried
end

-- The zone (its config and model) whose Ground this spot is over, if any.
function CarryService:zoneAt(position: Vector3)
	for _, zone in zonesConfig.Zones do
		local model = self.Zones:FindFirstChild(zone.Zone)
		local ground = model and model:FindFirstChild("Ground")
		if ground and ground:IsA("BasePart") then
			local offset = ground.CFrame:PointToObjectSpace(position)
			if math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2 then
				return zone, model
			end
		end
	end
	return nil
end

-- Out of the zones: their eggs go into their inventory and the last one into their hand.
function CarryService:deliver(player: Player)
	local carried = self:clear(player)
	if #carried == 0 then
		return
	end
	for _, entry in carried do
		self.EggService:GiveEgg(player, entry.EggId, 1, entry.Weight)
		knit.GetService("MetricsService"):EggDelivered(player, entry.EggId, entry.Weight, entry.Session)
	end
	self.EggService:syncTools(player)

	local last = carried[#carried]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if humanoid and backpack then
		for _, tool in backpack:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("EggId") == last.EggId and tool:GetAttribute("Weight") == last.Weight then
				humanoid:EquipTool(tool)
				break
			end
		end
	end

	local lastEgg = self.EggService.Config.Eggs[last.EggId]
	if #carried == 1 then
		self.Client.Notify:Fire(player, notification(`{notificationConfig.Rarity(animalsConfig.PaintMutation(`{lastEgg.Name} Egg`), lastEgg.Rarity)} {notificationConfig.Good("Secured")}!`, "Accept", { Layer = homeSound() }))
	else
		self.Client.Notify:Fire(player, notification(`{notificationConfig.Highlight(eggs(#carried))} {notificationConfig.Good("Secured")}!`, "Accept", { Layer = homeSound() }))
	end
	self.Delivered:Fire(player, #carried)
end

-- They died (or their character went) while carrying: the eggs fall out there if it's in a zone.
function CarryService:drop(player: Player, position: Vector3?)
	local carried = self:clear(player)
	if #carried == 0 then
		return
	end
	local zone, model = nil, nil
	if position and self.Config.DropOnDeath then
		zone, model = self:zoneAt(position)
	end
	if zone and model then
		for _, entry in carried do
			self.BossService:LayEgg(zone, model, position, entry.EggId, entry.Weight, self.Config.DroppedLifetime)
		end
	end
	if player.Parent then
		self.Client.Notify:Fire(player, notification(
			`{notificationConfig.Highlight(eggs(#carried))} {notificationConfig.Bad("Dropped")}!`,
			"Decline"
		))
	end
end

function CarryService:check()
	for player, carried in self.Carried do
		if #carried == 0 then
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and not self:zoneAt(root.Position) then
			self:deliver(player)
		end
	end
end

function CarryService:watchCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	-- Hands full: a tool equipped while carrying goes straight back in the backpack.
	character.ChildAdded:Connect(function(child)
		if self.Config.HandsFull and child:IsA("Tool") and self:GetCarried(player) > 0 then
			task.defer(function()
				if child.Parent == character and self:GetCarried(player) > 0 then
					humanoid:UnequipTools()
				end
			end)
		end
	end)
	humanoid.Died:Connect(function()
		self:drop(player, root and root.Position)
	end)
	character.AncestryChanged:Connect(function()
		if not character.Parent and self:GetCarried(player) > 0 then
			self:drop(player, root and root.Position)
		end
	end)
end

-- LifeCycle
function CarryService:KnitInit()
	self.DataService = knit.GetService("DataService")
	self.EggService = knit.GetService("EggService")
	self.BossService = knit.GetService("BossService")
	self.PlayerService = knit.GetService("PlayerService")
	self.Zones = workspace:WaitForChild("Zones")

	self.PlayerService.CharacterAdded:Connect(function(player: Player, character: Model)
		self:refresh(player)
		task.spawn(self.watchCharacter, self, player, character)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self:clear(player) -- leaving with eggs in hand loses them
	end)
end

function CarryService:KnitStart()
	task.spawn(function()
		while true do
			task.wait(self.Config.CheckInterval)
			self:check()
		end
	end)
end

return CarryService
