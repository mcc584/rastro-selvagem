extends Node
## Opções do jogador (user://opcoes.cfg), níveis gráficos e mapa de comandos.

signal changed

var arquivo := "user://opcoes.cfg"
const PRESETS := [
	{"name": "Baixo", "relevo": 70.0, "rico": false, "arvore": 45.0, "planta": 0.55, "relva": 24.0, "cartas": 1.7, "folhas": 0, "folhas_raio": 0.0, "sombra": 75.0, "atlas": 2048, "filtro": 2, "nuvem": 9, "ssao": false, "ssil": false, "reflexo": 0, "volfog": false, "pingos": 1500, "msaa": 0, "aa": 1, "aniso": 2, "pelo": 5},
	{"name": "Médio", "relevo": 100.0, "rico": true, "arvore": 70.0, "planta": 0.8, "relva": 42.0, "cartas": 2.8, "folhas": 5, "folhas_raio": 8.0, "sombra": 125.0, "atlas": 2048, "filtro": 2, "nuvem": 16, "ssao": false, "ssil": false, "reflexo": 1, "volfog": false, "pingos": 3000, "msaa": 0, "aa": 2, "aniso": 3, "pelo": 9},
	{"name": "Alto", "relevo": 130.0, "rico": true, "arvore": 95.0, "planta": 1.0, "relva": 66.0, "cartas": 4.0, "folhas": 9, "folhas_raio": 11.0, "sombra": 185.0, "atlas": 4096, "filtro": 3, "nuvem": 26, "ssao": true, "ssil": false, "reflexo": 1, "volfog": true, "pingos": 5000, "msaa": 0, "aa": 2, "aniso": 3, "pelo": 13},
	{"name": "Ultra", "relevo": 175.0, "rico": true, "arvore": 145.0, "planta": 1.3, "relva": 96.0, "cartas": 5.4, "folhas": 14, "folhas_raio": 15.0, "sombra": 270.0, "atlas": 8192, "filtro": 4, "nuvem": 40, "ssao": true, "ssil": true, "reflexo": 2, "volfog": true, "pingos": 9000, "msaa": 2, "aa": 2, "aniso": 4, "pelo": 16},
]
const SCALES := [1.0, 0.85, 0.75, 0.6]
const KEYS := ["nome", "quality", "scale", "fullscreen", "vsync", "fov", "sens", "invert", "vol", "vol_amb", "vol_mus", "dicas", "balanco", "last_addr", "last_map", "sangue", "limite", "auto", "teclas"]

var nome := ""
var quality := 1
var scale := 0
var fullscreen := true
var vsync := true
var fov := 62.0
var sens := 1.0
var invert := false
var vol := 0.85
var vol_amb := 0.9
var vol_mus := 0.45
var dicas := true
var balanco := true
var sangue := true
var limite := 0
var auto := true            # baixa a resolução interna quando o jogo fica lento
var last_addr := ""
var last_map := "serra"
var teclas := {}            # comando -> tecla escolhida pelo jogador (negativo é botão do mouse)

func _init() -> void: Partes.abrir()      # este é o primeiro script a rodar

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--perfil="): arquivo = "user://" + a.get_slice("=", 1).validate_filename() + "_opcoes.cfg"      # de teste: os que rodam juntos gravavam um por cima do outro
	var f := ConfigFile.new()
	if f.load(arquivo) == OK:
		for k: String in KEYS:
			var v: Variant = f.get_value("jogo", k, get(k))
			if typeof(v) == typeof(get(k)): set(k, v)
	elif DisplayServer.get_name() != "headless": quality = _guess()
	nome = nome.strip_edges().left(18)
	if nome == "": nome = "Caçador %d" % randi_range(10, 99)
	quality = clampi(quality, 0, PRESETS.size() - 1); scale = clampi(scale, 0, SCALES.size() - 1); fov = clampf(fov, 48.0, 90.0); sens = clampf(sens, 0.1, 4.0)
	if not last_map in ["serra", "pantanal", "savana"]: last_map = "serra"
	for a: Variant in teclas.keys(): if not a is String or not teclas[a] is int or int(teclas[a]) == 0 or a == "pausar" or _padrao(a) == 0: teclas.erase(a)
	if OS.get_cmdline_user_args().has("--teste"): auto = false
	_inputs(); apply()

## Primeira vez: qualidade pelo tipo e pela família da placa. O ajuste automático corrige o que sobrar.
func _guess() -> int:
	var n := RenderingServer.get_video_adapter_name().to_upper()
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			if n.contains("RX 5600") or n.contains("RX 5700"): return 2
			for q: String in ["GT 6", "GT 7", "GT 10", "MX1", "MX2", "MX3", "GTX 6", "GTX 7", "GTX 8", "R5 ", "R7 ", "R9 2", "RX 550"]: if n.contains(q): return 0
			for q: String in ["MX4", "MX5", "GTX 9", "GTX 105", "GTX 106", "GTX 16", "RTX 2050", "RTX 3050", "RX 4", "RX 56", "RX 57", "RX 58", "RX 59", "RX 64", "RX 65", "ARC(TM) A3"]: if n.contains(q): return 1
			return 2
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: return 0
	return 1

func preset() -> Dictionary: return PRESETS[quality]

func save() -> void:
	var f := ConfigFile.new()
	for k: String in KEYS: f.set_value("jogo", k, get(k))
	f.save(arquivo)

func apply() -> void:
	if DisplayServer.get_name() == "headless": changed.emit(); return
	var vp := get_viewport(); var p := preset()
	TexLeve.liga(quality == 0)
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][p.msaa]
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA][p.aa]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][p.aniso]
	vp.positional_shadow_atlas_size = 2048; vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1      # só a lanterna projeta sombra
	_escala()
	RenderingServer.directional_shadow_atlas_set_size(p.atlas, true); RenderingServer.directional_soft_shadow_filter_set_quality(p.filtro); Engine.max_fps = [0, 30, 60, 120, 144][clampi(limite, 0, 4)]
	if not OS.get_cmdline_user_args().has("--janela"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
		if DisplayServer.window_get_mode() != want: DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	changed.emit()

func _escala() -> void:
	var vp := get_viewport(); vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale > 0 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = SCALES[scale]

var _vt := 0.0
var _vn := 0
var _ruim := 0
var _espera := 8.0

## Conta os quadros durante a caçada. Com nove segundos seguidos abaixo do alvo, baixa um degrau e devolve true.
## Primeiro cai a resolução interna, depois a qualidade. Nunca sobe sozinha: subir é escolha do jogador, para a imagem não ficar indo e voltando.
func vigia(dt: float) -> bool:
	if not auto: return false
	if _espera > 0.0: _espera -= dt; return false
	_vt += dt; _vn += 1
	if _vt < 3.0: return false
	var q := _vn / _vt; _vt = 0.0; _vn = 0; _ruim = _ruim + 1 if q < (26.0 if limite == 1 else 42.0) else 0
	if _ruim < 3 or not _degrau(q): return false
	_ruim = 0; _espera = 6.0; save(); return true

func _degrau(q: float) -> bool:
	if quality > 0 and (scale >= 2 or q < 18.0): quality -= 1; scale = 0 if q < 18.0 else 1; apply(); return true
	if scale >= SCALES.size() - 1: return false
	scale += 1; _escala(); return true

const MAPA := [
	["frente", "Andar para a frente", KEY_W], ["tras", "Andar para trás", KEY_S], ["esquerda", "Andar para a esquerda", KEY_A], ["direita", "Andar para a direita", KEY_D],
	["correr", "Correr / prender a respiração", KEY_SHIFT], ["pular", "Pular", KEY_SPACE], ["agachar", "Agachar", KEY_C], ["deitar", "Deitar", KEY_Z],
	["atirar", "Atirar", -1], ["mirar", "Mirar", -2], ["recarregar", "Recarregar", KEY_R], ["zero_mais", "Zerar mais longe", KEY_PAGEUP], ["zero_menos", "Zerar mais perto", KEY_PAGEDOWN],
	["usar", "Usar / examinar", KEY_E], ["binoculo", "Binóculo", KEY_B], ["chamar", "Usar o chamariz", KEY_Q], ["troca_chamariz", "Trocar o chamariz", KEY_G], ["item", "Usar item", KEY_X], ["troca_item", "Trocar item", KEY_V],
	["lanterna", "Lanterna / farol", KEY_F], ["mapa", "Mapa", KEY_M], ["diario", "Diário", KEY_TAB], ["conversar", "Conversar", KEY_T], ["foto", "Modo foto", KEY_P], ["pausar", "Menu", KEY_ESCAPE],
	["arma1", "Arma 1", KEY_1], ["arma2", "Arma 2", KEY_2], ["arma3", "Arma 3", KEY_3], ["arma4", "Arma 4", KEY_4], ["guardar", "Guardar a arma", KEY_5], ["arma_mais", "Próxima arma / mais zoom", -4], ["arma_menos", "Arma anterior / menos zoom", -5]]

func _inputs() -> void:
	var pads := {"pular": JOY_BUTTON_A, "agachar": JOY_BUTTON_B, "usar": JOY_BUTTON_X, "recarregar": JOY_BUTTON_Y, "correr": JOY_BUTTON_LEFT_STICK, "binoculo": JOY_BUTTON_RIGHT_STICK, "chamar": JOY_BUTTON_LEFT_SHOULDER, "item": JOY_BUTTON_RIGHT_SHOULDER, "mapa": JOY_BUTTON_BACK, "pausar": JOY_BUTTON_START, "arma_mais": JOY_BUTTON_DPAD_RIGHT, "arma_menos": JOY_BUTTON_DPAD_LEFT, "lanterna": JOY_BUTTON_DPAD_UP, "deitar": JOY_BUTTON_DPAD_DOWN}
	var axes := {"frente": [JOY_AXIS_LEFT_Y, -1.0], "tras": [JOY_AXIS_LEFT_Y, 1.0], "esquerda": [JOY_AXIS_LEFT_X, -1.0], "direita": [JOY_AXIS_LEFT_X, 1.0], "atirar": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "mirar": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	for m: Array in MAPA:
		var a: String = m[0]
		if InputMap.has_action(a): continue
		InputMap.add_action(a, 0.2); _aponta(a)
		if pads.has(a): var b := InputEventJoypadButton.new(); b.button_index = pads[a]; b.device = -1; InputMap.action_add_event(a, b)
		if axes.has(a): var x := InputEventJoypadMotion.new(); x.axis = axes[a][0]; x.axis_value = axes[a][1]; x.device = -1; InputMap.action_add_event(a, x)

static func _padrao(a: String) -> int:
	for m: Array in MAPA: if m[0] == a: return m[2]
	return 0

func codigo(a: String) -> int: return int(teclas.get(a, _padrao(a)))

## Refaz a tecla ou o botão do mouse de um comando; o controle de Xbox fica como está.
func _aponta(a: String) -> void:
	for e: InputEvent in InputMap.action_get_events(a): if e is InputEventKey or e is InputEventMouseButton: InputMap.action_erase_event(a, e)
	var c := codigo(a); var l := [c]
	if a == "agachar" and c == KEY_C and not MAPA.any(func(m: Array) -> bool: return codigo(m[0]) == KEY_CTRL): l.append(KEY_CTRL)
	for k: int in l:
		if k < 0: var b := InputEventMouseButton.new(); b.button_index = (-k) as MouseButton; b.device = -1; InputMap.action_add_event(a, b)
		else: var e := InputEventKey.new(); e.physical_keycode = k as Key; e.device = -1; InputMap.action_add_event(a, e)

## Troca a tecla de um comando. Se ela já era de outro comando, os dois trocam de lugar; devolve o nome do outro.
func trocar(a: String, c: int) -> String:
	var velho := codigo(a); var outro := ""
	if a == "pausar" or c == 0 or c == KEY_ESCAPE or c == velho: return ""
	for m: Array in MAPA: if m[0] != a and codigo(m[0]) == c: outro = m[0]
	teclas[a] = c; _aponta(a)
	if outro != "": teclas[outro] = velho; _aponta(outro)
	_aponta("agachar"); save()
	for m: Array in MAPA: if m[0] == outro: return m[1]
	return ""

func teclas_padrao() -> void:
	teclas = {}; for m: Array in MAPA: _aponta(m[0])
	save()

## Nome curto da tecla de um comando, para as dicas na tela.
func tecla(a: String) -> String:
	var c := codigo(a); if c == 0: return "?"
	if c < 0: return {-1: "Botão esquerdo", -2: "Botão direito", -3: "Botão do meio", -4: "Roda ↑", -5: "Roda ↓", -8: "Lateral 1", -9: "Lateral 2"}.get(c, "Botão %d" % -c)
	var s := OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(c as Key) if DisplayServer.get_name() != "headless" else c as Key); return {"Escape": "Esc", "Space": "Espaço", "PageUp": "PgUp", "PageDown": "PgDn", "Up": "↑", "Down": "↓", "Left": "←", "Right": "→", "Enter": "Enter", "Backspace": "Apagar", "Delete": "Del", "Kp Enter": "Enter num."}.get(s, s if s != "" else OS.get_keycode_string(c as Key))
