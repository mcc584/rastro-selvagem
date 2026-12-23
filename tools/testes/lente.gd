extends "base.gd"
## Luneta e binóculo: a máscara, o zoom e o modelo nas mãos mudam no mesmo quadro, sem piscar.
func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 9.0), "carregar"); var e: Node3D = j.eu; var normal: float = root.get_node("Cfg").fov; root.get_node("Perfil").d.itens.binoculo = 1; await fisica(60)
	ok(e.luneta != "", "começa com luneta na arma")
	for cena: String in ["mirar", "binoculo"]:
		for passo: float in [1.0 / 60.0, 1.0 / 30.0]:
			var soltos := 0; var vazios := 0; var vistos := 0; var gigante := 0
			for k in 260:
				if cena == "mirar":
					if k == 5: Input.action_press("mirar")
					if k == 130: Input.action_release("mirar")
				elif k in [5, 130]: Input.action_press("binoculo")
				elif k in [7, 132]: Input.action_release("binoculo")
				await process_frame
				var mascara: bool = j.hud.lente.visible; var zoom: bool = e.cam.fov < normal * 0.5
				if mascara: vistos += 1
				if mascara != zoom: soltos += 1
				if zoom and (e.vm.visible or e.vb.visible): gigante += 1
				if cena == "binoculo" and e.bin_o > 0.3 and not e.vb.visible and not mascara: vazios += 1
			ok(vistos > 40, "%s: viu pela lente (%d quadros)" % [cena, vistos]); ok(soltos == 0, "%s: máscara e zoom juntos (%d quadros fora)" % [cena, soltos]); ok(gigante == 0, "%s: nada nas mãos cobrindo o zoom (%d)" % [cena, gigante]); ok(vazios == 0, "%s: sem quadro vazio (%d)" % [cena, vazios])
			await quadros(60)
