# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

2D Anime Arena is a Godot 4.7 top-down pixel-art game using the Mobile renderer. Gojo and Chimera Ant Killua are playable; Training and LAN/localhost 1v1 PvP are implemented. Keep player-facing text, source code, and comments in English. When adding a playable character, follow `.claude/skills/godot-character-creator/SKILL.md`.

## Run, check, and export

Run these PowerShell commands from the directory containing `project.godot`. `$godot` below matches `GODOT_BIN` in `.mcp.json` on the development machine.

```powershell
$godot = 'C:/Users/Admin/Desktop/Godot/Godot_v4.7.2-stable_win64.exe'
& $godot --headless --path . --import       # Import resources on a fresh checkout or after rebaking assets
& $godot --editor --path .                  # Open the project in the editor
& $godot --path .                           # Play from the main menu
& $godot --headless --path . --quit-after 5 # Smoke-check menu startup
& $godot --headless --path . res://scenes/main.tscn --quit-after 5 # Smoke-check the Training arena
& $godot --headless --path . --script res://tools/check_killua.gd # Roster, Training, combo, skills, counter and touch bindings
```

There is no configured GDScript linter. The two `--quit-after` commands exercise scene startup only; check their output for script and resource errors. For PvP changes, launch two game instances, create a room in one, and join with its six-digit code in the other. With the editor running, prefer the configured Godot MCP tools for play/stop, scene-tree inspection, and screenshots.

`export_presets.cfg` defines one preset, `Android`, for a signed release APK. With matching Godot export templates, Android toolchain, and release signing configured, run:

```powershell
New-Item -ItemType Directory -Force build | Out-Null
& $godot --headless --path . --export-release 'Android' 'build/2d-anime-arena-release.apk'
```

## Scene flow and ownership

- **Menu to match:** `scripts/ui/main_menu.gd` records the selection in the `GameState` autoload before switching to `scenes/main.tscn`. `VERSUS` and `ENDLESS` are enum values, not implemented match flows. `main.gd` instantiates the roster scene for the selected fighter and binds the camera and HUD to the local slot. For PvP, `NetworkManager` exchanges both roster ids and waits until both arenas are ready. Fighters use the same `P1` and `P2` node paths on both peers.
- **Input and presentation:** `GojoPlayer` owns movement, aim, dash, the buffered melee combo, and skill casts. Keyboard actions are split between `project.godot` and `_ensure_input_actions()`; mouse input is handled in the player script. `MobileControls` drives the same player via virtual move, aim, and action methods. `GameState` persists the Auto/Computer/Phone choice in `user://settings.cfg`. The HUD and camera bind to the local player and react to its signals; `SoundManager` synthesizes and plays game SFX.
- **World scale:** `shibuya_arena.gd` expands one 960x640 block to a 3x3 arena at runtime. If changing the footprint, update arena bounds, camera limits, and the center/spawn coordinates in `main.gd` together. Movable props use the `pullable_objects` group for skill interactions.
- **Combat targets:** Melee and skills use `GojoPlayer.get_valid_targets()` (`enemies`, plus the opposing `players` slot in PvP) and call `apply_hit()` or `apply_pull()`. Skill nodes join `active_skills` so the round reset can remove in-flight effects before repositioning players.
- **PvP authority:** `NetworkManager` handles room discovery (UDP 24559) and game transport (ENet on `24600 + code % 1000`). The host controls K.O.s, round resets, scores, and rematches in `main.gd`. Each peer controls one fighter in `scripts/player/gojo.gd`: movement/aim snapshots are unreliable-ordered, action and hit RPCs are reliable. The attacking peer resolves hits; a remote replica displaying the same attack must not deal damage again. Camera, HUD, and touch input must follow the local slot, which is P2 on the client.

## Pixel assets and runtime contracts

The game consumes PNGs from `assets/sprites/`. The generators are not part of normal startup; `tools/.gdignore` keeps Godot from importing their intermediates. Preserve the 640x360 viewport, nearest-neighbor filtering, and pixel snapping when changing sprites or VFX.

| Change | Regenerate from the project root |
| --- | --- |
| Shibuya props or dash-burst source renders | `blender --background --python tools/render_shibuya_props.py`, then run the Python pixel builder below. The Blender script writes `tools/blender_renders/` and `tools/shibuya_props.blend`. |
| Pixel props, ground, Gojo sheets, portrait, or reticle | `python tools/build_pixel_assets.py` (requires Pillow and NumPy). Both Python generators contain absolute paths to this checkout; check those paths before running them elsewhere. |
| Killua sheets and portrait | `python tools/build_killua_assets.py` (Pillow). Bake the electric contact and dash effect separately with `node tools/bake_pixelfx.mjs --killua`. |
| Combat effects, HP bar, combo counters, or damage numerals | `node tools/bake_pixelfx.mjs` uses the vendored `tools/pixel-effects/` library without an npm install. Damage indicators use pre-baked numerals: keep the baker and `scripts/vfx/damage_indicator.gd` thresholds in sync when changing damage values. |

`GojoPlayer._build_sprite_frames()` slices 64x64 cells in row order `S, SE, E, NE, N, NW, W, SW`. Change the sheet generator and runtime slicer together. Standing characters hold frame 0 of the directional run animation; do not add an idle cycle.
