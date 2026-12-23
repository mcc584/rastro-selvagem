class_name Land
extends Node3D
## Relevo e água de um mapa: consulta de altura, água, normal e cobertura; desenho e colisão.

const N := 2049
const H0 := -2048.0
const SKIN := {
	"serra": {"relva_a": Color(0.35, 0.41, 0.19), "relva_b": Color(0.52, 0.51, 0.31), "folhico": Color(1.08, 0.94, 0.72), "terra": Color(0.80, 0.82, 0.80), "areia": Color(0.98, 0.95, 0.90), "rocha": Color(0.92, 0.93, 0.96), "mata": Color(0.16, 0.20, 0.09),
		"raso": Color(0.16, 0.30, 0.27), "fundo": Color(0.03, 0.10, 0.12), "absorve": Vector3(0.55, 0.17, 0.14), "onda": 0.05},
	"pantanal": {"relva_a": Color(0.33, 0.44, 0.17), "relva_b": Color(0.55, 0.55, 0.28), "folhico": Color(1.02, 0.90, 0.70), "terra": Color(0.84, 0.76, 0.66), "areia": Color(1.10, 0.98, 0.82), "rocha": Color(0.80, 0.78, 0.74), "mata": Color(0.14, 0.21, 0.07),
		"raso": Color(0.22, 0.22, 0.10), "fundo": Color(0.055, 0.065, 0.030), "absorve": Vector3(0.75, 0.62, 1.10), "onda": 0.03},
	"savana": {"relva_a": Color(0.72, 0.63, 0.38), "relva_b": Color(0.60, 0.56, 0.31), "folhico": Color(0.92, 0.78, 0.60), "terra": Color(1.08, 0.90, 0.74), "areia": Color(2.30, 2.40, 2.60), "rocha": Color(1.10, 0.84, 0.66), "mata": Color(0.30, 0.29, 0.13),
		"raso": Color(0.10, 0.34, 0.36), "fundo": Color(0.012, 0.075, 0.13), "absorve": Vector3(0.50, 0.12, 0.09), "onda": 0.55},
}

var bioma := "serra"
var dir := ""
var h: PackedFloat32Array
var wl: PackedFloat32Array
var flow: PackedByteArray
var ca: PackedByteArray
var cb: PackedByteArray
var meta: Dictionary
var ground: QuadLod
var sea: QuadLod
var ground_mat: ShaderMaterial
var water_mat: ShaderMaterial
var tex := {}

func load_data(b: String) -> void:
	bioma = b; dir = "res://assets/maps/%s/" % b
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "mapa.json"))
	h = FileAccess.get_file_as_bytes(dir + "altura.bin").to_float32_array()
	wl = FileAccess.get_file_as_bytes(dir + "agua.bin").to_float32_array()
	flow = _img("correnteza").get_data(); ca = _img("chao_a").get_data(); cb = _img("chao_b").get_data()

func _img(n: String) -> Image:
	var i := Image.new(); i.load_png_from_buffer(FileAccess.get_file_as_bytes(dir + n + ".png")); i.convert(Image.FORMAT_RGBA8); return i

## Altura do chão; mesma divisão em triângulos da colisão e da malha.
func height(x: float, z: float) -> float:
	var fx := clampf((x - H0) * 0.5, 0.0, 2047.999); var fz := clampf((z - H0) * 0.5, 0.0, 2047.999)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var k := iz * N + ix
	if fx + fz <= 1.0: return h[k] + (h[k + 1] - h[k]) * fx + (h[k + N] - h[k]) * fz
	return h[k + N + 1] + (h[k + N] - h[k + N + 1]) * (1.0 - fx) + (h[k + 1] - h[k + N + 1]) * (1.0 - fz)

func at(p: Vector3, up := 0.0) -> Vector3: return Vector3(p.x, height(p.x, p.z) + up, p.z)

## Nível da água, ou -1000 onde não existe água.
func water(x: float, z: float) -> float:
	var fx := clampf((x - H0) * 0.25, 0.0, 1023.999); var fz := clampf((z - H0) * 0.25, 0.0, 1023.999)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var k := iz * 1025 + ix
	if flow[k * 4 + 3] < 128: return -1000.0
	return (wl[k] * (1.0 - fx) + wl[k + 1] * fx) * (1.0 - fz) + (wl[k + 1025] * (1.0 - fx) + wl[k + 1026] * fx) * fz

func depth(x: float, z: float) -> float: return water(x, z) - height(x, z)

func normal(x: float, z: float, e := 1.0) -> Vector3:
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()

func slope(x: float, z: float) -> float:
	var n := normal(x, z, 2.0); return sqrt(maxf(0.0, 1.0 - n.y * n.y)) / maxf(n.y, 0.05)

## Índice da máscara: 0 folhiço, 1 relva, 2 terra, 3 areia | 4 trilha, 5 rocha, 6 mata, 7 umidade
func cover(x: float, z: float, c: int) -> float:
	var ix := clampi(int((x - H0) * 0.5 + 0.5), 0, 2047); var iz := clampi(int((z - H0) * 0.5 + 0.5), 0, 2047)
	var k := (iz * 2048 + ix) * 4
	return (ca[k + c] if c < 4 else cb[k + c - 4]) / 255.0

## Correnteza no ponto (xz) e força das corredeiras (y).
func current(x: float, z: float) -> Vector3:
	var k := (clampi(int((z - H0) * 0.25 + 0.5), 0, 1024) * 1025 + clampi(int((x - H0) * 0.25 + 0.5), 0, 1024)) * 4
	return Vector3(flow[k] / 127.5 - 1.0, flow[k + 2] / 255.0, flow[k + 1] / 127.5 - 1.0)

## Tira o capim de baixo de uma construção (mesma máscara da trilha); `pinta_fim` manda tudo para a placa de vídeo.
func pinta(c: Vector2, yaw: float, hw: float, hd: float, forca := 0.8) -> void:
	var ax := Vector2(cos(yaw), -sin(yaw)); var az := Vector2(sin(yaw), cos(yaw)); var R := sqrt(hw * hw + hd * hd) + 2.5
	for iz in range(maxi(0, floori((c.y - R - H0) * 0.5)), mini(2047, ceili((c.y + R - H0) * 0.5)) + 1):
		for ix in range(maxi(0, floori((c.x - R - H0) * 0.5)), mini(2047, ceili((c.x + R - H0) * 0.5)) + 1):
			var d := Vector2(H0 + ix * 2.0, H0 + iz * 2.0) - c; var q := maxf(absf(d.dot(ax)) - hw, absf(d.dot(az)) - hd); var k := (iz * 2048 + ix) * 4
			cb[k] = maxi(cb[k], int(255.0 * forca * (1.0 - smoothstep(0.3, 2.3, q))))

func pinta_fim() -> void:
	if not tex.has("chao_b"): return
	var i := Image.create_from_data(2048, 2048, false, Image.FORMAT_RGBA8, cb); i.generate_mipmaps(); (tex.chao_b as ImageTexture).update(i)

func inside(x: float, z: float, m := 60.0) -> bool: return absf(x) < 2048.0 - m and absf(z) < 2048.0 - m

## Interseção de um segmento com o relevo. Devolve INF quando não toca, senão a fração 0..1.
func ray(a: Vector3, b: Vector3, step := 2.0) -> float:
	var l := Vector2(b.x - a.x, b.z - a.z).length(); var n := maxi(1, int(ceil(l / step))); var pt := 0.0; var pd := a.y - height(a.x, a.z)
	if pd < 0.0: return 0.0
	for i in range(1, n + 1):
		var t := i / float(n); var p := a.lerp(b, t); var d := p.y - height(p.x, p.z)
		if d < 0.0: return lerpf(pt, t, pd / maxf(pd - d, 1e-6))
		pt = t; pd = d
	return INF

func _ftex(f: String, n: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(dir + f)))

func _mtex(n: String) -> ImageTexture:
	var i := _img(n); i.generate_mipmaps(); return ImageTexture.create_from_image(i)

func build() -> void:
	tex.alt = _ftex("altura.bin", N); tex.longe = _ftex("longe.bin", 1025); tex.nivel = _ftex("agua.bin", 1025); tex.nivel_longe = _ftex("longe_agua.bin", 1025); RenderingServer.global_shader_parameter_set("chao_alt", tex.alt)
	for n in ["normal", "chao_a", "chao_b", "correnteza"]: tex[n] = _mtex(n)
	var info := FileAccess.get_file_as_bytes(dir + "nos.bin").to_float32_array()
	ground_mat = ShaderMaterial.new(); ground_mat.shader = load("res://shaders/terreno.gdshader")
	for k: String in ["alt", "longe", "normal", "chao_a", "chao_b"]: ground_mat.set_shader_parameter(k, tex[k])
	for t: String in ["relva", "folhico", "terra", "areia", "rocha", "cascalho"]:
		ground_mat.set_shader_parameter(t + "_a", load("res://assets/tex/%s_a.png" % t)); ground_mat.set_shader_parameter(t + "_n", load("res://assets/tex/%s_n.png" % t))
	var sk: Dictionary = SKIN[bioma]
	for k: String in ["relva_a", "relva_b", "folhico", "terra", "areia", "rocha", "mata"]: ground_mat.set_shader_parameter("c_" + k, sk[k])
	ground = QuadLod.new(); ground.name = "relevo"; add_child(ground); ground.setup(ground_mat, info)
	water_mat = ShaderMaterial.new(); water_mat.shader = load("res://shaders/agua.gdshader")
	for k: String in ["alt", "longe", "nivel_", "nivel_longe", "correnteza"]: water_mat.set_shader_parameter(k, tex[k.trim_suffix("_")])
	for k: String in ["raso", "fundo", "absorve", "onda"]: water_mat.set_shader_parameter(k, sk[k])
	water_mat.set_shader_parameter("onda_n", load("res://assets/tex/onda_n.png")); water_mat.set_shader_parameter("espuma", load("res://assets/tex/espuma.png")); water_mat.set_shader_parameter("mar", bioma == "savana")
	sea = QuadLod.new(); sea.name = "agua"; sea.base = 90.0; add_child(sea); sea.setup(water_mat, info, true)
