class_name ArmaVm
extends Node3D
## Braços e arma na tela: posição na cintura e na mira, balanço, recuo e respiração. Filho da câmera.

var corpo: Corpo
var mao: ArmaMao
var luneta := ""
var mira := 0.0
var correndo := 0.0
var baixa := 0.0                 # 1 = guardada fora da tela
var fase := 0.0
var passo := 0.0                 # 0..1 quanto está andando
var inercia := Vector2.ZERO      # giro recente da câmera
var recuo := Vector3.ZERO        # x sobe, y lado, z para trás
var _rv := Vector3.ZERO
var _in := Vector2.ZERO
var _punho := 0.0                # 1 = punho baixo, para a manga não tapar a mira aberta

func coice(forca: float) -> void:
	_rv += Vector3(forca * 1.35, randf_range(-0.35, 0.35) * forca, forca * 0.62)

func alvo_mira() -> Transform3D:
	## arma alinhada ao olho
	var i := mao.i; var z := 0.0; var y := 0.0
	if luneta != "": var li := ArmaLib.info(Armas.luneta_modelo(luneta)); y = float(i.luneta[1]) + float(li.eixo); z = float(i.luneta[2]) + float(li.ocular) + 0.085
	elif mao.tipo == "arco": y = 0.0745; z = 0.50; return Transform3D(Basis(Vector3.BACK, -0.0), Vector3(0.0, -y, -z - 0.10))
	elif mao.tipo == "revolver": y = float(i.mira[1]); z = 0.46
	elif mao.tipo == "bino": return Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.118))
	else: y = float(i.mira[1]); z = 0.345
	return Transform3D(Basis.IDENTITY, Vector3(0, -y, -z))

func quadril() -> Transform3D:
	match mao.tipo:
		"bino": return Transform3D(Basis.from_euler(Vector3(-0.34, 0.0, 0.0)), Vector3(0.0, -0.150, -0.300))
		"revolver": return Transform3D(Basis.from_euler(Vector3(0.05, 0.06, 0.02)), Vector3(0.112, -0.102, -0.42))
		"arco": return Transform3D(Basis.from_euler(Vector3(0.02, 0.05, -0.42)), Vector3(0.02, -0.16, -0.62))
	return Transform3D(Basis.from_euler(Vector3(0.030, 0.040, 0.0)), Vector3(0.112, -0.150, -0.335))

func posicionar(dt: float) -> void:
	if not mao or not corpo.arma: return
	_rv += (-recuo * 210.0 - _rv * 22.0) * dt; recuo += _rv * dt; _in = _in.lerp(inercia, 1.0 - exp(-dt * 10.0)); var m := smoothstep(0.0, 1.0, mira); var q := quadril(); var c := correndo * (1.0 - m)
	var cor := Transform3D(Basis.from_euler(Vector3(-0.30, 0.72, 0.18)), Vector3(0.10, -0.225, -0.27))
	if mao.tipo == "bino": cor = q.translated(Vector3(0, -0.05, 0.02))
	if mao.tipo == "arco": cor = Transform3D(Basis.from_euler(Vector3(-0.35, 0.15, -0.9)), Vector3(-0.05, -0.32, -0.55))
	q = q.interpolate_with(cor, c); var x := q.interpolate_with(alvo_mira(), m)
	var k := (1.0 - m * 0.92) * passo; x.origin += Vector3(sin(fase * TAU) * 0.0125, -absf(cos(fase * TAU)) * 0.0135, 0.0) * k * (1.0 + c); x.basis = x.basis * Basis.from_euler(Vector3(cos(fase * TAU * 2.0) * 0.008, sin(fase * TAU) * 0.014, sin(fase * TAU) * 0.018) * k * (1.0 + c))
	var iv := _in.clamp(Vector2(-4, -4), Vector2(4, 4)) * (1.0 - m * 0.85); x.origin += Vector3(iv.x * 0.0055, -iv.y * 0.0045, 0); x.basis = Basis.from_euler(Vector3(-iv.y * 0.010, iv.x * 0.014, iv.x * 0.010)) * x.basis
	x.basis = x.basis * Basis.from_euler(mao.giro * (1.0 - m * 0.55)); x.origin += mao.desce * (1.0 - m * 0.4)
	x.origin += Vector3(0, recuo.x * 0.10, recuo.z * 0.16); x.basis = x.basis * Basis.from_euler(Vector3(recuo.x * 0.55, recuo.y * 0.5, 0)); x.origin.y -= baixa * 0.55; x.basis = x.basis * Basis(Vector3.RIGHT, -baixa * 0.9)
	corpo.giro_corpo = {"revolver": 0.10, "bino": 0.0}.get(mao.tipo, 0.55); corpo.position = Vector3(0.02, -1.61, 0.03 + 0.05 * m) if mao.tipo != "arco" else Vector3(0.0, -1.60, 0.08); corpo.arma.transform = Transform3D(Basis.IDENTITY, -corpo.position) * x
	_punho = move_toward(_punho, m if luneta == "" and mao.estado == "pronta" and not mao.tipo in ["arco", "revolver", "bino"] else 0.0, dt * 7.0); corpo.alvo_r = Transform3D(Basis(Vector3.RIGHT, 0.62 * smoothstep(0.0, 1.0, _punho)) * mao.r.basis, mao.r.origin); corpo.alvo_l = mao.l; corpo.dedos_r = mao.dedos_r; corpo.dedos_l = mao.dedos_l; corpo.gatilho = mao.gat; corpo.tem_mao_l = mao.tem_l; corpo.pose_bracos(dt)
