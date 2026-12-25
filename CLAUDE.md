# Rastro Selvagem

Jogo de caça em primeira pessoa para Windows, feito em Godot 4.6.3 (Forward+, Jolt, GDScript). Três mapas, 20 espécies, até 8 jogadores.

## Regras do dono do jogo
- Caçador só em primeira pessoa, em tudo: a pé, na torre e nos veículos.
- Só caça. Não existe pesca.
- O jogo abre sozinho no Windows, sem instalar nada e sem depender do Claude.
- Nada copiado de outro jogo: nomes, mapas, modelos, sons e marcas são próprios ou de licença livre. O que vier de fora entra em `build/LICENCAS.txt`.
- Falar com o dono em português do Brasil, curto, começando pelo resultado.
- Nunca dizer que algo funciona sem ter rodado. Dizer o que foi testado, o que falhou e o que não deu para testar.

## Comandos
- Bateria rápida (um minuto): `tools/testes/rodar.sh rapido`
- Bateria inteira: `tools/testes/rodar.sh tudo` (alguns minutos; termina com três jogadores em rede e com internet imitada)
- Um teste: `tools/testes/rodar.sh t4`
- Portão de qualidade: `equipe/portao.sh` (obrigatório antes de dar qualquer trabalho por pronto)
- Importar arquivos novos: `godot --headless --path . --import`
- Gerar o jogo para enviar: `tools/empacota.py` exporta, divide em três .zip de menos de 500 MB (`build/envio/`) e confere arquivo por arquivo. O .exe leva programa e interface; `dados-1` a `dados-3.pck` levam o resto, e `scripts/partes.gd` acha cada um ao abrir
- Atualização que só mexe em `scripts/`, `shaders/` ou menus: `tools/empacota.py --so-exe` gera um .zip pequeno; quem já tem os `dados-N.pck` só troca o .exe
- Tudo em um .exe só: `godot --headless --path . --export-release "Windows" build/RastroSelvagem.exe`
- Foto do jogo rodando: `tools/testes/foto.sh` (leia o começo do arquivo; usa muita memória, uma por vez)
- Vídeo de uma caçada: `tools/testes/filme.sh saida.mp4` (perto de meia hora sem placa de vídeo) e `tools/testes/pisca.py` para achar quadros que piscam na gravação
- Avisos do compilador (variável sem uso, valor nunca definido): `tools/testes/avisos.sh`, um segundo; já faz parte das baterias
- Troca de arma, luneta, veículo, torre, menus e viagem sem pisca: `tools/testes/rodar.sh lente trocas`

## Equipe e automação
- 27 agentes em `.claude/agents/`; quem conduz é o `coordenador`. Cada arquivo tem um dono só, em `equipe/areas.json`. `equipe/arquitetura.md` mostra as camadas do jogo, quem cuida de cada bloco e os testes dele; sai de `equipe/arquitetura.json` por `node tools/equipe/estado.mjs arquitetura --grava`.
- Fila central: `node tools/equipe/fila.mjs` (cada tarefa é um arquivo em `equipe/tarefas/`; `equipe/fila.md` é gerado, não se edita). Tarefa só conclui com prova registrada.
- Comandos: `/equipe`, `/status`, `/desenvolver`, `/auditoria`, `/testar`, `/otimizar`, `/relatorio`, `/3d`, `/backup`, `/publicar`; e mais `/rodada` (a da tarefa agendada) e `/painel`.
- Ganchos em `.claude/settings.json`: resumo ao abrir, conferência depois de cada arquivo mudado e recusa do que é perigoso (apagar o projeto, envio forçado, jogo sem portão indo para `main`, chave em arquivo, arquivo reservado por outra tarefa).
- Vigia: `node tools/equipe/monitor.mjs passa` nesta máquina; `.github/workflows/vigia.yml` no GitHub, a cada envio e uma vez por dia, sem depender de conversa aberta.
- Antes de mexer: `node tools/equipe/versao.mjs ponto "motivo"`. Para desfazer: `lista` e `volta <número>`. O ramo `estavel` é a última versão publicada, registrada em `equipe/versoes.jsonl`; `main` é o desenvolvimento.
- Testes das ferramentas: `node --test tools/equipe/testes/*.test.mjs`. O `.exe` no Wine: `tools/testes/windows.sh`. Sala cheia, com oito jogos de verdade: `tools/testes/cheia.sh` (11 GB de memória, fora da bateria).

## Repositório
- `github.com/mcc584/rastro-selvagem`, ramo `main`. É público: nada de chave, e-mail, nome de pessoa ou caminho deste computador em arquivo nenhum.
- Só entra em `main` o que passou no portão `tudo`. Uma mensagem curta por mudança, em português, dizendo o que mudou para quem joga.
- Nada com mais de 50 MB em um arquivo só. O jogo gerado (`build/partes/`, `build/envio/`) fica fora.
- Computador novo: `tools/prepara_maquina.sh` instala o Godot e importa tudo em um ou dois minutos, com as texturas em qualidade menor. Serve para testar. `--exporta` prepara a atualização pequena; `--completo` importa na qualidade final (mais de meia hora) e é obrigatório para gerar os três .zip ou julgar textura de perto; `--arte` instala o que os geradores de `tools/` usam. `cat .godot/qualidade_importada` diz em que modo a máquina está (sem o arquivo, é a final).

## Onde está cada coisa
- `scenes/main.tscn` e `scripts/main.gd`: abertura, carregamento e fechamento.
- `scripts/jogo.gd`: a caçada. `cacador.gd` jogador, `fauna.gd` e `bicho.gd` animais, `species.gd` dados das espécies, `balistica.gd` tiro, `rastro.gd` pegadas e sangue, `veiculo.gd` carros, `lugares.gd` casas e torres, `ceu.gd` hora e clima, `land.gd` relevo, `flora.gd` e `relva.gd` vegetação, `rede.gd` amigos (`compasso.gd` alisa o movimento deles na internet, `porta.gd` é a conexão do anfitrião), `perfil.gd` progresso, `contratos.gd` missões, `armas.gd` preços e dados da loja, `cfg.gd` opções e qualidades gráficas, `hud.gd` painel, `telas.gd` e `tela_*.gd` menus.
- `shaders/`, `assets/` prontos, `tools/` geradores em Python que criam modelos, texturas, mapas e sons.

## Armadilhas já conhecidas
- `if A: x; if B: y; z` em uma linha põe `z` dentro do segundo `if`.
- `if A: if B: x` seguido de `else` ou `elif` na linha de baixo: o `else` gruda no `if B`, não no `if A`. Foi o que deixou o som do motor falhando. `tools/testes/liga.py` acusa; nenhum aviso dele é inofensivo.
- Linha nova só com tabulação; tabulação misturada com espaço quebra o script.
- Classe usada por ferramenta (`-s`) não pode citar autoload (Cfg, Perfil, Som, Rede) direto.
- Partícula com `billboard` precisa de `billboard_keep_scale = true`, senão ignora o tamanho.
- Climas válidos: limpo, nuvens, nublado, neblina, chuva, temporal.
- Norte é -z e leste é +x. Rumo = -yaw.
- Ao sair, o jogo para de desenhar e esvazia a fila de tarefas antes de fechar (`main.gd`). Não troque por `quit()` direto: o Godot 4.6.3 trava.
- Depois de mudar o caçador de lugar, a posição interpolada ainda é a antiga por um quadro: use `colocar()`, que já trata disso.
- Textura grande de modelo só fica inteira perto (`scripts/tex_leve.gd`): modelo novo com textura de 2048 ou mais entra na lista `DENSO`.
- O painel (`hud.gd`) roda depois do caçador (`process_priority = 10`), senão a máscara da luneta atrasa um quadro.
- Longe, o relevo é mais grosso: árvore distante segue `chao_visto()` em `shaders/planta.gdshaderinc`, senão flutua.
- Os testes começam com perfil novo; com perfil usado conferem menos coisas.
- Bichos, hora e clima são calculados só na máquina do anfitrião; o motorista calcula o próprio veículo.
