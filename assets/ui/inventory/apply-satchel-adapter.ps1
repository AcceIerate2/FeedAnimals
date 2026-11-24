# Run after a Wally reinstall (or a fresh clone), which replaces the ignored Satchel package source.
# Restores both game patches; safe to run again (each part is skipped if it's already there):
#   1. SlotTool: each slot keeps a "SlotTool" ObjectValue pointing at its tool (HotbarController dresses
#      hotbar slots with stats / weapon viewports from it; InventoryController uses it for drag targets).
#   2. ActivateTool / AssignToHotbar: the custom inventory (InventoryController) equips and moves tools.
#   3. Weapons are locked to hotbar slot 1.
#   4. The top bar Inventory button always matches whether the inventory is open.
#   5. InHotbar: the custom inventory lists only what isn't already in the small hotbar.
$projectRoot = Resolve-Path (Join-Path $PSScriptRoot '../../..')
$satchelPath = Join-Path $projectRoot 'src/shared/replicatedStorage/Packages/_Index/ryanlua_satchel@1.4.1/satchel/src/init.luau'
$source = [IO.File]::ReadAllText($satchelPath).Replace("`r`n", "`n")

function Replace-Once([string]$text, [string]$find, [string]$with, [string]$what) {
	$at = $text.IndexOf($find)
	if ($at -lt 0) { throw "Satchel: $what anchor not found; inspect the package before patching." }
	return $text.Substring(0, $at) + $with + $text.Substring($at + $find.Length)
}

if (-not $source.Contains('function slot:SetToolValue')) {
	$setter = @'
	-- [[ADDED]] BeeGame: a "SlotTool" ObjectValue on the slot frame pointing at its tool (nil when empty).
	function slot:SetToolValue(tool: Tool?): ()
		local value = SlotFrame:FindFirstChild("SlotTool")
		if not value then
			value = Instance.new("ObjectValue")
			value.Name = "SlotTool"
			value.Parent = SlotFrame
		end
		value.Value = tool
	end

	-- Fill the slot with a tool
'@
	# A here-string has no trailing newline, so put one back, or "function slot:Fill" lands on the comment line.
	$source = Replace-Once $source "	-- Fill the slot with a tool`n" ($setter.Replace("`r`n", "`n") + "`n") 'Fill'
	$source = Replace-Once $source "		SlotsByTool[tool] = self`n" "		SlotsByTool[tool] = self`n		self:SetToolValue(tool) -- [[ADDED]] BeeGame`n" 'Fill end'
	$source = Replace-Once $source "		SlotFrame.Draggable = false`n`n		self:UpdateEquipView(true) -- Show as unequipped`n" "		SlotFrame.Draggable = false`n		self:SetToolValue(nil) -- [[ADDED]] BeeGame`n`n		self:UpdateEquipView(true) -- Show as unequipped`n" 'Clear'
}

if (-not $source.Contains('function BackpackScript:AssignToHotbar')) {
	$adapter = @'
-- Small adapter for the game's custom inventory; slot ownership stays in Satchel.
function BackpackScript:ActivateTool(tool: Tool)
	local slot = SlotsByTool[tool]
	if slot then slot:Select() end
end

function BackpackScript:AssignToHotbar(tool: Tool, index: number)
	local source, target = SlotsByTool[tool], Slots[index]
	if not source or not target or index < 1 or index > NumberOfHotbarSlots or source == target then return end
	source:Swap(target)
	if source.Index > NumberOfHotbarSlots and not source.Tool then source:Delete() end
	AdjustHotbarFrames()
	AdjustInventoryFrames()
end

return BackpackScript
'@
	$at = $source.LastIndexOf('return BackpackScript')
	if ($at -lt 0) { throw 'Satchel module return not found; inspect package before patching.' }
	$source = $source.Substring(0, $at) + $adapter.Replace("`r`n", "`n") + $source.Substring($at + 'return BackpackScript'.Length).TrimStart("`n")
}

if (-not $source.Contains('IsLockedTool')) {
	# 3. Weapons (tools with a WeaponId attribute) live in hotbar slot 1: they go there when given, can't be
	#    dragged, and nothing can be swapped onto them (Satchel's own drag or the custom inventory's).
	$source = Replace-Once $source "local SlotsByTool = {} -- Map of Tools to their assigned Slots`n" "local SlotsByTool = {} -- Map of Tools to their assigned Slots`n-- [[ADDED]] BeeGame: weapons are locked to hotbar slot 1.`nlocal function IsLockedTool(tool: any): boolean`n	return tool ~= nil and tool:GetAttribute(`"WeaponId`") ~= nil`nend`n" 'SlotsByTool'
	$source = Replace-Once $source "		if (not hotbarSlot or inventoryOpen) and not UserInputService.VREnabled then`n" "		if (not hotbarSlot or inventoryOpen) and not UserInputService.VREnabled and not IsLockedTool(tool) then -- [[ADDED]] BeeGame lock`n" 'Fill draggable'
	$source = Replace-Once $source "				SlotFrame.Draggable = not on`n" "				SlotFrame.Draggable = not on and not IsLockedTool(self.Tool) -- [[ADDED]] BeeGame lock`n" 'SetClickability'
	$source = Replace-Once $source "			-- Make sure the tool wasn't dropped`n			if not slot.Tool then`n" "			-- Make sure the tool wasn't dropped`n			if not slot.Tool or IsLockedTool(slot.Tool) then -- [[ADDED]] BeeGame lock`n" 'DragStopped'
	$source = Replace-Once $source "				if closestSlot ~= slot then`n" "				if closestSlot ~= slot and not IsLockedTool(closestSlot.Tool) then -- [[ADDED]] BeeGame lock`n" 'DragStopped swap'
	$source = Replace-Once $source "		slot = LowestEmptySlot or MakeSlot(UIGridFrame)`n		slot:Fill(tool)`n" "		slot = LowestEmptySlot or MakeSlot(UIGridFrame)`n		slot:Fill(tool)`n		-- [[ADDED]] BeeGame: a new weapon moves into slot 1 (what was there takes its place).`n		if IsLockedTool(tool) and slot.Index ~= 1 and Slots[1] and not IsLockedTool(Slots[1].Tool) then`n			local from = slot`n			from:Swap(Slots[1])`n			slot = Slots[1]`n			if from.Index > NumberOfHotbarSlots and not from.Tool then`n				from:Delete()`n			end`n			AdjustHotbarFrames()`n			AdjustInventoryFrames()`n		end`n" 'OnChildAdded'
	$source = Replace-Once $source "	if not source or not target or index < 1 or index > NumberOfHotbarSlots or source == target then return end`n" "	if not source or not target or index < 1 or index > NumberOfHotbarSlots or source == target then return end`n	if IsLockedTool(tool) or IsLockedTool(target.Tool) then return end -- [[ADDED]] BeeGame lock`n" 'AssignToHotbar'
}

if (-not $source.Contains('BeeGame: only when it disagrees')) {
	# 4. The top bar Inventory button and the inventory always agree: it used to flip the wrong way after the
	#    inventory was closed some other way (its X).
	$source = Replace-Once $source "inventoryIcon.toggled:Connect(function(): ()`n`tif not GuiService.MenuIsOpen then`n`t`tBackpackScript.OpenClose()`n`tend`nend)" "inventoryIcon.toggled:Connect(function(isSelected: boolean): ()`n`t-- [[ADDED]] BeeGame: only when it disagrees with the inventory (openClose sets the button to match, which fires this too).`n`tif not GuiService.MenuIsOpen and isSelected ~= (BackpackScript.IsOpen == true) then`n`t`tBackpackScript.OpenClose()`n`tend`nend)" 'inventoryIcon toggled'
	$source = Replace-Once $source "`t`tBackpackScript.IsOpen = InventoryFrame.Visible`n`t`tBackpackScript.StateChanged:Fire(InventoryFrame.Visible)" "`t`tBackpackScript.IsOpen = InventoryFrame.Visible`n`t`t-- [[ADDED]] BeeGame: the top bar button follows, whatever opened or closed it (the inventory's X, a click outside).`n`t`tif inventoryIcon.isSelected ~= InventoryFrame.Visible then`n`t`t`tif InventoryFrame.Visible then`n`t`t`t`tinventoryIcon:select()`n`t`t`telse`n`t`t`t`tinventoryIcon:deselect()`n`t`t`tend`n`t`tend`n`t`tBackpackScript.StateChanged:Fire(InventoryFrame.Visible)" 'openClose sync'
}

if (-not $source.Contains('function BackpackScript:InHotbar')) {
	# 5. Whether a tool sits in the small hotbar, so the expanded inventory only lists what isn't there (an
	#    animal or egg shows in one place at a time).
	$inHotbar = @'
-- [[ADDED]] BeeGame: whether this tool is in one of the hotbar's slots (not just the inventory).
function BackpackScript:InHotbar(tool: Tool): boolean
	local slot = SlotsByTool[tool]
	return slot ~= nil and slot.Index <= NumberOfHotbarSlots
end

return BackpackScript
'@
	$at = $source.LastIndexOf('return BackpackScript')
	if ($at -lt 0) { throw 'Satchel module return not found; inspect package before patching.' }
	$source = $source.Substring(0, $at) + $inHotbar.Replace("`r`n", "`n") + $source.Substring($at + 'return BackpackScript'.Length).TrimStart("`n")
}

# Feeding leaves the hotbar visible, but every slot/input path must refuse to equip tools.
if (-not $source.Contains('-- [[ADDED]] BeeGame: feeding tool lock')) {
	$source = Replace-Once $source "local function EquipNewTool(tool: Tool): () --NOTE: HopperBin`n" "local function EquipNewTool(tool: Tool): () --NOTE: HopperBin`n`t-- [[ADDED]] BeeGame: feeding tool lock`n`tif Player:GetAttribute(`"FeedingUid`") ~= nil then return end`n" 'feeding tool lock'
}

# Remove the old fixed alignment; HotbarController chooses the side for the current screen.
$source = $source.Replace(":setName(`"Inventory`")`n`t:align(`"Right`")", ":setName(`"Inventory`")")

[IO.File]::WriteAllText($satchelPath, $source.Replace("`r`n", "`n"), [Text.UTF8Encoding]::new($false))
Write-Output 'Satchel patched (SlotTool + inventory adapter + weapon lock + button sync + hotbar check).'
