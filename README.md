# Hunter Sim

An open-world hunting simulator: four reserves (Pacific Northwest coast, Rocky Mountain high country,
Northwoods lakes, and a night-only high-plains predator map), deer, elk, bear, turkey, coyote, fox, bobcat and raccoon with sight, hearing and smell, tracking, calls, a lodge and
outfitter, and co-op multiplayer for up to 8 hunters. Hunter safety lessons, a walk-and-watch mode with a camera instead of a
gun, and full game controller and one-handed play. Made with Godot 4.7 and Terrain3D.

## Play

Download the latest `HunterSim-v…-windows.zip` from **[Releases](../../releases/latest)**, unzip it anywhere,
and run `HunterSim.exe`. The game updates itself from the main menu after that, and your progress is kept.
See `README - How to play.txt` (in the zip) for controls, multiplayer and the Tailscale setup.

## Build from source

1. Install Godot **4.7.2** (standard, not .NET) and put the console exe at
   `tools/godot/Godot_v4.7.2-stable_win64_console.exe` (the export template goes in `tools/godot/templates`).
2. The multiplayer hunter (`project/assets/characters/steve/hunter.glb`) is made from Mixamo files, which may not be
   redistributed, so it isn't in this repository. Sign in at https://www.mixamo.com, download the character "Steve"
   (FBX, T-pose) and the clips named in `project/tools/build_hunter_glb.py` (FBX, without skin, "In Place" for moving
   clips) into `downloads/mixamo/`, then run `blender -b --python project/tools/build_hunter_glb.py` (Blender 4.2+).
3. Import once: `tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path project --editor --quit`
4. Run: `Play Hunter Sim.bat`, or open `project/` in the editor.
5. Share build: bump `config/version` in `project/project.godot` (and the export preset), then run
   `Build Share Zip.bat`.

Automated tests: `Godot --path project -- autotest [reserve=cascade|granite|northwoods] [scenery|gear|hunt|stuck|lake|avatar|perf|pad|onehand|lessons|peace|…] out=<dir>`.

## Credits and licences

Every asset allows commercial use except three predator models (red fox, coyote, raccoon), which are
non-commercial and must be replaced before any sale. Models, textures and sounds are listed in `project/CREDITS.md`;
engine and add-on licences in `THIRD_PARTY_LICENSES.txt`. Changes per version: `CHANGELOG.md`.
