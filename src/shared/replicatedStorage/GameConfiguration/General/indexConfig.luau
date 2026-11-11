local IndexConfig = {}

-- Animals you've had show on their rarity colour; the rest are silhouettes with a hidden name.
IndexConfig.HiddenName = "???"
IndexConfig.SilhouetteColor = Color3.new(0, 0, 0)
-- How much darker a discovered card's rarity colour is (0 = the rarity colour, 1 = black), top and bottom.
IndexConfig.CardShade = { Top = 0.25, Bottom = 0.5 }
-- How far each card's camera sits from its animal, in animal sizes (smaller = bigger animal in the card).
IndexConfig.PreviewDistance = 1.05

return IndexConfig
