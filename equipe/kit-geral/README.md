# Kit geral de agentes

Quatorze agentes e cinco comandos de uso geral para o Claude Code. **Não fazem parte da equipe do Rastro Selvagem** e não ficam ativos por estarem nesta pasta: o jogo usa os agentes de `.claude/agents/`.

## Instalar para todos os projetos
```bash
EMPRESA="Nome da empresa" CEO="Nome" bash equipe/kit-geral/instalar.sh
```
Copia agentes e comandos para `~/.claude` e acrescenta um bloco marcado ao `~/.claude/CLAUDE.md`. O que já existia é guardado em `~/.claude/backups/`. Pode rodar de novo sem duplicar.

## Comandos
`/entrega-rigorosa`, `/auditoria-total`, `/otimizar`, `/design-premium` e `/corrigir`. Quando o projeto tem um comando com o mesmo nome, vale o do projeto.

`arquivos.txt` lista o que o instalador precisa, para quem baixa arquivo por arquivo.
