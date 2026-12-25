# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.

## PENDENTE
- **T-0037** Quando o chumbo chega no animal, um quadro custa de 19 a 32 ms (média, `animais`)
- **T-0012** Pacote que nem o Godot entende enche o registro do anfitrião (baixa, `seguranca`)
- **T-0014** Barraca e torre que o amigo já tinha guardadas não aparecem para os outros (baixa, `rede`)
- **T-0017** Amigo aceito pode dizer que feriu mais do que a arma permite e ficar com o prêmio (baixa, `rede`)
- **T-0020** O teste de três jogadores falha por pressa quando a internet imitada é ruim (baixa, `rede`)
- **T-0021** Bandos que param no mesmo lugar ficam um dentro do outro por alguns segundos (baixa, `animais`)
- **T-0022** O teste chumbo falha por pressa quando a máquina está ocupada (baixa, `rede`)
- **T-0026** O gancho diz "Teste registrado" a quem só leu o arquivo da bateria (baixa, `codigo`)
- **T-0029** No mapa, a torre que eu montei diz "Já mapeada." sem ter anotado zona nenhuma (baixa, `interface`)
- **T-0030** Quem é desligado na porta antes de entrar lê que o anfitrião encerrou a caçada (baixa, `rede`)
- **T-0032** Tronco caído não para bala nem chumbo (baixa, `fisica`)
- **T-0033** Quem já mordeu e foge de um tiro às vezes ainda anda por cima do caçador (baixa, `animais`)

## CONCLUÍDA (26)
- **T-0028** A conta de tiros certos do diário soma duas vezes um disparo de chumbo (baixa, `programador`): Em Tiros certos, no diário, cada disparo que acerta soma um, em qualquer distância e ordem de chegada, também quando fere dois animais. A bala que só fere um continua somando um; a que atravessa e fere dois somava dois e
- **T-0034** Quando o anfitrião desmaia, os animais que atacavam os amigos também desistem (baixa, `programador`): Quando o anfitrião desmaia, só larga quem estava atrás dele. O animal que atacava ou espreitava um amigo continua atrás do amigo. No código, saiu de Jogo._desmaiou o laço que soltava todos: Fauna._atacar já larga quem ca
- **T-0035** Perto de um bando grande, cada bago de chumbo confere todos os animais desenhados e o quadro pesa (média, `fisica`): Atirar de espingarda perto de um bando grande pesa bem menos enquanto o chumbo voa: com 60 bagos, o quadro cai de 3,6 para 1,1 ms na serra, de 3,2 para 1,1 no Pantanal e de 1,6 para 0,9 na savana. O que o tiro acerta não
- **T-0036** O bagos falha às vezes: a bala rente ao tronco raspa nele (baixa, `programador`): O tiro rente à planta no teste bagos tem três milímetros de folga. O jogo não muda.
- **T-0038** O t4 falha às vezes na serra quando o cervo está em um barranco (baixa, `testes`): O teste de tiro escolhe um cervo em chão pouco inclinado e confere a linha do tiro a cada 10 cm: um tronco fino cabia entre as três linhas de antes. O jogo não muda.
- **T-0016** Quem acaba de entrar e fere um bicho bravo causa erro no registro do anfitrião (baixa, `animais`): Quem acaba de entrar e fere um animal bravo não causa mais erro no anfitrião: o animal foge na hora e a ferida continua sendo de quem atirou. A pista estava certa: Jogo.entrou, só no anfitrião, agora põe o amigo na tabel
- **T-0023** Quem larga o ataque porque o caçador entrou no carro anda para a frente, por cima dele (baixa, `animais`): Quando o caçador entra no carro ou cai no meio de um ataque, quem estava em volta recua de frente para ele, vira e vai embora, tenha mordido ou não. Ninguém mais passa por cima dele: 0 de 1.130 animais nos três mapas (an
- **T-0027** Chumbo atravessa tronco e pedra: só o primeiro bago para (média, `fisica`): O chumbo agora para no tronco em pé e na pedra, como a bala. Antes só o primeiro bago parava, e os outros feriam o animal através do tronco. Vale também para o disparo de um amigo. Quem atira rente a um tronco perde só o
- **T-0018** Dois que saem no mesmo quadro deixam linhas de erro no registro do anfitrião (baixa, `rede`): Resolvida pela T-0031: nada mais é mandado a quem acabou de sair. Sete amigos saindo no mesmo instante deixam zero linhas de erro.
- **T-0031** O anfitrião confere quem bate antes de aceitar a conexão (alta, `rede`): O anfitrião confere quem bate antes de aceitar a conexão. Nada muda para quem entra: 1.1.1 e 1.1.2 continuam entrando. Com gente batendo sem parar, a resposta para os amigos caiu de 50 para 16 ms.
- **T-0013** Sala cheia: o nono amigo lê que ninguém respondeu (média, `rede`): Com oito na sala, quem tenta entrar lê na hora que ela está cheia e continua no menu; antes esperava 9 s e lia que ninguém respondeu. Quem tem a 1.1.1 ou a 1.1.2 lê o mesmo, se o anfitrião atualizou.
- **T-0015** Cada bago de chumbo conta como um tiro na colheita (média, `programador`, depois de T-0010): Um disparo de chumbo conta como um tiro na colheita, por mais bagos que acerte: recebe os 15% e a experiência de um só tiro, entra em Abatidos com um só tiro e cumpre contrato de um só tiro. Dois disparos contam dois, tr
- **T-0019** No mapa, a barraca de um amigo aparece como "Sua barraca" (baixa, `interface`): No mapa, a barraca que um amigo montou aparece como "Barraca de um amigo", sem nome; a própria continua "Sua barraca". A torre de um amigo aparece como "Torre de um amigo" e não diz mais "Já mapeada."; a própria e as do 
- **T-0024** O jogo reserva espaço para 64 reflexos na placa de vídeo e usa 7 (alta, `otimizacao`): A reserva de reflexos na placa de vídeo caiu de 64 para 8 lugares; cada mapa usa 7. Só isso tirou 420 MB (Médio, serra, 3D ligado, 640x360: de 1716 para 1296 MB). Por dentro da sede, do salão e de um posto a imagem é a m
- **T-0025** Textura cheia de casa, torre, carro e amigo só entra na placa de vídeo quando alguém está perto (alta, `otimizacao`): Casa, torre, veículo, amigo e os 20 animais ficam com a textura pequena até alguém chegar perto; a inteira chega em segundo plano, uma por vez, 10 m antes de fazer falta, e sai 8 s depois que ninguém precisa. Com T-0024,
