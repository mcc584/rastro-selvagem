# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`.

## PENDENTE
- **T-0005** Mensagem ruim que chega pela rede (alta, `seguranca`)
- **T-0006** Animal que sai do ataque dá um passo de lado rápido demais (média, `animais`)
- **T-0007** Bandos diferentes que se cruzam ainda podem se sobrepor (baixa, `animais`)

## CONCLUÍDA (4)
- **T-0001** O progresso não se perde nem impede o jogo de abrir (crítica, `seguranca`): Três cópias do progresso (a principal, a anterior e a de quando o jogo abriu), arquivo danificado guardado à parte com aviso no menu, nova tentativa sozinha com o disco cheio, e a saída só diz que guardou quando guardou.
- **T-0002** Desmaiar, dormir, viajar, escada e veículo, um no meio do outro (alta, `testes`): Ninguém mais fica preso na tela escura, sentado em nada ou puxado de volta para a torre; não dá para levar embora o veículo com um amigo dentro nem dormir com uma fera atacando.
- **T-0003** Animais do mesmo bando ficam um dentro do outro (alta, `bugs`): Sobreposição dentro do bando caiu de 1 a 5% para 0,02 a 0,7% das medidas, e perto do caçador de 30 a 38% para 3 a 8%, sem custar mais por quadro. O jacaré tinha ficado lento para morder e foi corrigido na conferência.
- **T-0004** Animal que morre em água funda não podia ser recolhido (alta, `principal`): Quem nada até o animal recolhe do mesmo jeito que em terra. O teste agora mata um animal na água de propósito.
