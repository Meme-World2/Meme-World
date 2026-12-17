# MEME WORLD — Dynamic Movement Reference & Production Brief

Status: APPROVED DIRECTION / REFERENCE-DRIVEN
Player rig target: R6 (subject to rig audit)
Visual direction: Premium Stylized 3D, slightly cartoon-like, readable at Roblox camera distance
Movement direction: Hybrid — natural weight and smoothness + responsive anime-action agility
Camera direction: Third-person full-character action camera

## Source references supplied by the project owner

The project owner has uploaded multiple MP4 reference clips to this folder. Treat them as visual references for movement quality, timing, transitions, VFX, and camera framing. Review all available clips before proposing implementation. Do not assume a clip is an importable animation asset.

## Core camera and combat vision — THIRD PERSON

MEME WORLD is designed primarily as a third-person action-adventure game. The camera should normally show the player's character from behind and far enough away to read the full body, movement poses, traversal, and VFX. The intended combat inspiration is the full-character third-person readability of Pokémon Legends: Z-A, adapted into MEME WORLD's own identity.

Camera requirements:
- Keep the player character visible head-to-toe during ordinary exploration and most traversal.
- In combat, frame the player, their active Meme companion(s), and the target/enemy together whenever practical.
- Use a smooth follow camera with damped position and rotation; avoid abrupt snapping.
- Allow orbit/rotation around the character so players can inspect the world and combat.
- Adjust camera distance and framing contextually for sprinting, aerial movement, wall climbing, gliding, and combat, while preserving visibility of the character.
- Use subtle FOV changes or camera offsets for speed and impact only when they improve readability.
- Avoid excessive shake, forced zoom, clipping into walls, and camera motion that causes discomfort.
- Keep important gameplay information visible: landing zones, climbable surfaces, enemy attacks, companion actions, and hazards.
- Support keyboard/mouse, controller, and mobile touch controls. Provide sensible camera sensitivity and accessibility options.
- Test camera collision against walls, ceilings, narrow passages, and steep terrain.

Combat camera principles:
- The player should remain the visual anchor, but the camera must widen or reframe when needed to show the companion and enemy.
- Avoid locking the camera so tightly that the player cannot see incoming attacks or nearby threats.
- Camera lock-on/soft target tracking may be evaluated as an optional combat mode; do not force it for all encounters.
- Camera and combat animation must be coordinated so attacks, dodges, hit reactions, and companion actions remain readable.

## What MEME WORLD should take from the movement references

1. **Wall interaction / climbing**
   - Detect valid climbable surfaces and ledges.
   - Character transitions into a readable wall-contact pose.
   - Allow controlled upward or lateral traversal where level geometry permits.
   - Exit cleanly onto a ledge or return to falling without snapping.

2. **Aerial dash / burst movement**
   - Fast directional burst with strong anticipation and follow-through.
   - Momentum and facing direction should remain coherent.
   - Add stylized speed trails/afterimages as separate VFX, not baked into the character animation.
   - Avoid making the character permanently glide or accelerate uncontrollably.

3. **Gliding / controlled descent**
   - Allow a deliberate transition from freefall into a stable glide pose.
   - Control horizontal steering and descent speed within balanced limits.
   - Add subtle wind trails/particles and cloth/character secondary motion where appropriate.
   - Transition smoothly from glide to landing, including a landing recovery pose.
   - Gliding is a gameplay state requiring Roblox movement logic, not just an animation clip.

4. **Momentum-based parkour**
   - Link run → jump → aerial dash → wall contact/traversal → ledge exit → glide or landing.
   - Use clear take-off, airborne, contact, and landing poses.
   - Preserve player input responsiveness and allow cancellation/branching where safe.

5. **VFX and camera readability**
   - Camera may subtly respond to speed and vertical movement, but must not cause nausea.
   - Keep the character, companion, target, and landing area readable.
   - VFX must not obscure hazards, ledges, or the character silhouette.
   - Use separate, reusable VFX systems for dash trails, wall-contact sparks/dust, climb effects, glide wind trails, landing dust, and combat impacts.

## Animation quality rules

- Keep the existing R6 rig and joint naming unless inspection proves a change is necessary.
- Prioritize clean silhouettes, believable body weight, anticipation, follow-through, and smooth transitions.
- Use animation blending and state transitions; do not simply snap between unrelated clips.
- Build a small reusable animation set first, then add variants.
- Do not imitate exact proprietary assets or copy animation files from references. Recreate movement principles for MEME WORLD's own character.
- Keep the system performant for Roblox, including mobile devices.

## Suggested implementation milestones

Milestone 0 — Read-only audit:
1. Inspect the actual R6 rig, joints, existing animation assets, and current project setup.
2. Inspect all reference clips and write a concise breakdown of movement states, camera behavior, and VFX.
3. Identify technical constraints and risks before editing.

Milestone 1 — Locomotion foundation:
1. Idle
2. Walk
3. Run
4. Sprint
5. Start / stop / directional turn
6. Jump / fall / landing

Milestone 2 — Traversal:
7. Aerial dash
8. Wall grab / wall climb
9. Ledge exit / mantle
10. Glide / controlled descent
11. Smooth chaining and traversal VFX

Milestone 3 — Third-person camera:
12. Smooth full-body follow camera
13. Camera orbit and collision handling
14. Contextual framing for sprint, aerial movement, climbing, gliding, and combat
15. Optional soft target tracking for combat, tested for readability

Milestone 4 — Combat presentation:
16. Keep player, active Meme companion(s), and enemy visible as much as practical
17. Coordinate camera framing with attacks, dodges, hit reactions, and companion abilities
18. Tune VFX density and camera feedback without hiding gameplay cues

## Required workflow for Claude + Blender + Roblox Studio

1. Inspect the actual R6 rig, joints, existing animation assets, and current project setup before editing.
2. Work on a duplicate/test file or branch. Never overwrite the original rig or animations during the first pass.
3. In Blender, create or refine animation clips and validate deformation at key poses.
4. In Roblox Studio, implement movement state detection, input handling, physics/motion, animation blending, camera behavior, and VFX.
5. Test keyboard/controller/mobile input, slopes, corners, ledges, camera collision, latency, and low-performance devices.
6. Report what was changed, what remains incomplete, and how to test it.

## Important implementation distinction

Reference videos are gameplay references, not source animation files. Reproducing the target requires:
- animation clips (poses and transitions),
- a Roblox movement controller/state machine,
- surface/ledge detection and movement logic,
- gliding and aerial movement physics,
- a third-person camera controller,
- separate VFX systems for trails, particles, and impacts.

Do not claim the complete system is finished after creating animation clips only.

## Claude task prompt

You are helping build the MEME WORLD Roblox movement, traversal, camera, and combat presentation systems. Read this document and review all reference videos in this folder first.

Start with a READ-ONLY audit:
- identify the current R6 rig and its joints,
- list existing animation assets/actions,
- inspect reference clips for movement transitions, camera framing, and VFX,
- identify the current Roblox movement controller, camera scripts, and related assets if the project is available,
- report missing assets, technical constraints, and performance risks.

Do not modify files during the audit. After reporting, propose a staged implementation plan. Preserve existing work and ask before destructive changes.

The target is a third-person full-character action camera inspired by the readability of Pokémon Legends: Z-A combat, combined with smooth, weighted natural movement and responsive anime-action traversal. The player, Meme companion, and enemy should remain readable during combat. Include wall climbing, aerial dash, gliding, landing transitions, VFX, and camera behavior in the plan. Do not copy proprietary animation or assets from reference videos.


## Existing gliding camera reference — use uploaded clip, no new clip required

The owner confirms that one of the MP4 clips already uploaded in this folder includes a third-person gliding sequence with the character visible during the glide. Treat that existing segment as the primary visual reference for gliding camera framing and character visibility. During the read-only audit, identify the exact uploaded filename and timestamps for this segment, then document:
- camera distance and angle relative to the character,
- whether the full character remains visible,
- camera follow smoothness and how it tracks direction/altitude,
- how the landing area is framed,
- how the camera transitions into and out of the glide.

Do not ask the owner to find or upload another gliding-camera clip unless the existing reference proves unusable or a distinct missing behavior is identified. Do not guess the filename or timestamps; inspect the uploaded videos first.

## Dynamic Camera Distance — APPROVED

Use a context-aware third-person camera distance system. The camera should adapt smoothly to gameplay state rather than staying at one fixed distance.

Camera modes and intent:
- **Exploration:** medium-close over-the-shoulder framing; keep the full player character visible during normal movement.
- **Sprint / fast traversal:** smoothly pull back slightly and widen the field of view just enough to communicate speed while keeping the character and path readable.
- **Jump / aerial dash:** give extra vertical and forward framing so the player can see the landing area and retain the character silhouette.
- **Wall climbing / ledge traversal:** reposition to show the player's full body and the wall/ledge interaction; avoid pushing the camera through the wall.
- **Gliding / falling:** pull back enough to show the full pose, direction of travel, and landing zone.
- **Combat:** widen the framing to include the player, active Meme companion(s), and target/enemy whenever practical. Do not zoom so far out that actions become difficult to read.
- **Close-quarters combat / tight spaces:** allow the camera to move closer or shift laterally when geometry requires it, while keeping the player visible as much as possible.

Transition behavior:
- Blend camera distance, shoulder offset, FOV, and camera aim smoothly; never snap between modes.
- Use separate in/out smoothing so the camera can react quickly to danger but settle gently afterward.
- Add a short, restrained camera response to dash starts, heavy landings, and major impacts; never use persistent or excessive shake.
- Keep the player near a stable screen-space anchor, but allow modest framing shifts to show enemies, companions, and traversal targets.
- Support player-controlled camera orbit and sensitivity settings. Contextual camera logic must not fight manual camera input.

Collision and readability:
- Use camera obstruction/collision handling so the camera does not pass through walls, ceilings, terrain, or large props.
- When obstructed, move the camera closer or use a safe shoulder offset; restore the preferred distance gradually after the obstruction clears.
- Never let VFX, character geometry, or UI cover critical enemy attack cues or landing surfaces.
- Test narrow corridors, corners, low ceilings, steep slopes, vertical walls, multiple enemies, and companion formations.

Tuning and implementation notes:
- Treat distance/FOV values as tunable parameters, not hard-coded assumptions. Tune against the actual R6 scale and world geometry.
- Prefer a damped camera controller with state-aware target framing over abrupt camera mode swaps.
- Preserve Roblox default camera behavior only where it does not conflict with the custom third-person requirements; document any replacement or override.
- Test keyboard/mouse, controller, and mobile touch orbit. Include options for camera sensitivity and motion intensity.
