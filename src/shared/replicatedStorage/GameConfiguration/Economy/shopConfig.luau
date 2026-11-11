--[[
	Everything sold in the Shop panel, in the order it shows.
	ProductId / PassId: create the Developer Product / Game Pass in the Creator Dashboard and paste its id here.
	0 = not set up yet: the button shows DisplayPrice and buying is disabled.
	Grant: what the buyer receives. Only Cash is granted today; the other types need their game systems first
	(ShopService warns at startup for any product that has an id but nothing to grant it).
]]
local ShopConfig = {}

ShopConfig.Eggs = {
	{ Id = "SecretEgg1", Label = "Buy 1", ProductId = 0, DisplayPrice = 79, Grant = { Type = "Egg", Egg = "Secret", Amount = 1 } },
	{ Id = "SecretEgg3", Label = "Buy 3", ProductId = 0, DisplayPrice = 189, Grant = { Type = "Egg", Egg = "Secret", Amount = 3 } },
	{ Id = "SecretEgg10", Label = "Buy 10", ProductId = 0, DisplayPrice = 599, Grant = { Type = "Egg", Egg = "Secret", Amount = 10 } },
}

ShopConfig.Packs = {
	{
		Id = "StarterPack",
		Name = "Starter Pack",
		ProductId = 0,
		DisplayPrice = 29,
		Grant = {
			Type = "Bundle",
			Items = {
				{ Type = "Cash", Amount = 50_000 },
				{ Type = "Animal", Animal = "Kitsune" }, -- an animalsConfig id (not granted yet, like the others)
				{ Type = "Health", Amount = 2_000 },
			},
		},
	},
	{
		Id = "MasterPack",
		Name = "Master Pack",
		ProductId = 0,
		DisplayPrice = 149,
		Grant = {
			Type = "Bundle",
			Items = {
				{ Type = "Weapon", Weapon = "Axe" },
				{ Type = "Health", Amount = 18_000 },
			},
		},
	},
}

ShopConfig.Passes = {
	{ Id = "FastPick", Name = "Fast Pick", PassId = 0, DisplayPrice = 799, PickUpTime = { From = 3, To = 1 } },
}

ShopConfig.Health = {
	{ Id = "Health1", ProductId = 0, DisplayPrice = 19, Grant = { Type = "Health", Amount = 2_000 } },
	{ Id = "Health2", ProductId = 0, DisplayPrice = 89, Grant = { Type = "Health", Amount = 10_000 } },
	{ Id = "Health3", ProductId = 0, DisplayPrice = 229, Grant = { Type = "Health", Amount = 100_000 } },
	{ Id = "Health4", ProductId = 0, DisplayPrice = 429, Grant = { Type = "Health", Amount = 1_000_000 } },
	{ Id = "Health5", ProductId = 0, DisplayPrice = 729, Grant = { Type = "Health", Amount = 10_000_000 } },
}

ShopConfig.Cash = {
	{ Id = "Cash1", ProductId = 0, DisplayPrice = 19, Grant = { Type = "Cash", Amount = 25_000 } },
	{ Id = "Cash2", ProductId = 0, DisplayPrice = 89, Grant = { Type = "Cash", Amount = 1_000_000 } },
	{ Id = "Cash3", ProductId = 0, DisplayPrice = 229, Grant = { Type = "Cash", Amount = 50_000_000 } },
	{ Id = "Cash4", ProductId = 0, DisplayPrice = 429, Grant = { Type = "Cash", Amount = 1_000_000_000 } },
	{ Id = "Cash5", ProductId = 0, DisplayPrice = 659, Grant = { Type = "Cash", Amount = 20_000_000_000 } },
}

-- Every product and pass by Id.
ShopConfig.Offers = {}
for _, section in { ShopConfig.Eggs, ShopConfig.Packs, ShopConfig.Passes, ShopConfig.Health, ShopConfig.Cash } do
	for _, offer in section do
		ShopConfig.Offers[offer.Id] = offer
	end
end

return ShopConfig
