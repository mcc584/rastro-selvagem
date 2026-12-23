class_name TexLeve
extends RefCounted
## No gráfico Baixo, textura de 4096 entra com metade do lado: a primeira camada da pirâmide é descartada, sem recomprimir. Economiza uns 300 MB de vídeo.

static var _on := false
static var _feitas := {}

## Devolve true quando mudou.
static func liga(on: bool) -> bool:
	if on == _on: return false
	_on = on; _feitas.clear(); return true

static func abre(caminho: String) -> Texture2D:
	if not _on: return load(caminho)
	if _feitas.has(caminho): return _feitas[caminho]
	var t: Texture2D = load(caminho)
	if t and t.get_width() >= 4096:
		var im := t.get_image()
		if im and im.has_mipmaps(): t = ImageTexture.create_from_image(Image.create_from_data(im.get_width() >> 1, im.get_height() >> 1, true, im.get_format(), im.get_data().slice(im.get_mipmap_offset(1))))
	_feitas[caminho] = t; return t
