class_name Cacador
extends CharacterBody3D
## O jogador deste computador: andar, mirar, atirar, recarregar, binóculo, chamariz, saúde e fôlego.
## O chão é calculado (Lugares.piso); a física só cuida de troncos, paredes e veículos.

signal desmaiou(motivo: String)
signal machucou(dano: float, de: Vector3)
const OLHOS := [1.66, 1.08, 0.34]
const VEL := [2.0, 1.25, 0.55]
const CORRE := 5.2
const SOM_PASSO := {"relva": 1.0, "folhas": 1.45, "terra": 0.85, "areia": 0.65, "pedra": 0.95, "agua": 1.9, "madeira": 1.1}

var jogo: Jogo
var land: Land
var cam: Camera3D
var vm: ArmaVm
var corpo: Corpo                    # visto de fora e na sombra
var luz: SpotLight3D
var yaw := 0.0
var pitch := 0.0
var post := 0                       # 0 em pé, 1 agachado, 2 deitado
var post_v := 0.0
var olho := 1.66
var no_chao := true
var vy := 0.0
var saude := 100.0
var folego := 1.0
var ar := 1.0                       # ar preso ao mirar
var sem_ar := 0.0
var prende := false
var t_dano := 99.0
var vivo := true
var preso := false                  # subindo a torre, descansando
var correndo := false
var nadando := false
var andando := 0.0                  # 0..1
var som := 0.0                      # raio do barulho (m)
var visivel := 1.0
var cheiro := 1.0
var t_odor := 0.0
var sup := "relva"
var na_torre := false
# arma
var vaga := 0                       # posição em Perfil.d.equip; -1 = mãos livres
var arma := ""
var mao: ArmaMao
var luneta := ""
var mirando := false
var mira := 0.0
var z_i := 0                        # aumento escolhido
var troca := 0.0                    # animação de guardar e sacar
var _prox := -2
var t_tiro := 0.0
var recarga := 0                    # cartuchos que faltam colocar
var puxa := 0.0
var rec := Vector2.ZERO             # coice na câmera
var _rec_v := Vector2.ZERO
var bal := Vector2.ZERO
var _tb := 0.0
# binóculo, chamariz, itens
var bino := false                   # olhando pelas lentes
var bin_fora := false               # binóculo nas mãos
var bin_alto := true                # quer levar aos olhos
var bin_a := 0.0                    # 0 guardado, 1 na altura do peito
var _zoomado := false                # no quadro anterior via pela luneta ou pelo binóculo
var _salto := 0                      # quadros logo depois de mudar de lugar: a posição interpolada ainda é a antiga
var bin_o := 0.0                    # 0 peito, 1 nos olhos
var vb: ArmaVm
var _larga_gat := false             # o clique que guarda o binóculo não puxa o arco
var cham := ""
var item := ""
var t_cham := 0.0
var colocando := ""                 # barraca ou torre sendo posicionada
var fantasma: Node3D
var fant_ok := false
var fant_yaw := 0.0
# veículo
var veic: Veiculo
var banco := 0
var orb := Vector2(0.0, -0.08)      # para onde olha, em relação ao veículo
var _orb_t := 0.0
var _cabeca := Quaternion.IDENTITY
var _cabeca_nova := true
var _vel_ant := Vector3.ZERO
var _tranco := Vector3.ZERO
var _forma: CollisionShape3D
var _cap: CapsuleShape3D
var _passo := 0.0
var _gira := Vector2.ZERO
var _treme := 0.0
var _bob := 0.0
var _escorrega := 0.0

func setup(j: Jogo) -> void:
	jogo = j; land = j.land; motion_mode = CharacterBody3D.MOTION_MODE_FLOATING; collision_layer = 16; collision_mask = 2 | 4 | 8; safe_margin = 0.02
	_cap = CapsuleShape3D.new(); _cap.radius = 0.26; _cap.height = 1.35; _forma = CollisionShape3D.new(); _forma.shape = _cap; _forma.position.y = 1.06; add_child(_forma)
	cam = Camera3D.new(); cam.top_level = true; cam.near = 0.05; cam.far = 14000.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	vm = ArmaVm.new(); cam.add_child(vm); vm.corpo = Corpo.new(); vm.add_child(vm.corpo); vm.corpo.montar(true)
	vb = ArmaVm.new(); cam.add_child(vb); vb.corpo = Corpo.new(); vb.add_child(vb.corpo); vb.corpo.montar(true); vb.corpo.por_arma("binoculo", ""); vb.mao = ArmaMao.new("binoculo", vb.corpo.arma); vb.visible = false
	for m: Node in vb.corpo.arma.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpo = Corpo.new(); add_child(corpo); corpo.montar(false); corpo.sombra_so(true); corpo.chao = func(x: float, z: float) -> float: var w := global_position + Basis(Vector3.UP, yaw) * Vector3(x, 0, z); return jogo.lugares.piso(w.x, w.z, global_position.y) - global_position.y
	luz = SpotLight3D.new(); luz.spot_range = 46.0; luz.spot_angle = 24.0; luz.spot_angle_attenuation = 0.7; luz.light_energy = 5.5; luz.light_color = Color(0.95, 0.97, 1.0); luz.shadow_enabled = true; luz.position = Vector3(0.16, -0.12, 0.05); luz.visible = false; cam.add_child(luz)
	vestir(); _escolher_padrao(); sacar(0 if Perfil.d.equip[0] != "" else 1, true); Cfg.changed.connect(_opcoes); _opcoes()

func _opcoes() -> void: cam.fov = Cfg.fov

func vestir() -> void:
	corpo.vestir(Perfil.d.roupa); vm.corpo.vestir(Perfil.d.roupa)

func _escolher_padrao() -> void:
	var ch := chamarizes(); if not cham in ch: cham = ch[0] if ch.size() else ""
	var it := itens(); if not item in it: item = it[0] if it.size() else ""

func chamarizes() -> Array:
	var l := []; for k: String in Armas.ITENS: if Armas.ITENS[k].has("cham") and Perfil.qtd(k) > 0: l.append(k)
	return l

func itens() -> Array:
	var l := []; for k: String in Armas.ITENS: if Armas.ITENS[k].has("uso") and Perfil.qtd(k) > 0: l.append(k)
	return l

func colocar(t: Transform3D) -> void:
	global_position = Vector3(t.origin.x, jogo.lugares.piso(t.origin.x, t.origin.z, t.origin.y + 0.6), t.origin.z); yaw = t.basis.get_euler().y; pitch = 0.0; velocity = Vector3.ZERO; vy = 0.0; no_chao = true; na_torre = false; reset_physics_interpolation(); _salto = 2

func frente() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
func olho_p() -> Vector3: return global_position + Vector3(0, olho, 0)
func dir_mira() -> Vector3: return -cam.global_basis.z

# ------------------------------------------------------------------ entrada
func _unhandled_input(e: InputEvent) -> void:
	if not jogo or not jogo.livre: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m: Vector2 = (e as InputEventMouseMotion).screen_relative; _virar(Vector2(m.x, m.y) * 0.0021)
	elif e.is_action_pressed("arma_mais"): _roda(1)
	elif e.is_action_pressed("arma_menos"): _roda(-1)

func _virar(m: Vector2) -> void:
	var k := Cfg.sens * tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(Cfg.fov) * 0.5); var iv := -1.0 if Cfg.invert else 1.0
	if veic: orb.x = clampf(orb.x - m.x * k, -2.4, 2.4); orb.y = clampf(orb.y - m.y * k * iv, -1.1, 0.9); _orb_t = 0.0; return
	if preso: return
	yaw = wrapf(yaw - m.x * k, -PI, PI); pitch = clampf(pitch - m.y * k * iv, -1.45, 1.45); _gira += Vector2(-m.x, m.y) * 24.0

func _roda(d: int) -> void:
	if colocando != "": fant_yaw += d * 0.26; return
	if veic: return
	if mirando and luneta != "" and mira > 0.6: var n: int = Armas.LUNETAS[luneta].z.size(); z_i = clampi(z_i + d, 0, n - 1); Som.tocar("clique", -14.0, 1.3); return
	if bin_fora or bino: return
	var k := vaga
	for i in 5:
		k = posmod(k + d + 1, 5) - 1
		if k == -1 or k < Perfil.vagas() and Perfil.d.equip[k] != "": break
	sacar(k)

func zoom() -> float:
	if luneta == "" or mira < 0.97: return 1.0
	return Armas.LUNETAS[luneta].z[clampi(z_i, 0, Armas.LUNETAS[luneta].z.size() - 1)]
func na_luneta() -> bool: return luneta != "" and mira > 0.97 and not veic and mirando
func noturna() -> bool: return na_luneta() and Armas.LUNETAS[luneta].get("noite", false)

func _comandos(dt: float) -> void:
	if jogo.anda and vivo and not preso and not veic:
		if Input.is_action_just_pressed("agachar"): _postura(1 if post != 1 else 0)
		if Input.is_action_just_pressed("deitar"): _postura(2 if post != 2 else 0)
	if not jogo.livre or preso or not vivo: mirando = false; prende = false; return
	if Input.is_action_just_pressed("lanterna"):
		Som.tocar("clique", -10.0)
		if veic and banco == 0: veic.farol = not veic.farol
		else: luz.visible = not luz.visible
	if Input.is_action_just_pressed("binoculo") and (veic == null or banco > 0 or absf(veic.vel) < 2.0): _binoculo(not (bin_fora or bino))
	if veic: mirando = false; return
	for i in 4:
		if not Input.is_action_just_pressed("arma%d" % (i + 1)): continue
		if bin_fora: _binoculo(false); if i == vaga: continue
		sacar(i if i != vaga else -1)
	if Input.is_action_just_pressed("guardar"): _binoculo(false) if bin_fora else sacar(-1)
	if colocando != "": _posicionar_obra(); return
	if Input.is_action_just_pressed("troca_chamariz"): _girar_lista("cham")
	if Input.is_action_just_pressed("troca_item"): _girar_lista("item")
	if Input.is_action_just_pressed("chamar"): _chamar()
	if Input.is_action_just_pressed("item"): _usar_item()
	if bin_fora:
		if Input.is_action_just_pressed("atirar"): _binoculo(false)
		elif Input.is_action_just_pressed("mirar"): bin_alto = not bin_alto; Som.tocar("roupa", -16.0, 1.3)
		mirando = false; prende = false; return
	mirando = bin_a < 0.4 and arma != "" and troca <= 0.0 and Input.is_action_pressed("mirar") and not (mao and mao.estado in ["carga", "abre", "fecha"]) and not nadando
	var quer := mirando and Input.is_action_pressed("correr") and sem_ar <= 0.0
	if quer and not prende: Som.tocar("inspira", -12.0)
	elif prende and not quer: Som.tocar("expira", -12.0)
	prende = quer
	if not Input.is_action_pressed("atirar"): _larga_gat = false
	if arma == "": return
	if Input.is_action_just_pressed("recarregar"): recarregar()
	if Input.is_action_just_pressed("zero_mais"): _zerar(1)
	if Input.is_action_just_pressed("zero_menos"): _zerar(-1)
	if Input.is_action_just_pressed("atirar") and mao: if mao.estado == "carga" and mao.tipo != "arco": recarga = 0 
	var gat := Input.is_action_pressed("atirar") and bin_a < 0.4 and not _larga_gat
	if mao and mao.tipo == "arco": _arco(gat, dt)
	elif Input.is_action_just_pressed("atirar") and bin_a < 0.4: _gatilho()
	if mao: mao.gat = move_toward(mao.gat, 1.0 if gat else 0.0, dt * 9.0)

func _girar_lista(q: String) -> void:
	var l := chamarizes() if q == "cham" else itens()
	if l.is_empty(): jogo.aviso("Você não tem %s" % ("chamariz" if q == "cham" else "itens"), "Compre na sede ou em um posto."); return
	set(q, l[(l.find(get(q)) + 1) % l.size()]); Som.tocar("clique", -12.0); jogo.hud.mostrar_troca(q)

func _postura(p: int) -> void:
	if p == post or nadando or not no_chao: return
	if p < post and not _cabe(p): jogo.aviso("Sem espaço para levantar", ""); return
	post = p; Som.tocar("roupa", -14.0, randf_range(0.9, 1.1))

func _cabe(p: int) -> bool:
	var s := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.24; c.height = [1.35, 0.78, 0.5][p]; s.shape = c; s.collision_mask = 4; s.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.40 + float(c.height) * 0.5, 0)); return get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty()

# ------------------------------------------------------------------ arma
func sacar(k: int, ja := false) -> void:
	if k >= 0 and (k >= Perfil.vagas() or Perfil.d.equip[k] == ""): return
	if k == vaga and arma != "" and not ja: return
	_prox = k; recarga = 0; mirando = false; puxa = 0.0
	if ja: _montar_arma(); troca = 0.0
	else: troca = 1.0; Som.tocar("roupa", -10.0)

func _montar_arma() -> void:
	vaga = _prox; _prox = -2; arma = "" if vaga < 0 else str(Perfil.d.equip[vaga]); luneta = Perfil.luneta(arma) if arma != "" else ""; mao = null; vm.mao = null
	var lm := Armas.luneta_modelo(luneta); vm.corpo.por_arma(arma, lm); corpo.por_arma(arma, lm); vm.visible = arma != ""; vm.luneta = luneta
	if arma == "": return
	mao = ArmaMao.new(arma, vm.corpo.arma); vm.mao = mao; mao.som.connect(func(n: String) -> void: Som.tocar(n, -5.0)); mao.capsula.connect(_ejetar)
	if luneta != "": z_i = clampi(z_i, 0, Armas.LUNETAS[luneta].z.size() - 1)
	for m: Node in vm.corpo.arma.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m: Node in corpo.arma.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if not veic else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	jogo.equipou()

## Depois de mexer nas armas, na luneta ou na munição: remonta o que está na mão.
func reequipar() -> void:
	var k := vaga
	if k < 0 or k >= Perfil.vagas() or Perfil.d.equip[k] == "":
		k = -1
		for i in Perfil.vagas(): if Perfil.d.equip[i] != "": k = i; break
	troca = 0.0; recarga = 0; mirando = false; mira = 0.0; puxa = 0.0; z_i = 0; _prox = k; _montar_arma(); _escolher_padrao(); vestir()

func treino() -> int: return Perfil.pericia(Perfil.classe(Armas.ARMAS[arma].tipo)) if arma != "" else 0
func rapidez() -> float: return 1.0 - 0.14 * Perfil.hab("rapida") - 0.03 * treino()
func ocupada() -> bool: return troca > 0.0 or mao == null or mao.ocupada()

func _gatilho() -> void:
	if arma == "" or ocupada() or t_tiro > 0.0 or correndo and mira < 0.3 or nadando: return
	var n := Perfil.carregada(arma)
	if n <= 0:
		Som.tocar("seco", -6.0); if Perfil.municao(Perfil.usa_mun(arma)) > 0: recarregar()
	else: _disparar(1.0)

func _arco(gat: bool, dt: float) -> void:
	if ocupada() or nadando: puxa = move_toward(puxa, 0.0, dt * 3.0); mao.puxa = puxa; return
	if Perfil.carregada(arma) <= 0:
		puxa = move_toward(puxa, 0.0, dt * 4.0); mao.puxa = puxa
		if gat and Perfil.municao(Perfil.usa_mun(arma)) > 0: recarregar()
		elif Input.is_action_just_pressed("atirar"): jogo.aviso("Sem flechas", "Recolha as que você atirou ou compre mais no posto.")
		return
	if gat or mirando:
		if puxa < 0.02: Som.tocar("arco_puxa", -8.0)
		puxa = move_toward(puxa, 1.0, dt / 0.85); if puxa >= 1.0: folego = maxf(folego - dt * 0.022, 0.05)
	elif puxa > 0.0 and not gat: puxa = move_toward(puxa, 0.0, dt * 2.6)
	if Input.is_action_just_released("atirar") and puxa > 0.55: _disparar(lerpf(0.62, 1.0, (puxa - 0.55) / 0.45)); puxa = 0.0
	mao.puxa = puxa

func _disparar(forca: float) -> void:
	var q: Dictionary = Armas.ARMAS[arma]; var mun := Perfil.usa_mun(arma); var li := luneta; var am := Armas.alt_mira(arma, li) if arma != "carcara" else 0.045; Perfil.d.carreg[arma] = Perfil.carregada(arma) - 1; Perfil.d.usa_mun[arma] = mun; Perfil.d.stats.tiros = int(Perfil.d.stats.tiros) + 1; Perfil.sujar()
	var b := cam.global_basis; var el := Armas.angulo_zero(mun, Perfil.zero(arma), am); var disp: float = float(q.disp) + (0.0 if mira > 0.9 else (1.3 if arma != "cobra" else 2.0) * (1.0 + andando)); var dir := (-b.z).rotated(b.x, el); var o := cam.global_position - b.y * am; var sem := randi() | 1; var cano: float = -float(ArmaLib.info(arma).boca[2])
	jogo.bal.disparar(o, dir, mun, jogo.meu_id, true, disp, sem, forca); var arco: bool = q.tipo == "arco"; var boca := cam.global_position + b * Vector3(0.0, -am, -maxf(cano, 0.5) - 0.12) if na_luneta() or not vm.corpo.arma else vm.corpo.arma.global_transform * ArmaLib.vec(ArmaLib.info(arma).boca)
	var abafa: bool = Perfil.tem("silenciador") and q.tipo == "ferrolho"
	if not arco: jogo.fx.tiro(boca, dir, clampf(float(q.recuo) / 2.6, 0.35, 1.5) * (0.35 if abafa else 1.0), true, na_luneta())
	Som.tiro(arma, abafa, olho_p(), true); jogo.barulho_tiro(global_position, float(q.som) * (0.5 if abafa else 1.0)); jogo.rede_tiro(o, dir, mun, arma, sem, forca, disp, abafa)
	var rc: float = float(q.recuo) * [1.0, 0.82, 0.62][post] * (0.75 if abafa else 1.0); vm.coice(rc); _rec_v += Vector2(rc * 0.32, randf_range(-0.09, 0.09) * rc); t_tiro = 0.12; mao.gat = 1.0
	match str(q.tipo):
		"arco": mao.comecar("ciclo", 0.45)
		"revolver": mao.comecar("ciclo", float(q.ciclo) * rapidez())
		_: mao.comecar("ciclo", float(q.ciclo) * rapidez())

func _ejetar() -> void:
	if arma == "" or not vm.corpo.arma or Armas.ARMAS[arma].tipo in ["arco", "revolver"]: return
	var i := ArmaLib.info(arma); var t := vm.corpo.arma.global_transform; if na_luneta(): t = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.05, -0.15, -0.2))
	jogo.fx.capsula(ArmaLib.make(Armas.MUN[Perfil.usa_mun(arma)].cap), t * Transform3D(Basis.IDENTITY, ArmaLib.vec(i.ejeta)), t.basis * Vector3(randf_range(1.5, 2.3), randf_range(1.2, 1.9), randf_range(0.2, 0.7)) + velocity)

func recarregar() -> void:
	if arma == "" or ocupada(): return
	var q: Dictionary = Armas.ARMAS[arma]; var tem := Perfil.carregada(arma); var mun := Perfil.usa_mun(arma); var cheio := int(q.pente)
	if tem >= cheio:                 # cheia: passa para outra munição disponível
		var l: Array = q.mun; var k := l.find(mun)
		for i in range(1, l.size()):
			var m: String = l[(k + i) % l.size()]
			if Perfil.municao(m) > 0: usar_municao(m); return
		return
	if Perfil.municao(mun) <= 0:
		if tem == 0: jogo.aviso("Sem munição", "%s: compre mais na sede ou em um posto." % Armas.MUN[mun].nome)
		return
	recarga = mini(cheio - tem, Perfil.municao(mun)); Perfil.d.usa_mun[arma] = mun
	if q.get("mag", false) or q.tipo == "arco": mao.comecar("carga", float(q.carga) * rapidez())
	elif q.tipo in ["ferrolho", "revolver"]: mao.comecar("abre", 0.45 * rapidez())
	else: mao.comecar("carga", float(q.carga) * rapidez())

func usar_municao(m: String) -> void:
	var tem := Perfil.carregada(arma); var velha := Perfil.usa_mun(arma)
	if m == velha: return
	if tem > 0: Perfil.mudar_municao(velha, tem); Perfil.d.carreg[arma] = 0
	Perfil.d.usa_mun[arma] = m; Perfil.sujar(); jogo.aviso("Munição trocada", Armas.MUN[m].nome); if mao and not ocupada(): recarregar()

func _fim_acao(e: String) -> void:
	var q: Dictionary = Armas.ARMAS[arma]; var mun := Perfil.usa_mun(arma)
	match e:
		"abre":
			if recarga > 0: mao.comecar("carga", float(q.carga) * rapidez())
			else: mao.comecar("fecha", 0.40 * rapidez())
		"carga":
			var n := recarga if q.get("mag", false) else 1; n = mini(n, mini(Perfil.municao(mun), int(q.pente) - Perfil.carregada(arma)))
			if n > 0: Perfil.d.carreg[arma] = Perfil.carregada(arma) + n; Perfil.mudar_municao(mun, -n)
			recarga -= maxi(n, 1)
			if recarga > 0 and not q.get("mag", false): mao.comecar("carga", float(q.carga) * rapidez())
			elif q.tipo in ["ferrolho", "revolver"] and not q.get("mag", false): mao.comecar("fecha", 0.40 * rapidez())
			else: recarga = 0

func _zerar(d: int) -> void:
	if arma in ["cobra", "carcara", "taquari"]: return
	var k := Armas.ZEROS.find(Perfil.zero(arma)); k = clampi(k + d, 0, Armas.ZEROS.size() - 1); Perfil.d.zero[arma] = Armas.ZEROS[k]; Perfil.sujar(); Som.tocar("clique", -10.0, 1.5); jogo.hud.mostrar_zero(Armas.ZEROS[k])

# ------------------------------------------------------------------ equipamento
func _binoculo(on: bool) -> void:
	if on and not (Perfil.tem("binoculo") or Perfil.tem("telemetro")): jogo.aviso("Sem binóculo", "Compre um na sede ou em um posto."); return
	if on and (nadando or preso): return
	Som.tocar("roupa", -14.0, 1.2); _larga_gat = true
	if veic: bino = on; return
	bin_fora = on; bin_alto = true; if not on: bino = false

## Guarda de uma vez, sem animação (veículo, foto, troca de lugar).
func sem_binoculo() -> void: bino = false; bin_fora = false; bin_a = 0.0; bin_o = 0.0; if vb: vb.visible = false

## A arma abaixa, o binóculo sobe ao peito e depois aos olhos; ao guardar, o caminho volta. Roda antes do zoom da câmera, para os dois
## mudarem no mesmo quadro.
func _leva_binoculo(dt: float) -> void:
	if nadando or preso or not vivo or colocando != "": bin_fora = false
	var livre := vm.baixa > 0.55 or arma == ""; bin_a = move_toward(bin_a, 1.0 if bin_fora and livre or bin_o > 0.0 else 0.0, dt / 0.26); bin_o = move_toward(bin_o, 1.0 if bin_fora and bin_alto and bin_a >= 0.85 else 0.0, dt / 0.30); var era := bino; bino = bin_o >= 0.98; if bino and not era: Som.tocar("clique", -20.0, 0.7)

func _anima_binoculo(dt: float) -> void:
	vb.visible = bin_a > 0.02 and not bino and not jogo.foto and vivo
	if not vb.visible: return
	vb.mao.tick(dt); vb.mira = bin_o; vb.baixa = 1.0 - smoothstep(0.0, 1.0, bin_a); vb.correndo = move_toward(vb.correndo, 1.0 if correndo else 0.0, dt * 4.5); vb.fase = _bob; vb.passo = vm.passo if mao else andando; vb.inercia = _gira; vb.posicionar(dt)

func _chamar() -> void:
	if t_cham > 0.0: return
	if cham == "" or Perfil.qtd(cham) < 1: _girar_lista("cham"); return
	var tp: String = Armas.ITENS[cham].cham; t_cham = 6.0; Som.tocar("ch_" + tp, -2.0, randf_range(0.96, 1.04)); jogo.chamar(tp, global_position); som = maxf(som, 60.0)

func _usar_item() -> void:
	if item == "" or Perfil.qtd(item) < 1: _escolher_padrao()
	if item == "": jogo.aviso("Mochila vazia", "Compre itens na sede ou em um posto."); return
	match item:
		"curativo":
			if saude > 97.0: jogo.aviso("Você está inteiro", "Guarde o kit para depois."); return
			if Perfil.gastar_item(item): saude = minf(saude + 60.0, 100.0); Som.tocar("curativo", -4.0); jogo.aviso("Curativo feito", "Saúde em %d%%" % int(saude))
		"odor": if Perfil.gastar_item(item): t_odor = 600.0; Som.tocar("spray", -4.0); jogo.aviso("Cheiro neutralizado", "Vale por 10 minutos.")
		"barraca", "torre": _comecar_obra(item)
	_escolher_padrao()

func _comecar_obra(t: String) -> void:
	colocando = t; sacar(-1); fantasma = PropLib.make(PropLib.montavel(t)); fant_yaw = yaw; jogo.add_child(fantasma); var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.4, 1.0, 0.5, 0.35); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for q: Node in fantasma.find_children("*", "MeshInstance3D", true, false): (q as MeshInstance3D).material_override = m; (q as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fantasma.set_meta("m", m)

func _posicionar_obra() -> void:
	var p := global_position + frente() * (4.2 if colocando == "barraca" else 5.0); p = land.at(p); fantasma.global_transform = Transform3D(Basis(Vector3.UP, fant_yaw), p); var n := land.normal(p.x, p.z, 1.6); fant_ok = n.y > 0.93 and land.depth(p.x, p.z) < 0.0 and jogo.lugares.piso(p.x, p.z, p.y + 3.0, 3.0) <= p.y + 0.01 and land.inside(p.x, p.z, 90.0) and jogo.flora.trunks(p, 1.7).is_empty()
	for s: Dictionary in jogo.lugares.sites: if (s.p as Vector3).distance_to(p) < 45.0: fant_ok = false
	(fantasma.get_meta("m") as StandardMaterial3D).albedo_color = Color(0.4, 1.0, 0.5, 0.35) if fant_ok else Color(1.0, 0.3, 0.2, 0.35)
	if Input.is_action_just_pressed("atirar"):
		if not fant_ok: Som.tocar("nao", -8.0); return
		if Perfil.gastar_item(colocando): jogo.construir(colocando, p, fant_yaw)
		_fim_obra()
	elif Input.is_action_just_pressed("mirar") or Input.is_action_just_pressed("item"): _fim_obra()

func _fim_obra() -> void:
	colocando = ""; if fantasma: fantasma.queue_free(); fantasma = null
	_escolher_padrao()

# ------------------------------------------------------------------ passo a passo
func _physics_process(dt: float) -> void:
	if not jogo or not jogo.pronto: return
	t_dano += dt; t_odor = maxf(t_odor - dt, 0.0); t_cham = maxf(t_cham - dt, 0.0); t_tiro = maxf(t_tiro - dt, 0.0); sem_ar = maxf(sem_ar - dt, 0.0)
	if vivo and t_dano > 14.0 and saude < 100.0: saude = minf(saude + dt * 0.9, 100.0)
	if veic: _sentado(dt); _sentidos(dt); return
	if preso or not vivo: velocity = Vector3.ZERO; som = 0.0; andando = move_toward(andando, 0.0, dt * 4.0); _sentidos(dt); return
	var ent := Input.get_vector("esquerda", "direita", "frente", "tras") if jogo.anda else Vector2.ZERO; var p := global_position; var ag := land.water(p.x, p.z); var fundo := ag - p.y if ag > -900.0 else -10.0; var n := land.normal(p.x, p.z, 0.7); var g := jogo.lugares.piso(p.x, p.z, p.y); var no_piso := g > land.height(p.x, p.z) + 0.03
	nadando = ag > -900.0 and ag - g > 1.28 and p.y < ag - 1.0 or nadando and ag > -900.0 and ag - g > 1.15
	if nadando and post != 0: post = 0
	var quer := jogo.anda and Input.is_action_pressed("correr") and not mirando and ent.y < -0.3 and absf(ent.x) < 0.8
	if quer and post == 1 and folego > 0.15 and _cabe(0): post = 0
	correndo = quer and post == 0 and folego > (0.02 if correndo else 0.18) and not nadando and fundo < 0.7 and bin_o < 0.05 and colocando == ""
	var peso := 1.0 - (float(Armas.ARMAS[arma].peso) - 2.5) * 0.018 if arma != "" else 1.05; var vmax: float = (1.45 if nadando else (CORRE * peso if correndo else VEL[post] * (0.55 if mirando else 1.0) * (0.6 if bino else 1.0))); var dir := Basis(Vector3.UP, yaw) * Vector3(ent.x, 0, ent.y)
	if fundo > 0.15 and not nadando: vmax *= lerpf(1.0, 0.42, clampf(fundo / 1.2, 0.0, 1.0))
	if ent.y > 0.1: vmax *= 0.75
	if not no_piso and no_chao and dir.length() > 0.05: var sobe := -(n.x * dir.x + n.z * dir.z) / maxf(n.y, 0.2) / dir.length(); vmax *= clampf(1.0 - sobe * 0.75, 0.28, 1.06)
	folego = clampf(folego + dt * (-0.082 * (1.0 - 0.22 * Perfil.hab("pernas")) if correndo and velocity.length() > 2.5 else (-0.03 if nadando else (0.085 if andando < 0.3 else 0.052))), 0.0, 1.0); var alvo := dir * vmax; var h := Vector3(velocity.x, 0, velocity.z)
	h = h.move_toward(alvo, dt * ((11.0 if alvo.length() > h.length() else 14.0) if no_chao else 2.0)); _escorrega = 0.0
	if no_chao and not no_piso and n.y < 0.64: _escorrega = 1.0; h += Vector3(n.x, 0, n.z) * 26.0 * dt; h = h.limit_length(7.0)      # barranco: escorrega
	if nadando: var c := land.current(p.x, p.z); h += Vector3(c.x, 0, c.z) * dt * 1.2
	velocity = h; if h.length() > 0.02: move_and_slide()
	p = global_position; p.x = clampf(p.x, -2005.0, 2005.0); p.z = clampf(p.z, -2005.0, 2005.0); g = jogo.lugares.piso(p.x, p.z, p.y); ag = land.water(p.x, p.z)
	if nadando: p.y = lerpf(p.y, maxf(g, ag - 1.42 + sin(_tb * 1.6) * 0.03), 1.0 - exp(-dt * 6.0)); vy = 0.0; no_chao = true
	elif no_chao:
		if g < p.y - 0.55 and not (n.y < 0.64): no_chao = false; vy = 0.0; na_torre = false
		else: p.y = move_toward(p.y, g, dt * maxf(3.2, h.length() * 1.6 + absf(g - p.y) * 9.0))
		if jogo.anda and Input.is_action_just_pressed("pular") and colocando == "":
			if post > 0: _postura(post - 1)
			elif folego > 0.08 and _escorrega < 0.5: vy = 3.9; no_chao = false; folego -= 0.05; Som.passo(sup, 0.8)
	else:
		vy -= 11.5 * dt; p.y += vy * dt
		if vy < 0.0 and ag > -900.0 and p.y < ag - 1.1 and ag - g > 1.2:
			nadando = true; no_chao = true; if vy < -4.0: jogo.fx.agua(Vector3(p.x, ag, p.z), 1.6); Som.tocar("mergulho", -2.0)
		elif p.y <= g:
			p.y = g; no_chao = true; Som.passo(sup, clampf(-vy / 5.0, 0.5, 1.6)); vm.recuo.x -= clampf(-vy * 0.02, 0.0, 0.25); som = maxf(som, 18.0)
			if vy < -9.0: levar((-vy - 9.0) * 8.5, p, "uma queda")
	global_position = p; andando = move_toward(andando, clampf(h.length() / 2.0, 0.0, 1.0) if no_chao and get_real_velocity().length() > 0.2 or nadando else 0.0, dt * 5.0); _pisadas(dt, h.length(), fundo, no_piso); _forma_corpo(); _sentidos(dt)
	Perfil.d.stats.andou = float(Perfil.d.stats.andou) + h.length() * dt

func _forma_corpo() -> void:
	var a: float = [1.35, 0.78, 0.54][post]
	if absf(_cap.height - a) > 0.01: _cap.height = a; _forma.position.y = 0.385 + a * 0.5

func _superficie(fundo: float, no_piso: bool) -> String:
	if fundo > 0.12: return "agua"
	if no_piso: return "madeira"
	var p := global_position; var m := 0.0; var s := "terra"
	for q: Array in [["folhas", 0], ["relva", 1], ["terra", 2], ["areia", 3], ["terra", 4], ["pedra", 5]]: var v := land.cover(p.x, p.z, q[1]); if v > m: m = v; s = q[0]
	return s

func _pisadas(dt: float, v: float, fundo: float, no_piso: bool) -> void:
	sup = _superficie(fundo, no_piso)
	var base: float = 0.0 if v < 0.25 else ([13.0, 5.5, 5.0][post] if not correndo else 40.0); base *= float(SOM_PASSO[sup]) * (1.0 - 0.18 * Perfil.hab("leve")) * (0.6 if Perfil.tem("botas") else 1.0) * lerpf(1.0, 0.6, jogo.ceu.molhado); if nadando: base = 26.0 if v > 0.3 else 12.0
	som = maxf(base, move_toward(som, 0.0, dt * 45.0))
	if v < 0.25 or not no_chao: return
	var pas := 0.78 if not correndo else 1.28; if post == 1: pas = 0.62
	if post == 2: pas = 0.9
	_passo += v * dt; _bob = fposmod(_bob + v * dt / (pas * 2.0), 1.0)
	if _passo > pas:
		_passo = 0.0
		if nadando: Som.tocar("nado", -9.0, randf_range(0.9, 1.1))
		elif post == 2: Som.tocar("rasteja", -13.0, randf_range(0.9, 1.1))
		else:
			Som.passo(sup, (0.42 if post == 0 else 0.20) if not correndo else 0.95); if fundo > 0.12: jogo.fx.solta("agua", Vector3(global_position.x, land.water(global_position.x, global_position.z), global_position.z) + frente() * 0.2, Vector3.UP, clampf(fundo, 0.25, 0.7) * (1.4 if correndo else 0.8))
			elif sup in ["terra", "areia"] and _bob > 0.0: jogo.rastro.por(Rastro.BOTA, global_position + Basis(Vector3.UP, yaw) * Vector3(0.10 if fmod(_bob, 1.0) > 0.5 else -0.10, 0, 0), yaw + PI, "", null)
			if correndo and jogo.ceu.molhado < 0.3 and sup in ["terra", "areia"]: jogo.fx.solta("poeira", global_position, Vector3.UP, 0.7)

## Quanto os bichos percebem deste jogador.
func _sentidos(_dt: float) -> void:
	var p := global_position; var v := Vector2(velocity.x, velocity.z).length(); var cob := clampf(land.cover(p.x, p.z, 1) * 0.9 + land.cover(p.x, p.z, 6) * 0.35, 0.0, 1.0); var b: float = [1.0, 0.60, 0.35][post]
	if v > 0.3: b *= 1.55 if correndo else 1.22
	if post > 0: b *= lerpf(1.0, 0.55, cob)
	if na_torre: b *= 0.40
	if Perfil.tem("camuflagem"): b *= 0.74
	if luz.visible and jogo.ceu.dia < 0.4: b *= 1.8
	if veic: b = 1.5; som = float(veic.d.som) * (0.45 + 0.55 * clampf(absf(veic.acel) + absf(veic.vel) / 20.0, 0.0, 1.0)) if veic.ligado else 6.0
	visivel = b; cheiro = (1.0 - 0.18 * Perfil.hab("vento")) * (0.18 if t_odor > 0.0 else 1.0) * (0.55 if na_torre else 1.0) * (0.6 if veic else 1.0)

func retrato() -> Dictionary: return {"pos": global_position, "vis": visivel, "som": som, "cheiro": cheiro, "alto": olho if not veic else 1.4, "vivo": vivo, "carro": veic != null}

func levar(dano: float, de: Vector3, motivo := "") -> void:
	if not vivo or dano <= 0.0: return
	saude -= dano * (1.0 - 0.15 * Perfil.hab("couro")); t_dano = 0.0; _treme = minf(_treme + dano * 0.012, 0.8); machucou.emit(dano, de); Som.tocar("dor", -3.0, randf_range(0.92, 1.05))
	if bin_fora or bino: _binoculo(false)
	if recarga > 0: recarga = 1
	if saude <= 0.0: saude = 0.0; vivo = false; mirando = false; if veic: jogo.sair_veiculo(); 
	if not vivo: desmaiou.emit(motivo)

func reviver(t: Transform3D) -> void: saude = 70.0; folego = 1.0; vivo = true; post = 0; t_dano = 0.0; colocar(t)

# ------------------------------------------------------------------ veículo
func sentar(v: Veiculo, b: int) -> void:
	veic = v; banco = b; sem_binoculo(); mirando = false; mira = 0.0; post = 0; nadando = false; velocity = Vector3.ZERO; _forma.disabled = true; orb = Vector2(0, -0.16 if v.modelo == "quadriciclo" else -0.08); _cabeca_nova = true; _tranco = Vector3.ZERO; vm.visible = false; luz.visible = false; corpo.sombra_so(false); corpo.assento = v.pose_de(b); if colocando != "": _fim_obra()
	corpo.por_arma("", ""); _perto(0.47 if v.modelo == "quadriciclo" else 0.36)

## Some com o que está colado no rosto (gola, aba do chapéu) quando o corpo aparece na tela.
func _perto(d: float) -> void:
	for m: String in corpo.malhas: (corpo.malhas[m].material_override as ShaderMaterial).set_shader_parameter("perto", d)

func levantar(p: Vector3) -> void:
	var y := veic.global_rotation.y; corpo.assento = ""; corpo.position = Vector3.ZERO; corpo.basis = Basis.IDENTITY; corpo.volante = 0.0; corpo.sombra_so(true); veic = null; _forma.disabled = false; vm.visible = arma != ""; colocar(Transform3D(Basis(Vector3.UP, y + orb.x), p)); corpo.top_level = false; _perto(0.0)
	if arma != "": _prox = vaga; _montar_arma()

func _sentado(dt: float) -> void:
	global_position = veic.global_position + Vector3(0, 0.5, 0); velocity = veic.linear_velocity if veic.meu else veic.net_v; andando = 0.0; correndo = false; folego = minf(folego + dt * 0.08, 1.0)
	if banco == 0 and veic.meu:
		var e := Input.get_vector("esquerda", "direita", "tras", "frente") if jogo.anda and vivo else Vector2.ZERO; veic.acel = e.y; veic.vira = e.x; veic.freia = 1.0 if jogo.anda and Input.is_action_pressed("pular") else 0.0; veic.mao = false; veic.molhado = jogo.ceu.molhado

# ------------------------------------------------------------------ câmera e braços
func _process(dt: float) -> void:
	if not jogo or not jogo.pronto: return
	_tb += dt; _comandos(dt); _pad(dt); var vq := Vector2(velocity.x, velocity.z).length(); post_v = lerpf(post_v, float(post), 1.0 - exp(-dt * 8.0)); olho = lerpf(olho, OLHOS[post] if not nadando else 1.58, 1.0 - exp(-dt * 9.0))
	if not veic: _leva_binoculo(dt)
	# mira
	var tm: float = float(Armas.ARMAS[arma].mirar) if arma != "" else 0.3; mira = move_toward(mira, 1.0 if mirando else 0.0, dt / maxf(tm, 0.05))
	if prende:
		ar -= dt / (4.5 + 1.2 * Perfil.hab("folego")); if ar <= 0.0: ar = 0.0; sem_ar = 3.5; prende = false; Som.tocar("expira", -6.0)
	else: ar = minf(ar + dt / 5.0, 1.0)
	var am: float = 0.0043 * [1.0, 0.55, 0.20][post] * (1.0 - 0.18 * Perfil.hab("firme")) * (1.0 - 0.06 * treino()) * (1.0 + 1.5 * (1.0 - folego)) * (1.0 + 1.6 * minf(sem_ar, 1.0)) * (0.13 if prende else 1.0) * (1.0 + andando * 2.2) * (1.35 if arma in ["carcara", "cobra"] else 1.0) * (1.0 + clampf(1.0 - t_dano / 8.0, 0.0, 1.0)); if na_torre: am *= 0.75
	var tb := Vector2(sin(_tb * 0.93) + 0.55 * sin(_tb * 2.17 + 1.3) + 0.12 * sin(_tb * 6.9), cos(_tb * 0.71) * 0.9 + 0.55 * sin(_tb * 1.63) + 0.35 * sin(_tb * 1.7)) * am * mira; bal = bal.lerp(tb if not bino else tb * 0.0 + Vector2(sin(_tb * 0.9), cos(_tb * 0.7)) * 0.0012, 1.0 - exp(-dt * 6.0)); _rec_v += (-rec * 90.0 - _rec_v * 15.0) * dt; rec += _rec_v * dt * 1.0
	_treme = maxf(_treme - dt * 1.4, 0.0); var tre := Vector3(sin(_tb * 47.0), sin(_tb * 39.0 + 1.0), sin(_tb * 31.0)) * _treme * _treme * 0.10; var zm := 8.0 if bino else (zoom() if na_luneta() else (lerpf(1.0, 1.32, smoothstep(0.0, 1.0, mira)) if luneta == "" else 1.0))
	if jogo.foto: zm = tan(deg_to_rad(Cfg.fov) * 0.5) / tan(deg_to_rad(jogo._foto_f) * 0.5)
	if veic and not bino and not jogo.foto: zm = 0.90      # ao volante a visão abre um pouco
	var alvo := rad_to_deg(2.0 * atan(tan(deg_to_rad(Cfg.fov) * 0.5) / zm)); var perto := bino or na_luneta(); cam.fov = alvo if perto or _zoomado else lerpf(cam.fov, alvo, 1.0 - exp(-dt * 14.0)); _zoomado = perto      # sai do zoom de uma vez, como entrou
	if veic: _camera_veiculo(dt); return
	var x := global_transform if _salto > 0 else get_global_transform_interpolated(); _salto = maxi(_salto - 1, 0); var bob := Vector3.ZERO
	if Cfg.balanco: var k := andando * (1.0 - mira * 0.85) * (1.0 if not correndo else 2.0) * (0.35 if post == 2 else 1.0); bob = Vector3(sin(_bob * TAU) * 0.012, -absf(cos(_bob * TAU)) * 0.022, 0) * k
	var b := Basis.from_euler(Vector3(clampf(pitch + rec.x * 0.9 + bal.y, -1.5, 1.5), yaw + bal.x + rec.y, 0.0)); b = b * Basis.from_euler(tre); var p := x.origin + Vector3(0, olho, 0) + b * bob
	if post == 2: p += Vector3(-sin(yaw), 0, -cos(yaw)) * 0.15; p.y = maxf(p.y, land.height(p.x, p.z) + 0.22)
	cam.global_transform = Transform3D(b, p)
	# braços e arma
	if troca > 0.0:
		troca -= dt / (0.62 * rapidez()); if _prox != -2 and troca <= 0.5: _montar_arma()
		if troca <= 0.0: troca = 0.0
	vm.baixa = clampf(1.0 - absf(troca - 0.5) * 2.0, 0.0, 1.0) if troca > 0.0 else lerpf(vm.baixa, 1.0 if bin_fora or bin_a > 0.35 or nadando or preso or colocando != "" else 0.0, 1.0 - exp(-dt * 10.0))
	var fora := jogo.foto or na_luneta() or bino or bin_a > 0.9 or vm.baixa > 0.97 and troca <= 0.0 or arma == "" or not vivo; vm.visible = not fora
	if mao:
		var e := mao.estado; var fim := mao.tick(dt); if fim: _fim_acao(e)
		vm.mira = mira if mao.tipo != "arco" else maxf(mira, smoothstep(0.0, 0.6, puxa)); vm.correndo = move_toward(vm.correndo, 1.0 if correndo and vq > 2.8 and not mao.ocupada() else 0.0, dt * 4.5); vm.fase = _bob; vm.passo = andando * (1.5 if correndo else 1.0) * (0.5 if post else 1.0); vm.inercia = _gira
		if vm.visible: vm.posicionar(dt)
	_anima_binoculo(dt); _gira = _gira.lerp(Vector2.ZERO, 1.0 - exp(-dt * 12.0))
	# corpo de fora (sombra)
	corpo.position = Vector3.ZERO; corpo.basis = Basis(Vector3.UP, yaw); corpo.vel = Basis(Vector3.UP, -yaw) * Vector3(velocity.x, 0, velocity.z); corpo.post = post_v; corpo.mira = mira; corpo.inclina = pitch; corpo.nado = 1.0 if nadando else 0.0
	if mao: corpo.alvo_r = mao.r; corpo.alvo_l = mao.l; corpo.tem_mao_l = mao.tem_l
	corpo.pose(dt)

func _pad(dt: float) -> void:
	if not jogo.anda: return
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)) if Input.get_connected_joypads().size() else Vector2.ZERO
	if v.length() > 0.16: v = v.normalized() * pow((v.length() - 0.16) / 0.84, 1.8); _virar(v * dt * 2.6)

## No veículo também é sempre pelos olhos do caçador: a cabeça segue o chassi com folga e absorve parte do sacolejo.
func _camera_veiculo(dt: float) -> void:
	var t := veic.get_global_transform_interpolated(); var s := t * Transform3D(Basis.IDENTITY, ArmaLib.vec(PropLib.info(veic.modelo).assentos[banco])); var quad: bool = veic.modelo == "quadriciclo"
	corpo.global_transform = s; corpo.volante = veic.volante if banco == 0 else 0.0; corpo.inclina = clampf(orb.y, -0.4, 0.4); corpo.pose(dt); vm.visible = false; _orb_t += dt
	if _orb_t > 1.8 and absf(veic.vel) > 2.5 and not bino: orb.x = lerp_angle(orb.x, 0.0, 1.0 - exp(-dt * 1.8)); orb.y = lerpf(orb.y, -0.16 if quad else -0.08, 1.0 - exp(-dt * 1.2))
	var q := t.basis.get_rotation_quaternion(); var reto := Quaternion(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)); var alvo := reto.slerp(q, 0.62)
	_cabeca = alvo if _cabeca_nova else _cabeca.slerp(alvo, 1.0 - exp(-dt * 15.0)); var v := veic.linear_velocity if veic.meu else veic.net_v
	if _cabeca_nova: _vel_ant = v
	var ac := (v - _vel_ant) / maxf(dt, 0.001); _vel_ant = v; _tranco = _tranco.lerp((ac * -0.0045).limit_length(0.07), 1.0 - exp(-dt * 6.0)); _cabeca_nova = false
	var o := s * Vector3(0, 0.75 if quad else 0.72, 0.06 if quad else -0.02) + _tranco * (1.0 if Cfg.balanco else 0.3); var rola := clampf(-veic.volante * veic.vel * 0.006, -0.05, 0.05) if Cfg.balanco else 0.0
	cam.global_transform = Transform3D(Basis(_cabeca) * Basis.from_euler(Vector3(clampf(orb.y, -1.1, 0.9), orb.x, rola)), o)
