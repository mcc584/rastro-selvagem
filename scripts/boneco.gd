class_name Boneco
extends Node3D
## Outro jogador: corpo com roupa e arma, movimento suavizado, nome e lanterna.

var jogo: Jogo
var id := 0
var corpo: Corpo
var nome: Label3D
var luz: SpotLight3D
var mao: ArmaMao
var arma := ""
var luneta := ""
var alvo := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var post := 0.0
var mira := 0.0
var nado := false
var vis := 1.0
var som := 0.0
var cheiro := 1.0
var vivo := true
var torre := false
var veic: Veiculo
var banco := 0
var t := 9.0                          # segundos desde a última notícia, contados de quando ela foi mandada
var _compasso := Compasso.new()
var _yaw := 0.0
var _passo := 0.0
var _novo := true

func setup(j: Jogo, i: int) -> void:
	jogo = j; id = i; corpo = Corpo.new(); add_child(corpo); corpo.montar(false); corpo.vestir(Rede.roupa(i)); physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	corpo.chao = func(x: float, z: float) -> float: var w := global_position + Basis(Vector3.UP, _yaw) * Vector3(x, 0, z); return jogo.lugares.piso(w.x, w.z, global_position.y) - global_position.y
	nome = Label3D.new(); nome.text = Rede.nome(i); nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED; nome.fixed_size = true; nome.pixel_size = 0.00065; nome.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"); nome.font_size = 34; nome.outline_size = 8; nome.modulate = Color(0.75, 0.92, 1.0, 0.9); nome.no_depth_test = true; nome.position.y = 2.05; add_child(nome)
	luz = SpotLight3D.new(); luz.spot_range = 40.0; luz.spot_angle = 24.0; luz.light_energy = 5.0; luz.visible = false; luz.position = Vector3(0.1, 1.5, -0.3); luz.distance_fade_enabled = true; luz.distance_fade_begin = 180.0; add_child(luz)

## 32 bytes: posição, giro, velocidade, postura, arma, o que os bichos percebem e a hora.
static func empacota(c: Cacador) -> PackedByteArray:
	var o := PackedByteArray(); o.resize(32); var p := c.global_position; var v := c.velocity; o.encode_float(0, p.x); o.encode_float(4, p.y); o.encode_float(8, p.z); o.encode_s16(12, int(wrapf(c.yaw, -PI, PI) * 10000.0)); o.encode_s16(14, int(c.pitch * 10000.0)); o.encode_s8(16, clampi(int(v.x * 10.0), -127, 127)); o.encode_s8(17, clampi(int(v.z * 10.0), -127, 127)); o.encode_u8(18, int(c.post_v * 100.0)); o.encode_u8(19, int((c.bin_o if c.bin_fora else c.mira) * 200.0)); o.encode_u8(20, 250 if c.bin_fora else (Armas.ORDEM.find(c.arma) + 1 if c.arma != "" and c.veic == null else 0)); o.encode_u8(21, Armas.LUNETAS.keys().find(c.luneta) + 1 if c.luneta != "" else 0)
	o.encode_u8(22, (1 if c.nadando else 0) | (2 if c.vivo else 0) | (4 if c.luz.visible else 0) | (8 if c.na_torre else 0) | (16 if c.veic else 0)); o.encode_u8(23, int(clampf(c.visivel, 0.0, 2.5) * 100.0)); o.encode_u8(24, int(clampf(c.som, 0.0, 250.0))); o.encode_u8(25, int(c.cheiro * 100.0)); o.encode_u8(26, int(clampf(c.saude, 0.0, 100.0))); o.encode_u8(27, int(c.puxa * 200.0)); o.encode_u32(28, Compasso.agora()); return o

func recebe(o: PackedByteArray) -> void:
	if o.size() < 28: return
	alvo = Vector3(o.decode_float(0), o.decode_float(4), o.decode_float(8)); if not alvo.is_finite(): alvo = global_position
	yaw = o.decode_s16(12) / 10000.0; pitch = o.decode_s16(14) / 10000.0; vel = Vector3(o.decode_s8(16) / 10.0, 0, o.decode_s8(17) / 10.0); post = o.decode_u8(18) / 100.0; mira = o.decode_u8(19) / 200.0; var a := o.decode_u8(20); var na: String = "binoculo" if a == 250 else (Armas.ORDEM[a - 1] if a > 0 and a <= Armas.ORDEM.size() else ""); var l := o.decode_u8(21); var nl: String = Armas.LUNETAS.keys()[l - 1] if a != 250 and l > 0 and l <= Armas.LUNETAS.size() else ""; var f := o.decode_u8(22); nado = f & 1 != 0; vivo = f & 2 != 0; luz.visible = f & 4 != 0; torre = f & 8 != 0; vis = o.decode_u8(23) / 100.0; som = o.decode_u8(24); cheiro = o.decode_u8(25) / 100.0
	if na != arma or nl != luneta:
		arma = na; luneta = nl; mao = null; corpo.por_arma(arma, Armas.luneta_modelo(luneta)); if arma != "": mao = ArmaMao.new(arma, corpo.arma)
	if mao and mao.tipo == "arco": mao.puxa = o.decode_u8(27) / 200.0
	if _novo or global_position.distance_to(alvo) > 14.0: global_position = alvo; _yaw = yaw; _novo = false
	t = _compasso.idade(o.decode_u32(28)) if o.size() >= 32 else 0.0

func retrato() -> Dictionary: return {"pos": global_position, "vis": vis, "som": som, "cheiro": cheiro, "alto": lerpf(1.66, 0.34, clampf(post * 0.5, 0.0, 1.0)), "vivo": vivo and t < 5.0, "carro": veic != null}
func boca() -> Vector3: return corpo.arma.global_transform * ArmaLib.vec(ArmaLib.info(arma).boca) if corpo.arma else global_position + Vector3(0, 1.5, 0)

func sentar(v: Veiculo, b: int) -> void:
	veic = v; banco = b; corpo.assento = v.pose_de(b) if v else ""
	if not v: corpo.transform = Transform3D.IDENTITY; corpo.volante = 0.0

func _process(dt: float) -> void:
	t += dt; _compasso.aqui += dt; visible = not _novo
	if veic and is_instance_valid(veic):
		var x := veic.global_transform * Transform3D(Basis.IDENTITY, ArmaLib.vec(PropLib.info(veic.modelo).assentos[banco])); global_position = veic.global_position; corpo.global_transform = x; corpo.volante = veic.volante if banco == 0 else 0.0; corpo.pose(dt); nome.position.y = 2.3; return
	var p := alvo + vel * minf(t, 0.35); global_position = global_position.lerp(p, 1.0 - exp(-dt * 12.0)); _yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-dt * 14.0)); corpo.basis = Basis(Vector3.UP, _yaw); luz.basis = Basis.from_euler(Vector3(pitch, _yaw, 0)); corpo.vel = Basis(Vector3.UP, -_yaw) * vel; corpo.post = lerpf(corpo.post, post, 1.0 - exp(-dt * 10.0)); corpo.mira = lerpf(corpo.mira, mira, 1.0 - exp(-dt * 12.0)); corpo.inclina = lerpf(corpo.inclina, pitch, 1.0 - exp(-dt * 12.0)); corpo.nado = 1.0 if nado else 0.0
	if mao: mao.tick(dt); corpo.alvo_r = mao.r; corpo.alvo_l = mao.l; corpo.tem_mao_l = mao.tem_l; corpo.dedos_r = mao.dedos_r; corpo.dedos_l = mao.dedos_l
	corpo.pose(dt); nome.position.y = lerpf(2.05, 0.9, clampf(post * 0.5, 0.0, 1.0)); var v := Vector2(vel.x, vel.z).length(); _passo += v * dt
	if _passo > (1.28 if v > 3.0 else 0.78): _passo = 0.0; if post < 1.5: Som.passo_em(global_position, 0.8 if v > 3.0 else 0.4)
