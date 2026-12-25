class_name Lugares
extends Node3D
## Sede, postos, salão de troféus, torres, barracas e pontes: modelos, colisão, pisos, luzes e pontos de interação.

const NOMES := {
	"serra": ["Sede da Serra Alta", "Posto do Pinhal", "Posto da Geleira", "Posto da Crista", "Posto da Lagoa", "Posto do Desfiladeiro"],
	"pantanal": ["Fazenda Baía Grande", "Retiro do Carandá", "Porto das Garças", "Retiro do Cambará", "Posto da Capivara", "Retiro da Onça"],
	"savana": ["Acampamento Baobá", "Posto da Pedra Alta", "Posto do Marula", "Posto das Acácias", "Posto do Leão", "Posto da Costa"],
}
const VAGAS := [[-8.0, 3.45], [-5.35, 3.45], [-2.7, 3.45], [0.0, 3.45], [2.7, 3.45], [5.35, 3.45], [8.0, 3.45], [-8.0, -3.45], [-5.35, -3.45], [-2.9, -3.45], [2.9, -3.45], [5.35, -3.45], [8.0, -3.45]]
var land: Land
var ceu: Ceu
var bioma := ""
var sites: Array = []          # {n, nome, p, yaw, porta, nasce: Transform3D, garagem: Transform3D, no}
var torres: Array = []         # {i, p, yaw, pe, topo, base, y, obra, chao}
var barracas: Array = []       # {p, yaw, no, nasce}. A obra de um amigo, aqui e em torres, tem também `de`: o nome de quem avisou dela (Rede)
var usos: Array = []           # {p, meio, aba, ico, nome, s, nasce}: cama, balcão, baú, mapa e contratos dentro das casas
var salao := {}
var _pisos := {}               # célula de 32 m -> [pisos]
var _luzes: Array = []         # [OmniLight3D, nó com a peça "luz", energia, tremula, quanto acende de dia]
var _mfogo: ShaderMaterial
var _sondas: Array[ReflectionProbe] = []      # claridade de dentro das casas: forte de dia, quase nada à noite
var _trof: Array = []
var _trof_on := false
var _noite := -1.0
var grandes: Array = []        # [modelo, nó, centro, raio, altura do animal ou 1]: o que TexLeve acompanha de longe e de perto
var _repinta := false            # obra nova: a máscara do capim é refeita no quadro seguinte, uma vez só mesmo que cheguem muitas
var _t := 0.0

func setup(l: Land, c: Ceu) -> void:
	land = l; ceu = c; bioma = l.bioma; var i := 0
	for s: Dictionary in l.meta.sites:
		var dir := _estrada(Vector2(s.x, s.z)); var y := float(s.y); var c2 := Vector2(s.x, s.z); var sede: bool = s.n == "sede"; var yaw := atan2(-dir.x, -dir.y); var ini := c2 - dir * (9.0 if sede else 4.5); var no := _casa("sede" if sede else "posto", ini, y, yaw); var inf := PropLib.info("sede" if sede else "posto"); var fr := Vector3(dir.x, 0, dir.y); var ld := Vector3(-dir.y, 0, dir.x); var base := Vector3(ini.x, y + float(inf.base), ini.y); var df := float(inf.dim[1]) * 0.5 + float(inf.dim[3])
		var q := {"n": s.n, "i": i, "nome": NOMES[bioma][i], "p": Vector3(s.x, y, s.z), "yaw": yaw, "porta": base + fr * (float(inf.dim[1]) * 0.5 + 0.9), "nasce": Transform3D(Basis(Vector3.UP, yaw), land.at(base + fr * (df + 3.4))), "no": no}; for u: Dictionary in usos: if u.casa == no: u.s = q
		q.garagem = Transform3D(Basis(Vector3.UP, yaw), land.at(base + fr * (df + 5.0) + ld * (9.0 if sede else 6.0))); sites.append(q); i += 1
		_lampiao(base + fr * (df + 1.2) + ld * (2.2 if sede else 1.9), yaw); _enfeite("caixote", base + fr * (df - 0.2) - ld * (float(inf.dim[0]) * 0.5 + 1.5), yaw + 0.3); _enfeite("placa", base + fr * (df + 6.5) - ld * 4.5, yaw + PI)
		_fogueira(base + fr * (df + 5.5) - ld * (8.5 if sede else 6.5), 0.4 * i)
		if sede: _lampiao(base + fr * (df + 1.2) - ld * 5.0, yaw); _salao(c2 + Vector2(-dir.y, dir.x) * -19.5 - dir * 3.0, y, yaw)
	i = 0
	for t: Dictionary in l.meta.towers: _torre(Vector3(t.x, t.y, t.z), t.a, i, false); i += 1
	for b: Dictionary in l.meta.pontes: _ponte(b)
	for o: Dictionary in Perfil.mapa(bioma).obras: obra(o.t, Vector3(o.x, 0, o.z), o.a, false)
	land.pinta_fim(); _repinta = false

func _estrada(c: Vector2) -> Vector2:
	var m := Vector2(0, 1); var md := 60.0
	for r: Array in land.meta.roads:
		for k: int in [0, r.size() - 1]:
			var d := c.distance_to(Vector2(r[k][0], r[k][1]))
			if d < md: md = d; var j := mini(12, r.size() - 1); var o: Array = r[j] if k == 0 else r[r.size() - 1 - j]; m = (Vector2(o[0], o[1]) - c).normalized()
	return m

func _celula(x: float, z: float) -> Vector2i: return Vector2i(floori(x / 32.0), floori(z / 32.0))

## Piso plano: centro, eixo x do modelo, meia largura e profundidade, altura e rampa na frente (-z).
func _piso(c: Vector2, yaw: float, hw: float, hd: float, y: float, rampa := 0.0, larg := 1.0, dy := 0.0) -> Dictionary:
	var ax := Vector2(cos(yaw), -sin(yaw)); var az := Vector2(sin(yaw), cos(yaw)); var q := {"c": c, "ax": ax, "az": az, "hw": hw, "hd": hd, "y": y, "r": rampa, "lr": larg, "dy": dy}; var R := sqrt(hw * hw + hd * hd) + 2.0; var a := _celula(c.x - R, c.y - R); var b := _celula(c.x + R, c.y + R)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := Vector2i(x, z)
			if not _pisos.has(k): _pisos[k] = []
			(_pisos[k] as Array).append(q)
	return q

## Altura em que os pés se apoiam: chão, assoalho, plataforma ou ponte.
func piso(x: float, z: float, y: float, degrau := 0.55) -> float:
	var h := land.height(x, z); var l: Array = _pisos.get(_celula(x, z), [])
	for q: Dictionary in l:
		var d := Vector2(x, z) - (q.c as Vector2); var u := d.dot(q.ax); var v := d.dot(q.az); var hd: float = q.hd; var yy := -INF
		if absf(u) <= q.hw:
			if absf(v) <= hd: yy = float(q.y) + float(q.dy) * v / hd
			elif q.r > 0.0 and v < -hd and v > -hd - q.r and absf(u) < q.lr: yy = float(q.y) - 0.62 * (-hd - v) / float(q.r)
		if yy > h and yy <= y + degrau: h = yy
	return h

## Debaixo de telhado. Com `sala`, só vale o cômodo: a varanda fica de fora.
func dentro(p: Vector3, sala := false) -> bool:
	for q: Dictionary in _pisos.get(_celula(p.x, p.z), []):
		var d := Vector2(p.x, p.z) - (q.c as Vector2)
		if q.get("sala" if sala else "teto", false) and absf(d.dot(q.ax)) < q.hw and absf(d.dot(q.az)) < q.hd and p.y > float(q.y) - 0.7: return true
	return false

func _corpo(n: String, no: Node3D) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 4; b.collision_mask = 0; var s := CollisionShape3D.new(); s.shape = PropLib.colisao(n); b.add_child(s); no.add_child(b)

func _acompanha(n: String, no: Node3D, alt := 1.0) -> void:
	var a := Vitrine.medida(no); grandes.append([n, no, no.global_transform * a.get_center(), a.size.length() * 0.5, alt])

func _alcance(no: Node3D, d: float, sombra := true) -> void:
	for m: Node in no.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visibility_range_end = d; (m as MeshInstance3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if not sombra: (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _casa(n: String, c: Vector2, y: float, yaw: float) -> Node3D:
	var no := PropLib.make(n); var inf := PropLib.info(n); var W := float(inf.dim[0]); var D := float(inf.dim[1]); var va := float(inf.dim[3]); var yb := y + float(inf.base); no.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, yb, c.y)); add_child(no); _corpo(n, no); _alcance(no, 1500.0); _acompanha(n, no)
	if land: land.pinta(c - Vector2(sin(yaw), cos(yaw)) * va * 0.5, yaw, W * 0.5, (D + va) * 0.5)
	var az := Vector2(sin(yaw), cos(yaw)); var int_ := _piso(c, yaw, W * 0.5, D * 0.5, yb); int_.teto = true; int_.sala = true; var pv := _piso(c - az * (D * 0.5 + va * 0.5 + 0.05), yaw, W * 0.5 + 0.3, va * 0.5 + 0.06, yb, 0.95, 1.0); pv.teto = true
	var rp := ReflectionProbe.new(); rp.size = Vector3(W - 0.1, float(inf.dim[2]) + float(inf.alto), D - 0.1); rp.position = Vector3(0, (float(inf.dim[2]) + float(inf.alto)) * 0.5, 0); rp.origin_offset = Vector3(0, -0.6, 0); rp.interior = true; rp.box_projection = true; rp.enable_shadows = true; rp.max_distance = 40.0; rp.ambient_mode = ReflectionProbe.AMBIENT_COLOR; rp.ambient_color = Color(0.80, 0.68, 0.53); rp.ambient_color_energy = 0.62; rp.update_mode = ReflectionProbe.UPDATE_ONCE; no.add_child(rp); _sondas.append(rp)
	var luz := [[0.0, float(inf.dim[2]) - 0.35, 0.3]]; var mob: Node3D = null
	if PropLib.tem(n + "_in"): mob = _mobilia(n + "_in", no); luz = PropLib.info(n + "_in").luz
	for q: Array in luz:
		var lz := OmniLight3D.new(); lz.position = ArmaLib.vec(q); lz.omni_range = maxf(W, D) * 0.85; lz.light_color = Color(1.0, 0.78, 0.52); lz.omni_attenuation = 1.25; lz.distance_fade_enabled = true; lz.distance_fade_begin = 60.0; lz.distance_fade_length = 20.0; no.add_child(lz); _luzes.append([lz, mob, (1.1 if n != "salao" else 1.6) / sqrt(luz.size()), 0.03, 0.25])
	if n == "sede":
		var f := OmniLight3D.new(); f.position = Vector3(W * 0.5 - 1.25, 0.55, 0); f.omni_range = 6.5; f.light_color = Color(1.0, 0.52, 0.20); f.distance_fade_enabled = true; f.distance_fade_begin = 40.0; no.add_child(f); _luzes.append([f, null, 2.0, 0.35, 0.35]); _fogo(no, Vector3(W * 0.5 - 0.88, 0.16, 0), 0.7)
	return no

## Mobília de uma casa: modelo, caixas de colisão, armas no suporte e pontos de uso (cama, baú, loja, mapa e contratos).
func _mobilia(n: String, casa: Node3D) -> Node3D:
	var m := PropLib.make(n); var inf := PropLib.info(n); casa.add_child(m); _alcance(m, 75.0); _acompanha(n, m); var b := StaticBody3D.new(); b.collision_layer = 4; b.collision_mask = 0; casa.add_child(b)
	for c: Array in inf.col: var f := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(c[3], c[4], c[5]); f.shape = x; f.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(c[6])), ArmaLib.vec(c)); b.add_child(f)
	for i in (inf.armas as Array).size():
		var q: Array = inf.armas[i]; var a := ArmaLib.make(["serrana", "taquari"][i % 2]); var cx := Vitrine.medida(a); var g := Basis(Vector3.UP, deg_to_rad(float(q[3]) + 90.0)); a.transform = Transform3D(g, ArmaLib.vec(q) - g * Vector3(cx.get_center().x, cx.position.y + cx.size.y * 0.42, cx.get_center().z)); casa.add_child(a); _alcance(a, 30.0)
	for u: Array in inf.usos: usos.append({"p": casa.transform * (ArmaLib.vec(u) + Vector3(0, 0.22, 0)), "meio": casa.transform * Vector3(u[0], u[3], u[2]), "aba": u[4], "ico": u[5], "nome": u[6], "nasce": casa.transform * Transform3D(Basis.IDENTITY, Vector3(float(u[0]) + 0.85, 0, float(u[2]) - 0.1)), "casa": casa})
	return m

func _enfeite(n: String, p: Vector3, yaw: float) -> Node3D:
	var no := PropLib.make(n); no.transform = Transform3D(Basis(Vector3.UP, yaw), land.at(p)); add_child(no); _alcance(no, 170.0); _corpo(n, no); return no

func _lampiao(p: Vector3, yaw: float) -> void:
	var no := PropLib.make("lampiao"); no.transform = Transform3D(Basis(Vector3.UP, yaw + PI), land.at(p)); add_child(no); _alcance(no, 260.0); var l := OmniLight3D.new(); l.position = Vector3(0, 2.25, -0.48); l.omni_range = 9.5; l.light_color = Color(1.0, 0.74, 0.42); l.omni_attenuation = 1.2; l.distance_fade_enabled = true; l.distance_fade_begin = 120.0; l.distance_fade_length = 40.0; no.add_child(l); _luzes.append([l, no, 1.5, 0.06, 0.0])

func _fogueira(p: Vector3, yaw: float) -> void:
	var no := _enfeite("fogueira", p, yaw); land.pinta(Vector2(p.x, p.z), yaw, 1.1, 1.1); var l := OmniLight3D.new(); l.position = Vector3(0, 0.6, 0); l.omni_range = 8.5; l.light_color = Color(1.0, 0.50, 0.18); l.distance_fade_enabled = true; l.distance_fade_begin = 110.0; l.distance_fade_length = 30.0; no.add_child(l); _luzes.append([l, null, 2.2, 0.4, 0.35]); _fogo(no, Vector3(0, 0.10, 0), 1.0)

func _fogo(no: Node3D, p: Vector3, s: float) -> void:
	if not _mfogo: _mfogo = ShaderMaterial.new(); _mfogo.shader = load("res://shaders/fogo.gdshader")
	var q := QuadMesh.new(); q.size = Vector2(1.12, 1.0) * s; q.center_offset = Vector3(0, 0.5 * s, 0); q.material = _mfogo; var ch := MeshInstance3D.new(); ch.mesh = q; ch.position = p; ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ch.visibility_range_end = 160.0; ch.extra_cull_margin = 0.5; no.add_child(ch)
	var e := GPUParticles3D.new(); e.amount = 9; e.lifetime = 1.5; e.position = p + Vector3(0, 0.25 * s, 0); e.interpolate = false; e.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 4, 2)); e.visibility_range_end = 45.0; var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 0.13 * s; pm.direction = Vector3.UP; pm.spread = 14.0; pm.initial_velocity_min = 0.6 * s; pm.initial_velocity_max = 1.5 * s; pm.gravity = Vector3(0, 0.35, 0); pm.scale_min = 0.010; pm.scale_max = 0.022
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6; pm.turbulence_noise_scale = 1.6; var gt := GradientTexture1D.new(); var g := Gradient.new(); g.set_color(0, Color(1.0, 0.72, 0.30, 1.0)); g.set_color(1, Color(0.8, 0.12, 0.02, 0.0)); g.add_point(0.55, Color(1.0, 0.36, 0.08, 0.9)); gt.gradient = g; pm.color_ramp = gt; e.process_material = pm
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/nevoa.png"); m.albedo_color = Color(2.0, 1.5, 1.1); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.vertex_color_use_as_albedo = true; var f := QuadMesh.new(); f.size = Vector2.ONE; f.material = m; e.draw_pass_1 = f; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; no.add_child(e)

func _salao(c: Vector2, y: float, yaw: float) -> void:
	var no := _casa("salao", c, y, yaw); var inf := PropLib.info("salao"); var az := Vector3(sin(yaw), 0, cos(yaw)); salao = {"no": no, "p": Vector3(c.x, y + float(inf.base), c.y), "yaw": yaw, "porta": Vector3(c.x, y + float(inf.base), c.y) - az * (float(inf.dim[1]) * 0.5 + 0.8)}; _lampiao(salao.porta - az * 2.6 + az.cross(Vector3.UP) * 2.4, yaw)

func _torre(p: Vector3, yaw: float, i: int, minha: bool) -> Dictionary:
	var n := "palanque" if minha else "torre"; var no := PropLib.make(n); var y := land.height(p.x, p.z); no.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.z)); add_child(no); _alcance(no, 1100.0); _corpo(n, no); _acompanha(n, no); var inf := PropLib.info(n)
	var t := {"i": i, "p": no.position, "yaw": yaw, "pe": land.at(no.transform * ArmaLib.vec(inf.pe)), "topo": no.transform * ArmaLib.vec(inf.topo), "y": y + float(inf.piso), "obra": minha, "no": no, "esc": no.transform * ArmaLib.vec(inf.esc), "esc2": no.transform * ArmaLib.vec(inf.esc2), "raio": float(inf.raio)}; torres.append(t)
	for l: Array in inf.get("luz", []): var lz := OmniLight3D.new(); lz.position = ArmaLib.vec(l); lz.omni_range = 4.5; lz.light_color = Color(1.0, 0.78, 0.52); lz.distance_fade_enabled = true; lz.distance_fade_begin = 90.0; lz.distance_fade_length = 40.0; no.add_child(lz); _luzes.append([lz, no, 0.8, 0.03, 0.0])
	var z: Array = inf.zona; var c := no.transform * Vector3(z[0], 0, z[1]); var q := _piso(Vector2(c.x, c.z), yaw, z[2], z[3], t.y); q.torre = true; q.teto = not minha; t.chao = q; return t

func _ponte(b: Dictionary) -> void:
	var a := Vector2(b.a[0], b.a[1]); var c := Vector2(b.b[0], b.b[1]); var v := c - a; var L := v.length(); var n := maxi(1, int(ceil((L + 1.0) / 2.0))); var d := v / L; var yaw := atan2(-d.x, -d.y); var esc := (L + 1.0) / (n * 2.0)
	for q: Vector2 in [a + d * 1.5, c - d * 1.5]: land.pinta(q, yaw, 2.6, 3.4)      # sem capim furando o tablado nas cabeceiras
	for i in n:
		var f := (i + 0.5) / n; var p := a - d * 0.5 + d * (L + 1.0) * f; var no := PropLib.make("ponte"); no.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(1.32, 1, esc)), Vector3(p.x, lerpf(b.y[0], b.y[1], f) + 0.06, p.y)); add_child(no); _alcance(no, 700.0); _acompanha("ponte", no)
	var m := (a + c) * 0.5; var ly := (float(b.y[0]) + float(b.y[1])) * 0.5 + 0.09; _piso(m, yaw, 2.27, L * 0.5 + 0.5, ly, 0.0, 1.0, (float(b.y[0]) - float(b.y[1])) * 0.5)
	for s in [-1.0, 1.0]:
		var bd := StaticBody3D.new(); bd.collision_layer = 4; bd.collision_mask = 0; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.18, 1.1, L + 1.0); cs.shape = bx; bd.add_child(cs); bd.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(m.x, ly + 0.55, m.y) + Basis(Vector3.UP, yaw) * Vector3(s * 2.14, 0, 0))
		# pontas redondas e lisas: quem encosta na mureta desliza em vez de enroscar
		for e in [-1.0, 1.0]: var ce := CollisionShape3D.new(); var ci := CylinderShape3D.new(); ci.radius = 0.20; ci.height = 1.1; ce.shape = ci; ce.position.z = e * (L + 1.0) * 0.5; bd.add_child(ce)
		var liso := PhysicsMaterial.new(); liso.friction = 0.05; bd.physics_material_override = liso; add_child(bd)

## Barraca ou torre montada pelo jogador.
func obra(tipo: String, p: Vector3, yaw: float, gravar: bool) -> Dictionary:
	var q := {}
	if tipo == "torre": q = _torre(p, yaw, 1000 + torres.size(), true)
	else: var no := PropLib.make("barraca"); no.transform = Transform3D(Basis(Vector3.UP, yaw), land.at(p)); add_child(no); _alcance(no, 500.0); _corpo("barraca", no); _acompanha("barraca", no); q = {"p": no.position, "yaw": yaw, "no": no, "nasce": Transform3D(Basis(Vector3.UP, yaw), land.at(no.transform * Vector3(0, 0, -3.2)))}; barracas.append(q); land.pinta(Vector2(p.x, p.z), yaw, 1.5, 1.7, 0.75)
	_repinta = true
	if gravar: Perfil.mapa(bioma).obras.append({"t": tipo, "x": p.x, "z": p.z, "a": yaw}); Perfil.sujar()
	return q

## Tira do mapa a obra que `obra` devolveu. A do perfil continua guardada.
func tirar(q: Dictionary) -> void:
	barracas.erase(q); torres.erase(q); for l: Array in _pisos.values(): l.erase(q.get("chao"))
	grandes = grandes.filter(func(g: Array) -> bool: return g[1] != q.no); q.no.queue_free()

# ------------------------------------------------------------------ consulta
func perto(p: Vector3, olho := Vector3.INF, dir := Vector3.FORWARD) -> Dictionary:
	var u := uso_perto(p, olho, dir); if not u.is_empty(): return {"tipo": "uso", "u": u}
	for s: Dictionary in sites: if (s.porta as Vector3).distance_to(p) < (3.4 if s.n == "posto" else 3.0): return {"tipo": "posto", "s": s}
	if not salao.is_empty() and (salao.p as Vector3).distance_to(p) < 11.0:
		var k := trofeu_perto(p); if k >= 0: return {"tipo": "trofeu", "k": k}
	for t: Dictionary in torres:
		if (t.pe as Vector3).distance_to(p) < 1.9 and p.y < float(t.y) - 2.0: return {"tipo": "torre", "t": t}
		if p.y > float(t.y) - 0.4 and p.y < float(t.y) + 2.0 and (t.topo as Vector3).distance_to(p) < float(t.raio): return {"tipo": "torre_desce", "t": t}
	for b: Dictionary in barracas: if (b.p as Vector3).distance_to(p) < 2.8: return {"tipo": "barraca", "b": b}
	return {}

## Cama, baú, balcão, mapa ou quadro que o caçador tem na frente. Só dentro da casa: do lado de fora a parede tapa.
func uso_perto(p: Vector3, olho: Vector3, dir: Vector3) -> Dictionary:
	var m := {}; var best := 0.70
	if not dentro(p, true): return m
	for u: Dictionary in usos:
		var q: Vector3 = u.meio; var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d > 2.3 or absf(q.y - p.y) > 2.3: continue
		var c := dir.dot((q - olho).normalized()) - d * 0.06 if olho.is_finite() else 1.0 - d * 0.12
		if c > best: best = c; m = u
	return m

func site_de(n: String) -> Dictionary:
	for s: Dictionary in sites: if s.n == n: return s
	return sites[0]

func mais_perto(p: Vector3, so: Array) -> Dictionary:
	var m: Dictionary = sites[0]; var d := INF
	for s: Dictionary in sites: if s.n in so and (s.p as Vector3).distance_to(p) < d: d = (s.p as Vector3).distance_to(p); m = s
	return m

func trofeu_perto(p: Vector3) -> int:
	if not _trof_on: return -1
	var best := -1; var bd := 2.3
	for i in mini(Perfil.d.trofeus.size(), VAGAS.size()): var q := vaga(i).origin; var d := Vector2(q.x - p.x, q.z - p.z).length(); if d < bd: bd = d; best = i
	return best

func vaga(i: int) -> Transform3D: var v: Array = VAGAS[i]; return Transform3D(Basis(Vector3.UP, salao.yaw), salao.p) * Transform3D(Basis(Vector3.UP, (PI if float(v[1]) > 0.0 else 0.0) + (0.22 if float(v[0]) < -1.0 else (-0.22 if float(v[0]) > 1.0 else 0.0)) * (1.0 if float(v[1]) > 0.0 else -1.0)), Vector3(v[0], 0, v[1]))

func arrumar_trofeus() -> void:
	grandes = grandes.filter(func(g: Array) -> bool: return not g[1] in _trof); for n: Node3D in _trof: n.queue_free()
	_trof.clear()
	if not _trof_on: return
	for i in mini(Perfil.d.trofeus.size(), VAGAS.size()):
		var r: Dictionary = Perfil.d.trofeus[i]; var b := Bicho.new(); b.ficha({"sp": r.sp, "macho": r.macho, "q": float(r.q), "peso": float(r.peso), "score": float(r.score), "raro": r.raro, "lenda": r.lenda, "seed": int(r.seed)}); b.clip = "alert" if i % 3 else "walk"; var no := Node3D.new(); no.transform = vaga(i); add_child(no); b.aparece(no); var bb: Array = b.meta.bbox; var comp := (float(bb[1][2]) - float(bb[0][2])) * b.alt; b.ap.advance(0.35 + i * 0.21); var ped := PropLib.make("pedestal"); ped.scale = Vector3(clampf(b.alt * 0.95, 0.55, 1.35), 1.0, clampf(comp * 0.5 + 0.12, 0.35, 1.45)); no.add_child(ped); b.no.position = Vector3(0, 0.14, -(float(bb[1][2]) + float(bb[0][2])) * 0.5 * b.alt); ped.rotation.y = PI; _trof.append(no); _acompanha(b.modelo, no, b.alt)

func tick(dt: float, cam: Vector3) -> void:
	if _repinta: _repinta = false; land.pinta_fim()
	_t += dt; var noite := 1.0 - smoothstep(0.15, 0.55, ceu.dia); if ceu.chuva > 0.5: noite = maxf(noite, 0.6)
	if absf(noite - _noite) > 0.02:
		_noite = noite
		for q: Array in _luzes: if q[1]: PropLib.acende(q[1], "luz", 6.0 * maxf(noite, float(q[4])))
		for s in _sondas: s.ambient_color_energy = lerpf(0.62, 0.05, noite); s.intensity = lerpf(1.0, 0.12, noite)
	if _mfogo: _mfogo.set_shader_parameter("claro", clampf(1.0 / maxf(ceu.env.tonemap_exposure, 0.1), 0.25, 1.4))
	for q: Array in _luzes:
		var l: OmniLight3D = q[0]; var on: float = q[2] * maxf(noite, float(q[4])); l.light_energy = on * (1.0 + float(q[3]) * (sin(_t * 9.0 + l.position.x * 7.0) * 0.4 + sin(_t * 23.0 + l.position.z) * 0.3)); l.visible = on > 0.03
	if not salao.is_empty():
		var d := (salao.p as Vector3).distance_to(cam)
		if _trof_on and d > 95.0: _trof_on = false; arrumar_trofeus()
		elif not _trof_on and d < 60.0: _trof_on = true; arrumar_trofeus()
