class_name Hud
extends CanvasLayer
## O que aparece na tela durante a caçada: bússola com o vento, munição, saúde, percepção, ficha do bicho, marcadores, pontos, avisos e conversa.

const LIMA := Color(0.76, 0.94, 0.27)
const FUNDO := Color(0.030, 0.036, 0.030, 0.60)

var jogo: Jogo
var conversando := false
var raiz: Control
var tela: Control                 # desenho livre
var lente: ColorRect
var dano_r: ColorRect
var preto: ColorRect
var _avisos: VBoxContainer
var _fila := []
var _acao: HBoxContainer
var _acao_txt := ""
var _painel: PanelContainer
var _painel_t := 0.0
var _painel_yaw := 0.0
var _seta: TextureRect
var _missao: VBoxContainer
var _dica: PanelContainer
var _dica_t := 0.0
var _chat: VBoxContainer
var _linha: LineEdit
var _dano := 0.0
var _golpes := []                 # [ângulo do mundo, tempo]
var _acerto := 0.0
var _acerto_ok := false
var _acerto_txt := ""
var _troca := ""
var _troca_t := 0.0
var _zero_t := 0.0
var _arma_t := 0.0
var _som := 0.0
var _vis := 0.0
var _t := 0.0
var _miss_t := 0.0
var _dicas_f := []
var _pts := []                    # [texto, valor, ícone]
var _pts_t := 0.0
var _xp_v := 0.0
var _ficha := -1                  # animal mostrado no cartão
var _ficha_t := 0.0
var _ficha_a := 0.0
var _pulso := 0.0
var _bpm := 64.0
var _post := 0
var _post_t := 0.0
var _alvos := []                  # [posição, ícone, cor, longe, perto, nome]
var _alvos_t := 0.0

## Conserta a última coluna da tela quando há oclusão de ambiente (ver borda.gdshader). Fica numa camada só dela, abaixo do painel.
## O retângulo da cópia vai em pixels da janela: o Forward+ não aplica nele a escala da interface.
var _borda: CanvasLayer
func _faz_borda() -> void:
	_borda = CanvasLayer.new(); _borda.layer = 1; _borda.visible = false; Cfg.changed.connect(borda); add_child(_borda); var c := Control.new(); UiKit.cheio(c); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; _borda.add_child(c); var b := BackBufferCopy.new(); b.copy_mode = BackBufferCopy.COPY_MODE_RECT; c.add_child(b); var f := ColorRect.new(); f.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/borda.gdshader"); f.material = m; c.add_child(f)
	var mede := func() -> void: var w := Vector2(get_window().size); var u := c.size.x / maxf(w.x, 1.0); b.rect = Rect2(w.x - 16.0, 0.0, 16.0, w.y); f.position = Vector2(c.size.x - 6.0 * u, 0.0); f.size = Vector2(8.0 * u, c.size.y)
	c.resized.connect(mede); get_window().size_changed.connect(mede); mede.call()      # a janela pode mudar de tamanho sem a interface mudar

func _ready() -> void:
	process_priority = 10      # depois do caçador: a máscara da luneta e os marcadores saem no mesmo quadro que a câmera
	_faz_borda(); layer = 5; raiz = Control.new(); UiKit.cheio(raiz); raiz.theme = UiKit.tema(); raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(raiz)
	lente = ColorRect.new(); UiKit.cheio(lente); var m := ShaderMaterial.new(); m.shader = load("res://shaders/lente.gdshader"); lente.material = m; lente.visible = false; lente.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(lente)
	dano_r = ColorRect.new(); UiKit.cheio(dano_r); var d := ShaderMaterial.new(); d.shader = load("res://shaders/dano.gdshader"); dano_r.material = d; dano_r.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(dano_r)
	tela = Control.new(); UiKit.cheio(tela); tela.mouse_filter = Control.MOUSE_FILTER_IGNORE; tela.draw.connect(_desenha); raiz.add_child(tela)
	_avisos = UiKit.caixa_v(8); _avisos.position = Vector2(34, 122); _avisos.custom_minimum_size.x = 420; _avisos.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(_avisos)
	_acao = UiKit.caixa_h(10); _acao.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _acao.offset_top = -218; _acao.offset_bottom = -180; _acao.grow_horizontal = Control.GROW_DIRECTION_BOTH; _acao.alignment = BoxContainer.ALIGNMENT_CENTER; raiz.add_child(_acao)
	_painel = UiKit.painel(Color(UiKit.TINTA, 0.80), 0, 3, Color(0, 0, 0, 0)); _painel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); _painel.offset_left = -408; _painel.offset_right = -36; _painel.offset_top = 34; _painel.grow_vertical = Control.GROW_DIRECTION_END; _painel.visible = false; raiz.add_child(_painel)
	_missao = UiKit.caixa_v(2); _missao.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); _missao.offset_left = 34; _missao.offset_right = 454; _missao.offset_top = 28; raiz.add_child(_missao)
	_dica = UiKit.painel(Color(UiKit.TINTA, 0.86), 12, 4, Color(UiKit.LARANJA, 0.7)); _dica.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _dica.offset_top = -150; _dica.offset_bottom = -100; _dica.grow_horizontal = Control.GROW_DIRECTION_BOTH; _dica.grow_vertical = Control.GROW_DIRECTION_BEGIN; _dica.visible = false; raiz.add_child(_dica)
	_chat = UiKit.caixa_v(3); _chat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); _chat.offset_left = 34; _chat.offset_top = -400; _chat.offset_bottom = -210; _chat.offset_right = 520; _chat.alignment = BoxContainer.ALIGNMENT_END; _chat.mouse_filter = Control.MOUSE_FILTER_IGNORE; raiz.add_child(_chat)
	_linha = LineEdit.new(); _linha.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); _linha.offset_left = 34; _linha.offset_right = 520; _linha.offset_top = -202; _linha.offset_bottom = -160; _linha.max_length = 120; _linha.placeholder_text = "Fale com a turma e aperte Enter"; _linha.visible = false; _linha.text_submitted.connect(func(s: String) -> void: Rede.falar(s); fechar_conversa()); raiz.add_child(_linha)
	preto = ColorRect.new(); UiKit.cheio(preto); preto.color = Color(0, 0, 0, 0); preto.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(preto); Perfil.aviso.connect(aviso); Perfil.subiu_nivel.connect(func(n: int) -> void: aviso("Nível %d" % n, "Você ganhou um ponto de habilidade e %s." % Perfil.reais(100 + 20 * n), UiKit.LARANJA); Som.tocar("nivel", -2.0)); Rede.falou.connect(_falou); Perfil.pontuou.connect(pontos); visible = false

func borda() -> void: _borda.visible = jogo != null and Cfg.preset().ssao
func ligar(j: Jogo) -> void:
	jogo = j; visible = true; borda(); _missoes(); _arma_t = 6.0; _xp_v = _xp_f()
	var g: String = Contratos.GUARDA[j.bioma]; var q := Contratos.atual(j.bioma)
	aviso(j.lugares.sites[0].nome, "%s, %s" % [Jogo.hm(snappedf(j.ceu.hora, 0.25)), str(Ceu.TIPOS[j.ceu.clima].nome).to_lower()], UiKit.OURO)
	if not q.is_empty(): aviso("%s: %s" % [g, q.t], q.tx, UiKit.LARANJA)
	for k: String in ["andar", "examinar", "mirar"]: dica(k)

## Volta ao menu: limpa a tela e esquece a caçada.
func desligar() -> void:
	jogo = null; visible = false; borda(); fechar_conversa(); _fila.clear(); _dicas_f.clear(); _dica_t = 0.0; _dica.visible = false; _painel_t = 0.0; _painel.visible = false; _golpes.clear(); _dano = 0.0; _acerto = 0.0; preto.color.a = 0.0; lente.visible = false; UiKit.limpar(_avisos); UiKit.limpar(_acao); _acao_txt = ""; UiKit.limpar(_missao); _pts.clear(); _ficha = -1; _ficha_t = 0.0; _ficha_a = 0.0; _alvos.clear()

# ------------------------------------------------------------------ avisos, dicas e painel
func aviso(t: String, x := "", c := Color(1, 1, 1)) -> void:
	for q: Array in _fila: if q[0] == t and q[1] == x: return
	_fila.append([t, x, c])

func _mostra_aviso() -> void:
	if _fila.is_empty() or _avisos.get_child_count() >= 4: return
	var q: Array = _fila.pop_front(); var p := PanelContainer.new(); var b := UiKit.caixa(Color(UiKit.TINTA, 0.78), 3, 11); b.border_color = q[2]; b.border_width_left = 4; b.content_margin_left = 15; p.add_theme_stylebox_override("panel", b); p.custom_minimum_size.x = 420; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; var v := UiKit.caixa_v(1); var c: Color = q[2]; v.add_child(UiKit.rotulo(q[0], 25, c.lerp(UiKit.PAPEL, 0.25), UiKit.F_S)); if q[1] != "": v.add_child(UiKit.texto(q[1], 17, Color(UiKit.PAPEL, 0.86), 380))
	(v.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; p.add_child(v); _avisos.add_child(p); p.modulate.a = 0.0; var tw := p.create_tween(); tw.tween_property(p, "modulate:a", 1.0, 0.18); tw.tween_interval(clampf(2.6 + (str(q[0]).length() + str(q[1]).length()) * 0.045, 3.0, 9.0)); tw.tween_property(p, "modulate:a", 0.0, 0.4); tw.tween_callback(p.queue_free); Som.tocar("aviso", -18.0)

const DICAS := {
	"andar": ["Ande com %frente% %esquerda% %tras% %direita% e olhe com o mouse. %correr% corre, %agachar% agacha, %deitar% deita. Bicho escuta passo pesado.", "passo", 8.0],
	"examinar": ["Procure pegadas no chão e aperte %usar% para examinar. As marcas do animal seguido brilham em azul.", "pegada", 9.0],
	"mirar": ["%mirar% mira, %atirar% atira. Segure %correr% mirando para prender a respiração.", "mira", 9.0],
	"vento": ["Vento soprando de você para o bicho leva o seu cheiro. Dê a volta e chegue com o vento no rosto.", "vento", 9.0],
	"sangue": ["Acertou! Espere um pouco e siga o sangue. A cor dele diz o que a bala pegou.", "sangue", 9.0],
	"chamar": ["Aperte %chamar% para usar o chamariz e %troca_chamariz% para trocar. Depois fique parado e em silêncio.", "chamariz", 8.0],
	"veiculo": ["%frente% %tras% %esquerda% %direita% dirigem, %pular% freia, %lanterna% liga o farol e %usar% desce. O motor espanta os bichos.", "carro", 9.0],
	"noite": ["Escureceu. %lanterna% liga a lanterna, mas a luz também te entrega. Dá para dormir na cama da sede ou de um posto.", "lua", 9.0],
	"mapa": ["%mapa% abre o mapa. Clique em um posto descoberto para viajar até ele.", "mapa", 7.0],
	"fera": ["Fera por perto. Ela pode te atacar: mire com calma ou recue devagar sem dar as costas.", "pata", 8.0],
}
func dica(k: String) -> void:
	if not Cfg.dicas or k in Perfil.d.get("dicas", []): return
	Perfil.d["dicas"] = Perfil.d.get("dicas", []) + [k]; _dicas_f.append(k)

func _proxima_dica(dt: float) -> void:
	if _dica_t > 0.0:
		_dica_t -= dt; _dica.modulate.a = clampf(_dica_t * 3.0, 0.0, 1.0); if _dica_t <= 0.0: _dica.visible = false
	elif not _dicas_f.is_empty() and jogo.livre:
		var q: Array = DICAS[_dicas_f.pop_front()].duplicate(); q[0] = Textos.teclas(q[0]); UiKit.limpar(_dica); var h := UiKit.caixa_h(12); h.add_child(UiKit.icone(q[1], 30, UiKit.LARANJA)); var l := UiKit.rotulo(q[0], 21); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; h.add_child(l)
		if UiKit.F_M.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x > 600.0: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 600.0
		_dica.add_child(h); _dica.visible = true; _dica_t = float(q[2]) + 1.0; _dica.reset_size(); var tam := _dica.get_combined_minimum_size(); var x := minf(-tam.x * 0.5, raiz.size.x * 0.5 - 424.0 - tam.x)      # nunca por cima da bússola
		_dica.offset_left = x; _dica.offset_right = x + tam.x; _dica.offset_bottom = -100.0; _dica.offset_top = -100.0 - tam.y

func rastro(i: Dictionary) -> void:
	UiKit.limpar(_painel); var tudo := UiKit.caixa_v(0); var cab := PanelContainer.new(); var cx := UiKit.caixa(UiKit.LARANJA, 3, 5); cx.content_margin_left = 14; cx.corner_radius_bottom_left = 0; cx.corner_radius_bottom_right = 0; cab.add_theme_stylebox_override("panel", cx); cab.add_child(UiKit.rotulo(str(i.nome).to_upper(), 25, UiKit.TINTA, UiKit.F_B)); tudo.add_child(cab)
	var mg := MarginContainer.new(); for k: String in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + k, 14)
	var v := UiKit.caixa_v(5); mg.add_child(v); tudo.add_child(mg); var h := UiKit.caixa_h(14); var im := UiKit.imagem("bichos/%s.png" % i.sp)
	if im: h.add_child(UiKit.figura(im, Vector2(112, 76)))
	var a := UiKit.caixa_v(0); a.add_child(UiKit.rotulo(i.tipo, 25, UiKit.SANGUE if i.tipo == "Sangue" else UiKit.AZUL, UiKit.F_S)); var g := UiKit.caixa_h(8); g.add_child(UiKit.icone("relogio", 20, UiKit.FRACO)); g.add_child(UiKit.rotulo(i.idade, 21, {"Agora mesmo": LIMA, "Muito recente": LIMA, "Recente": UiKit.OURO}.get(i.idade, UiKit.FRACO))); a.add_child(g); h.add_child(a); v.add_child(h)
	for t: String in i.linhas: v.add_child(UiKit.texto(t, 17, Color(UiKit.PAPEL, 0.88), 320))
	if i.zona != "": v.add_child(UiKit.rotulo({"come": "Zona de alimentação", "bebe": "Bebedouro", "descansa": "Zona de descanso"}[i.zona], 21, UiKit.OURO)); v.add_child(UiKit.texto(Jogo.horario(i.sp, i.zona), 17, UiKit.OURO, 320))
	_seta = null
	if i.tipo == "Pegadas": var s := UiKit.caixa_h(10); _seta = UiKit.icone("seta", 34, UiKit.AZUL); _seta.pivot_offset = Vector2(17, 17); s.add_child(_seta); s.add_child(UiKit.rotulo("Siga nesta direção", 20, UiKit.AZUL)); v.add_child(s)
	_painel.add_child(tudo); _painel_yaw = i.yaw; _painel_t = 11.0; _painel.visible = true; _painel.modulate.a = 1.0; _painel.reset_size.call_deferred()

func acao(a: Dictionary) -> void:
	var t: String = "" if a.is_empty() or a.get("tipo", "") == "sair" else str(a.txt)
	if t == _acao_txt: return
	_acao_txt = t; UiKit.limpar(_acao)
	if t == "": return
	_acao.add_child(UiKit.tecla(Cfg.tecla("usar"))); var l := UiKit.rotulo(t, 26, UiKit.PAPEL, UiKit.F_S); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55)); _acao.add_child(l); _acao.reset_size()

func _missoes() -> void:
	UiKit.limpar(_missao); var s := Contratos.andamento(jogo.bioma); if s == "": return
	var h := UiKit.caixa_h(8); h.add_child(UiKit.icone("missao", 20, UiKit.LARANJA)); h.add_child(UiKit.rotulo(Contratos.atual(jogo.bioma).t, 22, UiKit.PAPEL, UiKit.F_S)); _missao.add_child(h); var l := UiKit.texto(s, 16, Color(UiKit.PAPEL, 0.78), 400); _missao.add_child(l)
	for c: Node in [h.get_child(1), l]: (c as Label).add_theme_constant_override("outline_size", 5); (c as Label).add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))

# ------------------------------------------------------------------ pontos
func pontos(t: String, v: int, ico: String) -> void:
	for i in _pts.size():
		if _pts[i][0] != t: continue
		_pts[i][1] = int(_pts[i][1]) + v
		if i == 0: _pts_t = minf(_pts_t, 0.4)
		return
	if _pts.size() < 6: _pts.append([t, v, ico])

func _xp_f() -> float: return clampf(float(Perfil.d.xp) / float(Perfil.xp_nivel(int(Perfil.d.nivel))), 0.0, 1.0)

# ------------------------------------------------------------------ acontecimentos
func dano(d: float, de: Vector3) -> void: _dano = minf(_dano + d * 0.022 + 0.25, 1.3); _golpes.append([atan2(de.x - jogo.eu.global_position.x, de.z - jogo.eu.global_position.z), 1.6])
func acerto(b: Bicho, dist: float, vital: bool) -> void: _acerto = 1.6; _acerto_ok = vital; _acerto_txt = "%s, %d m" % [Species.D[b.f.sp].nome, roundi(dist)]; dica("sangue")
func caiu(b: Bicho) -> void: aviso("%s caiu" % Species.nome(b.f), "Vá até lá e recolha a caça.", UiKit.MUSGO)
func ouviu(b: Bicho) -> void:
	if Perfil.hab("rastro") > 0 or b.pos.distance_to(jogo.eu.global_position) < 90.0: aviso("Você ouviu um chamado", "%s, para o %s." % [Species.D[b.f.sp].nome, Rastro.rumo(atan2(b.pos.x - jogo.eu.global_position.x, b.pos.z - jogo.eu.global_position.z))], UiKit.AZUL)
func mostrar_zero(_n: int) -> void: _zero_t = 3.0; _arma_t = 4.0
func mostrar_troca(q: String) -> void: _troca = q; _troca_t = 3.0
func equipou() -> void: _arma_t = 6.0

func fade(a: float, t: float) -> void:
	var tw := create_tween(); tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS); tw.tween_property(preto, "color:a", a, t); await tw.finished

func abrir_conversa() -> void: conversando = true; _linha.visible = true; _linha.text = ""; UiKit.foca(_linha)
func fechar_conversa() -> void: conversando = false; _linha.visible = false; _linha.release_focus()
func _input(e: InputEvent) -> void: if conversando and e.is_action_pressed("pausar"): fechar_conversa(); get_viewport().set_input_as_handled()

func _falou(n: String, m: String) -> void:
	var l := UiKit.texto(m if n == "" else "%s: %s" % [n, m], 18, UiKit.OURO if n == "" else UiKit.PAPEL, 470); l.add_theme_constant_override("outline_size", 5); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6)); _chat.add_child(l)
	while _chat.get_child_count() > 7: var c := _chat.get_child(0); _chat.remove_child(c); c.queue_free()
	var tw := l.create_tween(); tw.tween_interval(11.0); tw.tween_property(l, "modulate:a", 0.0, 1.0); tw.tween_callback(l.queue_free); Som.tocar("aviso", -16.0)

# ------------------------------------------------------------------ quadro a quadro
func _process(dt: float) -> void:
	if not jogo or not is_instance_valid(jogo) or not jogo.pronto: return
	_t += dt; _mostra_aviso(); _proxima_dica(dt); var c := jogo.eu; _som = lerpf(_som, clampf(c.som / 60.0, 0.0, 1.0), 1.0 - exp(-dt * 8.0)); _vis = lerpf(_vis, clampf(c.visivel / 1.7, 0.0, 1.0), 1.0 - exp(-dt * 6.0)); _dano = maxf(_dano - dt * 0.55, 0.0); _acerto = maxf(_acerto - dt, 0.0); _troca_t = maxf(_troca_t - dt, 0.0); _zero_t = maxf(_zero_t - dt, 0.0); _arma_t = maxf(_arma_t - dt, 0.0); _miss_t -= dt
	if _miss_t <= 0.0: _miss_t = 1.0; _missoes(); _dicas_auto()
	for i in range(_golpes.size() - 1, -1, -1): _golpes[i][1] = float(_golpes[i][1]) - dt; if _golpes[i][1] <= 0.0: _golpes.remove_at(i)
	if _painel_t > 0.0:
		_painel_t -= dt; _painel.modulate.a = clampf(_painel_t * 2.0, 0.0, 1.0); if _painel_t <= 0.0: _painel.visible = false
		if _seta and is_instance_valid(_seta): _seta.rotation = -(_painel_yaw + PI - c.cam.global_rotation.y)
	var dm := dano_r.material as ShaderMaterial; dm.set_shader_parameter("forca", maxf(_dano, smoothstep(35.0, 0.0, c.saude) * (0.55 + 0.15 * sin(_t * 4.5)))); dm.set_shader_parameter("fraco", smoothstep(0.25, 0.0, c.folego) * 0.8); dm.set_shader_parameter("agua", 1.0 if jogo.land.water(c.cam.global_position.x, c.cam.global_position.z) > c.cam.global_position.y + 0.02 else 0.0); dano_r.visible = _dano > 0.0 or c.saude < 36.0 or c.folego < 0.26 or c.nadando
	var lu := c.na_luneta(); lente.visible = lu or c.bino
	if lente.visible:
		var m := lente.material as ShaderMaterial; var vs := raiz.size; m.set_shader_parameter("modo", 1 if c.bino else 0); m.set_shader_parameter("razao", vs.x / vs.y); m.set_shader_parameter("tempo", _t); m.set_shader_parameter("desloca", (c._gira * 0.018 + Vector2(sin(_t * 1.1), cos(_t * 0.9)) * 0.012 + Vector2(0, c.vm.recuo.x * 0.4)).limit_length(0.5)); m.set_shader_parameter("noite", 1.0 if c.noturna() else 0.0)
		if lu: m.set_shader_parameter("reticulo", int(Armas.LUNETAS[c.luneta].ret)); m.set_shader_parameter("mil", 0.001 / tan(deg_to_rad(c.cam.fov) * 0.5) * (1.0 if c.zoom() > 5.0 else 2.0))
	_batida(dt, c); _observa(dt, c)
	if not _pts.is_empty():
		_pts_t += dt
		if _pts_t > 2.9: _pts.pop_front(); _pts_t = 0.0
	_xp_v = move_toward(_xp_v, _xp_f(), dt * 0.7) if _xp_v <= _xp_f() else 0.0
	_alvos_t -= dt
	if _alvos_t <= 0.0: _alvos_t = 0.15; _junta_alvos(c)
	_post_t = maxf(_post_t - dt, 0.0); var ps := 3 if c.nadando else (4 if c.na_torre else c.post)
	if ps != _post: _post = ps; _post_t = 2.2
	tela.queue_redraw()

## O coração acelera com corrida, susto e ferimento, e a mira sente.
func _batida(dt: float, c: Cacador) -> void:
	var q := 62.0 + (1.0 - c.folego) * 78.0 + (14.0 if c.correndo else 0.0) + c.andando * 7.0 + (100.0 - c.saude) * 0.25 + (24.0 if jogo.perigo() else 0.0) - (9.0 if c.prende else 0.0); _bpm = lerpf(_bpm, q, 1.0 - exp(-dt * 0.9)); _pulso = fposmod(_pulso + dt * _bpm / 60.0, 1.0)

## Escolhe o bicho da ficha: o que está no binóculo, ou o marcado mais perto do centro da tela.
func _observa(dt: float, c: Cacador) -> void:
	var novo := -1
	for i: int in jogo._obs: if jogo.marcados.has(i): novo = i
	if novo < 0:
		var melhor := deg_to_rad(5.5); var o := c.cam.global_position; var f := -c.cam.global_basis.z
		for i: int in jogo.marcados:
			var an := (jogo.fauna.todos[i].centro() - o).normalized().angle_to(f)
			if an < melhor: melhor = an; novo = i
	if novo >= 0: _ficha = novo; _ficha_t = 2.6
	_ficha_t = maxf(_ficha_t - dt, 0.0)
	if _ficha >= jogo.fauna.todos.size() or _ficha >= 0 and jogo.fauna.todos[_ficha].sumido: _ficha = -1; _ficha_t = 0.0
	_ficha_a = move_toward(_ficha_a, 1.0 if _ficha_t > 0.0 and _ficha >= 0 else 0.0, dt * 5.0)

func _dicas_auto() -> void:
	if jogo.ceu.dia < 0.25: dica("noite")
	if not jogo.eu.chamarizes().is_empty() and Perfil.d.stats.rastros > 2: dica("chamar")
	if float(Perfil.d.stats.tempo) > 240.0: dica("vento")
	if float(Perfil.d.stats.tempo) > 420.0: dica("mapa")
	if jogo.perigo(): dica("fera")

func _txt(p: Vector2, s: String, tam := 20, c := UiKit.PAPEL, f: Font = UiKit.F_S, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if w > 0.0 and al == HORIZONTAL_ALIGNMENT_CENTER: p.x -= w * 0.5
	elif w > 0.0 and al == HORIZONTAL_ALIGNMENT_RIGHT: p.x -= w
	tela.draw_string_outline(f, p, s, al, w, tam, 5, Color(0, 0, 0, 0.45 * c.a)); tela.draw_string(f, p, s, al, w, tam, c)

func _icone(n: String, p: Vector2, t: float, c := UiKit.PAPEL) -> void:
	var i := UiKit.ico(n); if i: tela.draw_texture_rect(i, Rect2(p + Vector2(1.5, 1.5), Vector2(t, t)), false, Color(0, 0, 0, 0.45 * c.a)); tela.draw_texture_rect(i, Rect2(p, Vector2(t, t)), false, c)

func _desenha() -> void:
	if not jogo or not jogo.pronto or not jogo.eu: return
	var c := jogo.eu; var S := tela.size; var olho := -c.cam.global_basis.z; var az := atan2(olho.x, -olho.z); var cheia := lente.visible
	if not cheia and c.mira < 0.5: _no_mundo(c, S)
	_marcados(c, S); _canto(c, S, az, cheia); _cartao(c, S); _placar(S)
	# centro
	var o := S * 0.5
	if not cheia and not c.veic and c.mira < 0.5 and c.vivo: tela.draw_circle(o, 2.2, Color(0, 0, 0, 0.35)); tela.draw_circle(o, 1.4, Color(1, 1, 1, 0.75))
	if c.bino: _bino(c, S)
	if _acerto > 0.0:
		var a := clampf(_acerto * 1.6, 0.0, 1.0); var k := UiKit.SANGUE if _acerto_ok else UiKit.PAPEL
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: tela.draw_line(o + q * 9.0, o + q * 17.0, Color(k, a), 2.5, true)
		_txt(o + Vector2(0, 58), _acerto_txt, 22, Color(UiKit.PAPEL, a), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 500)
	for g: Array in _golpes: var an: float = float(g[0]) - PI - c.cam.global_rotation.y; tela.draw_arc(o, 150.0, -PI * 0.5 - an - 0.28, -PI * 0.5 - an + 0.28, 18, Color(UiKit.SANGUE, clampf(g[1], 0.0, 1.0) * 0.85), 7.0, true)
	if c.prende or c.ar < 0.98 and c.mira > 0.5: var w := 150.0; tela.draw_rect(Rect2(o.x - w * 0.5, o.y + 92, w, 4), Color(0, 0, 0, 0.4)); tela.draw_rect(Rect2(o.x - w * 0.5, o.y + 92, w * c.ar, 4), UiKit.AZUL if c.sem_ar <= 0.0 else UiKit.SANGUE)
	if c.mao and c.mao.tipo == "arco" and c.puxa > 0.02: tela.draw_arc(o, 22.0, -PI * 0.5, -PI * 0.5 + TAU * c.puxa, 40, UiKit.LARANJA if c.puxa < 1.0 else LIMA, 3.0, true)
	if c.colocando != "": _txt(Vector2(o.x, S.y - 236), "Botão esquerdo monta aqui, roda do mouse gira, botão direito cancela" if c.fant_ok else "Procure um lugar plano, seco e sem árvores", 23, UiKit.PAPEL if c.fant_ok else UiKit.SANGUE, UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 900)

# ------------------------------------------------------------------ canto direito
## Bússola com o vento, munição, saúde, batimento, visibilidade e barulho.
func _canto(c: Cacador, S: Vector2, az: float, cheia: bool) -> void:
	var w := 236.0; var x1 := S.x - 36.0; var x0 := x1 - w; var y1 := S.y - 30.0; _rosa(c, Vector2(x0 - 78.0, y1 - 66.0), 55.0, az)
	var cx := Rect2(x0, y1 - 122.0, w, 64.0); tela.draw_rect(cx, FUNDO); var base := cx.end.y - 14.0
	if c.veic:
		var v := absf(c.veic.vel) * 3.6; _txt(Vector2(x0 + 16, base), "%d" % roundi(v), 54, LIMA, UiKit.F_B); var lw := UiKit.F_B.get_string_size("%d" % roundi(v), HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x; _txt(Vector2(x0 + 24 + lw, base), "km/h", 23, UiKit.PAPEL); _icone("quadri" if c.veic.modelo == "quadriciclo" else "carro", Vector2(x1 - 56, cx.position.y + 11), 42.0, UiKit.PAPEL)
		var r := clampf(c.veic.rpm / float(c.veic.d.rpm[1]), 0.0, 1.0); tela.draw_rect(Rect2(x0, y1 - 51, w, 9), Color(0, 0, 0, 0.5)); tela.draw_rect(Rect2(x0, y1 - 51, w * r, 9), LIMA.lerp(UiKit.LARANJA, smoothstep(0.75, 0.95, r)))
		if c.veic.afogado > 0.0: _txt(Vector2(x1, cx.position.y - 14), "Motor afogado. Saia da água.", 22, UiKit.SANGUE, UiKit.F_S, HORIZONTAL_ALIGNMENT_RIGHT, 400)
	else:
		if c.arma != "":
			var m := Perfil.usa_mun(c.arma); var n := Perfil.carregada(c.arma); _txt(Vector2(x0 + 16, base), str(n), 54, LIMA if n > 0 else UiKit.SANGUE, UiKit.F_B); var lw := UiKit.F_B.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x; _txt(Vector2(x0 + 26 + lw, base), str(Perfil.municao(m)), 28, UiKit.PAPEL); _icone("flecha" if m.begins_with("fl_") else "municao", Vector2(x1 - 50, cx.position.y + 7), 34.0, UiKit.PAPEL); _txt(Vector2(x1 - 12, base + 5), Armas.MUN[m].nome, 16, Color(UiKit.PAPEL, 0.80), UiKit.F_M, HORIZONTAL_ALIGNMENT_RIGHT, 190)
			var yy := cx.position.y - (14.0 if cheia else 64.0)
			if not c.bino and not c.arma in ["cobra", "carcara", "taquari"] and (cheia or c.mirando or _zero_t > 0.0 or _arma_t > 0.0): _txt(Vector2(x1, yy), "Zero %d m" % Perfil.zero(c.arma) + ("   %.0fx" % c.zoom() if cheia else ""), 22, UiKit.OURO, UiKit.F_S, HORIZONTAL_ALIGNMENT_RIGHT, 300); yy -= 27.0
			if _arma_t > 0.0 and not c.bino: _txt(Vector2(x1, yy), Armas.ARMAS[c.arma].nome, 29, Color(UiKit.PAPEL, clampf(_arma_t, 0.0, 1.0)), UiKit.F_B, HORIZONTAL_ALIGNMENT_RIGHT, 400)
		else: _icone("pata", Vector2(x0 + 16, cx.position.y + 13), 38.0, Color(UiKit.PAPEL, 0.75)); _txt(Vector2(x0 + 66, base - 6), "Mãos livres", 24, Color(UiKit.PAPEL, 0.85))
		if c.bino: _txt(Vector2(x1, cx.position.y - 14.0), "Binóculo   8x", 22, UiKit.OURO, UiKit.F_S, HORIZONTAL_ALIGNMENT_RIGHT, 300)
		var cs := LIMA if c.saude > 45.0 else (UiKit.OURO if c.saude > 25.0 else UiKit.SANGUE); tela.draw_rect(Rect2(x0, y1 - 51, w, 9), Color(0, 0, 0, 0.5)); tela.draw_rect(Rect2(x0, y1 - 51, w * clampf(c.saude / 100.0, 0.0, 1.0), 9), cs)
		if c.folego < 0.985: tela.draw_rect(Rect2(x0, y1 - 39, w, 4), Color(0, 0, 0, 0.5)); tela.draw_rect(Rect2(x0, y1 - 39, w * c.folego, 4), UiKit.PAPEL)
		if not cheia: _itens(c, x1, cx.position.y - 52.0)
	# batimento, visibilidade e barulho
	var yi := y1 - 27.0; var tb := maxf(1.0 - _pulso * 4.0, 0.0); var ch := UiKit.PAPEL.lerp(UiKit.SANGUE, clampf((_bpm - 85.0) / 60.0, 0.0, 1.0)); _icone("coracao", Vector2(x0 + 1.0 - tb * 1.5, yi - tb * 1.5), 23.0 + tb * 3.0, ch); _txt(Vector2(x0 + 30, yi + 20), str(roundi(_bpm)), 22, ch)
	for i in 2:
		var v: float = [_vis, _som][i]; var x := x0 + 88.0 + i * 78.0; var cor := LIMA.lerp(UiKit.OURO, clampf(v * 2.0, 0.0, 1.0)).lerp(UiKit.SANGUE, clampf(v * 2.0 - 1.0, 0.0, 1.0)); _icone(["visivel", "som"][i], Vector2(x, yi), 24.0, UiKit.PAPEL)
		for k in 5: var h := 7.0 + k * 3.2; tela.draw_rect(Rect2(x + 30 + k * 7.0, yi + 22.0 - h, 4.5, h), cor if v * 5.0 > k + 0.15 else Color(0, 0, 0, 0.45))
	if _post_t > 0.0 and not c.veic: _txt(Vector2(x0 - 78.0, y1 - 142.0), ["Em pé", "Agachado", "Deitado", "Nadando", "Na torre"][_post], 23, Color(UiKit.PAPEL, clampf(_post_t * 2.0, 0.0, 1.0)), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 160)
	if c.t_odor > 0.0: _icone("odor", Vector2(x0 - 158.0, y1 - 40.0), 22.0, LIMA); _txt(Vector2(x0 - 147.0, y1), "%d min" % ceili(c.t_odor / 60.0), 17, LIMA, UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 70)

## Chamariz e item da mochila prontos para usar.
func _itens(c: Cacador, x1: float, y: float) -> void:
	var l := []
	if c.item != "": l.append([c.item, "item", "item"])
	if c.cham != "": l.append([c.cham, "chamar", "cham"])
	for i in l.size():
		var q: Array = l[i]; var p := Vector2(x1 - 54.0 - i * 62.0, y); var hl: bool = _troca == q[2] and _troca_t > 0.0; tela.draw_rect(Rect2(p, Vector2(54, 42)), FUNDO if not hl else Color(FUNDO, 0.85)); _icone(ico_item(q[0]), p + Vector2(14, 7), 27.0, UiKit.PAPEL if q[2] != "cham" or c.t_cham <= 0.0 else Color(UiKit.PAPEL, 0.3)); _txt(p + Vector2(4, 16), Cfg.tecla(q[1]), 16, UiKit.LARANJA, UiKit.F_B)
		if q[2] == "item": _txt(p + Vector2(50, 39), str(Perfil.qtd(q[0])), 17, UiKit.PAPEL, UiKit.F_B, HORIZONTAL_ALIGNMENT_RIGHT, 40)
		if hl: _txt(Vector2(x1 - l.size() * 62.0 - 6.0, y + 29), Armas.ITENS[q[0]].nome, 23, Color(UiKit.PAPEL, clampf(_troca_t, 0.0, 1.0)), UiKit.F_S, HORIZONTAL_ALIGNMENT_RIGHT, 340)

## Rosa dos ventos: a cunha verde aponta para onde o vento leva o seu cheiro.
func _rosa(c: Cacador, o: Vector2, r: float, az: float) -> void:
	tela.draw_circle(o, r, FUNDO); var w := jogo.ceu.vento(); var f := clampf(w.length(), 0.0, 1.0)
	if f > 0.02:
		var a := atan2(w.x, -w.y) - az; var ab := lerpf(0.24, 0.46, f); var pts := PackedVector2Array([o])
		for i in 15: var q := a - ab + ab * 2.0 * i / 14.0; pts.append(o + Vector2(sin(q), -cos(q)) * (r - 3.0))
		tela.draw_colored_polygon(pts, Color(LIMA, 0.40 + 0.40 * f))
	tela.draw_arc(o, r, 0, TAU, 72, Color(UiKit.PAPEL, 0.70), 2.0, true)
	for i in 24:
		if i % 6 == 0: continue
		var q := i * TAU / 24.0 - az; var d := Vector2(sin(q), -cos(q)); tela.draw_line(o + d * (r - (9.0 if i % 3 == 0 else 5.0)), o + d * (r - 1.0), Color(UiKit.PAPEL, 0.65 if i % 3 == 0 else 0.38), 1.6, true)
	for k in 4: var q := k * PI * 0.5 - az; _txt(o + Vector2(sin(q), -cos(q)) * (r - 14.0) + Vector2(0, 7.5), ["N", "L", "S", "O"][k], 21, UiKit.PAPEL if k else UiKit.LARANJA, UiKit.F_B, HORIZONTAL_ALIGNMENT_CENTER, 40)
	tela.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -15), o + Vector2(8, 9), o + Vector2(0, 4), o + Vector2(-8, 9)]), UiKit.PAPEL); tela.draw_colored_polygon(PackedVector2Array([o + Vector2(-6, -r - 8), o + Vector2(6, -r - 8), o + Vector2(0, -r + 1)]), UiKit.LARANJA)
	var p := c.global_position; var usados := []
	for q: Array in _alvos:
		var v: Vector3 = q[0] - p; var ds := Vector2(v.x, v.z).length()
		if ds < 30.0 or ds > float(q[3]): continue
		var a := atan2(v.x, -v.z) - az; var d := Vector2(sin(a), -cos(a)); var cola := false
		for u: Vector2 in usados: if u.distance_to(d) < 0.30: cola = true
		if cola: continue
		usados.append(d); _icone(q[1], o + d * (r + 14.0) - Vector2(8.5, 8.5), 17.0, q[2])
	_txt(o + Vector2(0, r + 21.0 if absf(o.y + r + 21.0) < tela.size.y else r), "%d km/h" % roundi(f * 34.0), 17, Color(UiKit.PAPEL, 0.85), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 90)

# ------------------------------------------------------------------ marcadores no mundo
## Lugares e amigos que ganham marcador: na bússola e, quando estão à frente, no próprio lugar com a distância.
func _junta_alvos(c: Cacador) -> void:
	_alvos.clear(); var m := Perfil.mapa(jogo.bioma); var p := c.global_position; var pn: Variant = m.get("pino")
	if pn is Array: _alvos.append([Vector3(pn[0], jogo.land.height(pn[0], pn[1]) + 2.2, pn[1]), "pin", UiKit.LARANJA, 6000.0, 8.0, "Marca no mapa"])
	for id: int in jogo.bonecos: _alvos.append([jogo.bonecos[id].global_position + Vector3(0, 2.4, 0), "jogadores", UiKit.AZUL, 5000.0, 12.0, Rede.nome(id)])
	if not jogo.alvo_tiro.is_empty(): _alvos.append([jogo.alvo_tiro.p, "mira", UiKit.SANGUE, 1500.0, 5.0, "Onde você acertou"])
	for id: int in jogo.veiculos: var v: Veiculo = jogo.veiculos[id]; if v != c.veic: _alvos.append([v.global_position + Vector3(0, 2.0, 0), "quadri" if v.modelo == "quadriciclo" else "carro", UiKit.OURO, 2500.0, 12.0, Armas.VEICULOS[v.modelo].nome])
	for s: Dictionary in jogo.lugares.sites: if s.n in m.postos: _alvos.append([s.porta + Vector3(0, 3.4, 0), "casa", UiKit.PAPEL, 1500.0, 16.0, s.nome])
	for b: Dictionary in jogo.lugares.barracas: _alvos.append([b.p + Vector3(0, 2.2, 0), "tenda", UiKit.PAPEL, 1500.0, 7.0, "Barraca"])
	for t: Dictionary in jogo.lugares.torres: if (t.p as Vector3).distance_to(p) < 460.0: _alvos.append([t.topo + Vector3(0, 2.9, 0), "torre", LIMA, 460.0, 9.0, "Torre de observação"])
	for u: Dictionary in jogo.lugares.usos: if (u.p as Vector3).distance_to(p) < 13.0: _alvos.append([u.p, u.ico, UiKit.PAPEL, 13.0, 0.9, u.nome])

func _no_mundo(c: Cacador, S: Vector2) -> void:
	var o := c.cam.global_position; var inv := tela.get_global_transform_with_canvas().affine_inverse(); var l := []; var foco := -1; var menor := 90.0
	for q: Array in _alvos:
		var p: Vector3 = q[0]; var d := p.distance_to(o)
		if d < float(q[4]) or d > float(q[3]) or c.cam.is_position_behind(p): continue
		var s := inv * c.cam.unproject_position(p)
		if s.x >= 24.0 and s.y >= 24.0 and s.x <= S.x - 24.0 and s.y <= S.y - 40.0: l.append([d, s, q])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var bichos := _marcados_na_tela(c, S)
	# no mesmo ponto da tela, o mais longe sobe; só o que está mais perto do centro mostra o nome
	for i in l.size():
		var s: Vector2 = l[i][1]
		for k in i:
			var t: Vector2 = l[k][1]
			if absf(s.x - t.x) < 44.0 and absf(s.y - t.y) < 52.0: s.y = t.y - 52.0
		l[i][1] = s
		if s.distance_to(S * 0.5) < menor: menor = s.distance_to(S * 0.5); foco = i
	for i in range(l.size() - 1, -1, -1):
		var d: float = l[i][0]; var s: Vector2 = l[i][1]; var q: Array = l[i][2]; var a := smoothstep(float(q[4]), float(q[4]) * 1.35, d) * lerpf(0.95, 0.55, clampf(d / float(q[3]), 0.0, 1.0)); var r := 16.0 if i == foco else 14.0; var cor: Color = q[2]; var some := false
		for t: Array in bichos: some = some or absf(s.x - t[1].x) < 125.0 and absf(s.y + 14.0 - t[1].y) < 50.0      # o nome do bicho marcado vale mais que o do lugar atrás dele
		if some: a *= 0.16
		if q[1] == "pin": _icone("pin", s - Vector2(17, 32), 34.0, Color(cor, a))
		else: tela.draw_circle(s + Vector2(1, 1.5), r + 1.0, Color(0, 0, 0, 0.35 * a)); tela.draw_circle(s, r, Color(cor, a)); var ic := UiKit.ico(q[1]); if ic: tela.draw_texture_rect(ic, Rect2(s - Vector2(r, r) * 0.68, Vector2(r, r) * 1.36), false, Color(UiKit.TINTA, a))
		_txt(s + Vector2(0, r + 19.0), _metros(d), 18, Color(UiKit.PAPEL, a), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 100)
		if i == foco and not some: _txt(s + Vector2(r + 9.0, 7.0), q[5], 20, Color(UiKit.PAPEL, a), UiKit.F_S)

static func _metros(d: float) -> String: return "%d m" % roundi(d) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")

# ------------------------------------------------------------------ ficha do bicho e pontos
func _hexa(o: Vector2, r: float, t: Texture2D, cor: Color, a := 1.0) -> void:
	var p := PackedVector2Array(); var u := PackedVector2Array(); var k := 1.0
	if t: k = float(t.get_height()) / float(t.get_width())
	for i in 6: var d := Vector2(sin(i * TAU / 6.0), -cos(i * TAU / 6.0)); p.append(o + d * r); u.append(Vector2(0.5 + d.x * 0.5 * k, 0.5 + d.y * 0.5))
	tela.draw_colored_polygon(p, Color(0.10, 0.115, 0.09, 0.92 * a))
	if t: tela.draw_colored_polygon(p, Color(1, 1, 1, a), u, t)
	p.append(p[0]); tela.draw_polyline(p, Color(cor, a), 2.5, true)

const HUMOR := {Bicho.CALMO: ["Calmo", 0], Bicho.ATENTO: ["Desconfiado", 1], Bicho.SAINDO: ["Desconfiado", 1], Bicho.FUGA: ["Assustado", 2], Bicho.ATAQUE: ["Furioso", 2], Bicho.MORTO: ["Abatido", 0], Bicho.CHAMADO: ["Curioso", 0], Bicho.ESPREITA: ["Caçando você", 2]}

static func faz(b: Bicho) -> String:
	match b.est:
		Bicho.MORTO: return "Caído no chão"
		Bicho.FUGA: return "Fugindo"
		Bicho.ATAQUE: return "Atacando"
		Bicho.ESPREITA: return "À espreita"
		Bicho.CHAMADO: return "Vindo ao chamariz"
		Bicho.SAINDO: return "Se afastando"
		Bicho.ATENTO: return "Escutando"
	return {"graze": "Comendo", "lie": "Descansando", "walk": "Deslocando-se", "trot": "Trotando", "run": "Correndo", "call": "Chamando", "swim": "Nadando", "stalk": "À espreita"}.get(b.clip, "Parado")

## Sem telêmetro a distância é só uma faixa.
static func faixa(d: float) -> String:
	var k := 10.0 if d < 60.0 else (25.0 if d < 150.0 else (50.0 if d < 350.0 else 100.0)); var a := floorf(d / k) * k; return "%d – %d m" % [int(a), int(a + k)]

func _cartao(c: Cacador, S: Vector2) -> void:
	if _ficha_a <= 0.01 or _ficha < 0: _painel.offset_top = 34.0; return
	var b := jogo.fauna.todos[_ficha]; var a := _ficha_a; var w := 372.0; var x := S.x - 36.0 - w + (1.0 - a) * 40.0; var y := 34.0; var n := Perfil.hab("aguia"); var ex := []
	if n >= 1: ex.append(["Cerca de %s kg" % Rastro._kg(snappedf(float(b.f.peso), 5.0 if b.f.peso > 60 else 1.0)), UiKit.PAPEL])
	if n >= 2 and float(b.f.score) > 0.0: var md := Species.medalha(b.f); ex.append(["Troféu: %s" % Species.MEDAL[md].to_lower(), Species.MEDAL_COR[md]])
	if b.f.raro != "": ex.append(["Pelagem rara: %s" % Species.RAROS[b.f.raro].to_lower(), Species.MEDAL_COR[4]])
	var h := 150.0 + (0.0 if ex.is_empty() else 8.0 + ex.size() * 25.0); tela.draw_rect(Rect2(x, y, w, 38), Color(UiKit.LARANJA, a)); tela.draw_rect(Rect2(x, y + 38, w, h), Color(UiKit.TINTA, 0.80 * a)); tela.draw_string(UiKit.F_B, Vector2(x + 14, y + 28), Species.nome(b.f).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 24, 26, Color(UiKit.TINTA, a))
	_hexa(Vector2(x + 76, y + 113), 60.0, UiKit.imagem("bichos/%s.png" % Species.model(b.f.sp, b.f.macho)), UiKit.PAPEL, a); var hm: Array = HUMOR[b.est]; var tx := x + 152.0; var cor: Color = [LIMA, UiKit.OURO, UiKit.SANGUE][hm[1]]; var cl := int(Species.D[b.f.sp].cl); var viva := 0
	for m: Bicho in jogo.fauna.bandos[b.bando].m: if not m.morto() and not m.sumido: viva += 1
	_txt(Vector2(tx, y + 64), faz(b), 24, Color(UiKit.PAPEL, a), UiKit.F_S); _txt(Vector2(tx, y + 90), hm[0], 22, Color(cor, a), UiKit.F_S); _txt(Vector2(tx, y + 116), "%d – %s" % [cl, Species.PESO_CLASSE[cl].to_upper()], 21, Color(UiKit.PAPEL, 0.88 * a), UiKit.F_M); _txt(Vector2(tx, y + 141), "Bando de %d" % viva if viva > 1 else "Sozinho", 20, Color(UiKit.PAPEL, 0.75 * a), UiKit.F_M)
	var d := b.pos.distance_to(c.cam.global_position); _txt(Vector2(tx, y + 171), _metros(d) if Perfil.tem("telemetro") else faixa(d), 27, Color(LIMA, a), UiKit.F_B)
	for i in ex.size(): _txt(Vector2(x + 16, y + 207 + i * 25.0), ex[i][0], 21, Color(ex[i][1], a), UiKit.F_S)
	_painel.offset_top = 34.0 + 38.0 + h + 12.0

func _placar(S: Vector2) -> void:
	if _pts.is_empty(): return
	var q: Array = _pts[0]; var a := clampf(_pts_t * 5.0, 0.0, 1.0) * clampf((2.9 - _pts_t) * 4.0, 0.0, 1.0); var sobe := (1.0 - clampf(_pts_t * 5.0, 0.0, 1.0)) * 14.0; var o := Vector2(S.x * 0.5, 74.0 + sobe); _hexa(o, 30.0, null, LIMA, a); _icone(q[2], o - Vector2(17, 17), 34.0, Color(UiKit.PAPEL, a))
	_txt(o + Vector2(0, 58), str(q[0]).to_upper(), 22, Color(UiKit.PAPEL, a), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 700); _txt(o + Vector2(0, 98), "+%d" % int(q[1]), 42, Color(LIMA, a), UiKit.F_B, HORIZONTAL_ALIGNMENT_CENTER, 300)
	var w := 230.0; var y := o.y + 112.0; tela.draw_rect(Rect2(o.x - w * 0.5, y, w, 5), Color(0, 0, 0, 0.5 * a)); tela.draw_rect(Rect2(o.x - w * 0.5, y, w * _xp_v, 5), Color(LIMA, a)); _txt(Vector2(o.x, y + 24), "Nível %d" % int(Perfil.d.nivel), 18, Color(UiKit.PAPEL, 0.8 * a), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 200)

static func ico_item(k: String) -> String: return {"ch_bramido": "chamariz", "ch_pio": "chama", "ch_grunhido": "chamariz", "ch_presa": "lobo", "binoculo": "binoculo", "telemetro": "telemetro", "odor": "odor", "curativo": "curativo", "barraca": "tenda", "torre": "torre", "mochila": "mochila", "silenciador": "silenciador", "camuflagem": "camuflagem", "botas": "botas"}.get(k, "mochila")

## Bichos marcados que estão à vista: [índice na fauna, ponto na tela].
func _marcados_na_tela(c: Cacador, S: Vector2) -> Array:
	var inv := tela.get_global_transform_with_canvas().affine_inverse(); var l := []
	for i: int in jogo.marcados:
		var b := jogo.fauna.todos[i]
		if not b.no: continue
		var p := b.centro() + Vector3(0, b.alt * 0.75, 0)
		if c.cam.is_position_behind(p): continue
		var s := inv * c.cam.unproject_position(p)
		if s.x >= 0 and s.y >= 0 and s.x <= S.x and s.y <= S.y: l.append([i, s])
	return l

func _marcados(c: Cacador, S: Vector2) -> void:
	for q: Array in _marcados_na_tela(c, S):
		var i: int = q[0]; var s: Vector2 = q[1]; var b := jogo.fauna.todos[i]
		var a := clampf(jogo.marcados[i].t / 20.0, 0.0, 1.0) * 0.9; var cor: Color = [LIMA, UiKit.OURO, UiKit.SANGUE][HUMOR[b.est][1]]; tela.draw_colored_polygon(PackedVector2Array([s + Vector2(-7, -11), s + Vector2(7, -11), s]), Color(cor, a))
		if s.distance_to(S * 0.5) < 120.0 or lente.visible: var d := b.pos.distance_to(c.cam.global_position); _txt(s + Vector2(0, -18), "%s   %s" % [Species.D[b.f.sp].nome, _metros(d) if Perfil.tem("telemetro") else faixa(d)], 19, Color(UiKit.PAPEL, a), UiKit.F_S, HORIZONTAL_ALIGNMENT_CENTER, 400)

## Telêmetro: distância até o que está no centro do binóculo.
func _bino(c: Cacador, S: Vector2) -> void:
	if not Perfil.tem("telemetro"): return
	var o := c.cam.global_position; var b := o - c.cam.global_basis.z * 1200.0; var k := jogo.land.ray(o, b, 4.0); var h := jogo.fauna.raio(o, b); var d := INF
	if k != INF: d = k * 1200.0
	if not h.is_empty(): d = minf(d, h.t)
	tela.draw_rect(Rect2(S * 0.5 - Vector2(13, 13), Vector2(26, 26)), Color(1, 0.2, 0.1, 0.7), false, 1.5); _txt(Vector2(S.x * 0.5, S.y * 0.5 + 44), "%d m" % roundi(d) if d < INF else "sem leitura", 24, Color(1.0, 0.42, 0.25), UiKit.F_B, HORIZONTAL_ALIGNMENT_CENTER, 200)
