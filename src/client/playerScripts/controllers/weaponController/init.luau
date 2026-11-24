-- Roblox Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)
local PvpArea = require(ReplicatedStorage.src.utility.pvpArea)
local ViewportFraming = require(ReplicatedStorage.src.utility.viewportFraming)
local TypeCheck = require(ReplicatedStorage.src.utility.TypeCheck)

-- Config
local notificationConfig = require(ReplicatedStorage.src.GameConfiguration.General.notificationConfig)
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
	local black, shade = Color3.new(0, 0, 0), weaponsConfig.CardShade
	if rarity == "Exclusive" then -- the rainbow, darkened halfway between the top and bottom shade
		local keypoints = {}
		for _, keypoint in weaponsConfig.Rainbow.Colors.Keypoints do
			local darkened = keypoint.Value:Lerp(black, (shade.Top + shade.Bottom) / 2)
			table.insert(keypoints, ColorSequenceKeypoint.new(keypoint.Time, darkened))
		end
		return ColorSequence.new(keypoints)
	end
	local color = rarityColors[rarity] or rarityColors.Common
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
	ComboStep = 0, -- the last move of the combo they did (weaponsConfig Combo)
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
	-- Never for one they own, or one that's free to them right now.
	if self:owns(weaponId) then
		self:Equip(weaponId)
		return
	elseif self.TutorialController:IsFree(`Weapon:{weaponId}`) then
		self:Buy(weaponId)
		return
	end
	if weapon.ProductId == 0 then
		self.NotificationController:Push(notificationConfig.Make(`Weapon {notificationConfig.Highlight("Coming Soon")}!`, "Generic"))
		return
	end
	self.MonetizationController:promptPurchase("Product", weapon.ProductId, "WeaponStand")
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
		card.BuyCash.Label.Text = `${NumberShortner(weapon.Price or 0)}`
		-- Owned weapons get one wide Equip button where the two buy buttons were.
		card.Action.Size = UDim2.new(
			card.BuyRobux.Position.X.Scale + card.BuyRobux.Size.X.Scale - card.Action.Position.X.Scale,
			0,
			card.Action.Size.Y.Scale,
			0
		)
		if weapon.Exclusive then
			self:makeExclusive(card)
		end
		card.Parent = list

		self.Cards[weapon.Id] = {
			Card = card,
			Green = { Gradient = card.Action.Gradient.Color, Depth = card.Action.Depth3D.BackgroundColor3 },
		}
		self:loadRobuxPrice(card, weapon)
	end
	self:fitCards(list, template)

	-- Linked once the button system is listening.
	player:WaitForChild("ClientReady")
	for weaponId, entry in self.Cards do
		local card = entry.Card
		if card:FindFirstChild("BuyCash") then -- exclusives have none
			self:setupButton(card.BuyCash, "BuyWeaponCash", weaponId)
		end
		self:setupButton(card.BuyRobux, "BuyWeaponRobux", weaponId)
		self:setupButton(card.Action, "EquipWeapon", weaponId)
	end
end

-- Robux only: the Robux button takes the cash button's place too, and the card background and rarity text are
-- a turning rainbow.
function WeaponController:makeExclusive(card: Frame)
	card.BuyCash:Destroy()
	local right = card.BuyRobux.Position.X.Scale + card.BuyRobux.Size.X.Scale
	card.BuyRobux.Position = UDim2.fromScale(card.Action.Position.X.Scale, card.BuyRobux.Position.Y.Scale)
	card.BuyRobux.Size = UDim2.fromScale(right - card.Action.Position.X.Scale, card.BuyRobux.Size.Y.Scale)

	card.Rarity.TextColor3 = Color3.new(1, 1, 1) -- the gradient colours it
	local textGradient = card.Rarity:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	textGradient.Color = weaponsConfig.Rainbow.Colors
	textGradient.Parent = card.Rarity

	local gradients = { card.Gradient, textGradient }
	RunService.Heartbeat:Connect(function()
		if not card.Parent then
			return
		end
		local rotation = (os.clock() * weaponsConfig.Rainbow.Spin) % 360
		for _, gradient in gradients do
			gradient.Rotation = rotation
		end
	end)
end

-- AutomaticCanvasSize miscounts scale-sized cards and gaps, cutting off the last card, so they're sized in
-- pixels from the list's width (keeping the template's proportions) and redone whenever that changes.
function WeaponController:fitCards(list: ScrollingFrame, template: Frame)
	local layout = list:FindFirstChildOfClass("UIListLayout")
	local cardWidth = template.Size.X.Scale
	local gap = layout.Padding.Scale
	local function fit()
		local width = list.AbsoluteWindowSize.X
		layout.Padding = UDim.new(0, math.floor(gap * width))
		for _, entry in self.Cards do
			local size = entry.Card.Size
			entry.Card.Size = UDim2.new(0, math.floor(cardWidth * width), size.Y.Scale, size.Y.Offset)
		end
	end
	list:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(fit)
	fit()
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
	viewport.Ambient = self.Config.CardPreview.Ambient
	viewport.LightColor = self.Config.CardPreview.LightColor
	local model = template:Clone()
	for _, mesh in model:GetDescendants() do
		if mesh:IsA("SpecialMesh") then
			mesh.VertexColor *= self.Config.CardPreview.MeshBoost
		end
	end
	model.Parent = viewport
	art.Visible = false
	viewport.Parent = card

	local camera = ViewportFraming.Frame(viewport, model, self.Config.CardPreview)
	-- Lit from over the camera's shoulder, so the side you see is never the dark side.
	local over = self.Config.CardPreview.LightFromAbove
	viewport.LightDirection = (camera.CFrame.LookVector - camera.CFrame.UpVector * over).Unit
	self:outlinePreview(viewport, model, camera)
end

-- ViewportFrames can't take a UIStroke, so the outline is copies of the view tinted the outline colour, nudged
-- a few pixels round it in every direction and drawn just behind it.
function WeaponController:outlinePreview(viewport: ViewportFrame, model: Model, camera: Camera)
	local outline = self.Config.CardPreview.Outline
	viewport.ZIndex += 1
	for index = 0, 7 do
		local angle = index / 8 * math.pi * 2
		local copy = viewport:Clone()
		copy.Name = "PreviewOutline"
		copy.ZIndex = viewport.ZIndex - 1
		copy.ImageColor3 = outline.Color
		copy.Ambient = Color3.new(1, 1, 1)
		copy.LightColor = Color3.new(1, 1, 1)
		copy.Position = viewport.Position
			+ UDim2.fromOffset(math.cos(angle) * outline.Thickness, math.sin(angle) * outline.Thickness)
		copy:ClearAllChildren()
		model:Clone().Parent = copy
		local copyCamera = camera:Clone()
		copyCamera.Parent = copy
		copy.CurrentCamera = copyCamera
		copy.Parent = viewport.Parent
	end
end

-- Roblox's live price, or the config's DisplayPrice while there's no product.
function WeaponController:loadRobuxPrice(card: Frame, weapon)
	local function show()
		local price = self.MonetizationController:PriceText("Product", weapon.ProductId, weapon.DisplayPrice)
		card.BuyRobux.Label.Text = `{robuxGlyph} {price}`
	end
	self.MonetizationController.PriceChanged:Connect(show)
	show()
end

-- Not owned: cash and Robux buttons. Owned: one wide green Equip button, a red "Equipped" on the one in hand
-- (it does nothing: you always hold a weapon).
function WeaponController:refreshCards()
	local equipped = self.DataController:GetValue("EquippedWeapon")
	for weaponId, entry in self.Cards do
		local card = entry.Card
		local owned = self:owns(weaponId)
		if card:FindFirstChild("BuyCash") then
			card.BuyCash.Visible = not owned
		end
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

-- The nearest living boss whose body (as it is on your screen) is within the weapon's reach, along the ground
-- (zonesConfig.DistanceToBoss; WeaponService checks it again), if any.
function WeaponController:findTarget(range: number): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end

	local reach = math.min(range, zonesConfig.AttackPadding)
	local nearest, nearestDistance = nil, math.huge
	for _, boss in CollectionService:GetTagged("Boss") do
		if boss:IsA("Model") and boss.Parent and not boss:GetAttribute("Dead") then
			local distance = zonesConfig.DistanceToBoss(boss, boss:GetPivot(), root.Position)
			if distance <= reach and distance < nearestDistance then
				nearest, nearestDistance = boss, distance
			end
		end
	end
	return nearest
end

-- Starts a swing: the hit lands when it strikes (weaponsConfig HitTime).
function WeaponController:swing(tool: Tool)
	local now = os.clock()
	if now - self.LastSwing < (tool:GetAttribute("Cooldown") or 0.5) then
		return
	end
	local weapon = self.Config.Get(tool:GetAttribute("WeaponId"))
	-- Soon after the last one, it's the next move of its combo.
	local step = if weapon then self.Config.NextStep(weapon, self.ComboStep, now - self.LastSwing) else 1
	self.LastSwing = now
	self.ComboStep = step

	self:playSwing(tool, step)

	local hitAt = if weapon then self.Config.HitTime(weapon, step) else 0
	local lead = math.clamp(player:GetNetworkPing(), 0, self.Config.Strike.MaxLead)
	local character = player.Character
	task.delay(math.max(hitAt - lead, 0), function()
		-- Only if they are still alive and swinging that weapon when it comes down.
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player.Character == character and tool.Parent == character and humanoid and humanoid.Health > 0 then
			self:strike(tool)
		end
	end)
end

-- The weapon comes down: it hits whatever is in reach now, not what was there at the click.
function WeaponController:strike(tool: Tool)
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
function WeaponController:playSwing(tool: Tool, step: number)
	local weapon = self.Config.Get(tool:GetAttribute("WeaponId"))
	if not weapon then
		return
	end
	self.CharacterMovesController:PlaySwing(player.Character, weapon.Id, step)
	self.WeaponService:Swing(step)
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
	self.TutorialController = knit.GetController("TutorialController")
end

function WeaponController:KnitStart()
	player.CharacterAdded:Connect(function(character)
		self:watchCharacter(character)
	end)
	self.WeaponService.WeaponGiven:Connect(function(weaponName: string)
		self.NotificationController:Push(notificationConfig.Make(`Got {notificationConfig.Good(weaponName)}!`, "Accept"))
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
