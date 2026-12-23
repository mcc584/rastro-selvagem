extends "foto.gd"
## quanto de memória de vídeo o mapa pede em cada qualidade
func roda() -> void:
	root.size = Vector2i(320, 180); root.get_node("Cfg").quality = int(arg("qual", "2")); root.get_node("Cfg").apply(); root.disable_3d = true
	if not await abre(arg("mapa", "serra"), 8.0, "nuvens"): return
	await quadros(6); var M := func(k: int) -> float: return Performance.get_monitor(k) / 1048576.0
	print("%s qualidade %s: total %.0f MB, texturas %.0f MB, malhas e dados %.0f MB, memória comum %.0f MB" % [arg("mapa", "serra"), arg("qual", "2"), M.call(Performance.RENDER_VIDEO_MEM_USED), M.call(Performance.RENDER_TEXTURE_MEM_USED), M.call(Performance.RENDER_BUFFER_MEM_USED), OS.get_static_memory_usage() / 1048576.0])
