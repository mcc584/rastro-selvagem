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
- Memória de vídeo, janela de 320x180: Baixo 1010 a 1031 MB; Médio 1420 MB; Alto até 1488 MB; Ultra até 1534 MB.
- Fechamento: o Godot 4.6.3 trava ao sair se ainda houver sombreador compilando em segundo plano. `main.gd` para o desenho e esvazia a fila antes de sair.
- Bateria inteira no código final (21:50 UTC): 44 testes aprovados, 4868 conferências certas, nenhuma errada. Resultado em `equipe/bateria_final.txt`.
- Rede no código final: três jogadores em cada mapa, 153 conferências, todas certas (21:56 UTC).
- Versão entregue, extraída dos três .zip e aberta no Wine: os três mapas abrem sem janela em 2,3 a 2,7 s, sem erro; Costa da Savana desenhada com janela; menu, botão Sair e aviso de parte faltando conferidos na tela. Antes da divisão, Serra Alta desenhada com janela. Os únicos erros no registro são da falta de placa de som neste computador.
- `RastroSelvagem.exe` entregue: 130.450.952 bytes, sha256 345b554c781382276a7a061789d5df4d8c385744c12f19790a62f50d08da3db9.
- Divisão conferida arquivo por arquivo: 1978 arquivos, nenhum faltando, nenhum repetido, conteúdo igual ao jogo inteiro.
- Sem placa de vídeo, abrir um mapa com janela leva minutos: o desenho por processador descomprime cada textura na mão. Os testes com imagem trocam as texturas por outras sem compressão (`tools/testes/solta.gd`) e desligam o 3D enquanto carregam.
- Quadros por segundo em placa de vídeo real: não medidos. Aqui só há desenho por processador.

## Estrutura
- `CLAUDE.md`: guia do projeto. `.claude/agents/`: os 13 agentes. `.claude/skills/equipe/`: a rodada da equipe (`/equipe`). `equipe/`: fila, diário, portão de qualidade e cópias de segurança.
- `scripts/` jogo, `shaders/`, `assets/` prontos para usar, `tools/` geradores em Python (animais, armas, veículos, casas, mapas, sons, ícones).
- Entrada: `scenes/main.tscn` e `scripts/main.gd`. Argumentos depois de `--`: `--teste --perfil=nome --mapa=serra|pantanal|savana --hora=8.5 --clima=limpo --qualidade=0..3`.

## Repositório e rodadas automáticas
- `github.com/mcc584/rastro-selvagem`, público, ramo `main`, criado pelo dono. Ele autorizou enviar direto para `main`, sem pull request.
- Tarefa agendada "Equipe do Rastro Selvagem, rodada a cada 6 horas": 01:37, 07:37, 13:37 e 19:37 UTC. Ela escreve na sessão "Equipe do Rastro Selvagem", que tem o repositório ligado. Uma tarefa que abre sessão nova a cada disparo não serve: a sessão nasce sem o repositório (testado em 23/12, 22:55 UTC). O botão de disparar na mão também abre sessão nova.
- Computador novo: `tools/prepara_maquina.sh` levou 52 s na sessão da equipe, e a bateria rápida passou inteira lá (19 testes).

## Versão 1.1
- O que mudou para quem joga está em `build/LEIA-ME.txt`. No código: `scripts/jogo.gd` e `scripts/tela_posto.gd` (desmaio, viagem, escada, veículo e animal que morre na água), `scripts/perfil.gd`, `scripts/main.gd` e `scripts/telas.gd` (progresso salvo e avisos), `scripts/fauna.gd` e `scripts/bicho.gd` (bandos).
- Testes novos: `quedas`, `perfil`, `juntos` e, dentro do `t4`, o animal que morre em água funda. Portão `tudo`: resultado em `equipe/testes.jsonl` e no diário.
- Sai como atualização: só o `RastroSelvagem.exe` (130.463.560 bytes, sha256 761d2b232f843da3609bce16b0898ca18801eea3c5590bd0d9678de13ca920c2), com os `dados-1` a `dados-3.pck` da 1.0. Comparado com o `.exe` da 1.0 arquivo por arquivo: mudaram sete scripts e o número da versão, nada mais.
- Aberto no Wine com os `dados-N.pck` da 1.0 (`tools/testes/windows.sh`): os três mapas em 1,9 a 2,2 s, sem erro de script, e o dinheiro guardado continua depois de fechar e abrir. Sem janela: imagem, som e placa de vídeo não foram conferidos nesta versão no Wine.

## Falta decidir com o dono
- Chave do Meshy AI, para o agente de modelos 3D.
