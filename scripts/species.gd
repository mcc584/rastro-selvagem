class_name Species
## Ficha de cada espécie: porte, troféu, sentidos, comportamento e valor.
##
## h altura na cernelha do macho grande (m) · cl classe 1-9 · mp/fp peso macho/fêmea (kg) · fh fator de altura da fêmea
## tr troféu: [tipo, unidade, mínimo, máximo do macho, máximo da fêmea]
## ve/ou/ch visão, audição e olfato (1 = normal) · foge distância de fuga à vista (m) · peri 0 foge, 1 reage ferido ou acuado, 2 caça o jogador
## dmg dano no jogador · vida sangue que aguenta perder · pr preço base · xp · pega rastro · at chamarizes que atraem

const D := {
	"cervo": {"nome": "Cervo-vermelho", "m": "Cervo macho", "f": "Cerva", "h": 1.22, "fh": 0.86, "cl": 6, "mp": [150, 262], "fp": [88, 140], "tr": ["galhada", "pts", 62.0, 252.0, 0.0], "ve": 1.0, "ou": 1.1, "ch": 1.1, "foge": 95.0, "peri": 0, "dmg": 0, "vida": 1.0, "pr": 210, "xp": 130, "pega": "casco", "tam": 0.085, "at": ["bramido"], "rit": "crepusculo"},
	"corca": {"nome": "Corça", "m": "Corço", "f": "Corça", "h": 0.72, "fh": 0.95, "cl": 3, "mp": [19, 35], "fp": [16, 29], "tr": ["galhada", "pts", 18.0, 82.0, 0.0], "ve": 1.0, "ou": 1.2, "ch": 1.1, "foge": 80.0, "peri": 0, "dmg": 0, "vida": 0.8, "pr": 95, "xp": 80, "pega": "casco", "tam": 0.045, "at": ["pio"], "rit": "crepusculo"},
	"alce": {"nome": "Alce", "m": "Alce macho", "f": "Alce fêmea", "h": 1.95, "fh": 0.90, "cl": 8, "mp": [360, 710], "fp": [260, 400], "tr": ["galhada", "pts", 80.0, 298.0, 0.0], "ve": 0.8, "ou": 1.1, "ch": 1.1, "foge": 80.0, "peri": 1, "dmg": 45, "vida": 1.4, "pr": 420, "xp": 230, "pega": "casco", "tam": 0.135, "at": ["bramido"], "rit": "dia"},
	"pantaneiro": {"nome": "Cervo-do-pantanal", "m": "Cervo-do-pantanal macho", "f": "Cerva-do-pantanal", "h": 1.20, "fh": 0.92, "cl": 4, "mp": [88, 152], "fp": [68, 104], "tr": ["galhada", "pts", 40.0, 178.0, 0.0], "ve": 1.0, "ou": 1.1, "ch": 1.0, "foge": 90.0, "peri": 0, "dmg": 0, "vida": 0.95, "pr": 180, "xp": 120, "pega": "casco", "tam": 0.080, "at": ["pio"], "rit": "crepusculo"},
	"impala": {"nome": "Impala", "m": "Impala macho", "f": "Impala fêmea", "h": 0.90, "fh": 0.92, "cl": 3, "mp": [46, 76], "fp": [38, 54], "tr": ["chifres", "pts", 30.0, 118.0, 0.0], "ve": 1.2, "ou": 1.1, "ch": 0.9, "foge": 105.0, "peri": 0, "dmg": 0, "vida": 0.85, "pr": 110, "xp": 85, "pega": "casco", "tam": 0.055, "at": ["pio"], "rit": "dia"},
	"cudo": {"nome": "Cudo-maior", "m": "Cudo macho", "f": "Cudo fêmea", "h": 1.45, "fh": 0.84, "cl": 6, "mp": [185, 312], "fp": [118, 212], "tr": ["chifres", "pts", 70.0, 178.0, 0.0], "ve": 1.0, "ou": 1.3, "ch": 1.0, "foge": 100.0, "peri": 0, "dmg": 0, "vida": 1.05, "pr": 290, "xp": 170, "pega": "casco", "tam": 0.075, "at": ["bramido"], "rit": "crepusculo"},
	"javali": {"nome": "Javali", "m": "Javali macho", "f": "Javalina", "h": 0.92, "fh": 0.84, "cl": 5, "mp": [66, 205], "fp": [44, 118], "tr": ["presas", "pts", 24.0, 146.0, 52.0], "ve": 0.55, "ou": 1.1, "ch": 1.3, "foge": 60.0, "peri": 1, "dmg": 28, "vida": 1.3, "pr": 165, "xp": 115, "pega": "casco", "tam": 0.060, "at": ["grunhido"], "rit": "noite"},
	"facochero": {"nome": "Facócero", "m": "Facócero macho", "f": "Facócera", "h": 0.72, "fh": 0.88, "cl": 4, "mp": [58, 148], "fp": [45, 76], "tr": ["presas", "pts", 20.0, 62.0, 30.0], "ve": 0.6, "ou": 1.0, "ch": 1.2, "foge": 65.0, "peri": 1, "dmg": 22, "vida": 1.1, "pr": 130, "xp": 95, "pega": "casco", "tam": 0.055, "at": ["grunhido"], "rit": "dia"},
	"onca": {"nome": "Onça-pintada", "m": "Onça macho", "f": "Onça fêmea", "h": 0.74, "fh": 0.88, "cl": 6, "mp": [70, 156], "fp": [46, 96], "tr": ["crânio", "pts", 22.0, 46.0, 38.0], "ve": 1.1, "ou": 1.2, "ch": 0.8, "foge": 45.0, "peri": 2, "dmg": 46, "vida": 1.1, "pr": 520, "xp": 260, "pega": "pata", "tam": 0.105, "at": ["presa"], "rit": "noite"},
	"leopardo": {"nome": "Leopardo", "m": "Leopardo macho", "f": "Leopardo fêmea", "h": 0.66, "fh": 0.88, "cl": 5, "mp": [42, 92], "fp": [28, 60], "tr": ["crânio", "pts", 20.0, 42.0, 34.0], "ve": 1.2, "ou": 1.2, "ch": 0.8, "foge": 50.0, "peri": 2, "dmg": 38, "vida": 1.0, "pr": 480, "xp": 240, "pega": "pata", "tam": 0.090, "at": ["presa"], "rit": "noite"},
	"leao": {"nome": "Leão", "m": "Leão", "f": "Leoa", "h": 1.18, "fh": 0.87, "cl": 8, "mp": [152, 252], "fp": [108, 184], "tr": ["crânio", "pts", 34.0, 62.0, 50.0], "ve": 1.0, "ou": 1.1, "ch": 0.9, "foge": 35.0, "peri": 2, "dmg": 58, "vida": 1.35, "pr": 760, "xp": 330, "pega": "pata", "tam": 0.130, "at": ["presa"], "rit": "crepusculo"},
	"lobo": {"nome": "Lobo-cinzento", "m": "Lobo macho", "f": "Loba", "h": 0.80, "fh": 0.92, "cl": 5, "mp": [34, 80], "fp": [27, 55], "tr": ["crânio", "pts", 18.0, 40.0, 35.0], "ve": 1.0, "ou": 1.3, "ch": 1.3, "foge": 70.0, "peri": 2, "dmg": 24, "vida": 0.9, "pr": 240, "xp": 150, "pega": "pata_unha", "tam": 0.100, "at": ["presa"], "rit": "noite"},
	"raposa": {"nome": "Raposa", "m": "Raposa macho", "f": "Raposa fêmea", "h": 0.40, "fh": 0.93, "cl": 2, "mp": [5, 15], "fp": [4, 10], "tr": ["peso", "pts", 4.0, 14.5, 9.5], "ve": 1.0, "ou": 1.4, "ch": 1.2, "foge": 75.0, "peri": 0, "dmg": 0, "vida": 0.6, "pr": 85, "xp": 75, "pega": "pata_unha", "tam": 0.045, "at": ["presa"], "rit": "noite"},
	"urso": {"nome": "Urso-pardo", "m": "Urso macho", "f": "Ursa", "h": 1.10, "fh": 0.85, "cl": 7, "mp": [155, 460], "fp": [98, 255], "tr": ["crânio", "pts", 34.0, 68.0, 52.0], "ve": 0.7, "ou": 1.0, "ch": 1.5, "foge": 45.0, "peri": 2, "dmg": 55, "vida": 1.6, "pr": 560, "xp": 280, "pega": "pata_unha", "tam": 0.155, "at": ["presa"], "rit": "crepusculo"},
	"bufalo": {"nome": "Búfalo-africano", "m": "Búfalo macho", "f": "Búfala", "h": 1.55, "fh": 0.90, "cl": 9, "mp": [500, 910], "fp": [345, 610], "tr": ["chifres", "pts", 60.0, 162.0, 104.0], "ve": 0.8, "ou": 0.9, "ch": 1.2, "foge": 60.0, "peri": 1, "dmg": 62, "vida": 1.8, "pr": 690, "xp": 320, "pega": "casco", "tam": 0.140, "at": [], "rit": "crepusculo"},
	"agua": {"nome": "Búfalo-d'água", "m": "Búfalo-d'água macho", "f": "Búfala-d'água", "h": 1.45, "fh": 0.92, "cl": 9, "mp": [560, 1220], "fp": [430, 810], "tr": ["chifres", "pts", 58.0, 168.0, 110.0], "ve": 0.8, "ou": 0.9, "ch": 1.1, "foge": 60.0, "peri": 1, "dmg": 58, "vida": 1.8, "pr": 640, "xp": 310, "pega": "casco", "tam": 0.150, "at": [], "rit": "dia"},
	"capivara": {"nome": "Capivara", "m": "Capivara macho", "f": "Capivara fêmea", "h": 0.56, "fh": 0.98, "cl": 3, "mp": [38, 80], "fp": [38, 78], "tr": ["peso", "pts", 36.0, 80.0, 78.0], "ve": 0.7, "ou": 1.0, "ch": 1.0, "foge": 42.0, "peri": 0, "dmg": 0, "vida": 0.9, "pr": 90, "xp": 70, "pega": "pata", "tam": 0.070, "at": [], "rit": "crepusculo"},
	"lebre": {"nome": "Lebre", "m": "Lebre macho", "f": "Lebre fêmea", "h": 0.27, "fh": 1.0, "cl": 1, "mp": [3, 6], "fp": [3, 6], "tr": ["peso", "pts", 2.8, 6.4, 6.4], "ve": 1.1, "ou": 1.4, "ch": 0.8, "foge": 38.0, "peri": 0, "dmg": 0, "vida": 0.4, "pr": 45, "xp": 45, "pega": "pata", "tam": 0.030, "at": [], "rit": "crepusculo"},
	"jacare": {"nome": "Jacaré-açu", "m": "Jacaré macho", "f": "Jacaré fêmea", "h": 0.30, "fh": 0.74, "cl": 5, "mp": [90, 330], "fp": [42, 125], "tr": ["crânio", "pts", 22.0, 74.0, 46.0], "ve": 0.8, "ou": 0.7, "ch": 0.5, "foge": 26.0, "peri": 2, "dmg": 60, "vida": 1.2, "pr": 330, "xp": 190, "pega": "pata_unha", "tam": 0.100, "at": ["presa"], "rit": "noite"},
}
const MEDAL := ["Sem medalha", "Bronze", "Prata", "Ouro", "Diamante", "Lendário"]
const MEDAL_COR := [Color(0.72, 0.72, 0.70), Color(0.80, 0.50, 0.28), Color(0.80, 0.84, 0.88), Color(1.0, 0.80, 0.26), Color(0.55, 0.90, 1.0), Color(1.0, 0.45, 0.85)]
const CORTES := [0.0, 0.30, 0.55, 0.76, 0.91]       # fração do máximo da espécie para cada medalha
const RAROS := {"": "Comum", "albino": "Albino", "melanico": "Melânico", "malhado": "Malhado", "ruivo": "Ruivo"}
const PESO_CLASSE := ["", "Muito leve", "Leve", "Médio", "Médio", "Médio-pesado", "Pesado", "Pesado", "Muito pesado", "Gigante"]
## Faixas de horário: come, bebe, descansa.
const HORAS := {
	"crepusculo": [[0, "descansa"], [4.5, "come"], [8.0, "bebe"], [9.5, "descansa"], [15.5, "bebe"], [17.0, "come"], [21.0, "descansa"]],
	"dia": [[0, "descansa"], [6.0, "come"], [10.0, "bebe"], [12.0, "come"], [14.0, "bebe"], [15.5, "come"], [19.5, "descansa"]],
	"noite": [[0, "come"], [5.5, "bebe"], [7.5, "descansa"], [16.0, "bebe"], [17.5, "come"], [22.0, "bebe"], [23.0, "come"]],
}

static func model(sp: String, macho: bool) -> String: return "leoa" if sp == "leao" and not macho else sp
static func atividade(sp: String, h: float) -> String:
	var a := "descansa"
	for q: Array in HORAS[D[sp].rit]:
		if h >= q[0]: a = q[1]
	return a

## Sorteia um indivíduo. sorte > 0 favorece animais grandes.
static func cria(sp: String, r: RandomNumberGenerator, macho: bool, sorte := 0.0) -> Dictionary:
	var d: Dictionary = D[sp]; var q := pow(r.randf(), 2.1 - minf(sorte, 0.9)); var lenda := macho and r.randf() < 0.004 + sorte * 0.004
	if lenda: q = 1.0
	var p: Array = d.mp if macho else d.fp; var peso := lerpf(p[0], p[1], clampf(q * 0.8 + r.randf() * 0.25, 0.0, 1.0)); var top: float = d.tr[3] if macho else d.tr[4]
	var sc := 0.0 if top <= 0.0 else lerpf(d.tr[2], top, clampf(q + r.randf_range(-0.05, 0.05), 0.0, 1.0))
	if lenda: sc = d.tr[3] * r.randf_range(1.06, 1.18); peso = p[1] * r.randf_range(1.05, 1.15)
	var rr := r.randf(); var raro := ""
	if rr < 0.0035: raro = "albino"
	elif rr < 0.008: raro = "melanico"
	elif rr < 0.014: raro = "malhado"
	elif rr < 0.022: raro = "ruivo"
	return {"sp": sp, "macho": macho, "q": q, "peso": snappedf(peso, 0.1), "score": snappedf(sc, 0.1), "raro": raro, "lenda": lenda, "seed": r.randi() & 0xffff}

static func medalha(b: Dictionary) -> int:
	if b.get("lenda", false): return 5
	var t: Array = D[b.sp].tr; var f: float = (float(b.score) - t[2]) / (t[3] - t[2]); var m := 0
	if float(b.score) <= 0.0: return 0
	for i in 5:
		if f >= CORTES[i]: m = i
	return m

## Altura na cernelha deste indivíduo (m).
static func altura(b: Dictionary) -> float:
	var d: Dictionary = D[b.sp]; var p: Array = d.mp if b.macho else d.fp; var f := clampf((float(b.peso) - p[0]) / (p[1] - p[0]), 0.0, 1.25)
	return float(d.h) * (1.0 if b.macho else float(d.fh)) * lerpf(0.84, 1.03, f)

static func nivel_chifre(b: Dictionary) -> int: return clampi(int(float(b.q) * 4.99), 0, 4)
static func nome(b: Dictionary) -> String: return D[b.sp].m if b.macho else D[b.sp].f

## Valor da carcaça sem bônus.
static func valor(b: Dictionary) -> float:
	var d: Dictionary = D[b.sp]; var m := medalha(b); var p: Array = d.mp if b.macho else d.fp
	return float(d.pr) * (0.55 + 0.45 * clampf((float(b.peso) - p[0]) / (p[1] - p[0]), 0.0, 1.2)) * [1.0, 1.25, 1.6, 2.2, 3.4, 9.0][m] * (1.0 if b.raro == "" else 2.6)
