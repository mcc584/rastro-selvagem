extends "base.gd"
## Conta triângulos e instâncias por grupo num ponto do mapa, sem desenhar. --pos=x:z:yaw[|...] --quals=1,2
func tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i); var ix: Variant = a[Mesh.ARRAY_INDEX]; n += (ix.size() if ix is PackedInt32Array and ix.size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n
var _mem := {}
func t_(m: Mesh) -> int:
	if m == null: return 0
	if not _mem.has(m): _mem[m] = tris(m)
	return _mem[m]
func roda() -> void:
	var cf: Node = root.get_node("Cfg")
	for ql: String in arg("quals", "2").split(","):
		cf.quality = int(ql); cf.apply()
		if j == null: await abre(arg("mapa", "serra"), 9.0, "limpo")
		else: cf.changed.emit(); await quadros(5)
		for ps: String in arg("pos", "326:230:0").split("|"):
			var q := ps.split(":"); var e: Node3D = j.eu; e.colocar(Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[2]))), Vector3(float(q[0]), j.land.height(float(q[0]), float(q[1])), float(q[1])))); await fisica(4)
			j._mundo(0.016, e.cam.global_position, true); j.fauna.mostrar_tudo(e.cam.global_position); await quadros(4)
			var fr: Array[Plane] = e.cam.get_frustum(); var sm := {}; var som_t := 0; var som_s := 0
			for g: Node in root.find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				if not gi.is_visible_in_tree(): continue
				var n := 0; var inst := 1; var ab: AABB
				if gi is MeshInstance3D: n = t_(gi.mesh)
				elif gi is MultiMeshInstance3D and gi.multimesh: inst = gi.multimesh.instance_count if gi.multimesh.visible_instance_count < 0 else gi.multimesh.visible_instance_count; n = t_(gi.multimesh.mesh) * inst
				if n == 0:
					if gi is MultiMeshInstance3D and str(gi.name).begins_with("perto"): print("zero: ", gi.name, " inst ", inst, " tri ", t_(gi.multimesh.mesh))
					continue
				ab = gi.global_transform * gi.get_aabb(); var dentro := true
				for p in fr:
					var alg := false
					for k in 8: if not p.is_point_over(ab.get_endpoint(k)): alg = true; break
					if not alg: dentro = false; break
				var sombra: bool = gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and ab.get_center().distance_to(e.cam.global_position) - ab.size.length() * 0.5 < float(cf.preset().sombra)
				var gr := str(gi.get_parent().name); if gi.get_parent().get_script(): gr = (gi.get_parent().get_script() as Script).resource_path.get_file()
				if gi is MultiMeshInstance3D: gr += " mm"
				if not sm.has(gr): sm[gr] = [0, 0, 0, 0]
				sm[gr][0] += 1
				if dentro: sm[gr][1] += n; sm[gr][3] += inst; som_t += n
				if sombra: sm[gr][2] += n; som_s += n
			print("== %s %s q%s: na tela %.2f M tris, sombra %.2f M tris" % [arg("mapa", "serra"), ps, ql, som_t / 1e6, som_s / 1e6]); var ks := sm.keys(); ks.sort_custom(func(a: String, b: String) -> bool: return sm[a][1] + sm[a][2] > sm[b][1] + sm[b][2])
			for k: String in ks.slice(0, 40): print("   %-26s nós %4d  tela %7.3f M  sombra %7.3f M  inst %d" % [k.left(26), sm[k][0], sm[k][1] / 1e6, sm[k][2] / 1e6, sm[k][3]])
	ok(true, "")
