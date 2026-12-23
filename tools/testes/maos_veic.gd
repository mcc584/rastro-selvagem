extends SceneTree
## Mede se as mãos do motorista chegam às manoplas e ao volante de verdade, em várias posições da direção.
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var certos := 0; var ruins := 0
	for m: String in ["quadriciclo", "jipe"]:
		var c := Corpo.new(); root.add_child(c); c.montar(false); c.assento = "quad" if m == "quadriciclo" else "jipe"; var d := PropLib.info(m); var a := ArmaLib.vec(d.assentos[0])
		for v: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			c.volante = v; for k in 40: c.pose(0.02)
			for i in 2:
				var s: String = "LR"[i]; var lado := -1.0 if i == 0 else 1.0; var e: Dictionary = c._js.eixos; var palma: Vector3 = c.P["mao" + s] + (c.Q["mao" + s] as Quaternion) * (ArmaLib.vec(e["eixo" + s]) * 0.078 + ArmaLib.vec(e["palma" + s]) * 0.022)
				var g := PropLib.giro_direcao(m, v if m == "quadriciclo" else clampf(v, -0.5, 0.5)); var o := ArmaLib.vec(d.guidao if m == "quadriciclo" else d.volante); var alvo: Vector3
				if m == "quadriciclo": var p := ArmaLib.vec(d.manopla) - o; alvo = o + g * Vector3(p.x * lado, p.y, p.z) - a
				else: alvo = o + g * ((Vector3.RIGHT * lado * cos(0.30) + Vector3(0, cos(0.42), -sin(0.42)) * sin(0.30)) * 0.185) - a
				var dist := palma.distance_to(alvo); var cot: float = (c.P["braco" + s] as Vector3).distance_to(c.P["mao" + s]); var bom := dist < 0.045
				if bom: certos += 1
				else: ruins += 1
				print("%s volante %+.1f mão %s: palma a %.1f cm do centro do tubo, braço esticado %.2f m%s" % [m, v, s, dist * 100.0, cot, "" if bom else "   FALHOU"])
		c.queue_free()
	print("%d certos, %d errados" % [certos, ruins]); quit()
