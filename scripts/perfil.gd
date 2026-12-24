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
## O que um perfil bom pode citar. Está escrito aqui porque o perfil abre antes dos mapas; tools/testes/perfil.gd confere com os de verdade.
const MAPAS := ["serra", "pantanal", "savana"]
const POSTOS := ["sede", "posto1", "posto2", "posto3", "posto4", "posto5"]
const CLIMAS := ["limpo", "nuvens", "nublado", "neblina", "chuva", "temporal"]
const TETO := 999999999
var d := {}
var _sujo := false
var _t := 0.0
var arquivo := ARQ
var guardado := ""                 # onde ficou o progresso danificado, para o aviso no menu; vazio se não houve nada
var preso := false                 # o arquivo danificado não pôde nem mudar de nome: nada é gravado por cima dele
var voltou := false                # as cópias de sempre estavam ruins e o progresso veio da cópia feita ao abrir o jogo
var _bom := false                  # o arquivo principal está inteiro e pode virar a cópia .bak
var _falhas := 0                   # gravações seguidas que não deram certo
signal nao_gravou                  # sai uma vez, na segunda falha seguida; com o arquivo preso não, porque o menu já avisou

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--perfil="): arquivo = "user://" + a.get_slice("=", 1).validate_filename() + ".json"
	carregar()

func novo() -> Dictionary:
	return {"ver": 1, "nome": "Caçador", "dinheiro": 500, "xp": 0, "nivel": 1, "pontos": 0, "hab": {}, "armas": ["cascavel"], "lunetas": ["luneta_media"], "mont": {"cascavel": "luneta_media"}, "zero": {}, "mun": {"243_sp": 20}, "carreg": {"cascavel": 5}, "usa_mun": {}, "itens": {"ch_bramido": 1, "binoculo": 1, "curativo": 2}, "equip": ["cascavel", "", "", ""], "roupa": {"chapeu": 0, "lenco": true, "mochila": true, "cor": 0}, "veic": [], "mapas": {}, "diario": {}, "colheitas": [], "trofeus": [], "stats": {"tiros": 0, "acertos": 0, "abates": 0, "maior": 0.0, "andou": 0.0, "tempo": 0.0, "ganhou": 0, "feras": 0, "desmaios": 0, "rastros": 0, "fotos": 0}, "contratos": [], "feitos": [], "hist": {}, "conquistas": [], "peri": {}}

func carregar() -> void:
	d = novo(); guardado = ""; preso = false; voltou = false; _bom = not _le(arquivo).is_empty(); var j := {}; var ab := arquivo.get_basename() + "_abertura.json"
	if not _le(arquivo + ".tmp").is_empty(): _troca()      # a última gravação parou antes da troca: o .tmp inteiro é o mais novo
	for f: String in [arquivo + ".tmp", arquivo, arquivo + ".bak"]:
		if j.is_empty(): j = _le(f); if not j.is_empty(): _copia(f, ab)
	if j.is_empty():
		_guarda_ruins()
		if guardado != "" and not preso: j = _le(ab); voltou = not j.is_empty()
	_juntar(d, j); _sanear(); mudou.emit()

## O principal e o .bak podem ter só segundos de diferença, e uma queda de luz pode estragar os dois. Esta cópia, feita quando o jogo abre,
## só é trocada por outra que abriu inteira.
static func _copia(de: String, para: String) -> void:
	var t := para + ".tmp"
	if DirAccess.copy_absolute(de, t) == OK and not _le(t).is_empty(): DirAccess.rename_absolute(t, para)
	elif FileAccess.file_exists(t): DirAccess.remove_absolute(t)

## O progresso que está no arquivo, ou vazio se ele não existe, não abre ou está danificado.
static func _le(f: String) -> Dictionary:
	var j := JSON.new(); if not FileAccess.file_exists(f) or j.parse(FileAccess.get_file_as_string(f)) != OK or not j.data is Dictionary: return {}
	return j.data if (j.data as Dictionary).has("dinheiro") else {}

## Nenhuma cópia abriu. O que havia muda de nome, sem apagar nada, e o jogo começa de novo sem gravar por cima.
func _guarda_ruins() -> void:
	var b := "%s_danificado_%s" % [arquivo.get_basename(), Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")]
	for f: String in [arquivo, arquivo + ".bak"]:
		if not FileAccess.file_exists(f): continue
		var n := b + ".json"; var i := 2
		while FileAccess.file_exists(n): n = "%s_%d.json" % [b, i]; i += 1
		if DirAccess.rename_absolute(f, n) != OK: n = f; preso = true
		guardado = (guardado + "\n" + n.get_file()).strip_edges()

func _juntar(a: Dictionary, b: Dictionary) -> void:
	for k: Variant in b:
		if a.has(k) and a[k] is Dictionary and b[k] is Dictionary and not (a[k] as Dictionary).is_empty() and k in ["stats", "roupa"]: _juntar(a[k], b[k])
		elif not a.has(k) or typeof(a[k]) == typeof(b[k]) or (a[k] is int and b[k] is float) or (a[k] is float and b[k] is int): a[k] = b[k]

## Número que veio do arquivo, segurado na faixa. O que não é número vira o menor da faixa.
static func _num(v: Variant, de := 0.0, ate := float(TETO)) -> float: return clampf(v, de, ate) if (v is int or v is float) and is_finite(v) else de
static func _int(v: Variant, de := 0, ate := TETO) -> int: return int(_num(v, de, ate))
static func _cabe(v: Variant, limite: float) -> bool: return (v is int or v is float) and absf(v) <= limite
## Só os nomes que o jogo conhece, sem repetir.
static func _nomes(v: Variant, conhece: Variant) -> Array:
	var o := []; if not v is Array: return o
	for a: Variant in v: if a is String and a in conhece and not a in o: o.append(a)
	return o
static func _contas(v: Dictionary, conhece: Variant) -> Dictionary:
	var o := {}; for k: Variant in v: if k in conhece: o[k] = _int(v[k])
	return o

## Deixa no perfil só o que o jogo sabe ler. O arquivo pode vir corrompido ou editado à mão: nada aqui confia no tipo do que está nele.
func _sanear() -> void:
	for k: String in ["dinheiro", "xp", "pontos"]: d[k] = _int(d[k])
	d.nivel = _int(d.nivel, 1, NIVEL_MAX); d.armas = _nomes(d.armas, Armas.ARMAS); d.lunetas = _nomes(d.lunetas, Armas.LUNETAS); d.veic = _nomes(d.veic, Armas.VEICULOS)
	if not "cascavel" in d.armas: d.armas.push_front("cascavel")
	var e: Array = d.equip; e.resize(4)
	for i in 4: if not (e[i] is String and e[i] in d.armas): e[i] = ""
	if e[0] == "" and e[1] == "" and e[2] == "": e[0] = "cascavel"
	for q: Array in [["mun", Armas.MUN], ["itens", Armas.ITENS], ["hab", HAB], ["carreg", Armas.ARMAS], ["peri", PERICIAS], ["hist", MAPAS]]: d[q[0]] = _contas(d[q[0]], q[1])
	for k: String in d.hab: d.hab[k] = mini(d.hab[k], HAB[k].max)
	for k: String in d.carreg: d.carreg[k] = mini(d.carreg[k], Armas.ARMAS[k].pente)
	for a: Variant in d.mont.keys(): var l: Variant = d.mont[a]; if not (a in Armas.ARMAS and Armas.aceita_luneta(a) and l is String and (l == "" or l in d.lunetas)): d.mont.erase(a)
	for a: Variant in d.zero.keys(): if not (a in Armas.ARMAS and _int(d.zero[a]) in Armas.ZEROS): d.zero.erase(a)
	for a: Variant in d.usa_mun.keys(): if not (a in Armas.ARMAS and d.usa_mun[a] in Armas.ARMAS[a].mun): d.usa_mun.erase(a)
	d.roupa.chapeu = _int(d.roupa.chapeu, 0, 2); d.roupa.cor = _int(d.roupa.cor, 0, 7)
	for k: Variant in d.stats: d.stats[k] = _num(d.stats[k])
	for k: String in ["conquistas", "dicas"]: if d.has(k): d[k] = d[k].filter(func(x: Variant) -> bool: return x is String) if d[k] is Array else []
	if d.has("fotos_sp"): d.fotos_sp = _nomes(d.fotos_sp, Species.D)
	for sp: Variant in d.diario.keys():
		var q: Variant = d.diario[sp]; if not (sp in Species.D and q is Dictionary): d.diario.erase(sp); continue
		for k: String in ["abates", "melhor", "peso", "dist", "raros", "visto"]: q[k] = _num(q.get(k))
		var med: Array = q.med if q.get("med") is Array else []; med.resize(6); q.med = med.map(func(x: Variant) -> int: return _int(x))
	d.colheitas = d.colheitas.filter(_caca).slice(0, 120); d.trofeus = d.trofeus.filter(_caca).slice(0, 13); d.contratos = d.contratos.filter(_contrato)
	for b: Variant in d.mapas.keys(): if not (b in MAPAS and d.mapas[b] is Dictionary): d.mapas.erase(b)
	for b: String in d.mapas: _sanear_mapa(mapa(b))

func _sanear_mapa(m: Dictionary) -> void:
	m.postos = _nomes(m.postos, POSTOS); if not "sede" in m.postos: m.postos.push_front("sede")
	var t := []; if m.torres is Array: for v: Variant in m.torres: if _cabe(v, 999.0) and v >= 0 and not int(v) in t: t.append(int(v))
	var z := {}; if m.zonas is Dictionary: for sp: Variant in m.zonas: if sp in Species.D and m.zonas[sp] is Array: z[sp] = m.zonas[sp].filter(func(s: Variant) -> bool: return s is String and s.get_slice(":", 0).is_valid_int() and int(s.get_slice(":", 0)) >= 0 and s.get_slice(":", 1) in ["come", "bebe", "descansa"])
	m.torres = t; m.zonas = z; m.fase = _int(m.fase); if not m.clima in CLIMAS: m.clima = "limpo"
	if not (_cabe(m.hora, 24.0) and m.hora >= 0): m.hora = 6.5
	m.obras = m.obras.filter(func(o: Variant) -> bool: return o is Dictionary and o.get("t") in ["barraca", "torre"] and _cabe(o.get("x"), 2048.0) and _cabe(o.get("z"), 2048.0) and _cabe(o.get("a"), 1e6)) if m.obras is Array else []
	for q: Array in [["ultimo", POSTOS], ["veic", Armas.VEICULOS]]: if m.has(q[0]) and not m[q[0]] in q[1]: m.erase(q[0])
	if m.has("pino") and not (m.pino is Array and m.pino.size() == 2 and _cabe(m.pino[0], 1e5) and _cabe(m.pino[1], 1e5)): m.erase("pino")

## Acerta o registro de uma caça, no diário ou no salão. Sem espécie conhecida não há o que mostrar, e ele sai.
static func _caca(r: Variant) -> bool:
	if not (r is Dictionary and r.get("sp") in Species.D): return false
	for k: Array in [["q", 1.0], ["peso", 1e5], ["score", 1e5], ["dist", 1e5], ["valor", 1e9], ["hora", 24.0], ["seed", 4294967295.0]]: r[k[0]] = _num(r.get(k[0]), 0.0, k[1])
	r.med = _int(r.get("med"), 0, 5); r.macho = r.get("macho") is bool and r.macho; r.lenda = r.get("lenda") is bool and r.lenda
	if not r.get("raro") in Species.RAROS: r.raro = ""
	if not r.get("bioma") in MAPAS: r.bioma = MAPAS[0]
	if not r.get("arma") is String: r.arma = ""
	return true

## Pedido estragado sai da lista: Contratos.repor() sorteia outro quando o mapa abre.
static func _contrato(q: Variant) -> bool:
	if not (q is Dictionary and q.get("tipo") in ["caca", "rastro", "foto"] and q.get("b") in MAPAS and q.get("t") is String and q.get("sp") is Array and _nomes(q.sp, Species.D).size() == q.sp.size()): return false
	for k: Array in [["n", 1, 999], ["tem", 0, 999], ["pr", 0, 999999], ["xp", 0, 999999], ["dist", 0, 99999], ["peso", 0, 99999], ["med", 0, 5]]:
		if not q.has(k[0]) and k[0] in ["dist", "peso", "med"]: continue
		if not _cabe(q.get(k[0]), k[2]) or q[k[0]] < k[1]: return false
	return q.get("arma", "arco") in ["revolver", "arco", "bomba", "alavanca"]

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

## Grava em um arquivo à parte e só troca depois de conferir. Se não deu (disco cheio, arquivo preso por outro programa), o que já estava
## no disco fica como estava e _process tenta de novo. Devolve se gravou.
func salvar() -> bool:
	_t = 0.0; _sujo = preso or not _grava(); _falhas = _falhas + 1 if _sujo else 0
	if _falhas == 2 and not preso: nao_gravou.emit()
	return not _sujo

func _grava() -> bool:
	var b := JSON.stringify(d).to_utf8_buffer(); var tmp := arquivo + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return false
	f.store_buffer(b); f.close()
	if FileAccess.get_size(tmp) == b.size(): return _troca()      # com o disco cheio o Godot não acusa erro: só o tamanho mostra que não coube
	DirAccess.remove_absolute(tmp); return false

## Põe o .tmp já conferido no lugar do principal, que vira a cópia .bak se estiver inteiro. No Windows o Godot apaga o destino antes de mover;
## por isso o principal só sai do lugar com uma cópia no disco, e se a troca parar no meio carregar() acha o .tmp.
func _troca() -> bool:
	if _bom and DirAccess.rename_absolute(arquivo, arquivo + ".bak") == OK: _bom = false
	if _bom and not FileAccess.file_exists(arquivo + ".bak"): return false
	var foi := DirAccess.rename_absolute(arquivo + ".tmp", arquivo) == OK; _bom = foi or _bom and FileAccess.file_exists(arquivo); return foi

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
