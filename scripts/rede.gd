extends Node
## Caçada com amigos: sala por código, busca na rede local, abertura de porta e troca de mensagens.
## O anfitrião (id 1) manda nos animais, no clima e nos veículos; cada um simula o próprio caçador.

signal sala_achada(s: Dictionary)      # entrou: carregar este mapa
signal falhou(msg: String)
signal caiu(msg: String)
signal mudou                           # lista de jogadores, código ou jogos da rede local
signal falou(nome: String, msg: String)
const VERSAO := 1
const PORTA := 24690
const PORTA_LAN := 24691
const MAX := 8
const B31 := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const SONS_LIVRES := ["ch_bramido", "ch_pio", "ch_grunhido", "ch_presa", "assobio"]

var online := false
var jogadores := {}                    # id -> {nome, roupa, nivel, ping}
var sorte := 0.0                       # do anfitrião, para os mesmos animais
var sala := {}
var jogo: Jogo
var ip_fora := ""
var upnp := ""                         # "", abrindo, ok, falhou, cgnat
var lan := {}
var _chegaram := {}                    # quem já está dentro do mapa
var _farol: PacketPeerUDP
var _ouve: PacketPeerUDP
var _farol_t := 0.0
var _ping_t := 0.0
var _fio: Thread
var _upnp: UPNP
var _entrando := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_saiu)
	multiplayer.connected_to_server.connect(func() -> void: _oi.rpc_id(1, VERSAO, _eu()))
	multiplayer.connection_failed.connect(func() -> void: sair(); falhou.emit("Não consegui conectar. Confira o código e se a porta %d (UDP) está liberada no anfitrião." % PORTA))
	multiplayer.server_disconnected.connect(func() -> void: sair(); caiu.emit("O anfitrião encerrou a caçada."))

func id() -> int: return multiplayer.get_unique_id() if online else 1
func sou_chefe() -> bool: return not online or multiplayer.is_server()
func nome(i: int) -> String: return str(jogadores.get(i, {}).get("nome", Cfg.nome if i == id() else "Caçador"))
func roupa(i: int) -> Dictionary: return jogadores.get(i, {}).get("roupa", {})
func _eu() -> Dictionary: return {"nome": Cfg.nome, "roupa": Perfil.d.roupa, "nivel": int(Perfil.d.nivel), "ping": 0}

static func limpo(i: Dictionary) -> Dictionary:
	var n := str(i.get("nome", "")).strip_edges().replace("\n", " ").left(18); var r: Dictionary = i.get("roupa", {}) if i.get("roupa") is Dictionary else {}
	return {"nome": n if n != "" else "Caçador", "roupa": {"chapeu": clampi(int(r.get("chapeu", 0)), 0, 2), "lenco": bool(r.get("lenco", true)), "mochila": bool(r.get("mochila", true)), "cor": clampi(int(r.get("cor", 0)), 0, 15)}, "nivel": clampi(int(i.get("nivel", 1)), 1, 99), "ping": 0}

# ------------------------------------------------------------------ sala
func hospedar(bioma: String, semente: int) -> String:
	sair(); var p := ENetMultiplayerPeer.new()
	if p.create_server(PORTA, MAX - 1) != OK: return "Não consegui abrir a porta %d (UDP). Já existe uma sala aberta neste computador?" % PORTA
	multiplayer.multiplayer_peer = p; online = true; jogadores = {1: _eu()}; sala = {"bioma": bioma, "semente": semente}; _farol = PacketPeerUDP.new(); _farol.set_broadcast_enabled(true); _farol.set_dest_address("255.255.255.255", PORTA_LAN); upnp = "abrindo"; _fio = Thread.new(); _fio.start(_abrir_porta); if jogo and is_instance_valid(jogo) and jogo.pronto: _chegaram[1] = true
	mudou.emit(); return ""

func entrar(onde: String) -> String:
	sair(); var ip := ""; var porta := PORTA; var a := onde.strip_edges(); var q := ler_codigo(a)
	if not q.is_empty(): ip = q.ip; porta = q.porta
	else:
		if a.count(":") == 1: porta = int(a.get_slice(":", 1)); a = a.get_slice(":", 0)
		if a == "" or porta < 1 or porta > 65535: return "Digite o código da sala ou o IP do anfitrião."
		ip = a
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, porta) != OK: return "Endereço inválido: %s" % onde
	multiplayer.multiplayer_peer = p; online = true; _entrando = true
	get_tree().create_timer(9.0).timeout.connect(func() -> void: if _entrando and multiplayer.multiplayer_peer == p: sair(); falhou.emit("Ninguém respondeu nesse endereço. Veja no LEIA-ME as formas de conectar pela internet."))
	return ""

func sair() -> void:
	_entrando = false
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); online = false; jogadores = {}; sala = {}; _chegaram = {}; _farol = null; _fechar_porta(); upnp = ""; ip_fora = ""; mudou.emit()

func _notification(q: int) -> void: if q == NOTIFICATION_WM_CLOSE_REQUEST or q == NOTIFICATION_PREDELETE: _fechar_porta()

func _fechar_porta() -> void:
	if _fio: _fio.wait_to_finish(); _fio = null
	if _upnp and upnp == "ok": _upnp.delete_port_mapping(PORTA, "UDP")
	_upnp = null

func _abrir_porta() -> void:
	var u := UPNP.new(); var ok := u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway(); var ip := ""
	if ok: ok = u.add_port_mapping(PORTA, PORTA, "Rastro Selvagem", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS; ip = u.query_external_address()
	_porta_aberta.call_deferred(u, ok, ip)

func _porta_aberta(u: UPNP, ok: bool, ip: String) -> void:
	if not online or upnp != "abrindo": return
	_upnp = u; ip_fora = ip; var pv := ip == "" or privado(ip); upnp = "ok" if ok and not pv else ("cgnat" if ok else "falhou"); mudou.emit()

static func privado(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4: return true
	var a := int(p[0]); var b := int(p[1]); return a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)

static func ips_locais() -> PackedStringArray:
	var o := PackedStringArray()
	for i in IP.get_local_addresses(): if i.count(".") == 3 and not i.begins_with("127.") and not i.begins_with("169.254."): o.append(i)
	return o

## IP e porta em 10 letras.
static func codigo(ip: String, porta := PORTA) -> String:
	var v := 0; for x in ip.split("."): v = v * 256 + int(x)
	v = v * 65536 + porta; var s := ""
	for i in 10: s = B31[v % 31] + s; v /= 31
	return s.substr(0, 5) + "-" + s.substr(5)

static func ler_codigo(c: String) -> Dictionary:
	var s := c.to_upper().replace("-", "").replace(" ", "")
	if s.length() != 10: return {}
	var v := 0
	for ch in s:
		var i := B31.find(ch)
		if i < 0: return {}
		v = v * 31 + i
	var porta := v % 65536; v /= 65536
	if v >= 4294967296 or porta == 0: return {}
	return {"ip": "%d.%d.%d.%d" % [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255], "porta": porta}

# ------------------------------------------------------------------ rede local e ping
func procurar(on: bool) -> void:
	if on and _ouve == null:
		_ouve = PacketPeerUDP.new(); if _ouve.bind(PORTA_LAN) != OK: _ouve = null
	elif not on and _ouve: _ouve.close(); _ouve = null; lan.clear()

func _process(dt: float) -> void:
	if _farol:
		_farol_t -= dt
		if _farol_t <= 0.0: _farol_t = 1.0; _farol.put_packet(JSON.stringify({"g": "rastro-selvagem", "v": VERSAO, "n": Cfg.nome, "p": jogadores.size(), "m": sala.get("bioma", "")}).to_utf8_buffer())
	if _ouve:
		var ch := false
		while _ouve.get_available_packet_count() > 0:
			var d := _ouve.get_packet(); var ip := _ouve.get_packet_ip()
			if d.size() > 512: continue
			var j: Variant = JSON.parse_string(d.get_string_from_utf8())
			if j is Dictionary and j.get("g") == "rastro-selvagem":
				if not lan.has(ip): ch = true
				lan[ip] = {"nome": str(j.get("n", "?")).left(18), "n": int(j.get("p", 1)), "mapa": str(j.get("m", "")).left(12), "t": Time.get_ticks_msec()}
		for ip: String in lan.keys(): if Time.get_ticks_msec() - int(lan[ip].t) > 4000: lan.erase(ip); ch = true
		if ch: mudou.emit()
	if online and not multiplayer.is_server() and jogadores.has(id()):
		_ping_t -= dt; if _ping_t <= 0.0: _ping_t = 2.0; _ping.rpc_id(1, Time.get_ticks_msec())

@rpc("any_peer", "call_remote", "unreliable")
func _ping(t: int) -> void: if multiplayer.is_server(): _pong.rpc_id(multiplayer.get_remote_sender_id(), t)
@rpc("authority", "call_remote", "unreliable")
func _pong(t: int) -> void: _meu_ping.rpc_id(1, clampi(Time.get_ticks_msec() - t, 0, 9999))
@rpc("any_peer", "call_remote", "unreliable")
func _meu_ping(ms: int) -> void: var i := multiplayer.get_remote_sender_id(); if multiplayer.is_server() and jogadores.has(i): jogadores[i].ping = clampi(ms, 0, 9999)

# ------------------------------------------------------------------ entrada
@rpc("any_peer", "call_remote", "reliable")
func _oi(ver: int, info: Dictionary) -> void:
	if not multiplayer.is_server(): return
	var i := multiplayer.get_remote_sender_id()
	if ver != VERSAO or not jogo or not jogo.pronto: _recusa.rpc_id(i, "Versões diferentes do jogo. Todos precisam da mesma versão." if ver != VERSAO else "O anfitrião ainda está carregando o mapa. Tente de novo em instantes."); return
	jogadores[i] = limpo(info); sala.hora = jogo.ceu.hora; sala.clima = jogo.ceu.clima; sala.vento = jogo.ceu.vento_dir; sala.sorte = jogo.fauna.sorte; sala.agora = jogo.rastro.agora; _sala.rpc_id(i, sala, jogadores); _lista.rpc(jogadores); mudou.emit(); fala_sistema.rpc("%s está chegando." % jogadores[i].nome)

@rpc("authority", "call_remote", "reliable")
func _recusa(m: String) -> void: sair.call_deferred(); falhou.emit(m)

@rpc("authority", "call_remote", "reliable")
func _sala(s: Dictionary, l: Dictionary) -> void: _entrando = false; sala = s; jogadores = l; sorte = float(s.get("sorte", 0.0)); mudou.emit(); sala_achada.emit(s)

@rpc("authority", "call_remote", "reliable")
func _lista(l: Dictionary) -> void: jogadores = l; mudou.emit()

func _saiu(i: int) -> void:
	if jogo: jogo.saiu(i)
	_chegaram.erase(i)
	if multiplayer.is_server() and jogadores.has(i): var n := nome(i); jogadores.erase(i); _lista.rpc(jogadores); mudou.emit(); fala_sistema.rpc("%s foi embora." % n)

## Chamado quando o mapa terminou de carregar aqui.
func ligar(j: Jogo) -> void:
	jogo = j; _chegaram[id()] = true
	if online and not multiplayer.is_server(): _cheguei.rpc()

@rpc("any_peer", "call_remote", "reliable")
func _cheguei() -> void: var i := multiplayer.get_remote_sender_id(); _apresenta(i); if jogo and _chegaram.has(id()): _estou_aqui.rpc_id(i)
@rpc("any_peer", "call_remote", "reliable")
func _estou_aqui() -> void: _apresenta(multiplayer.get_remote_sender_id())
func _apresenta(i: int) -> void:
	_chegaram[i] = true
	if jogo: jogo.entrou(i)

## Situação atual do mundo para quem acabou de chegar.
func mandar_mundo(i: int, j: Jogo) -> void:
	var l := []; for a in j.fauna.todos: if a.ger > 0 or a.sumido or a.morto() or a.ferido(): l.append(j.fauna.evento(a))
	var v := []; for k: int in j.veiculos: var q: Veiculo = j.veiculos[k]; v.append([k, q.modelo, q.dono, q.global_transform, q.ocupa])
	_mundo.rpc_id(i, l, v, Perfil.mapa(j.bioma).obras, j.fauna.retrato(Vector3.ZERO, -1))

@rpc("authority", "call_remote", "reliable")
func _mundo(l: Array, v: Array, obras: Array, onde: PackedByteArray) -> void:
	if not jogo: return
	jogo.fauna.aplicar_retrato(onde)
	for e: Array in l: jogo.fauna.aplicar_evento(e)
	for q: Array in v: jogo.novo_veiculo(q[0], q[1], q[2], q[3]); for b: int in q[4]: jogo.banco_ok(q[0], b, q[4][b])
	for o: Dictionary in obras: jogo.lugares.obra(o.t, Vector3(o.x, 0, o.z), o.a, false)

# ------------------------------------------------------------------ durante a caçada
func _q() -> int: return multiplayer.get_remote_sender_id()
func _ok() -> bool: return jogo != null and jogo.fauna != null and jogo.eu != null
static func _p(v: Vector3) -> bool: return v.is_finite() and v.length() < 6000.0

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func eu_estou(o: PackedByteArray) -> void: if _ok() and jogo.bonecos.has(_q()): jogo.bonecos[_q()].recebe(o)

@rpc("authority", "call_remote", "unreliable", 2)
func bichos(o: PackedByteArray) -> void: if _ok(): jogo.fauna.aplicar_retrato(o)

@rpc("authority", "call_remote", "reliable")
func bicho_evento(e: Array) -> void: if _ok(): jogo.fauna.aplicar_evento(e)

@rpc("authority", "call_remote", "reliable")
func tempo(h: float, c: String, v: float) -> void:
	if not _ok() or not Ceu.TIPOS.has(c): return
	var df := wrapf(h - jogo.ceu.hora, -12.0, 12.0); jogo.ceu.hora = fposmod(h, 24.0) if absf(df) > 0.02 else jogo.ceu.hora; jogo.ceu.vento_dir = v; if jogo.ceu.clima != c: jogo.ceu.set_clima(c)

@rpc("authority", "call_remote", "reliable")
func pulou(d: float, h: float, c: String) -> void:
	if not _ok(): return
	jogo._pular_horas(clampf(d, 0.0, 24.0)); jogo.ceu.hora = fposmod(h, 24.0); if Ceu.TIPOS.has(c): jogo.ceu.set_clima(c, true)
	jogo.aviso("O tempo passou", "%s descansou por %d h." % [nome(1), int(round(d))])

@rpc("any_peer", "call_remote", "reliable")
func tiro(o: Vector3, dir: Vector3, mun: String, arma: String, sem: int, forca: float, disp: float, abafa: bool) -> void:
	if _ok() and Armas.MUN.has(mun) and Armas.ARMAS.has(arma) and _p(o) and _p(dir) and dir.length() > 0.5: jogo.tiro_de(_q(), o, dir.normalized(), mun, arma, sem, clampf(forca, 0.3, 1.0), clampf(disp, 0.0, 5.0), abafa)

@rpc("any_peer", "call_remote", "reliable")
func feriu(i: int, ger: int, r: Dictionary, mun: String, dist: float, de: Vector3) -> void:
	if not _ok() or not multiplayer.is_server() or i < 0 or i >= jogo.fauna.todos.size() or not Armas.MUN.has(mun) or not _p(de): return
	var a := jogo.fauna.todos[i]; if a.ger != ger or a.morto() or a.sumido: return
	jogo.fauna.ferir(a, {"orgaos": r.get("orgaos", {}), "hemo": clampf(float(r.get("hemo", 0.0)), 0.0, 1.0), "morte": bool(r.get("morte", false))}, mun, _q(), de, clampf(dist, 0.0, 1500.0))

@rpc("authority", "call_remote", "reliable")
func golpe(dano: float, p: Vector3, sp: String) -> void: if _ok() and Species.D.has(sp): jogo.levou(dano, jogo.eu.global_position if p.distance_to(jogo.eu.global_position) < 14.0 else p, sp)

@rpc("any_peer", "call_remote", "reliable")
func pede_colheita(i: int, ger: int) -> void: if _ok() and multiplayer.is_server() and i >= 0 and i < jogo.fauna.todos.size() and jogo.fauna.todos[i].ger == ger: jogo.colheita_de(i, _q())

@rpc("authority", "call_local", "reliable")
func colheita(d: Dictionary) -> void: if _ok(): jogo.colheita(d)

@rpc("any_peer", "call_remote", "reliable")
func chamariz(tipo: String, p: Vector3, h: float) -> void: if _ok() and multiplayer.is_server() and _p(p) and tipo in ["bramido", "pio", "grunhido", "presa"]: jogo.fauna.chamar(tipo, p, clampf(h, 0.0, 0.3))

@rpc("any_peer", "call_remote", "reliable")
func som_em(n: String, p: Vector3) -> void: if _ok() and n in SONS_LIVRES and _p(p): Som.tocar_em(n, p, 0.0, 240.0)

@rpc("any_peer", "call_remote", "reliable")
func obra(t: String, p: Vector3, y: float) -> void: if _ok() and t in ["barraca", "torre"] and _p(p): jogo.lugares.obra(t, p, y, false)

@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func veiculo(e: Array) -> void:
	if not _ok() or e.size() < 9 or not jogo.veiculos.has(int(e[0])) or not e[1] is Vector3 or not _p(e[1]): return
	var v: Veiculo = jogo.veiculos[int(e[0])]; if not v.meu: v.aplicar(e)

@rpc("authority", "call_remote", "reliable")
func veiculo_novo(i: int, m: String, dono: int, t: Transform3D) -> void: if _ok() and Armas.VEICULOS.has(m): jogo.novo_veiculo(i, m, dono, t)

@rpc("any_peer", "call_remote", "reliable")
func pede_veiculo(i: int, m: String, t: Transform3D) -> void:
	if not _ok() or not multiplayer.is_server() or not Armas.VEICULOS.has(m) or not t.is_finite(): return
	if jogo.veiculos.has(i): if jogo.veiculos[i].dono != _q() or not jogo.veiculos[i].ocupa.is_empty(): return
	jogo.veiculo_para(i, m, _q(), t)

@rpc("any_peer", "call_remote", "reliable")
func pede_banco(v: int, b: int) -> void:
	if not _ok() or not multiplayer.is_server() or not jogo.veiculos.has(v): return
	var q: Veiculo = jogo.veiculos[v]; if b >= q.bancos() or b >= 0 and q.ocupa.has(b): return
	jogo.banco_ok(v, b, _q()); banco.rpc(v, b, _q())

@rpc("authority", "call_remote", "reliable")
func banco(v: int, b: int, quem: int) -> void: if _ok(): jogo.banco_ok(v, b, quem)

@rpc("any_peer", "call_remote", "reliable")
func assumir_veiculo(v: int) -> void:
	if _ok() and multiplayer.is_server() and jogo.veiculos.has(v) and jogo.veiculos[v].ocupa.is_empty(): desvira.rpc(v)

@rpc("authority", "call_local", "reliable")
func desvira(v: int) -> void: if _ok() and jogo.veiculos.has(v) and jogo.veiculos[v].meu: jogo.veiculos[v].desvirar()

func falar(m: String) -> void:
	m = m.strip_edges().left(140); if m != "" and online: _fala.rpc(m)
@rpc("any_peer", "call_local", "reliable")
func _fala(m: String) -> void:
	var i := _q(); if i == 0: i = id()
	falou.emit(nome(i), m.replace("\n", " ").left(140))
@rpc("authority", "call_local", "reliable")
func fala_sistema(m: String) -> void: falou.emit("", m.left(140))
