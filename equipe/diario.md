# Diário da equipe

- 2026-12-23 22:12 UTC, RECUSADO (tudo): versão 1.0 entregue, dividida em três partes. 46 passaram, 11 falharam.
  - FALHOU t4 serra (90 certos, 1 errados, 14.7 s, 0 erros de script, 15 s): /tmp/rastro_testes/t4_serra.txt
  - FALHOU: acertou o bicho
  - FALHOU t4 pantanal (94 certos, 5 errados, 51.1 s, 0 erros de script, 51 s): /tmp/rastro_testes/t4_pantanal.txt
  - FALHOU: morreu do ferimento
  - FALHOU: ação de recolher (veio )
  - FALHOU: tela da colheita abre ()
  - FALHOU: recebeu dinheiro
  - FALHOU: carcaça some
  - FALHOU fauna savana (1126 certos, 2 errados, 0 erros de script, 20 s): /tmp/rastro_testes/fauna_savana.txt
  - FALHOU: jacare quase não leva tiro: 0
  - FALHOU: jacare sem pulmão {  }
- 2026-12-23 22:24 UTC, gerente: rodada 1 com duas tarefas. `seguranca`: arquivo de progresso danificado ou gravação que falha. `testes`: desmaiar, dormir e perder o veículo no meio de outra ação. Motivo: nenhum teste da bateria passa por isso, e a leitura do código (ainda sem rodar) aponta caminhos que apagam o progresso ou deixam quem joga preso. Ficaram fora: t4 e fauna, já com a conversa principal (às 22:12 falharam 3 testes, não 11: a contagem somou 8 linhas de detalhe); bando sobreposto, já com `bugs`; mensagens ruins pela rede, que são a próxima escolha.
- 2026-12-23 22:26 UTC, conversa principal: causa das 3 falhas das 22:12. As três eram dos testes, não do jogo. `t4` serra: havia um tronco na linha do tiro. `t4` pantanal: mirava em altura fixa e o cervo estava deitado; agora mira no pulmão, na pose em que o animal estiver. `fauna` savana: outro jacaré do bando ficou na frente e levou o tiro. Agora cada espécie é medida sozinha, em 5 poses. `t4` 99 certos nos três mapas; `fauna` 2196 (serra), 2311 (pantanal) e 2443 (savana), 0 errados. A medição do jacaré mostrou um defeito de verdade, os animais sobrepostos, que foi para `bugs`. Falta o portão `tudo` depois das entregas de `bugs` e `seguranca`.
- 2026-12-23 22:26 UTC, conversa principal: aviso novo no menu quando a placa não tem Vulkan (antes o jogo abria sem dizer nada). Conferido escondendo o Vulkan deste computador.
- 2026-12-24 02:39 UTC, APROVADO (tudo): equipe organizada pela arquitetura do dono; agentes novos animais, caca, interface e som. 49 passaram, 0 falharam.
