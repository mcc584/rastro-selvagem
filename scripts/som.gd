extends Node
## Todos os sons: efeitos, passos, tiros com distância, bichos, motores, natureza por bioma e música.

const DIR := "res://assets/audio/"
const V_SOM := 340.0
## barulho de fundo por bioma: [dia, noite]
const FUNDO := {"serra": ["mata_dia", "mata_noite"], "pantanal": ["brejo_dia", "brejo_noite"], "savana": ["campo_dia", "campo_noite"]}
## sons soltos ao redor do jogador: [nome, de dia, à noite, altura]
const SOLTOS := {
	"serra": [["ave_canto", 1.0, 0.0, 8.0], ["ave_trinado", 0.8, 0.0, 9.0], ["ave_cuco", 0.35, 0.0, 14.0], ["ave_corvo", 0.4, 0.0, 22.0], ["ave_picapau", 0.35, 0.0, 10.0], ["ave_coruja", 0.0, 0.8, 9.0], ["galho", 0.15, 0.25, 3.0]],
	"pantanal": [["ave_canto", 0.6, 0.0, 6.0], ["ave_arara", 0.55, 0.0, 18.0], ["ave_aracua", 0.45, 0.0, 9.0], ["ave_bemtevi", 0.9, 0.0, 9.0], ["ave_coruja", 0.0, 0.5, 9.0], ["sapo_boi", 0.05, 0.9, 0.3], ["peixe", 0.25, 0.25, 0.1]],
	"savana": [["ave_rola", 1.0, 0.0, 6.0], ["ave_trinado", 0.5, 0.0, 6.0], ["ave_galinha", 0.4, 0.0, 0.5], ["ave_aguia", 0.25, 0.0, 40.0], ["ave_noite", 0.0, 0.7, 3.0], ["hiena", 0.0, 0.18, 1.0]],
}
const VOZ := {"leoa": "leao"}
var jogo: Jogo
var _cache := {}
var _dois: Array[AudioStreamPlayer] = []
var _tres: Array[AudioStreamPlayer3D] = []
var _lacos := {}                            # nome -> [player, volume atual, volume pedido, tom]
var _mus: Array[AudioStreamPlayer] = []
var _mi := 0
var _mus_nome := ""
var _mus_t := 60.0
var _solto_t := 4.0
var _motores := {}                          # Veiculo -> {nome: player}
var _agua_f := 0.0
var _mar_d := INF
var _agua_t := 0.0
var _baixa: AudioEffectLowPassFilter
var _abafado := 0.0
var _quer_abafar := false
var _fila := []                             # sons com atraso: [tempo, chamada]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in ["Mundo", "Natureza", "Efeitos", "Musica", "Tela"]:
		AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, "Mundo" if n in ["Natureza", "Efeitos"] else "Master")
	_baixa = AudioEffectLowPassFilter.new(); _baixa.cutoff_hz = 20000.0; AudioServer.add_bus_effect(AudioServer.get_bus_index("Mundo"), _baixa); var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.5; AudioServer.add_bus_effect(0, lim)
	for i in 18: var p := AudioStreamPlayer.new(); add_child(p); _dois.append(p)
	for i in 26: var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.attenuation_filter_cutoff_hz = 20500.0; p.bus = "Efeitos"; add_child(p); _tres.append(p)
	for i in 2: var p := AudioStreamPlayer.new(); p.bus = "Musica"; add_child(p); _mus.append(p)
	volumes(); Cfg.changed.connect(volumes)

func volumes() -> void:
	for q: Array in [["Master", Cfg.vol], ["Natureza", Cfg.vol_amb], ["Musica", Cfg.vol_mus]]: var i := AudioServer.get_bus_index(q[0]); AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(q[1]), 0.0001))); AudioServer.set_bus_mute(i, float(q[1]) < 0.005)

## Carrega um som; nomes com variações (nome_1, nome_2...) são sorteados.
func _acha(n: String) -> AudioStream:
	if not _cache.has(n):
		var l: Array[AudioStream] = []
		for s: String in [n, n + "_1", n + "_2", n + "_3", n + "_4", n + "_5", n + "_6"]:
			for e: String in [".wav", ".ogg"]: if ResourceLoader.exists(DIR + s + e): l.append(load(DIR + s + e))
		_cache[n] = l
	var a: Array = _cache[n]; return null if a.is_empty() else a[randi() % a.size()]

func tocar(n: String, db := 0.0, tom := 1.0, canal := "Tela") -> void:
	var s := _acha(n)
	if not s: return
	for p in _dois:
		if p.playing: continue
		p.stream = s; p.volume_db = db; p.pitch_scale = maxf(tom, 0.05); p.bus = canal; p.play(); return

## Som em um ponto do mundo; o de longe chega atrasado e abafado.
func tocar_em(n: String, pos: Vector3, db := 0.0, alcance := 120.0, tom := 1.0) -> void:
	var s := _acha(n)
	if not s or not jogo or not jogo.eu: return
	var o := jogo.eu.cam.global_position; var d := pos.distance_to(o)
	if d > alcance * 1.6: return
	if d > 45.0: _fila.append([d / V_SOM, _toca3.bind(s, pos, db, alcance, tom)])
	else: _toca3(s, pos, db, alcance, tom)

func _toca3(s: AudioStream, pos: Vector3, db: float, alcance: float, tom: float) -> void:
	for p in _tres:
		if p.playing: continue
		p.stream = s; p.global_position = pos; p.volume_db = db + 6.0; p.unit_size = clampf(alcance * 0.075, 1.5, 60.0); p.max_distance = alcance * 1.6; p.pitch_scale = maxf(tom, 0.05); p.attenuation_filter_cutoff_hz = 5000.0; p.attenuation_filter_db = -20.0; p.play(); return

func em_no(n: String, no: Node3D, db := 0.0, alcance := 80.0) -> void:
	var s := _acha(n)
	if not s: return
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.volume_db = db + 4.0; p.unit_size = alcance * 0.09; p.max_distance = alcance * 1.6; p.bus = "Efeitos"; no.add_child(p); p.finished.connect(p.queue_free); p.play()

# ------------------------------------------------------------------ passos, tiros e pancadas
func passo(sup: String, forca := 0.5) -> void: tocar("passo_" + sup, lerpf(-27.0, -11.0, clampf(forca, 0.0, 1.0)), randf_range(0.92, 1.08), "Efeitos")

func passo_em(p: Vector3, forca := 0.5) -> void:
	if not jogo or not jogo.land: return
	var s := "relva"; var c := [["folhas", 0], ["relva", 1], ["terra", 2], ["areia", 3], ["terra", 4], ["pedra", 5]]; var m := 0.0
	for q: Array in c: var v := jogo.land.cover(p.x, p.z, q[1]); if v > m: m = v; s = q[0]
	if jogo.land.depth(p.x, p.z) > 0.12: s = "agua"
	tocar_em("passo_" + s, p, lerpf(-16.0, -4.0, forca), 45.0, randf_range(0.92, 1.08))

func tiro(arma: String, abafado: bool, pos: Vector3, meu: bool) -> void:
	var q: Dictionary = Armas.ARMAS[arma]; var arco: bool = q.tipo == "arco"; var base := "tiro_" + arma + ("_abafado" if abafado and not arco else ""); var tom := randf_range(0.97, 1.03)
	if meu:
		tocar(base, 0.0 if not arco else -6.0, tom, "Efeitos")
		if not arco and not abafado: tocar("eco_mata" if jogo and jogo.bioma == "serra" else "eco_campo", -7.0, tom, "Efeitos")
		return
	if not jogo or not jogo.eu: return
	var d := pos.distance_to(jogo.eu.cam.global_position)
	if arco or abafado: tocar_em(base, pos, 0.0, 60.0 if arco else 380.0, tom)
	elif d < 160.0: tocar_em(base, pos, 8.0, 900.0, tom)
	else: tocar_em("tiro_longe", pos, 10.0, 1800.0, tom * clampf(1.25 - float(q.recuo) * 0.09, 0.8, 1.25))

func impacto(tipo: String, p: Vector3, _ouv := Vector3.ZERO) -> void:
	match tipo:
		"carne": pass
		"chao": tocar_em("bate_terra", p, -2.0, 160.0, randf_range(0.9, 1.1))
		"agua": tocar_em("bate_agua", p, 0.0, 200.0, randf_range(0.9, 1.1))
		"tronco", "madeira": tocar_em("bate_madeira", p, 0.0, 180.0, randf_range(0.9, 1.1))
		"pedra": tocar_em("bate_pedra", p, 0.0, 260.0, randf_range(0.9, 1.1))
		"metal": tocar_em("bate_metal", p, 0.0, 260.0, randf_range(0.9, 1.1))

func trovao(d: float) -> void:
	_fila.append([d / V_SOM, func() -> void: tocar("trovao_perto" if d < 900.0 else "trovao_longe", clampf(2.0 - d / 420.0, -16.0, 2.0), randf_range(0.85, 1.1), "Natureza")])

## Voz de um animal. que: chama, ataca, dor ou alerta.
func bicho(b: Bicho, que: String) -> void:
	var v: String = VOZ.get(b.modelo, b.f.sp); var n := "b_%s_%s" % [v, que]
	if _acha(n) == null: n = "b_%s_chama" % v
	var t := clampf(pow(float(b.e.h) / maxf(b.alt, 0.05), 0.35), 0.85, 1.25); tocar_em(n, b.centro(), 4.0 if que != "chama" else 6.0, 420.0 if b.alt > 0.7 or b.f.sp in ["lobo", "onca"] else 170.0, t * randf_range(0.95, 1.05) * (0.92 if not b.f.macho and b.f.sp == "leao" else 1.0))

# ------------------------------------------------------------------ laços contínuos
func _laco(n: String, vol: float, tom := 1.0, canal := "Natureza") -> void:
	if not _lacos.has(n):
		var s := _acha(n)
		if not s: return
		if s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED: (s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD; (s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).get_length() * (s as AudioStreamWAV).mix_rate)
		elif s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new(); p.stream = s; p.bus = canal; p.volume_db = -80.0; add_child(p); _lacos[n] = [p, 0.0, 0.0, 1.0]
	_lacos[n][2] = vol; _lacos[n][3] = tom

func _mistura(dt: float) -> void:
	for n: String in _lacos:
		var q: Array = _lacos[n]; var p: AudioStreamPlayer = q[0]; q[1] = lerpf(q[1], q[2], 1.0 - exp(-dt * 1.6)); p.pitch_scale = lerpf(p.pitch_scale, maxf(q[3], 0.1), 1.0 - exp(-dt * 2.0))
		if q[1] > 0.002:
			if not p.playing: p.play(randf() * p.stream.get_length())
			p.volume_db = linear_to_db(q[1])
		elif p.playing: p.stop()

func ligar(j: Jogo) -> void: jogo = j; _solto_t = 3.0; _mus_t = randf_range(150.0, 260.0); musica(""); _agua_t = 0.0

func desligar() -> void:
	jogo = null; _fila.clear(); _motores.clear(); _quer_abafar = false
	for n: String in _lacos: _lacos[n][2] = 0.0
	for p in _tres: p.stop()

func abafar(on: bool) -> void: _quer_abafar = on

func _process(dt: float) -> void:
	for i in range(_fila.size() - 1, -1, -1):
		_fila[i][0] = float(_fila[i][0]) - dt
		if _fila[i][0] <= 0.0: var c: Callable = _fila[i][1]; _fila.remove_at(i); c.call()
	_mistura(dt); _toca_musica(dt); var sub := jogo != null and is_instance_valid(jogo) and jogo.pronto and jogo.land.water(jogo.eu.cam.global_position.x, jogo.eu.cam.global_position.z) > jogo.eu.cam.global_position.y; _abafado = move_toward(_abafado, 1.0 if sub else (0.55 if _quer_abafar else 0.0), dt * 5.0); _baixa.cutoff_hz = lerpf(20000.0, 420.0, pow(_abafado, 0.35)); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Mundo"), -9.0 * _abafado)
	if jogo and is_instance_valid(jogo) and jogo.pronto and not get_tree().paused: _natureza(dt); _roncos(dt)

func _natureza(dt: float) -> void:
	var c := jogo.ceu; var o := jogo.eu.cam.global_position; var v := c.vento().length(); var dia := c.dia; var ch := c.chuva; var mata := jogo.land.cover(o.x, o.z, 6); var f: Array = FUNDO[jogo.bioma]; var calmo := 1.0 - 0.75 * ch
	_laco(f[0], 0.34 * smoothstep(0.15, 0.6, dia) * calmo); _laco(f[1], 0.36 * smoothstep(0.45, 0.10, dia) * calmo); _laco("vento_campo", clampf(0.05 + v * 0.55, 0.0, 0.8) * lerpf(1.0, 0.55, mata), 0.85 + v * 0.35); _laco("vento_folhas", clampf(v * 0.75, 0.0, 0.8) * mata, 0.9 + v * 0.2)
	_laco("chuva_leve", 0.50 * smoothstep(0.02, 0.35, ch) * smoothstep(1.0, 0.55, ch)); _laco("chuva_forte", 0.60 * smoothstep(0.35, 0.95, ch)); _laco("chuva_telhado", 0.55 * smoothstep(0.05, 0.6, ch) if jogo.lugares.dentro(o) else 0.0)
	_agua_t -= dt
	if _agua_t <= 0.0: _agua_t = 0.7; _procura_agua(o)
	_laco("rio", _agua_f, 1.0); var mar := 0.0
	if jogo.bioma == "savana": mar = clampf(1.0 - (_mar_d - 10.0) / 190.0, 0.0, 1.0)
	_laco("mar", 0.75 * mar * mar)
	if jogo.eu.correndo or jogo.eu.folego < 0.45: _laco("ofego", clampf(0.55 - jogo.eu.folego, 0.0, 0.45) * 1.2, 1.0, "Efeitos")
	else: _laco("ofego", 0.0, 1.0, "Efeitos")
	_laco("coracao", 0.6 * smoothstep(40.0, 10.0, jogo.eu.saude) if jogo.eu.vivo else 0.0, 1.0, "Efeitos")
	_solto_t -= dt
	if _solto_t <= 0.0: _solto_t = randf_range(2.2, 9.0) * (1.0 + 2.5 * ch); _som_solto(o, dia, ch)

func _procura_agua(o: Vector3) -> void:
	var f := 0.0; _mar_d = INF; var l := jogo.land
	for r: float in [0.0, 8.0, 18.0, 34.0, 55.0]:
		for k in (1 if r == 0.0 else 8):
			var a := k * TAU / 8.0; var x := o.x + cos(a) * r; var z := o.z + sin(a) * r; var w := l.water(x, z)
			if w < -900.0 or l.depth(x, z) < 0.05: continue
			if jogo.bioma == "savana" and w < 0.6 and z > 900.0: _mar_d = minf(_mar_d, r); continue
			f = maxf(f, (0.10 + clampf(l.current(x, z).y, 0.0, 1.0) * 0.75) * (1.0 - r / 62.0))
	_agua_f = clampf(f, 0.0, 0.8)
	if jogo.bioma == "savana" and o.z > 780.0 and _mar_d == INF: _mar_d = maxf(1058.0 - o.z, 0.0)

func _som_solto(o: Vector3, dia: float, ch: float) -> void:
	var l: Array = SOLTOS[jogo.bioma]; var s := 0.0; var w := []
	for q: Array in l: var p := (float(q[1]) * dia * (1.0 - ch) + float(q[2]) * (1.0 - dia)); w.append(p); s += p
	if s < 0.05 or randf() > s: return
	var r := randf() * s
	for i in l.size():
		r -= w[i]
		if r <= 0.0: var a := randf() * TAU; var d := randf_range(16.0, 62.0); var x := o.x + cos(a) * d; var z := o.z + sin(a) * d; tocar_em(l[i][0], Vector3(x, jogo.land.height(x, z) + float(l[i][3]), z), randf_range(-6.0, 0.0), 130.0, randf_range(0.94, 1.06)); return

# ------------------------------------------------------------------ motores
func veiculo(v: Veiculo) -> void:
	var m := "quad" if v.modelo == "quadriciclo" else "jipe"; var d := {}
	for k: String in ["baixo", "medio", "alto", "rola"]:
		var s := _acha("motor_%s_%s" % [m, k] if k != "rola" else "pneu_terra")
		if not s: continue
		if s is AudioStreamWAV: (s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD; (s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).get_length() * (s as AudioStreamWAV).mix_rate)
		var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "Efeitos"; p.unit_size = 9.0; p.max_distance = 420.0; p.volume_db = -60.0; p.attenuation_filter_cutoff_hz = 6000.0; v.add_child(p); d[k] = p
	_motores[v] = d; v.tree_exiting.connect(func() -> void: _motores.erase(v))

func _roncos(_dt: float) -> void:
	for v: Veiculo in _motores:
		if not is_instance_valid(v): continue
		var d: Dictionary = _motores[v]; var on: bool = v.ligado; var a := float(v.d.rpm[0]); var b := float(v.d.rpm[1]); var r := clampf((v.rpm - a) / (b - a), 0.0, 1.0); var ac := absf(v.acel); var dentro := -3.0 if v == jogo.eu.veic else 0.0
		var pesos := {"baixo": clampf(1.0 - r * 2.6, 0.0, 1.0), "medio": clampf(1.0 - absf(r - 0.42) * 2.8, 0.0, 1.0), "alto": clampf((r - 0.40) * 2.2, 0.0, 1.0)}; var refs := {"baixo": a, "medio": lerpf(a, b, 0.42), "alto": lerpf(a, b, 0.85)}
		for k: String in pesos:
			if not d.has(k): continue
			var p: AudioStreamPlayer3D = d[k]; var g: float = pesos[k] * (0.45 + 0.55 * ac) if on else 0.0
			if g > 0.004 and not p.playing: p.play(randf())
			elif g <= 0.004 and p.playing: p.stop()
			p.volume_db = linear_to_db(maxf(g, 0.0001)) + dentro; p.pitch_scale = clampf(v.rpm / float(refs[k]), 0.4, 2.2)
		if d.has("rola"):
			var p: AudioStreamPlayer3D = d.rola; var g := clampf(absf(v.vel) / 16.0, 0.0, 1.0)
			if g > 0.01 and not p.playing: p.play(randf())
			elif g <= 0.01 and p.playing: p.stop()
			p.volume_db = linear_to_db(maxf(g * (0.55 + v.patina * 0.6), 0.0001)) + dentro - 3.0; p.pitch_scale = 0.75 + g * 0.55

# ------------------------------------------------------------------ música
func musica(n: String) -> void:
	if n == _mus_nome: return
	_mus_nome = n
	if n == "": return
	var s := _acha("mus_" + n)
	if not s: return
	_mi = 1 - _mi; _mus[_mi].stream = s; _mus[_mi].volume_db = -50.0; _mus[_mi].play()

func _toca_musica(dt: float) -> void:
	for i in 2:
		var p := _mus[i]
		if not p.playing: continue
		var alvo := 0.0 if i == _mi and _mus_nome != "" else -60.0; p.volume_db = move_toward(p.volume_db, alvo, dt * (14.0 if alvo < -50.0 else 26.0)); if p.volume_db <= -59.0: p.stop()
	if jogo and is_instance_valid(jogo) and jogo.pronto:
		# de vez em quando, uma peça curta e calma
		_mus_t -= dt
		if _mus_t <= 0.0 and not jogo.perigo() and jogo.alvo_tiro.is_empty(): _mus_t = randf_range(420.0, 700.0); _mus_nome = ""; musica("noite" if jogo.ceu.dia < 0.3 else jogo.bioma)
		elif _mus_nome != "" and not _mus[_mi].playing: _mus_nome = ""
	elif not jogo and _mus_nome == "menu" and not _mus[_mi].playing and _mus[_mi].stream: _mus[_mi].play()
