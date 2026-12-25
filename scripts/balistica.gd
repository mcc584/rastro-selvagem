class_name Balistica
extends Node3D
## Projéteis em voo: arrasto, gravidade e vento, e tudo o que eles podem acertar.

signal acertou(q: Dictionary)          # {b, r, mun, dist, p, dir, quem, tiro}: só dos tiros deste jogador
signal impacto(tipo: String, p: Vector3)
const PASSO := 1.0 / 240.0
const DESVIO := 0.03                   # rad: até quanto o projétil muda de rumo ao atravessar um animal
const FOLGA := 0.5                     # metros em volta dos bagos de um disparo. Arrasto, vento e gravidade os tiram da reta em menos de 2 cm por quadro, no temporal
var land: Land
var flora: Flora
var ceu: Ceu
var fauna: Fauna
var fx: Efeitos
var voos: Array = []
var flechas: Array = []                # flechas fincadas que dá para pegar de volta: {no, mun}
var tiros := 0                         # disparos desta caçada, os meus e os dos amigos: cada um tem o seu número
var _lascas := 0                       # impactos em tronco e em pedra neste quadro: Efeitos tem três emissores de cada, e o quarto só apagaria um dos primeiros
var _pos := 0
var _perto := {}                       # só durante o quadro: disparo de chumbo -> os animais que os bagos dele alcançam
static var _anda := {}                 # munição -> metros já andados em cada PASSO dos primeiros 3 s de voo

class Voo extends RefCounted:
	var p: Vector3
	var v: Vector3
	var o: Vector3
	var mun := ""
	var cb := 0.4
	var quem := 0
	var meu := true
	var t := 0.0
	var resto := 0.0
	var furou := {}
	var no: Node3D
	var bago := false
	var tiro := 0
	var mata: Flora.Mata             # chumbo: as plantas em volta da linha do disparo, a mesma lista para todos os bagos dele

func setup(l: Land, fl: Flora, c: Ceu, fa: Fauna, e: Efeitos) -> void: land = l; flora = fl; ceu = c; fauna = fa; fx = e

## Dispara e devolve o número do tiro. dir já inclui a elevação do cano. meu=false desenha o tiro de outro jogador sem ferir.
func disparar(o: Vector3, dir: Vector3, mun: String, quem: int, meu: bool, disp := 0.0, semente := 0, forca := 1.0) -> int:
	var q: Dictionary = Armas.MUN[mun]; var n := int(q.get("bagos", 1)); var r := RandomNumberGenerator.new(); r.seed = semente if semente != 0 else randi(); var lado := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.98 else Vector3.RIGHT; var cima := lado.cross(dir); tiros += 1; var mata := Flora.Mata.new(o, dir, deg_to_rad(float(q.abre)) + DESVIO) if n > 1 else null
	for i in n:
		var ab := deg_to_rad(float(q.get("abre", 0.0))) if n > 1 else deg_to_rad(disp); var a := r.randf() * TAU; var k := sqrt(r.randf()) * ab; var w := Voo.new(); w.o = o; w.p = o; w.v = (dir + (lado * cos(a) + cima * sin(a)) * tan(k)).normalized() * float(q.v0) * forca * r.randfn(1.0, 0.004); w.mun = mun; w.cb = q.cb; w.quem = quem; w.meu = meu; w.bago = n > 1 and i > 0; w.tiro = tiros; w.mata = mata
		if q.has("flecha"): w.no = ArmaLib.make("flecha"); add_child(w.no); w.no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; _alinhar(w)
		voos.append(w)
	return tiros

## Segundos que o bago leva para chegar a essa distância, sem vento.
static func demora(mun: String, dist: float) -> float:
	if not _anda.has(mun):
		var l := PackedFloat32Array(); var p := Vector3.ZERO; var v := Vector3(0, 0, -float(Armas.MUN[mun].v0))
		while l.size() < 720: l.append(p.length()); var n := Armas.passo(p, v, Vector3.ZERO, Armas.MUN[mun].cb, PASSO); p = n[0]; v = n[1]
		_anda[mun] = l
	return (_anda[mun] as PackedFloat32Array).bsearch(dist) * PASSO

func _alinhar(w: Voo) -> void:
	var d := w.v.normalized(); w.no.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT), w.p)

func _physics_process(dt: float) -> void:
	_lascas = 0; _pos = 0; _separar(dt)
	for i in range(voos.size() - 1, -1, -1):
		var w: Voo = voos[i]
		if _voar(w, dt):
			voos.remove_at(i)
	_perto.clear()

## Cada bago confere só os animais que o disparo dele alcança neste quadro, e não todos os desenhados. A lista é refeita a cada quadro, de onde os bagos e os
## animais estão agora: enquanto o chumbo voa eles andam e viram, e o bago que atravessa um deles fica para trás e muda de rumo.
func _separar(dt: float) -> void:
	if fauna._na_tela.is_empty(): return
	var cx := {}
	for w: Voo in voos: if w.mata: cx[w.tiro] = (cx.get(w.tiro, AABB(w.p, Vector3.ZERO)) as AABB).expand(w.p).expand(w.p + w.v * (dt + PASSO))
	for n: int in cx: _perto[n] = fauna.na_caixa((cx[n] as AABB).grow(FOLGA))

func _voar(w: Voo, dt: float) -> bool:
	var a := w.p; var vw := ceu.vento(); var ven := Vector3(vw.x, 0, vw.y) * 9.0; w.resto += dt; var v0 := w.v
	while w.resto >= PASSO: w.resto -= PASSO; var n := Armas.passo(w.p, w.v, ven, w.cb, PASSO); w.p = n[0]; w.v = n[1]; w.t += PASSO
	var b := w.p; var seg := b - a; var L := seg.length()
	if L < 0.0001: return false
	# o que está no caminho neste quadro
	var t := INF; var que := ""; var k := land.ray(a, b, 2.0)
	if k != INF: t = k; que = "chao"
	if a.y < 6.0 + land.meta.hmax:
		var na := land.water(a.x, a.z); var nb := land.water(b.x, b.z)
		if nb > -900.0 and b.y < nb and (na < -900.0 or a.y >= na):
			var tw := clampf((a.y - nb) / maxf(a.y - b.y, 0.0001), 0.0, 1.0)
			if tw < t: t = tw; que = "agua"
	if w.mata:
		var x := flora.ray_bago(w.mata, a, b)
		if x < t: t = x; que = w.mata.que
	else:
		var fl := flora.ray(a, b)
		if not fl.is_empty() and fl.t < t: t = fl.t; que = "pedra" if (flora.kinds[fl.kind] as Dictionary).g == "pedra" else "tronco"
	var e := get_world_3d().direct_space_state if is_inside_tree() else null
	if e:
		var pr := PhysicsRayQueryParameters3D.create(a, b, 4 | 8); var h := e.intersect_ray(pr)
		if not h.is_empty(): var th := a.distance_to(h.position) / L; if th < t: t = th; que = "madeira" if (h.collider as CollisionObject3D).collision_layer & 4 else "metal"
	var hb := fauna.raio(a, a.lerp(b, minf(t, 1.0)), _perto.get(w.tiro, fauna._na_tela))
	if not hb.is_empty() and not w.furou.has(hb.b.id):
		var bi: Bicho = hb.b; var p: Vector3 = hb.p; var dist := w.o.distance_to(p); var vel := w.v.length(); var dir := seg / L; w.furou[bi.id] = true
		if fx: fx.sangue(p, -dir * 0.6 + Vector3(0, 0.5, 0), 0.8 if w.bago else 1.2)
		impacto.emit("carne", p); var r := Fauna.ferimento(bi, hb, w.mun, vel)
		if w.meu: acertou.emit({"b": bi, "r": r, "mun": w.mun, "dist": dist, "p": p, "dir": dir, "quem": w.quem, "osso": hb.osso, "tiro": w.tiro})
		var larg: float = float(hb.sai) - float(hb.t)
		if Armas.MUN[w.mun].has("flecha") or r.prof < larg - 0.01: _fim(w); return true
		w.p = p + dir * (larg + 0.05); w.v = w.v * clampf(1.0 - larg / maxf(r.prof / 0.75, 0.05), 0.25, 0.8); w.v = w.v.rotated(Vector3.UP, randf_range(-DESVIO, DESVIO))
		if fx: fx.solta("sangue", p + dir * larg, dir, 1.1)
		return false
	if t <= 1.0:
		var p := a.lerp(b, t); var dir := seg / L
		match que:
			"chao": if fx: fx.chao(p, 0.5 if w.bago else 1.0)
			"agua": if fx: fx.agua(p, 0.5 if w.bago else 1.0)
			"tronco": _lascas += 1; if fx and _lascas <= 3: fx.solta("lasca", p, -dir)
			"pedra": _pos += 1; if fx and _pos <= 3: fx.solta("pedra", p, -dir)
			"madeira": if fx: fx.solta("lasca", p, -dir)
			"metal": if fx: fx.solta("pedra", p, -dir)
		if not w.bago: impacto.emit(que, p)
		if w.no and que != "agua": _fincar(w, p, dir); return true
		_fim(w); return true
	if w.no: _alinhar(w)
	if not land.inside(w.p.x, w.p.z, -400.0) or w.t > 9.0 or w.v.length() < 25.0 and w.t > 1.0 and not w.no: _fim(w); return true
	if v0 == Vector3.ZERO: return true
	return false

func _fim(w: Voo) -> void:
	if w.no: w.no.queue_free(); w.no = null

func _fincar(w: Voo, p: Vector3, dir: Vector3) -> void:
	w.p = p - dir * 0.48; w.v = dir; _alinhar(w)
	if w.meu: flechas.append({"no": w.no, "mun": w.mun, "p": w.p})
	else: var n := w.no; get_tree().create_timer(60.0).timeout.connect(func() -> void: if is_instance_valid(n): n.queue_free())
	if flechas.size() > 20: (flechas[0].no as Node3D).queue_free(); flechas.pop_front()

func flecha_perto(p: Vector3, r := 1.9) -> Dictionary:
	for q: Dictionary in flechas: if (q.p as Vector3).distance_to(p) < r: return q
	return {}
