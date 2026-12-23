R = "E:/Claude/hunter-godot/"
def edit(f, pairs):
    s = open(R + f, encoding="utf-8", newline="").read(); crlf = "\r\n" in s; s = s.replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (f, s.count(a), a[:70]); s = s.replace(a, b)
    open(R + f, "w", encoding="utf-8", newline="").write(s.replace("\n", "\r\n") if crlf else s)
edit("project/scripts/autotest.gd", [('			var a = an.put(k, i < 3, spot + Vector3(0, 0, 0), 0.0, "stand"); a.queue_free(); an.deer.erase(a)\n', '')])
edit("CHANGELOG.md", [("## 0.21.0 — 2026-12-23\n", "## 0.21.0 — 2026-12-23\n- **Moose, bighorn sheep and pronghorn.** Moose wade in the bogs and lakes at Loon Lake. They live alone, and a big bull weighs 1,200 lb. On Granite Peaks, bighorn sheep keep to the steep slopes and run uphill when you scare them, and pronghorn stand out in the open, where they see you from far away and run faster than anything else. A bull moose grunts in the morning and evening, and may answer your grunt call. If you have hunted these reserves before, the new animals move in once; what you shot stays gone.\n"),
    ("29 things to work toward", "31 things to work toward")])
edit("README - How to play.txt", [("mule deer, Rocky Mountain elk, grizzly and black bear", "mule deer, Rocky Mountain elk, bighorn sheep, pronghorn, grizzly and black bear"),
    ("white-tailed deer, black bear, elk, wild turkey", "white-tailed deer, moose, black bear, elk, wild turkey"),
    ("lists 29 things to work toward", "lists 31 things to work toward"),
    ("Elk and bear want the .300 Magnum, .30-06 or 6.5 Creedmoor.", "Elk, moose and bear want the .300 Magnum, .30-06 or 6.5 Creedmoor.")])
edit("project/CREDITS.md", [('https://sketchfab.com/3d-models/787834f9caa2474d9f1814b807c072d7\n', '''https://sketchfab.com/3d-models/787834f9caa2474d9f1814b807c072d7
- "Moose Animated Cel Shading 3D Model" by WildMesh 3D — CC BY 4.0 — https://sketchfab.com/3d-models/33ce37106a24493ba4a6a6e2a9433bb6
- "Pronghorn Animated Cel Shading 3D Model" by WildMesh 3D — CC BY 4.0 — https://sketchfab.com/3d-models/f2f60199a0614a438cd8c0432c1b3b8d
- "BigHorn Animated Cel Shading 3D Model" by WildMesh 3D — CC BY 4.0 — https://sketchfab.com/3d-models/af8f7d0ad22e4bebbf14772e54a74523
'''), ("Models were resized, re-oriented and re-coloured for the game;", "Models were resized, re-oriented and re-coloured for the game; the moose, pronghorn and bighorn got new coats (smoothed, re-coloured, hair added) and separate horns for males and females (tools/build_big_game.py);")])
