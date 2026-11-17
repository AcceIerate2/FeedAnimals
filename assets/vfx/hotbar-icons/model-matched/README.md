# Animal inventory artwork

72 individual transparent PNG icons across all nine zones. Each icon has been uploaded separately to Roblox and was approved at upload verification.

`roblox-assets.json` maps each animal to its source PNG, Decal asset ID, and resolved Image content ID. Use the `image` value in ImageLabels; no sprite cropping is required in Roblox.

The ready-to-require mapping is `GameConfiguration/General/animalIconsConfig.luau`. This adds the asset catalog; existing hotbar UI behavior has not been replaced by this artwork task.

Zone sheets use four columns and two rows; `sources.json` records reading order. `export-icons.ps1` reproduces the individual cell exports while preserving alpha. The approved Meadow art is meadow-v3.png; meadow-v2.png is retained as the earlier version.

These are generated PNG illustrations with a model-render finish, not SVG vector files. Art was referenced from the actual Studio animal models, with saturated colors, dimensional highlights, and no ground/drop shadows requested.
