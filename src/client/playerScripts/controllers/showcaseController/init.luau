-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Packages
local knit = require(ReplicatedStorage.src.Packages.knit)

-- Config
local showcaseConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.showcaseConfig)
local weaponsConfig = require(ReplicatedStorage.src.GameConfiguration.Gameplay.weaponsConfig)

-- Essentials
local robuxGlyph = utf8.char(0xE002)

-- Helper Functions
-- 9999999 -> "9,999,999"
local function withCommas(number: number): string
	local text = tostring(math.floor(number))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

-- The colour at `alpha` (0-1) along the rainbow, blending its last colour back into its first so it loops.
local function rainbowAt(alpha: number): Color3
	local keypoints = weaponsConfig.Rainbow.Colors.Keypoints
	local count = #keypoints
	local position = (alpha % 1) * count
	local index = math.floor(position)
	local from = keypoints[index + 1].Value
	local to = keypoints[(index + 1) % count + 1].Value
	return from:Lerp(to, position - index)
end

-->
-- Showcase pads (showcaseConfig): a weapon floating over a glowing pad, its price, name and damage on a sign, and
-- a prompt to buy it (or equip it once owned). The floating weapon, rays and rainbow are animated here, on each
-- player's own screen.
local ShowcaseController = knit.CreateController({
	Name = "ShowcaseController",
	Config = showcaseConfig,
	Pads = {}, -- { Weapon, Item, Offset, Display, Sunrays, SunraysTransparency, Rainbow, Prompt }
})

-- Private Methods
function ShowcaseController:setup(showcase)
	local weapon = weaponsConfig.Get(showcase.Weapon)
	assert(weapon, `[ShowcaseController] No weapon {showcase.Weapon}`)
	local pad = workspace:WaitForChild("Showcases"):WaitForChild(showcase.Pad)
	local display, rays, sign = pad:WaitForChild("Display"), pad:WaitForChild("Rays"), pad:WaitForChild("Sign")

	local info = sign:WaitForChild("Info")
	info.WeaponName.Text = weapon.Name
	info.DamageRow.Damage.Text = withCommas(weapon.Damage)
	local rainbow = info.DamageRow.Damage.Rainbow
	rainbow.Color = weaponsConfig.Rainbow.Colors
	self:setPrice(info.Price, weapon)

	-- A copy of the weapon to float there (WeaponService publishes them for clients).
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("WeaponPreviews"):WaitForChild(weapon.Id)
	local item = template:Clone()
	item:ScaleTo(item:GetScale() * showcase.Scale)
	local middle = item:GetBoundingBox()
	item.Parent = pad

	local sunrays = rays:WaitForChild("Sunrays"):WaitForChild("Rays")

	local prompt = display:WaitForChild("Buy")
	prompt.ObjectText = weapon.Name
	prompt.Triggered:Connect(function()
		local weaponController = self.WeaponController
		if weaponController:owns(weapon.Id) then
			weaponController:Equip(weapon.Id)
		elseif weapon.Exclusive then
			weaponController:BuyWithRobux(weapon.Id)
		else
			weaponController:Buy(weapon.Id)
		end
	end)

	table.insert(self.Pads, {
		Weapon = weapon,
		Item = item,
		Offset = item:GetPivot():ToObjectSpace(middle), -- from its pivot to its middle, which is what floats
		Display = display.CFrame,
		Sunrays = sunrays,
		SunraysTransparency = sunrays.ImageTransparency,
		Rainbow = rainbow,
		Prompt = prompt,
	})
end

-- Exclusives show their Robux price (the real one once the product's set up), the rest their cash price.
function ShowcaseController:setPrice(label: TextLabel, weapon)
	if not weapon.Exclusive then
		label.Text = `${withCommas(weapon.Price)}`
		return
	end
	label.Text = `{robuxGlyph} {withCommas(weapon.DisplayPrice)}`
	if weapon.ProductId == 0 then
		return
	end
	task.spawn(function()
		local product = self.MonetizationController:getMonetizationItemInfo("Product", weapon.ProductId)
		if product and product.PriceInRobux then
			label.Text = `{robuxGlyph} {withCommas(product.PriceInRobux)}`
		end
	end)
end

function ShowcaseController:refreshPrompts()
	local prompts = self.Config.Prompt
	local equipped = self.DataController:GetValue("EquippedWeapon")
	for _, entry in self.Pads do
		local id = entry.Weapon.Id
		entry.Prompt.ActionText = if not self.WeaponController:owns(id)
			then prompts.Buy
			elseif equipped == id then prompts.Equipped
			else prompts.Equip
	end
end

function ShowcaseController:animate()
	local float, raysConfig, sign = self.Config.Float, self.Config.Rays, self.Config.Sign
	local t = os.clock()
	local bob = math.sin(t / float.BobTime * math.pi * 2) * float.BobHeight
	local spin = math.rad(t * float.Spin)
	local rayTurn = (t * raysConfig.Spin) % 360
	local pulse = math.sin(t / raysConfig.PulseTime * math.pi * 2) * raysConfig.Pulse
	local scroll = math.sin(t * sign.RainbowScroll * math.pi * 2) * 0.5
	local rayColor = if raysConfig.RainbowTime > 0 then rainbowAt(t / raysConfig.RainbowTime) else nil

	for _, entry in self.Pads do
		local middle = entry.Display * CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0) * CFrame.Angles(0, 0, math.rad(float.Tilt))
		entry.Item:PivotTo(middle * entry.Offset:Inverse())
		entry.Sunrays.Rotation = rayTurn
		entry.Sunrays.ImageTransparency = math.clamp(entry.SunraysTransparency - pulse, 0, 1)
		if rayColor then
			entry.Sunrays.ImageColor3 = rayColor
		end
		entry.Rainbow.Offset = Vector2.new(scroll, 0)
	end
end

function ShowcaseController:KnitInit()
	self.DataController = knit.GetController("DataController")
	self.WeaponController = knit.GetController("WeaponController")
	self.MonetizationController = knit.GetController("MonetizationController")
end

function ShowcaseController:KnitStart()
	task.spawn(function()
		for _, showcase in self.Config.Showcases do
			self:setup(showcase)
		end
		self:refreshPrompts()
		for _, key in { "OwnedWeapons", "EquippedWeapon" } do
			self.DataController:GetValueChangedSignal(key):Connect(function()
				self:refreshPrompts()
			end)
		end
		RunService.RenderStepped:Connect(function()
			self:animate()
		end)
	end)
end

return ShowcaseController
