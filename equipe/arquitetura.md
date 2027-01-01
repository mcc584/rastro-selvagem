# Arquitetura do jogo e quem cuida de cada parte

Gerado de `equipe/arquitetura.json` por `node tools/equipe/estado.mjs arquitetura --grava`. Não edite aqui.

Desenho enviado pelo dono em 24/12/2026, cortado depois dos sistemas: a última parte são os blocos que o jogo tem e que não apareciam nele. A camada do meio previa Three.js; o jogo usa Godot, que é o que gera o programa independente para Windows. Trocar de motor é decisão do dono, nunca de um agente.

## 1. Jogo 3D: camada principal
| Bloco | Quem cuida | Arquivos | Testes |
|---|---|---|---|
| Interface e menus | `interface`, `narrativa` | `scripts/telas.gd`, `scripts/tela_mapa.gd`, `scripts/tela_diario.gd`, `scripts/tela_colheita.gd`, `scripts/tela_posto.gd`, `scripts/ui_kit.gd`, `scripts/textos.gd`, `scripts/vitrine.gd` | `t5`, `t9` |
| Câmera em primeira pessoa | `caca` | `scripts/cacador.gd` | `t2`, `lente`, `trocas` |
| Controles | `interface`, `compatibilidade` | `scripts/cacador.gd`, `scripts/cfg.gd` | `t9` |
| Painel de jogo (HUD) | `interface` | `scripts/hud.gd` | `sol`, `lente` |

## 2. Engine 3D: Godot 4.6.3
| Bloco | Quem cuida | Arquivos | Testes |
|---|---|---|---|
| Renderização 3D | `graficos`, `otimizacao` | `scripts/cfg.gd`, `scripts/quad_lod.gd`, `project.godot` | `vig`, `trocas` |
| Câmera e iluminação | `graficos` | `scripts/ceu.gd`, `shaders/ceu.gdshader`, `shaders/lente.gdshader` | `sol`, `lente` |
| Materiais e texturas | `graficos`, `otimizacao` | `shaders/terreno.gdshader`, `shaders/pelo.gdshader`, `shaders/casca.gdshader`, `scripts/tex_leve.gd` | `texturas` |
| Modelos e animações | `animacao`, `caca`, `mundo`, `meshy` | `scripts/animal_lib.gd`, `scripts/corpo.gd`, `scripts/boneco.gd`, `scripts/arma_mao.gd`, `scripts/prop_lib.gd` | `maos_veic` |
| Água e partículas | `graficos` | `shaders/agua.gdshader`, `shaders/respingo.gdshader`, `scripts/efeitos.gd` | foto do jogo rodando |
| Sombras e efeitos | `graficos` | `scripts/ceu.gd`, `scripts/efeitos.gd`, `shaders/fogo.gdshader` | foto do jogo rodando |

## 3. Sistemas do jogo
| Bloco | Quem cuida | Arquivos | Testes |
|---|---|---|---|
| Mundo e terreno | `mapas`, `mundo` | `scripts/land.gd`, `scripts/lugares.gd` | `t3`, `t3b`, `t7` |
| Vegetação e clima | `mundo`, `graficos` | `scripts/flora.gd`, `scripts/relva.gd`, `scripts/plants.gd`, `scripts/ceu.gd` | `t5`, `t8` |
| IA dos animais | `animais` | `scripts/fauna.gd`, `scripts/bicho.gd`, `scripts/species.gd` | `fauna`, `juntos`, `bandos` |
| Jogador e movimentação | `caca`, `fisica` | `scripts/cacador.gd` | `t1`, `t7`, `quedas` |
| Armas e balística | `caca`, `fisica` | `scripts/balistica.gd`, `scripts/armas.gd`, `scripts/arma_vm.gd`, `scripts/arma_mao.gd`, `scripts/arma_lib.gd` | `t4`, `lente`, `trocas` |
| Rastreamento e caça | `caca`, `animais` | `scripts/rastro.gd` | `t4`, `fauna` |
| Missões e progressão | `missoes`, `economia`, `design` | `scripts/contratos.gd`, `scripts/conquistas.gd` | `t5`, `t8` |
| Inventário e equipamentos | `economia`, `interface` | `scripts/armas.gd`, `scripts/tela_posto.gd`, `scripts/perfil.gd` | `t5`, `trocas` |
| Áudio espacial | `som` | `scripts/som.gd` | `ronco` |
| Salvamento | `dados`, `seguranca` | `scripts/perfil.gd` | `perfil` |

## 4. Também no jogo
| Bloco | Quem cuida | Arquivos | Testes |
|---|---|---|---|
| Abertura e andamento da caçada | `programador` | `scripts/main.gd`, `scripts/jogo.gd`, `scenes/main.tscn` | `t1`, `t5`, `quedas`, `bagos` |
| Jogo com até 8 amigos | `rede`, `seguranca` | `scripts/rede.gd`, `scripts/porta.gd`, `scripts/compasso.gd` | `rede`, `internet`, `suave`, `saida`, `intruso`, `chumbo`, `lotada`, `vagas` |
| Veículos | `mundo`, `fisica` | `scripts/veiculo.gd` | `t2`, `t3`, `t6`, `maos_veic` |
| Programa para Windows | `publicacao`, `compatibilidade` | `project.godot`, `export_presets.cfg`, `scripts/partes.gd`, `tools/empacota.py` | `partes`, `windows` |

## Em todas as camadas
- `coordenador`: Divide o pedido em tarefas, diz o que roda junto e confere as entregas.
- `gerente`: Prioridades, contratação, demissão e desempenho dos agentes.
- `prompts`: Transforma o pedido do dono em tarefa clara.
- `codigo`: Compilação, avisos, código solto e as ferramentas que os encontram.
- `bugs`: Defeitos relatados e vigia do jogo.
- `testes`: Bateria de testes e tudo o que ainda não tem teste.

## Regras
- Uma camada usa as de baixo. A tela mostra o que os sistemas calculam: conta de dinheiro, dano ou missão não mora na interface.
- Cada tarefa vai para o agente do bloco. Função que atravessa vários blocos é do `programador`.
- Mudou uma camada de baixo? Rode também os testes dos blocos de cima que a usam.
- Arquivo novo em `scripts/` ganha dono em `equipe/areas.json` e lugar em `equipe/arquitetura.json` na mesma tarefa.
