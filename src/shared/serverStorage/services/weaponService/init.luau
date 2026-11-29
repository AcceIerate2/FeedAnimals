-- Roblox Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local PvpArea = require(ReplicatedStorage.src.utility.pvpArea)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
local tutorialConfig = require(ReplicatedStorage.src.GameConfiguration.General.tutorialConfig)
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)

-- Essentials
local weaponAssets = ServerStorage:WaitForChild("Assets"):WaitForChild("Weapons")
local cooldownLeeway = 0.1 -- seconds of lag a swing may arrive early by
local rangeLeeway = 3 -- studs a moving target may have got away by when the swing arrives

-- Helper Functions
local function notify(message: string, success: boolean)
	return if success then notificationConfig.Succeeded(message) else notificationConfig.Failed(message)
end
local function rarityOf(weapon): string
	return if weapon.Exclusive then "Exclusive" else weapon.Rarity
end

-->
-- Owns the weapons players have bought and the one they're holding: buying (cash or Robux), equipping, the
-- tool in their backpack, and checking each swing before it damages a boss.
local WeaponService = knit.CreateService({
	Name = "WeaponService",
	Client = {
		WeaponGiven = knit.CreateSignal(), -- (weaponName) to whoever bought it with Robux, for the notification
	},
	Config = weaponsConfig,
	LastSwing = {}, -- [player]: os.clock() of their last accepted swing
	LastSwingAnimation = {}, -- [player]: os.clock() of the last swing shown for them (markSwing)
})

-- Client Exposed Methods
function WeaponService.Client:Buy(player: Player, weaponId: string)
	return self.Server:Buy(player, weaponId)
end

function WeaponService.Client:Equip(player: Player, weaponId: string)
	return self.Server:Equip(player, weaponId)
end

function WeaponService.Client:Hit(player: Player, boss: Model)
	self.Server:Hit(player, boss)
end

function WeaponService.Client:HitPlayer(player: Player, target: Player)
	self.Server:HitPlayer(player, target)
end

function WeaponService.Client:Swing(player: Player, step: number?)
	self.Server:markSwing(player, step)
end

-- Public Methods
function WeaponService:Owns(player: Player, weaponId: string): boolean
	local weapon = self.Config.Get(weaponId)
	if not weapon then
		return false
	end
	local owned = self.DataService:GetValue(player, "OwnedWeapons") or {}
	return weapon.Price == 0 or owned[weaponId] == true
end

-- Their equipped weapon; the starter one if theirs isn't valid (they always hold one).
function WeaponService:GetEquipped(player: Player)
	local weaponId = self.DataService:GetValue(player, "EquippedWeapon")
	if typeof(weaponId) == "string" and self:Owns(player, weaponId) then
		return self.Config.Get(weaponId)
	end
	return self.Config.Get(self.Config.StarterWeapon)
end

-- Gives the weapon for free (Robux purchases, shop packs) and equips it.
function WeaponService:GiveWeapon(player: Player, weaponId: string)
	assert(self.Config.Get(weaponId), `[WeaponService] No weapon {weaponId}`)
	-- (Not Insert: it errors on one they own already, like the Starter Pack's Shovel.)
	self.DataService:GetValueObject(player, "OwnedWeapons"):Update(function(owned)
		owned[weaponId] = true
	end, { Key = weaponId })
	self:Equip(player, weaponId)
end

function WeaponService:Buy(player: Player, weaponId: string)
	local weapon = typeof(weaponId) == "string" and self.Config.Get(weaponId)
	if not weapon then
		return { Status = false }
	end
	if self:Owns(player, weaponId) then
		return self:Equip(player, weaponId)
	end
	if weapon.Exclusive then
		return notify(`{notificationConfig.Highlight("Robux")} Only!`, false)
	end
	-- Free on its tutorial step (tutorialConfig).
	local price = if self.TutorialService:IsFree(player, `Weapon:{weaponId}`) then tutorialConfig.Price else weapon.Price
	if not self.CashService:CanAfford(player, price) then
		return notify(`Need {notificationConfig.Cash(price, "Bad")}!`, false)
	end

	self.CashService:ManipulatePlayerCash(player, -price, "Addition", nil, nil, { Type = "Shop", Sku = weaponId })
	self:GiveWeapon(player, weaponId)
	knit.GetService("MetricsService"):WeaponBought(player, weaponId, "Cash")
	return notificationConfig.Succeeded(`Purchased {notificationConfig.Rarity(weapon.Name, rarityOf(weapon))}!`, "Accept")
end

function WeaponService:Equip(player: Player, weaponId: string)
	if typeof(weaponId) ~= "string" or not self:Owns(player, weaponId) then
		return { Status = false }
	end
	self.DataService:GetValueObject(player, "EquippedWeapon"):Set(weaponId)
	self:giveTool(player)
	return notificationConfig.Succeeded(`Equipped {notificationConfig.Rarity(self.Config.Get(weaponId).Name, rarityOf(self.Config.Get(weaponId)))}`, "Generic") -- equipping, not a reward
end
-- A swing from the client: counts if they're holding their weapon, it's off cooldown and the boss is in reach.
function WeaponService:Hit(player: Player, boss: Model)
	if typeof(boss) ~= "Instance" or not boss:IsA("Model") or not boss:HasTag("Boss") then
		return
	end
	local weapon, root, tool = self:canSwing(player)
	if not weapon then
		return
	end
	-- In reach of the weapon from its body. The server doesn't know which way it's facing on your screen, so it
	-- allows the circle its body fits in (zonesConfig.BossRadius), plus HitLeeway; the client checks its real box.
	local offset = (root.Position - self.BossService:Position(boss)) * Vector3.new(1, 0, 1)
	local reach = zonesConfig.BossRadius(boss) + math.min(weapon.Range, zonesConfig.AttackPadding) + zonesConfig.HitLeeway
	if offset.Magnitude > reach then
		return
	end

	self.LastSwing[player] = os.clock()
	self:playHitSound(tool)
	self.BossService:DamageBoss(player, boss, weapon.Damage)
end

-- A swing at another player: only while both of them are in the PvP area (PvpArea) and they're in reach.
function WeaponService:HitPlayer(player: Player, target: Player)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player then
		return
	end
	local weapon, root, tool = self:canSwing(player)
	local targetCharacter = target.Character
	local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
	if not weapon or not targetRoot or not targetHumanoid or targetHumanoid.Health <= 0 then
		return
	end
	if not PvpArea.Contains(root.Position) or not PvpArea.Contains(targetRoot.Position) then
		return
	end
	local offset = (root.Position - targetRoot.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude > zonesConfig.Pvp.Range + rangeLeeway then
		return
	end

	self.LastSwing[player] = os.clock()
	self:playHitSound(tool)
	local damage = weapon.Damage * self.StatUpgradeService:GetMultiplier(player, "Damage") * zonesConfig.Pvp.DamageMultiplier
	targetHumanoid:TakeDamage(math.min(damage, targetHumanoid.MaxHealth * zonesConfig.Pvp.MaxHitShare))
	self.BossService:Knockback(targetHumanoid)
end

-- Private Methods
-- Their weapon, root part and tool if they can swing right now: alive, holding it, and off cooldown.
function WeaponService:canSwing(player: Player)
	local weapon = self:GetEquipped(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not weapon or not root or not humanoid or humanoid.Health <= 0 or not tool or tool:GetAttribute("WeaponId") ~= weapon.Id then
		return nil, nil, nil
	end
	if os.clock() - (self.LastSwing[player] or 0) < weapon.Cooldown - cooldownLeeway then
		return nil, nil, nil
	end
	return weapon, root, tool
end

-- Their swing, for everyone else to see: SwingAt (server time) and SwingWeapon on their character tell every
-- player's screen to play it (CharacterMovesController). Only while they're holding their weapon, at most once
-- per its cooldown.
function WeaponService:markSwing(player: Player, step: number?)
	local weapon = self:GetEquipped(player)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not weapon or not tool or tool:GetAttribute("WeaponId") ~= weapon.Id then
		return
	end
	local now = os.clock()
	if now - (self.LastSwingAnimation[player] or 0) < weapon.Cooldown - cooldownLeeway then
		return
	end
	self.LastSwingAnimation[player] = now
	-- Which move of its combo (just for show; any whole number it has).
	local moves = #self.Config.Moves(weapon)
	local move = if typeof(step) == "number" and step == step then math.clamp(math.floor(step), 1, math.max(moves, 1)) else 1
	character:SetAttribute("SwingWeapon", weapon.Id)
	character:SetAttribute("SwingStep", move)
	character:SetAttribute("SwingAt", workspace:GetServerTimeNow())
end

-- Swaps whatever sounds the tool came with for its config HitSound (if it has one), so the sound is set in config.
function WeaponService:setHitSound(tool: Tool, hitSound: { Id: string, Volume: number }?)
	if not hitSound then
		return -- keeps the tool's own Sound
	end
	for _, item in tool:GetDescendants() do
		if item:IsA("Sound") then
			item:Destroy()
		end
	end
	local sound = Instance.new("Sound")
	sound.Name = "HitSound"
	sound.SoundId = hitSound.Id
	sound.Volume = hitSound.Volume
	sound.Parent = tool:FindFirstChild("Handle") or tool
end

-- The weapon's hit sound: the first Sound anywhere in its tool, played from there so players nearby hear it.
function WeaponService:playHitSound(tool: Tool)
	local sound = tool:FindFirstChildWhichIsA("Sound", true)
	if sound then
		sound:Play()
	end
end

-- Swaps whatever weapon tool they have for the one they've equipped.
function WeaponService:giveTool(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	local character = player.Character
	local wasHolding = false
	for _, container in { backpack, character } do
		for _, tool in if container then container:GetChildren() else {} do
			if tool:IsA("Tool") and tool:GetAttribute("WeaponId") then
				wasHolding = wasHolding or tool.Parent == character
				tool:Destroy()
			end
		end
	end

	local weapon = self:GetEquipped(player)
	if not weapon then
		return -- unequipped: no weapon tool
	end
	local template = weaponAssets:FindFirstChild(weapon.Id)
	if not template then
		warn(`[WeaponService] Missing tool ServerStorage.Assets.Weapons.{weapon.Id}`)
		return
	end
	local tool = template:Clone()
	tool.TextureId = weapon.Icon -- its picture in the hotbar
	self:setHitSound(tool, weapon.HitSound)
	tool:SetAttribute("WeaponId", weapon.Id)
	tool:SetAttribute("Cooldown", weapon.Cooldown)
	tool:SetAttribute("Range", weapon.Range)
	tool.Parent = backpack

	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if wasHolding and humanoid then
		humanoid:EquipTool(tool)
	end
end

-- Display copies of the weapon tools (just their parts) in ReplicatedStorage, for the Weapons panel's cards:
-- clients can't see ServerStorage.
function WeaponService:publishPreviews()
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local folder = Instance.new("Folder")
	folder.Name = "WeaponPreviews"
	for _, weapon in self.Config.Weapons do
		local tool = weaponAssets:FindFirstChild(weapon.Id)
		if not tool then
			continue
		end
		local model = Instance.new("Model")
		model.Name = weapon.Id
		for _, child in tool:Clone():GetChildren() do
			child.Parent = model
		end
		for _, item in model:GetDescendants() do
			if item:IsA("Sound") or item:IsA("LuaSourceContainer") or item:IsA("Animation") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.Anchored = true
				item.CanCollide = false
				item.CanQuery = false
				item.CanTouch = false
			end
		end
		model.PrimaryPart = model:FindFirstChild("Handle")
		model.Parent = folder
	end
	folder.Parent = assets
end

-- LifeCycle
function WeaponService:KnitInit()
	self.PlayerService = knit.GetService("PlayerService")
	self.DataService = knit.GetService("DataService")
	self.CashService = knit.GetService("CashService")
	self.BossService = knit.GetService("BossService")
	self.StatUpgradeService = knit.GetService("StatUpgradeService")
	self.TutorialService = knit.GetService("TutorialService")
	self:publishPreviews()

	self.PlayerService.CharacterAdded:Connect(function(player: Player)
		self:giveTool(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self.LastSwing[player] = nil
		self.LastSwingAnimation[player] = nil
	end)
end

return WeaponService
