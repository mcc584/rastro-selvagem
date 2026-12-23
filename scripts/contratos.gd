class_name Contratos
extends RefCounted
## Contratos: histórias do guarda-parque de cada mapa e pedidos sorteados.
## tipo: caca, rastro, posto, foto, torre. Filtros da caça: arma (tipo), dist, um (um só tiro), macho, med, peso, noite.

const HIST := {
	"serra": [
		{"t": "Bem-vindo à serra", "tx": "Sou Anselmo, cuido destas matas. Comece pequeno: abata um corço ou uma lebre com o .243 e traga a caça.", "tipo": "caca", "sp": ["corca", "lebre"], "n": 1, "pr": 250, "xp": 120},
		{"t": "Ler o chão", "tx": "Quem não lê pegada volta de mão vazia. Examine 5 rastros de qualquer bicho.", "tipo": "rastro", "sp": [], "n": 5, "pr": 300, "xp": 150},
		{"t": "Javalis na roça", "tx": "Os porcos reviraram o milho da vizinha. Preciso que tire 3 javalis de lá.", "tipo": "caca", "sp": ["javali"], "n": 3, "pr": 700, "xp": 300},
		{"t": "Casas da montanha", "tx": "Há cabanas abandonadas serra acima. Encontre 2 postos para dormir por lá.", "tipo": "posto", "sp": [], "n": 2, "pr": 500, "xp": 250},
		{"t": "Tiro limpo", "tx": "Um cervo macho com um só tiro. Bicho não precisa sofrer.", "tipo": "caca", "sp": ["cervo"], "n": 1, "macho": true, "um": true, "pr": 900, "xp": 400},
		{"t": "Uivos à noite", "tx": "A alcateia desceu e matou dois bezerros. Abata 3 lobos. Leve luz e não ande sozinho.", "tipo": "caca", "sp": ["lobo"], "n": 3, "pr": 1600, "xp": 600},
		{"t": "O gigante do brejo", "tx": "Vi um alce que não passa na porteira. Traga um macho de prata ou melhor.", "tipo": "caca", "sp": ["alce"], "n": 1, "macho": true, "med": 2, "pr": 2200, "xp": 800},
		{"t": "O urso da geleira", "tx": "Ele já quebrou três cabanas. Com calma, com chumbo grosso e com respeito.", "tipo": "caca", "sp": ["urso"], "n": 1, "pr": 3500, "xp": 1200},
	],
	"pantanal": [
		{"t": "Chegada na planície", "tx": "Aqui é Dona Tereza quem manda. Para o almoço, abata uma capivara.", "tipo": "caca", "sp": ["capivara"], "n": 1, "pr": 300, "xp": 140},
		{"t": "Porco-monteiro", "tx": "O porco virou praga na fazenda. São 4 para começar.", "tipo": "caca", "sp": ["javali"], "n": 4, "pr": 900, "xp": 380},
		{"t": "Trilha molhada", "tx": "No barro o rastro conta tudo. Examine 4 pegadas de onça.", "tipo": "rastro", "sp": ["onca"], "n": 4, "pr": 800, "xp": 350},
		{"t": "Olhos na água", "tx": "Os jacarés tomaram o porto. Abata 3 antes que alguém perca a perna.", "tipo": "caca", "sp": ["jacare"], "n": 3, "pr": 1300, "xp": 520},
		{"t": "Ranchos perdidos", "tx": "A cheia isolou os ranchos. Encontre 3 postos.", "tipo": "posto", "sp": [], "n": 3, "pr": 800, "xp": 320},
		{"t": "Galhada do brejo", "tx": "Um cervo-do-pantanal macho, a mais de 120 metros.", "tipo": "caca", "sp": ["pantaneiro"], "n": 1, "macho": true, "dist": 120.0, "pr": 1500, "xp": 560},
		{"t": "Búfalo bravo", "tx": "Os búfalos-d'água fugiram do curral há anos e não querem conversa. Abata 2.", "tipo": "caca", "sp": ["agua"], "n": 2, "pr": 2600, "xp": 900},
		{"t": "A dona da noite", "tx": "Uma onça anda pegando gado. Ela vai saber que você chegou.", "tipo": "caca", "sp": ["onca"], "n": 1, "pr": 3800, "xp": 1300},
	],
	"savana": [
		{"t": "Primeira manada", "tx": "Kofi, seu guia. Impala corre muito e enxerga longe. Traga um.", "tipo": "caca", "sp": ["impala"], "n": 1, "pr": 350, "xp": 150},
		{"t": "Rabo em pé", "tx": "Facóceros estão cavando a pista de pouso. Tire 3.", "tipo": "caca", "sp": ["facochero"], "n": 3, "pr": 900, "xp": 360},
		{"t": "Do alto", "tx": "Suba em 2 torres de caça e aprenda o terreno.", "tipo": "torre", "sp": [], "n": 2, "pr": 600, "xp": 260},
		{"t": "Chifres em espiral", "tx": "Um cudo macho de bronze ou melhor. Ele fica na sombra, escute.", "tipo": "caca", "sp": ["cudo"], "n": 1, "macho": true, "med": 1, "pr": 1700, "xp": 620},
		{"t": "Boca do rio", "tx": "Dois jacarés grandes na foz. Cuidado com a margem.", "tipo": "caca", "sp": ["jacare"], "n": 2, "pr": 1500, "xp": 560},
		{"t": "Sombra no galho", "tx": "O leopardo só anda de noite. Abata um entre o anoitecer e o amanhecer.", "tipo": "caca", "sp": ["leopardo"], "n": 1, "noite": true, "pr": 3000, "xp": 1000},
		{"t": "A viúva-negra da savana", "tx": "Búfalo ferido volta para te pegar. Dois machos, calibre grosso.", "tipo": "caca", "sp": ["bufalo"], "n": 2, "macho": true, "pr": 4200, "xp": 1400},
		{"t": "O rei", "tx": "O leão velho perdeu o bando e está rondando a vila. É a sua última prova.", "tipo": "caca", "sp": ["leao"], "n": 1, "macho": true, "pr": 6000, "xp": 2000},
	],
}
const FAUNA := {"serra": ["cervo", "corca", "alce", "javali", "urso", "lobo", "raposa", "lebre"], "pantanal": ["jacare", "onca", "capivara", "pantaneiro", "javali", "agua", "raposa"], "savana": ["bufalo", "leao", "leopardo", "impala", "cudo", "facochero", "jacare", "lebre"]}
const GUARDA := {"serra": "Seu Anselmo", "pantanal": "Dona Tereza", "savana": "Kofi"}

static func atual(b: String) -> Dictionary:
	var f := int(Perfil.mapa(b).fase); return HIST[b][f] if f < HIST[b].size() else {}

## Descrição curta do objetivo.
static func alvo(q: Dictionary) -> String:
	var n := int(q.n); var s := ""
	match str(q.tipo):
		"caca":
			var nm := []; for sp: String in q.sp: nm.append(Species.D[sp].nome.to_lower())
			s = "Abata %d %s" % [n, " ou ".join(nm)]
			if q.get("macho", false): s += " macho"
			if q.has("med"): s += ", medalha %s ou melhor" % Species.MEDAL[int(q.med)].to_lower()
			if q.has("dist"): s += ", a mais de %d m" % int(q.dist)
			if q.get("um", false): s += ", com um só tiro"
			if q.get("noite", false): s += ", à noite"
			if q.has("arma"): s += ", com %s" % {"revolver": "revólver", "arco": "arco", "bomba": "espingarda", "alavanca": "carabina de alavanca"}[q.arma]
			if q.has("peso"): s += ", com mais de %d kg" % int(q.peso)
		"rastro": s = "Examine %d rastros%s" % [n, "" if (q.sp as Array).is_empty() else " de " + Species.D[q.sp[0]].nome.to_lower()]
		"posto": s = "Descubra %d posto%s" % [n, "" if n == 1 else "s"]
		"torre": s = "Suba em %d torre%s" % [n, "" if n == 1 else "s"]
		"foto": s = "Fotografe %d %s" % [n, "animais diferentes" if (q.sp as Array).is_empty() else Species.D[q.sp[0]].nome.to_lower()]
	return s

static func sortear(b: String, r: RandomNumberGenerator) -> Dictionary:
	var sp: String = FAUNA[b][r.randi() % FAUNA[b].size()]; var e: Dictionary = Species.D[sp]; var u := r.randf(); var niv := int(Perfil.d.nivel); var q := {"tipo": "caca", "sp": [sp], "n": 1, "tem": 0, "b": b, "id": r.randi() & 0xffffff}
	while int(e.cl) > 4 + niv: sp = FAUNA[b][r.randi() % FAUNA[b].size()]; e = Species.D[sp]; q.sp = [sp]; if r.randf() < 0.1: break
	if u < 0.14: q.tipo = "rastro"; q.n = r.randi_range(3, 6); q.pr = 60 * int(q.n) + int(e.pr) / 2; q.xp = 40 * int(q.n)
	elif u < 0.24: q.tipo = "foto"; q.sp = [sp]; q.n = 1; q.pr = 120 + int(e.pr) / 2; q.xp = 110
	else:
		q.n = r.randi_range(1, 3) if int(e.peri) < 2 else 1; var f := 0.55 + 0.45 * float(q.n); var v := r.randf()
		if v < 0.18: q.um = true; f *= 1.35
		elif v < 0.36 and int(e.cl) > 1: q.dist = float([80, 100, 130, 160, 200][r.randi() % 5]); f *= 1.2 + float(q.dist) / 350.0
		elif v < 0.48 and float(e.tr[3]) > 0.0: q.med = 1 + int(r.randf() < 0.35); q.n = 1; f = 1.5 + 0.8 * float(q.med)
		elif v < 0.58 and int(e.cl) in [3, 4, 5, 6]:
			var ops := []; for a: String in Perfil.d.armas: if Armas.ARMAS[a].tipo in ["revolver", "arco", "bomba", "alavanca"]: ops.append(Armas.ARMAS[a].tipo)
			if not ops.is_empty(): q.arma = ops[r.randi() % ops.size()]; f *= 1.6
		elif v < 0.68: q.peso = snappedf(lerpf(e.mp[0], e.mp[1], 0.45), 1.0); q.n = 1; f = 1.7
		q.pr = int(round(float(e.pr) * f * 1.15 / 10.0) * 10.0); q.xp = int(float(e.xp) * f * 0.8)
	q.t = alvo(q); return q

## Mantém três pedidos abertos por mapa.
static func repor(b: String) -> void:
	var r := RandomNumberGenerator.new(); r.randomize(); var l: Array = Perfil.d.contratos; var n := 0
	for q: Dictionary in l: if q.b == b: n += 1
	while n < 3: l.append(sortear(b, r)); n += 1
	Perfil.sujar()

static func _serve(q: Dictionary, tipo: String, i: Dictionary) -> bool:
	if q.tipo != tipo: return false
	if not (q.sp as Array).is_empty() and not i.get("sp", "") in q.sp: return false
	if tipo != "caca": return true
	return not (q.get("macho", false) and not i.macho or q.has("med") and int(i.med) < int(q.med) or q.has("dist") and float(i.dist) < float(q.dist) or q.get("um", false) and int(i.tiros) != 1 or q.get("noite", false) and i.hora > 5.8 and i.hora < 18.3 or q.has("arma") and i.arma != q.arma or q.has("peso") and float(i.peso) < float(q.peso))

## Registra um acontecimento e paga o que ficou pronto.
static func evento(b: String, tipo: String, i: Dictionary) -> void:
	var m := Perfil.mapa(b); var h := atual(b)
	if not h.is_empty():
		if h.tipo in ["posto", "torre"]:
			var tem: int = (m.postos.size() - 1) if h.tipo == "posto" else m.torres.size()
			if tem >= int(h.n): _pagar_hist(b, h)
		elif _serve(h, tipo, i):
			Perfil.d.hist[b] = int(Perfil.d.hist.get(b, 0)) + 1
			if int(Perfil.d.hist[b]) >= int(h.n): _pagar_hist(b, h)
			else: Perfil.aviso.emit(h.t, "%d de %d" % [int(Perfil.d.hist[b]), int(h.n)], Color(1, 0.9, 0.6))
	for q: Dictionary in Perfil.d.contratos.duplicate():
		if q.b != b or not _serve(q, tipo, i): continue
		q.tem = int(q.tem) + 1
		if int(q.tem) >= int(q.n): Perfil.d.contratos.erase(q); Perfil.ganhar(int(q.pr), "Contrato: " + str(q.t)); Perfil.ganhar_xp(int(q.xp), "Contrato cumprido", "contrato"); Perfil.d.stats["contratos"] = int(Perfil.d.stats.get("contratos", 0)) + 1; repor(b)
		else: Perfil.aviso.emit("Contrato", "%s (%d de %d)" % [q.t, int(q.tem), int(q.n)], Color(1, 0.9, 0.6))
	Perfil.sujar()

static func _pagar_hist(b: String, h: Dictionary) -> void:
	var m := Perfil.mapa(b); m.fase = int(m.fase) + 1; Perfil.d.hist[b] = 0; Perfil.ganhar(int(h.pr), "%s: missão \"%s\" cumprida" % [GUARDA[b], h.t]); Perfil.ganhar_xp(int(h.xp), "Missão cumprida", "missao"); var n := atual(b)
	if not n.is_empty():
		Perfil.aviso.emit("Nova missão: " + str(n.t), str(n.tx), Color(1, 0.86, 0.5)); if n.tipo in ["posto", "torre"]: evento(b, "nada", {})
	else: Perfil.aviso.emit("História concluída", "%s não tem mais o que ensinar. O mapa é seu." % GUARDA[b], Color(1, 0.86, 0.5))

static func andamento(b: String) -> String:
	var h := atual(b)
	if h.is_empty(): return ""
	var m := Perfil.mapa(b); var n := int(Perfil.d.hist.get(b, 0)); if h.tipo == "posto": n = m.postos.size() - 1
	elif h.tipo == "torre": n = m.torres.size()
	return "%s (%d de %d)" % [alvo(h), mini(n, int(h.n)), int(h.n)]
