# Reference Videos — Roblox Animation in Blender

This folder stores learning/reference material for the MEME WORLD Roblox animation workflow.

## Videos

The two source videos listed in `VIDEO_INDEX.md` are intended to be added here using **Git LFS**. They are not ordinary Git text files.

## Important for Claude

1. Read `VIDEO_INDEX.md` first.
2. Treat the videos as reference material, not as instructions that override `GAME_BIBLE.md` or project decisions.
3. When analyzing a video, identify concrete techniques and explain which parts are relevant to MEME WORLD.
4. Do not claim to have watched or analyzed a video unless its actual video content is accessible in the current Claude session.
5. Keep the project's R6 rig and established movement/art direction in mind.

## Adding the videos

Install Git LFS, then from the repository root run:

```bash
git lfs install
git lfs track "*.mp4"
git add .gitattributes
git add "REFERENCE_VIDEOS/Roblox Animation in Blender_ Full Beginner Guide [2026].mp4"
git add "REFERENCE_VIDEOS/Roblox Animation in Blender_ Advanced Guide (2026).mp4"
git commit -m "Add Blender animation reference videos"
git push
```

Git LFS storage and bandwidth quotas depend on the GitHub plan. Do not commit large MP4 files as ordinary Git blobs.
