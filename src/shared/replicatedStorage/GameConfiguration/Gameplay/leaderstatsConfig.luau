local LeaderstatsConfig = {}

-- What the player list shows, in order: a data key (a number in the player's data), or { Name, Attribute } for a
-- number the server keeps as a player attribute (Health: their real max health, upgrades + Health packs; the
-- saved "Health" key is never updated).
LeaderstatsConfig.ValuesToDisplay = {
	"Cash",
	{ Name = "Health", Attribute = "MaxHealth" },
}

return LeaderstatsConfig
