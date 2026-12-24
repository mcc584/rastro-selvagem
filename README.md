# Rastro Selvagem

Jogo de caça em primeira pessoa para Windows, sozinho ou com até 8 amigos. Feito em Godot 4.6.3.

![Serra Alta](assets/ui/capa_serra.jpg)

- **Três mapas de 4 x 4 km:** Serra Alta (montanha, mata e lagos), Pantanal (rios e alagados) e Costa da Savana (campo aberto e mar).
- **Vinte espécies**, cada mapa com as suas. Os animais têm rotina, ouvem passos, sentem cheiro no vento e deixam rastro. Alguns atacam.
- **Dinheiro, contratos e loja:** armas, lunetas, munição, chamarizes, quadriciclo e jipe.
- **Clima e hora do dia:** chuva, neblina, temporal, noite.

Como jogar, comandos e jogo em rede: [build/LEIA-ME.txt](build/LEIA-ME.txt).

## Gerar o jogo
Precisa do Godot 4.6.3 com os modelos de exportação da mesma versão. No Linux, este comando instala o que faltar:
```bash
tools/prepara_maquina.sh --exporta
```
Este gera os três .zip em `build/envio/`:
```bash
python3 tools/empacota.py
```

## Testar
```bash
tools/testes/rodar.sh rapido
```
```bash
tools/testes/rodar.sh tudo
```

## Onde está cada coisa
- `scripts/`, `shaders/`, `scenes/`: o jogo.
- `assets/`: modelos, texturas, sons e mapas prontos para usar. `tools/` tem os programas que os geraram.
- `equipe/` e `.claude/`: a equipe de agentes que cuida do jogo, com fila de tarefas, diário e portão de qualidade.
- `CLAUDE.md`: guia de quem mexe no código. `HANDOFF.md`: estado atual do trabalho.

## Licenças
Animais, armas, veículos, construções, mapas, sons e interface foram feitos para este jogo. O que veio de fora (texturas, ícones, letras, corpo do caçador e Godot) está em [build/LICENCAS.txt](build/LICENCAS.txt), com autores e termos.

## Equipe
O jogo é mantido por uma equipe de agentes do Claude Code (`.claude/agents/`), com fila de tarefas, testes obrigatórios e vigia. O painel mostra tudo com os dados do projeto, só nesta máquina:
```bash
node tools/equipe/painel.mjs
```
Depois, abra http://127.0.0.1:4180. Como a equipe trabalha está em [CLAUDE.md](CLAUDE.md).
