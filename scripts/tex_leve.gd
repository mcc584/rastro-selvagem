class_name TexLeve
extends RefCounted
## Textura grande só fica inteira na placa de vídeo enquanto alguém está perto do modelo. De longe entra uma versão pequena, lida direto do fim do
## arquivo, onde as versões menores já estão prontas. A troca acontece onde um ponto da versão pequena ainda é menor que um pixel da tela.

## Pontos da textura inteira por metro do modelo (o meio da medida, por área). Nos animais é por altura do corpo e vale a parte menos detalhada
## (as patas), porque é neles que o jogador fica olhando. Modelo fora da lista entra sempre inteiro.
const DENSO := {"sede": 91.0, "salao": 77.0, "posto": 174.0, "torre": 197.0, "sede_in": 211.0, "salao_in": 432.0, "posto_in": 440.0, "ponte": 235.0, "palanque": 142.0, "barraca": 170.0, "jipe": 418.0, "quadriciclo": 725.0, "cacador": 1463.0,
	"agua": 761.0, "alce": 852.0, "bufalo": 685.0, "capivara": 669.0, "cervo": 786.0, "corca": 645.0, "cudo": 825.0, "facochero": 668.0, "impala": 456.0, "jacare": 120.0,
	"javali": 721.0, "leao": 448.0, "lebre": 510.0, "leoa": 485.0, "leopardo": 562.0, "lobo": 551.0, "onca": 514.0, "pantaneiro": 751.0, "raposa": 428.0, "urso": 509.0}
const PARTES := ["cor", "nor", "orm"]
const FRACAO := 4                  # a versão pequena tem um quarto do lado
const ESPERA := 8000               # quanto a textura inteira ainda fica depois que ninguém precisa dela (ms)

static var ligado := false         # só durante a caçada, quando Jogo avisa as distâncias; fora dela tudo entra inteiro
static var maior := 0              # lado máximo da textura inteira: 2048 no gráfico Baixo, 0 sem limite
static var _g := {}                # modelo -> {arq, pre, leve, cheia, mats, px, ate, tarefa, lado, vem}; `cheia` tem as partes inteiras que já chegaram

## Devolve true quando mudou.
static func liga(baixo: bool) -> bool:
	var m := 2048 if baixo else 0
	if m == maior: return false
	maior = m
	for g: Dictionary in _g.values(): if not g.cheia.is_empty(): _abre(g)
	return true

## Põe as texturas do modelo no material e passa a cuidar delas. `pre`: começo do nome delas no sombreador.
static func veste(m: ShaderMaterial, n: String, dir: String, pre := "t_") -> void:
	if not DENSO.has(n):
		for k: String in PARTES: m.set_shader_parameter(pre + k, load(dir + n + "_" + k + ".png"))
		return
	if not _g.has(n): _g[n] = {"arq": dir + n, "pre": pre, "leve": {}, "cheia": {}, "mats": [], "px": 0.0, "ate": 0, "tarefa": -1, "lado": 1, "vem": {}}
	var g: Dictionary = _g[n]
	if ligado and g.leve.is_empty(): _le(g.arq, 0, g.leve)
	elif not ligado and g.cheia.size() < PARTES.size(): _abre(g)
	junta(n, m)

## Mais um material do mesmo modelo, como o da peça que acende.
static func junta(n: String, m: ShaderMaterial) -> void:
	if not _g.has(n): return
	var g: Dictionary = _g[n]; g.mats.append(weakref(m)); var t: Dictionary = g.leve.merged(g.cheia, true)
	for k: String in t: m.set_shader_parameter(g.pre + k, t[k])

## Quantos pixels da tela cobrem um metro do modelo (ou uma altura do animal), no ponto mais perto. Vale o maior aviso até a próxima `anda`.
static func avisa(n: String, px: float) -> void:
	if _g.has(n): _g[n].px = maxf(_g[n].px, px)

## Troca o que precisa. Com `agora`, a leitura é feita na hora: é para quando a tela está escura.
static func anda(agora := false) -> void: for n: String in _g: _cuida(n, agora)

## O modelo está de perto na vitrine de um menu, com a caçada parada atrás.
static func mostra(n: String) -> void: if _g.has(n): _g[n].px = INF; _cuida(n, false)

## As três texturas chegam uma por vez e cada uma já entra no material: juntas são até 67 MB para a placa de vídeo receber no mesmo quadro.
static func _cuida(n: String, agora: bool) -> void:
	var g: Dictionary = _g[n]; var t := Time.get_ticks_msec(); var quer: bool = float(g.px) * FRACAO > float(DENSO[n]); g.px = 0.0
	if quer: g.ate = t + ESPERA
	if g.tarefa >= 0 and WorkerThreadPool.is_task_completed(g.tarefa):
		WorkerThreadPool.wait_for_task_completion(g.tarefa); g.tarefa = -1
		if g.lado == maxi(maior, 1) and not g.cheia.has_all(g.vem.keys()): g.cheia.merge(g.vem); _poe(g, g.vem)
		g.vem = {}; if quer and not agora: return
	if quer and g.cheia.size() < PARTES.size():
		if agora: _abre(g)
		elif g.tarefa < 0:
			var falta := PARTES.filter(func(k: String) -> bool: return not g.cheia.has(k))
			g.lado = maxi(maior, 1); g.tarefa = WorkerThreadPool.add_task(_le.bind(g.arq, g.lado, g.vem, falta.slice(0, 1)), false, "textura de " + n)
	elif not quer and not g.cheia.is_empty() and (agora or t > g.ate): _encolhe(g)

## Quantos modelos estão com a versão pequena à mostra. Zero no jogo gerado quer dizer que ela não foi achada no pacote.
static func leves() -> int: return _g.values().filter(func(g: Dictionary) -> bool: return g.cheia.is_empty() and g.leve.get("cor") is ImageTexture).size()

static func lendo() -> bool: return _g.values().any(func(g: Dictionary) -> bool: return g.tarefa >= 0 and not WorkerThreadPool.is_task_completed(g.tarefa))

## Fim da caçada: fica só com as versões pequenas. Antes, espere `lendo` acabar.
static func solta() -> void:
	for g: Dictionary in _g.values(): g.px = 0.0
	anda(true); ligado = false

static func _abre(g: Dictionary) -> void:
	var t := {}; _le(g.arq, maxi(maior, 1), t); g.cheia = t; _poe(g, t)

static func _encolhe(g: Dictionary) -> void:
	if g.leve.is_empty(): _le(g.arq, 0, g.leve)
	_poe(g, g.leve); g.cheia = {}

static func _poe(g: Dictionary, t: Dictionary) -> void:
	g.mats = g.mats.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	for w: WeakRef in g.mats: for k: String in t: (w.get_ref() as ShaderMaterial).set_shader_parameter(g.pre + k, t[k])

## Lê as texturas pedidas para `em`. lado 0: a versão pequena; 1: inteira; maior que 1: no máximo esse lado. Roda também fora da linha principal.
static func _le(arq: String, lado: int, em: Dictionary, partes := PARTES) -> void:
	var q := lado
	for k: String in partes:
		var c := arq + "_" + k + ".png"; var im: Image = null if lado == 1 else menor(c, q); em[k] = ImageTexture.create_from_image(im) if im else load(c)
		if lado == 0 and im: q = maxi(im.get_width(), im.get_height())      # as outras duas ficam do tamanho da cor, mesmo que a inteira delas seja menor

## Só as camadas da textura a partir de `lado` (0: um quarto do lado inteiro), sem ler o resto do arquivo. Devolve null se a textura já é desse tamanho
## ou se o arquivo não for um .ctex comprimido em blocos com a pirâmide inteira.
static func menor(caminho: String, lado: int) -> Image:
	var c := ConfigFile.new(); if c.load(caminho + ".import") != OK: return null
	var a := ""; for k: String in c.get_section_keys("remap"): if k.begins_with("path"): a = str(c.get_value("remap", k)); if k == "path.bptc": break
	var f := FileAccess.open(a, FileAccess.READ); if not f or f.get_buffer(4).get_string_from_ascii() != "GST2": return null
	f.seek(36); if f.get_32() != 0: return null
	var w := f.get_16(); var h := f.get_16(); var n := f.get_32(); var fm := f.get_32(); var ini := f.get_position(); var alvo := lado if lado > 0 else maxi(w, h) / FRACAO
	if fm < Image.FORMAT_DXT1 or n == 0 or maxi(w, h) <= alvo: return null
	var tudo := 0; var antes := 0; var corte := -1
	for i in n + 1:
		var lw := maxi(w >> i, 1); var lh := maxi(h >> i, 1)
		if corte < 0 and maxi(lw, lh) <= alvo: corte = i; antes = tudo
		tudo += ((lw + 3) >> 2) * ((lh + 3) >> 2)
	var bloco := (f.get_length() - ini) / tudo
	if corte < 0 or bloco * tudo != f.get_length() - ini: return null
	f.seek(ini + antes * bloco); return Image.create_from_data(maxi(w >> corte, 1), maxi(h >> corte, 1), true, fm, f.get_buffer((tudo - antes) * bloco))
