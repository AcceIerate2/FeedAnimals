local PanelAnimationConfig = {}

--[[
	How the pieces of a panel enter when it opens (userInterface/setup/panelAnimations, the same system as
	EscapeRisingLavaForAnimals): each piece pops in one after another, top to bottom, left to right.
	Duration: seconds each piece takes to settle (Back easing, so it overshoots a little).
	Drop: fraction of the panel's height a piece falls from.
	Tilt: max random degrees a piece starts rotated by.
	StartScale: size a piece starts at (1 = full size).
	Stagger / MaxStagger: delay between pieces, capped so big panels never drag on.
]]
PanelAnimationConfig.Styles = {
	Lego = { Duration = 0.42, Drop = 0.12, Tilt = 7, StartScale = 1, Stagger = 0.025, MaxStagger = 0.6 },
	Pop = { Duration = 0.22, Drop = 0.02, Tilt = 0, StartScale = 0.6, Stagger = 0.015, MaxStagger = 0.2 },
	Big = { Duration = 0.3, Drop = 0, Tilt = 10, StartScale = 0.2, Stagger = 0.025, MaxStagger = 0.25 },
}

--[[
	Style: one of the Styles above.
	Sound: optional name of a sound in SoundService.src.Sfx.UI, played on open only.
	Pieces: paths inside the panel that animate. "*" means every child, and a name matches every
	child with that name. Pick pieces that are NOT inside a UIListLayout/UIGridLayout, since those
	layouts lock positions; animate the pieces inside each card instead. Leave out pieces other code
	moves every frame (the floating egg and chest art) and backgrounds.
]]
PanelAnimationConfig.Panels = {
	FreeFruits = {
		Style = "Big",
		Pieces = {
			"Header",
			"Content/Prize/Art",
			"Content/Prize/Title",
			"Content/Prize/Amount",
			"Content/Steps/*",
			"Content/Claim",
		},
	},
	Shop = {
		Style = "Big",
		Pieces = {
			"Header",
			"Offers/Title/Label",
			-- The Lava Egg card
			"Offers/Eggs/Offer/Title",
			"Offers/Eggs/Offer/Limited",
			"Offers/Eggs/Offer/Pet1",
			"Offers/Eggs/Offer/Pet2",
			"Offers/Eggs/Offer/Pet3",
			"Offers/Eggs/Offer/Pet4",
			"Offers/Eggs/Offer/Buy30",
			"Offers/Eggs/Offer/Buy10",
			"Offers/Eggs/Offer/Buy3",
			"Offers/Eggs/Offer/Buy1",
			"Offers/Eggs/Offer/Label1",
			"Offers/Eggs/Offer/Label2",
			"Offers/Eggs/Offer/Label3",
			"Offers/Eggs/Offer/Label4",
			-- The Starter Pack card
			"Offers/StarterPack/Offer/Title",
			"Offers/StarterPack/Offer/Subtitle",
			"Offers/StarterPack/Offer/Limited",
			"Offers/StarterPack/Offer/Item1",
			"Offers/StarterPack/Offer/Item2",
			"Offers/StarterPack/Offer/Item3",
			"Offers/StarterPack/Offer/Item4",
			"Offers/StarterPack/Offer/Value",
			"Offers/StarterPack/Offer/Buy",
			-- Passes
			"Offers/PassRow/*",
			"Offers/Passes/Title",
			"Offers/Passes/Multiplier",
			"Offers/Passes/Art",
			"Offers/Passes/Buy",
			-- Health, Fruits and Cash tiles
			"Offers/Health/*",
			"Offers/Fruits/*",
			"Offers/Cash/*",
		},
	},
}

-- Children with these names are backgrounds and never animate, even when matched by "*".
PanelAnimationConfig.IgnoredNames = {
	Studs = true,
	Template = true,
}

return PanelAnimationConfig
