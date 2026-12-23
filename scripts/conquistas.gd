class_name Conquistas
extends RefCounted
## Feitos permanentes: cada um dá dinheiro e experiência uma única vez.

const L := {
	"primeira": ["Primeira caça", "Recolha o seu primeiro animal.", 200, "faca"],
	"limpo": ["Limpo e certo", "Abata 10 animais com um só tiro.", 600, "mira"],
	"longe": ["Do outro lado do vale", "Acerte e recolha um animal a mais de 250 m.", 900, "telemetro"],
	"ouro": ["Vitrine de ouro", "Consiga uma medalha de ouro.", 800, "medalha"],
	"diamante": ["Pedra rara", "Consiga uma medalha de diamante.", 2500, "trofeu"],
	"lenda": ["Contador de histórias", "Abata um animal lendário.", 6000, "estrela"],
	"raro": ["Fora do comum", "Recolha um animal de pelagem rara.", 1500, "raro"],
	"feras": ["Sangue frio", "Abata 10 feras que podem te atacar.", 1500, "pata"],
	"arqueiro": ["Silêncio", "Abata 5 animais com o arco.", 1200, "flecha"],
	"serra": ["Dono da serra", "Abata todas as espécies da Serra Alta.", 3000, "cervo"],
	"pantanal": ["Homem do brejo", "Abata todas as espécies do Pantanal.", 3000, "agua"],
	"savana": ["Coração da savana", "Abata todas as espécies da Savana.", 3500, "sol"],
	"rastreador": ["Leitor de chão", "Examine 100 rastros.", 700, "pegada"],
	"postos": ["Casa em todo canto", "Descubra todos os postos dos três mapas.", 2500, "casa"],
	"salao": ["Salão cheio", "Exponha 8 troféus na sede.", 2000, "cervo"],
	"fotografo": ["Outro tipo de caça", "Fotografe 10 espécies diferentes.", 1200, "camera"],
	"motor": ["Pé na trilha", "Compre um veículo de caça.", 500, "carro"],
	"andarilho": ["Andarilho", "Ande 50 quilômetros a pé.", 1000, "botas"],
}

static func _ok(k: String) -> bool:
	var d: Dictionary = Perfil.d; var s: Dictionary = d.stats
	match k:
		"primeira": return int(s.abates) >= 1
		"limpo": return int(s.get("limpos", 0)) >= 10
		"longe": return float(s.maior) >= 250.0
		"ouro", "diamante", "lenda":
			var m: int = {"ouro": 3, "diamante": 4, "lenda": 5}[k]
			for sp: String in d.diario: for i in range(m, 6): if int(d.diario[sp].med[i]) > 0: return true
		"raro":
			for sp: String in d.diario: if int(d.diario[sp].raros) > 0: return true
		"feras": return int(s.feras) >= 10
		"arqueiro": return int(s.get("arco", 0)) >= 5
		"serra", "pantanal", "savana":
			for sp: String in Contratos.FAUNA[k]: if not d.diario.has(sp) or int(d.diario[sp].abates) < 1: return false
			return true
		"rastreador": return int(s.rastros) >= 100
		"postos":
			for b: String in ["serra", "pantanal", "savana"]: if not d.mapas.has(b) or d.mapas[b].get("postos", []).size() < 6: return false
			return true
		"salao": return d.trofeus.size() >= 8
		"fotografo": return d.get("fotos_sp", []).size() >= 10
		"motor": return not d.veic.is_empty()
		"andarilho": return float(s.andou) >= 50000.0
	return false

static func checar() -> void:
	for k: String in L:
		if k in Perfil.d.conquistas or not _ok(k): continue
		Perfil.d.conquistas.append(k); Perfil.ganhar(int(L[k][2])); Perfil.ganhar_xp(int(L[k][2]) / 5, "Conquista", "trofeu"); Perfil.aviso.emit("Conquista: " + str(L[k][0]), "%s Prêmio: %s." % [L[k][1], Perfil.reais(int(L[k][2]))], Color(1.0, 0.82, 0.4)); Som.tocar("conquista", -3.0)
