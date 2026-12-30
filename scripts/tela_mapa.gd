class_name TelaMapa
extends Control
## Mapa do lugar: postos, torres, barracas, zonas de caça, amigos, veículos e viagem rápida.

var t: Telas
var jogo: Jogo
var img: Texture2D
var zoom := 1.0
var centro := Vector2.ZERO
var filtro := ""
var _pontos := []                 # [pos na tela, raio, tipo, dados]
var _sobre := {}
var _ficha: PanelContainer
var _arrasta := false
var _andou := 0.0

static func nova(tl: Telas) -> Control:
	var j := tl.jogo; var q := tl.moldura(Textos.MAPAS[j.bioma].nome, "%s, %s. Vento de %s." % [Jogo.hm(snappedf(j.ceu.hora, 0.25)), str(Ceu.TIPOS[j.ceu.clima].nome).to_lower(), tl._vento_de()]); var h := UiKit.caixa_h(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; (q[1] as Control).add_child(h); var m := TelaMapa.new(); m.t = tl; m.jogo = j; m.img = load("res://assets/maps/%s/mapa.png" % j.bioma); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.clip_contents = true; m.mouse_filter = Control.MOUSE_FILTER_STOP; m.focus_mode = Control.FOCUS_NONE
	var lado := UiKit.painel(Color(UiKit.TINTA, 0.90), 14); lado.custom_minimum_size.x = 286; h.add_child(lado); h.add_child(m); lado.add_child(m._lateral()); m.filtro = str(tl.sel.get("filtro", "")); m.zoom = float(tl.sel.get("zoom", 1.7)); var p := j.eu.global_position; m.centro = Vector2(p.x, p.z)
	m._ficha = UiKit.painel(Color(UiKit.TINTA, 0.94), 16); m._ficha.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); m._ficha.offset_left = -320; m._ficha.offset_right = -14; m._ficha.offset_top = 14; m._ficha.visible = false; m.add_child(m._ficha); return q[0]

func _lateral() -> Control:
	var v := UiKit.caixa_v(6); v.add_child(UiKit.rotulo("Zonas descobertas", 24, UiKit.PAPEL, UiKit.F_B)); var z: Dictionary = Perfil.mapa(jogo.bioma).zonas; var fil := str(t.sel.get("filtro", "")); var li := UiKit.caixa_v(4)
	for sp: String in Contratos.FAUNA[jogo.bioma]:
		var n: int = z[sp].size() if z.has(sp) else 0; var b := UiKit.botao(Species.D[sp].nome, func() -> void: t.sel.filtro = "" if fil == sp else sp; t.sel.zoom = zoom; var c := centro; t.atualizar(); _recentra.call_deferred(c), false, ""); b.toggle_mode = true; b.set_pressed_no_signal(fil == sp); b.disabled = n == 0; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.icon = UiKit.imagem("bichos/%s.png" % sp); b.add_theme_constant_override("icon_max_width", 54); b.add_theme_font_size_override("font_size", 20); b.text += "  %d" % n if n > 0 else ""; li.add_child(b)
	v.add_child(UiKit.rolagem(li)); for l: Array in [["come", "Alimentação", UiKit.MUSGO], ["agua", "Bebedouro", UiKit.AZUL], ["cama", "Descanso", UiKit.OURO]]: var h := UiKit.caixa_h(8); h.add_child(UiKit.icone(l[0], 20, l[2])); h.add_child(UiKit.rotulo(l[1], 19, UiKit.FRACO)); v.add_child(h)
	v.add_child(UiKit.texto("Roda aproxima, arraste move, botão direito marca um ponto na bússola.", 15, UiKit.FRACO)); return v

func _recentra(c: Vector2) -> void:
	for n: Node in t.corpo.find_children("*", "TelaMapa", true, false): (n as TelaMapa).centro = c

func _k() -> float: return size.y / 4096.0 * zoom
func tela_de(p: Vector2) -> Vector2: return (p - centro) * _k() + size * 0.5
func mundo_de(s: Vector2) -> Vector2: return (s - size * 0.5) / _k() + centro

func _process(dt: float) -> void:
	var lim := (Vector2(2048.0, 2048.0) - size * 0.5 / maxf(_k(), 0.0001)).max(Vector2.ZERO); centro = centro.clamp(-lim, lim); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var a := mundo_de(b.position); zoom = clampf(zoom * (1.18 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1.0, 9.0); centro += a - mundo_de(b.position); t.sel.zoom = zoom; accept_event()
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed: _arrasta = true; _andou = 0.0
			else:
				_arrasta = false
				if _andou < 6.0: _clica(b.position)
			accept_event()
		elif b.pressed and b.button_index == MOUSE_BUTTON_RIGHT:
			var p := mundo_de(b.position); var m := Perfil.mapa(jogo.bioma); var a: Variant = m.get("pino")
			if a is Array and tela_de(Vector2(a[0], a[1])).distance_to(b.position) < 18.0: m.erase("pino")
			else: m["pino"] = [p.x, p.y]
			Perfil.sujar(); Som.tocar("botao", -10.0); accept_event()
	elif e is InputEventMouseMotion:
		var q := e as InputEventMouseMotion
		if _arrasta: centro -= q.relative / _k(); _andou += q.relative.length()
		_sobre = _acha(q.position); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _sobre.get("tipo", "") in ["posto", "barraca", "torre", "zona"] else (Control.CURSOR_DRAG if _arrasta else Control.CURSOR_ARROW)

func _acha(p: Vector2) -> Dictionary:
	var bd := INF; var o := {}
	for q: Array in _pontos: var d: float = (q[0] as Vector2).distance_to(p); if d < q[1] and d < bd: bd = d; o = q[2]
	return o

func _clica(p: Vector2) -> void:
	var o := _acha(p); UiKit.limpar(_ficha); _ficha.visible = false; if o.is_empty(): return
	var v := UiKit.caixa_v(8); var eu := Vector2(jogo.eu.global_position.x, jogo.eu.global_position.z)
	match str(o.tipo):
		"posto":
			var s: Dictionary = o.s; v.add_child(UiKit.rotulo(s.nome if o.sabe else "Posto desconhecido", 28, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.rotulo(Telas.km(Vector2(s.p.x, s.p.z).distance_to(eu)), 20, UiKit.FRACO))
			if o.sabe: v.add_child(UiKit.botao("Viajar para cá", func() -> void: jogo.viajar(s.nasce, s.nome, s.n), true, "viagem"))
			else: v.add_child(UiKit.texto("Chegue perto para descobrir. Depois dá para viajar até lá.", 17))
		# a obra de um amigo tem `de`. O nome ali é o de quem avisou dela, que pode não ser quem montou: por isso a ficha não diz de qual amigo é. Torre montada não anota zona nenhuma
		"barraca": v.add_child(UiKit.rotulo("Barraca de um amigo" if o.b.has("de") else "Sua barraca", 28, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.botao("Viajar para cá", func() -> void: jogo.viajar(o.b.nasce, "Barraca"), true, "viagem"))
		"torre":
			var dele: bool = o.t.has("de"); v.add_child(UiKit.rotulo("Torre de um amigo" if dele else "Torre de caça", 28, UiKit.PAPEL, UiKit.F_B))
			if not o.t.obra: v.add_child(UiKit.texto("Já mapeada." if o.sabe else "Suba para anotar as zonas de caça ao redor.", 17))
		"zona": v.add_child(UiKit.rotulo(Species.D[o.sp].nome, 28, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.rotulo({"come": "Zona de alimentação", "bebe": "Bebedouro", "descansa": "Zona de descanso"}[o.at], 21, UiKit.OURO)); v.add_child(UiKit.texto(Jogo.horario(o.sp, o.at), 18)); v.add_child(UiKit.rotulo(Telas.km((o.p as Vector2).distance_to(eu)), 20, UiKit.FRACO))
		_: return
	_ficha.add_child(v); _ficha.visible = true; _ficha.reset_size.call_deferred(); Som.tocar("botao", -10.0)

func _ico(n: String, p: Vector2, tam: float, c: Color, fundo_ := Color(0.05, 0.06, 0.045, 0.78)) -> void:
	draw_circle(p, tam * 0.72, fundo_); var i := UiKit.ico(n); if i: draw_texture_rect(i, Rect2(p - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), false, c)

func _nome(p: Vector2, s: String, tam := 19, c := UiKit.PAPEL) -> void:
	var w := UiKit.F_S.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x; draw_string_outline(UiKit.F_S, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, Color(0.04, 0.05, 0.035, 0.85)); draw_string(UiKit.F_S, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)

func _draw() -> void:
	_pontos.clear(); draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.12, 0.10)); var k := _k(); draw_texture_rect(img, Rect2(tela_de(Vector2(-2048, -2048)), Vector2(4096, 4096) * k), false, Color(0.93, 0.92, 0.88)); var m := Perfil.mapa(jogo.bioma); var h := jogo.ceu.hora
	# zonas
	for sp: String in m.zonas:
		if filtro != "" and sp != filtro: continue
		for s: String in m.zonas[sp]:
			var bi := int(s.get_slice(":", 0)); var at := s.get_slice(":", 1); if bi >= jogo.fauna.bandos.size() or jogo.fauna.bandos[bi].sp != sp: continue
			var p: Vector2 = jogo.fauna.bandos[bi][at]; var q := tela_de(p); if not Rect2(Vector2(-60, -60), size + Vector2(120, 120)).has_point(q): continue
			var c: Color = {"come": UiKit.MUSGO, "bebe": UiKit.AZUL, "descansa": UiKit.OURO}[at]; var agora := Species.atividade(sp, h) == at; draw_circle(q, maxf(46.0 * k, 10.0), Color(c, 0.26 if agora else 0.12)); draw_arc(q, maxf(46.0 * k, 10.0), 0, TAU, 40, Color(c, 0.95 if agora else 0.40), 2.0 if agora else 1.2, true); _ico({"come": "come", "bebe": "agua", "descansa": "cama"}[at], q, 17.0 if agora else 14.0, c if agora else Color(c, 0.7)); _pontos.append([q, 16.0, {"tipo": "zona", "sp": sp, "at": at, "p": p}])
			if zoom > 2.2 or filtro != "": _nome(q + Vector2(0, 28), Species.D[sp].nome, 16, Color(UiKit.PAPEL, 0.95 if agora else 0.7))
	for q: Dictionary in jogo.lugares.torres:
		var p := tela_de(Vector2(q.p.x, q.p.z)); var sabe: bool = q.obra or m.torres.any(func(x: Variant) -> bool: return int(x) == int(q.i)); _ico("torre", p, 18, UiKit.PAPEL if sabe else Color(UiKit.PAPEL, 0.45)); _pontos.append([p, 15.0, {"tipo": "torre", "t": q, "sabe": sabe}])
	for b: Dictionary in jogo.lugares.barracas: var p := tela_de(Vector2(b.p.x, b.p.z)); _ico("tenda", p, 20, UiKit.OURO); _pontos.append([p, 17.0, {"tipo": "barraca", "b": b}])
	for s: Dictionary in jogo.lugares.sites:
		var p := tela_de(Vector2(s.p.x, s.p.z)); var sabe: bool = s.n in m.postos; _ico("casa", p, 24, UiKit.LARANJA if sabe else Color(UiKit.PAPEL, 0.6)); _nome(p + Vector2(0, 36), s.nome if sabe else "?", 20, UiKit.PAPEL if sabe else Color(UiKit.PAPEL, 0.7)); _pontos.append([p, 20.0, {"tipo": "posto", "s": s, "sabe": sabe}])
	for id: int in jogo.veiculos: var v: Veiculo = jogo.veiculos[id]; _ico("quadri" if v.modelo == "quadriciclo" else "carro", tela_de(Vector2(v.global_position.x, v.global_position.z)), 22, UiKit.OURO)
	if not jogo.alvo_tiro.is_empty(): var a: Vector3 = jogo.alvo_tiro.p; _ico("mira", tela_de(Vector2(a.x, a.z)), 20, UiKit.SANGUE)
	for i: int in jogo.marcados: var b := jogo.fauna.todos[i]; _ico("pata", tela_de(Vector2(b.pos.x, b.pos.z)), 16, UiKit.LARANJA)
	for id: int in jogo.bonecos: var b: Boneco = jogo.bonecos[id]; var p := tela_de(Vector2(b.global_position.x, b.global_position.z)); _ico("jogadores", p, 20, UiKit.AZUL); _nome(p + Vector2(0, 30), Rede.nome(id), 18, UiKit.AZUL)
	var pn: Variant = m.get("pino"); if pn is Array: _ico("pin", tela_de(Vector2(pn[0], pn[1])), 22, UiKit.LARANJA)
	# jogador
	var o := jogo.eu.global_position; var p := tela_de(Vector2(o.x, o.z)); var ol := -jogo.eu.cam.global_basis.z; var d := Vector2(ol.x, ol.z).normalized(); var n := Vector2(-d.y, d.x); draw_colored_polygon(PackedVector2Array([p, p + d * 64.0 + n * 26.0, p + d * 64.0 - n * 26.0]), Color(1, 1, 1, 0.16)); draw_colored_polygon(PackedVector2Array([p + d * 15.0, p - d * 9.0 + n * 9.5, p - d * 4.5, p - d * 9.0 - n * 9.5]), Color(0.05, 0.05, 0.04)); draw_colored_polygon(PackedVector2Array([p + d * 12.0, p - d * 7.0 + n * 7.0, p - d * 3.5, p - d * 7.0 - n * 7.0]), Color.WHITE)
	# escala
	var ms := 1000.0; while ms * k > 220.0: ms *= 0.5
	var y := size.y - 22.0; draw_line(Vector2(20, y), Vector2(20 + ms * k, y), Color(0.05, 0.05, 0.04, 0.8), 6.0); draw_line(Vector2(20, y), Vector2(20 + ms * k, y), UiKit.PAPEL, 3.0); _nome(Vector2(20 + ms * k * 0.5, y - 8), Telas.km(ms), 18); draw_rect(Rect2(Vector2.ZERO, size), UiKit.LINHA, false, 2.0)
	if _sobre.get("tipo", "") == "zona": _nome(get_local_mouse_position() + Vector2(0, -16), "%s, %s" % [Species.D[_sobre.sp].nome, Jogo.horario(_sobre.sp, _sobre.at)], 19)
