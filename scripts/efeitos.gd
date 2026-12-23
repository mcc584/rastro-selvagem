class_name Efeitos
extends Node3D
## Poeira, sangue, respingos, lascas, clarão do tiro, fumaça e cápsulas. Tudo reaproveitado de um estoque.

var land: Land
var ceu: Ceu
var _p := {}
var _vez := {}
var _luz: OmniLight3D
var _luz_t := 0.0
var _clarao: Array[MeshInstance3D] = []
var _cap: Array = []

# nome: [textura, cor, quantos, vida, tam min, tam max, vel min, vel max, abertura, gravidade, cresce, arrasto]
const TIPO := {
	"poeira": ["nevoa", Color(0.50, 0.42, 0.30, 0.55), 12, 1.1, 0.10, 0.32, 0.8, 3.4, 38.0, -1.2, 3.0, 2.5],
	"terra": ["gotas", Color(0.20, 0.15, 0.10, 1.0), 14, 0.7, 0.03, 0.09, 2.0, 5.5, 32.0, -9.8, 1.0, 0.2],
	"sangue": ["gotas", Color(0.32, 0.012, 0.010, 0.95), 12, 0.55, 0.05, 0.16, 0.8, 3.6, 46.0, -6.0, 1.6, 1.0],
	"nevoa_s": ["nevoa", Color(0.42, 0.03, 0.03, 0.50), 6, 0.6, 0.10, 0.22, 0.3, 1.4, 60.0, -0.8, 2.8, 2.0],
	"pelo": ["risco", Color(0.45, 0.36, 0.26, 0.8), 10, 1.2, 0.02, 0.06, 0.6, 2.0, 60.0, -1.0, 1.0, 2.5],
	"agua": ["gotas", Color(0.85, 0.92, 0.96, 0.75), 20, 0.75, 0.06, 0.20, 2.2, 5.6, 22.0, -9.8, 1.5, 0.2],
	"agua_n": ["nevoa", Color(0.90, 0.95, 0.98, 0.45), 8, 0.8, 0.15, 0.40, 0.5, 2.4, 40.0, -2.0, 2.6, 2.0],
	"lasca": ["risco", Color(0.52, 0.38, 0.22, 1.0), 14, 0.8, 0.04, 0.11, 1.5, 4.6, 48.0, -9.8, 1.0, 0.5],
	"pedra": ["nevoa", Color(0.62, 0.60, 0.56, 0.6), 9, 0.7, 0.08, 0.20, 0.8, 2.8, 44.0, -1.0, 2.6, 2.4],
	"folha": ["risco", Color(0.26, 0.34, 0.10, 1.0), 10, 1.6, 0.05, 0.12, 0.6, 2.2, 70.0, -2.2, 1.0, 1.8],
	"fumaca": ["nevoa", Color(0.80, 0.80, 0.78, 0.30), 7, 1.3, 0.06, 0.16, 0.6, 2.6, 14.0, 0.25, 5.0, 2.6],
	"fumaca_l": ["nevoa", Color(0.80, 0.80, 0.78, 0.07), 4, 0.7, 0.06, 0.14, 0.8, 2.6, 14.0, 0.25, 5.0, 2.0],
	"fogo": ["nevoa", Color(0.55, 0.52, 0.48, 0.25), 6, 2.2, 0.2, 0.4, 0.3, 0.8, 12.0, 0.5, 3.0, 0.8],
}

func _ready() -> void:
	for n: String in TIPO:
		var q: Array = TIPO[n]; _p[n] = []; _vez[n] = 0; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = q[8]; pm.initial_velocity_min = q[6]; pm.initial_velocity_max = q[7]; pm.gravity = Vector3(0, q[9], 0); pm.damping_min = q[11]; pm.damping_max = q[11]; pm.scale_min = q[4]; pm.scale_max = q[5]; pm.angle_min = -180.0; pm.angle_max = 180.0; pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 0.03
		var cu := CurveTexture.new(); var c := Curve.new(); c.max_value = 6.0; c.add_point(Vector2(0, 1.0)); c.add_point(Vector2(1, q[10])); cu.curve = c; pm.scale_curve = cu; var gt := GradientTexture1D.new(); var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.55, Color(1, 1, 1, 0.75)); gt.gradient = g; pm.color_ramp = gt
		var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/%s.png" % q[0]); m.albedo_color = q[1]; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.billboard_keep_scale = true
		var qm := QuadMesh.new(); qm.size = Vector2.ONE; qm.material = m
		for i in (5 if n in ["poeira", "sangue", "nevoa_s", "fumaca", "fumaca_l", "agua"] else 3):
			var e := GPUParticles3D.new(); e.amount = q[2]; e.lifetime = q[3]; e.one_shot = true; e.explosiveness = 0.92; e.emitting = false; e.process_material = pm; e.draw_pass_1 = qm; e.local_coords = false; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.visibility_aabb = AABB(Vector3(-5, -4, -5), Vector3(10, 10, 10)); e.fixed_fps = 0; e.interpolate = false; e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(e); _p[n].append(e)
	_luz = OmniLight3D.new(); _luz.light_color = Color(1.0, 0.72, 0.38); _luz.omni_range = 11.0; _luz.visible = false; _luz.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(_luz)
	var cm := StandardMaterial3D.new(); cm.albedo_texture = load("res://assets/tex/clarao.png"); cm.albedo_color = Color(3.4, 2.4, 1.4); cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3: var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE; mi.mesh = qm; mi.material_override = cm; mi.visible = false; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(mi); _clarao.append(mi)

func solta(n: String, p: Vector3, dir := Vector3.UP, escala := 1.0) -> void:
	var l: Array = _p[n]; var e: GPUParticles3D = l[_vez[n]]; _vez[n] = (int(_vez[n]) + 1) % l.size(); var u := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	e.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, u)).scaled(Vector3.ONE * escala) if u.dot(Vector3.DOWN) < 0.999 else Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * escala), p); e.restart(); e.emitting = true

## Marca do projétil no chão conforme o terreno.
func chao(p: Vector3, forca := 1.0) -> void:
	var n := land.normal(p.x, p.z); var roc := land.cover(p.x, p.z, 5); var mol := ceu.molhado
	if roc > 0.55: solta("pedra", p, n, forca)
	else:
		solta("terra", p, n, forca)
		if mol < 0.5: solta("poeira", p, n, forca)

func agua(p: Vector3, forca := 1.0) -> void: solta("agua", p, Vector3.UP, forca); solta("agua_n", p, Vector3.UP, forca)

func sangue(p: Vector3, dir: Vector3, forca := 1.0) -> void: solta("sangue", p, dir, forca); solta("nevoa_s", p, dir, forca); solta("pelo", p, dir, forca)

## Pela luneta a fumaça fica rala: ela sai a um palmo da lente e taparia o bicho na hora em que ele reage ao tiro.
func tiro(p: Vector3, dir: Vector3, forca := 1.0, meu := false, luneta := false) -> void:
	_luz.global_position = p + dir * 0.3; _luz.light_energy = 3.2 * forca; _luz.visible = true; _luz_t = 0.055
	var lado := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.98 else Vector3.RIGHT; var cima := lado.cross(dir); var s := 0.20 + 0.16 * forca
	for i in 3:
		var m := _clarao[i]; m.visible = true; var gi := randf() * TAU
		if i == 0: m.global_transform = Transform3D(Basis(lado, cima, -dir) * Basis(Vector3.BACK, gi) * Basis.from_scale(Vector3.ONE * s), p + dir * 0.05)
		else: var ax := lado * cos(gi) + cima * sin(gi); m.global_transform = Transform3D(Basis(dir * s * 2.1, ax * s * 0.85, dir.cross(ax)), p + dir * s * 0.85)
	var tipo := "fumaca_l" if luneta else "fumaca"; var v := ceu.vento() * 9.0; ((_p[tipo][0] as GPUParticles3D).process_material as ParticleProcessMaterial).gravity = Vector3(v.x, 0.25, v.y); solta(tipo, p + dir * 0.15, dir, 0.7 + 0.4 * forca if meu else 1.0)

## Cápsula ejetada: cai, quica e some depois.
func capsula(no: Node3D, p: Transform3D, v: Vector3) -> void:
	add_child(no); no.global_transform = p; no.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; _cap.append([no, v, Vector3(randf_range(-18, 18), randf_range(-18, 18), randf_range(-8, 8)), 0.0, false])
	if _cap.size() > 14: (_cap[0][0] as Node3D).queue_free(); _cap.pop_front()

func _process(dt: float) -> void:
	if _luz_t > 0.0:
		_luz_t -= dt
		if _luz_t <= 0.0:
			_luz.visible = false
			for m in _clarao: m.visible = false
	for i in range(_cap.size() - 1, -1, -1):
		var q: Array = _cap[i]; var no: Node3D = q[0]; q[3] = float(q[3]) + dt
		if float(q[3]) > 25.0: no.queue_free(); _cap.remove_at(i); continue
		if q[4]: continue
		var v: Vector3 = q[1] + Vector3(0, -9.8 * dt, 0); var p := no.global_position + v * dt; var g := land.height(p.x, p.z) + 0.006
		no.global_basis = Basis.from_euler((q[2] as Vector3) * dt) * no.global_basis
		if p.y < g:
			p.y = g; v = Vector3(v.x * 0.35, absf(v.y) * 0.28, v.z * 0.35); q[2] = (q[2] as Vector3) * 0.4
			if v.length() < 0.35: q[4] = true
		q[1] = v; no.global_position = p

## Compila os materiais antes do jogo começar, para não engasgar no primeiro tiro.
func aquecer(p: Vector3) -> void:
	for n: String in TIPO: solta(n, p, Vector3.UP, 0.2)
	tiro(p, Vector3.FORWARD, 0.2)
