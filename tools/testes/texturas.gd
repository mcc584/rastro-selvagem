extends "base.gd"
## Textura inteira só perto: a versão pequena sai igual à do arquivo, a inteira chega ao se aproximar, sai ao ir embora, e a luneta conta como chegar perto.
var T: GDScript
var P: GDScript
var A: GDScript
func arq(n: String, k := "cor") -> String: return "res://assets/%s/%s_%s.png" % ["hunter" if n == "cacador" else ("animals" if A.LOOK.has(n) else "props"), n, k]
func cheio(n: String, k := "cor") -> int: return (load(arq(n, k)) as Texture2D).get_width()
func tem(n: String, k := "cor") -> int: return (A.data(n).body.get_shader_parameter(k) if A.LOOK.has(n) else P.material(n).get_shader_parameter("t_" + k)).get_width()
func espera(f: Callable, s := 6.0) -> bool:
	var a := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - a < s * 1000.0: await process_frame
	return f.call()
func ir(p: Vector3) -> void: j.eu.colocar(Transform3D(Basis.IDENTITY, j.land.at(p))); await fisica(3); await quadros(20)

func roda() -> void:
	T = load("res://scripts/tex_leve.gd"); P = load("res://scripts/prop_lib.gd"); A = load("res://scripts/animal_lib.gd"); var iguais := 0; root.size = Vector2i(1920, 1080)      # sem tela a janela nasce com 100x100
	for n: String in T.DENSO:
		for k: String in T.PARTES:
			var im := (load(arq(n, k)) as Texture2D).get_image()
			for lado: int in [0, 1024, 2048]:
				var c: Image = T.menor(arq(n, k), lado); var alvo: int = lado if lado > 0 else maxi(im.get_width(), im.get_height()) / 4
				if im.get_width() <= alvo: ok(c == null, "%s %s: não há o que cortar em %d" % [n, k, lado]); continue
				var nv := 0
				while (maxi(im.get_width(), im.get_height()) >> nv) > alvo: nv += 1
				var certo := c != null and c.get_width() == im.get_width() >> nv and c.get_format() == im.get_format() and c.get_data() == im.get_data().slice(im.get_mipmap_offset(nv)); ok(certo, "%s %s em %d: a versão pequena é a mesma do arquivo" % [n, k, lado]); iguais += int(certo)
	ok(T.menor("res://assets/props/nao_existe.png", 0) == null, "arquivo que não existe não derruba o jogo"); print("versões pequenas iguais às do arquivo: ", iguais)
	var pf: Node = root.get_node("Perfil"); pf.d = pf.novo(); pf.d.veic = []
	if not await abre(arg("mapa", "serra"), 9.0, "limpo"): ok(false, "o mapa abre"); return
	var L: Node3D = j.lugares; ok(L._sondas.size() <= int(ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")), "há lugar para os %d reflexos das casas" % L._sondas.size())
	ok(tem("sede") == cheio("sede") and tem("sede_in", "nor") == cheio("sede_in", "nor"), "a sede abre com a textura inteira"); ok(tem("cacador") * 4 == cheio("cacador") if P._mat.has("cacador") else T._g.cacador.cheia.is_empty(), "sozinho, a roupa do caçador fica pequena")
	var longe := []; for g: Array in L.grandes: if g[0] == "posto" and g[2].distance_to(j.eu.global_position) > 90.0: longe.append(g)
	ok(longe.size() > 0 and tem("posto") * 4 == cheio("posto") and tem("posto", "orm") == tem("posto"), "o posto longe fica com a versão pequena")

	# chegar perto: a pequena continua à mostra até a inteira ficar pronta
	var p: Vector3 = longe[0][2]; var velha: WeakRef = weakref(T._g.sede.cheia.cor); await ir(p + Vector3(150, 0, 0)); ok(tem("posto") * 4 == cheio("posto"), "a 150 m do posto ainda é a pequena"); ok(tem("sede") == cheio("sede"), "a sede não some logo que se sai dela")
	await ir(p + Vector3(12, 0, 0)); ok(await espera(func() -> bool: return tem("posto", "orm") == cheio("posto", "orm") and tem("posto_in", "orm") == cheio("posto_in", "orm")), "perto do posto chega a textura inteira, por dentro e por fora")
	T._g.sede.ate = 0; ok(await espera(func() -> bool: return tem("sede") * 4 == cheio("sede")), "longe da sede ela volta à pequena"); await quadros(4); ok(velha.get_ref() == null, "a textura inteira da sede saiu da memória")
	for n: String in ["sede_in", "posto_in"]:
		var no: Node3D = null; for g: Array in L.grandes: if g[0] == n: no = g[1]
		P.acende(no, "luz", 3.0); var m := (P.part(no, "luz") as MeshInstance3D).material_override as ShaderMaterial; ok(m != P.material(n) and m.get_shader_parameter("t_cor") == P.material(n).get_shader_parameter("t_cor"), n + ": a peça que acende acompanha a troca")

	# uma textura por vez: cada volta entrega no máximo uma, que já aparece no material; peça nova no meio da chegada fica igual às outras
	j.set_process(false); T._g.posto.ate = 0; T.anda(true); ok(T._g.posto.cheia.is_empty(), "o posto volta à pequena quando ninguém precisa"); var chegou := [0]; var errados := 0; var novo := ShaderMaterial.new(); novo.shader = P.material("posto").shader; var a0 := Time.get_ticks_msec()
	while chegou[-1] < 3 and Time.get_ticks_msec() - a0 < 8000:
		T.avisa("posto", 1e6); T.anda(); var tenho: int = T._g.posto.cheia.size(); if tenho != chegou[-1]: chegou.append(tenho)
		var bate: bool = T.PARTES.all(func(k: String) -> bool: return tem("posto", k) == (cheio("posto", k) if T._g.posto.cheia.has(k) else T._g.posto.leve[k].get_width()))
		if chegou[-1] == 2 and T._g.posto.mats.all(func(w: WeakRef) -> bool: return w.get_ref() != novo): T.junta("posto", novo)
		errados += int(not bate); await process_frame
	ok(chegou == [0, 1, 2, 3] and errados == 0, "as três texturas do posto chegam uma por vez %s, e o material mostra cada uma na hora" % [chegou]); ok(T.PARTES.all(func(k: String) -> bool: return novo.get_shader_parameter("t_" + k) == P.material("posto").get_shader_parameter("t_" + k)), "material criado no meio da chegada termina igual"); j.set_process(true)

	# luneta: só o que está na mira conta como perto
	var s: Vector3; for g: Array in L.grandes: if g[0] == "sede": s = g[2]
	await ir(s + Vector3(0, 0, 320)); var c: Camera3D = j.eu.cam; for g: Dictionary in T._g.values(): g.ate = 0
	await quadros(30); ok(tem("sede") * 4 == cheio("sede"), "a 320 m a sede é pequena"); c.fov = 6.0; c.look_at(s + Vector3(0, 0, 0)); var olha := c.global_basis; c.global_basis = olha.rotated(Vector3.UP, 1.2); j._texturas(0.0, true); ok(tem("sede") * 4 == cheio("sede"), "luneta virada para outro lado não traz a sede")
	c.global_basis = olha; j._texturas(0.0, true); ok(tem("sede") == cheio("sede"), "sede na mira da luneta fica inteira")

	# veículo trazido no meio da caçada
	var st: Dictionary = L.sites[0]; await ir(st.nasce.origin); pf.d.veic = ["jipe"]; var a := Time.get_ticks_usec(); j.trazer_veiculo("jipe", st); print("trazer o jipe: %.1f ms" % ((Time.get_ticks_usec() - a) / 1000.0)); ok(tem("jipe") * 4 == cheio("jipe"), "o jipe aparece na hora, com a versão pequena")
	var v: Node3D = j.veiculos.values()[0]; await ir(v.global_position + Vector3(3, 0, 0)); ok(await espera(func() -> bool: return tem("jipe") == cheio("jipe")), "ao lado do jipe a textura é a inteira")
	await ir(v.global_position + Vector3(90, 0, 0)); T._g.jipe.ate = 0; ok(await espera(func() -> bool: return tem("jipe") * 4 == cheio("jipe")), "longe do jipe volta à pequena")

	# animais: a distância conta com o maior zoom que o caçador tem na mão
	j.eu.luneta = ""; await ir(s + Vector3(0, 0, 320)); var o: Vector3 = j.eu.cam.global_position; var especies := {}
	for b: RefCounted in j.fauna.todos: b.est = 0; b.t_pensa = 9999.0; b.vel = 0.0; b.quer_vel = 0.0; especies[b.modelo] = b; b.pos = o + Vector3(900, 0, 900)
	j.fauna.set_process(false); j.set_process(false); j._texturas(0.0, true); var inteiras := 0; for n: String in especies: inteiras += int(tem(n) == cheio(n))
	ok(especies.size() >= 6 and inteiras == 0, "com os animais longe nenhum está inteiro (%d de %d)" % [inteiras, especies.size()])
	for n: String in especies:
		var b: RefCounted = especies[n]; var lim: float = maxf(26.0 + b.meio, 540.0 / tan(deg_to_rad(root.get_node("Cfg").fov) * 0.5) * 8.0 * b.alt * 4.0 / T.DENSO[n] + b.meio + 10.0); var visto := []
		for d: float in [6.0, lim * 0.95, lim * 1.05]: b.pos = o + Vector3(d, 0, 0); j._texturas(0.0, true); visto.append(tem(n) == cheio(n))
		ok(visto == [true, true, false], "%s: inteiro a 6 m e até onde o binóculo alcança (%.0f m), pequeno depois: %s" % [n, lim, visto]); j.eu.luneta = "luneta_longa"; j._texturas(0.0, true); ok(tem(n) == cheio(n), n + ": com a luneta de 18 vezes o mesmo animal já vem inteiro"); j.eu.luneta = ""
		ok(A.data(n).get("fur") == null or A.data(n).fur.get_shader_parameter("cor") == A.data(n).body.get_shader_parameter("cor"), n + ": o pelo usa a mesma textura do corpo"); b.pos = o + Vector3(900, 0, 900)
	j.set_process(true); j.fauna.set_process(true)
	pf.d.trofeus = [{"sp": "urso", "macho": true, "q": 0.6, "peso": 200.0, "score": 10.0, "raro": "", "lenda": false, "seed": 5}]; var sal: Vector3 = L.salao.p; await ir(sal); ok(await espera(func() -> bool: return L._trof.size() == 1 and tem("urso") == cheio("urso")), "o troféu no salão fica inteiro para quem está perto")
	pf.d.trofeus = []; L.arrumar_trofeus(); ok(L.grandes.all(func(g: Array) -> bool: return g[0] != "urso"), "troféu vendido sai da conta")

	# amigo por perto, gráfico Baixo e fim da caçada com leitura no meio
	T.avisa("cacador", 2000.0); T.anda(true); ok(T._g.cacador.cheia.cor.get_width() == cheio("cacador"), "amigo de perto tem a roupa inteira")
	await ir(st.nasce.origin); j._texturas(0.0, true); T.liga(true); await espera(func() -> bool: return tem("sede") == 2048); ok(tem("sede") == mini(2048, cheio("sede")), "no Baixo a sede para em 2048"); T.liga(false); j._texturas(0.0, true); ok(tem("sede") == cheio("sede"), "de volta ao Médio, inteira")
	T.avisa("torre", 1e6); T.anda(); ok(T._g.torre.tarefa >= 0, "a torre começa a chegar em segundo plano"); main.terminar(); await espera(func() -> bool: return main.jogo == null and not main._ocupado); var sobra := 0; for g: Dictionary in T._g.values(): sobra += int(not g.cheia.is_empty() or g.tarefa >= 0)
	ok(sobra == 0 and not T.ligado, "depois da caçada só ficam as versões pequenas")

	# vitrine da loja no menu, sem caçada
	var v2: Control = load("res://scripts/vitrine.gd").new(); root.add_child(v2); v2.veiculo("quadriciclo"); ok(await espera(func() -> bool: return tem("quadriciclo") == cheio("quadriciclo")), "na vitrine do menu o veículo vem inteiro"); v2.cacador({"chapeu": 0, "lenco": false, "mochila": false, "jaqueta": 0, "calca": 0}); ok(await espera(func() -> bool: return T._g.cacador.cheia.size() == 3), "na vitrine do menu a roupa vem inteira")
	v2.bicho({"sp": "onca", "macho": true, "q": 0.6, "peso": 90.0, "score": 10.0, "raro": "", "lenda": false, "seed": 5}); ok(await espera(func() -> bool: return tem("onca") == cheio("onca")), "na vitrine do diário o animal vem inteiro"); v2.queue_free(); await quadros(3)
