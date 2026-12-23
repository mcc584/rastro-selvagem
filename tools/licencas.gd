extends SceneTree
## Escreve build/LICENCAS.txt: avisos de tudo que não foi feito para este jogo.
## Uso: godot --headless --path . -s tools/licencas.gd
const MIT := """Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
"""

func _initialize() -> void:
	var o := PackedStringArray(["RASTRO SELVAGEM: LICENÇAS DE TERCEIROS", "", "Animais, armas, veículos, construções, móveis, roupas, mapas, sons e interface foram feitos para este jogo.", "Abaixo está tudo o que veio de fora.", ""])
	_titulo(o, "Texturas de chão, madeira, pedra, metal e tecido"); o.append("ambientCG (https://ambientcg.com), domínio público (CC0 1.0).\n")
	_titulo(o, "Cascas e folhas de árvore"); o.append("Biblioteca de árvores do Webots, © Cyberbotics Ltd., Creative Commons Attribution 4.0 (https://creativecommons.org/licenses/by/4.0/). Modificadas.\n")
	_titulo(o, "Corpo do caçador"); o.append("Malha base do MakeHuman (http://www.makehumancommunity.org), domínio público (CC0 1.0).\n")
	_titulo(o, "Ícones"); o.append("game-icons.net, por Lorc, Delapouite e colaboradores, Creative Commons Attribution 3.0 (https://creativecommons.org/licenses/by/3.0/). Recoloridos.\nPhosphor Icons, © Phosphor Icons, licença MIT (texto abaixo). Recoloridos.\n")
	_titulo(o, "Árvores geradas com ez-tree"); o.append("© Daniel Greenheck, licença MIT (texto abaixo).\n")
	_titulo(o, "Letras"); o.append("Barlow Condensed, © 2017 The Barlow Project Authors (https://github.com/jpt/barlow).\nOverpass, © 2021 The Overpass Project Authors (https://github.com/RedHatOfficial/Overpass).\nAs duas sob a SIL Open Font License 1.1 (https://openfontlicense.org).\n")
	_titulo(o, "Texto da licença MIT"); o.append(MIT)
	_titulo(o, "Godot Engine"); o.append(Engine.get_license_text())
	_titulo(o, "Componentes usados pelo Godot Engine")
	for c: Dictionary in Engine.get_copyright_info():
		o.append("* " + str(c.name))
		for p: Dictionary in c.parts:
			for a: String in p.copyright: o.append("    © " + a)
			o.append("    Licença: " + str(p.license))
	o.append("")
	var l := Engine.get_license_info()
	for k: String in l: _titulo(o, "Licença " + k); o.append(str(l[k]))
	var f := FileAccess.open("res://build/LICENCAS.txt", FileAccess.WRITE); f.store_string("\n".join(o).replace("\r", "").replace("\n", "\r\n")); f.close(); print("linhas: ", o.size()); quit()

func _titulo(o: PackedStringArray, s: String) -> void: o.append(s); o.append("-".repeat(s.length()))
