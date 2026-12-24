class_name Compasso
extends RefCounted
## Tira o balanço que a internet põe no movimento dos outros. Quem manda uma posição escreve junto a hora dela, no relógio de lá; daqui sai há quanto
## tempo aquilo aconteceu, descontado o atraso médio do caminho. Mensagem adiantada ou atrasada não puxa mais a imagem para a frente nem para trás.

var aqui := 0.0                        # relógio de quem recebe, em segundos: quem usa soma o passo de cada quadro
var _dif := 0.0                        # diferença média entre os dois relógios, já com o atraso do caminho
var _n := 0

## Hora do que anda na física, em milésimos.
static func agora() -> int: return int(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second)

func idade(la: int) -> float:
	if la <= 0: return 0.0             # a versão 1.1 não manda a hora: vale o momento em que chegou
	var d := aqui - la * 0.001
	if absf(d - _dif) > 1.0: _n = 0    # primeira mensagem, ou o relógio de lá parou e voltou
	_n += 1; _dif += (d - _dif) * maxf(1.0 / _n, 0.02)
	return clampf(d - _dif, -0.25, 0.5)
