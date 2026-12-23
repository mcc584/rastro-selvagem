class_name Ceu
extends Node3D
## Sol, lua, nuvens, neblina, chuva e vento. A hora e o clima chegam de fora (o anfitrião decide).

const TIPOS := {
	"limpo": {"nome": "Céu limpo", "cobre": 0.16, "grossa": 1.0, "nevoa": 0.00016, "chuva": 0.0, "vento": 0.30, "sol": 1.0, "cinza": 0.0, "cirro": 0.35, "vol": 0.004},
	"nuvens": {"nome": "Nuvens esparsas", "cobre": 0.46, "grossa": 1.0, "nevoa": 0.00022, "chuva": 0.0, "vento": 0.45, "sol": 0.95, "cinza": 0.0, "cirro": 0.5, "vol": 0.005},
	"nublado": {"nome": "Nublado", "cobre": 0.86, "grossa": 1.3, "nevoa": 0.00055, "chuva": 0.0, "vento": 0.55, "sol": 0.34, "cinza": 0.35, "cirro": 0.0, "vol": 0.007},
	"neblina": {"nome": "Neblina", "cobre": 0.55, "grossa": 1.0, "nevoa": 0.0075, "chuva": 0.0, "vento": 0.12, "sol": 0.42, "cinza": 0.55, "cirro": 0.0, "vol": 0.030},
	"chuva": {"nome": "Chuva", "cobre": 0.96, "grossa": 1.5, "nevoa": 0.0016, "chuva": 0.55, "vento": 0.65, "sol": 0.14, "cinza": 0.75, "cirro": 0.0, "vol": 0.011},
	"temporal": {"nome": "Temporal", "cobre": 1.0, "grossa": 1.8, "nevoa": 0.0030, "chuva": 1.0, "vento": 1.0, "sol": 0.07, "cinza": 0.85, "cirro": 0.0, "vol": 0.016},
}
const LAT := {"serra": 46.0, "pantanal": -18.0, "savana": -24.0}
const DECL := {"serra": -4.0, "pantanal": -14.0, "savana": 6.0}
const RT := 6371e3
const RA := 6431e3
const BR := Vector3(5.8e-6, 13.5e-6, 33.1e-6)
const BO := Vector3(0.65e-6, 1.88e-6, 0.085e-6)

signal trovao(dist: float)

var bioma := "serra"
var hora := 8.0
var clima := "limpo"
var vento_dir := 0.7
var env: Environment
var we: WorldEnvironment
var sol: DirectionalLight3D
var mat: ShaderMaterial
var v := {}                 # valores atuais suavizados
var molhado := 0.0
var chuva := 0.0
var tempo := 0.0
var desloca := Vector2.ZERO
var preset := {}
var dia := 1.0              # 1 de dia, 0 à noite
var _raio := 0.0
var _prox := 12.0
var _pingos: GPUParticles3D
var _resp: GPUParticles3D
var _acc := 9.0            # 9 ou mais: ajusta tudo na hora (início e viagem)
var land: Land
var ganho := 1.0           # luneta noturna
var olho := 1.0            # o olho se acostuma com a sombra da mata e com o clarão da praia
var olho_max := 1.9
var olho_min := 0.70
var claro := 1.25          # luz que vem do céu inteiro durante o dia
var manso := 1.6           # quanto a exposição sobe com o sol baixo

func _ready() -> void:
	we = WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we)
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/ceu.gdshader"); mat.set_shader_parameter("nuvem", _vol()); mat.set_shader_parameter("lua", load("res://assets/tex/lua.png"))
	var sk := Sky.new(); sk.sky_material = mat; sk.radiance_size = Sky.RADIANCE_SIZE_256; sk.process_mode = Sky.PROCESS_MODE_REALTIME
	env.background_mode = Environment.BG_SKY; env.sky = sk; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.ambient_light_sky_contribution = 0.6      # com 1.0 o Godot ignora ambient_light_energy
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.92
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.35; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true; env.adjustment_contrast = 1.04; env.adjustment_saturation = 1.06
	# Sem distância angular: a penumbra variável do motor vira ruído quando a árvore que faz sombra fica além do plano próximo do sol.
	sol = DirectionalLight3D.new(); sol.shadow_enabled = true; sol.light_angular_distance = 0.0; sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sol.directional_shadow_blend_splits = true; sol.shadow_bias = 0.045; sol.shadow_normal_bias = 1.3; add_child(sol)
	v = TIPOS[clima].duplicate(); _make_rain()

static func _vol() -> ImageTexture3D:
	var b := FileAccess.get_file_as_bytes("res://assets/tex/nuvem.bin"); var l: Array[Image] = []; var n := 64; var base: Array[Image] = []
	for i in n: base.append(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, b.slice(i * n * n * 4, (i + 1) * n * n * 4)))
	l.append_array(base); var cur := base
	while n > 1:
		var nx: Array[Image] = []; n /= 2
		for i in cur.size() / 2:
			var a: Image = cur[i * 2].duplicate(); a.resize(n, n, Image.INTERPOLATE_BILINEAR); var c: Image = cur[i * 2 + 1].duplicate(); c.resize(n, n, Image.INTERPOLATE_BILINEAR); var da := a.get_data(); var dc := c.get_data()
			for k in da.size(): da[k] = (da[k] + dc[k]) >> 1
			nx.append(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, da))
		l.append_array(nx); cur = nx
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGBA8, 64, 64, 64, true, l); return t

func quality(p: Dictionary) -> void:
	preset = p; sol.directional_shadow_max_distance = p.sombra; sol.directional_shadow_split_1 = 0.055; sol.directional_shadow_split_2 = 0.16; sol.directional_shadow_split_3 = 0.42; mat.set_shader_parameter("passos", p.nuvem)
	env.ssao_enabled = p.ssao; env.ssao_radius = 1.4; env.ssao_intensity = 1.9; env.ssao_power = 1.4; env.ssil_enabled = p.ssil; env.volumetric_fog_enabled = p.volfog; env.volumetric_fog_length = 190.0; env.volumetric_fog_detail_spread = 1.6; env.volumetric_fog_anisotropy = 0.62; env.volumetric_fog_ambient_inject = 0.55; env.volumetric_fog_sky_affect = 0.0
	_pingos.amount = p.pingos; _resp.amount = maxi(64, p.pingos / 6)

# ------------------------------------------------------------------ astros
func sun_dir(h: float) -> Vector3:
	var la := deg_to_rad(LAT[bioma]); var de := deg_to_rad(DECL[bioma]); var ha := (h - 12.0) * PI / 12.0
	var y := sin(la) * sin(de) + cos(la) * cos(de) * cos(ha); var x := -cos(de) * sin(ha); var z := -(cos(la) * sin(de) - sin(la) * cos(de) * cos(ha))
	return Vector3(x, y, z).normalized()

func moon_dir(h: float) -> Vector3:
	var d := sun_dir(fposmod(h + 12.0, 24.0)); return Vector3(d.x, absf(d.y) * 0.8 + 0.12, d.z + 0.35).normalized() if d.y > -0.3 else Vector3(d.x, 0.1, d.z).normalized()

static func _sph(o: Vector3, d: Vector3, r: float) -> float:
	var b := o.dot(d); var c := o.dot(o) - r * r; var h := b * b - c; return 0.0 if h < 0.0 else -b + sqrt(h)

static func sun_color(s: Vector3, turvo := 1.0) -> Color:
	var o := Vector3(0, RT + 200.0, 0); var t := _sph(o, s, RA); var od := Vector3.ZERO
	for i in 5:
		var f := (i + 0.5) / 5.0; var h := maxf(0.0, (o + s * t * f * f).length() - RT)
		od += Vector3(exp(-h / 8000.0), exp(-h / 1200.0), maxf(0.0, 1.0 - absf(h - 25000.0) / 15000.0)) * t * 2.0 * f / 5.0
	var m := 4.0e-6 * turvo * 1.1 * od.y; return Color(exp(-(BR.x * od.x + m + BO.x * od.z)), exp(-(BR.y * od.x + m + BO.y * od.z)), exp(-(BR.z * od.x + m + BO.z * od.z)))

# ------------------------------------------------------------------ quadro a quadro
func set_clima(c: String, ja := false) -> void:
	clima = c
	if ja: v = TIPOS[c].duplicate(); molhado = v.chuva; _acc = 9.0

func tick(dt: float, cam: Vector3) -> void:
	tempo += dt; var a: Dictionary = TIPOS[clima]; var k := 1.0 - exp(-dt / 14.0)
	for q: String in ["cobre", "grossa", "nevoa", "vento", "sol", "cinza", "cirro", "vol"]: v[q] = lerpf(v[q], a[q], k)
	v.chuva = move_toward(v.chuva, a.chuva if v.cobre > 0.74 or a.chuva == 0.0 else 0.0, dt / 22.0); chuva = v.chuva
	molhado = move_toward(molhado, 1.0 if chuva > 0.05 else 0.0, dt * (0.02 + chuva * 0.05 if chuva > 0.05 else 0.006))
	var vd := Vector2(cos(vento_dir), sin(vento_dir)); desloca += vd * dt * (6.0 + 16.0 * float(v.vento))
	mat.set_shader_parameter("desloca", desloca); _raio = maxf(0.0, _raio - dt * 5.5); mat.set_shader_parameter("raio_luz", _raio * (0.6 + 0.4 * sin(tempo * 70.0)))
	RenderingServer.global_shader_parameter_set("wind", Vector3(vd.x, vd.y, v.vento)); RenderingServer.global_shader_parameter_set("wetness", molhado); RenderingServer.global_shader_parameter_set("rain", chuva)
	if clima == "temporal" and chuva > 0.4:
		_prox -= dt
		if _prox < 0.0: _prox = randf_range(5.0, 22.0); _raio = randf_range(0.6, 1.3); trovao.emit(randf_range(300.0, 3500.0))
	_acc += dt
	if _acc > 0.12 or ganho > 1.0:
		var m := 0.0; var pr := 0.0
		if land and not land.cb.is_empty():
			for q: Vector2 in [Vector2.ZERO, Vector2(13, 0), Vector2(-13, 0), Vector2(0, 13), Vector2(0, -13)]: m += land.cover(cam.x + q.x, cam.z + q.y, 6) * 0.2; pr += land.cover(cam.x + q.x, cam.z + q.y, 3) * 0.2
		olho = lerpf(olho, lerpf(1.0, olho_max, smoothstep(0.20, 0.75, m) * dia) * lerpf(1.0, olho_min, smoothstep(0.35, 0.85, pr) * dia), 1.0 if _acc >= 9.0 else 1.0 - exp(-_acc / 1.6)); _acc = 0.0; _astros()
	_chuva(cam)

func _astros() -> void:
	var s := sun_dir(hora); var m := moon_dir(hora); var no := smoothstep(-0.03, -0.17, s.y); var col := sun_color(Vector3(s.x, maxf(s.y, 0.012), s.z).normalized(), 1.0 + float(v.cinza))
	dia = smoothstep(-0.12, 0.10, s.y); var es := smoothstep(-0.015, 0.05, s.y); var em := smoothstep(-0.07, -0.15, s.y) * smoothstep(0.03, 0.2, m.y)
	var luz := Vector3(col.r, col.g, col.b) * es if s.y > -0.05 else Vector3(0.62, 0.74, 1.0) * em * 0.055
	var ld := s if s.y > -0.05 else m
	sol.look_at_from_position(Vector3.ZERO, -Vector3(ld.x, maxf(ld.y, 0.035), ld.z), Vector3.UP if absf(ld.y) < 0.98 else Vector3.RIGHT)
	var forte := maxf(luz.x, maxf(luz.y, luz.z)); sol.light_color = Color(luz.x / maxf(forte, 1e-4), luz.y / maxf(forte, 1e-4), luz.z / maxf(forte, 1e-4)); sol.light_energy = 2.55 * forte * float(v.sol); sol.visible = sol.light_energy > 0.002; sol.light_volumetric_fog_energy = lerpf(0.30, 1.0, dia)
	var am := Vector3(0.40, 0.52, 0.72).lerp(Vector3(0.36, 0.30, 0.36), smoothstep(0.30, 0.02, s.y)) * lerpf(0.02, 1.0, smoothstep(-0.16, 0.22, s.y)); am = am.lerp(Vector3.ONE * (am.x * 0.3 + am.y * 0.6 + am.z * 0.1), 0.75 * float(v.cinza)) * lerpf(1.0, 0.62, clampf((float(v.chuva) + float(v.cinza) - 0.3), 0.0, 1.0)); am += Vector3(0.010, 0.014, 0.024) * no
	mat.set_shader_parameter("sol", s); mat.set_shader_parameter("lua_dir", m); mat.set_shader_parameter("noite", no); mat.set_shader_parameter("luz", (luz if s.y > -0.05 else luz * 1.2) * lerpf(1.0, 0.25, float(v.cinza))); mat.set_shader_parameter("ambiente", am)
	mat.set_shader_parameter("cobre", v.cobre); mat.set_shader_parameter("grossa", v.grossa); mat.set_shader_parameter("cinza", v.cinza); mat.set_shader_parameter("cirro", v.cirro); mat.set_shader_parameter("turvo", 1.0 + 2.0 * float(v.cinza))
	mat.set_shader_parameter("chao", am * Vector3(0.34, 0.34, 0.22) + luz * maxf(s.y, 0.0) * Vector3(0.12, 0.115, 0.06) * float(v.sol))
	var manha := smoothstep(4.5, 6.0, hora) * smoothstep(9.5, 7.0, hora); env.fog_density = float(v.nevoa) * (1.0 + manha * 1.6); env.fog_light_color = Color(am.x, am.y, am.z); env.fog_light_energy = 1.0; env.fog_sun_scatter = 0.12 * float(v.sol)
	env.fog_height = land.meta.hmin + 14.0 if land else 0.0; env.fog_height_density = 0.004 * manha
	env.volumetric_fog_density = float(v.vol) * (1.0 + manha * 1.4); env.volumetric_fog_ambient_inject = lerpf(0.10, 0.55, dia);      # de noite a névoa não pode brilhar mais que o céu atrás dela
	env.volumetric_fog_albedo = Color(0.92, 0.94, 0.97)
	var ac := am.lerp(Vector3.ONE * (am.x * 0.3 + am.y * 0.6 + am.z * 0.1), lerpf(0.62, 0.30, smoothstep(0.10, 0.45, s.y))); env.ambient_light_color = Color(ac.x, ac.y, ac.z).linear_to_srgb(); env.ambient_light_energy = lerpf(4.0, claro, dia); env.tonemap_exposure = lerpf(2.6, 1.0, dia) * lerpf(1.0, manso, dia * (1.0 - smoothstep(0.12, 0.62, s.y))) * lerpf(1.0, 1.22, float(v.cinza)) * ganho * olho; env.background_energy_multiplier = 1.0

## Quanto dá para enxergar (0..1), usado pelos animais e pela interface.
## Vento: direção (x, z) vezes a força de 0 a 1.
func vento() -> Vector2: return Vector2(cos(vento_dir), sin(vento_dir)) * float(v.get("vento", 0.3))

func visao() -> float: return clampf(lerpf(0.30, 1.0, dia) * lerpf(1.0, 0.45, clampf(float(v.nevoa) / 0.0075, 0.0, 1.0)) * lerpf(1.0, 0.72, chuva), 0.1, 1.0)

# ------------------------------------------------------------------ chuva
func _make_rain() -> void:
	_pingos = GPUParticles3D.new(); _pingos.amount = 5000; _pingos.lifetime = 0.75; _pingos.preprocess = 0.7; _pingos.local_coords = false; _pingos.visibility_aabb = AABB(Vector3(-22, -16, -22), Vector3(44, 32, 44)); _pingos.fixed_fps = 0; _pingos.interpolate = false
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(17, 1, 17); pm.direction = Vector3.DOWN; pm.spread = 1.5; pm.initial_velocity_min = 19.0; pm.initial_velocity_max = 25.0; pm.gravity = Vector3.ZERO; _pingos.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.014, 0.62); var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/gota.png"); m.albedo_color = Color(0.82, 0.88, 0.95, 0.30); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.proximity_fade_enabled = false; q.material = m; _pingos.draw_pass_1 = q; _pingos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pingos.emitting = false; add_child(_pingos)
	_resp = GPUParticles3D.new(); _resp.amount = 900; _resp.lifetime = 0.22; _resp.local_coords = false; _resp.visibility_aabb = AABB(Vector3(-14, -8, -14), Vector3(28, 16, 28)); var rm := ShaderMaterial.new(); rm.shader = load("res://shaders/respingo.gdshader"); _resp.process_material = rm
	var r := QuadMesh.new(); r.size = Vector2(0.07, 0.05); r.center_offset = Vector3(0, 0.025, 0); var n := StandardMaterial3D.new(); n.albedo_texture = load("res://assets/tex/fumaca.png"); n.albedo_color = Color(0.9, 0.94, 1.0, 0.45); n.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; n.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; n.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; r.material = n; _resp.draw_pass_1 = r; _resp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _resp.emitting = false; add_child(_resp)

func _chuva(cam: Vector3) -> void:
	var on := chuva > 0.02; _pingos.emitting = on; _resp.emitting = on; _pingos.visible = on; _resp.visible = on
	if not on: return
	var vd := Vector3(cos(vento_dir), 0, sin(vento_dir)) * float(v.vento) * 4.5; _pingos.amount_ratio = clampf(chuva, 0.1, 1.0); _resp.amount_ratio = clampf(chuva, 0.1, 1.0); _pingos.global_position = cam + Vector3(0, 9, 0) - vd * 0.35; (_pingos.process_material as ParticleProcessMaterial).direction = (Vector3.DOWN * 21.0 + vd).normalized()
	_resp.global_position = cam; (_resp.process_material as ShaderMaterial).set_shader_parameter("cam", cam)
	if land and land.tex.has("alt"): (_resp.process_material as ShaderMaterial).set_shader_parameter("alt", land.tex.alt); (_resp.process_material as ShaderMaterial).set_shader_parameter("nivel", land.tex.nivel); (_resp.process_material as ShaderMaterial).set_shader_parameter("mask", land.tex.correnteza)
