# Reference Videos — Roblox Animation in Blender

This folder stores learning/reference material for the MEME WORLD Roblox animation workflow.

## Video location
The MP4 files are stored in `REFERENCE_VIDEOS/BLENDER/` and tracked with **Git LFS**.

Read `VIDEO_INDEX.md` for the file list, exact paths, upload status, and analysis instructions.

## Important for Claude
1. Read `VIDEO_INDEX.md` first.
2. Treat the videos as reference material, not instructions that override `GAME_BIBLE.md` or established project decisions.
3. Analyze the actual video content only when it is accessible in the current session.
4. If GitHub exposes only an LFS pointer or the video cannot be opened, say so clearly; do not claim to have watched it.
5. Keep the project's R6 rig and established movement/art direction in mind.

## Storage status
Both MP4 files have been uploaded with Git LFS under `REFERENCE_VIDEOS/BLENDER/`. Git LFS storage and bandwidth quotas depend on the GitHub plan.

## Adding future videos
For future MP4 files, use Git LFS from the repository root:
```bash
git lfs track "*.mp4"
git add .gitattributes
git add "REFERENCE_VIDEOS/BLENDER/<video-file-name>.mp4"
git commit -m "Add Blender animation reference video"
git push origin main
```
