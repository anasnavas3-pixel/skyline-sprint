# Skyline Sprint v0.6 — parkour movement polish

This revision addresses the reported problems in v0.4: missing/invisible touch controls, a hard-to-see joystick, a pause control positioned off-screen, character proportions/animation clipping, and a very dark scene.

## Changes in v0.5
- Adds a clearly visible circular MOVE thumbstick with a labelled center and a large movable knob.
- Adds large, high-contrast JUMP and RUN touch buttons with visible pressed states.
- Moves PAUSE to the top-right corner; the previous layout anchored it below the bottom edge.
- Enables sensor-based screen rotation and uses a portrait-first mobile viewport with responsive HUD positions.
- Brightens the sky, ambient light, sun/fill lighting, rooftop materials and distant skyline.
- Reframes the chase camera to keep more of the character visible.
- Raises the leg rig and shoes so feet are not buried below the rooftop surface.
- Reduces exaggerated running, jumping and idle animation movement for a calmer, more natural feel.

## Import
Extract the ZIP and import `project.godot` in Godot 4.3+ as a new project. Do not overwrite the previous version.

## Verification status
This is a source-level correction only. Godot is not installed in the authoring environment, so the project has not been engine-parsed or run on Android. Please report a screenshot if any control is still missing; that will let us target the exact viewport/layout issue rather than guess.

## v0.6 gameplay polish
- Corrects the player-facing yaw so the character turns toward the direction of travel instead of rotating away from it.
- Resets buffered jump and coyote-time state on respawn, preventing a stale jump input from carrying into a retry.
- Resets the character's facing direction on respawn for a consistent restart.

## Current verification limits
The repository includes a Godot 4.3 GitHub Actions validation and rendered-screen smoke-test workflow. A successful workflow run is required before calling the source engine-validated. The virtual-display screenshot is not a substitute for testing touch input and screen rotation on a real Android device.


## CI test environment note
The CI runner has no physical audio device, and Godot's headless dummy renderer can emit low-level mesh warnings even when the project imports correctly. The checks now use Godot's dummy audio driver, treat GDScript parse/runtime script errors as failures, and capture the visual smoke test at the game's 720×1280 portrait resolution. The screenshot is a desktop virtual-display check, not proof of Android touch behavior.
