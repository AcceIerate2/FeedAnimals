-- Roblox Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Utility
local NumberShortner = require(ReplicatedStorage.src.utility.NumberShortner)

-- Config
local rarityColors = require(script.Parent.rarityColors)

local NotificationConfig = {}

--[[
	Every notification (NotificationController:Push) is short (2-5 words, Title Case) and white, with its key words
	coloured with rich text so they jump out: "Plot <red>Full</red>!", "Need <red>$500</red>!",
	"Hatched <rarity>Rare Bear</rarity>!", "Sold For <green>$1.2K</green>!".
		Good (green): what you got (an amount, "Upgraded", "Fully Fed", "Home").
		Bad (red): what's stopping you ("Full", "Can't", "Too Close", cash you're short of).
		Highlight (yellow): where to go or what to look at ("Your Plot", "Sell Stand", "Max Carry", counts).
		Rarity: an animal, egg or weapon's name in its rarity's colour.
	Sounds: one of the three NotificationSounds in SoundService.src.Sfx.NotificationSounds:
		Accept: something good happened. Decline: it didn't work. Generic: just so you know.
	Options: Layer, the action's own sound played on top (the tree upgrade's chime). A notification without a
	Sound plays Generic.
]]
NotificationConfig.Colors = {
	Text = Color3.fromRGB(255, 255, 255), -- the rest of the message
	Good = Color3.fromRGB(0, 255, 0),
	Bad = Color3.fromRGB(255, 50, 50),
	Highlight = Color3.fromRGB(255, 220, 0),
}

export type Options = { Layer: Sound?, Color: Color3?, Icon: string? } -- Icon: an image before the text (an event's)

-- Public Methods
-- text in a colour: a Color3, or the name of one of Colors.
function NotificationConfig.Paint(text: string | number, color: Color3 | string): string
	local c = if typeof(color) == "Color3" then color else NotificationConfig.Colors[color] or NotificationConfig.Colors.Text
	return `<font color="#{c:ToHex()}">{text}</font>`
end

function NotificationConfig.Good(text: string | number): string
	return NotificationConfig.Paint(text, "Good")
end

function NotificationConfig.Bad(text: string | number): string
	return NotificationConfig.Paint(text, "Bad")
end

function NotificationConfig.Highlight(text: string | number): string
	return NotificationConfig.Paint(text, "Highlight")
end

-- A name in its rarity's colour ("Rare" -> blue). Common (white) shows in light grey so it still stands out.
function NotificationConfig.Rarity(text: string, rarity: string?): string
	local color = rarityColors[rarity or "Common"] or rarityColors.Common
	if color == Color3.new(1, 1, 1) then
		color = Color3.fromRGB(200, 200, 200)
	end
	return NotificationConfig.Paint(text, color)
end

-- "$1.2K", green (or another colour: "Bad" for cash they're short of).
function NotificationConfig.Cash(amount: number, color: string?): string
	return NotificationConfig.Paint(`${NumberShortner(math.floor(amount))}`, color or "Good")
end

-- The notification itself: white rich text with one of the three sounds ("Accept", "Decline" or "Generic").
function NotificationConfig.Make(message: string, sound: "Accept" | "Decline" | "Generic", options: Options?)
	local opts = options or {}
	return {
		Message = message,
		Color = opts.Color or NotificationConfig.Colors.Text,
		Sound = SoundService.src.Sfx.NotificationSounds[sound],
		Layer = opts.Layer,
		Icon = opts.Icon,
	}
end

-- A service response that failed / worked: { Status, NotificationData }.
function NotificationConfig.Failed(message: string)
	return { Status = false, NotificationData = NotificationConfig.Make(message, "Decline") }
end

function NotificationConfig.Succeeded(message: string, sound: ("Accept" | "Generic")?, options: Options?)
	return { Status = true, NotificationData = NotificationConfig.Make(message, sound or "Accept", options) }
end

return NotificationConfig
