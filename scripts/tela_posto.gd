class_name TelaPosto
extends RefCounted
## Posto: loja, equipamento, contratos, garagem, descanso e viagem.

const ABAS := [["loja", "Loja", "loja"], ["equipar", "Equipar", "mochila"], ["contratos", "Contratos", "contrato"], ["garagem", "Garagem", "carro"], ["dormir", "Dormir", "cama"], ["viajar", "Viajar", "viagem"]]
const LOJA := [["arma", "Armas", "arma"], ["mun", "Munição", "municao"], ["luneta", "Lunetas", "luneta"], ["item", "Equipamentos", "mochila"], ["veic", "Veículos", "carro"]]

static func nova(t: Telas) -> Control:
	var aba := str(t.sel.get("posto", "loja")); var s: Dictionary = t.args.s; var q := t.moldura(s.nome, "", ABAS, aba, func(k: String) -> void: t.sel.posto = k; t.atualizar()); var c: Control = q[1]
	match aba:
		"loja": c.add_child(_loja(t))
		"equipar": c.add_child(_equipar(t))
		"contratos": var p := UiKit.painel(); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; var v := UiKit.caixa_v(12); v.add_child(UiKit.texto("Pedidos dos moradores e da administração do parque. Valem para qualquer arma, a não ser que o pedido diga outra coisa.", 18, UiKit.FRACO)); v.add_child(TelaDiario.contratos(t, t.jogo.bioma, true)); p.add_child(v); c.add_child(p)
		"garagem": c.add_child(_garagem(t, s))
		"dormir": var p := UiKit.painel(); p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; p.add_child(t.bloco_descanso(t.args.get("onde", s))); c.add_child(p)
		"viajar": var p := UiKit.painel(); p.custom_minimum_size.x = 560; p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; p.add_child(t.bloco_viagem(s.n)); c.add_child(p)
	return q[0]

# ------------------------------------------------------------------ loja
static func _dados(tipo: String) -> Dictionary: return {"arma": Armas.ARMAS, "luneta": Armas.LUNETAS, "item": Armas.ITENS, "mun": Armas.MUN, "veic": Armas.VEICULOS}[tipo]

## Munições das armas que o jogador tem vêm primeiro.
static func _lista(tipo: String) -> Array:
	var d := _dados(tipo); var k: Array = d.keys()
	if tipo == "arma": k = Armas.ORDEM.duplicate()
	if tipo == "mun":
		var meus := []; for a: String in Perfil.d.armas: for m: String in Armas.ARMAS[a].mun: if not m in meus: meus.append(m)
		k = meus + k.filter(func(m: String) -> bool: return not m in meus)
	return k

static func _loja(t: Telas) -> Control:
	var tipo := str(t.sel.get("loja", "arma")); var h := UiKit.caixa_h(16); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; var e := UiKit.caixa_v(8); e.custom_minimum_size.x = 520; h.add_child(e); var ab := UiKit.caixa_h(4); e.add_child(ab)
	for q: Array in LOJA: var b := UiKit.botao(q[1], func() -> void: t.sel.loja = q[0]; t.atualizar()); b.toggle_mode = true; b.set_pressed_no_signal(q[0] == tipo); b.add_theme_font_size_override("font_size", 20); ab.add_child(b)
	var d := _dados(tipo); var li := UiKit.caixa_v(4); var ids := _lista(tipo); var at := str(t.sel.get("loja_" + tipo, ids[0])); if not at in ids: at = ids[0]
	for id: String in ids:
		var q: Dictionary = d[id]; var tem := Perfil.tem(id) if tipo != "mun" else false; var trav := int(q.get("nv", 1)) > int(Perfil.d.nivel); var b := Button.new(); b.toggle_mode = true; b.set_pressed_no_signal(id == at); b.custom_minimum_size.y = 58; b.pressed.connect(func() -> void: Som.tocar("botao", -10.0); t.sel["loja_" + tipo] = id; t.atualizar()); li.add_child(b); var x := UiKit.caixa_h(12); UiKit.cheio(x); x.offset_left = 14; x.offset_right = -16; x.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(x); var cor := UiKit.TINTA if id == at else (UiKit.PAPEL if not trav else Color(UiKit.PAPEL, 0.4)); var im := UiKit.imagem("itens/%s.png" % id)
		x.add_child(UiKit.figura(im, Vector2(96, 46), Color.WHITE if not trav else Color(1, 1, 1, 0.45)) if im else UiKit.icone(Hud.ico_item(id) if tipo == "item" else "municao", 34, cor)); var nm := UiKit.rotulo(q.nome, 23, cor, UiKit.F_S); nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; x.add_child(nm); x.add_child(Telas.cresce()); var dir := ""
		if tipo == "mun": dir = "%d" % Perfil.municao(id)
		elif tem and not q.has("uso"): dir = "Seu"
		elif q.has("uso") and Perfil.qtd(id) > 0: dir = "Tem %d" % Perfil.qtd(id)
		elif trav: dir = "Nível %d" % int(q.nv)
		else: dir = Perfil.reais(q.pr)
		var r := UiKit.rotulo(dir, 21, cor if id == at else (UiKit.MUSGO if tem else cor)); r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; x.add_child(r)
		for c: Node in x.get_children(): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lp := UiKit.painel(Color(UiKit.TINTA, 0.9), 10); lp.size_flags_vertical = Control.SIZE_EXPAND_FILL; lp.add_child(UiKit.rolagem(li)); e.add_child(lp); h.add_child(_produto(t, tipo, at)); return h

static func _medidor(n: String, v: float, txt: String) -> Control:
	var h := UiKit.caixa_h(10); var l := UiKit.rotulo(n, 20, UiKit.FRACO); l.custom_minimum_size.x = 130; h.add_child(l); h.add_child(UiKit.barra(v, 190)); h.add_child(UiKit.rotulo(txt, 20)); return h

static func _produto(t: Telas, tipo: String, id: String) -> Control:
	var q: Dictionary = _dados(tipo)[id]; var v := UiKit.caixa_v(12); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var p := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(p); var vt: Vitrine = null
	match tipo:
		"arma": vt = Vitrine.new(Vector2(300, 220)).arma(id)
		"luneta": vt = Vitrine.new(Vector2(300, 220)).arma(Armas.luneta_modelo(id))
		"mun": vt = Vitrine.new(Vector2(300, 220)).municao(id)
		"veic": vt = Vitrine.new(Vector2(300, 220)).veiculo(id)
		"item": if id in ["barraca", "torre"]: vt = Vitrine.new(Vector2(300, 220)).veiculo(PropLib.montavel(id))
	if vt: p.add_child(vt)
	else: var cx := CenterContainer.new(); cx.add_child(UiKit.icone(Hud.ico_item(id), 150, UiKit.LARANJA)); p.add_child(cx)
	var d := UiKit.painel(Color(UiKit.TINTA, 0.92), 20); v.add_child(d); var h := UiKit.caixa_h(24); d.add_child(h); var a := UiKit.caixa_v(6); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); a.add_child(UiKit.rotulo(q.nome, 34, UiKit.PAPEL, UiKit.F_B))
	match tipo:
		"arma":
			a.add_child(UiKit.texto(q.txt, 18)); var m: String = q.mun[0]; var e := Armas.energia(m, _vel(m, 100.0 if q.tipo != "arco" else 30.0)) * float(Armas.MUN[m].get("bagos", 1)); a.add_child(_medidor("Energia", e / 5200.0, ("%d J a 100 m" if q.tipo != "arco" else "%d J a 30 m") % roundi(e))); a.add_child(_medidor("Precisão", 1.0 - float(q.disp) / 0.14, "%s cm a 100 m" % TelaColheita.num(tan(deg_to_rad(float(q.disp))) * 10000.0 * 2.0))); a.add_child(_medidor("Coice", float(q.recuo) / 4.6, "")); a.add_child(_medidor("Barulho", float(q.som) / 760.0, "ouvido a %d m" % int(q.som))); var cp := []; for k: String in q.mun: cp.append(Armas.MUN[k].nome)
			a.add_child(UiKit.texto("Cabe%s %d. Munição: %s." % ["" if int(q.pente) == 1 else "m", int(q.pente), ", ".join(cp)], 17, UiKit.FRACO))
		"mun":
			a.add_child(UiKit.texto("Para bichos de classe %d%s. Caixa com %d. Você tem %d." % [int(q.cl[0]), "" if q.cl[0] == q.cl[1] else " a %d" % int(q.cl[1]), int(q.n), Perfil.municao(id)], 18)); var ds: Array = [50, 100, 150, 200, 300] if not q.has("flecha") else [20, 30, 40, 50, 60]
			if q.has("bagos"): ds = [15, 25, 35, 45, 60]
			a.add_child(_tabela(id, ds)); var em := []; for k: String in Perfil.d.armas: if id in Armas.ARMAS[k].mun: em.append(Armas.ARMAS[k].nome)
			a.add_child(UiKit.texto("Serve na sua %s." % " e ".join(em) if not em.is_empty() else "Nenhuma arma sua usa esta munição.", 17, UiKit.MUSGO if not em.is_empty() else UiKit.OURO))
		"luneta":
			a.add_child(UiKit.texto(q.txt, 18)); var z := []
			for x: float in q.z: z.append("%dx" % int(x))
			a.add_child(UiKit.texto("Aumentos: %s. Monte na aba Equipar." % ", ".join(z), 17, UiKit.FRACO))
		_: a.add_child(UiKit.texto(q.txt, 18))
	var b := UiKit.caixa_v(8); b.alignment = BoxContainer.ALIGNMENT_END; b.custom_minimum_size.x = 220; h.add_child(b); var trav := int(q.get("nv", 1)) > int(Perfil.d.nivel); var ja := tipo != "mun" and not q.has("uso") and Perfil.tem(id); b.add_child(UiKit.rotulo(Perfil.reais(q.pr), 34, UiKit.MUSGO if int(Perfil.d.dinheiro) >= int(q.pr) else UiKit.SANGUE, UiKit.F_B)); var bt := UiKit.botao("Você já tem" if ja else ("Libera no nível %d" % int(q.nv) if trav else ("Falta dinheiro" if int(Perfil.d.dinheiro) < int(q.pr) else "Comprar")), Callable(), true, "ok" if ja else ("cadeado" if trav else "dinheiro")); bt.disabled = ja or trav or int(Perfil.d.dinheiro) < int(q.pr)
	bt.pressed.connect(func() -> void: _compra(t, tipo, id)); b.add_child(bt); return v

static func _compra(t: Telas, tipo: String, id: String) -> void:
	var r := Perfil.comprar(tipo, id)
	if r != "": t.nota(r); Som.tocar("nao", -6.0); return
	Som.tocar("dinheiro", -3.0); t.nota("Comprado: " + str(_dados(tipo)[id].nome)); Conquistas.checar()
	if tipo == "veic": t.sel.posto = "garagem"
	if tipo == "arma" and not id in Perfil.d.equip: t.nota("%s comprada. Coloque na mochila na aba Equipar." % Armas.ARMAS[id].nome)
	t.atualizar.call_deferred()

## Velocidade restante a uma distância.
static func _vel(m: String, dist: float) -> float:
	var p := Vector3.ZERO; var v := Vector3(0, 0, -float(Armas.MUN[m].v0))
	for i in 3000:
		var n := Armas.passo(p, v, Vector3.ZERO, Armas.MUN[m].cb, 0.002); p = n[0]; v = n[1]
		if -p.z >= dist: break
	return v.length()

## Queda em cm com a arma zerada na segunda distância.
static func _tabela(m: String, ds: Array) -> Control:
	var q: Dictionary = Armas.MUN[m]; var g := GridContainer.new(); g.columns = ds.size() + 1; g.add_theme_constant_override("h_separation", 22); g.add_theme_constant_override("v_separation", 2); var z := float(ds[1]); var ang := Armas.angulo_zero(m, z, 0.04); var qd := []; var en := []; var p := Vector3(0, -0.04, 0); var v := Vector3(0, sin(ang), -cos(ang)) * float(q.v0); var i := 0
	for k in 6000:
		var a := p; var n := Armas.passo(p, v, Vector3.ZERO, q.cb, 0.002); p = n[0]; v = n[1]
		while i < ds.size() and -p.z >= float(ds[i]): var f := (float(ds[i]) + a.z) / maxf(a.z - p.z, 0.0001); qd.append(lerpf(a.y, p.y, f) * 100.0); en.append(Armas.energia(m, v.length()) * float(q.get("bagos", 1))); i += 1
		if i >= ds.size(): break
	g.add_child(UiKit.rotulo("", 18)); for d: int in ds: g.add_child(UiKit.rotulo("%d m" % d, 19, UiKit.FRACO))
	g.add_child(UiKit.rotulo("Queda", 19, UiKit.FRACO)); for x: float in qd: g.add_child(UiKit.rotulo("%s cm" % ("%+d" % roundi(x) if absf(x) >= 0.5 else "0"), 20))
	while g.get_child_count() < (ds.size() + 1) * 2: g.add_child(UiKit.rotulo("", 18))
	g.add_child(UiKit.rotulo("Energia", 19, UiKit.FRACO)); for x: float in en: g.add_child(UiKit.rotulo("%d J" % roundi(x), 20))
	return g

# ------------------------------------------------------------------ equipar
static func _equipar(t: Telas) -> Control:
	var h := UiKit.caixa_h(16); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; var e := UiKit.painel(Color(UiKit.TINTA, 0.9), 16); e.custom_minimum_size.x = 420; h.add_child(e); var ev := UiKit.caixa_v(8); e.add_child(ev); ev.add_child(UiKit.rotulo("Na mochila", 26, UiKit.PAPEL, UiKit.F_B)); var vg := int(t.sel.get("vaga", 0))
	for i in 4:
		var pode := i < Perfil.vagas(); var a := str(Perfil.d.equip[i]); var b := UiKit.botao("%d  %s" % [i + 1, Armas.ARMAS[a].nome if a != "" else ("Vazio" if pode else "Precisa da mochila grande")], func() -> void: _vaga(t, i, a)); b.toggle_mode = true; b.set_pressed_no_signal(i == vg); b.disabled = not pode; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; ev.add_child(b)
	ev.add_child(Telas.espaco(2)); ev.add_child(UiKit.rotulo("Suas armas", 26, UiKit.PAPEL, UiKit.F_B)); ev.add_child(UiKit.texto("Escolha uma vaga acima e depois a arma que vai nela.", 16, UiKit.FRACO)); var li := UiKit.caixa_v(4); var sel_a := str(t.sel.get("arma", Perfil.d.equip[vg] if Perfil.d.equip[vg] != "" else Perfil.d.armas[0])); if not sel_a in Perfil.d.armas: sel_a = Perfil.d.armas[0]
	for a: String in Armas.ORDEM:
		if not a in Perfil.d.armas: continue
		var em: int = Perfil.d.equip.find(a); var b := UiKit.botao(Armas.ARMAS[a].nome + ("   vaga %d" % (em + 1) if em >= 0 else ""), func() -> void: _por(t, a, vg)); b.toggle_mode = true; b.set_pressed_no_signal(a == sel_a); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.icon = UiKit.imagem("itens/%s.png" % a); b.add_theme_constant_override("icon_max_width", 90); li.add_child(b)
	if str(Perfil.d.equip[vg]) != "": li.add_child(UiKit.botao("Esvaziar a vaga %d" % (vg + 1), func() -> void: _por(t, "", vg), false, "x"))
	ev.add_child(UiKit.rolagem(li)); var m := UiKit.caixa_v(12); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.size_flags_stretch_ratio = 1.5; h.add_child(m); var p := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; p.add_child(Vitrine.new(Vector2(300, 220)).arma(sel_a, Armas.luneta_modelo(Perfil.luneta(sel_a)))); m.add_child(p); var d := UiKit.painel(Color(UiKit.TINTA, 0.92), 18); m.add_child(d); var v := UiKit.caixa_v(9); d.add_child(v); v.add_child(UiKit.rotulo(Armas.ARMAS[sel_a].nome, 30, UiKit.PAPEL, UiKit.F_B))
	if Armas.aceita_luneta(sel_a):
		var ids := [""]; var nm := ["Mira aberta"]
		for l: String in Perfil.d.lunetas:
			var ou := ""
			for k: String in Perfil.d.mont: if Perfil.d.mont[k] == l and k != sel_a: ou = " (na %s)" % Armas.ARMAS[k].nome
			ids.append(l); nm.append(Armas.LUNETAS[l].nome + ou)
		v.add_child(UiKit.linha("Luneta", UiKit.escolha(nm, maxi(ids.find(Perfil.luneta(sel_a)), 0), func(i: int) -> void: Perfil.montar(sel_a, ids[i]); _aplica(t); t.atualizar.call_deferred()), 130))
	else: v.add_child(UiKit.texto("O arco usa a mira própria.", 17, UiKit.FRACO))
	var mu: Array = Armas.ARMAS[sel_a].mun; var mn := []; for k: String in mu: mn.append("%s, %d" % [Armas.MUN[k].nome, Perfil.municao(k)])
	v.add_child(UiKit.linha("Munição", UiKit.escolha(mn, maxi(mu.find(Perfil.usa_mun(sel_a)), 0), func(i: int) -> void: _troca_mun(sel_a, mu[i]); _aplica(t); t.atualizar.call_deferred()), 130))
	if not sel_a in ["carcara", "cobra", "taquari"]:
		var zs := []; for z: int in Armas.ZEROS: zs.append("%d m" % z)
		v.add_child(UiKit.linha("Zero em", UiKit.escolha(zs, maxi(Armas.ZEROS.find(Perfil.zero(sel_a)), 0), func(i: int) -> void: Perfil.d.zero[sel_a] = Armas.ZEROS[i]; Perfil.sujar()), 130))
	var r := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(r); var rv := UiKit.caixa_v(0); r.add_child(rv); var vt := Vitrine.new(Vector2(220, 260)).cacador(Perfil.d.roupa); rv.add_child(vt); var mg := MarginContainer.new(); for k in ["left", "right", "bottom", "top"]: mg.add_theme_constant_override("margin_" + k, 14)
	rv.add_child(mg); var rc := UiKit.caixa_v(7); mg.add_child(rc); var tr := func(k: String, x: Variant) -> void: Perfil.d.roupa[k] = x; Perfil.sujar(); vt.vestir(Perfil.d.roupa); t.jogo.eu.vestir()
	rc.add_child(UiKit.linha("Cabeça", UiKit.escolha(["Boné", "Chapéu", "Gorro"], int(Perfil.d.roupa.chapeu), func(i: int) -> void: tr.call("chapeu", i)), 90)); rc.add_child(UiKit.linha("Cor", UiKit.escolha(["Verde-oliva", "Palha", "Musgo", "Areia", "Ardósia", "Ferrugem", "Carvão", "Terra"], int(Perfil.d.roupa.cor), func(i: int) -> void: tr.call("cor", i)), 90)); var ck := func(n: String, k: String) -> void: var c := CheckButton.new(); c.text = n; c.button_pressed = Perfil.d.roupa[k]; c.toggled.connect(func(on: bool) -> void: tr.call(k, on)); rc.add_child(c)
	ck.call("Lenço no pescoço", "lenco"); ck.call("Mochila nas costas", "mochila"); return h

static func _vaga(t: Telas, i: int, a: String) -> void:
	t.sel.vaga = i
	if a != "": t.sel.arma = a
	t.atualizar.call_deferred()

static func _por(t: Telas, a: String, vg: int) -> void:
	if a != "": t.sel.arma = a; var j: int = Perfil.d.equip.find(a); if j >= 0 and j != vg: Perfil.d.equip[j] = Perfil.d.equip[vg]
	if a == "" and Perfil.d.equip.filter(func(x: String) -> bool: return x != "").size() <= 1: t.nota("Leve pelo menos uma arma"); return
	Perfil.d.equip[vg] = a; Perfil.sujar(); _aplica(t); Som.tocar("roupa", -6.0); t.atualizar.call_deferred()

## Tira do pente a munição antiga antes de trocar o tipo.
static func _troca_mun(a: String, m: String) -> void:
	var n := Perfil.carregada(a); var v := Perfil.usa_mun(a); if m == v: return
	if n > 0: Perfil.mudar_municao(v, n)
	Perfil.d.usa_mun[a] = m; var c := mini(int(Armas.ARMAS[a].pente), Perfil.municao(m)); Perfil.d.carreg[a] = c; Perfil.mudar_municao(m, -c)

static func _aplica(t: Telas) -> void: t.jogo.eu.reequipar()

# ------------------------------------------------------------------ garagem
static func _garagem(t: Telas, s: Dictionary) -> Control:
	var h := UiKit.caixa_h(16); h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for m: String in Armas.VEICULOS:
		var q: Dictionary = Armas.VEICULOS[m]; var p := UiKit.painel(Color(UiKit.TINTA, 0.92), 0); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p); var v := UiKit.caixa_v(0); p.add_child(v); v.add_child(Vitrine.new(Vector2(300, 280)).veiculo(m)); var mg := MarginContainer.new(); for k in ["left", "right", "bottom", "top"]: mg.add_theme_constant_override("margin_" + k, 20)
		v.add_child(mg); var w := UiKit.caixa_v(9); mg.add_child(w); w.add_child(UiKit.rotulo(q.nome, 32, UiKit.PAPEL, UiKit.F_B)); w.add_child(UiKit.texto(q.txt, 18)); var tem := Perfil.tem(m)
		if tem: w.add_child(UiKit.botao("Trazer para cá", func() -> void: var veio := t.jogo.trazer_veiculo(m, s); t.fechar(); if veio: t.jogo.aviso(q.nome, "Está esperando do lado de fora.", UiKit.OURO), true, "viagem"))
		else: w.add_child(UiKit.botao("Ver na loja, %s" % Perfil.reais(q.pr), func() -> void: t.sel.posto = "loja"; t.sel.loja = "veic"; t.sel["loja_veic"] = m; t.atualizar(), false, "loja"))
	return h
