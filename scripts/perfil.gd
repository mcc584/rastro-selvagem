extends Node
## Progresso do jogador: dinheiro, experiência, armas, habilidades, diário e troféus. Salvo em user://perfil.json.

signal mudou
signal subiu_nivel(n: int)
signal aviso(titulo: String, texto: String, cor: Color)
signal pontuou(motivo: String, valor: int, icone: String)
const ARQ := "user://perfil.json"
const HAB := {
	"folego": {"nome": "Fôlego de caçador", "max": 3, "txt": "Segure a respiração por mais tempo ao mirar.", "ico": "respira"},
	"firme": {"nome": "Mão firme", "max": 3, "txt": "A mira balança menos em qualquer posição.", "ico": "mira"},
	"leve": {"nome": "Passo leve", "max": 3, "txt": "Seus passos fazem menos barulho.", "ico": "passo"},
	"rastro": {"nome": "Rastreador", "max": 3, "txt": "Enxergue pegadas de mais longe e com mais detalhes.", "ico": "pegada"},
	"aguia": {"nome": "Olho de águia", "max": 2, "txt": "O binóculo mostra peso e medalha provável.", "ico": "olho"},
	"rapida": {"nome": "Mão rápida", "max": 2, "txt": "Recarregue e manobre a arma mais depressa.", "ico": "recarga"},
	"carne": {"nome": "Bom negociante", "max": 3, "txt": "Receba 8% a mais por caça, por nível.", "ico": "dinheiro"},
	"imita": {"nome": "Imitador", "max": 2, "txt": "Os chamarizes convencem mais bichos.", "ico": "chama"},
	"vento": {"nome": "Leitor de vento", "max": 2, "txt": "Seu cheiro chega menos longe.", "ico": "vento"},
	"couro": {"nome": "Couro grosso", "max": 3, "txt": "Ataques de feras machucam menos.", "ico": "escudo"},
	"pernas": {"nome": "Pernas de trilha", "max": 2, "txt": "Corra por mais tempo antes de cansar.", "ico": "corre"},
	"sorte": {"nome": "Faro de troféu", "max": 3, "txt": "Animais maiores aparecem nos seus mapas.", "ico": "trofeu"},
}
const NIVEL_MAX := 40
## Perícia: quem caça com um tipo de arma balança menos a mira e recarrega mais depressa com ele.
const PERICIAS := {"fuzil": ["Fuzil", "arma"], "espingarda": ["Espingarda", "municao"], "revolver": ["Revólver", "mira"], "arco": ["Arco", "flecha"]}
const DEGRAUS := [0, 400, 1200, 2800, 5500, 10000]
var d := {}
var _sujo := false
var _t := 0.0
var arquivo := ARQ

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--perfil="): arquivo = "user://" + a.get_slice("=", 1).validate_filename() + ".json"
	carregar()

func novo() -> Dictionary:
	return {"ver": 1, "nome": "Caçador", "dinheiro": 500, "xp": 0, "nivel": 1, "pontos": 0, "hab": {}, "armas": ["cascavel"], "lunetas": ["luneta_media"], "mont": {"cascavel": "luneta_media"}, "zero": {}, "mun": {"243_sp": 20}, "carreg": {"cascavel": 5}, "usa_mun": {}, "itens": {"ch_bramido": 1, "binoculo": 1, "curativo": 2}, "equip": ["cascavel", "", "", ""], "roupa": {"chapeu": 0, "lenco": true, "mochila": true, "cor": 0}, "veic": [], "mapas": {}, "diario": {}, "colheitas": [], "trofeus": [], "stats": {"tiros": 0, "acertos": 0, "abates": 0, "maior": 0.0, "andou": 0.0, "tempo": 0.0, "ganhou": 0, "feras": 0, "desmaios": 0, "rastros": 0, "fotos": 0}, "contratos": [], "feitos": [], "hist": {}, "conquistas": [], "peri": {}}

func carregar() -> void:
	d = novo()
	for f: String in [arquivo, arquivo + ".bak"]:
		if not FileAccess.file_exists(f): continue
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		if j is Dictionary and (j as Dictionary).has("dinheiro"): _juntar(d, j); break
	_sanear(); mudou.emit()

func _juntar(a: Dictionary, b: Dictionary) -> void:
	for k: Variant in b:
		if a.has(k) and a[k] is Dictionary and b[k] is Dictionary and not (a[k] as Dictionary).is_empty() and k in ["stats", "roupa"]: _juntar(a[k], b[k])
		elif not a.has(k) or typeof(a[k]) == typeof(b[k]) or (a[k] is int and b[k] is float) or (a[k] is float and b[k] is int): a[k] = b[k]

func _sanear() -> void:
	d.dinheiro = maxi(int(d.dinheiro), 0); d.nivel = clampi(int(d.nivel), 1, NIVEL_MAX); d.xp = maxi(int(d.xp), 0); d.pontos = maxi(int(d.pontos), 0)
	for k: String in ["armas", "lunetas"]:
		var ok := []; for a: Variant in d[k]: if (Armas.ARMAS if k == "armas" else Armas.LUNETAS).has(a) and not a in ok: ok.append(a)
		d[k] = ok
	if not "cascavel" in d.armas: d.armas.push_front("cascavel")
	while d.equip.size() < 4: d.equip.append("")
	for i in 4: if d.equip[i] != "" and not d.equip[i] in d.armas: d.equip[i] = ""
	if d.equip[0] == "" and d.equip[1] == "" and d.equip[2] == "": d.equip[0] = "cascavel"
	for a: Variant in d.mont.keys(): if not d.mont[a] in d.lunetas and d.mont[a] != "": d.mont.erase(a)
	for k: Variant in d.mun.keys(): if not Armas.MUN.has(k): d.mun.erase(k)
	for k: Variant in d.mun: d.mun[k] = maxi(int(d.mun[k]), 0)
	for k: Variant in d.itens: d.itens[k] = maxi(int(d.itens[k]), 0)
	for k: Variant in d.hab.keys(): if not HAB.has(k): d.hab.erase(k)
	for k: Variant in d.hab: d.hab[k] = clampi(int(d.hab[k]), 0, HAB[k].max)

static func classe(tipo: String) -> String: return {"bomba": "espingarda", "revolver": "revolver", "arco": "arco"}.get(tipo, "fuzil")
func pontos_pericia(c: String) -> int: return int((d.get("peri", {}) as Dictionary).get(c, 0))
func pericia(c: String) -> int:
	var p := pontos_pericia(c); var n := 0
	for i in DEGRAUS.size(): if p >= int(DEGRAUS[i]): n = i
	return n
func ganhar_pericia(tipo: String, v: int) -> void:
	if v <= 0 or tipo == "": return
	var c := classe(tipo); var n := pericia(c); if not d.has("peri"): d.peri = {}
	d.peri[c] = pontos_pericia(c) + v; pontuou.emit("Perícia com %s" % str(PERICIAS[c][0]).to_lower(), v, PERICIAS[c][1])
	if pericia(c) > n: aviso.emit("Perícia nível %d" % pericia(c), "%s: mira mais firme e recarga mais rápida." % PERICIAS[c][0], Color(1, 0.86, 0.5))
	sujar()

func sujar() -> void: _sujo = true; mudou.emit()

func _process(dt: float) -> void:
	_t += dt
	if _sujo and _t > 2.5: salvar()

func salvar() -> void:
	_sujo = false; _t = 0.0; var tmp := arquivo + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return
	f.store_string(JSON.stringify(d)); f.close()
	var dir := DirAccess.open("user://"); var n := arquivo.get_file()
	if dir.file_exists(n): dir.rename(n, n + ".bak")
	dir.rename(n + ".tmp", n)

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_CLOSE_REQUEST or q == NOTIFICATION_PREDELETE:
		if _sujo: salvar()

# ------------------------------------------------------------------ dinheiro e experiência
static func reais(v: float) -> String:
	var n := int(round(absf(v))); var s := str(n); var o := ""
	while s.length() > 3: o = "." + s.right(3) + o; s = s.left(-3)
	return ("-" if v < 0 else "") + "R$ " + s + o

func ganhar(v: int, motivo := "") -> void:
	d.dinheiro = int(d.dinheiro) + v; d.stats.ganhou = int(d.stats.ganhou) + maxi(v, 0)
	if motivo != "": aviso.emit("+" + reais(v), motivo, Color(0.72, 0.92, 0.55))
	sujar()

func pagar(v: int) -> bool:
	if int(d.dinheiro) < v: return false
	d.dinheiro = int(d.dinheiro) - v; sujar(); return true

static func xp_nivel(n: int) -> int: return int(round(260.0 * pow(n, 1.42) / 10.0) * 10.0)

func ganhar_xp(v: int, motivo := "", icone := "estrela") -> void:
	if v <= 0: return
	if motivo != "": pontuou.emit(motivo, v, icone)
	d.xp = int(d.xp) + v
	while int(d.nivel) < NIVEL_MAX and int(d.xp) >= xp_nivel(int(d.nivel)):
		d.xp = int(d.xp) - xp_nivel(int(d.nivel)); d.nivel = int(d.nivel) + 1; d.pontos = int(d.pontos) + 1; d.dinheiro = int(d.dinheiro) + 100 + 20 * int(d.nivel); subiu_nivel.emit(int(d.nivel))
	sujar()

func hab(k: String) -> int: return int(d.hab.get(k, 0))
func subir_hab(k: String) -> bool:
	if int(d.pontos) < 1 or hab(k) >= int(HAB[k].max): return false
	d.pontos = int(d.pontos) - 1; d.hab[k] = hab(k) + 1; sujar(); return true

# ------------------------------------------------------------------ equipamento
func tem(i: String) -> bool: return i in d.armas or i in d.lunetas or i in d.veic or int(d.itens.get(i, 0)) > 0
func qtd(i: String) -> int: return int(d.itens.get(i, 0))
func gastar_item(i: String) -> bool:
	if qtd(i) < 1: return false
	d.itens[i] = qtd(i) - 1; sujar(); return true
func municao(m: String) -> int: return int(d.mun.get(m, 0))
func mudar_municao(m: String, n: int) -> void: d.mun[m] = maxi(municao(m) + n, 0); sujar()
func vagas() -> int: return 4 if tem("mochila") else 3
func luneta(a: String) -> String: return str(d.mont.get(a, ""))
func montar(a: String, l: String) -> void:
	for k: Variant in d.mont.keys(): if d.mont[k] == l and l != "": d.mont.erase(k)
	if l == "": d.mont.erase(a)
	else: d.mont[a] = l
	sujar()
func zero(a: String) -> int: return int(d.zero.get(a, 100 if a != "carcara" and a != "cobra" and a != "taquari" else 50))
func usa_mun(a: String) -> String:
	var m := str(d.usa_mun.get(a, "")); var l: Array = Armas.ARMAS[a].mun
	if m in l and (municao(m) > 0 or carregada(a) > 0): return m
	for k: String in l: if municao(k) > 0: return k
	return m if m in l else str(l[0])
func carregada(a: String) -> int: return int(d.carreg.get(a, 0))

## Compra. Devolve "" se deu certo ou o motivo da recusa.
func comprar(tipo: String, id: String) -> String:
	var q: Dictionary = {"arma": Armas.ARMAS, "luneta": Armas.LUNETAS, "item": Armas.ITENS, "mun": Armas.MUN, "veic": Armas.VEICULOS}[tipo][id]; var pr := int(q.pr)
	if int(q.get("nv", 1)) > int(d.nivel): return "Libera no nível %d" % int(q.nv)
	if tipo in ["arma", "luneta", "veic"] and tem(id) or tipo == "item" and not q.has("uso") and tem(id): return "Você já tem"
	if not pagar(pr): return "Falta dinheiro"
	match tipo:
		"arma":
			d.armas.append(id); for i in vagas(): if d.equip[i] == "": d.equip[i] = id; break
			var m: String = q.mun[0]; d.mun[m] = municao(m) + int(Armas.MUN[m].n) / 2
		"luneta": d.lunetas.append(id)
		"veic": d.veic.append(id)
		"item": d.itens[id] = qtd(id) + int(q.get("uso", 1))
		"mun": d.mun[id] = municao(id) + int(q.n)
	sujar(); return ""

# ------------------------------------------------------------------ mapa e diário
func mapa(b: String) -> Dictionary:
	if not d.mapas.has(b): d.mapas[b] = {}
	var m: Dictionary = d.mapas[b]
	for k: Array in [["postos", ["sede"]], ["torres", []], ["zonas", {}], ["hora", 6.5], ["clima", "limpo"], ["obras", []], ["fase", 0]]: if not m.has(k[0]): m[k[0]] = k[1]
	return m

func descobrir_zona(b: String, sp: String, at: String) -> bool:
	var z: Dictionary = mapa(b).zonas
	if not z.has(sp): z[sp] = []
	if at in z[sp]: return false
	z[sp].append(at); sujar(); return true

func diario(sp: String) -> Dictionary:
	if not d.diario.has(sp): d.diario[sp] = {"abates": 0, "melhor": 0.0, "peso": 0.0, "dist": 0.0, "med": [0, 0, 0, 0, 0, 0], "raros": 0, "visto": 1}
	return d.diario[sp]

## Contas da colheita. b: ficha; fe: ferimentos; seg: tempo entre o tiro e a queda; quem: jogador.
static func contas(b: Dictionary, fe: Array, seg: float, quem: int, h_carne := 0) -> Dictionary:
	var e: Dictionary = Species.D[b.sp]; var cl := int(e.cl); var meus := 0; var integ := 1.0; var vit := false; var dist := 0.0; var linhas := []; var cran := false; var orgs := {}
	for q: Dictionary in fe:
		if int(q.quem) == quem: meus += 1; dist = maxf(dist, float(q.dist))
		var m: Dictionary = Armas.MUN[q.mun]
		if cl < int(m.cl[0]): integ = minf(integ, maxf(1.0 - 0.17 * (int(m.cl[0]) - cl), 0.30))
		elif cl > int(m.cl[1]): integ = minf(integ, 0.92)
		for o: String in q.o:
			orgs[o] = true
			if o in ["coracao", "pulmao", "coluna", "cerebro"]: vit = true
			if o == "cerebro": cran = true
	var n := maxi(fe.size(), 1); var val := Species.valor(b); var bonus := 1.0
	linhas.append(["Carne e couro", val]); 
	if integ < 0.999: linhas.append(["Munição %s para a classe %d" % ["forte demais" if integ < 0.9 else "fraca", cl], val * (integ - 1.0)])
	if n == 1: bonus += 0.15; linhas.append(["Um só tiro", val * 0.15])
	elif n > 2: var p := minf(0.10 * (n - 2), 0.35); bonus -= p; linhas.append(["%d tiros" % n, -val * p])
	if vit: bonus += 0.10; linhas.append(["Acerto vital", val * 0.10])
	if seg < 10.0: bonus += 0.12; linhas.append(["Queda rápida", val * 0.12])
	elif seg > 150.0: bonus -= 0.08; linhas.append(["Demorou a cair", -val * 0.08])
	if h_carne > 0: bonus += 0.08 * h_carne; linhas.append(["Bom negociante", val * 0.08 * h_carne])
	var med := Species.medalha(b); var perdeu := cran and str(e.tr[0]) == "crânio" and med > 0
	if perdeu: med -= 1; linhas.append(["Tiro no crânio estragou o troféu", -val * 0.15]); bonus -= 0.15
	var tot := maxi(int(round(val * maxf(integ + bonus - 1.0, 0.15))), 5); var xp := int(round(float(e.xp) * (1.0 + 0.22 * med) * (1.0 + clampf(dist / 300.0, 0.0, 1.0) * 0.45) * (1.25 if n == 1 else 1.0) * (2.0 if b.raro != "" else 1.0)))
	return {"valor": tot, "xp": xp, "medalha": med, "integ": integ, "linhas": linhas, "dist": dist, "tiros": n, "meus": meus, "seg": seg, "vital": vit, "orgaos": orgs.keys()}

func registrar(b: Dictionary, c: Dictionary, bioma: String, arma: String, hora: float) -> void:
	var q := diario(b.sp); q.abates = int(q.abates) + 1; var rec := float(b.score) > float(q.melhor); q.melhor = maxf(float(q.melhor), float(b.score)); q.peso = maxf(float(q.peso), float(b.peso)); q.dist = maxf(float(q.dist), float(c.dist)); q.med[int(c.medalha)] = int(q.med[int(c.medalha)]) + 1
	if b.raro != "": q.raros = int(q.raros) + 1
	var r := {"sp": b.sp, "macho": b.macho, "peso": b.peso, "score": b.score, "med": c.medalha, "raro": b.raro, "lenda": b.lenda, "q": b.q, "seed": b.seed, "dist": c.dist, "arma": arma, "bioma": bioma, "hora": hora, "valor": c.valor}
	d.colheitas.push_front(r); if d.colheitas.size() > 120: d.colheitas.resize(120)
	d.stats.abates = int(d.stats.abates) + 1; d.stats.maior = maxf(float(d.stats.maior), float(c.dist)); if int(Species.D[b.sp].peri) == 2: d.stats.feras = int(d.stats.feras) + 1
	if int(c.tiros) == 1: d.stats["limpos"] = int(d.stats.get("limpos", 0)) + 1
	if arma.begins_with("fl_"): d.stats["arco"] = int(d.stats.get("arco", 0)) + 1
	if rec and int(c.medalha) >= 1: aviso.emit("Novo recorde pessoal", "%s: %.1f" % [Species.nome(b), float(b.score)], Species.MEDAL_COR[int(c.medalha)])
	ganhar(int(c.valor)); ganhar_xp(int(c.xp), "Caçada: %s" % Species.D[b.sp].nome, "pata")
	for a: String in Armas.ARMAS: if arma in Armas.ARMAS[a].mun: ganhar_pericia(Armas.ARMAS[a].tipo, maxi(int(c.xp) / 2, 8)); break

func expor(r: Dictionary) -> bool:
	if d.trofeus.size() >= 13: return false
	d.trofeus.append(r); sujar(); return true
