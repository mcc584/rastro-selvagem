class_name Vitrine
extends SubViewportContainer
## Mostruário 3D da interface: bicho, arma, munição, veículo ou caçador. Arraste para girar, roda aproxima.

var vp: SubViewport
var cam: Camera3D
var palco: Node3D
var chao: MeshInstance3D
var giro := 0.7
var subir := 0.14
var dist := 3.0
var alvo := Vector3.ZERO
var gira := true
var _perto := 1.0
var _parado := 0.0
var _no: Node3D
var _corpo: Corpo
var _ap: AnimationPlayer
var _luz: Array[Light3D] = []
var _grande := ""             # veículo, caçador ou animal à mostra, para TexLeve trazer a textura inteira

func _init(tam := Vector2(400, 300)) -> void:
	stretch = true; custom_minimum_size = tam; mouse_default_cursor_shape = Control.CURSOR_MOVE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp = SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE; vp.handle_input_locally = false; add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.030, 0.035, 0.028); env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.55; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.25
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.40, 0.46, 0.55); ps.sky_horizon_color = Color(0.92, 0.86, 0.76); ps.ground_bottom_color = Color(0.07, 0.06, 0.05); ps.ground_horizon_color = Color(0.32, 0.28, 0.22); sky.sky_material = ps; sky.radiance_size = Sky.RADIANCE_SIZE_128; env.sky = sky; env.ssao_enabled = true; env.ssao_radius = 0.35; vp.size_changed.connect(func() -> void: env.ssao_enabled = not _coluna_ruim(vp.size.x))
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	for q: Array in [[Vector3(-42, -38, 0), 2.3, Color(1.0, 0.94, 0.84), true], [Vector3(-12, 128, 0), 1.5, Color(0.72, 0.84, 1.0), false], [Vector3(-20, 60, 0), 0.45, Color(1.0, 0.8, 0.6), false]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.light_color = q[2]; l.shadow_enabled = q[3]; l.directional_shadow_max_distance = 22.0; l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; vp.add_child(l); _luz.append(l)
	cam = Camera3D.new(); cam.fov = 26.0; cam.near = 0.02; cam.far = 120.0; vp.add_child(cam); var pa := MeshInstance3D.new(); pa.mesh = QuadMesh.new(); var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/fundo_vitrine.gdshader"); pa.material_override = fm; pa.position.z = -1.0; pa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cam.add_child(pa); palco = Node3D.new(); vp.add_child(palco)
	chao = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE; chao.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/palco.gdshader"); chao.material_override = sm; chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; vp.add_child(chao)

func _tira() -> void:
	for c in palco.get_children(): palco.remove_child(c); c.queue_free()
	_no = null; _ap = null; _corpo = null; _perto = 1.0; _grande = ""

## Larguras em que o motor pula a última coluna da oclusão e a deixa preta (a mesma conta em 32 bits; ver borda.gdshader).
static func _coluna_ruim(w: int) -> bool: var p := PackedFloat32Array([1.0 / maxi(w, 1)]); p[0] = 1.0 / p[0]; return int(p[0]) < w

static func medida(r: Node3D) -> AABB:
	var o := AABB(); var pri := true
	for c: Node in r.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if not mi.visible: continue
		var t := Transform3D.IDENTITY; var p: Node = mi
		while p and p != r:
			if p is Node3D: t = (p as Node3D).transform * t
			p = p.get_parent()
		var a := t * mi.get_aabb(); o = a if pri else o.merge(a); pri = false
	return o

func _enquadra(a: AABB, folga: float, piso: bool) -> void:
	alvo = a.get_center(); var r := a.size.length() * 0.5; dist = r / sin(deg_to_rad(cam.fov * 0.5)) * folga; chao.visible = piso; chao.scale = Vector3.ONE * r * 5.0; chao.position = Vector3(alvo.x, a.position.y, alvo.z); _posiciona()

## Junta à caixa do corpo a galhada, que fica presa ao osso da cabeça.
static func _com_chifres(no: Node3D, a: AABB) -> AABB:
	var ba := no.find_child("chifres", true, false) as BoneAttachment3D
	if not ba or ba.get_child_count() == 0: return a
	var sk := ba.get_parent() as Skeleton3D; var o := sk.find_bone(ba.bone_name); var mi := ba.get_child(0) as MeshInstance3D; var t := Transform3D.IDENTITY; var p: Node = sk
	while p and p != no: t = (p as Node3D).transform * t; p = p.get_parent()
	for q: Transform3D in [sk.get_bone_global_rest(o), sk.get_bone_global_pose(o)]: a = a.merge(t * q * mi.transform * mi.mesh.get_aabb())
	return a

## f: ficha do animal (Species.cria).
func bicho(f: Dictionary, clipe := "idle") -> Vitrine:
	_tira(); var b := Bicho.new(); b.ficha(f); _grande = b.modelo; b.clip = clipe; var no := Node3D.new(); palco.add_child(no); b.aparece(no); _no = no; _ap = b.ap
	var bb: Array = b.meta.bbox; var k := b.alt; var a := AABB(Vector3(bb[0][0], minf(bb[0][1], 0.0), bb[0][2]) * k, Vector3(bb[1][0] - bb[0][0], bb[1][1] - minf(bb[0][1], 0.0), bb[1][2] - bb[0][2]) * k)
	a = _com_chifres(no, a)
	giro = 0.95; subir = 0.10; _enquadra(a, 0.74, true); return self

func arma(n: String, luneta := "") -> Vitrine:
	_tira(); _no = ArmaLib.make(n, luneta); palco.add_child(_no); giro = 1.35; subir = 0.12; _enquadra(medida(_no), 0.78 if n != "carcara" else 0.95, false); return self

func municao(m: String) -> Vitrine:
	_tira(); _no = ArmaLib.make(Armas.MUN[m].cap); palco.add_child(_no); _no.scale = Vector3.ONE * (9.0 if Armas.MUN[m].cap != "flecha" else 1.6); var a := medida(_no); giro = 0.9; subir = 0.35; _enquadra(AABB(a.position * _no.scale.x, a.size * _no.scale.x), 1.25 if Armas.MUN[m].cap != "flecha" else 0.8, false); return self

func veiculo(n: String) -> Vitrine:
	_tira(); _grande = n; _no = PropLib.make(n); palco.add_child(_no); giro = 2.5; subir = 0.20; _enquadra(medida(_no), 0.80, true); return self

func cacador(roupa: Dictionary) -> Vitrine:
	_tira(); _grande = "cacador"; _corpo = Corpo.new(); palco.add_child(_corpo); _corpo.montar(false); _corpo.vestir(roupa); _no = _corpo; giro = PI + 0.45; subir = 0.06; _corpo.pose(0.016); _enquadra(AABB(Vector3(-0.4, 0, -0.3), Vector3(0.8, 1.84, 0.6)), 1.02, true); return self

func vestir(roupa: Dictionary) -> void: if _corpo: _corpo.vestir(roupa)

func _posiciona() -> void:
	var v := Vector3(sin(giro) * cos(subir), sin(subir), cos(giro) * cos(subir)); cam.position = alvo + v * dist * _perto
	if chao.visible: cam.position.y = maxf(cam.position.y, chao.position.y + 0.05)
	cam.look_at_from_position(cam.position, alvo)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_parado += dt
	if gira and _parado > 1.5: giro += dt * 0.28
	if _ap: _ap.advance(dt)
	if _corpo: _corpo.pose(dt)
	if _grande != "": TexLeve.mostra(_grande)
	_posiciona()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT: giro -= (e as InputEventMouseMotion).relative.x * 0.009; subir = clampf(subir + (e as InputEventMouseMotion).relative.y * 0.006, -0.25, 1.35); _parado = 0.0; accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP: _perto = maxf(_perto * 0.92, 0.35); accept_event()
		elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN: _perto = minf(_perto * 1.08, 1.6); accept_event()
