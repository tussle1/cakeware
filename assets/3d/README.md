# Default Roblox avatar mesh (reference asset)

`roblox_default_character.glb` — "Roblox Default Character"

- Source: Sketchfab model `roblox-default-character-b6d03abe06bb4e3a8c23f9bc429ff3f5`
- Author: Imanexpertmodeler (https://sketchfab.com/Imanexpertmodeler)
- License: CC-BY-4.0 (https://creativecommons.org/licenses/by/4.0/)
- Mirror: checked against the glTF 2.0 asset metadata embedded in the file
  (asset author, license, and source URL all match the Sketchfab page).

Why it is in the repo but not wired into the GUI:
Roblox's Luau API has no mesh loader (FileMesh requires an uploaded Roblox
asset ID), so this file cannot be instantiated inside a ScreenGui. The ESP
preview window builds a primitive-built, classic blocky avatar at runtime
instead (see `Components.ESPPreview` in `src/guis/new.lua`). This file is
kept as the canonical internet reference for the avatar shape and satisfies
the CC-BY-4.0 attribution requirement for the Sketchfab capture.
