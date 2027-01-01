extends "base.gd"
## Vários amigos trazem o veículo para a mesma garagem: cada um nasce em um lugar livre, não dentro do outro, de uma parede, de uma árvore nem em cima de
## alguém, e anda. Em todos os postos do mapa, com a sala cheia (8 veículos).
const QUANTOS := 8
## O que encosta nas caixas do veículo, sem contar ele mesmo. Folga negativa: só conta quem está mesmo dentro.
func dentro(v: RigidBody3D) -> Array:
	var l := []; var e := j.get_world_3d().direct_space_state
	for c: Node in v.get_children():
		if not c is CollisionShape3D: continue
		var b := BoxShape3D.new(); b.size = (c.shape as BoxShape3D).size - Vector3.ONE * 0.06; var s := PhysicsShapeQueryParameters3D.new(); s.shape = b; s.transform = c.global_transform; s.collision_mask = 2 | 4 | 8; s.exclude = [v.get_rid()]
		for h: Dictionary in e.intersect_shape(s): l.append(h.collider)
	return l
func roda() -> void:
	if not await abre(arg("mapa", "savana")): ok(false, "abre o mapa"); return
	var e: Node3D = j.eu
	for k: int in j.veiculos.keys(): j.tirar_veiculo(k)
	for s: Dictionary in j.lugares.sites:
		var g: Transform3D = s.garagem; var perto := g.origin + g.basis.x * -6.0; e.colocar(Transform3D(g.basis, j.land.at(perto))); await fisica(6)
		for i in QUANTOS: j.veiculo_para(9000 + i, "jipe" if i % 3 else "quadriciclo", 9000 + i, g); await fisica(1)
		var l: Array = range(QUANTOS).map(func(i: int) -> RigidBody3D: return j.veiculos[9000 + i]); var de: Array = l.map(func(v: RigidBody3D) -> Vector3: return v.global_position)
		ok(Vector2(de[0].x - g.origin.x, de[0].z - g.origin.z).length() < 0.1, "%s: o primeiro fica na garagem" % s.nome)
		var presos := l.filter(func(v: RigidBody3D) -> bool: return not dentro(v).is_empty()); ok(presos.is_empty(), "%s: %d de %d veículos nasceram dentro de outra coisa" % [s.nome, presos.size(), QUANTOS])
		await fisica(90); var foi := 0.0
		for i in QUANTOS: var p: Vector3 = l[i].global_position - de[i]; foi = maxf(foi, Vector2(p.x, p.z).length())
		ok(foi < 0.5, "%s: parado, um veículo foi empurrado %.2f m" % [s.nome, foi]); var longe := 0.0
		for p: Vector3 in de: longe = maxf(longe, p.distance_to(g.origin))
		ok(longe < 25.0, "%s: o mais longe fica a %.0f m da garagem" % [s.nome, longe]); print("%s: o mais longe a %.1f m" % [s.nome, longe])
		ok(l.all(func(v: RigidBody3D) -> bool: return j.land.depth(v.global_position.x, v.global_position.z) < 0.3), "%s: ninguém nasce na água" % s.nome)
		for k: int in j.veiculos.keys(): j.tirar_veiculo(k)
		await fisica(3)
	# dois na sede, como no começo de toda caçada com amigos: os dois andam
	var g: Transform3D = j.lugares.sites[0].garagem
	for par: Array in [["jipe", "quadriciclo"], ["quadriciclo", "jipe"], ["jipe", "jipe"], ["quadriciclo", "quadriciclo"]]:
		for qual in 2:
			j.veiculo_para(9000, par[0], 9000, g); j.veiculo_para(9001, par[1], 9001, g); await fisica(30); var v: RigidBody3D = j.veiculos[9000 + qual]
			e.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * -1.8)); j._pedir_banco(v, 0); await fisica(5); ok(e.veic == v, "senta no %s" % v.modelo)
			var p0 := v.global_position; Input.action_press("frente"); await fisica(150); Input.action_release("frente"); var foi := p0.distance_to(v.global_position); ok(foi > 6.0, "%s e %s na mesma garagem: o %dº andou só %.1f m" % (par + [qual + 1, foi]))
			v.vel = 0.0; j.sair_veiculo(); for k: int in j.veiculos.keys(): j.tirar_veiculo(k)
			await fisica(3)
	# alguém parado na vaga não leva o veículo na cabeça, e trocar o próprio veículo usa o mesmo lugar
	e.colocar(Transform3D(g.basis, j.land.at(g.origin))); await fisica(5); j.veiculo_para(9000, "jipe", 9000, g); await fisica(5); var d: Vector3 = j.veiculos[9000].global_position - e.global_position; ok(Vector2(d.x, d.z).length() > 1.5, "o veículo nasceu em cima de quem estava na garagem"); var onde: Vector3 = j.veiculos[9000].global_position
	j.veiculo_para(9000, "quadriciclo", 9000, g); await fisica(5); ok(j.veiculos[9000].global_position.distance_to(onde) < 1.0, "trocar de veículo usa a mesma vaga")
