-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PvpArea = require(ReplicatedStorage.src.utility.pvpArea)
local ViewportFraming = require(ReplicatedStorage.src.utility.viewportFraming)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)
local zonesConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.zonesConfig)
local rarityColors = require(ReplicatedStorage.src.GameConfiguration.General.rarityColors)

-- Essentials
local player = Players.LocalPlayer
local robuxGlyph = utf8.char(0xE002)
local damageColor = "#69FF26"
local equippedGradient = weaponsConfig.EquippedButton.Gradient
local equippedDepth = weaponsConfig.EquippedButton.Depth

-- Helper Functions
-- The rarity colour darkened (weaponsConfig.CardShade), a little lighter at the top, like the Index cards.
local function rarityGradient(rarity: string): ColorSequence
	local color = rarityColors[rarity] or rarityColors.Common
	local black, shade = Color3.new(0, 0, 0), weaponsConfig.CardShade
	return ColorSequence.new(color:Lerp(black, shade.Top), color:Lerp(black, shade.Bottom))
end

local function colorButton(button: GuiButton, gradient: ColorSequence, depth: Color3)
	button.Gradient.Color = gradient
	button.Depth3D.BackgroundColor3 = depth
	button.Depth3D.SquareTop.BackgroundColor3 = depth
end

local function respond(notificationController, response)
	if TypeCheck.table(response) and TypeCheck.table(response.NotificationData) then
		notificationController:Push(response.NotificationData)
	end
end

-->
-- The Weapons panel (a card per weapon: buy with cash or Robux, equip) and swinging the equipped weapon at
-- bosses. WeaponService checks every buy, equip and hit.
local WeaponController = knit.CreateController({
	Name = "WeaponController",
	Config = weaponsConfig,
	Cards = {}, -- [weaponId]: its card in the panel
	LastSwing = 0,
})

-- Public Methods
function WeaponController:Buy(weaponId: string)
	self.WeaponService:Buy(weaponId):andThen(function(response)
		respond(self.NotificationController, response)
	end):catch(warn)
end

function WeaponController:BuyWithRobux(weaponId: string)
	local weapon = self.Config.Get(weaponId)
	if not weapon then
		return
	end
	if weapon.ProductId == 0 then
		self.NotificationController:Push({
			Message = "This weapon is coming soon for Robux!",
			Color = Color3.new(1, 1, 1),
			Sound = SoundService.src.Sfx.NotificationSounds.Generic,
		})
		return
	end
	self.MonetizationController:promptPurchase("Product", weapon.ProductId)
end

function WeaponController:Equip(weaponId: string)
	if self.DataController:GetValue("EquippedWeapon") == weaponId then
		return -- already in hand ("Equipped")
	end
	self.WeaponService:Equip(weaponId):andThen(function(response)
		respond(self.NotificationController, response)
	end):catch(warn)
end
-- Private Methods
function WeaponController:owns(weaponId: string): boolean
	local weapon = self.Config.Get(weaponId)
	local owned = self.DataController:GetValue("OwnedWeapons") or {}
	return weapon ~= nil and (weapon.Price == 0 or owned[weaponId] == true)
end

function WeaponController:setupButton(button: GuiButton, action: string, weaponId: string)
	button:SetAttribute("Type", "Action")
	button:SetAttribute("Action", action)
	button:SetAttribute("WeaponId", weaponId)
	button:AddTag("GuiButton")
	self.ButtonsController:Link(button)
end

function WeaponController:buildCards()
	local list = player:WaitForChild("PlayerGui"):WaitForChild("Panels"):WaitForChild("Weapon"):WaitForChild("WeaponList")
	local template = list:WaitForChild("Template")
	template.Visible = false

	for index, weapon in self.Config.Weapons do
		local card = template:Clone()
		card.Name = weapon.Id
		card.LayoutOrder = index
		card.Visible = true
		card.Gradient.Color = rarityGradient(weapon.Rarity)
		card.WeaponName.Text = weapon.Name
		card.Rarity.Text = weapon.Rarity
		card.Rarity.TextColor3 = rarityColors[weapon.Rarity] or rarityColors.Common
		self:makePreview(card, weapon.Id)
		card.Damage.Value.Text = `<font color="{damageColor}">{NumberShortner(weapon.Damage)}</font> Damage`
		card.BuyCash.Label.Text = `${NumberShortner(weapon.Price)}`
		card.BuyRobux.Label.Text = `{robuxGlyph} {NumberShortner(weapon.DisplayPrice)}`
		-- Owned weapons get one wide Equip button where the two buy buttons were.
		card.Action.Size = UDim2.new(
			card.BuyRobux.Position.X.Scale + card.BuyRobux.Size.X.Scale - card.Action.Position.X.Scale,
			0,
			card.Action.Size.Y.Scale,
			0
		)
		card.Parent = list

		self.Cards[weapon.Id] = {
			Card = card,
			Green = { Gradient = card.Action.Gradient.Color, Depth = card.Action.Depth3D.BackgroundColor3 },
		}
		self:loadRobuxPrice(card, weapon)
	end

	-- Linked once the button system is listening.
	player:WaitForChild("ClientReady")
	for weaponId, entry in self.Cards do
		local card = entry.Card
		self:setupButton(card.BuyCash, "BuyWeaponCash", weaponId)
		self:setupButton(card.BuyRobux, "BuyWeaponRobux", weaponId)
		self:setupButton(card.Action, "EquipWeapon", weaponId)
	end
end

-- The tool itself in a ViewportFrame where the card's art image was (framed by ViewportFraming).
function WeaponController:makePreview(card: Frame, weaponId: string)
	local art = card.WeaponArt
	local previews = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("WeaponPreviews", 10) -- WeaponService
	local template = previews and previews:FindFirstChild(weaponId)
	if not template then
		return -- keeps the card's art image
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "WeaponPreview"
	viewport.AnchorPoint = art.AnchorPoint
	viewport.Position = art.Position
	viewport.Size = art.Size
	viewport.ZIndex = art.ZIndex
	viewport.BackgroundTransparency = 1
	viewport.LightDirection = Vector3.new(-1, -2, -1)
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	local model = template:Clone()
	model.Parent = viewport
	art.Visible = false
	viewport.Parent = card

	ViewportFraming.Frame(viewport, model, self.Config.CardPreview)
end

-- The real Robux price once the product is set up.
function WeaponController:loadRobuxPrice(card: Frame, weapon)
	if weapon.ProductId == 0 then
		return
	end
	task.spawn(function()
		local info = self.MonetizationController:getMonetizationItemInfo("Product", weapon.ProductId)
		if info and info.PriceInRobux then
			card.BuyRobux.Label.Text = `{robuxGlyph} {NumberShortner(info.PriceInRobux)}`
		end
	end)
end

-- Not owned: cash and Robux buttons. Owned: one wide green Equip button, a red "Equipped" on the one in hand
-- (it does nothing: you always hold a weapon).
function WeaponController:refreshCards()
	local equipped = self.DataController:GetValue("EquippedWeapon")
	for weaponId, entry in self.Cards do
		local card = entry.Card
		local owned = self:owns(weaponId)
		card.BuyCash.Visible = not owned
		card.BuyRobux.Visible = not owned
		card.Action.Visible = owned
		if owned then
			local isEquipped = weaponId == equipped
			card.Action.Label.Text = if isEquipped then "Equipped" else "Equip"
			if isEquipped then
				colorButton(card.Action, equippedGradient, equippedDepth)
			else
				colorButton(card.Action, entry.Green.Gradient, entry.Green.Depth)
			end
		end
	end
end

-- The nearest living boss the weapon reaches (along the ground) that you're inside the attack range of (where
-- it can sting you back; WeaponService checks the same), if any.
function WeaponController:findTarget(range: number): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end

	local nearest, nearestDistance = nil, math.huge
	for _, boss in CollectionService:GetTagged("Boss") do
		if boss:IsA("Model") and boss.Parent and not boss:GetAttribute("Dead") then
			local distance = ((root.Position - boss:GetPivot().Position) * Vector3.new(1, 0, 1)).Magnitude
			local reach = math.min(range, boss:GetAttribute("AttackRange") or math.huge)
			if distance <= reach and distance < nearestDistance then
				nearest, nearestDistance = boss, distance
			end
		end
	end
	return nearest
end

-- Swings (the R15 tool slash) and hits the nearest boss in reach.
function WeaponController:swing(tool: Tool)
	local now = os.clock()
	if now - self.LastSwing < (tool:GetAttribute("Cooldown") or 0.5) then
		return
	end
	self.LastSwing = now

	self:playSwing(tool)

	local boss = self:findTarget(tool:GetAttribute("Range") or 0)
	if boss then
		self.WeaponService:Hit(boss)
		return
	end
	local target = self:findPlayerTarget()
	if target then
		self.WeaponService:HitPlayer(target)
	end
end

-- The weapon's own swing (weaponsConfig Swing, animated in code): straight away on your screen, and the server
-- tells everyone else's (CharacterMovesController).
function WeaponController:playSwing(tool: Tool)
	local weapon = self.Config.Get(tool:GetAttribute("WeaponId"))
	if not weapon then
		return
	end
	self.CharacterMovesController:PlaySwing(player.Character, weapon.Id)
	self.WeaponService:Swing()
end

-- The nearest other player in reach, while you're both in the PvP area (WeaponService checks it again).
function WeaponController:findPlayerTarget(): Player?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not PvpArea.Contains(root.Position) then
		return nil
	end

	local nearest, nearestDistance = nil, zonesConfig.Pvp.Range
	for _, other in Players:GetPlayers() do
		local otherCharacter = other ~= player and other.Character
		local otherRoot = otherCharacter and otherCharacter:FindFirstChild("HumanoidRootPart")
		local otherHumanoid = otherCharacter and otherCharacter:FindFirstChildOfClass("Humanoid")
		if otherRoot and otherHumanoid and otherHumanoid.Health > 0 and PvpArea.Contains(otherRoot.Position) then
			local distance = ((root.Position - otherRoot.Position) * Vector3.new(1, 0, 1)).Magnitude
			if distance <= nearestDistance then
				nearest, nearestDistance = other, distance
			end
		end
	end
	return nearest
end

function WeaponController:bindTool(tool: Instance)
	if tool:IsA("Tool") and tool:GetAttribute("WeaponId") and not tool:GetAttribute("Bound") then
		tool:SetAttribute("Bound", true)
		tool.Activated:Connect(function()
			self:swing(tool)
		end)
	end
end

function WeaponController:watchCharacter(character: Model)
	for _, tool in character:GetChildren() do
		self:bindTool(tool)
	end
	character.ChildAdded:Connect(function(tool)
		self:bindTool(tool)
	end)
end

-- LifeCycle
function WeaponController:KnitInit()
	self.WeaponService = knit.GetService("WeaponService")
	self.DataController = knit.GetController("DataController")
	self.ButtonsController = knit.GetController("ButtonsController")
	self.NotificationController = knit.GetController("NotificationController")
	self.MonetizationController = knit.GetController("MonetizationController")
	self.CharacterMovesController = knit.GetController("CharacterMovesController")
end

function WeaponController:KnitStart()
	player.CharacterAdded:Connect(function(character)
		self:watchCharacter(character)
	end)
	self.WeaponService.WeaponGiven:Connect(function(weaponName: string)
		self.NotificationController:Push({
			Message = `You got the {weaponName}!`,
			Color = Color3.new(1, 1, 1),
			Sound = SoundService.src.Sfx.NotificationSounds.Accept,
		})
	end)
	if player.Character then
		self:watchCharacter(player.Character)
	end

	task.spawn(function()
		self:buildCards()
		self:refreshCards()
		for _, key in { "OwnedWeapons", "EquippedWeapon" } do
			self.DataController:GetValueChangedSignal(key):Connect(function()
				self:refreshCards()
			end)
		end
	end)
end

return WeaponController
