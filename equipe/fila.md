# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.

## PENDENTE
- **T-0027** Chumbo atravessa tronco e pedra: só o primeiro bago para (média, `fisica`)
- **T-0012** Pacote que nem o Godot entende enche o registro do anfitrião (baixa, `seguranca`)
- **T-0014** Barraca e torre que o amigo já tinha guardadas não aparecem para os outros (baixa, `rede`)
- **T-0016** Quem acaba de entrar e fere um bicho bravo causa erro no registro do anfitrião (baixa, `animais`)
- **T-0017** Amigo aceito pode dizer que feriu mais do que a arma permite e ficar com o prêmio (baixa, `rede`)
- **T-0018** Dois que saem no mesmo quadro deixam linhas de erro no registro do anfitrião (baixa, `rede`)
- **T-0020** O teste de três jogadores falha por pressa quando a internet imitada é ruim (baixa, `rede`)
- **T-0021** Bandos que param no mesmo lugar ficam um dentro do outro por alguns segundos (baixa, `animais`)
- **T-0022** O teste chumbo falha por pressa quando a máquina está ocupada (baixa, `rede`)
- **T-0023** Quem larga o ataque porque o caçador entrou no carro anda para a frente, por cima dele (baixa, `animais`)
- **T-0026** O gancho diz "Teste registrado" a quem só leu o arquivo da bateria (baixa, `codigo`)
- **T-0028** A conta de tiros certos do diário soma duas vezes um disparo de chumbo (baixa, `programador`)
- **T-0029** No mapa, a torre que eu montei diz "Já mapeada." sem ter anotado zona nenhuma (baixa, `interface`)
- **T-0030** Quem é desligado na porta antes de entrar lê que o anfitrião encerrou a caçada (baixa, `rede`)

## CONCLUÍDA (16)
- **T-0013** Sala cheia: o nono amigo lê que ninguém respondeu (média, `rede`): Com oito na sala, quem tenta entrar lê na hora que ela está cheia e continua no menu; antes esperava 9 s e lia que ninguém respondeu. Quem tem a 1.1.1 ou a 1.1.2 lê o mesmo, se o anfitrião atualizou.
- **T-0015** Cada bago de chumbo conta como um tiro na colheita (média, `programador`, depois de T-0010): Um disparo de chumbo conta como um tiro na colheita, por mais bagos que acerte: recebe os 15% e a experiência de um só tiro, entra em Abatidos com um só tiro e cumpre contrato de um só tiro. Dois disparos contam dois, tr
- **T-0019** No mapa, a barraca de um amigo aparece como "Sua barraca" (baixa, `interface`): No mapa, a barraca que um amigo montou aparece como "Barraca de um amigo", sem nome; a própria continua "Sua barraca". A torre de um amigo aparece como "Torre de um amigo" e não diz mais "Já mapeada."; a própria e as do 
- **T-0024** O jogo reserva espaço para 64 reflexos na placa de vídeo e usa 7 (alta, `otimizacao`): A reserva de reflexos na placa de vídeo caiu de 64 para 8 lugares; cada mapa usa 7. Só isso tirou 420 MB (Médio, serra, 3D ligado, 640x360: de 1716 para 1296 MB). Por dentro da sede, do salão e de um posto a imagem é a m
- **T-0025** Textura cheia de casa, torre, carro e amigo só entra na placa de vídeo quando alguém está perto (alta, `otimizacao`): Casa, torre, veículo, amigo e os 20 animais ficam com a textura pequena até alguém chegar perto; a inteira chega em segundo plano, uma por vez, 10 m antes de fazer falta, e sai 8 s depois que ninguém precisa. Com T-0024,
- **T-0007** Bandos diferentes que se cruzam ainda podem se sobrepor (baixa, `animais`): Em volta do caçador, os animais que atacam não passam mais por dentro uns dos outros: 0,00% das medidas na serra e no Pantanal e até 0,06% na savana (antes 4,8%, 3,1% e 6,2% na média dos três sorteios). Com o caçador and
- **T-0011** Quem entra depois não vê a barraca nem a torre de outro amigo (baixa, `rede`): Quem entra no meio da caçada vê as barracas e torres que os amigos montaram, e não só as do anfitrião. Quem sai e volta vê as mesmas, sem repetida, e a obra de um não entra no perfil do outro. Quem entra e sai sem parar 
- **T-0010** Chumbo fino em bicho grande entope a rede (média, `rede`): Tiro de chumbo fino em bicho grande não entope mais a sala, e quem entra e sai trocando de número também não: cada animal guarda no máximo nove números de jogador (os oito da sala e um que junta quem saiu) e até 300 feri
- **T-0005** Mensagem ruim que chega pela rede (alta, `seguranca`): Quem conecta e não foi aceito não mexe mais em nada da caçada. Mensagem com valor errado, fora da faixa, enorme ou em excesso é ignorada sem erro no registro, no anfitrião e no amigo. Quem abusa por 5 segundos seguidos é
- **T-0006** Animal que sai do ataque dá um passo de lado rápido demais (média, `animais`): O animal que larga o ataque não escorrega mais de lado. Antes ele saía a 2,4 m/s de lado em quase toda saída e chegava a 7,6 m/s, porque acelerava para a fuga com o passo ainda aberto. Agora ninguém anda de lado nem de r
- **T-0008** Jogo com amigos com atraso de internet de verdade (alta, `principal`): Pela internet, amigos, veículos e animais andam lisos: a hora de quem manda vai no fim de três mensagens que já existiam e scripts/compasso.gd desconta o balanço. Quem sai some logo, mesmo com pacote perdido; quem entra 
- **T-0009** O teste do disco cheio não roda na máquina do GitHub (alta, `principal`): O teste tenta dois jeitos de simular o disco cheio e, se o sistema não deixar nenhum, diz que não conferiu em vez de acusar o jogo. O aviso do vigia se encerra sozinho quando volta a passar.
- **T-0001** O progresso não se perde nem impede o jogo de abrir (crítica, `seguranca`): Três cópias do progresso (a principal, a anterior e a de quando o jogo abriu), arquivo danificado guardado à parte com aviso no menu, nova tentativa sozinha com o disco cheio, e a saída só diz que guardou quando guardou.
- **T-0002** Desmaiar, dormir, viajar, escada e veículo, um no meio do outro (alta, `testes`): Ninguém mais fica preso na tela escura, sentado em nada ou puxado de volta para a torre; não dá para levar embora o veículo com um amigo dentro nem dormir com uma fera atacando.
- **T-0003** Animais do mesmo bando ficam um dentro do outro (alta, `bugs`): Sobreposição dentro do bando caiu de 1 a 5% para 0,02 a 0,7% das medidas, e perto do caçador de 30 a 38% para 3 a 8%, sem custar mais por quadro. O jacaré tinha ficado lento para morder e foi corrigido na conferência.
