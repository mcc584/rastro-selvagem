extends SceneTree
func _init() -> void:
	var V: GDScript = load("res://scripts/vitrine.gd"); var r := []
	for w in [640, 800, 960, 1024, 1152, 1280, 1366, 1440, 1600, 1680, 1768, 1920, 2560, 3440, 3840]: if V._coluna_ruim(w): r.append(w)
	print("ruins ", r, " esperado [960, 1680, 1768, 1920, 3840]"); quit()
