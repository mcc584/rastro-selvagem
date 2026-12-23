class_name TelaColheita
extends RefCounted
## Resultado da caça: animal, medalha, tiros, contas e o destino (vender ou empalhar).

const ORG := {"coracao": "Coração", "pulmao": "Pulmão", "figado": "Fígado", "barriga": "Barriga", "coluna": "Coluna", "cerebro": "Cérebro", "pescoco": "Pescoço", "perna": "Perna", "osso": "Osso", "musculo": "Músculo", "garupa": "Garupa", "ombro": "Ombro"}

static func num(v: float) -> String: return ("%.1f" % v).replace(".", ",")
static func kg(v: float) -> String: return ("%d kg" % roundi(v)) if v >= 20.0 else num(v) + " kg"

static func par(a: String, b: String, c := UiKit.PAPEL) -> Control:
	var h := UiKit.caixa_h(8); h.add_child(UiKit.rotulo(a, 20, UiKit.FRACO)); h.add_child(Telas.cresce()); h.add_child(UiKit.rotulo(b, 21, c, UiKit.F_S)); return h

## Selo com a medalha e a pontuação.
static func selo(f: Dictionary, med: int) -> Control:
	var h := UiKit.caixa_h(14); h.add_child(Telas.medalha(med, 74)); var v := UiKit.caixa_v(-4); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(UiKit.rotulo(Species.MEDAL[med], 34, Species.MEDAL_COR[med], UiKit.F_B)); var t: Array = Species.D[f.sp].tr
	v.add_child(UiKit.rotulo("%s: %s" % [str(t[0]).capitalize(), num(f.score)] if float(f.score) > 0.0 else "Sem troféu", 22, UiKit.FRACO)); h.add_child(v)
	if str(f.raro) != "": h.add_child(Telas.cresce()); var r := UiKit.painel(Color(UiKit.OURO, 0.18), 8, 4, UiKit.OURO); r.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(UiKit.rotulo("Pelagem rara: " + str(Species.RAROS[f.raro]).to_lower(), 20, UiKit.OURO, UiKit.F_S)); h.add_child(r)
	return h

static func nova(t: Telas) -> Control:
	var q: Dictionary = t.args.q; var c: Dictionary = t.args.c; var f: Dictionary = q.f; var e: Dictionary = Species.D[f.sp]; var m := t.moldura(Species.nome(f) + (" lendário" if f.lenda else ""), "Classe %d, %s. %s" % [int(e.cl), str(Species.PESO_CLASSE[int(e.cl)]).to_lower(), Jogo.hm(snappedf(t.jogo.ceu.hora, 0.25))])
	var h := UiKit.caixa_h(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; (m[1] as Control).add_child(h); var p := UiKit.painel(Color(0.030, 0.035, 0.028, 0.95), 0); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_stretch_ratio = 1.35; p.add_child(Vitrine.new().bicho(f, "idle")); h.add_child(p)
	var d := UiKit.painel(Color(UiKit.TINTA, 0.92), 22); d.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(d); var v := UiKit.caixa_v(8); d.add_child(v); v.add_child(selo(f, int(c.medalha))); v.add_child(par("Peso", kg(f.peso))); v.add_child(par("Distância do tiro", "%d m" % roundi(float(c.dist)))); v.add_child(par("Tempo até cair", "na hora" if float(c.seg) < 1.5 else ("%d s" % roundi(float(c.seg)) if float(c.seg) < 100.0 else "%d min" % roundi(float(c.seg) / 60.0))))
	v.add_child(Telas.espaco(2)); v.add_child(UiKit.rotulo("Tiros", 24, UiKit.PAPEL, UiKit.F_B)); var n := 0
	for w: Dictionary in q.fe:
		n += 1
		if n > 5: v.add_child(UiKit.rotulo("e mais %d" % (q.fe.size() - 5), 19, UiKit.FRACO)); break
		var og := []; for o: String in w.o: og.append(ORG.get(o, o))
		v.add_child(par("%s, %d m%s" % [Armas.MUN[w.mun].nome, roundi(float(w.dist)), "" if int(w.quem) == Rede.id() else " (%s)" % Rede.nome(int(w.quem))], ", ".join(og) if not og.is_empty() else "De raspão", UiKit.MUSGO if og.any(func(o: String) -> bool: return o in ["Coração", "Pulmão", "Coluna", "Cérebro"]) else UiKit.PAPEL))
	v.add_child(Telas.espaco(2)); v.add_child(UiKit.rotulo("Pagamento", 24, UiKit.PAPEL, UiKit.F_B))
	for l: Array in c.linhas: var x := float(l[1]); v.add_child(par(l[0], Perfil.reais(x) if x >= 0.0 else "- " + Perfil.reais(-x), UiKit.PAPEL if x >= 0.0 else UiKit.SANGUE))
	if float(c.parte) < 1.0: v.add_child(par("Sua parte na caçada", "%d%%" % roundi(float(c.parte) * 100.0), UiKit.AZUL))
	var tot := UiKit.caixa_h(10); tot.add_child(UiKit.icone("dinheiro", 30, UiKit.MUSGO)); tot.add_child(UiKit.rotulo(Perfil.reais(c.valor), 40, UiKit.MUSGO, UiKit.F_B)); tot.add_child(Telas.cresce()); tot.add_child(UiKit.rotulo("+%d de experiência" % int(c.xp), 24, UiKit.LARANJA, UiKit.F_S)); v.add_child(tot); v.add_child(Telas.cresce())
	var pode := float(c.parte) >= 1.0 and (int(c.medalha) >= 1 or str(f.raro) != ""); var g := UiKit.caixa_h(10); v.add_child(g); var ok := UiKit.botao("Continuar", t.voltar, true, "ok"); g.add_child(ok); UiKit.foca(ok)
	if pode:
		var pr := maxi(int(float(c.valor) * 0.25), 60); var cheio: bool = Perfil.d.trofeus.size() >= Lugares.VAGAS.size(); var b := UiKit.botao("Empalhar por %s" % Perfil.reais(pr), Callable(), false, "trofeu"); b.disabled = cheio or int(Perfil.d.dinheiro) < pr; b.tooltip_text = "O salão da sede está cheio" if cheio else "O animal vai para o salão de troféus da sede"
		b.pressed.connect(func() -> void:
			if not Perfil.pagar(pr): return
			Perfil.expor(Perfil.d.colheitas[0].duplicate()); t.jogo.lugares.arrumar_trofeus(); Som.tocar("dinheiro", -4.0); Conquistas.checar(); t.nota("%s vai para o salão de troféus da sede" % Species.nome(f)); t.voltar()); g.add_child(b)
	return m[0]
