extends "base.gd"
## O que os outros veem não treme quando a internet varia. Um amigo correndo, um jipe a 72 km/h e um animal em fuga andam em linha reta e com
## velocidade constante, depois param de repente várias vezes; as mensagens deles chegam atrasadas, com variação, perda e soluço.
## Não usa rede nem relógio: a mesma semente dá sempre a mesma medida.
const Q := 1.0 / 60.0
const REDES := {"casa": [4.0, 2.0, 0.0, 0.0], "boa": [60.0, 10.0, 0.5, 0.0], "media": [140.0, 30.0, 2.0, 0.0], "ruim": [250.0, 60.0, 5.0, 200.0]}      # ida e volta, variação (ms), perda (%), soluço (ms)
const LISO := {"casa": 0.8, "boa": 1.0, "media": 1.2, "ruim": 2.0}      # quanto a velocidade vista pode variar, em %
const COISAS := {"amigo correndo": [4, 5.5], "carona a 72 km/h": [4, 20.0], "animal em fuga": [7, 14.0]}      # quadros entre mensagens, m/s
const DURA := 25.0                    # segundos de caminho
const VOLTA := 3.07                   # não combina com o passo das mensagens: cada parada cai em um ponto diferente entre duas
const ANDA := 2.03
var r := RandomNumberGenerator.new()
var o := Vector3.ZERO
var com_hora := true
var b: Node3D
var ve: RigidBody3D
var a: RefCounted

## Hora em que cada mensagem chega; -1 quando se perde.
func chegadas(rede: Array, n: int, cada: int) -> PackedFloat64Array:
	var s := PackedFloat64Array(); var ult := 0.0; var sol := 3.0; var par: float = float(rede[3]) * 0.001
	for i in n:
		var t := i * cada * Q; var d: float = rede[0] * 0.0005 - log(maxf(r.randf(), 1e-6)) * rede[1] * 0.0005
		if par > 0.0 and t > sol: d += maxf(0.0, par - (t - sol)); if t > sol + par: sol = t + 4.0
		if r.randf() * 100.0 < float(rede[2]): s.append(-1.0); continue
		var c := t + d; if r.randf() > 0.01: c = maxf(c, ult)
		ult = maxf(ult, c); s.append(c)
	return s

func manda(oque: String, x: float, v: float, la: int) -> void:
	if not com_hora: la = 0
	var m := PackedByteArray()
	match oque:
		"amigo correndo": m.resize(32); m.encode_float(0, o.x + x); m.encode_float(4, o.y); m.encode_float(8, o.z); m.encode_s16(12, int(-PI / 2.0 * 10000.0)); m.encode_s8(16, int(v * 10.0)); m.encode_u8(22, 2); m.encode_u32(28, la); b.recebe(m)
		"carona a 72 km/h": ve.aplicar([240, Vector3(o.x + x, 400.0, o.z), Quaternion.IDENTITY, Vector3(v, 0, 0), 0.0, 1.0, 0.0, false, false] + ([la] if la > 0 else []))
		_:
			m.resize(14 if la > 0 else 10); m.encode_u8(0, a.id); m.encode_s16(1, int((x - 168.0) * 15.9)); m.encode_s16(3, int(o.z * 15.9)); m.encode_u8(5, 64); m.encode_u8(6, a.CLIPS.find("run") | (a.est << 4)); m.encode_u8(7, int(v * 10.0)); m.encode_u8(8, 255); m.encode_u8(9, a.ger & 255)
			if la > 0: m.encode_u32(10, la)
			j.fauna.aplicar_retrato(m)

func passa(oque: String) -> float:
	match oque:
		"amigo correndo": b._process(Q); return b.global_position.x - o.x
		"carona a 72 km/h": ve._seguir(Q); return ve.global_position.x - o.x
	if "_compasso" in j.fauna: j.fauna._compasso.aqui += Q
	j.fauna._seguir(a, Q); return a.pos.x + 168.0

## Onde a coisa está de verdade: reta sem fim, ou andando ANDA segundos e parada até completar VOLTA
static func verdade(t: float, v: float, para: bool) -> Vector2: return Vector2(v * t, v) if not para else Vector2(v * (floorf(t / VOLTA) * ANDA + minf(fposmod(t, VOLTA), ANDA)), v if fposmod(t, VOLTA) < ANDA else 0.0)

## O que aparece na tela durante o caminho inteiro
func filme(rede: Array, oque: String, para: bool) -> PackedFloat64Array:
	r.seed = 11; b = load("res://scripts/boneco.gd").new(); j.add_child(b); b.setup(j, 99); b.set_process(false); ve = j.novo_veiculo(240, "jipe", 5, Transform3D(Basis.IDENTITY, Vector3(o.x, 400.0, o.z))); ve.assumir(false); ve.motorista = 5; ve.set_physics_process(false); ve.set_process(false); a.net_t = 9.0; a.pos = Vector3(-168.0, 0, o.z)
	var cada: int = COISAS[oque][0]; var v: float = COISAS[oque][1]; var n := int(DURA / Q / cada); var ch := chegadas(rede, n, cada); var fila := []; for i in n: if ch[i] >= 0.0: fila.append([ch[i], i])
	fila.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0]); var k := 0; var xs := PackedFloat64Array()
	for f in int(DURA / Q):
		while k < fila.size() and fila[k][0] <= f * Q: var t: float = fila[k][1] * cada * Q; var w := verdade(t, v, para); manda(oque, w.x, w.y, int(round(t * 1000.0)) + 123456); k += 1
		xs.append(passa(oque))
	b.queue_free(); ve.motorista = 0; j.tirar_veiculo(240); return xs

## [maior balanço em cm, variação da velocidade em %, atraso médio em ms]
func reta(rede: Array, oque: String) -> Array:
	var xs := filme(rede, oque, false); var v: float = COISAS[oque][1]; var de := int(4.0 / Q); var at := 0.0; var mx := 0.0; var sv := 0.0; for f in range(de, xs.size()): at += (f * Q * v - xs[f]) / (xs.size() - de)
	for f in range(de, xs.size()): mx = maxf(mx, absf(f * Q * v - xs[f] - at)); sv += pow((xs[f] - xs[f - 1]) / Q / v - 1.0, 2.0)
	return [mx * 100.0, sqrt(sv / (xs.size() - de)) * 100.0, at / v * 1000.0]

## Quanto a imagem passa do ponto e volta quando a coisa para, em cm: [média, pior]
func freada(rede: Array, oque: String) -> Array:
	var xs := filme(rede, oque, true); var v: float = COISAS[oque][1]; var so := 0.0; var pior := 0.0
	for p in range(1, 8):
		var fim := verdade((p + 0.9) * VOLTA, v, true).x; var mx := -INF; for f in range(int((p * VOLTA + ANDA - 0.1) / Q), int((p + 0.98) * VOLTA / Q)): mx = maxf(mx, xs[f])
		so += maxf(0.0, mx - fim) / 7.0; pior = maxf(pior, mx - fim)
	return [so * 100.0, pior * 100.0]

func roda() -> void:
	if not await abre(arg("mapa", "savana")): ok(false, "abrir o mapa"); return
	var p: Vector3 = j.eu.global_position; o = Vector3(p.x, p.y, p.z); for x: RefCounted in j.fauna.todos: if not x.sumido and not x.morto(): a = x; break
	var i0: Vector3 = a.pos
	for oque: String in COISAS:
		for nome: String in REDES:
			com_hora = true; var m := reta(REDES[nome], oque); var f := freada(REDES[nome], oque); com_hora = false; var w := reta(REDES[nome], oque); var g := freada(REDES[nome], oque)
			print("%-17s internet %-6s balanço %5.1f cm, velocidade %4.1f%%, atraso %3.0f ms, freada passa %4.1f cm (pior %4.1f) | sem a hora: %5.1f cm, %4.1f%%, %3.0f ms, %4.1f (%4.1f)" % ([oque, nome] + m + f + w + g))
			ok(m[1] < LISO[nome], "%s com internet %s anda liso (velocidade varia %.1f%%, limite %.1f%%)" % [oque, nome, m[1], LISO[nome]])
			ok(m[2] < w[2] + 25.0, "%s com internet %s não fica mais atrasado (%.0f e %.0f ms)" % [oque, nome, m[2], w[2]])
			ok(f[0] < g[0] + 0.02 * float(COISAS[oque][1]) * 100.0, "%s com internet %s não passa mais do ponto ao parar (%.1f e %.1f cm)" % [oque, nome, f[0], g[0]])
	a.pos = i0
