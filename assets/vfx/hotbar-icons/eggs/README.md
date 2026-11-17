# Egg inventory icons

72 normal egg icons across nine zones. Uses the approved vibrant Meadow sheets; remaining eggs were referenced from four Studio views per model with original SurfaceAppearance textures intact.

All 72 individual PNGs were uploaded and approved by Roblox. `roblox-assets.json` records Decal IDs and resolved Image IDs. `General/eggIconsConfig.luau` is the UI-ready animal-ID-to-image mapping. No hotbar behavior was changed.

`sources.json` records source sheets, reading order and generation prompts for the remaining zones. Meadow uses two 2x2 sheets; other zones use 4x2 sheets. `export-icons.ps1` reproduces individual crops while preserving alpha.

These are rendered PNG icons, not SVG vector files. Gold, Ruby, Toxic and Diamond mutation variants are not included in this normal-egg set.
