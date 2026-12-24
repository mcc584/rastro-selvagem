---
name: auditoria-total
description: "Auditoria completa do projeto por todos os departamentos relevantes, sem alterar nada. Consome bastante uso do plano."
argument-hint: "[pasta ou área, opcional]"
disable-model-invocation: true
---

Se o projeto tiver `.claude/skills/auditoria-total/SKILL.md` na pasta dele, pare aqui: leia aquele arquivo e siga-o no lugar deste.

Escopo: $ARGUMENTS (vazio significa o projeto inteiro).

1. Mapeie o projeto uma vez: tecnologia, pastas principais, comandos de build e teste. Passe esse resumo a cada agente para ninguém repetir a leitura.
2. Rode build, lint e testes uma vez e compartilhe o resultado.
3. Chame os agentes em grupos de até quatro, com a ordem explícita de **só relatar, sem alterar arquivos**:
   - `cto`, `revisor-de-codigo`, `especialista-em-seguranca`, `especialista-em-desempenho`
   - `engenheiro-de-testes`, `especialista-em-devops`, `desenvolvedor-frontend`, `desenvolvedor-backend`
   - `designer-ui-ux`, `diretor-criativo`, `especialista-em-aplicativos`, `especialista-em-correcao-de-erros`

   Deixe de fora quem não tem o que avaliar neste projeto e diga quem ficou.
4. Confira no código cada achado crítico ou alto. Junte os repetidos e descarte o que não se confirmar.
5. `diretor-de-qualidade` dá a avaliação geral e `gerente-de-projetos` ordena as correções.
6. Entregue uma tabela com gravidade, problema, local, correção e tamanho (P, M, G), começando pelos críticos. Pergunte quais corrigir; não corrija por conta própria.
