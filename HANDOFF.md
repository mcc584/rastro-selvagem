# Rastro Selvagem: estado do trabalho

Atualizado em 2026-12-24, 02:50 UTC. Versão 1.0 entregue ao dono em 23/12, às 22:11 UTC, em três .zip. A 1.1 é uma atualização pequena, só com o `.exe`.

## Pedido
Jogo de caça para Windows parecido com theHunter: Call of the Wild, em .exe independente, só em primeira pessoa, sem pesca, com dinheiro, armas, veículos, biomas, chuva, rios, lagos e mar, animais próprios de cada mapa e multijogador com amigos. Testar tudo, gráficos caprichados. Depois do jogo pronto, criar a equipe de agentes que cuida dele. O vídeo da caçada foi deixado de lado pelo dono em 23/12, às 21:36 UTC; `tools/testes/filme.sh` grava quando ele quiser.

## Como gerar
```bash
godot --headless --path . --import
```
```bash
python3 tools/empacota.py
```
O envio aceita no máximo 500 MB por arquivo, então o jogo sai em três .zip (`build/envio/`): o `.exe` leva programa, interface e fontes, e `dados-1` a `dados-3.pck` levam o resto. `scripts/partes.gd` acha as partes ao abrir. Quando só mudar código ou menu, `python3 tools/empacota.py --so-exe` gera um .zip pequeno só com o `.exe`.
Godot 4.6.3 com os modelos de exportação da mesma versão.

## Como testar
```bash
tools/testes/rodar.sh tudo
```

## Fatos medidos
- Memória de vídeo: veja "Versão 1.1.2".
- Fechamento: o Godot 4.6.3 trava ao sair se ainda houver sombreador compilando em segundo plano. `main.gd` para o desenho e esvazia a fila antes de sair.
- Bateria inteira no código final (21:50 UTC): 44 testes aprovados, 4868 conferências certas, nenhuma errada. Resultado em `equipe/bateria_final.txt`.
- Rede no código final: três jogadores em cada mapa, 153 conferências, todas certas (21:56 UTC).
- Versão entregue, extraída dos três .zip e aberta no Wine: os três mapas abrem sem janela em 2,3 a 2,7 s, sem erro; Costa da Savana desenhada com janela; menu, botão Sair e aviso de parte faltando conferidos na tela. Antes da divisão, Serra Alta desenhada com janela. Os únicos erros no registro são da falta de placa de som neste computador.
- `RastroSelvagem.exe` entregue: 130.450.952 bytes, sha256 345b554c781382276a7a061789d5df4d8c385744c12f19790a62f50d08da3db9.
- Divisão conferida arquivo por arquivo: 1978 arquivos, nenhum faltando, nenhum repetido, conteúdo igual ao jogo inteiro.
- Sem placa de vídeo, abrir um mapa com janela leva minutos: o desenho por processador descomprime cada textura na mão. Os testes com imagem trocam as texturas por outras sem compressão (`tools/testes/solta.gd`) e desligam o 3D enquanto carregam.
- Quadros por segundo em placa de vídeo real: não medidos. Aqui só há desenho por processador.

## Estrutura
- `CLAUDE.md`: guia do projeto. `.claude/agents/`: os 27 agentes. `.claude/skills/`: os comandos e as regras da equipe. `.claude/settings.json`: os ganchos. `equipe/`: fila, donos dos arquivos, arquitetura, diário, portão, medidas e cópias de segurança. `tools/equipe/`: as ferramentas em Node, sem nada para instalar.
- `scripts/` jogo, `shaders/`, `assets/` prontos para usar, `tools/` geradores em Python (animais, armas, veículos, casas, mapas, sons, ícones).
- Entrada: `scenes/main.tscn` e `scripts/main.gd`. Argumentos depois de `--`: `--teste --perfil=nome --mapa=serra|pantanal|savana --hora=8.5 --clima=limpo --qualidade=0..3`.

## Repositório e rodadas automáticas
- `github.com/mcc584/rastro-selvagem`, público, ramo `main`, criado pelo dono. Ele autorizou enviar direto para `main`, sem pull request.
- Tarefa agendada "Equipe do Rastro Selvagem, rodada a cada 6 horas": 01:37, 07:37, 13:37 e 19:37 UTC. Ela escreve na sessão "Equipe do Rastro Selvagem", que tem o repositório ligado. Uma tarefa que abre sessão nova a cada disparo não serve: a sessão nasce sem o repositório (testado em 23/12, 22:55 UTC). O botão de disparar na mão também abre sessão nova. O texto dela só o dono muda, ou a sessão dela; ele manda seguir a skill `equipe`, que leva o pedido de rodada para a skill `rodada`.
- Computador novo: `tools/prepara_maquina.sh` levou 52 s na sessão da equipe, e a bateria rápida passou inteira lá (19 testes).

## Versão 1.1
- O que mudou para quem joga está em `build/LEIA-ME.txt`. No código: `scripts/jogo.gd` e `scripts/tela_posto.gd` (desmaio, viagem, escada, veículo e animal que morre na água), `scripts/perfil.gd`, `scripts/main.gd` e `scripts/telas.gd` (progresso salvo e avisos), `scripts/fauna.gd` e `scripts/bicho.gd` (bandos).
- Testes novos: `quedas`, `perfil`, `juntos` e, dentro do `t4`, o animal que morre em água funda. Portão `tudo`: resultado em `equipe/testes.jsonl` e no diário.
- Sai como atualização: só o `RastroSelvagem.exe` (130.463.560 bytes, sha256 761d2b232f843da3609bce16b0898ca18801eea3c5590bd0d9678de13ca920c2), com os `dados-1` a `dados-3.pck` da 1.0. Comparado com o `.exe` da 1.0 arquivo por arquivo: mudaram sete scripts e o número da versão, nada mais.
- Aberto no Wine com os `dados-N.pck` da 1.0 (`tools/testes/windows.sh`): os três mapas em 1,9 a 2,2 s, sem erro de script, e o dinheiro guardado continua depois de fechar e abrir. Sem janela: imagem, som e placa de vídeo não foram conferidos nesta versão no Wine.

## Versão 1.1.1
- Primeira rodada da equipe nova (24/12): T-0005 (`seguranca`), T-0006 (`animais`), T-0008 e T-0009 (conversa principal). O que mudou para quem joga está em `build/LEIA-ME.txt`.
- Rede: `scripts/compasso.gd` desconta o balanço da internet; a hora de quem manda vai no fim de três mensagens que já existiam, então a 1.1 joga junto. Toda mensagem passa por uma conferência em `scripts/rede.gd` (`MSG`: quem pode, quantas por segundo, que valores).
- Medido com internet imitada (`tools/testes/atraso.py`, 140 ms, 2% de perda), três jogos de verdade: amigo correndo tremia 12,6% da velocidade, agora 1,7%. Com 250 ms e 5% de perda, 12 entradas seguidas completas; antes, 3 de 12 ficavam com um veículo fantasma.
- Fechar a sala logo depois de abrir congelava o jogo por até 10 s quando nenhum roteador respondia; a procura agora termina em segundo plano.
- Testes novos: `suave`, `saida`, `intruso` e uma partida de três jogadores com internet imitada no fim da bateria `tudo`.
- Publicada em 24/12, 07:28 UTC. Portão `tudo`: 62 testes certos, 0 errados, 10.047 conferências. `RastroSelvagem.exe`: 130.477.032 bytes, sha256 `313102fe75dff7b055eadcb40a0aceba19b1879f67c040f8f188409625c1a7f7`. Em relação à 1.0 só mudaram scripts: os `dados-N.pck` continuam os mesmos.
- No Wine (`tools/testes/windows.sh`): os três mapas em 2,2 a 2,5 s, progresso guardado, e uma sala em que um programa abre, outro igual entra e um terceiro jogador, fora do Wine, vê os dois e espanta um animal. O menu foi visto na tela com "Versão 1.1.1".
- A saída do ataque foi vista na tela, quadro a quadro, com um javali: ele vira primeiro e depois corre.
- Sala cheia, medida depois da entrega (`tools/testes/cheia.sh`, oito jogos na mesma máquina, todos andando e atirando): 107 conferências certas, nenhuma mensagem de quem joga direito recusada, o anfitrião manda 0,4 Mbit/s e recebe 0,3. O nono lê que ninguém respondeu, em vez de "sala cheia": T-0013.
- O vigia do GitHub passou inteiro na versão publicada e encerrou sozinho o aviso nº 1.
- Não medido: dois computadores em casas diferentes e Windows de verdade.

## Equipe e automação
- Pedido do dono de 24/12: infraestrutura de agentes em 14 fases (auditoria, agentes, orquestrador, automação, fila, monitoramento, testes, versões, Meshy, painel, comandos). O pedido fala em jogo de JavaScript para navegador; o jogo é Godot para Windows e continua assim, e as automações são em Node, como pedido.
- Peças, todas em `tools/equipe/`: `fila.mjs` (tarefas), `ganchos.mjs` (ganchos do Claude Code), `resultados.mjs` (testes), `versao.mjs` (pontos de restauração, ramo `estavel`, publicação), `monitor.mjs` (vigia), `painel.mjs` (painel em http://127.0.0.1:4180), `estado.mjs` (números reais), `auditoria.mjs`, `meshy.mjs` e `glb.mjs` (modelos 3D).
- Duas sessões mexeram na arquitetura no mesmo dia. A sessão da equipe criou `animais`, `caca`, `interface`, `som` e `equipe/arquitetura.md`; a conversa principal juntou tudo: 27 agentes, um dono por arquivo, e o `arquitetura.md` passou a ser gerado.
- Provado em uma sessão separada do Claude Code, em cópia descartável do projeto: o resumo aparece ao abrir; envio forçado, `git clean -fdx`, edição da fila à mão e JSON quebrado são recusados ou avisados; o agente já começa com as regras da equipe; `claude --agent coordenador` chama outro agente.
- Limite medido: nas sessões da nuvem um agente não chama outro (`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1`). Quem chama é a conversa principal, por `/rodada` ou `/desenvolver`; o `coordenador` divide e confere.
- Medido na publicação da 1.1.0: a sessão da nuvem envia ramos, mas não envia marcas (403). A versão publicada fica em `equipe/versoes.jsonl` e no ramo `estavel`; ponto de restauração enviado vira o ramo `pontos/…`.
- Meshy: o dono decidiu ligar em 24/12, pela conexão do claude.ai (`https://mcp.meshy.ai/mcp`). O projeto declarava o mesmo endereço no `.mcp.json`, e pela documentação do Claude Code isso esconde a conexão da conta: a entrada saiu e a auditoria acusa se ela voltar. Nenhuma geração foi feita ainda; o caminho inteiro foi testado contra um servidor de mentira. O endereço de onde o arquivo baixa está fora da rede liberada das sessões daqui.

## Versão 1.1.2
- Pedido: `/otimizar`, sem alvo. A lógica já custava pouco (perto de 3 ms por quadro no pior caso daqui); o maior custo era a placa de vídeo.
- Medido com o 3D ligado, Serra Alta, janela de 640x360, desenho por processador. Médio: sede de 1716 para 1059 MB, mato de 1716 para 804. Baixo: sede de 1435 para 852, mato de 1436 para 773. Em Full HD, com o 3D desligado, só as texturas: Médio de 960 para 650 MB na sede e de 395 a 491 fora dela; Baixo de 638 para 474 e de 395 a 427. A reserva de reflexos não depende da janela.
- De onde veio: a reserva de reflexos era para 64 e cada mapa usa 7 (`reflection_count=8` em `project.godot`, 420 MB); as texturas grandes de casa, torre, veículo, caçador e animal ficam com um quarto do lado até alguém chegar perto (`scripts/tex_leve.gd`, quem avisa a distância é `_texturas` em `scripts/jogo.gd`); e os animais de um mapa saem da memória ao abrir outro (`AnimalLib.so`).
- Abrir um mapa lê do disco 964 MB antes e 658 agora na serra, 930 e 639 no pantanal, 921 e 600 na savana. O `.exe` no Wine, Serra Alta, duas vezes cada: com o disco frio, 3,3 e 3,4 s contra 4,4 e 4,4 s da 1.1.1; com tudo já na memória do sistema, 2,4 s contra 2,7 s. A primeira abertura depois de horas levou 20 s nesta máquina e é só o disco dela.
- Memória comum sem janela, três medidas: serra de 1383 para 1031 a 1047 MB, pantanal de 1337 para 1000, savana de 1350 para 982.
- Custo por quadro igual: seis pares alternados na serra, perto de 9 bichos, 3,03 ms antes e 3,09 agora, com 2,84 a 3,80 entre repetições iguais.
- A textura inteira chega uma por vez, a cada volta de 0,2 s, e já entra no material. Aqui, onde o processador faz o papel da placa, o quadro típico de chegada caiu de 16,7 para 12,5 ms (sem chegada: 9). Ainda há quadros de 25 a 40 ms com textura de 4096: a linha principal do Godot espera a cópia para a placa acabar (`_wait_for_transfer_worker`). Ler o arquivo e separar memória não pesam no quadro. Em placa de verdade a cópia é muito mais rápida, mas isso não foi medido.
- Conferido na imagem: por dentro da sede, do salão e de um posto, quadro igual ao da 1.1.1 (diferença máxima de 1 em 255). No ponto exato da troca, com casa, torre, veículo, mobília e os 20 animais: no máximo 0,6% dos pontos do animal mudam mais de 4 em 255, nas patas da onça.
- Modelo novo com textura de 2048 ou mais: entre com ele em `DENSO` (pontos da textura por metro) e avise a distância, ou ele fica inteiro o tempo todo. Sombreador que usa `textureLod` com número fixo muda com o tamanho da textura: o pelo em camadas usa, por isso o animal a menos de 26 m é sempre inteiro.
- Teste novo: `texturas`. A linha "mapa aberto" do registro diz quantos modelos estão leves, e `tools/testes/windows.sh` recusa o `.exe` se for zero.
- Portão `tudo` (25/12, 01:11 UTC): 66 testes certos, 0 errados. `RastroSelvagem.exe`: 130.488.472 bytes, sha256 `971bfa4225d0dbb9648fb5ea30a0328e242a8b4e54cf92a0731fca0ff55ff003`. Os `dados-N.pck` da 1.0 continuam valendo: só mudaram scripts e a configuração do projeto. Leva também T-0007, T-0010 e T-0011.
- No Wine (`tools/testes/windows.sh`): os três mapas em 2,4 a 3,1 s, progresso guardado, e uma sala com dois programas e um terceiro jogador, 11 certos e 0 errados.
- Não medido: quadros por segundo e tranco em placa de verdade, Windows de verdade e som.
- Comprimir mais as texturas (Basis) foi medido e não vale: o arquivo cai no máximo 26% e abrir um mapa demora uns 10 s a mais.

## Falta decidir com o dono
- Nada em aberto sobre o Meshy além de ele entrar na conta dele em claude.ai/customize/connectors e dizer qual modelo quer primeiro.
