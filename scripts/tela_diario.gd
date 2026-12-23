class_name TelaDiario
extends RefCounted
## Diário do caçador: missões, espécies, habilidades, mochila, caçadas, conquistas e números.

const ABAS := [["missoes", "Missões", "missao"], ["especies", "Espécies", "pata"], ["hab", "Habilidades", "estrela"], ["cacadas", "Caçadas", "trofeu"], ["conq", "Conquistas", "medalha"], ["num", "Números", "relogio"]]

static func nova(t: Telas) -> Control:
	var aba := str(t.args.get("aba", t.sel.get("diario", "missoes"))); t.args.erase("aba"); t.sel.diario = aba; var ab := ABAS.duplicate(true)
	if int(Perfil.d.pontos) > 0: ab[2].append("(%d)" % int(Perfil.d.pontos))
	var q := t.moldura("Diário", "", ab, aba, func(k: String) -> void: t.sel.diario = k; t.atualizar()); var c: Control = q[1]
	match aba:
		"missoes": c.add_child(_missoes(t))
		"especies": c.add_child(_especies(t))
		"hab": c.add_child(_hab(t))
		"cacadas": c.add_child(_cacadas(t))
		"conq": c.add_child(_conq())
		"num": c.add_child(_num())
	return q[0]

static func _missoes(t: Telas) -> Control:
	var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; var b: String = t.jogo.bioma if t.jogo else Cfg.last_map; var a := UiKit.painel(); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); var v := UiKit.caixa_v(10); v.add_child(UiKit.rotulo("%s, %s" % [Contratos.GUARDA[b], Textos.MAPAS[b].na], 28, UiKit.PAPEL, UiKit.F_B)); var f := int(Perfil.mapa(b).fase); var l: Array = Contratos.HIST[b]
	for i in l.size():
		var m: Dictionary = l[i]; var x := UiKit.caixa_h(12); var feito := i < f; var agora := i == f; x.add_child(UiKit.icone("ok" if feito else ("missao" if agora else "cadeado"), 26, UiKit.MUSGO if feito else (UiKit.LARANJA if agora else Color(UiKit.PAPEL, 0.3)))); var w := UiKit.caixa_v(2); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; w.add_child(UiKit.rotulo(m.t if i <= f else "Missão %d" % (i + 1), 25, UiKit.PAPEL if i <= f else Color(UiKit.PAPEL, 0.4), UiKit.F_S))
		if agora: w.add_child(UiKit.texto(m.tx, 18)); w.add_child(UiKit.texto(Contratos.andamento(b), 18, UiKit.OURO)); w.add_child(UiKit.rotulo("%s e %d de experiência" % [Perfil.reais(m.pr), int(m.xp)], 20, UiKit.MUSGO, UiKit.F_S))
		x.add_child(w); v.add_child(x)
	a.add_child(UiKit.rolagem(v)); var c := UiKit.painel(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(c); var z := UiKit.caixa_v(12); c.add_child(z); z.add_child(UiKit.rotulo("Contratos abertos", 28, UiKit.PAPEL, UiKit.F_B)); z.add_child(contratos(t, b, false)); return h

## Lista de contratos; no posto dá para trocar por outros.
static func contratos(t: Telas, b: String, troca: bool) -> Control:
	var v := UiKit.caixa_v(10); var n := 0
	for q: Dictionary in Perfil.d.contratos:
		if q.b != b: continue
		n += 1; var p := UiKit.painel(Color(UiKit.PAPEL, 0.05), 14, 4); var h := UiKit.caixa_h(14); p.add_child(h); var im := UiKit.imagem("bichos/%s.png" % q.sp[0]) if not (q.sp as Array).is_empty() else null; if im: h.add_child(UiKit.figura(im, Vector2(92, 62)))
		var w := UiKit.caixa_v(3); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; w.add_child(UiKit.texto(q.t, 19, UiKit.PAPEL)); var g := UiKit.caixa_h(16); g.add_child(UiKit.rotulo(Perfil.reais(q.pr), 22, UiKit.MUSGO, UiKit.F_S)); g.add_child(UiKit.rotulo("%d de experiência" % int(q.xp), 20, UiKit.LARANJA)); g.add_child(UiKit.rotulo("%d de %d" % [int(q.tem), int(q.n)], 20, UiKit.FRACO)); w.add_child(g); h.add_child(w)
		if troca: var x := UiKit.botao("Trocar", func() -> void: _trocar(t, q, b), false, "recarga"); x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; x.tooltip_text = "Troca este pedido por outro. Custa R$ 40."; x.disabled = int(Perfil.d.dinheiro) < 40; h.add_child(x)
		v.add_child(p)
	if n == 0: v.add_child(UiKit.texto("Os contratos aparecem quando você entra no mapa.", 18, UiKit.FRACO))
	return v

static func _trocar(t: Telas, q: Dictionary, b: String) -> void:
	if not Perfil.pagar(40): return
	Perfil.d.contratos.erase(q); Contratos.repor(b); t.atualizar()

static func _especies(t: Telas) -> Control:
	var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; var li := GridContainer.new(); li.columns = 2; li.add_theme_constant_override("h_separation", 6); li.add_theme_constant_override("v_separation", 6); var at := str(t.sel.get("sp", Contratos.FAUNA[t.jogo.bioma if t.jogo else Cfg.last_map][0]))
	for sp: String in Species.D:
		var viu: bool = Perfil.d.diario.has(sp); var b := UiKit.botao(Species.D[sp].nome if viu else "", func() -> void: t.sel.sp = sp; t.atualizar()); b.toggle_mode = true; b.set_pressed_no_signal(sp == at); if viu: b.icon = UiKit.imagem("bichos/%s.png" % sp)
		b.expand_icon = false; b.add_theme_constant_override("icon_max_width", 64); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(214, 58); b.add_theme_font_size_override("font_size", 19); b.clip_text = true
		if not viu:
			var x := UiKit.caixa_h(8); UiKit.cheio(x); x.offset_left = 10; x.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(x); var fi := UiKit.figura(UiKit.imagem("bichos/%s.png" % sp), Vector2(64, 44)); fi.material = UiKit.silhueta(); x.add_child(fi)
			var nm := UiKit.rotulo("?", 22, UiKit.TINTA if sp == at else UiKit.FRACO); nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; x.add_child(nm)
		li.add_child(b)
	var lp := UiKit.painel(Color(UiKit.TINTA, 0.9), 12); lp.custom_minimum_size.x = 480; lp.add_child(UiKit.rolagem(li)); h.add_child(lp); var e: Dictionary = Species.D[at]; var viu: bool = Perfil.d.diario.has(at); var q: Dictionary = Perfil.d.diario.get(at, {})
	var m := UiKit.caixa_v(12); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(m); var p := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.size_flags_stretch_ratio = 1.1; m.add_child(p)
	if viu: p.add_child(Vitrine.new(Vector2(300, 240)).bicho({"sp": at, "macho": true, "q": 0.85, "peso": lerpf(e.mp[0], e.mp[1], 0.8), "score": lerpf(e.tr[2], e.tr[3], 0.85), "raro": "", "lenda": false, "seed": 7}))
	else: var cx := CenterContainer.new(); cx.add_child(UiKit.icone("olho", 90, Color(UiKit.PAPEL, 0.15))); p.add_child(cx)
	var d := UiKit.painel(Color(UiKit.TINTA, 0.92), 20); d.size_flags_vertical = Control.SIZE_EXPAND_FILL; m.add_child(d); var c := UiKit.caixa_h(26); d.add_child(c); var v := UiKit.caixa_v(6); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.size_flags_stretch_ratio = 1.3; c.add_child(v)
	if not viu: v.add_child(UiKit.rotulo("Espécie desconhecida", 32, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.texto("Observe com o binóculo ou examine um rastro para anotar esta espécie.", 18)); return h
	v.add_child(UiKit.rotulo(e.nome, 36, UiKit.PAPEL, UiKit.F_B)); v.add_child(UiKit.texto(Textos.BICHOS[at], 18)); v.add_child(Telas.espaco(2)); var onde := []; for b: String in Contratos.FAUNA: if at in Contratos.FAUNA[b]: onde.append(Textos.MAPAS[b].nome)
	v.add_child(TelaColheita.par("Onde vive", ", ".join(onde))); var ch := []; for i: String in Armas.ITENS: if Armas.ITENS[i].get("cham", "") in e.at: ch.append(str(Armas.ITENS[i].cham))
	v.add_child(TelaColheita.par("Chamariz", ", ".join(ch) if not ch.is_empty() else "nenhum funciona")); v.add_child(TelaColheita.par("Perigo", ["foge sempre", "revida ferido", "ataca"][int(e.peri)], [UiKit.MUSGO, UiKit.OURO, UiKit.SANGUE][int(e.peri)]))
	var w := UiKit.caixa_v(6); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(w); w.add_child(TelaColheita.par("Classe", "%d, %s" % [int(e.cl), str(Species.PESO_CLASSE[int(e.cl)]).to_lower()])); w.add_child(TelaColheita.par("Peso", "%d a %d kg" % [int(minf(e.mp[0], e.fp[0])), int(e.mp[1])])); var ms := []
	for k: String in Armas.MUN: if int(Armas.MUN[k].cl[0]) <= int(e.cl) and int(e.cl) <= int(Armas.MUN[k].cl[1]): var cp := str(Armas.MUN[k].nome).get_slice(" ", 0); if not cp in ms: ms.append(cp)
	w.add_child(TelaColheita.par("Calibres certos", ", ".join(ms))); w.add_child(Telas.espaco(2)); w.add_child(TelaColheita.par("Abates", str(int(q.abates)))); w.add_child(TelaColheita.par("Melhor troféu", TelaColheita.num(q.melhor) if float(q.melhor) > 0.0 else "nenhum")); w.add_child(TelaColheita.par("Maior peso", TelaColheita.kg(q.peso) if float(q.peso) > 0.0 else "nenhum")); w.add_child(TelaColheita.par("Tiro mais longo", "%d m" % roundi(q.dist))); var g := UiKit.caixa_h(12)
	for i in range(1, 6): var x := UiKit.caixa_h(3); x.add_child(Telas.medalha(i, 26)); x.add_child(UiKit.rotulo(str(int(q.med[i])), 22, UiKit.PAPEL if int(q.med[i]) > 0 else Color(UiKit.PAPEL, 0.35))); g.add_child(x)
	w.add_child(g); return h

static func _hab(t: Telas) -> Control:
	var v := UiKit.caixa_v(12); v.size_flags_vertical = Control.SIZE_EXPAND_FILL; var n := int(Perfil.d.pontos); v.add_child(UiKit.rotulo("Você tem %d ponto%s para gastar. Cada nível dá mais um." % [n, "" if n == 1 else "s"], 23, UiKit.LARANJA if n > 0 else UiKit.FRACO)); var g := GridContainer.new(); g.columns = 3; g.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(g)
	for k: String in Perfil.HAB:
		var q: Dictionary = Perfil.HAB[k]; var a := Perfil.hab(k); var p := UiKit.painel(Color(UiKit.TINTA, 0.90), 16, 5, Color(UiKit.LARANJA, 0.6) if a > 0 else UiKit.LINHA); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; g.add_child(p); var h := UiKit.caixa_h(14); p.add_child(h); var i := UiKit.icone(q.ico, 46, UiKit.LARANJA if a > 0 else Color(UiKit.PAPEL, 0.55)); h.add_child(i); var w := UiKit.caixa_v(3); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; w.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(w); w.add_child(UiKit.rotulo(q.nome, 24, UiKit.PAPEL, UiKit.F_S)); w.add_child(UiKit.texto(q.txt, 16)); var bl := UiKit.caixa_h(5)
		for j in int(q.max): var r := ColorRect.new(); r.color = UiKit.LARANJA if j < a else Color(UiKit.PAPEL, 0.16); r.custom_minimum_size = Vector2(34, 7); bl.add_child(r)
		w.add_child(bl); var b := UiKit.botao("", func() -> void: _sobe(t, k), n > 0 and a < int(q.max), "mais" if a < int(q.max) else "ok"); b.disabled = n < 1 or a >= int(q.max); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	var l := UiKit.caixa_h(12); v.add_child(l)
	for c: String in Perfil.PERICIAS:
		var m := Perfil.pericia(c); var pt := Perfil.pontos_pericia(c); var fim := m >= Perfil.DEGRAUS.size() - 1; var p := UiKit.painel(Color(UiKit.TINTA, 0.90), 12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_child(p); var h := UiKit.caixa_h(12); p.add_child(h); h.add_child(UiKit.icone(Perfil.PERICIAS[c][1], 34, UiKit.OURO if m > 0 else Color(UiKit.PAPEL, 0.55))); var w := UiKit.caixa_v(3); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(w)
		w.add_child(UiKit.rotulo("%s: perícia %d" % [Perfil.PERICIAS[c][0], m], 20, UiKit.PAPEL, UiKit.F_S)); var b := ProgressBar.new(); b.show_percentage = false; b.custom_minimum_size.y = 7; b.max_value = 1.0; b.value = 1.0 if fim else (pt - int(Perfil.DEGRAUS[m])) / float(int(Perfil.DEGRAUS[m + 1]) - int(Perfil.DEGRAUS[m])); w.add_child(b)
	return v

static func _sobe(t: Telas, k: String) -> void:
	if Perfil.subir_hab(k): Som.tocar("nivel", -8.0)
	if t.jogo: t.jogo.rastro.alcance = 34.0 + 9.0 * Perfil.hab("rastro")
	t.atualizar.call_deferred()

static func _cacadas(t: Telas) -> Control:
	var v := UiKit.caixa_v(6); if (Perfil.d.colheitas as Array).is_empty(): v.add_child(UiKit.texto("Nenhuma caça recolhida ainda. Elas vão aparecer aqui com peso, medalha, distância e valor.", 19, UiKit.FRACO))
	for r: Dictionary in Perfil.d.colheitas:
		var h := UiKit.caixa_h(16); h.add_child(Telas.medalha(int(r.med), 34)); var im := UiKit.imagem("bichos/%s.png" % r.sp); h.add_child(UiKit.figura(im, Vector2(78, 50))); var a := UiKit.caixa_v(-2); a.custom_minimum_size.x = 300; a.add_child(UiKit.rotulo(Species.nome(r) + (" lendário" if r.lenda else ""), 23, UiKit.PAPEL, UiKit.F_S)); a.add_child(UiKit.rotulo("%s, %s%s" % [Textos.MAPAS[r.bioma].nome, Jogo.hm(snappedf(float(r.hora), 0.25)), "" if str(r.raro) == "" else ", " + str(Species.RAROS[r.raro]).to_lower()], 18, UiKit.FRACO)); h.add_child(a)
		for c: Array in [[TelaColheita.kg(r.peso), 130], ["%s pontos" % TelaColheita.num(r.score) if float(r.score) > 0.0 else "sem troféu", 160], ["%d m" % roundi(r.dist), 100], [Armas.MUN[r.arma].nome if Armas.MUN.has(r.arma) else "", 260], [Perfil.reais(r.valor), 120]]: var l := UiKit.rotulo(c[0], 21, UiKit.PAPEL); l.custom_minimum_size.x = c[1]; h.add_child(l)
		v.add_child(h)
	var p := UiKit.painel(); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.add_child(UiKit.rolagem(v)); return p

static func _conq() -> Control:
	var g := GridContainer.new(); g.columns = 3
	for k: String in Conquistas.L:
		var q: Array = Conquistas.L[k]; var ok: bool = k in Perfil.d.conquistas; var p := UiKit.painel(Color(UiKit.TINTA, 0.90), 14, 5, Color(UiKit.OURO, 0.7) if ok else UiKit.LINHA); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(p); var h := UiKit.caixa_h(14); p.add_child(h); h.add_child(UiKit.icone(q[3], 42, UiKit.OURO if ok else Color(UiKit.PAPEL, 0.25))); var w := UiKit.caixa_v(1); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(w); w.add_child(UiKit.rotulo(q[0], 23, UiKit.PAPEL if ok else Color(UiKit.PAPEL, 0.7), UiKit.F_S)); w.add_child(UiKit.texto(q[1], 16)); w.add_child(UiKit.rotulo("Recebido" if ok else Perfil.reais(q[2]), 18, UiKit.MUSGO))
	var s := UiKit.rolagem(g); return s

static func _num() -> Control:
	var s: Dictionary = Perfil.d.stats; var v := UiKit.caixa_v(9); var h := int(float(s.tempo) / 3600.0); var mi := int(fmod(float(s.tempo) / 60.0, 60.0)); var tiros := maxi(int(s.tiros), 1)
	for l: Array in [["Tempo de caçada", "%d h %02d min" % [h, mi]], ["Animais abatidos", str(int(s.abates))], ["Abatidos com um só tiro", str(int(s.get("limpos", 0)))], ["Espécies abatidas", "%d de %d" % [Telas._especies(), Species.D.size()]], ["Feras abatidas", str(int(s.feras))], ["Tiros disparados", str(int(s.tiros))], ["Tiros certos", "%d (%d%%)" % [int(s.acertos), mini(roundi(100.0 * int(s.acertos) / tiros), 100)]], ["Tiro certo mais longo", "%d m" % roundi(s.maior)], ["Distância a pé", Telas.km(float(s.andou))], ["Rastros examinados", str(int(s.rastros))], ["Contratos cumpridos", str(int(s.get("contratos", 0)))], ["Dinheiro ganho", Perfil.reais(s.ganhou)], ["Desmaios", str(int(s.desmaios))], ["Fotos", str(int(s.fotos))]]: v.add_child(TelaColheita.par(l[0], l[1]))
	var p := UiKit.painel(); p.custom_minimum_size.x = 640; p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; p.add_child(v); return p
