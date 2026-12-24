# Arquitetura do jogo e quem cuida de cada parte

Base: o desenho que o dono mandou em 24/12/2026. O desenho sugere Three.js como proposta inicial; o jogo já está pronto em Godot 4.6.3, para Windows, e continua nele. Trocar de motor é decisão do dono, nunca de um agente.

Uma camada usa as de baixo: a tela mostra o que os sistemas calculam, e não calcula por conta própria.

## 1. Camada principal
| Bloco | Agente | Arquivos | Testes |
|---|---|---|---|
| Interface e menus | `interface` | `telas.gd`, `tela_*.gd`, `ui_kit.gd`, `vitrine.gd`, `textos.gd` | `t5`, `t7`, `trocas` |
| HUD | `interface` | `hud.gd` | `lente`, `t8`, `trocas` |
| Controles e opções | `interface` | `cfg.gd`, menos `PRESETS` | `t9` |
| Câmera | `caca` | `cacador.gd` | `lente`, `trocas`, `t2` |

## 2. Motor 3D (Godot 4.6.3)
| Bloco | Agente | Arquivos | Testes |
|---|---|---|---|
| Renderização, sombras e efeitos | `graficos` | `PRESETS` em `cfg.gd`, `tex_leve.gd` | `vig`, foto |
| Iluminação | `graficos` | `ceu.gd`, `shaders/ceu.gdshader` | `sol`, foto |
| Materiais e texturas | `graficos` | `shaders/` | foto |
| Água e partículas | `graficos` | `shaders/agua.gdshader`, `efeitos.gd` | foto, `t4` |
| Modelos e animações | dono do sistema que usa o modelo; `meshy` quando for modelo novo de lá | `animal_lib.gd` (`animais`), `arma_lib.gd` e `corpo.gd` (`caca`), `prop_lib.gd` (`mundo`) | foto e o teste do sistema |

## 3. Sistemas do jogo
| Bloco | Agente | Arquivos | Testes |
|---|---|---|---|
| Mundo e terreno | `mundo` | `land.gd`, `quad_lod.gd`, `lugares.gd`, `veiculo.gd`, `prop_lib.gd` | `t2`, `t3`, `t3b`, `t6`, `t7`, `maos_veic` |
| Vegetação | `mundo` | `flora.gd`, `relva.gd`, `plants.gd` | `t1`, `t8`, `t10` |
| Clima | `graficos` | `ceu.gd` | `t5`, foto |
| IA dos animais | `animais` | `fauna.gd`, `bicho.gd`, `species.gd`, `animal_lib.gd` | `fauna`, `t4`, `t10` |
| Jogador e movimentação | `caca` | `cacador.gd`, `corpo.gd`, `boneco.gd` | `t1`, `t5`, `t7` |
| Armas e balística | `caca` | `balistica.gd`, `armas.gd`, `arma_*.gd` | `t4`, `lente`, `trocas` |
| Rastreamento e caça | `caca` | `rastro.gd` | `t4` |
| Missões e progressão | `design` | `contratos.gd`, `conquistas.gd` | `t5`, `t8` |
| Inventário e equipamentos | `design` decide, `programador` faz | itens em `perfil.gd` | `t5`, `t8` |
| Áudio espacial | `som` | `som.gd` | `ronco`, `t4` |
| Salvamento | `programador`, conferido por `seguranca` | `perfil.gd` | `t5`, `t8` |

## 4. Base comum
Não vem do desenho: a imagem estava cortada depois dos sistemas. São as partes do jogo que sobraram.

| Bloco | Agente | Arquivos | Testes |
|---|---|---|---|
| Abertura e caçada | `programador` | `main.gd`, `jogo.gd`, `partes.gd` | `t1`, `partes` |
| Jogo com amigos | `programador`, conferido por `seguranca` | `rede.gd` | `redes` |
| Ferramentas de foto | quem estiver usando | `dev_*.gd` | |

Trabalham em todas as camadas: `gerente`, `coordenador`, `prompts`, `bugs`, `codigo`, `otimizacao`, `seguranca`, `testes`.

## Como usar
- Cada tarefa diz a camada e o bloco. Quem faz é o agente do bloco; função nova que atravessa vários blocos é do `programador`.
- Para mexer em arquivo de outro bloco, combine a ordem com quem conduz a rodada: um agente por arquivo de cada vez.
- `species.gd` é de `animais` e `armas.gd` é de `caca`, mas preço, prêmio e nível quem decide é `design`.
- Se mudou uma camada de baixo, rode também os testes dos blocos de cima que a usam.
- Arquivo novo em `scripts/` entra nesta tabela na mesma tarefa. Bloco sem agente é assunto do `gerente`.
