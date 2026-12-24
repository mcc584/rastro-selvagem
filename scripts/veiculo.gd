class_name Veiculo
extends RigidBody3D
## Quadriciclo e jipe: suspensão nas quatro rodas sobre o relevo, tração 4x4, bancos, faróis e danos.
## Quem dirige simula; os outros computadores só acompanham.

signal bateu(forca: float)
const G := 9.81
const DADOS := {
	"quadriciclo": {"massa": 330.0, "max": 20.5, "re": 5.5, "forca": 3300.0, "freio": 4300.0, "curso": 0.17, "hz": 2.0, "amort": 0.42, "vira": 0.60, "cm": Vector3(0, 0.38, 0.02), "vau": 0.75, "som": 135.0, "arrasto": 0.75,
		"caixas": [[Vector3(0.62, 0.42, 1.65), Vector3(0, 0.62, 0.0)], [Vector3(0.80, 0.12, 0.5), Vector3(0, 0.88, -0.70)]], "teto": [Vector3(0, 1.24, -0.46), Vector3(0.45, 0.8, -0.8), Vector3(-0.45, 0.8, -0.8), Vector3(0.45, 0.8, 0.8), Vector3(-0.45, 0.8, 0.8)], "sai": [Vector3(-1.15, 0, 0.1), Vector3(1.15, 0, 0.3)], "cam": [4.1, 1.55], "rpm": [1300.0, 7200.0], "marchas": 3},
	"jipe": {"massa": 1420.0, "max": 24.0, "re": 6.5, "forca": 11500.0, "freio": 19000.0, "curso": 0.20, "hz": 1.75, "amort": 0.40, "vira": 0.58, "cm": Vector3(0, 0.55, 0.0), "vau": 1.05, "som": 185.0, "arrasto": 1.5,
		"caixas": [[Vector3(1.50, 0.62, 3.75), Vector3(0, 0.88, -0.05)], [Vector3(1.35, 0.80, 2.1), Vector3(0, 1.55, 0.65)]], "teto": [Vector3(0.6, 2.00, 0.55), Vector3(-0.6, 2.00, 0.55), Vector3(0.65, 1.8, -0.31), Vector3(-0.65, 1.8, -0.31), Vector3(0.75, 1.2, 1.7), Vector3(-0.75, 1.2, 1.7), Vector3(0.6, 1.1, -1.7), Vector3(-0.6, 1.1, -1.7)], "sai": [Vector3(-1.55, 0, 0.1), Vector3(1.55, 0, 0.1), Vector3(-1.55, 0, 1.0), Vector3(1.55, 0, 1.0)], "cam": [6.4, 2.5], "rpm": [800.0, 4600.0], "marchas": 4},
}
var id := 0
var modelo := ""
var dono := 0                       # jogador que comprou
var land: Land
var lugares: Lugares
var d := {}
var no: Node3D
var motorista := 0                  # id do jogador ao volante (0 = ninguém)
var ocupa := {}                     # banco -> jogador
var meu := false                    # simulado aqui
var acel := 0.0
var freia := 0.0
var vira := 0.0
var mao := true
var ligado := false
var farol := false
var volante := 0.0
var vel := 0.0                      # m/s para a frente
var rpm := 0.0
var marcha := 1
var patina := 0.0
var afogado := 0.0
var virado := 0.0
var superf := 0                     # 0 relva, 1 terra, 2 pedra, 3 areia, 4 água
var na_agua := false
var ult_v := Vector3.ZERO
var rodas: Array = []               # {p, no, dir, comp, ant, giro, chao, y0}
var net_p := Vector3.ZERO
var net_q := Quaternion.IDENTITY
var net_v := Vector3.ZERO
var net_t := 9.0
var _compasso := Compasso.new()
var _de := 0                           # de quem é a hora que está no compasso
var _luzes: Array[SpotLight3D] = []
var _re := false
var _raio := 0.3

func setup(m: String, l: Land, lu: Lugares) -> void:
	modelo = m; land = l; lugares = lu; d = DADOS[m]; var i := PropLib.info(m); _raio = i.raio; mass = d.massa; center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = d.cm; collision_layer = 8; collision_mask = 2 | 4 | 8; can_sleep = false; continuous_cd = true; linear_damp_mode = DAMP_MODE_REPLACE; angular_damp_mode = DAMP_MODE_REPLACE; linear_damp = 0.0; angular_damp = 0.35; contact_monitor = true; max_contacts_reported = 4
	var pm := PhysicsMaterial.new(); pm.friction = 0.35; pm.bounce = 0.05; physics_material_override = pm
	for q: Array in d.caixas: var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = q[0]; b.margin = 0.03; c.shape = b; c.position = q[1]; add_child(c)
	no = PropLib.make(m); add_child(no)
	for n: Node in no.find_children("*", "MeshInstance3D", true, false): (n as MeshInstance3D).visibility_range_end = 900.0
	for k: String in ["roda_fe", "roda_fd", "roda_te", "roda_td"]: var p := ArmaLib.vec(i.rodas[k]); rodas.append({"p": p, "no": PropLib.part(no, k), "dir": k.begins_with("roda_f"), "comp": 0.0, "ant": 0.0, "giro": 0.0, "chao": false, "carga": 0.0})
	var f := ArmaLib.vec(i.farol)
	for s: float in [-1.0, 1.0]:
		var l3 := SpotLight3D.new(); l3.position = f + Vector3(s * (0.10 if m == "quadriciclo" else 0.33), 0, -0.06); l3.rotation = Vector3(-0.07, -s * 0.03, 0); l3.spot_range = 62.0; l3.spot_angle = 33.0; l3.spot_attenuation = 0.9; l3.spot_angle_attenuation = 0.8; l3.light_energy = 9.0; l3.light_color = Color(1.0, 0.95, 0.85); l3.shadow_enabled = s < 0.0; l3.visible = false; l3.distance_fade_enabled = true; l3.distance_fade_begin = 220.0; l3.distance_fade_length = 60.0; add_child(l3); _luzes.append(l3)

func colocar(t: Transform3D) -> void:
	var p := t.origin; var y := land.height(p.x, p.z)
	if lugares: y = maxf(y, lugares.piso(p.x, p.z, p.y + 1.0))
	var n := land.normal(p.x, p.z, 1.6); var b := Basis(Quaternion(Vector3.UP, n)) * t.basis.orthonormalized(); global_transform = Transform3D(b.orthonormalized(), Vector3(p.x, y + 0.06, p.z)); linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; ult_v = Vector3.ZERO; reset_physics_interpolation()
	for r: Dictionary in rodas: r.ant = d.curso; r.comp = d.curso

func assumir(on: bool) -> void:
	meu = on; freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; freeze = not on; net_p = global_position; net_q = global_basis.get_rotation_quaternion(); net_t = 0.0

func assento(b: int) -> Transform3D: return global_transform * Transform3D(Basis.IDENTITY, ArmaLib.vec(PropLib.info(modelo).assentos[b]))
func bancos() -> int: return PropLib.info(modelo).assentos.size()
func banco_livre(volante_primeiro := true) -> int:
	for b in bancos(): if not ocupa.has(b) and (b > 0 or volante_primeiro): return b
	return -1
func pose_de(b: int) -> String: return ("quad" if b == 0 else "quad_g") if modelo == "quadriciclo" else ("jipe" if b == 0 else "jipe_p")

## Lugar seguro para descer.
func saida(b: int) -> Vector3:
	var l: Array = d.sai; var e := get_world_3d().direct_space_state
	for k in l.size():
		var q: Vector3 = global_transform * (l[(b + k) % l.size()] as Vector3); q.y = maxf(land.height(q.x, q.z), lugares.piso(q.x, q.z, global_position.y + 0.8)); var s := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.27; c.height = 1.2; s.shape = c; s.collision_mask = 2 | 4 | 8; s.transform = Transform3D(Basis.IDENTITY, q + Vector3(0, 1.05, 0))
		if absf(q.y - global_position.y) < 1.6 and e.intersect_shape(s, 1).is_empty(): return q
	var t := global_position + Vector3(0, 1.4, 0); return t

func _aderencia(x: float, z: float, wy: float) -> float:
	var ro := land.cover(x, z, 5); var ar := land.cover(x, z, 3); var te := land.cover(x, z, 2) + land.cover(x, z, 4); var mol := molhado; superf = 2 if ro > 0.5 else (3 if ar > 0.45 else (1 if te > 0.45 else 0))
	if wy > 0.12: superf = 4
	var mu := 0.86 if ro > 0.5 else (0.58 if ar > 0.45 else (0.84 if te > 0.45 else 0.76)); return mu * lerpf(1.0, 0.74, mol) * (0.8 if wy > 0.12 else 1.0)
var molhado := 0.0

func _physics_process(dt: float) -> void:
	if not meu: _seguir(dt); return
	var x := global_transform; var fr := -x.basis.z; var up := x.basis.y; vel = linear_velocity.dot(fr); var v := linear_velocity.length(); var c: float = d.curso; var m4 := mass * 0.25; var k: float = m4 * pow(TAU * float(d.hz), 2.0); var am: float = 2.0 * float(d.amort) * sqrt(k * m4); var parado := motorista == 0
	var dv := (linear_velocity - ult_v).length()
	if dv > 2.6 and get_contact_count() > 0: bateu.emit(dv)
	ult_v = linear_velocity
	# água e motor
	var ag := land.water(x.origin.x, x.origin.z); var fundo := ag - (x.origin.y + 0.05); na_agua = fundo > 0.05 and ag > -900.0
	if fundo > float(d.vau) and ag > -900.0: afogado = 4.0
	elif afogado > 0.0: afogado -= dt
	ligado = not parado and afogado <= 0.0
	var ac := acel if ligado else 0.0; var br := freia
	if parado: br = 1.0; ac = 0.0
	elif vel > 0.8 and acel < -0.05: br = -acel; ac = 0.0
	elif vel < -0.8 and acel > 0.05: br = acel; ac = 0.0
	if mao and not parado and absf(acel) < 0.05: br = maxf(br, 0.8)
	var lim: float = float(d.vira) * lerpf(1.0, 0.24, smoothstep(3.0, 19.0, absf(vel))); volante = move_toward(volante, vira, dt * (2.6 if signf(vira) == signf(volante) or vira == 0.0 else 4.6)); var ang := -volante * lim; var cheios := 0; var pat := 0.0
	var top: float = d.max if ac >= 0.0 else d.re; var fmax: float = d.forca; var tr := ac * fmax * clampf(1.0 - pow(clampf(absf(vel) / top, 0.0, 1.2), 3.0), 0.0, 1.0) * (1.0 / maxf(absf(vel) / 7.0, 1.0)) if ligado else 0.0
	for i in 4:
		var r: Dictionary = rodas[i]; var pr: Vector3 = r.p; var top_p := x * (pr + Vector3(0, c * 0.5, 0)); var hy := land.height(top_p.x, top_p.z); var n := land.normal(top_p.x, top_p.z, 0.8); var pf := lugares.piso(top_p.x, top_p.z, top_p.y - _raio, 0.35) if lugares else hy
		if pf > hy + 0.02: hy = pf; n = Vector3.UP
		# distância do cubo ao chão ao longo do eixo vertical do carro
		var alt := (top_p.y - hy) * n.y / maxf(up.dot(n), 0.25); var comp := c * 1.5 + _raio - alt; r.chao = up.dot(n) > 0.2 and comp > 0.0
		if not r.chao: r.comp = 0.0; r.ant = 0.0; r.carga = 0.0; r.giro = float(r.giro) + (vel / _raio) * dt; continue
		cheios += 1; comp = minf(comp, c * 1.9); var cv := clampf((comp - float(r.ant)) / dt, -4.0, 4.0); r.ant = comp; r.comp = comp; var viz: Dictionary = rodas[i ^ 1]; var fz := k * (comp - c + m4 * G / k) + am * cv + (comp - float(viz.comp)) * k * 0.35
		if comp > c * 1.55: fz += k * 7.0 * (comp - c * 1.55)
		fz = clampf(fz, 0.0, m4 * G * 5.0); r.carga = fz; var q := Vector3(top_p.x, hy, top_p.z); var rel := q - x.origin; apply_force(n * fz, rel)
		var f := fr.rotated(up, ang) if r.dir else fr; f = (f - n * f.dot(n)).normalized(); var s := f.cross(n); var vp := linear_velocity + angular_velocity.cross(q - x * center_of_mass); var vl := vp.dot(s); var vf := vp.dot(f); var mu := _aderencia(q.x, q.z, fundo + 0.05) * 1.12
		var fy := -vl * m4 / dt * 0.42; var fx := tr * 0.25; if br > 0.01: fx += clampf(-vf * m4 / dt * 0.42, -float(d.freio) * 0.25 * br, float(d.freio) * 0.25 * br)
		fx -= vf * fz * 0.0030 * (2.4 if superf == 3 else 1.0) + signf(vf) * minf(absf(vf) * 10.0, 1.0) * fz * (0.022 if superf != 3 else 0.055); var tot := Vector2(fx, fy); var lm := mu * fz
		if tot.length() > lm: pat = maxf(pat, clampf(tot.length() / maxf(lm, 1.0) - 1.0, 0.0, 1.5)); tot = tot.normalized() * lm * (0.93 if tot.length() > lm * 1.4 else 1.0)
		apply_force(f * tot.x + s * tot.y, rel + n * _raio * 0.55); r.giro = float(r.giro) + (vf / _raio + (signf(ac) * pat * 9.0 if ac != 0.0 else 0.0)) * dt
	patina = lerpf(patina, pat if v > 0.8 or absf(ac) > 0.3 else 0.0, 0.2)
	# carroceria no chão
	for p: Vector3 in d.teto:
		var q := x * p; var e := land.height(q.x, q.z) - q.y
		if e > 0.0: var vp := linear_velocity + angular_velocity.cross(q - x * center_of_mass); var nn := land.normal(q.x, q.z); apply_force(nn * (mass * G * clampf(e * 9.0, 0.0, 3.0) - vp.dot(nn) * mass * 1.4) - (vp - nn * vp.dot(nn)) * mass * 0.9, q - x.origin)
	apply_central_force(-linear_velocity * v * float(d.arrasto))
	if na_agua: var sub := clampf(fundo / 1.2, 0.0, 1.0); apply_central_force(-linear_velocity * mass * sub * 1.5 + Vector3.UP * mass * G * sub * 0.45); apply_torque(-angular_velocity * mass * sub * 0.8); var cr := land.current(x.origin.x, x.origin.z); apply_central_force(Vector3(cr.x, 0, cr.z) * mass * sub * 0.8)
	if cheios > 0 and up.y > 0.4: apply_torque(up.cross(Vector3.UP) * mass * 1.6 - Vector3(angular_velocity.x, 0, angular_velocity.z) * mass * 0.25)      # segura a tombada
	virado = virado + dt if up.y < 0.45 and v < 1.5 else 0.0
	if not land.inside(x.origin.x, x.origin.z, 30.0): apply_central_force(Vector3(-x.origin.x, 0, -x.origin.z).normalized() * mass * 14.0)
	_motor(dt, ac)

func _motor(dt: float, ac: float) -> void:
	var a: Array = d.rpm; var nm := int(d.marchas); var vv := absf(vel) + patina * 3.0; var tm: float = d.max; var alvo := 1
	for i in range(1, nm): if vv > tm * (float(i) / nm) * 0.92 + (0.6 if marcha > i else 1.4): alvo = i + 1
	marcha = alvo; var ini := tm * (marcha - 1.0) / nm * 0.55; var u := clampf((vv - ini) / (tm * float(marcha) / nm - ini), 0.0, 1.05); var q: float = lerpf(a[0], a[1], clampf(u * 0.86 + absf(ac) * 0.12, 0.0, 1.0)) if ligado else 0.0; rpm = lerpf(rpm, q, 1.0 - exp(-dt * 7.0))

func desvirar() -> void:
	var t := global_transform; var f := -t.basis.z; f.y = 0.0; if f.length() < 0.1: f = Vector3.FORWARD
	colocar(Transform3D(Basis.looking_at(f.normalized()), t.origin)); virado = 0.0

func _seguir(dt: float) -> void:
	net_t += dt; _compasso.aqui += dt; if net_t > 6.0 and motorista == 0: return
	var alvo := net_p + net_v * minf(net_t, 0.35); var p := global_position; p = alvo if p.distance_to(alvo) > 8.0 else p.lerp(alvo, 1.0 - exp(-dt * 11.0)); var q := global_basis.get_rotation_quaternion().slerp(net_q, 1.0 - exp(-dt * 11.0)); global_transform = Transform3D(Basis(q), p); vel = net_v.dot(-global_basis.z); ligado = motorista != 0 and afogado <= 0.0
	for r: Dictionary in rodas:
		var w := global_transform * ((r.p as Vector3) + Vector3(0, float(d.curso) * 0.5, 0)); var hy := land.height(w.x, w.z); var pf := lugares.piso(w.x, w.z, w.y - _raio, 0.35) if lugares else hy; r.comp = clampf(float(d.curso) * 1.5 + _raio - (w.y - maxf(hy, pf)), 0.0, float(d.curso) * 1.9); r.giro = float(r.giro) + vel / _raio * dt
	_motor(dt, acel)

func _process(_dt: float) -> void:
	var c: float = d.curso
	for r: Dictionary in rodas:
		var n: Node3D = r.no; n.position = (r.p as Vector3) + Vector3(0, float(r.comp) - c, 0); n.basis = Basis(Vector3.UP, (-volante * float(d.vira) * lerpf(1.0, 0.24, smoothstep(3.0, 19.0, absf(vel)))) if r.dir else 0.0) * Basis(Vector3.RIGHT, -float(r.giro))
	var g := PropLib.part(no, "guidao" if modelo == "quadriciclo" else "volante")
	g.basis = PropLib.giro_direcao(modelo, volante)
	var on := farol and afogado <= 0.0
	if _luzes[0].visible != on: for l in _luzes: l.visible = on
	if on != _re or Engine.get_process_frames() % 12 == 0: _re = on; PropLib.acende(no, "farois", 7.0 if on else 0.0); PropLib.acende(no, "lanternas", (4.0 if freia > 0.1 or acel * vel < -0.1 and motorista != 0 else 1.0) if on else (2.5 if freia > 0.1 and motorista != 0 else 0.0))

func estado() -> Array: return [id, global_position, global_basis.get_rotation_quaternion(), linear_velocity, volante, acel, freia, farol, afogado > 0.0, Compasso.agora()]
func aplicar(e: Array) -> void:
	net_p = e[1]; net_q = e[2]; net_v = e[3]; volante = e[4]; acel = e[5]; freia = e[6]; farol = e[7]; afogado = 1.0 if e[8] else 0.0
	if _de != motorista: _de = motorista; _compasso = Compasso.new()
	net_t = _compasso.idade(e[9]) if e.size() > 9 and e[9] is int else 0.0
