# MEME WORLD — Dynamic Movement Reference & Production Brief

Status: APPROVED DIRECTION / REFERENCE-DRIVEN
Player rig target: R6
Visual direction: Premium Stylized 3D, slightly cartoon-like, readable at Roblox camera distance
Movement direction: Hybrid — natural weight and smoothness + responsive anime-action agility

## Source references supplied by the project owner

The following clips were supplied in the planning conversation. They are not yet stored as binary files in this repository; add the original MP4 files to this folder through GitHub's web upload before expecting collaborators/Claude to open them from GitHub.

- `Ref Animation 2.mp4` — primary gameplay reference (approximately 64 seconds). Shows a WIP anime-inspired open-world movement system: wall traversal/climbing, fast aerial movement/dashes, momentum-driven jumps across vertical terrain, and pronounced speed trails.
- `v1c044g50000dbfjomnog65j9j6bpqsg.mp4` — secondary R6/block-rig animation/VFX test (approximately 11 seconds). Use as a supporting technical reference, not as the main target for the full movement system.

## What MEME WORLD should take from the primary reference

1. **Wall interaction / climbing**
   - Detect valid climbable surfaces and ledges.
   - Character transitions into a readable wall-contact pose.
   - Allow controlled upward or lateral traversal where level geometry permits.
   - Exit cleanly onto a ledge or return to falling without snapping.

2. **Aerial dash / burst movement**
   - Fast directional burst with strong anticipation and follow-through.
   - Momentum and facing direction should remain coherent.
   - Add restrained stylized speed trails/afterimages as separate VFX, not baked into the character animation.
   - Avoid making the character permanently glide or accelerate uncontrollably.

3. **Momentum-based parkour**
   - Link run → jump → aerial dash → wall contact/traversal → ledge exit/landing.
   - Use clear take-off, airborne, contact, and landing poses.
   - Preserve player input responsiveness and allow cancellation/branching where safe.

4. **Camera and readability**
   - Camera may subtly respond to speed and vertical movement, but must not cause nausea.
   - Keep the character and landing target readable.
   - VFX must not obscure hazards, ledges, or the character silhouette.

## Animation quality rules

- Keep the existing R6 rig and bone/joint naming unless inspection proves a change is necessary.
- Prioritize clean silhouettes, believable body weight, anticipation, follow-through, and smooth transitions.
- Use animation blending and state transitions; do not simply snap between unrelated clips.
- Build a small reusable animation set first, then add variants.
- Do not imitate exact proprietary assets or copy animation files from the reference. Recreate the movement principles for MEME WORLD's own character.
- Keep the system performant for Roblox, including mobile devices.

## Suggested first implementation milestone

Build and test the locomotion foundation before advanced traversal:

1. Idle
2. Walk
3. Run
4. Sprint
5. Start / stop / directional turn
6. Jump / fall / landing

After that foundation passes, implement in this order:

7. Aerial dash
8. Wall grab / wall climb
9. Ledge exit / mantle
10. Momentum chaining and traversal VFX

## Required workflow for Claude + Blender + Roblox Studio

1. Inspect the actual R6 rig, joints, existing animation assets, and current project setup before editing.
2. Work on a duplicate/test file or branch. Never overwrite the original rig or animations during the first pass.
3. In Blender, create or refine animation clips and validate deformation at key poses.
4. In Roblox Studio, implement movement state detection, input handling, physics/motion, animation blending, and VFX. Blender animation alone does not implement gameplay movement.
5. Test keyboard/controller/mobile input, slopes, corners, ledges, latency, and low-performance devices.
6. Report what was changed, what remains incomplete, and how to test it.

## Important implementation distinction

The primary MP4 is a gameplay reference, not a source animation file. It demonstrates both animation and gameplay mechanics. Reproducing it requires:
- animation clips (poses and transitions),
- a Roblox movement controller/state machine,
- surface/ledge detection and movement logic,
- camera behavior,
- optional VFX such as trails and impact bursts.

Do not claim the complete system is finished after creating animation clips only.

## Claude task prompt

You are helping build the MEME WORLD Roblox character movement system. Read this document first. Treat the primary MP4 reference as the target for movement feel and traversal ideas, not as an animation file to import.

Start with a READ-ONLY audit:
- identify the current R6 rig and its joints,
- list existing animation assets/actions,
- identify the current Roblox movement controller and scripts if the project is available,
- report missing assets and technical constraints.

Do not modify files during the audit. After reporting, propose a staged implementation plan for the locomotion foundation. Preserve existing work and ask before destructive changes. Use the hybrid movement direction: smooth, weighted natural motion with responsive anime-action bursts.
