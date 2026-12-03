--[[
	Everything sold in the Shop panel, in the order it shows (and the boosts sold elsewhere).
	ProductId / PassId: the Developer Product / Game Pass on Roblox. 0 = not set up yet: the button shows DisplayPrice
	and says "coming soon". Set up, it shows Roblox's live price (DisplayPrice is then only for CashEquivalent).
	Grant: what the buyer receives (ShopService pays it out).
	A new ProductId / PassId also needs its line in monetizationService.productIds / passIds (ServerStorage).
]]
-- Config
local mysteryEggsConfig = require(script.Parent.Parent.Gameplay.mysteryEggsConfig)

local ShopConfig = {}

-- The limited lava pack's egg (first in the shop): the Dullahan Egg (Assets.Eggs.Normal.DullahanEgg). Its animals
-- drop from no zone, so the shop is the only way to get them. It's a mystery egg: its odds and pity are set in
-- mysteryEggsConfig.Packs.Lava (shown on the card's previews in that order).
local lava = mysteryEggsConfig.Packs.Lava
ShopConfig.DullahanEgg = {
	EggId = lava.ModelAnimal, -- the card's egg picture: the Dullahan's egg
	Odds = lava.Odds,
}

-- Twinkles floating up around the egg on its card (Offer.EggSparkles, made in Studio) while the shop is open.
-- Rate: new ones a second. Life: seconds each lives. Rise: how far up it drifts (share of the area's height).
-- Size: its size as a share of the area's width. Colors: picked at random.
ShopConfig.EggSparkles = {
	Image = "rbxassetid://116228531044653",
	Rate = 6,
	Life = NumberRange.new(0.9, 1.6),
	Rise = NumberRange.new(0.12, 0.3),
	Size = NumberRange.new(0.1, 0.2),
	Colors = { Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 180, 60), Color3.fromRGB(255, 255, 255) },
}

-- The egg on its card floats while the shop is open: up and down Height (share of the card's height) every Period
-- seconds, its shadow shrinking as it rises; and every ShakeEvery seconds it wobbles side to side (ShakeAngle
-- degrees, Shakes times, over ShakeTime seconds) like it's about to hatch.
ShopConfig.EggFloat = {
	Height = 0.035,
	Period = 2.6,
	ShakeEvery = NumberRange.new(3, 6),
	ShakeAngle = 9,
	Shakes = 4,
	ShakeTime = 0.55,
}

-- The big white twinkles at the egg's corners (Offer.BigSparkles, made in Studio): each pulses between MinScale and
-- full size every Period seconds, turning Spin degrees and fading to MinAlpha at its smallest, out of step with the
-- others.
ShopConfig.BigSparkles = {
	Period = 1.8,
	MinScale = 0.45,
	Spin = 30,
	MinAlpha = 0.6,
}

-- The animal pictures on the card sway gently side to side (Angle degrees, Speed radians a second), out of step.
ShopConfig.SlotIconWobble = {
	Angle = 4,
	Speed = 2.2,
}

-- Hovering (or tapping, on mobile) an animal on the egg's card: just its model pops up Scale times bigger and Lift
-- up (share of its slot's height), and the card's Tooltip (made in Studio) shows its name, rarity and $/s above the
-- slot. A tap's tooltip stays TapTime seconds.
ShopConfig.EggSlotHover = {
	Scale = 1.35,
	Lift = 0.08,
	Time = 0.15,
	TapTime = 2.5,
	-- Clicking (or tapping) one, just for fun: it squashes down to PressSquash of its popped size over PressTime
	-- seconds and springs back over ReleaseTime, with the UI click (SoundService.src.Sfx.UI.Click).
	PressSquash = 0.8,
	PressTime = 0.07,
	ReleaseTime = 0.3,
	CursorGap = 14, -- pixels the tooltip sits below and left of the mouse cursor (taps put it beside the slot)
}

-- Click again to buy: tapping any shop card with a single price button (Cash, Fruits and Health tiles, the passes, the
-- Starter Pack) anywhere but that button lights the card up (its
-- outline turns HighlightColor, HighlightThickness times thicker) and pops the "CLICK AGAIN TO BUY!" badge
-- (Panels.Shop.ClickAgain, made in Studio) just above where you tapped (its pointer's tip BadgeGap above it), BadgeSize of a small
-- tile big (width, height), popping in over PopTime and out again. Tapping that tile again (the badge is a Frame, so
-- taps go through it) within Timeout seconds buys it; the price button always buys straight away. Scrolling or closing
-- the shop cancels it.
-- A tap is a press and release under TapTime seconds that moved under TapMove pixels (so scrolling doesn't count).
ShopConfig.ClickAgain = {
	Skip = { "Eggs" }, -- cards left out (any card with more than one price button is left out anyway)
	SizeTile = "Cash1", -- the small tile BadgeSize is a share of
	Timeout = 3,
	HighlightColor = Color3.fromRGB(255, 216, 74),
	HighlightThickness = 2.5,
	BadgeSize = Vector2.new(1.6, 0.2),
	BadgeGap = 0.08, -- between the pointer's tip and the cursor, as a share of the badge's height (scales with the screen)
	PopTime = 0.2,
	TapTime = 0.5,
	TapMove = 12,
}

--[[
	MONETIZATION
	The shop is built to sell to kids (~9) on mobile: cheap impulse entry points (19), a clear POPULAR middle tier
	(149) and a BEST VALUE top tier (799) where each step up gives more per Robux; offers that scale with the
	player so they're always worth buying; one-time and limited offers for urgency; and passes for big spenders.
	Every claim on a card has to be true: SAVE never rounds up, no made-up "was" prices, real odds on random items.
]]

-- The Lava (Dullahan) Egg: LIMITED, the only way to get its animals. Bigger bundles save more. Every PityAt hatches
-- without an Amphiptere or better guarantees one. The card and its Odds Info show the player's true odds for their
-- next egg (ShopConfig.EggOdds). The SAVE tags come from the live prices (LiveSave).
ShopConfig.Eggs = {
	{ Id = "SecretEgg1", Label = "1 Egg", ProductId = 3734146186, DisplayPrice = 79, Grant = { Type = "ShopEgg", Pack = "Lava", Amount = 1 } },
	{ Id = "SecretEgg3", Label = "3 Eggs", ProductId = 3734146255, DisplayPrice = 199, Grant = { Type = "ShopEgg", Pack = "Lava", Amount = 3 } },
	{ Id = "SecretEgg10", Label = "10 Eggs", ProductId = 3734146267, DisplayPrice = 599, Grant = { Type = "ShopEgg", Pack = "Lava", Amount = 10 } },
	{ Id = "SecretEgg30", Label = "30 Eggs", ProductId = 3734146283, DisplayPrice = 1499, Grant = { Type = "ShopEgg", Pack = "Lava", Amount = 30 } },
}
ShopConfig.EggPity = lava.Pity

-- One-time offers. The Starter Pack shows for each player's first WindowHours of play, then is gone for good (and
-- once bought, never shows again): "ONE TIME!" + a countdown on its card.
ShopConfig.Packs = {
	{
		Id = "StarterPack",
		Name = "Starter Pack",
		ProductId = 3734146295,
		DisplayPrice = 49,
		OneTime = true, -- granted once: bought again (a second device, a stale prompt), it pays CashEquivalent instead
		WindowHours = 72,
		-- Balanced to make the first hour feel great without skipping zones: $1M (an early tree or plot upgrade
		-- straight away); a Gold Turtle earns ~$5.4K/s, about 3x the best Zone 1 animal, strong through Zones 1-2 and
		-- ordinary by 3-4; the Shovel (weapon 4, normally $400K) kills the first bosses fast; the permanent x2 Fruits (Fruit Boost level 1).
		Grant = {
			Type = "Bundle",
			Items = {
				{ Type = "Cash", Amount = 1_000_000 },
				{ Type = "Animal", Animal = "Turtle", Mutation = "Gold" },
				{ Type = "Weapon", Weapon = "Shovel" },
				{ Type = "FruitBoostLevel", Level = 1 }, -- the permanent x2 Fruits (treesConfig.FruitBoost)
			},
		},
	},
}

-- Game passes: owning one sets the player attribute named after its Id (ShopService), which the system it boosts
-- reads (ShopConfig.PassMultiplier). x2 Money is the headline pass, so it's priced highest of the boosts.
ShopConfig.Passes = {
	-- x2 Growth: eggs grow GrowthMultiplier times faster (eggsConfig.GrowTimeFor).
	{ Id = "DoubleGrowth", Name = "x2 Growth", PassId = 2091839067, DisplayPrice = 199, GrowthMultiplier = 2 },
	-- x2 Money: animals earn MoneyMultiplier times as much (AnimalService:GetCashPerSecond).
	{ Id = "DoubleMoney", Name = "x2 Money", PassId = 2093621060, DisplayPrice = 399, MoneyMultiplier = 2 },
	-- Fast Pick: holding Pick Up on a boss egg takes PickupTime seconds instead of carryConfig.PickupTime (2).
	{ Id = "FastPick", Name = "Fast Pick", PassId = 2092793177, DisplayPrice = 149, PickupTime = 0.5 },
}

-- A pass's boost for this player: its field if they own it (the attribute ShopService sets), else 1.
function ShopConfig.PassMultiplier(player: Player?, passId: string, field: string): number
	local pass = ShopConfig.Offers and ShopConfig.Offers[passId]
	if not player or not pass or player:GetAttribute(passId) ~= true then
		return 1
	end
	return pass[field] or 1
end

-- Every pass that boosts cash (x2 Money).
function ShopConfig.CashMultiplier(player: Player?): number
	return ShopConfig.PassMultiplier(player, "DoubleMoney", "MoneyMultiplier")
end

-- Packs that SCALE with the player, so every tier is worth buying from day one to the endgame: Cash is Minutes of
-- their income ($/s), Fruits Minutes of their tree's rate, Health a Share of their upgraded health added for good. Min
-- keeps the cheapest worth it for brand-new players. Tiers: 19 (impulse), 59, 149 POPULAR, 349, 799 BEST VALUE.
local tierPrices = { 19, 59, 149, 349, 799 } -- the Robux prices set on the Creator Dashboard (regional pricing off)
local tierMinutes = { 10, 60, 180, 480, 1440 } -- 10 min, 1 hr, 3 hr, 8 hr, a whole day
local function tiers(prefix: string, grantType: string, productIds: { number }, mins: { number }, extra)
	local list = {}
	for index, price in tierPrices do
		local grant = { Type = grantType, Min = mins[index] }
		if extra then
			grant.Share = extra[index]
		else
			grant.Minutes = tierMinutes[index]
		end
		table.insert(list, {
			Id = `{prefix}{index}`,
			ProductId = productIds[index],
			DisplayPrice = price,
			Tag = if index == 3 then "POPULAR!" elseif index == 5 then "BEST VALUE!" else nil,
			Grant = grant,
		})
	end
	return list
end
-- Product ids (Cash/Fruits/Health Pack 1-5 on the Creator Dashboard), then each tier's Min.
ShopConfig.Cash = tiers(
	"Cash",
	"Cash",
	{ 3734139491, 3734139641, 3734139655, 3734139848, 3734139683 },
	{ 2_500, 20_000, 75_000, 250_000, 1_000_000 }
)
ShopConfig.Fruits = tiers(
	"Fruits",
	"Fruits",
	{ 3734139695, 3734139703, 3734139711, 3734139722, 3734139730 },
	{ 500, 3_000, 10_000, 30_000, 100_000 }
)
-- Health: Share of the health from their Health upgrades, added permanently (saved as BonusHealth). NEVER of their
-- max health: that includes earlier packs, so they'd compound and a stack of small packs would beat the big one.
-- Bigger tiers give more per Robux (+60% / +75% / +90% / +110%), like Cash and Fruits.
ShopConfig.Health = tiers(
	"Health",
	"Health",
	{ 3734139744, 3734139756, 3734139767, 3734139779, 3734139792 },
	{ 100, 500, 1_500, 4_000, 10_000 },
	{ 0.1, 0.5, 1.4, 3.5, 9 }
)

-- What a scaling grant gives this player right now (the same sum on the server, which pays it, and the client,
-- which shows it on the tile). cashPerSecond / fruitsPerSecond are the player's current figures; baseHealth is the
-- health from their Health upgrades alone (no bought bonus).
function ShopConfig.ScaledAmount(grant, cashPerSecond: number, fruitsPerSecond: number, baseHealth: number): number
	if typeof(grant.Amount) == "number" then
		return grant.Amount
	end
	local amount = 0
	if grant.Type == "Cash" then
		amount = cashPerSecond * (grant.Minutes or 0) * 60
	elseif grant.Type == "Fruits" then
		amount = fruitsPerSecond * (grant.Minutes or 0) * 60
	elseif grant.Type == "Health" then
		amount = baseHealth * (grant.Share or 0)
	end
	return math.floor(math.max(amount, grant.Min or 0))
end

-- Paid random items (the Lava Eggs). Roblox's rules (create.roblox.com/docs/production/monetization/paid-random-items):
-- players PolicyService restricts mustn't buy them (their card's hidden until we know they can), and every outcome's
-- odds show before buying (the card's ODDS INFO, EggOddsController).
ShopConfig.RandomItems = {
	Retry = 10, -- seconds between tries of PolicyService's check, if it fails
	Wait = 30, -- seconds a receipt waits for that check before leaving it for next time
}

-- The odds (0-1) of each Lava Egg animal, in the card's order, for someone who's opened misses eggs in a row
-- without a Lucky one: the server rolls with these and the card shows them, so they can't differ.
function ShopConfig.EggOdds(misses: number): { { Animal: string, Chance: number } }
	return mysteryEggsConfig.Odds("Lava", misses)
end

-- What a purchase that can't be granted pays instead (a repeat one-time pack, eggs for someone restricted). Roblox
-- doesn't refund a receipt we refuse, so it's cash: the nearest pack's, in proportion to what they paid.
function ShopConfig.CashEquivalent(price: number)
	local pack = ShopConfig.Cash[#ShopConfig.Cash]
	for _, tier in ShopConfig.Cash do
		if tier.DisplayPrice >= price then
			pack = tier
			break
		end
	end
	local share = price / pack.DisplayPrice
	return { Type = "Cash", Minutes = pack.Grant.Minutes * share, Min = pack.Grant.Min * share }
end

-- Timed boosts sold outside the shop grid (HUD buttons, the egg frame, Welcome Back): cheap impulse buys.
ShopConfig.Boosts = {
	-- x2 Cash for Seconds (stacks with passes; buying again adds time). Sold from the HUD.
	{ Id = "CashBoost", Name = "x2 Cash (15 min)", ProductId = 0, DisplayPrice = 39, Grant = { Type = "CashBoost", Seconds = 15 * 60 } },
}
-- The x2 Cash boost's multiplier while it runs (CashBoostUntil, saved; ticks down while away, like x2 Fruits).
ShopConfig.CashBoostMultiplier = 2

-- Every product and pass by Id.
ShopConfig.Offers = {}
for _, section in { ShopConfig.Eggs, ShopConfig.Packs, ShopConfig.Passes, ShopConfig.Health, ShopConfig.Fruits, ShopConfig.Cash, ShopConfig.Boosts } do
	for _, offer in section do
		ShopConfig.Offers[offer.Id] = offer
	end
end

-- The shop's tags, from the prices on Roblox before anyone's discount (priceOf(offer)), rounded down so they're never
-- overstated. nil until those prices load.
-- "SAVE X%": an egg bundle against buying singles.
function ShopConfig.LiveSave(offer, priceOf: (any) -> number?): number?
	local single = ShopConfig.Eggs[1]
	if offer == single or not table.find(ShopConfig.Eggs, offer) then
		return nil
	end
	local price, singlePrice = priceOf(offer), priceOf(single)
	if not price or not singlePrice or singlePrice <= 0 then
		return nil
	end
	local save = math.floor((1 - price / (singlePrice * offer.Grant.Amount / single.Grant.Amount)) * 100 + 1e-6)
	return if save > 0 then save else nil
end

-- "+X% MORE": how much more per Robux than its row's cheapest, to 5% (the Min floors only make it bigger).
function ShopConfig.LiveBonus(offer, priceOf: (any) -> number?): number?
	for _, list in { ShopConfig.Cash, ShopConfig.Fruits, ShopConfig.Health } do
		local first = list[1]
		if offer == first or not table.find(list, offer) then
			continue
		end
		local price, firstPrice = priceOf(offer), priceOf(first)
		if not price or not firstPrice or price <= 0 or firstPrice <= 0 then
			return nil
		end
		local gives = (offer.Grant.Minutes or offer.Grant.Share) / (first.Grant.Minutes or first.Grant.Share)
		local bonus = math.floor(((gives * firstPrice / price) - 1) * 20 + 1e-6) * 5
		return if bonus > 0 then bonus else nil
	end
	return nil
end

return ShopConfig
