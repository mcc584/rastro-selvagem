extends "base.gd"
## Confere o ajuste automático da resolução: só baixa depois de nove segundos ruins seguidos, para no último degrau e respeita o limite de 30.
func _simula(fps: float, seg: float) -> int:
	var n := 0; var c: Node = root.get_node("Cfg"); var t := 0.0
	while t < seg: t += 1.0 / fps; if c.vigia(1.0 / fps): n += 1
	return n
func certo(s: String, c: bool, x := "") -> void: ok(c, s + " " + x)
func _zera(limite := 0) -> void:
	var c: Node = root.get_node("Cfg"); c.auto = true; c.quality = 2; c.scale = 0; c.limite = limite; c._espera = 0.0; c._ruim = 0; c._vt = 0.0; c._vn = 0
func roda() -> void:
	var c: Node = root.get_node("Cfg"); var g := [c.auto, c.scale, c.limite, c.quality]
	_zera(); certo("60 fps não mexe", _simula(60.0, 120.0) == 0 and c.scale == 0)
	_zera(); certo("8 s lentos não mexem", _simula(25.0, 8.0) == 0 and c.scale == 0)
	_zera(); certo("10 s lentos baixam um degrau", _simula(25.0, 10.0) == 1 and c.scale == 1, "escala %d" % c.scale)
	_zera(); var a := _simula(25.0, 6.5); a += _simula(60.0, 3.2); a += _simula(25.0, 6.5); certo("lentidão com pausa não conta", a == 0, "%d" % a)
	_zera(); var p := _simula(22.0, 300.0); certo("lento o tempo todo desce até o fim e para", p == 7 and c.quality == 0 and c.scale == c.SCALES.size() - 1, "%d degraus, qualidade %d, escala %d" % [p, c.quality, c.scale])
	_zera(); certo("muito lento derruba a qualidade direto", _simula(12.0, 11.0) == 1 and c.quality == 1 and c.scale == 0, "qualidade %d escala %d" % [c.quality, c.scale])
	_zera(); c.quality = 0; c.scale = 3; certo("no mínimo não faz mais nada", _simula(10.0, 60.0) == 0)
	_zera(1); certo("com limite de 30 quadros, 30 é normal", _simula(30.0, 60.0) == 0)
	_zera(1); certo("com limite de 30 quadros, 20 é lento", _simula(20.0, 12.0) == 1)
	_zera(); c.auto = false; certo("desligado não mexe", _simula(10.0, 60.0) == 0)
	c.auto = g[0]; c.scale = g[1]; c.limite = g[2]; c.quality = g[3]; c.save()
