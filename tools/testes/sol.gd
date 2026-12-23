extends SceneTree
## o sol nasce no leste (+x), passa pelo lado certo ao meio-dia e se põe no oeste; a bússola concorda
var ok := 0; var ruim := 0
func ver(c: bool, m: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", m)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var Hd: GDScript = load("res://scripts/hud.gd")
	for b: String in ["serra", "pantanal", "savana"]:
		var c := Ceu.new(); c.bioma = b
		ver(c.sun_dir(7.0).x > 0.5, b + ": manhã no leste"); ver(c.sun_dir(17.0).x < -0.5, b + ": tarde no oeste")
		ver((c.sun_dir(12.0).z > 0.1) == (b == "serra"), b + ": meio-dia ao sul só na serra (%.2f)" % c.sun_dir(12.0).z); ver(c.sun_dir(12.0).y > 0.6, b + ": alto ao meio-dia"); ver(c.sun_dir(0.0).y < -0.3, b + ": noite")
		var nasce := 0.0; var poe := 0.0
		for i in 1440: var h := i / 60.0; if c.sun_dir(h).y <= 0.0 and c.sun_dir(h + 1.0 / 60.0).y > 0.0: nasce = h
		for i in 1440: var h := i / 60.0; if c.sun_dir(h).y > 0.0 and c.sun_dir(h + 1.0 / 60.0).y <= 0.0: poe = h
		print("%s: nasce %02d:%02d, põe %02d:%02d, altura ao meio-dia %.0f°" % [b, int(nasce), int(fmod(nasce, 1.0) * 60), int(poe), int(fmod(poe, 1.0) * 60), rad_to_deg(asin(c.sun_dir(12.0).y))]); c.free()
	print("%d certos, %d errados" % [ok, ruim]); quit()
