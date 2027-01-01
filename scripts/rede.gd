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
const NA_PORTA := 4                    # conexões além das da sala: ninguém joga nelas, só lê CHEIA.
const CHEIA := "A sala está cheia: já tem %d caçadores. Tente de novo quando alguém sair." % MAX
const B31 := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const SONS_LIVRES := ["ch_bramido", "ch_pio", "ch_grunhido", "ch_presa", "assobio"]
const ORGAOS := ["cerebro", "coluna", "coracao", "pulmao", "figado", "estomago", "pescoco"]

var online := false
var jogadores := {}                    # id -> {nome, roupa, nivel, ping}
var sorte := 0.0                       # do anfitrião, para os mesmos animais
var sala := {}
var jogo: Jogo
var ip_fora := ""
var upnp := ""                         # "", abrindo, ok, falhou, cgnat
var lan := {}
var _chegaram := {}                    # quem já está dentro do mapa -> desde quando, em ms
var _farol: PacketPeerUDP
var _ouve: PacketPeerUDP
var _farol_t := 0.0
var _ping_t := 0.0
var _fios := {}                        # procuras do roteador em andamento: número da vez -> Thread
var _vez := 0
var _upnp: UPNP
var _entrando := false
var _adeus: MultiplayerPeer        # conexão que já acabou, esperando os outros confirmarem a despedida
var _adeus_ate := 0                    # hora de desistir, em ms: a rede anda no tempo do relógio, não no do jogo
# porteiro: o que ele sabe de cada remetente
var recusadas := {}                    # id -> mensagens ignoradas; quem joga direito fica em zero
var _fichas := {}                      # id -> {mensagem: [quantas ainda cabem, hora da última]}
var _excesso := {}                     # id -> [peso do que foi ignorado neste segundo, segundos seguidos de abuso]
var _novos := {}                       # id -> hora em que conectou, até ser aceito
var _barrados := {}                    # conexão de quem está lendo que a sala está cheia -> desde quando
var _onde := {}                        # id -> último lugar que ele mandou
var _mao := {}                         # id -> arma e luneta na mão
var _obras := {}                       # id -> barracas e torres de que avisou nesta caçada, como estão em Lugares
var _foram := {}                       # o mesmo, de quem já foi embora: id -> [obras por segundo de sala, lista]
var _volante := {}                     # veículo -> quem dirigiu por último: é o jogo dele que calcula o veículo parado
var _minhas := []                      # barracas e torres que eu já tinha guardadas neste mapa e de que ainda não avisei
var _avisei := 0                       # de quantas delas já avisei
var _estive := Vector3.INF             # onde eu estava na última vez que _avisa olhou
var _avisa_t := 0.0
var _vigia_t := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_saiu); multiplayer.peer_connected.connect(_bateu)
	multiplayer.connected_to_server.connect(func() -> void: _oi.rpc_id(1, VERSAO, _eu()))
	multiplayer.connection_failed.connect(func() -> void: sair(); falhou.emit("Não consegui conectar. Confira o código e se a porta %d (UDP) está liberada no anfitrião." % PORTA))
	multiplayer.server_disconnected.connect(_acabou)

func id() -> int: return multiplayer.get_unique_id() if online else 1
func sou_chefe() -> bool: return not online or multiplayer.is_server()
func nome(i: int) -> String: return str(jogadores.get(i, {}).get("nome", Cfg.nome if i == id() else "Caçador"))
func roupa(i: int) -> Dictionary: return jogadores.get(i, {}).get("roupa", {})
func _eu() -> Dictionary: return {"nome": Cfg.nome, "roupa": Perfil.d.roupa, "nivel": int(Perfil.d.nivel), "ping": 0}

static func limpo(i: Dictionary) -> Dictionary:
	var n := _linha(i.get("nome"), 90).strip_edges().left(18); var r: Dictionary = i.roupa if i.get("roupa") is Dictionary else {}
	return {"nome": n if n != "" else "Caçador", "roupa": {"chapeu": _int(r.get("chapeu"), 0, 0, 2), "lenco": _sim(r.get("lenco"), true), "mochila": _sim(r.get("mochila"), true), "cor": _int(r.get("cor"), 0, 0, 15)}, "nivel": _int(i.get("nivel"), 1, 1, 99), "ping": _int(i.get("ping"), 0, 0, 9999)}

## Lista de jogadores vinda do anfitrião.
static func _gente(l: Dictionary) -> Dictionary:
	var o := {}
	for k: Variant in l: if k is int and k > 0 and l[k] is Dictionary and o.size() < MAX: o[k] = limpo(l[k])
	return o

# valor que pode ser qualquer coisa: volta do tipo certo e dentro da faixa
static func _num(v: Variant, d: float, a: float, b: float) -> float: return clampf(float(v), a, b) if (v is float or v is int) and is_finite(float(v)) else d
static func _int(v: Variant, d: int, a: int, b: int) -> int: return clampi(int(clampf(float(v), -1e15, 1e15)), a, b) if (v is float or v is int) and is_finite(float(v)) else d
static func _sim(v: Variant, d: bool) -> bool: return v if v is bool else d
static func _linha(v: Variant, n: int) -> String: return (v as String).left(n).replace("\n", " ").replace("\r", " ") if v is String else ""

# ------------------------------------------------------------------ sala
func hospedar(bioma: String, semente: int) -> String:
	sair(); if _adeus and _adeus.get_unique_id() == 1: _adeus.close()      # a sala anterior ainda segura a porta
	var p := PortaSala.new()
	if p.create_server(PORTA, MAX - 1 + NA_PORTA) != OK: return "Não consegui abrir a porta %d (UDP). Já existe uma sala aberta neste computador?" % PORTA
	var esta := p.get_instance_id(); p.abusou.connect(func(i: int) -> void: if multiplayer.multiplayer_peer.get_instance_id() == esta: _desliga(i))
	multiplayer.multiplayer_peer = p; online = true; jogadores = {1: _eu()}; sala = {"bioma": bioma, "semente": semente}; _farol = PacketPeerUDP.new(); _farol.set_broadcast_enabled(true); _farol.set_dest_address("255.255.255.255", PORTA_LAN); upnp = "abrindo"; _vez += 1; _fios[_vez] = Thread.new(); _fios[_vez].start(_abrir_porta.bind(_vez)); if jogo and is_instance_valid(jogo) and jogo.pronto: _chegaram[1] = true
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
	get_tree().create_timer(9.0).timeout.connect(func() -> void: if _entrando and multiplayer.multiplayer_peer == p: sair(); falhou.emit("Ninguém respondeu: a sala pode estar cheia ou ter fechado. O LEIA-ME explica como conectar pela internet."))
	return ""

func sair() -> void:
	_entrando = false; _despedir()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); online = false; jogadores = {}; sala = {}; _chegaram = {}; for q: Dictionary in [recusadas, _fichas, _excesso, _novos, _barrados, _onde, _mao, _obras, _foram, _volante]: q.clear()
	_minhas = []; _farol = null; _fechar_porta(); upnp = ""; ip_fora = ""; mudou.emit()

## close() avisa a saída uma vez só: se o pacote se perde, os outros veem a pessoa parada por até 30 s. Aqui o aviso se repete até confirmarem.
## Quem bate enquanto a sala fecha é desligado e lê que a caçada acabou.
func _despedir() -> void:
	var p := multiplayer.multiplayer_peer
	if p == null or p is OfflineMultiplayerPeer: return
	if p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: p.close(); return
	if _adeus: _adeus.close()
	_adeus = p; _adeus_ate = Time.get_ticks_msec() + 4000; if p is PortaSala: p.fechando = true
	for i: int in multiplayer.get_peers(): if i == 1 or p.get_unique_id() == 1: p.disconnect_peer(i)

## A conexão que acabou ainda espera os outros confirmarem. Quem fecha o programa espera por isto um instante.
func despedindo() -> bool: return _adeus != null and not (_adeus is PortaSala and (_adeus as PortaSala).vazia())

func _notification(q: int) -> void:
	if q != NOTIFICATION_PREDELETE: return
	for f: Thread in _fios.values(): f.wait_to_finish()
	_fechar_porta()

## A procura leva 10 s quando nenhum roteador responde: ninguém espera por ela. A de uma sala que já fechou acaba sozinha em _porta_aberta.
func procurando() -> bool: return not _fios.is_empty()

func _fechar_porta() -> void:
	if _upnp and upnp == "ok": _upnp.delete_port_mapping(PORTA, "UDP")
	_upnp = null

func _abrir_porta(vez: int) -> void:
	var u := UPNP.new(); var ok := u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway(); var ip := ""
	if ok: ok = u.add_port_mapping(PORTA, PORTA, "Rastro Selvagem", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS; ip = u.query_external_address()
	_porta_aberta.call_deferred(vez, u, ok, ip)

func _porta_aberta(vez: int, u: UPNP, ok: bool, ip: String) -> void:
	_fios[vez].wait_to_finish(); _fios.erase(vez)
	if vez != _vez or not online or upnp != "abrindo":
		if ok and not (online and multiplayer.is_server()): u.delete_port_mapping(PORTA, "UDP")      # abriu para uma sala que já não existe
		return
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
	if _adeus:
		if Time.get_ticks_msec() < _adeus_ate and _adeus.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: _adeus.poll()
		else: _adeus.close(); _adeus = null
	if _farol:
		_farol_t -= dt
		if _farol_t <= 0.0: _farol_t = 1.0; _farol.put_packet(JSON.stringify({"g": "rastro-selvagem", "v": VERSAO, "n": Cfg.nome, "p": jogadores.size(), "m": sala.get("bioma", "")}).to_utf8_buffer())
	if _ouve:
		var ch := false
		for vez in 64:      # o resto fica para o próximo quadro
			if _ouve.get_available_packet_count() <= 0: break
			var d := _ouve.get_packet(); var ip := _ouve.get_packet_ip(); var js := JSON.new()
			if d.size() > 512 or js.parse(d.get_string_from_utf8()) != OK or not js.data is Dictionary: continue
			var j: Dictionary = js.data
			if not j.get("g") is String or j.g != "rastro-selvagem" or not lan.has(ip) and lan.size() >= 32: continue
			if not lan.has(ip): ch = true
			lan[ip] = {"nome": _linha(j.get("n", "?"), 18), "n": _int(j.get("p"), 1, 1, MAX), "mapa": _linha(j.get("m"), 12), "t": Time.get_ticks_msec()}
		for ip: String in lan.keys(): if Time.get_ticks_msec() - int(lan[ip].t) > 4000: lan.erase(ip); ch = true
		if ch: mudou.emit()
	if online and not multiplayer.is_server() and jogadores.has(id()):
		_ping_t -= dt; if _ping_t <= 0.0: _ping_t = 2.0; _ping.rpc_id(1, Time.get_ticks_msec())
		_avisa(dt)
	if online and multiplayer.is_server():
		_porta(); if Time.get_ticks_msec() - _vigia_t >= 1000: _vigia_t = Time.get_ticks_msec(); _vigia()

# ------------------------------------------------------------------ porteiro
## Toda mensagem da rede passa por aqui antes de mexer em qualquer coisa: quem mandou, quantas por segundo e se cada valor é do tipo certo e cabe.
## O que não serve é ignorado em silêncio. As funções @rpc recebem o que vier (...x), senão o motor escreve um erro no registro a cada valor errado.
## Pelo fio vão só os nomes delas: criar, tirar ou renomear uma impede quem tem a versão anterior de jogar junto.
enum {CONECTADO, TODOS, AO_CHEFE, DO_CHEFE}      # quem pode mandar: qualquer um; jogador aceito, para todos; jogador aceito, só ao anfitrião; só o anfitrião
## [quem, por segundo, de uma vez, valores]. Medido no pior caso de um jogador só, por segundo: 16 posições, 15 de veículo, 3 tiros, 120 ferimentos (chumbo fino)
## e 31 pedidos de banco. "De uma vez" é o que chega junto depois de uma travada: 103 posições em 8 s parado.
## Cada letra é um valor: i inteiro, n número, b sim ou não, s texto, p ponto, t posição e giro, l lista, d dicionário, o bytes.
const MSG := {
	"_ping": [AO_CHEFE, 5, 60, "i"], "_pong": [DO_CHEFE, 5, 60, "i"], "_meu_ping": [AO_CHEFE, 5, 60, "i"], "_oi": [CONECTADO, 2, 4, "id"], "_recusa": [DO_CHEFE, 2, 4, "s"], "_sala": [DO_CHEFE, 2, 4, "dd"], "_lista": [DO_CHEFE, 20, 200, "d"],
	"_cheguei": [TODOS, 1, 10, ""], "_estou_aqui": [TODOS, 1, 10, ""], "_mundo": [DO_CHEFE, 1, 5, "lllo"], "eu_estou": [TODOS, 60, 1200, "o"], "bichos": [DO_CHEFE, 60, 1200, "o"], "bicho_evento": [DO_CHEFE, 5000, 50000, "l"], "tempo": [DO_CHEFE, 10, 100, "nsn"], "pulou": [DO_CHEFE, 2, 20, "nns"],
	"tiro": [TODOS, 15, 120, "ppssinnb"], "bagos": [TODOS, 10, 30, ""], "feriu": [AO_CHEFE, 600, 4000, "iidsnp"], "golpe": [DO_CHEFE, 60, 600, "nps"], "pede_colheita": [AO_CHEFE, 10, 60, "ii"], "colheita": [DO_CHEFE, 30, 300, "d"], "chamariz": [AO_CHEFE, 3, 20, "spn"], "som_em": [TODOS, 5, 40, "sp"], "obra": [TODOS, 2, 20, "spn"], "troca": [TODOS, 20, 200, ""],
	"veiculo": [TODOS, 400, 8000, "l"], "veiculo_novo": [DO_CHEFE, 20, 100, "isit"], "pede_veiculo": [AO_CHEFE, 2, 10, "ist"], "pede_banco": [AO_CHEFE, 60, 600, "ii"], "banco": [DO_CHEFE, 200, 4000, "iii"], "assumir_veiculo": [AO_CHEFE, 60, 600, "i"], "desvira": [DO_CHEFE, 200, 4000, "i"], "_fala": [TODOS, 3, 30, "s"], "fala_sistema": [DO_CHEFE, 20, 200, "s"],
}
const ABUSO := 100                     # peso ignorado em um segundo que já é abuso claro
const INSISTE := 5                     # segundos seguidos de abuso até ser desligado
const ESPERA := 20000                  # ms para quem conectou se apresentar
const PRESSA := 1200                   # o mesmo, com mais gente na porta do que lugar na sala. O jogo se apresenta no pacote em que conecta; se ele se perde, leva perto de 1 s
const LEITURA := 2500                  # ms para quem foi barrado confirmar que leu o recado
const FERIDAS := 400                   # por animal, no que chega da rede; Fauna.ferir não passa de 300
const OBRAS := 60                      # barracas e torres de cada amigo no mapa dos outros; e, somadas, as de todos os que já foram embora
const GUARDADAS := OBRAS - 10          # das que ele já tinha, de quantas avisa: sobra lugar para as que montar na hora

func _q() -> int: return multiplayer.get_remote_sender_id()
func _ok() -> bool: return is_instance_valid(jogo) and jogo.fauna != null and jogo.eu != null
static func _p(v: Vector3) -> bool: return v.is_finite() and v.length() < 6000.0
## Mandada por este jogo mesmo (call_local).
func _daqui() -> bool: return _q() == 0 or _q() == id()

func _serve(k: String, x: Array) -> bool:
	if _daqui(): return true
	var i := _q(); var m: Array = MSG[k]; var pode := true
	match m[0]:
		TODOS: pode = i == 1 or jogadores.has(i)
		AO_CHEFE: pode = multiplayer.is_server() and jogadores.has(i)
		DO_CHEFE: pode = i == 1
	if pode and _cabe(i, k) and _forma(x, m[3]): return true
	_ignora(i, x); return false

## Ainda cabe mais uma deste tipo? As fichas voltam com o tempo.
func _cabe(i: int, k: String) -> bool:
	if not _fichas.has(i): _fichas[i] = {}
	var t := Time.get_ticks_msec(); var m: Array = MSG[k]; var q: Array = _fichas[i].get(k, [float(m[2]), t]); var f := minf(float(q[0]) + (t - int(q[1])) * 0.001 * float(m[1]), float(m[2]))
	_fichas[i][k] = [f - 1.0 if f >= 1.0 else f, t]; return f >= 1.0

static func _forma(x: Array, f: String) -> bool:
	if x.size() != f.length(): return false
	for k in x.size():
		var v: Variant = x[k]; var bom := false
		match f[k]:
			"i": bom = v is int
			"n": bom = (v is float or v is int) and is_finite(float(v))
			"b": bom = v is bool
			"s": bom = v is String and (v as String).length() <= 600
			"p": bom = v is Vector3 and _p(v)
			"t": bom = v is Transform3D and (v as Transform3D).is_finite() and _p(v.origin) and absf(v.basis.determinant() - 1.0) < 0.1 and v.basis.x.length() < 1.1 and v.basis.y.length() < 1.1 and v.basis.z.length() < 1.1
			"l": bom = v is Array and (v as Array).size() <= 2000
			"d": bom = v is Dictionary and (v as Dictionary).size() <= 2000
			"o": bom = v is PackedByteArray and (v as PackedByteArray).size() <= 2560
		if not bom: return false
	return true

## Conta o que foi ignorado. Mensagem grande pesa mais.
func _ignora(i: int, x := []) -> void:
	var peso := 1
	for v: Variant in x: if v is String or v is PackedByteArray or v is Array or v is Dictionary: peso += (v.length() if v is String else v.size()) / 1000
	recusadas[i] = int(recusadas.get(i, 0)) + 1; var q: Array = _excesso.get(i, [0, 0]); q[0] = int(q[0]) + peso; _excesso[i] = q

## Uma vez por segundo, no anfitrião: desliga quem abusa por vários segundos seguidos.
func _vigia() -> void:
	for i: int in _excesso.keys():
		var q: Array = _excesso[i]; q[1] = int(q[1]) + 1 if int(q[0]) >= ABUSO else 0; q[0] = 0
		if q[1] >= INSISTE: _desliga(i)
		elif q[1] == 0: _excesso.erase(i)

## Alguém conectou. Com a sala cheia já é barrado aqui, e nada do que mandar chega a ser lido.
func _bateu(i: int) -> void:
	if not multiplayer.is_server(): return
	_novos[i] = Time.get_ticks_msec(); if jogadores.size() >= MAX: _barra(i)

## A pessoa lê que a sala está cheia e volta ao menu. O desligamento só segue depois que ela confirma o recado: indo junto, um terço das pessoas não leria nada.
## Para quem está na sala ela some neste instante: ninguém lê aviso nem manda nada para ela.
func _barra(i: int) -> void:
	var p := multiplayer.multiplayer_peer as PortaSala; var q := p.get_peer(i)
	_recusa.rpc_id(i, CHEIA); q.peer_disconnect_later(); _barrados[q] = Time.get_ticks_msec(); p.larga(i)

## A cada quadro, no anfitrião: quem conecta e não se apresenta, ou é barrado e não vai embora, não pode tomar a vez de um amigo.
func _porta() -> void:
	var t := Time.get_ticks_msec(); var cabem := MAX - jogadores.size(); var prazo := PRESSA if _novos.size() > cabem else ESPERA
	for i: int in _novos.keys():
		if cabem <= 0: _barra(i)
		elif t - int(_novos[i]) > prazo: _desliga(i)
	for q: ENetPacketPeer in _barrados.keys():
		if not q.is_active(): _barrados.erase(q)
		elif t - int(_barrados[q]) > LEITURA: PortaSala.solta(q)

func _desliga(i: int) -> void:
	_saiu(i)
	if i in multiplayer.get_peers(): PortaSala.solta((multiplayer.multiplayer_peer as PortaSala).get_peer(i)); (multiplayer as SceneMultiplayer).disconnect_peer(i)      # sai da lista na hora

## O ponto fica perto de onde o jogador está? O anfitrião pode agir em qualquer lugar; quem ainda não disse onde está só passa fora do anfitrião.
func _perto(i: int, p: Vector3, d: float) -> bool: return i == 1 or (p.distance_to(_onde[i]) < d if _onde.has(i) else not multiplayer.is_server())

# o que vem dentro de listas e dicionários
static func _orgaos(v: Variant) -> Dictionary:
	var o := {}; if v is Dictionary: for k: String in ORGAOS: if v.has(k): o[k] = _int(v[k], 1, 1, 9)
	return o

static func _feridas(l: Variant) -> Array:
	var o := []
	if l is Array: for w: Variant in l.slice(-FERIDAS): if w is Dictionary and w.get("mun") is String and Armas.MUN.has(w.mun): o.append({"o": _orgaos(w.get("o")), "mun": w.mun, "dist": _num(w.get("dist"), 0.0, 0.0, 1500.0), "quem": _int(w.get("quem"), 0, 0, 1 << 32)})
	return o

static func _danos(v: Variant) -> Dictionary:
	var o := {}; if v is Dictionary: for k: Variant in v: if k is int and o.size() < 64: o[k] = _num(v[k], 0.0, 0.0, 1e6)
	return o

## Situação de um animal, como em Fauna.evento(). Vazia se não servir.
func _evento(e: Variant) -> Array:
	if not e is Array or e.size() < 12 or not _forma(e.slice(0, 12), "iiibpnnnisld"): return []
	if e[0] < 0 or e[0] >= jogo.fauna.todos.size() or e[1] < 0 or e[2] < 0 or e[2] > Bicho.ESPREITA: return []
	var o: Array = e.duplicate(); o[6] = maxf(e[6], 0.0); o[9] = e[9] if e[9] in Bicho.CLIPS else "idle"; o[10] = _feridas(e[10]); o[11] = _danos(e[11]); return o

## Retrato dos animais: dez bytes cada um e, no fim, talvez quatro com a hora.
static func _retrato(o: PackedByteArray) -> bool:
	if o.size() % 10 != 0 and o.size() % 10 != 4: return false
	for k in range(6, o.size() - 3, 10): if o[k] >> 4 > Bicho.ESPREITA: return false
	return true

## Animal recolhido, como em Jogo.colheita_de(). Vazio se não servir: é daqui que sai dinheiro.
func _recolhido(d: Dictionary) -> Dictionary:
	var f: Dictionary = d.f if d.get("f") is Dictionary else {}; var n := _int(d.get("id"), -1, -1, 1 << 32)
	if n < 0 or n >= jogo.fauna.todos.size() or not f.get("sp") is String or not Species.D.has(f.sp): return {}
	var e: Dictionary = Species.D[f.sp]; var raro: String = f.raro if f.get("raro") is String and Species.RAROS.has(f.raro) else ""
	var g := {"sp": f.sp, "macho": _sim(f.get("macho"), true), "q": _num(f.get("q"), 0.0, 0.0, 1.0), "peso": _num(f.get("peso"), e.fp[0], 0.1, maxf(e.mp[1], e.fp[1]) * 1.2 + 0.1), "score": _num(f.get("score"), 0.0, 0.0, maxf(e.tr[3], e.tr[4]) * 1.2 + 0.1), "raro": raro, "lenda": _sim(f.get("lenda"), false), "seed": _int(f.get("seed"), 0, 0, 0xffff)}
	return {"id": n, "f": g, "fe": _feridas(d.get("fe")), "seg": _num(d.get("seg"), 0.0, 0.0, 1e6), "dono": _int(d.get("dono"), 0, 0, 1 << 32), "quem": _int(d.get("quem"), 0, 0, 1 << 32), "danos": _danos(d.get("danos")), "p": d.p if d.get("p") is Vector3 and _p(d.p) else jogo.fauna.todos[n].pos, "lados": d.lados if d.get("lados") is String and d.lados in Bicho.CLIPS else "dieL"}

@rpc("any_peer", "call_remote", "unreliable")
func _ping(...x: Array) -> void: if _serve("_ping", x): _pong.rpc_id(_q(), x[0])
@rpc("any_peer", "call_remote", "unreliable")
func _pong(...x: Array) -> void: if _serve("_pong", x): _meu_ping.rpc_id(1, clampi(Time.get_ticks_msec() - int(x[0]), 0, 9999))
@rpc("any_peer", "call_remote", "unreliable")
func _meu_ping(...x: Array) -> void: if _serve("_meu_ping", x): jogadores[_q()].ping = clampi(x[0], 0, 9999)

# ------------------------------------------------------------------ entrada
@rpc("any_peer", "call_remote", "reliable")
func _oi(...x: Array) -> void:
	var i := _q(); var outra: bool = not x.is_empty() and x[0] is int and x[0] != VERSAO
	if not multiplayer.is_server(): return
	if jogadores.has(i) or not _cabe(i, "_oi") or not outra and not _forma(x, "id"): _ignora(i, x); return
	if jogadores.size() >= MAX: return      # dois bateram juntos e o outro chegou primeiro: _porta() responde ainda neste quadro
	if outra or not jogo or not jogo.pronto: _recusa.rpc_id(i, "Versões diferentes do jogo. Todos precisam da mesma versão." if outra else "O anfitrião ainda está carregando o mapa. Tente de novo em instantes."); return
	_novos.erase(i); jogadores[i] = limpo(x[1]); jogadores[i].ping = 0; sala.hora = jogo.ceu.hora; sala.clima = jogo.ceu.clima; sala.vento = jogo.ceu.vento_dir; sala.sorte = jogo.fauna.sorte; sala.agora = jogo.rastro.agora; _sala.rpc_id(i, sala, jogadores); _lista.rpc(jogadores); mudou.emit(); fala_sistema.rpc("%s está chegando." % jogadores[i].nome)

@rpc("any_peer", "call_remote", "reliable")
func _recusa(...x: Array) -> void: if _entrando and _serve("_recusa", x): _nao_entra(_linha(x[0], 200))
## O anfitrião desligou. Antes de entrar na sala não dá para saber por quê: ele pode ter fechado, ou a porta estava ocupada e a apresentação não chegou a tempo.
func _acabou() -> void:
	var fora := _entrando; sair()
	if fora: falhou.emit("Não deu para entrar: ou o anfitrião encerrou a caçada, ou a sala está ocupada. Tente de novo em instantes.")
	else: caiu.emit("O anfitrião encerrou a caçada.")
func _nao_entra(m: String) -> void: _entrando = false; sair.call_deferred(); falhou.emit(m)

@rpc("any_peer", "call_remote", "reliable")
func _sala(...x: Array) -> void:
	if not _entrando or not _serve("_sala", x): return
	var s: Dictionary = x[0]; var l := _gente(x[1])
	if not s.get("bioma") is String or not s.bioma in Perfil.MAPAS or not l.has(id()): _nao_entra("O anfitrião abriu um mapa que este jogo não tem. Vocês dois precisam da mesma versão."); return
	_entrando = false; sala = {"bioma": s.bioma, "semente": _int(s.get("semente"), 1, -(1 << 40), 1 << 40), "hora": fposmod(_num(s.get("hora"), 8.0, 0.0, 24.0), 24.0), "clima": s.clima if s.get("clima") is String and Ceu.TIPOS.has(s.clima) else "limpo", "vento": fposmod(_num(s.get("vento"), 0.0, -1e4, 1e4), TAU), "sorte": _num(s.get("sorte"), 0.0, 0.0, 1.0), "agora": _num(s.get("agora"), 0.0, 0.0, 1e9)}
	jogadores = l; sorte = sala.sorte; mudou.emit(); sala_achada.emit(sala)

@rpc("any_peer", "call_remote", "reliable")
func _lista(...x: Array) -> void: if _serve("_lista", x): jogadores = _gente(x[0]); mudou.emit()

func _saiu(i: int) -> void:
	if jogo: jogo.saiu(i)
	_deixa_obras(i)
	for q: Dictionary in [_chegaram, recusadas, _fichas, _excesso, _novos, _onde, _mao, _obras]: q.erase(i)
	if multiplayer.is_server() and jogadores.has(i): var n := nome(i); jogadores.erase(i); _lista.rpc(jogadores); mudou.emit(); fala_sistema.rpc("%s foi embora." % n)

## Quem vai embora deixa de pé o que montou, até a caçada acabar. De todos juntos ficam no máximo OBRAS, e some primeiro a de quem montou mais em menos
## tempo de sala: entrar e sair sem parar não enche o mapa nem tira o que os outros montaram.
func _deixa_obras(i: int) -> void:
	var l: Array = _obras.get(i, []); var agora := Time.get_ticks_msec()
	if l.is_empty() or i == 1: return
	_foram[i] = [l.size() / (1.0 + (agora - int(_chegaram.get(i, agora))) * 0.001), l]
	while _ok() and _foram.values().reduce(func(n: int, q: Array) -> int: return n + q[1].size(), 0) > OBRAS:
		var k: int = _foram.keys().reduce(func(a: int, b: int) -> int: return b if _foram[b][0] > _foram[a][0] else a)
		jogo.lugares.tirar(_foram[k][1].pop_back()); if _foram[k][1].is_empty(): _foram.erase(k)

## Chamado quando o mapa terminou de carregar aqui.
func ligar(j: Jogo) -> void:
	jogo = j; _chegaram[id()] = true
	if online and not multiplayer.is_server(): _cheguei.rpc(); _minhas = _montadas(j); _avisei = 0; _estive = Vector3.INF

@rpc("any_peer", "call_remote", "reliable")
func _cheguei(...x: Array) -> void: if _serve("_cheguei", x): var i := _q(); _apresenta(i); if jogo and _chegaram.has(id()): _estou_aqui.rpc_id(i)
@rpc("any_peer", "call_remote", "reliable")
func _estou_aqui(...x: Array) -> void: if _serve("_estou_aqui", x): _apresenta(_q())
func _apresenta(i: int) -> void:
	if not _chegaram.has(i): _chegaram[i] = Time.get_ticks_msec()
	if jogo: jogo.entrou(i)

## Barracas e torres montadas que este jogo mostra. As torres do mapa ficam de fora.
static func _montadas(j: Jogo) -> Array: return j.lugares.barracas + j.lugares.torres.filter(func(t: Dictionary) -> bool: return t.obra)

## Cada jogo só abre com as obras do próprio perfil. As do anfitrião vão em _mundo; das suas, o amigo avisa como quem monta, quando chega perto de cada uma.
## Avisa uma vez por entrada: a 1.1.1 não confere repetida. Quem recebe recusa, calado, a que está a 80 m ou mais da última posição que tem dele. Por isso são
## 60 m, de onde ele está e de onde estava um segundo antes, contado em dez quadros ou mais: depois de viajar, a posição nova chega antes do aviso.
func _avisa(dt: float) -> void:
	_avisa_t += minf(dt, 0.1)
	if _avisa_t < 1.0 or _minhas.is_empty() or _avisei >= GUARDADAS or not _ok() or not jogo.pronto: return
	_avisa_t = 0.0; var p := jogo.eu.global_position; var l := _minhas.filter(func(q: Dictionary) -> bool: return maxf(p.distance_to(q.p), _estive.distance_to(q.p)) < 60.0).slice(0, 2); _estive = p      # duas por segundo: é o que MSG deixa
	for q: Dictionary in l: _minhas.erase(q); _avisei += 1; obra.rpc("torre" if q.has("topo") else "barraca", q.p, q.yaw)

## Situação atual do mundo para quem acabou de chegar. As obras são as que estão de pé aqui: as do anfitrião e as de que os amigos avisaram nesta caçada.
## Quem sai e volta traz as suas do próprio perfil: este jogo confere e não repete, a 1.1.1 repetiria. As que podem ser dele vão com outra chave, que ela ignora.
func mandar_mundo(i: int, j: Jogo) -> void:
	var l := []; for a in j.fauna.todos: if a.ger > 0 or a.sumido or a.morto() or a.ferido(): l.append(j.fauna.evento(a))
	var v := []; for k: int in j.veiculos: var q: Veiculo = j.veiculos[k]; v.append([k, q.modelo, q.dono, q.global_transform, q.ocupa])
	var o := []; var suas := []
	for q: Dictionary in _montadas(j):
		var sua: bool = q.get("de", "") == nome(i); (suas if sua else o).append({("sua" if sua else "t"): "torre" if q.has("topo") else "barraca", "x": q.p.x, "z": q.p.z, "a": q.yaw})
	_mundo.rpc_id(i, l, v, o + suas, j.fauna.retrato(Vector3.ZERO, -1))

@rpc("any_peer", "call_remote", "reliable")
func _mundo(...x: Array) -> void:
	if not _ok() or not _serve("_mundo", x): return
	if _retrato(x[3]): jogo.fauna.aplicar_retrato(x[3])
	for e: Variant in x[0]: var o := _evento(e); if not o.is_empty(): jogo.fauna.aplicar_evento(o)
	for q: Variant in x[1]:
		if not q is Array or q.size() < 5 or not _forma(q.slice(0, 5), "isitd") or not _cria(q[0], q[1], q[2], q[3]): continue
		for b: Variant in q[4]: if b is int and q[4][b] is int: _senta(q[0], b, q[4][b])
	for o: Variant in x[2]: if o is Dictionary and _forma([o.get("t", o.get("sua")), o.get("x"), o.get("z"), o.get("a")], "snnn"): _monta(1, o.get("t", o.get("sua")), Vector3(o.x, 0, o.z), o.a)

# ------------------------------------------------------------------ durante a caçada
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func eu_estou(...x: Array) -> void:
	if not _ok() or not _serve("eu_estou", x) or not jogo.bonecos.has(_q()): return
	var i := _q(); var o: PackedByteArray = x[0]
	if o.size() < 28 or o.size() > 64: _ignora(i, x); return
	var p := Vector3(o.decode_float(0), o.decode_float(4), o.decode_float(8)); var a := o.decode_u16(20)
	if not _p(p) or a != int(_mao.get(i, -1)) and not _cabe(i, "troca"): _ignora(i); return      # trocar de arma monta outro modelo na mão do boneco
	_onde[i] = p; _mao[i] = a; jogo.bonecos[i].recebe(o)

@rpc("any_peer", "call_remote", "unreliable", 2)
func bichos(...x: Array) -> void: if _ok() and _serve("bichos", x) and _retrato(x[0]): jogo.fauna.aplicar_retrato(x[0])

@rpc("any_peer", "call_remote", "reliable")
func bicho_evento(...x: Array) -> void: if _ok() and _serve("bicho_evento", x): var e := _evento(x[0]); if not e.is_empty(): jogo.fauna.aplicar_evento(e)

@rpc("any_peer", "call_remote", "reliable")
func tempo(...x: Array) -> void:
	if not _ok() or not _serve("tempo", x) or not Ceu.TIPOS.has(x[1]): return
	var h: float = x[0]; var c: String = x[1]; var df := wrapf(h - jogo.ceu.hora, -12.0, 12.0); jogo.ceu.hora = fposmod(h, 24.0) if absf(df) > 0.02 else jogo.ceu.hora; jogo.ceu.vento_dir = fposmod(x[2], TAU); if jogo.ceu.clima != c: jogo.ceu.set_clima(c)

@rpc("any_peer", "call_remote", "reliable")
func pulou(...x: Array) -> void:
	if not _ok() or not _serve("pulou", x): return
	var d := clampf(x[0], 0.0, 24.0); jogo._pular_horas(d); jogo.ceu.hora = fposmod(x[1], 24.0); if Ceu.TIPOS.has(x[2]): jogo.ceu.set_clima(x[2], true)
	jogo.aviso("O tempo passou", "%s descansou por %d h." % [nome(1), int(round(d))])

@rpc("any_peer", "call_remote", "reliable")
func tiro(...x: Array) -> void:
	if not _ok() or not _serve("tiro", x): return
	var i := _q(); var o: Vector3 = x[0]; var dir: Vector3 = x[1]; var mun: String = x[2]; var arma: String = x[3]
	if not Armas.ARMAS.has(arma) or not mun in Armas.ARMAS[arma].mun or dir.length() < 0.5 or not _perto(i, o, 80.0) or Armas.MUN[mun].has("bagos") and not _cabe(i, "bagos"): _ignora(i); return
	jogo.tiro_de(i, o, dir.normalized(), mun, arma, x[4], clampf(x[5], 0.3, 1.0), clampf(x[6], 0.0, 5.0), x[7])

@rpc("any_peer", "call_remote", "reliable")
func feriu(...x: Array) -> void:
	if not _ok() or not _serve("feriu", x): return
	var n: int = x[0]; var i := _q(); var r: Dictionary = x[2]; var de: Vector3 = x[5]
	if n < 0 or n >= jogo.fauna.todos.size() or not Armas.MUN.has(x[3]) or not _perto(i, jogo.fauna.todos[n].pos, 1200.0): _ignora(i); return
	var a := jogo.fauna.todos[n]; if a.ger != x[1] or a.morto() or a.sumido: return      # chegou tarde, sem culpa de ninguém
	if not _perto(i, de, 200.0): de = _onde[i]
	var o := _orgaos(r.get("orgaos")); var pode := Fauna.teto(a, o, x[3]); var hemo := _num(r.get("hemo"), 0.0, 0.0, float(pode.hemo)); var morte: bool = _sim(r.get("morte"), false) and pode.morte      # mais que isso a munição não faz
	jogo.fauna.ferir(a, {"orgaos": o, "hemo": hemo, "morte": morte}, x[3], i, de, clampf(x[4], 0.0, 1500.0))

@rpc("any_peer", "call_remote", "reliable")
func golpe(...x: Array) -> void:
	if not _ok() or not _serve("golpe", x) or not Species.D.has(x[2]): return
	var p: Vector3 = x[1]; jogo.levou(clampf(x[0], 0.0, 100.0), jogo.eu.global_position if p.distance_to(jogo.eu.global_position) < 14.0 else p, x[2])

@rpc("any_peer", "call_remote", "reliable")
func pede_colheita(...x: Array) -> void:
	if not _ok() or not _serve("pede_colheita", x): return
	var n: int = x[0]; var i := _q()
	if n < 0 or n >= jogo.fauna.todos.size() or not _perto(i, jogo.fauna.todos[n].pos, 80.0): _ignora(i); return
	if jogo.fauna.todos[n].ger == x[1]: jogo.colheita_de(n, i)

@rpc("any_peer", "call_local", "reliable")
func colheita(...x: Array) -> void:
	if not _ok() or not _serve("colheita", x): return
	var d: Dictionary = x[0] if _daqui() else _recolhido(x[0]); if not d.is_empty(): jogo.colheita(d)

@rpc("any_peer", "call_remote", "reliable")
func chamariz(...x: Array) -> void: if _ok() and _serve("chamariz", x) and x[0] in ["bramido", "pio", "grunhido", "presa"] and _perto(_q(), x[1], 80.0): jogo.fauna.chamar(x[0], x[1], clampf(x[2], 0.0, 0.3))

@rpc("any_peer", "call_remote", "reliable")
func som_em(...x: Array) -> void: if _ok() and _serve("som_em", x) and x[0] in SONS_LIVRES and _perto(_q(), x[1], 80.0): Som.tocar_em(x[0], x[1], 0.0, 240.0)

@rpc("any_peer", "call_remote", "reliable")
func obra(...x: Array) -> void: if _ok() and _serve("obra", x) and _perto(_q(), x[1], 80.0): _monta(_q(), x[0], x[1], x[2])

## Barraca ou torre de um amigo. Fica no mapa até a caçada acabar, por isso há um máximo por pessoa. A que já está no lugar não entra de novo.
func _monta(i: int, t: String, p: Vector3, y: float) -> void:
	var l: Array = _obras.get_or_add(i, [])
	if not t in ["barraca", "torre"] or not jogo.land.inside(p.x, p.z, 0.0) or l.size() >= (500 if i == 1 else OBRAS): return
	for q: Dictionary in jogo.lugares.torres if t == "torre" else jogo.lugares.barracas: if q.get("obra", true) and Vector2(q.p.x - p.x, q.p.z - p.z).length() < 0.1: return
	var o := jogo.lugares.obra(t, p, fposmod(y, TAU), false); o.de = nome(i); l.append(o)

@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func veiculo(...x: Array) -> void:
	if not _ok() or not _serve("veiculo", x): return
	var e: Array = x[0]; var i := _q()
	if e.size() < 9 or e.size() > 16 or not e[0] is int or not e[2] is Quaternion or not e[2].is_finite() or not _forma([e[1], e[3], e[4], e[5], e[6], e[7], e[8]], "ppnnnbb") or absf(e[2].length() - 1.0) > 0.01: _ignora(i, e); return
	if not jogo.veiculos.has(e[0]): return
	var v: Veiculo = jogo.veiculos[e[0]]; if v.motorista != 0: _volante[e[0]] = v.motorista
	if v.meu or i != v.motorista and (v.motorista != 0 or i != 1 and i != _volante.get(e[0], i)): return      # só vale de quem dirige ou, parado, de quem dirigiu por último
	e = e.duplicate(); e[2] = e[2].normalized(); e[3] = (e[3] as Vector3).limit_length(120.0); for k in [4, 5, 6]: e[k] = clampf(e[k], -1.0, 1.0)
	v.aplicar(e)

## Cria o veículo que o anfitrião mandou, se couber.
func _cria(i: int, m: String, dono: int, t: Transform3D) -> bool:
	if not Armas.VEICULOS.has(m) or i <= 0 or not jogo.veiculos.has(i) and jogo.veiculos.size() >= 40: return false
	_volante.erase(i); jogo.novo_veiculo(i, m, dono, t.orthonormalized()); return true

@rpc("any_peer", "call_remote", "reliable")
func veiculo_novo(...x: Array) -> void: if _ok() and _serve("veiculo_novo", x) and _cria(x[0], x[1], x[2], x[3]): _volante[x[0]] = 1

## O número do veículo sai do dono, e ele nasce sempre em uma garagem. O pedido chega enquanto o amigo ainda carrega o mapa.
@rpc("any_peer", "call_remote", "reliable")
func pede_veiculo(...x: Array) -> void:
	if not _ok() or not _serve("pede_veiculo", x): return
	var i := _q(); var n: int = x[0]; var t: Transform3D = x[2]; var l: Array = jogo.lugares.sites.filter(func(s: Dictionary) -> bool: return (s.garagem as Transform3D).origin.distance_to(t.origin) < 30.0)      # vale a garagem, não o lugar e o giro que vieram
	if n != i * 10 % 2000000000 + 1 or not Armas.VEICULOS.has(x[1]) or l.is_empty(): _ignora(i); return
	if jogo.veiculos.has(n): if jogo.veiculos[n].dono != i or not jogo.veiculos[n].ocupa.is_empty(): return
	_volante.erase(n); jogo.veiculo_para(n, x[1], i, l[0].garagem)

@rpc("any_peer", "call_remote", "reliable")
func pede_banco(...x: Array) -> void:
	if not _ok() or not _serve("pede_banco", x) or not jogo.veiculos.has(x[0]): return
	var v: int = x[0]; var b: int = x[1]; var i := _q(); var q: Veiculo = jogo.veiculos[v]
	if b < -1 or b >= q.bancos() or b >= 0 and not _perto(i, q.global_position, 60.0): _ignora(i); return
	if b >= 0 and q.ocupa.has(b) or b < 0 and not i in q.ocupa.values(): return
	if b >= 0: for k: int in jogo.veiculos: if k != v and i in jogo.veiculos[k].ocupa.values(): jogo.banco_ok(k, -1, i); banco.rpc(k, -1, i)      # ninguém senta em dois
	if b == 0: _volante[v] = i
	jogo.banco_ok(v, b, i); banco.rpc(v, b, i)

func _senta(v: int, b: int, quem: int) -> void:
	if not jogo.veiculos.has(v) or b < -1 or b >= jogo.veiculos[v].bancos() or b >= 0 and not jogadores.has(quem): return
	if b == 0: _volante[v] = quem
	jogo.banco_ok(v, b, quem)

@rpc("any_peer", "call_remote", "reliable")
func banco(...x: Array) -> void: if _ok() and _serve("banco", x): _senta(x[0], x[1], x[2])

@rpc("any_peer", "call_remote", "reliable")
func assumir_veiculo(...x: Array) -> void:
	if _ok() and _serve("assumir_veiculo", x) and jogo.veiculos.has(x[0]) and jogo.veiculos[x[0]].ocupa.is_empty() and _perto(_q(), jogo.veiculos[x[0]].global_position, 60.0): desvira.rpc(x[0])

@rpc("any_peer", "call_local", "reliable")
func desvira(...x: Array) -> void: if _ok() and _serve("desvira", x) and jogo.veiculos.has(x[0]) and jogo.veiculos[x[0]].meu: jogo.veiculos[x[0]].desvirar()

func falar(m: String) -> void:
	m = m.strip_edges().left(140); if m != "" and online: _fala.rpc(m)
@rpc("any_peer", "call_local", "reliable")
func _fala(...x: Array) -> void: if _serve("_fala", x): falou.emit(nome(id() if _daqui() else _q()), _linha(x[0], 140))
@rpc("any_peer", "call_local", "reliable")
func fala_sistema(...x: Array) -> void: if _serve("fala_sistema", x): falou.emit("", _linha(x[0], 140))
