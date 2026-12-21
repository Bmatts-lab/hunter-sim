HUNTER SIM for Mac - EXPERIMENTAL
=================================
This version was built on a Windows PC. If something goes wrong, please say what you saw.

Needs: an Apple Silicon Mac (M1 or later) with macOS 13 or newer, or an Intel Mac with macOS 11 or newer.
Apple Silicon is best. The newer your macOS, the better the odds: part of the game was built for macOS 26.

First start
  1. Unzip, and drag "Hunter Sim" to Applications.
  2. Double-click it. macOS says it can't check the app, because it isn't registered with Apple. Click Done.
  3. Open System Settings > Privacy & Security, scroll down, and click "Open Anyway" next to Hunter Sim.
     You only do this once per version. (Older macOS: right-click the app and choose Open.)

If it won't open that way, open Terminal, paste this line and press Return, then double-click the game:
  xattr -dr com.apple.quarantine "/Applications/Hunter Sim.app"

If it crashes or the picture is wrong, start it once in OpenGL mode from Terminal:
  open -n "/Applications/Hunter Sim.app" --args --rendering-method gl_compatibility
If that works, choose "Older Macs (OpenGL)" in Settings > Graphics mode.

Your hunter, money and settings are kept on this Mac, not inside the app:
  ~/Library/Application Support/Godot/app_userdata/Hunter Sim
So replacing the app with a newer version keeps your progress. When a new version is out, the main menu
shows a button that opens the download page.

The controls are the same as on Windows: see "README - How to play.txt". A mouse is strongly recommended.
