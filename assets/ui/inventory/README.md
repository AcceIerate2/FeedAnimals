The editable preview is `StarterGui.AnimalInventory`. Its source is `src/shared/replicatedStorage/utility/inventoryView.luau`; rebuild in Studio with a freshly cloned module and `Create(game.StarterGui, true)` after removing the old preview.

`inventoryController` replaces preview entries with real tools at runtime and follows Satchel's open/close state. Animals and Eggs are the only categories. Weapons remain in Satchel's hotbar. This inventory has no selling controls; the existing Sell Stand is separate. Slot captions show name and weight, plus food percentage and mutation for animals (eggs show mutation only). Attribute changes update those stats live.

Satchel is ignored package output. Run `./assets/ui/inventory/apply-satchel-adapter.ps1` after reinstalling Wally to restore the two small equip/slot adapter methods. Preserve the project's existing SlotTool marker modification as well.

Animal and egg images come from their General icon configuration modules. Weapon previews remain 3D viewports.
