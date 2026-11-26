extends SceneTree
## Writes ../THIRD_PARTY_LICENSES.txt: Godot's MIT license plus the licenses of the libraries built into the engine.
## The Godot docs ask every shipped game to include this. Run: Godot --headless --path . --script res://tools/write_licenses.gd

func _initialize() -> void:
	var t := "THIRD-PARTY LICENSES\n====================\n\nHunter Sim is built with the Godot Engine and the Terrain3D plugin.\nArt and sound credits are in CREDITS.md.\n\n"
	t += "----------------------------------------------------------------------\nGodot Engine\n----------------------------------------------------------------------\n"
	t += "This game uses Godot Engine, available under the following license:\n\n" + Engine.get_license_text() + "\n\n"
	var tl := FileAccess.get_file_as_string("res://addons/terrain_3d/LICENSE.txt")
	if tl == "": tl = FileAccess.get_file_as_string("res://addons/terrain_3d/LICENSE")
	t += "----------------------------------------------------------------------\nTerrain3D\n----------------------------------------------------------------------\n" + tl + "\n\n"
	t += "----------------------------------------------------------------------\nComponents built into the Godot Engine\n----------------------------------------------------------------------\n"
	for c in Engine.get_copyright_info():
		t += "\n- " + str(c.name) + "\n"
		for p in c.parts:
			t += "  License: " + str(p.license) + "\n"
			for cp in p.copyright: t += "  Copyright " + str(cp) + "\n"
	var lic := Engine.get_license_info()
	t += "\n\n----------------------------------------------------------------------\nLicense texts\n----------------------------------------------------------------------\n"
	for k in lic:
		t += "\n=== " + str(k) + " ===\n" + str(lic[k]) + "\n"
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../THIRD_PARTY_LICENSES.txt"), FileAccess.WRITE)
	f.store_string(t); f.close()
	print("wrote licenses, chars=", t.length(), " terrain3d=", tl.length())
	quit()
