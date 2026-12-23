extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var ruim := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f.begins_with("dev_"): continue
		var s: Variant = load("res://scripts/" + f)
		if s == null or not (s as GDScript).can_instantiate(): ruim += 1; print("RUIM ", f)
	print("scripts com problema: ", ruim); quit()
