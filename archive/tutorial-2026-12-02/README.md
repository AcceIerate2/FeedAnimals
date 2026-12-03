# Archived tutorial (2026-12-02)

The reworked tutorial from 2026-12-02, set aside when the original (commit 7956a1b) was brought back.

- tutorialController.luau / tutorialConfig.luau: the reworked guide (trail per step, a floating arrow on the place-egg
  step only, the stop-watering prompt on the feed step, panel-button highlights only, short step texts).
- tutorialService.luau / feedingService.luau: copies at archive time (the live ones keep the boss-kill credit fix and
  FeedSeconds support, which the original config simply doesn't use).
- pointer.png / pointer-white.png: the arrow images (uploaded as rbxassetid://87471331081773 and
  rbxassetid://85807200589264).
- Studio: StarterGui.TutorialMarkerTemplate was moved to ServerStorage.TutorialArchive.

To bring it back: copy the two .luau files over src/client/playerScripts/controllers/tutorialController/init.luau and
src/shared/replicatedStorage/GameConfiguration/General/tutorialConfig.luau, and move TutorialMarkerTemplate back into
StarterGui.
