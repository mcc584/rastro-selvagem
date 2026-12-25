class_name PortaSala
extends MultiplayerPeerExtension
## A porta da sala, só no anfitrião: faz o mesmo que o ENetMultiplayerPeer, mas confere quem bate antes de aceitar a conexão.
## Quem entra continua com o ENetMultiplayerPeer, então os jogos de versões antigas entram do mesmo jeito.

const POR_QUADRO := 2000              # acontecimentos lidos por quadro; o resto fica para o próximo
const REL := MultiplayerPeer.TRANSFER_MODE_RELIABLE
const LIVRE := MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
const ORDEM := MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
const PRAZO := 1                      # ms para quem foi recusado confirmar

var host := ENetConnection.new()
var fechando := false                 # a caçada acabou: quem bater agora é desligado e fica sabendo
var _pares := {}                      # id -> ENetPacketPeer
var _fila := []                       # o que chegou e ainda não foi lido: [bytes, de quem, canal, modo]
var _viva := false
var _alvo := 0
var _modo := REL
var _canal := 0

func create_server(porta: int, n: int) -> Error:
	if _viva: return ERR_ALREADY_IN_USE
	var e := host.create_host_bound("*", porta, n); _viva = e == OK; return e

func get_peer(i: int) -> ENetPacketPeer: return _pares.get(i)

## A pessoa deixa de existir para a sala neste instante; a conexão dela segue por conta de quem chamou.
func larga(i: int) -> void:
	if not _pares.erase(i): return
	_fila = _fila.filter(func(m: Array) -> bool: return m[1] != i); peer_disconnected.emit(i)

## Desliga e devolve a vaga em um instante. Não troque por peer_disconnect_now().
static func solta(q: ENetPacketPeer) -> void: q.set_timeout(PRAZO, PRAZO, PRAZO); q.peer_disconnect()

func _bateu(q: ENetPacketPeer, i: int) -> void:
	if fechando: q.peer_disconnect(); return
	if i < 2 or i > 0x7fffffff or _pares.has(i): solta(q); return
	q.set_meta("id", i); _pares[i] = q; peer_connected.emit(i)

func _poll() -> void:
	for k in POR_QUADRO:
		if not _viva: return
		var e: Array = host.service(0); var q: ENetPacketPeer = e[1]
		if e[0] == ENetConnection.EVENT_NONE or q == null: return
		var i: int = q.get_meta("id", 0); var dele: bool = _pares.get(i) == q
		match e[0]:
			ENetConnection.EVENT_CONNECT: _bateu(q, e[2])
			ENetConnection.EVENT_DISCONNECT: if dele: larga(i)
			ENetConnection.EVENT_RECEIVE:
				var f := q.get_packet_flags(); var b := q.get_packet()
				if dele and not b.is_empty(): _fila.append([b, i, e[3], REL if f & ENetPacketPeer.FLAG_RELIABLE else (LIVRE if f & ENetPacketPeer.FLAG_UNSEQUENCED else ORDEM)])

## Os canais 0 e 1 são do motor, para o que vai com e sem garantia; os do jogo começam no 2.
func _put_packet_script(b: PackedByteArray) -> Error:
	if not _viva: return ERR_UNCONFIGURED
	var c := _canal + 1 if _canal > 0 else int(_modo != REL)
	var f := ENetPacketPeer.FLAG_RELIABLE if _modo == REL else (ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT | (ENetPacketPeer.FLAG_UNSEQUENCED if _modo == LIVRE else 0))
	for i: int in ([_alvo] if _alvo > 0 else _pares.keys()):
		var q: ENetPacketPeer = _pares.get(i); if i != -_alvo and q and q.get_state() == ENetPacketPeer.STATE_CONNECTED: q.send(c, b, f)      # quem acabou de cair ainda pode estar na lista
	host.flush(); return OK

func _get_packet_script() -> PackedByteArray: return _fila.pop_front()[0] if _fila else PackedByteArray()
func _get_available_packet_count() -> int: return _fila.size()
func _get_packet_peer() -> int: return _fila[0][1] if _fila else 0
func _get_packet_channel() -> int: return maxi(_fila[0][2] - 1, 0) if _fila else 0
func _get_packet_mode() -> MultiplayerPeer.TransferMode: return _fila[0][3] if _fila else REL
func _get_max_packet_size() -> int: return 1 << 24
func _set_target_peer(i: int) -> void: _alvo = i
func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void: _modo = m
func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return _modo
func _set_transfer_channel(c: int) -> void: _canal = c
func _get_transfer_channel() -> int: return _canal
func _is_server() -> bool: return true
func _is_server_relay_supported() -> bool: return true
func _get_unique_id() -> int: return 1
func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return MultiplayerPeer.CONNECTION_CONNECTED if _viva else MultiplayerPeer.CONNECTION_DISCONNECTED

func _disconnect_peer(i: int, forca: bool) -> void:
	if not _pares.has(i): return
	_pares[i].peer_disconnect(); host.flush(); if forca: _pares.erase(i)

func _close() -> void:
	if not _viva: return
	_viva = false; for q: ENetPacketPeer in _pares.values(): if q.get_state() == ENetPacketPeer.STATE_CONNECTED: q.peer_disconnect_now()
	host.flush(); host.destroy(); _pares.clear(); _fila.clear()
