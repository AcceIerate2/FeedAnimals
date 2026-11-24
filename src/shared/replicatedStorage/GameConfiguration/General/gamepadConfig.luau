local GamepadConfig = {}

--[[
	Console / controller support.
	Buttons tagged GamepadLinked with a KeycodeName attribute ("ButtonY") show that controller button's icon while a
	controller is being used, and pressing it presses them (only while they're on screen; while a panel is open,
	only buttons inside it). The X close buttons (panels, the right side menus, the animal panel) are ButtonB; if no
	button took a ButtonB press, it still closes whatever panel or side frame is open (GamepadController).
	A button on a key a world prompt is showing on right now (ButtonX: Hatch, Pick Up) waits until it's gone.
	With no mouse to point, eggs and animals go PlaceDistance studs in front of your character.
	All of it only while a controller is connected (nothing changes for mouse, keyboard or touch players):
	- the Tree / Plot upgrade signs get a world prompt (UpgradePrompt) since a controller can't click a sign;
	- Roblox's live controller cursor is turned on once, when the game starts with a controller connected (or when
	  one's first plugged in): the stick moves it anywhere, A presses what's under it. CursorToggle shows or hides
	  it any time (Roblox hides it on B, so this brings it back);
	- the inventory: no X (Satchel's own hint bar sits on top of it instead: X Remove From Hotbar, A Select/Swap,
	  B Close Backpack, plus Y Add To Hotbar for the card under the cursor), and B / X / Y are Satchel's while it's
	  open (no other button reacts to them then);
	- the watering x2 button is Keys.WateringBoost;
	- the gender label shows for the animal you're standing next to (GenderDistance);
	- tutorial steps that point at a button say which controller button presses it.
]]
GamepadConfig.Keys = {
	Feed = Enum.KeyCode.ButtonY, -- the animal panel's Feed / Stop
	Return = Enum.KeyCode.ButtonX, -- the animal panel's Equip (back to your hotbar)
	StopWatering = Enum.KeyCode.ButtonB,
	Close = Enum.KeyCode.ButtonB, -- every X (in Studio: KeycodeName on each), and the fallback that closes what's open
	WateringBoost = Enum.KeyCode.ButtonY, -- the x2 button that pops up while watering
	-- Set in Studio on the HUD buttons (KeycodeName), listed here to keep track:
	-- OpenAnimals = DPadRight (Hud.Animals), OpenEggs = DPadDown (Hud.Eggs), Index = DPadLeft (Hud.Index),
	-- Shop = ButtonL2 (Hud.Shop). DPadUp is free. L1/R1 switch hotbar slots (Satchel), R2 uses tools.
}

-- The world prompt on your own Tree / Plot upgrade signs (controller only).
GamepadConfig.UpgradePrompt = {
	Key = Enum.KeyCode.ButtonX,
	ActionText = "Upgrade",
	Distance = 12, -- studs you can be from the sign
}

GamepadConfig.GenderDistance = 10 -- studs: the animal nearest you within this shows its gender label (controller)
GamepadConfig.AddToHotbar = { Key = Enum.KeyCode.ButtonY, Text = "Add To Hotbar" } -- the inventory card under the cursor
GamepadConfig.HintGap = 6 -- pixels between Satchel's hint bar and the top of the expanded inventory

-- How a controller button is written in text ("Y", "D-pad Right").
function GamepadConfig.KeyLabel(keyName: string): string
	local dpad = string.match(keyName, "^DPad(%a+)$")
	if dpad then
		return "D-pad " .. dpad
	end
	return (string.gsub(keyName, "^Button", ""))
end

-- Testing: true shows the controller icons in Studio playtests even with no controller plugged in (never live).
GamepadConfig.ShowIconsInStudio = false

GamepadConfig.CursorToggle = Enum.KeyCode.ButtonSelect -- View / Select (Share / Create on PlayStation): cursor on / off

GamepadConfig.PlaceDistance = 7 -- studs in front of you that a held egg or animal goes

return GamepadConfig
