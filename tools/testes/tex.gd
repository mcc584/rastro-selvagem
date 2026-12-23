extends "base.gd"
## quais texturas estão na memória com o mapa aberto, da maior para a menor
var tot := {}; var lst: Array = []
func anda(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		var p := d + "/" + f; if not f.ends_with(".import"): continue
		p = p.trim_suffix(".import"); if not ResourceLoader.has_cached(p): continue
		var t := load(p) as Texture2D; if not t: continue
		var im := t.get_image(); if im == null: print("sem imagem ", p); continue
		var b := im.get_data_size(); lst.append([b, p.trim_prefix("res://assets/"), im.get_size(), im.get_format()]); var g := d.trim_prefix("res://assets").trim_prefix("/"); tot[g] = int(tot.get(g, 0)) + b
	for s in DirAccess.get_directories_at(d): anda(d + "/" + s)
func roda() -> void:
	if not await abre(arg("mapa", "serra"), 8.0, "nuvens"): return
	await quadros(30); anda("res://assets"); lst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]); var s := 0
	for q: Array in lst: s += q[0]
	print(arg("mapa", "serra"), " total em arquivos: %.0f MB" % (s / 1048576.0)); for g: String in tot: print("  %-12s %.0f MB" % [g, tot[g] / 1048576.0])
	for q: Array in lst.slice(0, 45): print("   %6.1f MB %s %s f%d" % [q[0] / 1048576.0, q[1], q[2], q[3]])
