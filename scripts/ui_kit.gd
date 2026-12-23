class_name UiKit
## Tema e peças da interface: tinta escura, papel claro e o laranja dos coletes de caça.

const F_B := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const F_S := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const F_M := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")
const F_T := preload("res://assets/fonts/Overpass_wght.ttf")
const TINTA := Color(0.052, 0.060, 0.048)
const PAPEL := Color(0.955, 0.930, 0.860)
const LARANJA := Color(1.0, 0.47, 0.13)
const MUSGO := Color(0.66, 0.82, 0.44)
const SANGUE := Color(0.93, 0.30, 0.22)
const AZUL := Color(0.58, 0.84, 1.0)
const OURO := Color(1.0, 0.82, 0.40)
const FRACO := Color(0.955, 0.930, 0.860, 0.62)
const LINHA := Color(0.955, 0.930, 0.860, 0.14)
static var _ico := {}

static func caixa(c: Color, raio := 4, pad := 14, borda := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(raio); b.set_content_margin_all(pad); b.border_color = borda; b.set_border_width_all(bw); return b

static func tema() -> Theme:
	var t := Theme.new(); t.default_font = F_M; t.default_font_size = 23
	for ty: String in ["Button", "OptionButton"]:
		var n := caixa(Color(PAPEL, 0.08), 3, 9); n.content_margin_left = 18; n.content_margin_right = 18; var h := n.duplicate() as StyleBoxFlat; h.bg_color = Color(PAPEL, 0.20); var p := n.duplicate() as StyleBoxFlat; p.bg_color = LARANJA; var d := n.duplicate() as StyleBoxFlat; d.bg_color = Color(PAPEL, 0.035)
		t.set_stylebox("normal", ty, n); t.set_stylebox("hover", ty, h); t.set_stylebox("pressed", ty, p); t.set_stylebox("hover_pressed", ty, p); t.set_stylebox("disabled", ty, d); t.set_stylebox("focus", ty, caixa(Color(0, 0, 0, 0), 3, 9, LARANJA, 2)); t.set_color("font_color", ty, PAPEL); t.set_color("font_hover_color", ty, Color.WHITE); t.set_color("font_pressed_color", ty, TINTA); t.set_color("font_hover_pressed_color", ty, TINTA); t.set_color("font_disabled_color", ty, Color(PAPEL, 0.42)); t.set_font("font", ty, F_S)
	t.set_stylebox("normal", "LineEdit", caixa(Color(0, 0, 0, 0.42), 3, 10, LINHA, 1)); t.set_stylebox("focus", "LineEdit", caixa(Color(0, 0, 0, 0.0), 3, 10, LARANJA, 2)); t.set_stylebox("read_only", "LineEdit", caixa(Color(0, 0, 0, 0.25), 3, 10, LINHA, 1)); t.set_color("font_color", "LineEdit", PAPEL); t.set_stylebox("panel", "PanelContainer", caixa(Color(TINTA, 0.90), 5, 22, LINHA, 1)); t.set_stylebox("panel", "PopupMenu", caixa(Color(0.075, 0.085, 0.068, 0.99), 3, 8, LINHA, 1)); t.set_stylebox("hover", "PopupMenu", caixa(Color(PAPEL, 0.16), 2, 4)); t.set_color("font_color", "PopupMenu", PAPEL)
	t.set_color("font_color", "Label", PAPEL); t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10); t.set_constant("h_separation", "GridContainer", 12); t.set_constant("v_separation", "GridContainer", 12)
	var g := caixa(Color(PAPEL, 0.30), 3, 0); var gh := caixa(LARANJA, 3, 0); var tr := caixa(Color(PAPEL, 0.05), 3, 4)
	for ty: String in ["VScrollBar", "HScrollBar"]: t.set_stylebox("grabber", ty, g); t.set_stylebox("grabber_highlight", ty, gh); t.set_stylebox("grabber_pressed", ty, gh); t.set_stylebox("scroll", ty, tr)
	var sl := caixa(Color(PAPEL, 0.16), 3, 0); sl.content_margin_top = 3; sl.content_margin_bottom = 3; var sa := caixa(LARANJA, 3, 0); t.set_stylebox("slider", "HSlider", sl); t.set_stylebox("grabber_area", "HSlider", sa); t.set_stylebox("grabber_area_highlight", "HSlider", sa)
	return t

static func rotulo(s: String, tam := 23, c := PAPEL, f: Font = F_M) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", tam); l.add_theme_color_override("font_color", c); l.add_theme_font_override("font", f); return l

## Parágrafo que quebra linha.
static func texto(s: String, tam := 18, c := Color(0.955, 0.930, 0.860, 0.82), larg := 0.0) -> Label:
	var l := rotulo(s, tam, c, F_T); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_theme_constant_override("line_spacing", 4); if larg > 0.0: l.custom_minimum_size.x = larg
	return l

static func botao(s: String, cb: Callable, forte := false, icone := "") -> Button:
	var b := Button.new(); b.text = s; b.pressed.connect(func() -> void: Som.tocar("botao", -10.0))
	if cb.is_valid(): b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void: if not b.disabled: Som.tocar("passa", -20.0))
	if icone != "": b.icon = ico(icone); b.add_theme_constant_override("icon_max_width", 24); b.add_theme_constant_override("h_separation", 10); b.add_theme_color_override("icon_normal_color", PAPEL if not forte else TINTA); b.add_theme_color_override("icon_hover_color", Color.WHITE if not forte else TINTA); b.add_theme_color_override("icon_pressed_color", TINTA); b.add_theme_color_override("icon_disabled_color", Color(PAPEL, 0.4))
	if forte:
		var n := caixa(LARANJA, 3, 11); n.content_margin_left = 24; n.content_margin_right = 24; var h := n.duplicate() as StyleBoxFlat; h.bg_color = LARANJA.lightened(0.22); var d := n.duplicate() as StyleBoxFlat; d.bg_color = Color(LARANJA, 0.22)
		b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", h); b.add_theme_stylebox_override("disabled", d); b.add_theme_stylebox_override("focus", caixa(Color(0, 0, 0, 0), 3, 11, PAPEL, 2)); b.add_theme_font_override("font", F_B); b.add_theme_font_size_override("font_size", 27)
		for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, TINTA)
	return b

static func ico(n: String) -> Texture2D:
	if not _ico.has(n): var p := "res://assets/ui/ico/%s.svg" % n; _ico[n] = load(p) if ResourceLoader.exists(p) else null
	return _ico[n]

static func imagem(n: String) -> Texture2D:
	if not _ico.has(n): var p := "res://assets/ui/%s" % n; _ico[n] = load(p) if ResourceLoader.exists(p) else null
	return _ico[n]

static func figura(t: Texture2D, tam: Vector2, c := Color.WHITE, enche := false) -> TextureRect:
	var r := TextureRect.new(); r.texture = t; r.custom_minimum_size = tam; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if enche else TextureRect.STRETCH_KEEP_ASPECT_CENTERED; r.modulate = c; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r

static var _silh: ShaderMaterial
static func silhueta() -> ShaderMaterial:
	if not _silh: _silh = ShaderMaterial.new(); _silh.shader = load("res://shaders/silhueta.gdshader")
	return _silh

## Foco para teclado e controle, só se a tela ainda estiver aberta quando chegar a vez.
static func foca(c: Control) -> void: _foca.call_deferred(c)
static func _foca(c: Control) -> void: if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree(): c.grab_focus()

static func icone(n: String, tam := 24, c := PAPEL) -> TextureRect: return figura(ico(n), Vector2(tam, tam), c)

static func linha(nome: String, c: Control, w := 230) -> HBoxContainer:
	var h := HBoxContainer.new(); var l := rotulo(nome, 21, FRACO); l.custom_minimum_size.x = w; h.add_child(l); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(c); return h

static func escolha(itens: Array, sel: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i: Variant in itens: o.add_item(str(i))
	o.selected = sel; o.item_selected.connect(cb); o.get_popup().add_theme_font_size_override("font_size", 22); return o

static func barra(v: float, w := 160.0, c := LARANJA, h := 8.0) -> Control:
	var b := ColorRect.new(); b.color = Color(PAPEL, 0.13); b.custom_minimum_size = Vector2(w, h); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var f := ColorRect.new(); f.color = c; f.size = Vector2(w * clampf(v, 0.0, 1.0), h); b.add_child(f); return b

static func limpar(n: Node) -> void:
	for c in n.get_children(): n.remove_child(c); c.queue_free()

static func caixa_v(sep := 10) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func caixa_h(sep := 10) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); return h

static func painel(c := Color(0.052, 0.060, 0.048, 0.90), pad := 18, raio := 5, borda := LINHA) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", caixa(c, raio, pad, borda, 1 if borda.a > 0.0 else 0)); return p

static func rolagem(filho: Control, tam := Vector2.ZERO) -> ScrollContainer:
	var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.custom_minimum_size = tam; filho.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(filho); return s

static func tecla(s: String) -> PanelContainer:
	var p := PanelContainer.new(); var b := caixa(Color(PAPEL, 0.92), 3, 2); b.content_margin_left = 8; b.content_margin_right = 8; p.add_theme_stylebox_override("panel", b); p.add_child(rotulo(s, 20, TINTA, F_B)); return p

static func cheio(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c
