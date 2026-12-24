class_name Telas
extends CanvasLayer
## Menus: início, mapas, amigos, pausa, mapa, diário, posto, colheita, opções e ajuda.

signal comecar(cfg: Dictionary)           # {bioma, hora, clima, semente, sala}
signal terminar
signal sair
const HORAS := [["Continuar de onde parei", -1.0, "relogio"], ["Amanhecer", 5.6, "sol"], ["Manhã", 8.5, "sol"], ["Fim da tarde", 16.5, "sol"], ["Noite", 21.0, "lua"]]
var jogo: Jogo
var aberta := ""
var args := {}
var fechou := -10                          # quadro em que a última tela fechou
var raiz: Control
var fundo: ColorRect
var capa: Control
var corpo: Control
var sel := {}                              # escolhas lembradas (abas, itens)
var _pilha: Array = []
var _nota: Label
var _nota_t := 0.0
var _foto: Control
var _barra: ColorRect
var _txt_carga: Label
var _capas: Array[TextureRect] = []
var _capa_i := 0
var _capa_t := 0.0
var _vai := {"bioma": "serra", "sala": false}

func _ready() -> void:
	layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS; raiz = Control.new(); UiKit.cheio(raiz); raiz.theme = UiKit.tema(); raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(raiz)
	capa = Control.new(); UiKit.cheio(capa); capa.clip_contents = true; capa.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(capa)
	for i in 2:
		var t := TextureRect.new(); UiKit.cheio(t); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.modulate.a = 0.0; capa.add_child(t); _capas.append(t)
	var som := TextureRect.new(); UiKit.cheio(som); var g := GradientTexture2D.new(); g.gradient = Gradient.new(); g.gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0]); g.gradient.colors = PackedColorArray([Color(0.02, 0.025, 0.018, 0.86), Color(0.02, 0.025, 0.018, 0.34), Color(0.02, 0.025, 0.018, 0.10)]); som.texture = g; som.mouse_filter = Control.MOUSE_FILTER_IGNORE; som.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; capa.add_child(som)
	fundo = ColorRect.new(); UiKit.cheio(fundo); var m := ShaderMaterial.new(); m.shader = load("res://shaders/fundo.gdshader"); fundo.material = m; fundo.visible = false; raiz.add_child(fundo)
	corpo = Control.new(); UiKit.cheio(corpo); corpo.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(corpo)
	_foto = _barra_foto(); _foto.visible = false; raiz.add_child(_foto)
	_nota = UiKit.rotulo("", 22, UiKit.PAPEL, UiKit.F_S); _nota.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _nota.offset_top = -64; _nota.offset_bottom = -30; _nota.grow_horizontal = Control.GROW_DIRECTION_BOTH; _nota.add_theme_constant_override("outline_size", 6); _nota.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6)); raiz.add_child(_nota)
	Rede.mudou.connect(func() -> void: if aberta in ["amigos", "pausa", "sala"]: atualizar())

# ------------------------------------------------------------------ abrir, fechar e voltar
func abrir(n: String, a := {}) -> void:
	if n == "colheita" and aberta != "" and jogo: return
	if aberta != "" and aberta != n: _pilha.append([aberta, args])
	_mostra(n, a)

func _mostra(n: String, a: Dictionary) -> void:
	aberta = n; args = a; atualizar(); _estado()

func atualizar() -> void:
	UiKit.limpar(corpo); var c: Control
	match aberta:
		"inicio": c = _inicio()
		"mapas": c = _mapas()
		"amigos": c = _amigos()
		"carregando": c = _carregando()
		"pausa": c = _pausa()
		"opcoes": c = _opcoes()
		"ajuda": c = _ajuda()
		"comandos": c = _comandos()
		"creditos": c = _creditos()
		"mensagem": c = _mensagem()
		"mapa": c = TelaMapa.nova(self)
		"diario": c = TelaDiario.nova(self)
		"posto": c = TelaPosto.nova(self)
		"descanso": c = _descanso()
		"trofeu": c = _trofeu()
		"colheita": c = TelaColheita.nova(self)
	if c: corpo.add_child(c)

func voltar() -> void:
	_espera = ""
	if aberta in ["inicio", "carregando", ""]: return
	if not _pilha.is_empty(): var q: Array = _pilha.pop_back(); _mostra(q[0], q[1])
	elif jogo: fechar()
	else: _mostra("inicio", {})

func fechar() -> void:
	aberta = ""; args = {}; _pilha.clear(); UiKit.limpar(corpo); fechou = Engine.get_process_frames(); _estado()

func _estado() -> void:
	var em := jogo != null and jogo.pronto; fundo.visible = em and aberta != ""; capa.visible = not em; get_tree().paused = em and aberta != "" and not Rede.online
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if em and aberta == "" else Input.MOUSE_MODE_VISIBLE
	if jogo and jogo.hud: jogo.hud.raiz.visible = aberta == ""
	Som.abafar(em and aberta != "")

func _input(e: InputEvent) -> void:
	if aberta == "" or not e.is_pressed() or e.is_echo(): return
	if _espera != "": _nova_tecla(e); return
	var foco := get_viewport().gui_get_focus_owner()
	if foco is LineEdit and not e.is_action("pausar"): return
	if e.is_action("pausar") or (jogo and (e.is_action("mapa") and aberta == "mapa" or e.is_action("diario") and aberta == "diario")) or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_XBUTTON1): voltar(); get_viewport().set_input_as_handled()

func _notification(q: int) -> void: if q == NOTIFICATION_APPLICATION_FOCUS_OUT and jogo and is_instance_valid(jogo) and jogo.livre and not Rede.online and not OS.get_cmdline_user_args().has("--teste"): abrir("pausa")

func _process(dt: float) -> void:
	if _nota_t > 0.0: _nota_t -= dt; _nota.modulate.a = clampf(_nota_t * 2.0, 0.0, 1.0); if _nota_t <= 0.0: _nota.text = ""
	if capa.visible: _anima_capa(dt)

func nota(s: String) -> void: _nota.text = s; _nota_t = 4.5

func _anima_capa(dt: float) -> void:
	_capa_t += dt; var l: Array = Textos.MAPAS.keys() if aberta in ["inicio", "ajuda", "comandos", "creditos", "opcoes", "amigos", "diario", "mensagem"] else [_vai.bioma]
	if _capa_t > 11.0 or _capas[0].texture == null or _capas[_capa_i].get_meta("b", "") not in l:
		_capa_t = 0.0; var at := str(_capas[_capa_i].get_meta("b", "")); _capa_i = 1 - _capa_i; var n: String = l[(l.find(at) + 1) % l.size()] if at != "" else (Cfg.last_map if Cfg.last_map in l else l[0]); _capas[_capa_i].texture = UiKit.imagem("capa_%s.jpg" % n); _capas[_capa_i].set_meta("b", n); _capas[_capa_i].set_meta("t", 0.0)
	for i in 2:
		var c := _capas[i]; c.modulate.a = move_toward(c.modulate.a, 1.0 if i == _capa_i else 0.0, dt * 0.8); var t := float(c.get_meta("t", 0.0)) + dt; c.set_meta("t", t); c.pivot_offset = c.size * Vector2(0.62, 0.45); c.scale = Vector2.ONE * (1.03 + t * 0.0035)
	capa.move_child(_capas[_capa_i], 1)

# ------------------------------------------------------------------ peças comuns
## Cabeçalho com título, abas e fechar. Devolve a caixa onde entra o conteúdo.
func moldura(titulo: String, sub := "", abas := [], atual := "", cb := Callable()) -> Array:
	var r := MarginContainer.new(); UiKit.cheio(r)
	for k: Array in [["left", 64], ["right", 64], ["top", 40], ["bottom", 40]]: r.add_theme_constant_override("margin_" + k[0], k[1])
	var v := UiKit.caixa_v(16); r.add_child(v); var h := UiKit.caixa_h(22); v.add_child(h); var tv := UiKit.caixa_v(-6); tv.add_child(UiKit.rotulo(titulo, 46, UiKit.PAPEL, UiKit.F_B)); if sub != "": tv.add_child(UiKit.rotulo(sub, 21, UiKit.FRACO))
	h.add_child(tv); var esp := Control.new(); esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(esp); h.add_child(bolso())
	var x := UiKit.botao("Voltar" if not _pilha.is_empty() or not jogo else "Fechar", voltar, false, "x"); x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(x)
	if not abas.is_empty():
		var ab := UiKit.caixa_h(6); v.add_child(ab)
		for q: Array in abas:
			var b := UiKit.botao(q[1], func() -> void: cb.call(q[0]), false, q[2] if q.size() > 2 else ""); b.toggle_mode = true; b.set_pressed_no_signal(q[0] == atual); ab.add_child(b)
			if q.size() > 3 and str(q[3]) != "": b.text += "  " + str(q[3])
	var c := UiKit.caixa_v(12); c.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(c); return [r, c]

## Dinheiro, nível e barra de experiência.
func bolso() -> Control:
	var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var d: Dictionary = Perfil.d; var g := UiKit.caixa_h(7); g.add_child(UiKit.icone("dinheiro", 26, UiKit.MUSGO)); g.add_child(UiKit.rotulo(Perfil.reais(d.dinheiro), 30, UiKit.PAPEL, UiKit.F_B)); h.add_child(g); var v := UiKit.caixa_v(3); v.alignment = BoxContainer.ALIGNMENT_CENTER; var t := UiKit.caixa_h(8); t.add_child(UiKit.rotulo("Nível %d" % int(d.nivel), 21, UiKit.PAPEL, UiKit.F_S)); if int(d.pontos) > 0: t.add_child(UiKit.rotulo("%d ponto%s" % [int(d.pontos), "" if int(d.pontos) == 1 else "s"], 19, UiKit.LARANJA, UiKit.F_S))
	v.add_child(t); v.add_child(UiKit.barra(float(d.xp) / Perfil.xp_nivel(int(d.nivel)) if int(d.nivel) < Perfil.NIVEL_MAX else 1.0, 170, UiKit.LARANJA, 6)); h.add_child(v); return h

func _coluna(titulo: String, larg := 470) -> Array:
	var r := Control.new(); UiKit.cheio(r); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; var v := UiKit.caixa_v(9); v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); v.offset_left = 88; v.offset_right = 88 + larg; v.offset_top = 60; v.offset_bottom = -60; v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v); if titulo != "": v.add_child(UiKit.rotulo(titulo, 50, UiKit.PAPEL, UiKit.F_B))
	return [r, v]

static func espaco(h := 10) -> Control: var c := Control.new(); c.custom_minimum_size.y = h; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func cresce() -> Control: var c := Control.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c

static func medalha(m: int, tam := 30) -> Control:
	var i := UiKit.icone("medalha" if m < 5 else "estrela", tam, Species.MEDAL_COR[m]); if m == 0: i.modulate.a = 0.35
	return i

# ------------------------------------------------------------------ início
func _titulo() -> Control:
	var h := UiKit.caixa_h(20); var i := UiKit.icone("pata", 104, UiKit.LARANJA); i.rotation = 0.12; h.add_child(i); var v := UiKit.caixa_v(-26); v.add_child(UiKit.rotulo("RASTRO", 92, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.rotulo("SELVAGEM", 92, UiKit.PAPEL, UiKit.F_B)); h.add_child(v); return h

func _inicio() -> Control:
	var q := _coluna(""); var v: VBoxContainer = q[1]; v.add_child(_titulo()); v.add_child(espaco(22)); var b: String = Cfg.last_map; var m := Perfil.mapa(b); var novo := int(Perfil.d.stats.abates) == 0 and float(Perfil.d.stats.tempo) < 60.0
	var c := UiKit.botao("Começar a caçar" if novo else "Continuar " + str(Textos.MAPAS[b].na), func() -> void: comecar.emit({"bioma": b, "hora": float(m.hora), "clima": str(m.clima), "sala": false}), true, "play"); v.add_child(c); var h := Contratos.atual(b); v.add_child(UiKit.rotulo("%s, %s%s" % [Jogo.hm(snappedf(float(m.hora), 0.25)), str(Ceu.TIPOS[str(m.clima)].nome).to_lower(), "" if h.is_empty() else ". Missão: " + str(h.t)], 19, UiKit.FRACO)); v.add_child(espaco(6))
	for k: Array in [["Escolher o mapa", "mapa", func() -> void: _vai.sala = false; abrir("mapas")], ["Caçar com amigos", "jogadores", func() -> void: abrir("amigos")], ["Diário do caçador", "livro", func() -> void: abrir("diario")], ["Opções", "opcoes", func() -> void: abrir("opcoes")], ["Como jogar", "ajuda", func() -> void: abrir("ajuda")], ["Créditos", "estrela", func() -> void: abrir("creditos")], ["Sair", "sair", func() -> void: sair.emit()]]:
		var bt := UiKit.botao(k[0], k[2], false, k[1]); bt.alignment = HORIZONTAL_ALIGNMENT_LEFT; v.add_child(bt)
	UiKit.foca(c); var r: Control = q[0]; var d := UiKit.painel(Color(UiKit.TINTA, 0.72), 18); d.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); d.grow_horizontal = Control.GROW_DIRECTION_BEGIN; d.grow_vertical = Control.GROW_DIRECTION_BEGIN; d.offset_right = -60; d.offset_bottom = -56; var w := UiKit.caixa_v(6); w.add_child(UiKit.rotulo(Cfg.nome, 28, UiKit.PAPEL, UiKit.F_B)); w.add_child(bolso()); var s: Dictionary = Perfil.d.stats; w.add_child(UiKit.rotulo("%d abates, %d espécies, tiro mais longo %d m" % [int(s.abates), _especies(), int(s.maior)], 19, UiKit.FRACO)); w.add_child(UiKit.rotulo("Versão %s" % ProjectSettings.get_setting("application/config/version"), 16, UiKit.FRACO)); d.add_child(w); r.add_child(d); return r

static func _especies() -> int:
	var n := 0
	for k: String in Perfil.d.diario: if int(Perfil.d.diario[k].abates) > 0: n += 1
	return n

# ------------------------------------------------------------------ escolha do mapa
func _mapas() -> Control:
	var q := moldura("Onde caçar?" if not _vai.sala else "Onde a turma vai caçar?", "Cada mapa guarda os seus postos, missões e zonas."); var v: VBoxContainer = q[1]; var h := UiKit.caixa_h(16); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for b: String in Textos.MAPAS: h.add_child(_cartao_mapa(b))
	var b: String = _vai.bioma; var m := Perfil.mapa(b); var l := UiKit.caixa_h(8); l.add_child(UiKit.rotulo("Chegar em", 21, UiKit.FRACO)); var hi := int(sel.get("hora", 0))
	for i in HORAS.size():
		var t: String = HORAS[i][0] if i > 0 else "Onde parei (%s)" % Jogo.hm(snappedf(float(m.hora), 0.25)); var bt := UiKit.botao(t, func() -> void: sel.hora = i; atualizar(), false, HORAS[i][2]); bt.toggle_mode = true; bt.set_pressed_no_signal(i == hi); l.add_child(bt)
	l.add_child(cresce()); var ir := UiKit.botao("Abrir a sala " + str(Textos.MAPAS[b].na) if _vai.sala else "Caçar " + str(Textos.MAPAS[b].na), func() -> void: comecar.emit({"bioma": b, "hora": float(m.hora) if hi == 0 else float(HORAS[hi][1]), "clima": str(m.clima) if hi == 0 else "", "sala": _vai.sala}), true, "play"); l.add_child(ir); v.add_child(l); UiKit.foca(ir); return q[0]

func _cartao_mapa(b: String) -> Control:
	var t: Dictionary = Textos.MAPAS[b]; var esc: bool = _vai.bioma == b; var p := UiKit.painel(Color(UiKit.TINTA, 0.86), 0, 6, UiKit.LARANJA if esc else UiKit.LINHA); (p.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3 if esc else 1); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_STOP; p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _vai.bioma != b: Som.tocar("botao", -10.0); _vai.bioma = b; atualizar.call_deferred())
	var v := UiKit.caixa_v(8); p.add_child(v); var im := UiKit.figura(UiKit.imagem("capa_%s.jpg" % b), Vector2(0, 236), Color.WHITE, true); im.clip_contents = true; v.add_child(im); var mg := MarginContainer.new(); for k in ["left", "right", "bottom"]: mg.add_theme_constant_override("margin_" + k, 20)
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(mg); var w := UiKit.caixa_v(7); mg.add_child(w); w.add_child(UiKit.rotulo(t.nome, 36, UiKit.PAPEL, UiKit.F_B)); w.add_child(UiKit.rotulo(t.sub, 20, t.cor, UiKit.F_S)); w.add_child(UiKit.texto(t.txt, 17)); var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 4); w.add_child(g)
	for sp: String in Contratos.FAUNA[b]:
		var im2 := UiKit.imagem("bichos/%s.png" % sp); var cx := UiKit.figura(im2, Vector2(74, 50)); if not Perfil.d.diario.has(sp): cx.material = UiKit.silhueta()
		cx.tooltip_text = Species.D[sp].nome; cx.mouse_filter = Control.MOUSE_FILTER_PASS; g.add_child(cx)
	var m := Perfil.mapa(b); w.add_child(UiKit.rotulo("%d de 6 postos, %d de %d missões, %d zonas" % [m.postos.size(), int(m.fase), Contratos.HIST[b].size(), _zonas(m)], 19, UiKit.FRACO))
	for c: Node in p.find_children("*", "Control", true, false): if not (c is TextureRect and (c as Control).tooltip_text != ""): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func _zonas(m: Dictionary) -> int:
	var n := 0; for sp: String in m.zonas: n += m.zonas[sp].size()
	return n

# ------------------------------------------------------------------ amigos
func _amigos() -> Control:
	Rede.procurar(true); var q := moldura("Caçar com amigos", "Até 8 pessoas no mesmo mapa, com os mesmos bichos, clima e veículos."); var v: VBoxContainer = q[1]; var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var a := UiKit.painel(); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); var av := UiKit.caixa_v(12); a.add_child(av); av.add_child(UiKit.rotulo("Seu nome", 21, UiKit.FRACO)); var nm := LineEdit.new(); nm.text = Cfg.nome; nm.max_length = 18; nm.text_changed.connect(func(s: String) -> void: if s.strip_edges() != "": Cfg.nome = s.strip_edges(); Cfg.save()); av.add_child(nm); av.add_child(espaco(6)); av.add_child(UiKit.rotulo("Abrir uma sala", 32, UiKit.PAPEL, UiKit.F_B)); av.add_child(UiKit.texto("Você escolhe o mapa e recebe um código para passar aos amigos. Eles entram quando quiserem, e a caçada continua enquanto você estiver jogando.")); av.add_child(UiKit.botao("Escolher o mapa e abrir", func() -> void: _vai.sala = true; Rede.procurar(false); abrir("mapas"), true, "rede"))
	av.add_child(espaco(6)); av.add_child(UiKit.texto("Pela internet, o jogo tenta abrir a porta 24690 (UDP) do seu roteador sozinho. Se o código não funcionar, liberem essa porta no roteador ou usem um programa de rede virtual, como Radmin VPN, ZeroTier ou Tailscale, e entrem pelo IP que ele mostrar.", 16, UiKit.FRACO))
	var b := UiKit.painel(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); var bv := UiKit.caixa_v(12); b.add_child(bv); bv.add_child(UiKit.rotulo("Entrar em uma sala", 32, UiKit.PAPEL, UiKit.F_B)); var le := LineEdit.new(); le.placeholder_text = "Código (ABCDE-FGHJK) ou IP"; le.text = Cfg.last_addr; le.max_length = 40; bv.add_child(le); var ir := func(s: String) -> void:
		Cfg.last_addr = s.strip_edges(); Cfg.save(); var er := Rede.entrar(s)
		if er != "": nota(er)
		else: nota("Conectando...")
	le.text_submitted.connect(ir); bv.add_child(UiKit.botao("Entrar", func() -> void: ir.call(le.text), true, "play")); bv.add_child(espaco(4)); bv.add_child(UiKit.rotulo("Salas na sua rede", 24, UiKit.PAPEL, UiKit.F_S))
	if Rede.lan.is_empty(): bv.add_child(UiKit.texto("Nenhuma por enquanto. Salas abertas na mesma rede aparecem aqui sozinhas.", 17, UiKit.FRACO))
	for ip: String in Rede.lan: var s: Dictionary = Rede.lan[ip]; bv.add_child(UiKit.botao("%s, %s, %d caçador%s" % [s.nome, Textos.MAPAS.get(s.mapa, {"na": "mapa desconhecido"}).na, s.n, "" if s.n == 1 else "es"], func() -> void: ir.call(ip), false, "jogadores"))
	return q[0]

## Cartão com o código da sala e quem está dentro.
func _sala() -> Control:
	var v := UiKit.caixa_v(8)
	if not Rede.online: v.add_child(UiKit.botao("Abrir para os amigos", func() -> void: _abre_sala(), false, "rede")); return v
	v.add_child(UiKit.rotulo("Caçando com amigos", 28, UiKit.PAPEL, UiKit.F_B))
	if Rede.sou_chefe():
		var cods := []
		if Rede.upnp == "ok": cods.append(["Código para a internet", Rede.codigo(Rede.ip_fora)])
		var loc := Rede.ips_locais(); if not loc.is_empty(): cods.append(["Código para a mesma rede", Rede.codigo(loc[0])])
		for c: Array in cods: var h := UiKit.caixa_h(10); h.add_child(UiKit.rotulo(c[0], 20, UiKit.FRACO)); h.add_child(cresce()); h.add_child(UiKit.rotulo(c[1], 28, UiKit.LARANJA, UiKit.F_B)); h.add_child(UiKit.botao("Copiar", func() -> void: DisplayServer.clipboard_set(c[1]); nota("Código copiado"))); v.add_child(h)
		v.add_child(UiKit.texto({"abrindo": "Tentando abrir a porta do roteador...", "ok": "Porta aberta no roteador. O código da internet deve funcionar.", "falhou": "O roteador não abriu a porta sozinho. Para jogar pela internet, libere a porta 24690 UDP nele ou use Radmin VPN, ZeroTier ou Tailscale.", "cgnat": "Seu provedor usa endereço compartilhado e não aceita conexões de fora. Pela internet, use Radmin VPN, ZeroTier ou Tailscale."}.get(Rede.upnp, ""), 16, UiKit.FRACO))
	for i: int in Rede.jogadores: var p: Dictionary = Rede.jogadores[i]; var h := UiKit.caixa_h(8); h.add_child(UiKit.icone("voce" if i == Rede.id() else "jogadores", 20, UiKit.AZUL)); h.add_child(UiKit.rotulo(p.nome, 22)); h.add_child(UiKit.rotulo("nível %d%s" % [int(p.nivel), ", anfitrião" if i == 1 else ""], 19, UiKit.FRACO)); v.add_child(h)
	return v

func _abre_sala() -> void:
	var er := Rede.hospedar(jogo.bioma, jogo.semente); if er != "": nota(er)
	_estado(); atualizar()

# ------------------------------------------------------------------ carregando e pausa
func carregar(b: String) -> void: _vai.bioma = b; _pilha.clear(); aberta = "carregando"; args = {}; atualizar(); capa.visible = true; fundo.visible = false; Rede.procurar(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _carregando() -> Control:
	var r := Control.new(); UiKit.cheio(r); var v := UiKit.caixa_v(6); v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); v.offset_left = 88; v.offset_right = -88; v.offset_top = -270; v.offset_bottom = -70; v.alignment = BoxContainer.ALIGNMENT_END; r.add_child(v); v.add_child(UiKit.rotulo(Textos.MAPAS[_vai.bioma].nome, 66, UiKit.PAPEL, UiKit.F_B)); var d: String = Textos.teclas(Textos.DICAS[randi() % Textos.DICAS.size()]); v.add_child(UiKit.texto(d, 21, UiKit.PAPEL)); v.add_child(espaco(14)); var f := ColorRect.new(); f.color = Color(UiKit.PAPEL, 0.18); f.custom_minimum_size.y = 5; v.add_child(f); _barra = ColorRect.new(); _barra.color = UiKit.LARANJA; _barra.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _barra.anchor_right = 0.0; f.add_child(_barra); _txt_carga = UiKit.rotulo("", 20, UiKit.FRACO); v.add_child(_txt_carga); return r

func progresso(t: float, s: String) -> void: if aberta == "carregando" and is_instance_valid(_barra): _barra.anchor_right = t; _txt_carga.text = s

func _pausa() -> Control:
	var q := _coluna("Pausa" if not Rede.online else "Menu", 400); var v: VBoxContainer = q[1]; var c := UiKit.botao("Continuar", fechar, true, "play"); v.add_child(c); UiKit.foca(c)
	for k: Array in [["Mapa", "mapa", func() -> void: abrir("mapa")], ["Diário", "livro", func() -> void: abrir("diario")], ["Opções", "opcoes", func() -> void: abrir("opcoes")], ["Como jogar", "ajuda", func() -> void: abrir("ajuda")], ["Salvar e voltar ao início", "casa", func() -> void: terminar.emit()], ["Salvar e fechar o jogo", "sair", func() -> void: sair.emit()]]: var b := UiKit.botao(k[0], k[2], false, k[1]); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; v.add_child(b)
	var p := UiKit.painel(Color(UiKit.TINTA, 0.80), 22); p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); p.offset_left = -640; p.offset_right = -88; p.grow_vertical = Control.GROW_DIRECTION_BOTH; (q[0] as Control).add_child(p); var w := UiKit.caixa_v(10); p.add_child(w); w.add_child(UiKit.rotulo(Textos.MAPAS[jogo.bioma].nome, 36, UiKit.PAPEL, UiKit.F_B)); w.add_child(UiKit.rotulo("%s, %s, vento de %s" % [Jogo.hm(snappedf(jogo.ceu.hora, 0.25)), str(Ceu.TIPOS[jogo.ceu.clima].nome).to_lower(), _vento_de()], 21, UiKit.FRACO)); w.add_child(bolso()); var h := Contratos.atual(jogo.bioma); if not h.is_empty(): w.add_child(UiKit.rotulo("Missão: " + str(h.t), 24, UiKit.LARANJA, UiKit.F_S)); w.add_child(UiKit.texto(Contratos.andamento(jogo.bioma), 18))
	w.add_child(espaco(4)); w.add_child(_sala()); return q[0]

func _vento_de() -> String: var x := jogo.ceu.vento(); return Rastro.rumo(atan2(-x.x, -x.y))

func _mensagem() -> Control:
	var q := _coluna(str(args.get("t", "Aviso")), 640); var v: VBoxContainer = q[1]; v.add_child(UiKit.texto(str(args.get("x", "")), 20)); v.add_child(espaco(10)); var b := UiKit.botao("Voltar", func() -> void:
		if jogo: voltar(); return
		_pilha.clear(); _mostra("inicio", {}), true); v.add_child(b); UiKit.foca(b); return q[0]

# ------------------------------------------------------------------ descanso e troféu
## Peça de descanso, usada na barraca e nos postos.
func bloco_descanso(onde: Dictionary) -> Control:
	var v := UiKit.caixa_v(12); v.add_child(UiKit.rotulo("Dormir até", 28, UiKit.PAPEL, UiKit.F_B)); var h := float(sel.get("dorme", 6.0)); var l := UiKit.rotulo(Jogo.hm(h), 58, UiKit.LARANJA, UiKit.F_B); v.add_child(l); var s := HSlider.new(); s.min_value = 0; s.max_value = 23.5; s.step = 0.5; s.value = h; s.custom_minimum_size = Vector2(420, 26); s.value_changed.connect(func(x: float) -> void: sel.dorme = x; l.text = Jogo.hm(x)); v.add_child(s); var g := UiKit.caixa_h(8)
	for q: Array in [["Amanhecer", 5.5], ["Manhã", 8.0], ["Tarde", 15.5], ["Entardecer", 17.5], ["Noite", 21.0]]: g.add_child(UiKit.botao(q[0], func() -> void: s.value = q[1]))
	v.add_child(g); v.add_child(UiKit.texto("Agora são %s. Dormir recupera a saúde, muda o clima e os bichos seguem a rotina deles." % Jogo.hm(snappedf(jogo.ceu.hora, 0.25)), 17, UiKit.FRACO)); var b := UiKit.botao("Dormir", func() -> void: jogo.descansar(float(sel.get("dorme", 6.0)), onde), true, "cama"); b.disabled = not jogo.chefe; v.add_child(b); if not jogo.chefe: v.add_child(UiKit.texto("Em grupo, quem abriu a sala decide a hora de dormir.", 17, UiKit.OURO))
	return v

func _descanso() -> Control:
	var q := moldura("Barraca", "Descanso e ponto de viagem"); var h := UiKit.caixa_h(18); (q[1] as Control).add_child(h); var a := UiKit.painel(); a.add_child(bloco_descanso(args.b)); h.add_child(a); var b := UiKit.painel(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(bloco_viagem("")); h.add_child(b); return q[0]

## Lista de lugares para viajar.
func bloco_viagem(aqui: String) -> Control:
	var v := UiKit.caixa_v(8); v.add_child(UiKit.rotulo("Viajar", 28, UiKit.PAPEL, UiKit.F_B)); var m := Perfil.mapa(jogo.bioma); var n := 0
	for s: Dictionary in jogo.lugares.sites:
		if not s.n in m.postos or s.n == aqui: continue
		n += 1; v.add_child(UiKit.botao("%s, %s" % [s.nome, km((s.p as Vector3).distance_to(jogo.eu.global_position))], func() -> void: jogo.viajar(s.nasce, s.nome, s.n), false, "casa"))
	for i in jogo.lugares.barracas.size(): var b: Dictionary = jogo.lugares.barracas[i]; if (b.p as Vector3).distance_to(jogo.eu.global_position) > 20.0: n += 1; v.add_child(UiKit.botao("Barraca %d, %s" % [i + 1, km((b.p as Vector3).distance_to(jogo.eu.global_position))], func() -> void: jogo.viajar(b.nasce, "Barraca"), false, "tenda"))
	if n == 0: v.add_child(UiKit.texto("Nenhum outro lugar descoberto ainda. Os postos aparecem no mapa como casas com interrogação.", 17, UiKit.FRACO))
	return v

static func km(d: float) -> String: return "%d m" % roundi(d) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")

func _trofeu() -> Control:
	var k := int(args.k); if k >= Perfil.d.trofeus.size(): return _mensagem()
	var r: Dictionary = Perfil.d.trofeus[k]; var q := moldura(Species.nome(r), "Salão de troféus"); var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; (q[1] as Control).add_child(h); var p := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_stretch_ratio = 1.6; p.add_child(Vitrine.new().bicho(r, "alert")); h.add_child(p); var d := UiKit.painel(); d.custom_minimum_size.x = 430; h.add_child(d); var v := UiKit.caixa_v(9); d.add_child(v); v.add_child(TelaColheita.selo(r, int(r.med))); for l: Array in [["Peso", TelaColheita.kg(r.peso)], ["Pontuação", TelaColheita.num(r.score)], ["Distância do tiro", "%d m" % roundi(float(r.dist))], ["Munição", Armas.MUN[r.arma].nome if Armas.MUN.has(r.get("arma", "")) else "Desconhecida"], ["Lugar", Textos.MAPAS[r.bioma].nome], ["Hora", Jogo.hm(snappedf(float(r.hora), 0.25))]]: v.add_child(TelaColheita.par(l[0], l[1]))
	v.add_child(cresce()); var val := int(float(r.valor) * 0.6); v.add_child(UiKit.botao("Vender por %s e liberar a vaga" % Perfil.reais(val), func() -> void: Perfil.d.trofeus.remove_at(k); Perfil.ganhar(val); jogo.lugares.arrumar_trofeus(); voltar(), false, "dinheiro")); return q[0]

# ------------------------------------------------------------------ opções
func _opcoes() -> Control:
	var q := moldura("Opções"); var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; (q[1] as Control).add_child(h); var ap := func() -> void: Cfg.save(); Cfg.apply()
	var a := UiKit.painel(); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); var v := UiKit.caixa_v(11); a.add_child(v); v.add_child(UiKit.rotulo("Imagem", 30, UiKit.PAPEL, UiKit.F_B)); var nomes := []; for p: Dictionary in Cfg.PRESETS: nomes.append(p.name)
	v.add_child(UiKit.linha("Qualidade gráfica", UiKit.escolha(nomes, Cfg.quality, func(i: int) -> void: Cfg.quality = i; ap.call()))); v.add_child(UiKit.linha("Resolução interna", UiKit.escolha(["100%", "85%", "75%", "60%"], Cfg.scale, func(i: int) -> void: Cfg.scale = i; ap.call()))); v.add_child(UiKit.linha("Ajustar sozinho se ficar lento", _liga("auto", ap))); v.add_child(UiKit.linha("Tela cheia", _liga("fullscreen", ap))); v.add_child(UiKit.linha("Sincronizar com o monitor", _liga("vsync", ap))); v.add_child(UiKit.linha("Limite de quadros", UiKit.escolha(["Sem limite", "30", "60", "120", "144"], Cfg.limite, func(i: int) -> void: Cfg.limite = i; ap.call()))); v.add_child(UiKit.linha("Campo de visão", _desliza("fov", 48, 90, 1, "%d°", ap))); v.add_child(UiKit.texto("O ajuste automático baixa a resolução interna e depois a qualidade quando o jogo passa alguns segundos lento. As mudanças valem na hora; o pelo dos bichos muda nos que aparecerem depois.", 16, UiKit.FRACO))
	var b := UiKit.painel(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); var w := UiKit.caixa_v(11); b.add_child(w); w.add_child(UiKit.rotulo("Som", 30, UiKit.PAPEL, UiKit.F_B)); w.add_child(UiKit.linha("Volume geral", _desliza("vol", 0, 1, 0.05, "%d%%", ap, 100.0))); w.add_child(UiKit.linha("Natureza", _desliza("vol_amb", 0, 1, 0.05, "%d%%", ap, 100.0))); w.add_child(UiKit.linha("Música", _desliza("vol_mus", 0, 1, 0.05, "%d%%", ap, 100.0))); w.add_child(espaco(4)); w.add_child(UiKit.rotulo("Jogo", 30, UiKit.PAPEL, UiKit.F_B)); w.add_child(UiKit.linha("Sensibilidade do mouse", _desliza("sens", 0.1, 4.0, 0.05, "%.2f", ap))); w.add_child(UiKit.linha("Inverter eixo vertical", _liga("invert", ap))); w.add_child(UiKit.linha("Balanço da câmera ao andar", _liga("balanco", ap))); w.add_child(UiKit.linha("Mostrar sangue", _liga("sangue", ap))); w.add_child(UiKit.linha("Dicas durante a caçada", _liga("dicas", ap))); w.add_child(UiKit.botao("Trocar as teclas", func() -> void: abrir("comandos"), false, "opcoes")); w.add_child(UiKit.botao("Ver as dicas de novo", func() -> void: Perfil.d["dicas"] = []; Perfil.sujar(); nota("As dicas vão aparecer de novo"))); return q[0]

func _liga(k: String, ap: Callable) -> CheckButton:
	var c := CheckButton.new(); c.button_pressed = Cfg.get(k); c.toggled.connect(func(on: bool) -> void: Cfg.set(k, on); ap.call(); Som.tocar("botao", -10.0)); return c

func _desliza(k: String, a: float, b: float, p: float, f: String, ap: Callable, m := 1.0) -> HBoxContainer:
	var h := UiKit.caixa_h(12); var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = p; s.value = Cfg.get(k); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fm := func(x: float) -> String: return (f % roundi(x * m) if f.contains("%d") else f % x).replace(".", ",")
	var l := UiKit.rotulo(fm.call(s.value), 21); l.custom_minimum_size.x = 60; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; s.value_changed.connect(func(x: float) -> void: Cfg.set(k, x); l.text = fm.call(x); Som.volumes()); s.drag_ended.connect(func(_c: bool) -> void: ap.call()); h.add_child(s); h.add_child(l); return h

# ------------------------------------------------------------------ trocar as teclas
var _espera := ""             # comando que está esperando a tecla nova
func _comandos() -> Control:
	var q := moldura("Comandos", "Clique num comando e aperte a tecla ou o botão do mouse que quer usar. Esc cancela. O controle de Xbox não muda."); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 7)
	for m: Array in Cfg.MAPA:
		if m[0] == "pausar": continue
		var a: String = m[0]; var p := UiKit.painel(Color(UiKit.TINTA, 0.88), 9, 4, UiKit.LARANJA if _espera == a else UiKit.LINHA); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var h := UiKit.caixa_h(8); p.add_child(h); h.add_child(UiKit.rotulo(m[1], 20, UiKit.PAPEL if _espera == a else UiKit.FRACO)); h.add_child(cresce())
		var b := UiKit.botao("Aperte a tecla" if _espera == a else Cfg.tecla(a), func() -> void: _espera = a; atualizar.call_deferred(), _espera == a); b.custom_minimum_size.x = 170; h.add_child(b); g.add_child(p)
	var v: VBoxContainer = q[1]; v.add_child(UiKit.rolagem(g)); var l := UiKit.caixa_h(12); l.add_child(UiKit.botao("Voltar às teclas de fábrica", func() -> void: _espera = ""; Cfg.teclas_padrao(); nota("Teclas de fábrica de volta"); atualizar.call_deferred(), false, "recarga")); v.add_child(l); return q[0]

func _nova_tecla(e: InputEvent) -> void:
	var c := 0
	if e is InputEventKey: c = (e as InputEventKey).physical_keycode if (e as InputEventKey).physical_keycode != 0 else (e as InputEventKey).keycode
	elif e is InputEventMouseButton: c = -(e as InputEventMouseButton).button_index
	else: return
	get_viewport().set_input_as_handled(); var a := _espera; _espera = ""
	if c != KEY_ESCAPE: var o := Cfg.trocar(a, c); if o != "": nota("%s ficou com a tecla antiga" % o)
	atualizar.call_deferred()

# ------------------------------------------------------------------ ajuda e créditos
func _ajuda() -> Control:
	var q := moldura("Como jogar"); var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; (q[1] as Control).add_child(h); var v := UiKit.caixa_v(18)
	for a: Array in Textos.AJUDA: var l := UiKit.caixa_h(16); var i := UiKit.icone(a[1], 40, UiKit.LARANJA); i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; l.add_child(i); var t := UiKit.caixa_v(2); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.add_child(UiKit.rotulo(a[0], 28, UiKit.PAPEL, UiKit.F_B)); t.add_child(UiKit.texto(Textos.teclas(a[2]), 18)); l.add_child(t); v.add_child(l)
	var p := UiKit.painel(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_stretch_ratio = 1.7; p.add_child(UiKit.rolagem(v)); h.add_child(p); var k := UiKit.caixa_v(4); k.add_child(UiKit.rotulo("Comandos", 28, UiKit.PAPEL, UiKit.F_B))
	for m: Array in Cfg.MAPA: var l := UiKit.caixa_h(8); l.add_child(UiKit.rotulo(m[1], 20, UiKit.FRACO)); l.add_child(cresce()); l.add_child(UiKit.tecla(Cfg.tecla(m[0]))); k.add_child(l)
	var kp := UiKit.painel(); kp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; kp.add_child(UiKit.rolagem(k)); h.add_child(kp); return q[0]

func _creditos() -> Control:
	var q := moldura("Créditos"); var v := UiKit.caixa_v(14)
	for c: Array in Textos.CREDITOS: var t := UiKit.caixa_v(1); t.add_child(UiKit.rotulo(c[0], 26, UiKit.LARANJA, UiKit.F_S)); t.add_child(UiKit.texto(c[1], 18)); v.add_child(t)
	var p := UiKit.painel(); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.add_child(UiKit.rolagem(v)); (q[1] as Control).add_child(p); return q[0]

# ------------------------------------------------------------------ modo foto
func _barra_foto() -> Control:
	var p := UiKit.painel(Color(UiKit.TINTA, 0.72), 12, 4); p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); p.offset_top = -92; p.offset_bottom = -40; p.grow_horizontal = Control.GROW_DIRECTION_BOTH; p.add_child(UiKit.rotulo("Botão esquerdo fotografa    Mouse enquadra    Roda aproxima    P ou Esc guarda a câmera", 22)); return p

func barra_foto(on: bool) -> void: _foto.visible = on
