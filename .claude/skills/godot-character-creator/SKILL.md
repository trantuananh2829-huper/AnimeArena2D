---
name: godot-character-creator
description: Research a named character and build a playable fighter from a rough brief for 2d-anime-arena. Use when adding a fighter with three skills, a buffered combo, a dash, and eight-direction pixel animations. Reference images are optional.
argument-hint: "<character and series> [three rough skills, combo, dash, optional references]"
---

# Godot Character Creator

Create a complete, production-ready playable fighter for **2D Anime Arena — Gojo MVP**. This skill is project-specific: follow the existing architecture instead of introducing a parallel character system.

## Language and implementation rules

- The game is English-only. Every player-facing string, tooltip, status message, error, banner, roster label, skill label, and result message must be English.
- Write code and comments in English.
- Preserve the pixel-art contract: 640x360 base viewport, nearest filtering, crisp pixel alignment, and no smoothing or subpixel visual transforms.
- Do not add an idle animation. When a character is standing still, hold frame 0 of the directional run animation.
- Do not overwrite the existing Gojo implementation while adding another character. Prefer reusable shared code only when the refactor is small, behavior-preserving, and validated.
- Do not invent missing assets silently. If art assets are not supplied, create a clearly documented placeholder pipeline or procedural fallback and state the limitation.

## Start with a rough brief

Accept the character name and any free-form notes about the three skills, basic combo, and dash. Images, links, detailed stats, and frame timing are optional. Ask one short question only if the identity or intended version is genuinely ambiguous and the choice changes the kit. Otherwise infer missing moves from research, use Gojo as the initial balance reference, and proceed through implementation and validation without requiring a design sign-off.

## Mandatory research before design, art, or code

1. Look up the named fighter and relevant version on every creation request, even if the user supplies images or you recognize the character. Search by public character, series, form, or technique name. Open and read the sources. Prefer official character profiles, publisher material, or identifiable manga chapters/anime episodes. Where those leave gaps, cross-check with a cited secondary source. Search snippets and model recall alone do not establish a power mechanic.
2. Inspect the supplied images for costume, silhouette, palette, equipment, and poses. When none are supplied, locate and inspect visual references for the chosen form yourself. Draw original, readable pixel assets using those observations. Preserve distinctive left/right details in the directional frames.
3. Before editing, give the user a short research note in Vietnamese with the version, power source, how abilities activate, a relevant limit or weakness where documented, and links or chapter/episode citations to the material actually inspected. Explain how each requested skill, the finisher, and the dash translate to play. Identify user-requested variations and balance choices as game adaptations. If the dash is ordinary movement, give it a fitting pose rather than inventing a canonical teleport.
4. If external lookup fails, try another accessible source or inspect relevant source material supplied by the user. If the power system still cannot be verified, pause before designing or generating assets and request a source excerpt, guidebook page, or accessible reference. Resume from this step when evidence is available.

## Inspect the project contract

Before editing, read the project `CLAUDE.md` and inspect the current implementations of:

- `scripts/autoload/game_state.gd`
- `scripts/player/gojo.gd`
- `scenes/player/gojo.tscn`
- `scripts/main.gd`
- `scripts/ui/main_menu.gd`
- `scenes/ui/main_menu.tscn`
- `scripts/ui/hud.gd`
- `scripts/ui/mobile_controls.gd`
- `scenes/main.tscn`
- Existing skill scripts in `scripts/skills/`
- Existing VFX scripts in `scripts/vfx/`
- The asset-generation scripts in `tools/`

Search for all references to `selected_character`, `CHARACTERS`, `GojoPlayer`, `gojo`, `get_valid_targets`, `apply_hit`, `reset_for_round`, `bind_player`, and `_rpc_remote_action`. The new character must work through every relevant path, not only the roster screen.

## Clarify the character specification

If the user has not supplied a character concept, ask one concise question for the missing concept. Otherwise choose sensible defaults and proceed. Establish:

1. Character id: lowercase stable id, e.g. `megumi`.
2. Display name, title, ability summary, and portrait path.
3. Movement stats: speed, acceleration, friction, dash speed/duration/cooldown.
4. HP and basic combo: exactly four buffered attacks unless the existing combat architecture is deliberately extended.
5. Three skills: input keys remain `Q/1`, `E/2`, `R/3` unless the user explicitly asks for a broader input-system change.
6. Skill cooldowns, ranges, damage, stun, knockback, cast duration, and VFX style.
7. Combat identity and constraints: melee, ranged, pull, area denial, mobility, defensive, or hybrid.
8. Multiplayer behavior: local hit ownership, remote action replication, round reset, and PvP compatibility.

Use the existing Gojo kit as the integration contract: a new fighter must expose the same player-facing methods/signals used by Main, HUD, and MobileControls, or the shared abstraction must be updated for both characters.

## Recommended architecture

For a second complete fighter, use a dedicated script and scene:

- `scripts/player/<character_id>.gd`
- `scenes/player/<character_id>.tscn`
- `scripts/skills/<character_id>_<skill>.gd`
- `assets/sprites/<character_id>/...`
- `assets/sprites/vfx/...` only for genuinely reusable or baked effects

The character script should be a `CharacterBody2D` with a stable class name such as `<CharacterId>Player`, and should provide the Gojo-compatible contract where applicable:

- Signals: `dash_cooldown_changed`, `facing_changed`, `dashed`, `attack_landed`, `hp_changed`, `skill_cooldown_changed`, `camera_shake_requested`, `died`.
- State: `current_hp`, `max_hp`, `is_local_controlled`, `player_slot`, `combat_locked`, `aim_direction`.
- Methods: `reset_for_round(spawn_pos)`, `set_virtual_move()`, `set_virtual_aim()`, `set_virtual_attack_held()`, `trigger_virtual_attack()`, `trigger_virtual_dash()`, `trigger_virtual_skill()`, `get_valid_targets()`, `apply_pull()` if needed, `apply_hit()`, `notify_skill_hit()`, `get_aim_world_position()` where skills need aim control.
- Remote methods: state sync, remote action replication, and authoritative hit application. Preserve the existing ownership rule: the attacker's local instance computes hits and sends the hit RPC; remote replicas must not double-apply damage.

Avoid hard-coding Gojo-only assumptions in Main or HUD. Replace direct `GojoPlayer` type annotations with a shared `ArenaPlayer` base class or a narrow capability interface only if required. If using a base class, migrate Gojo and the new fighter together and run boot validation immediately after the refactor.

## Asset contract

For directional pixel animation, follow the existing 8-row order:

`S, SE, E, NE, N, NW, W, SW`

Use 64x64 cells unless the project is intentionally migrated as a whole. Provide, at minimum:

- Run sheet: 6 frames per direction. Normalize diagonal movement so it is not faster than cardinal movement. Verify all eight movement and aim directions, including facing the target while backpedaling. At rest, hold the facing row's first frame; no idle cycle.
- Dash sheet: 2 frames per direction.
- Basic attack sheets matching the four combo steps: 3, 3, 3, and 4 frames per direction.
- Portrait for the roster.
- Optional dedicated cast sheets only when the skill pose cannot reuse a combo pose.

Set `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST` on all character sprites and VFX. If assets are generated from Blender or scripts, keep intermediate files under `tools/` with `.gdignore` protection and update the generator so the asset can be reproduced.

When using `pixelfx`, load the `pixelfx-godot-vfx` skill first. Bake only the requested/new assets, keep transparent RGBA output, and update damage-number thresholds if damage values change.

## Integration checklist

### 1. Character data and selection

- Add the character to `GameState.CHARACTERS` with a stable id and English metadata.
- Keep `selected_character` valid when a character is unavailable or an asset is missing.
- Add a real roster card to `main_menu.tscn` or build the card from the same UI pattern.
- Connect selection in `main_menu.gd`; update the selected fighter label and selected button state.
- Do not leave the character selectable unless the gameplay scene can instantiate it.

### 2. Scene and runtime instantiation

- Add the new scene with the same collision layer/mask, shadow, aim indicator, dash glow, animated sprite, and collision shape contract unless the design requires a deliberate difference.
- Use `GameState.selected_character` for Training. For PvP, exchange each peer's roster id before spawning. Both peers must instantiate the same scene for each slot under matching node names so RPC paths resolve, including when Gojo fights the new character.
- Keep P1/P2 spawn positions, camera targeting, HUD binding, round reset, disconnect handling, and rematch behavior intact.
- Do not use a Gojo-only cast for the new player.

### 3. HUD and mobile controls

- Remove Gojo-only type assumptions from `hud.gd` and `mobile_controls.gd` if they prevent the new character from binding.
- Skill hotbar names/colors must come from character data or player-provided metadata rather than always showing `BLUE`, `RED`, `PURPLE`.
- Keep desktop inputs and touch controls equivalent: attack, dash, aim, and three skill triggers.
- Ensure cooldown signals initialize correctly on both desktop and touch.
- Preserve English-only labels.

### 4. Combat, skills, and VFX

- Implement four buffered basic attacks with clear active windows and hit ownership.
- Every hit must respect `combat_locked`, dash invulnerability, stun state, and dead state.
- Use `get_valid_targets()` so Training Dummy and opposing PvP players remain supported.
- Skills must clean themselves up and be added to `active_skills` if Main clears active skills between rounds.
- Avoid applying damage from both the local attacker and a remote replica.
- Use existing `SoundManager` SFX names where appropriate; add new procedural SFX only if the current sound manager has a clear extension point.
- Do not create permanent nodes every attack or skill cast.

### 5. Network and PvP

- Replicate attack, dash, and skill action names through the existing reliable remote-action path.
- Replicate position/velocity/aim through the existing unreliable ordered state path.
- Keep RPC annotations compatible with the current host-authoritative round flow.
- Test both host and client perspectives if networking tools are available; at minimum validate the single-player/headless path.
- Verify that the opponent's player scene uses the same selected character or an explicitly documented asymmetric-selection rule.

## Validation sequence

Run validation in this order:

1. Search for non-English strings in changed game scripts/scenes.
2. Run `mcp__godot__godot_check_boot` and fix all parse/startup errors.
3. Run the game using the project run workflow and inspect the main menu and roster.
4. Select the new fighter and enter Training mode.
5. Verify movement, static idle frame, eight-direction facing, dash, all four combo steps, hit effects, damage, stun, and skill cooldowns.
6. Verify touch controls if the project supports them.
7. Verify PvP scene setup, remote action paths, round reset, K.O., rematch, and disconnect behavior when available.
8. Re-run boot validation after all fixes.

Report clearly what was implemented, which assets are real versus placeholders, what was tested, and any remaining limitation. Never claim multiplayer or visual verification was completed if only headless boot was run.

## Completion criteria

A character is complete only when:

- It is selectable in the English roster UI.
- It loads through the same game flow as Gojo.
- It has a real scene, movement, idle, dash, four-hit combo, three skills, HP/death/reset behavior, and VFX/SFX hooks.
- It works with HUD and mobile controls without Gojo-only crashes.
- It respects the existing PvP ownership and round contracts.
- Godot boots without script or parse errors.
- The implementation is reproducible from the documented asset pipeline.
