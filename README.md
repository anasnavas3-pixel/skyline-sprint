# Skyline Sprint v0.5 — controls, visibility and lighting pass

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