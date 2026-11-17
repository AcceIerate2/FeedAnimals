# Run after a Wally reinstall, which replaces the ignored Satchel package source.
$projectRoot = Resolve-Path (Join-Path $PSScriptRoot '../../..')
$satchelPath = Join-Path $projectRoot 'src/shared/replicatedStorage/Packages/_Index/ryanlua_satchel@1.4.1/satchel/src/init.luau'
$source = [IO.File]::ReadAllText($satchelPath)
if ($source.Contains('function BackpackScript:AssignToHotbar')) { return }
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
if (-not $source.Contains('return BackpackScript')) { throw 'Satchel module return not found; inspect package before patching.' }
[IO.File]::WriteAllText($satchelPath, $source.Replace('return BackpackScript', $adapter), [Text.UTF8Encoding]::new($false))
