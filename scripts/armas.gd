class_name Armas
extends RefCounted
## Armas, munições, lunetas e equipamentos: dados, preços e contas.

# mun: massa (g), v0 (m/s), cb (coeficiente balístico G1), dia (mm), pen (penetração), exp (expansão), cl (classes ideais), n (por caixa), pr (preço da caixa)
const MUN := {
	"22_cp": {"nome": ".22 Copper", "cap": "mun_22", "massa": 2.6, "v0": 385.0, "cb": 0.125, "dia": 5.7, "pen": 0.55, "exp": 0.6, "cl": [1, 1], "n": 50, "pr": 40},
	"22_hp": {"nome": ".22 Ponta Oca", "cap": "mun_22", "massa": 2.4, "v0": 400.0, "cb": 0.110, "dia": 5.7, "pen": 0.35, "exp": 1.0, "cl": [1, 1], "n": 50, "pr": 55},
	"243_sp": {"nome": ".243 Ponta Macia", "cap": "mun_243", "massa": 6.5, "v0": 915.0, "cb": 0.405, "dia": 6.2, "pen": 0.60, "exp": 0.85, "cl": [2, 5], "n": 20, "pr": 90},
	"243_mono": {"nome": ".243 Maciça de Cobre", "cap": "mun_243", "massa": 5.8, "v0": 945.0, "cb": 0.365, "dia": 6.2, "pen": 0.95, "exp": 0.50, "cl": [3, 5], "n": 20, "pr": 140},
	"3006_sp": {"nome": ".30-06 Ponta Macia", "cap": "mun_3006", "massa": 10.7, "v0": 850.0, "cb": 0.440, "dia": 7.8, "pen": 0.65, "exp": 0.85, "cl": [4, 8], "n": 20, "pr": 130},
	"3006_bal": {"nome": ".30-06 Ponta Balística", "cap": "mun_3006", "massa": 9.7, "v0": 895.0, "cb": 0.470, "dia": 7.8, "pen": 0.50, "exp": 1.05, "cl": [4, 7], "n": 20, "pr": 170},
	"3006_bond": {"nome": ".30-06 Núcleo Soldado", "cap": "mun_3006", "massa": 11.7, "v0": 825.0, "cb": 0.480, "dia": 7.8, "pen": 0.95, "exp": 0.65, "cl": [5, 8], "n": 20, "pr": 210},
	"300_sp": {"nome": ".300 Ponta Macia", "cap": "mun_300", "massa": 11.7, "v0": 900.0, "cb": 0.505, "dia": 7.8, "pen": 0.72, "exp": 0.88, "cl": [6, 9], "n": 20, "pr": 240},
	"300_bond": {"nome": ".300 Núcleo Soldado", "cap": "mun_300", "massa": 13.0, "v0": 865.0, "cb": 0.545, "dia": 7.8, "pen": 1.05, "exp": 0.62, "cl": [7, 9], "n": 20, "pr": 330},
	"375_sp": {"nome": ".375 Ponta Macia", "cap": "mun_375", "massa": 19.4, "v0": 770.0, "cb": 0.400, "dia": 9.5, "pen": 0.90, "exp": 0.85, "cl": [7, 9], "n": 20, "pr": 380},
	"375_solid": {"nome": ".375 Maciça", "cap": "mun_375", "massa": 19.4, "v0": 765.0, "cb": 0.345, "dia": 9.5, "pen": 1.60, "exp": 0.30, "cl": [8, 9], "n": 20, "pr": 460},
	"4570_ch": {"nome": ".45-70 Chumbo", "cap": "mun_4570", "massa": 26.2, "v0": 495.0, "cb": 0.255, "dia": 11.6, "pen": 0.85, "exp": 0.80, "cl": [5, 8], "n": 20, "pr": 190},
	"4570_duro": {"nome": ".45-70 Chumbo Duro", "cap": "mun_4570", "massa": 27.2, "v0": 530.0, "cb": 0.290, "dia": 11.6, "pen": 1.20, "exp": 0.50, "cl": [6, 9], "n": 20, "pr": 270},
	"12_balote": {"nome": "12 Balote", "cap": "mun_12", "massa": 28.0, "v0": 480.0, "cb": 0.110, "dia": 18.5, "pen": 0.70, "exp": 0.80, "cl": [4, 7], "n": 10, "pr": 75},
	"12_chumbao": {"nome": "12 Chumbo Grosso", "cap": "mun_12", "massa": 3.5, "v0": 400.0, "cb": 0.045, "dia": 8.4, "pen": 0.45, "exp": 0.55, "cl": [2, 5], "n": 10, "pr": 60, "bagos": 9, "abre": 0.95},
	"12_chumbo": {"nome": "12 Chumbo Fino", "cap": "mun_12", "massa": 0.32, "v0": 390.0, "cb": 0.018, "dia": 3.7, "pen": 0.10, "exp": 0.50, "cl": [1, 1], "n": 25, "pr": 50, "bagos": 60, "abre": 1.5},
	"44_sp": {"nome": ".44 Ponta Macia", "cap": "mun_44", "massa": 15.6, "v0": 420.0, "cb": 0.185, "dia": 10.9, "pen": 0.65, "exp": 0.80, "cl": [3, 6], "n": 20, "pr": 110},
	"44_dura": {"nome": ".44 Encamisada", "cap": "mun_44", "massa": 19.4, "v0": 395.0, "cb": 0.230, "dia": 10.9, "pen": 1.00, "exp": 0.50, "cl": [4, 6], "n": 20, "pr": 150},
	"fl_media": {"nome": "Flecha 420 gr", "cap": "flecha", "massa": 27.2, "v0": 88.0, "cb": 0.22, "dia": 7.0, "pen": 1.0, "exp": 0.9, "cl": [2, 6], "n": 6, "pr": 180, "flecha": true},
	"fl_pesada": {"nome": "Flecha 600 gr", "cap": "flecha", "massa": 38.9, "v0": 76.0, "cb": 0.28, "dia": 7.0, "pen": 1.45, "exp": 0.9, "cl": [5, 8], "n": 6, "pr": 260, "flecha": true},
}
# tipo: ferrolho, alavanca, bomba, revolver, arco. som = alcance em metros em que os bichos ouvem.
const ARMAS := {
	"cascavel": {"nome": "Cascavel .243", "tipo": "ferrolho", "mun": ["243_sp", "243_mono"], "pente": 5, "ciclo": 1.25, "carga": 0.75, "recuo": 1.5, "peso": 3.3, "mirar": 0.32, "som": 520.0, "pr": 0, "nv": 1, "disp": 0.028, "txt": "Fuzil de ferrolho leve e certeiro. Coice manso, ótimo para bichos de porte pequeno e médio."},
	"prea": {"nome": "Preá .22", "tipo": "ferrolho", "mun": ["22_cp", "22_hp"], "pente": 10, "ciclo": 0.95, "carga": 1.9, "mag": true, "recuo": 0.35, "peso": 2.5, "mirar": 0.26, "som": 150.0, "pr": 900, "nv": 1, "disp": 0.035, "txt": "Calibre miúdo e quase sem barulho. Feito para lebre, raposa e outros bichos pequenos."},
	"taquari": {"nome": "Taquari 12", "tipo": "bomba", "mun": ["12_balote", "12_chumbao", "12_chumbo"], "pente": 5, "ciclo": 0.72, "carga": 0.62, "recuo": 3.4, "peso": 3.2, "mirar": 0.28, "som": 420.0, "pr": 1900, "nv": 2, "disp": 0.09, "txt": "Espingarda de bomba. Balote para caça grossa de perto, chumbo para caça miúda."},
	"cobra": {"nome": "Cobra .44", "tipo": "revolver", "mun": ["44_sp", "44_dura"], "pente": 6, "ciclo": 0.55, "carga": 0.5, "recuo": 3.8, "peso": 1.4, "mirar": 0.20, "som": 400.0, "pr": 2300, "nv": 3, "disp": 0.12, "txt": "Revólver de cano longo. Saque rápido quando a fera aparece perto."},
	"serrana": {"nome": "Serrana .30-06", "tipo": "ferrolho", "mun": ["3006_sp", "3006_bal", "3006_bond"], "pente": 5, "ciclo": 1.35, "carga": 0.80, "recuo": 2.5, "peso": 3.6, "mirar": 0.36, "som": 600.0, "pr": 3800, "nv": 4, "disp": 0.024, "txt": "O fuzil para quase tudo. Derruba de cervo a alce com a munição certa."},
	"pampa": {"nome": "Pampa .45-70", "tipo": "alavanca", "mun": ["4570_ch", "4570_duro"], "pente": 5, "ciclo": 0.92, "carga": 0.70, "recuo": 3.3, "peso": 3.4, "mirar": 0.30, "som": 560.0, "pr": 4600, "nv": 5, "disp": 0.060, "txt": "Carabina de alavanca com bala pesada. Curta distância, pancada de martelo."},
	"carcara": {"nome": "Carcará", "tipo": "arco", "mun": ["fl_media", "fl_pesada"], "pente": 1, "ciclo": 0.9, "carga": 1.0, "recuo": 0.4, "peso": 1.9, "mirar": 0.30, "som": 22.0, "pr": 5200, "nv": 6, "disp": 0.05, "txt": "Arco composto. Silêncio total para quem sabe chegar perto."},
	"trovao": {"nome": "Trovão .300", "tipo": "ferrolho", "mun": ["300_sp", "300_bond"], "pente": 4, "ciclo": 1.40, "carga": 0.85, "recuo": 2.9, "peso": 4.1, "mirar": 0.40, "som": 700.0, "pr": 8200, "nv": 8, "disp": 0.018, "txt": "Magnum de longo alcance com freio de boca. Trajetória reta e muita energia lá longe."},
	"manada": {"nome": "Manada .375", "tipo": "ferrolho", "mun": ["375_sp", "375_solid"], "pente": 4, "ciclo": 1.50, "carga": 0.90, "recuo": 4.3, "peso": 4.4, "mirar": 0.42, "som": 720.0, "pr": 11500, "nv": 10, "disp": 0.030, "txt": "Calibre de caça perigosa. Para búfalo, leão e tudo o que pode revidar."},
}
const ORDEM := ["cascavel", "prea", "taquari", "cobra", "serrana", "pampa", "carcara", "trovao", "manada"]
# z: aumentos possíveis; r: retículo
const LUNETAS := {
	"luneta_curta": {"nome": "Mirante 1-4x24", "z": [1.0, 2.0, 4.0], "pr": 700, "nv": 2, "ret": 1, "txt": "Luneta curta para mata fechada e tiros rápidos."},
	"luneta_media": {"nome": "Mirante 3-9x40", "z": [3.0, 6.0, 9.0], "pr": 1200, "nv": 1, "ret": 0, "txt": "A luneta clássica de caça, boa de 50 a 300 metros."},
	"luneta_longa": {"nome": "Mirante 6-18x50", "z": [6.0, 12.0, 18.0], "pr": 3600, "nv": 7, "ret": 2, "txt": "Grande alcance com retículo graduado."},
	"luneta_noite": {"nome": "Coruja 2-8x (noturna)", "z": [2.0, 4.0, 8.0], "pr": 6800, "nv": 9, "ret": 3, "mod": "luneta_longa", "noite": true, "txt": "Intensificador de luz para caçar de madrugada."},
}
const ZEROS := [50, 100, 150, 200, 250, 300, 400]
const ITENS := {
	"ch_bramido": {"nome": "Chamariz de bramido", "pr": 350, "nv": 1, "cham": "bramido", "txt": "Imita o macho em disputa. Atrai cervos, alces, antílopes e búfalos."},
	"ch_pio": {"nome": "Chamariz de pio", "pr": 250, "nv": 1, "cham": "pio", "txt": "Pio de fêmea. Chama cervos menores, gazelas e capivaras."},
	"ch_grunhido": {"nome": "Chamariz de grunhido", "pr": 300, "nv": 2, "cham": "grunhido", "txt": "Grunhido de porco. Chama javalis e facocheros."},
	"ch_presa": {"nome": "Chamariz de presa ferida", "pr": 450, "nv": 3, "cham": "presa", "txt": "Lebre ferida. Atrai raposas, lobos, felinos e jacarés. Eles vêm com fome."},
	"binoculo": {"nome": "Binóculo 8x42", "pr": 400, "nv": 1, "txt": "Observe e marque os bichos de longe."},
	"telemetro": {"nome": "Binóculo telêmetro", "pr": 2100, "nv": 5, "txt": "Mede a distância exata até o alvo."},
	"odor": {"nome": "Neutralizador de cheiro", "pr": 90, "nv": 1, "uso": 3, "txt": "Durante 10 minutos os bichos quase não sentem seu cheiro. Vêm 3 usos."},
	"curativo": {"nome": "Kit de primeiros socorros", "pr": 120, "nv": 1, "uso": 2, "txt": "Recupera sua saúde depois de um ataque. Vêm 2 usos."},
	"barraca": {"nome": "Barraca", "pr": 1500, "nv": 3, "uso": 1, "txt": "Arme em qualquer lugar: descanso e ponto de viagem rápida."},
	"torre": {"nome": "Torre de caça", "pr": 2600, "nv": 4, "uso": 1, "txt": "Monte uma torre em qualquer lugar. Do alto os bichos não te percebem fácil."},
	"mochila": {"nome": "Mochila grande", "pr": 1800, "nv": 5, "txt": "Leve quatro armas em vez de três."},
	"silenciador": {"nome": "Moderador de som", "pr": 4200, "nv": 8, "txt": "Reduz à metade a distância em que ouvem os fuzis de ferrolho."},
	"camuflagem": {"nome": "Roupa camuflada", "pr": 2400, "nv": 4, "txt": "Os bichos demoram bem mais para te enxergar."},
	"botas": {"nome": "Botas macias", "pr": 1600, "nv": 3, "txt": "Seus passos fazem bem menos barulho."},
}
const VEICULOS := {
	"quadriciclo": {"nome": "Quadriciclo Lobinho 420", "pr": 4500, "nv": 3, "txt": "Ágil, passa em trilha estreita e leva um amigo na garupa."},
	"jipe": {"nome": "Jipe Desbravador 4x4", "pr": 12000, "nv": 6, "txt": "Aguenta tudo, leva quatro pessoas e tem farol de milha."},
}

static func ar(v: float) -> float:
	## coeficiente de arrasto padrão G1 pela velocidade em Mach (tabela amostrada)
	const M := [0.0, 0.5, 0.7, 0.8, 0.9, 0.95, 1.0, 1.05, 1.1, 1.2, 1.3, 1.4, 1.6, 1.8, 2.0, 2.5, 3.0, 4.0]
	const C := [0.263, 0.203, 0.217, 0.255, 0.342, 0.408, 0.481, 0.543, 0.588, 0.639, 0.659, 0.662, 0.647, 0.621, 0.593, 0.540, 0.513, 0.501]
	var m := v / 340.0
	for i in M.size() - 1:
		if m < M[i + 1]: return lerpf(C[i], C[i + 1], (m - M[i]) / (M[i + 1] - M[i]))
	return 0.5

static func passo(p: Vector3, v: Vector3, vento: Vector3, cb: float, dt: float) -> Array:
	## um passo de voo com arrasto e vento: [posição, velocidade]
	var r := v - vento; var s := r.length(); var a := -r * (1.2 * s * ar(s) * PI / (8.0 * cb * 703.07)) + Vector3(0, -9.81, 0); var v2 := v + a * dt; return [p + (v + v2) * 0.5 * dt, v2]

static func elevacao(mun: String, dist: float, alt_mira: float) -> float:
	## ângulo (rad) do cano em relação à linha de mira para acertar no centro nessa distância
	var q: Dictionary = MUN[mun]; var ang := 0.0
	for k in 6:
		var p := Vector3(0, -alt_mira, 0); var v := Vector3(0, sin(ang), -cos(ang)) * float(q.v0); var ant := p
		for i in 4000:
			ant = p; var n := passo(p, v, Vector3.ZERO, q.cb, 0.002 if not q.has("flecha") else 0.005); p = n[0]; v = n[1]
			if -p.z >= dist: break
		var t := (dist + ant.z) / maxf(ant.z - p.z, 0.0001); var y := lerpf(ant.y, p.y, clampf(t, 0.0, 1.0)); ang -= y / dist
		if absf(y) < 0.002: break
	return ang

static var _zero := {}
static func angulo_zero(mun: String, dist: float, alt_mira: float) -> float:
	var k := "%s_%d_%d" % [mun, int(dist), int(alt_mira * 1000.0)]
	if not _zero.has(k): _zero[k] = elevacao(mun, dist, alt_mira)
	return _zero[k]

static func energia(mun: String, v: float) -> float: return 0.5 * float(MUN[mun].massa) * 0.001 * v * v

static func luneta_modelo(l: String) -> String: return LUNETAS[l].get("mod", l) if l != "" else ""

static func aceita_luneta(a: String) -> bool: return a != "carcara"

static func alt_mira(a: String, l: String) -> float:
	var i := ArmaLib.info(a)
	return float(i.luneta[1]) + float(ArmaLib.info(luneta_modelo(l)).eixo) if l != "" else float(i.mira[1])
