# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.

## PENDENTE
- **T-0012** Pacote que nem o Godot entende enche o registro do anfitrião (baixa, `seguranca`)
- **T-0020** O teste de três jogadores falha por pressa quando a internet imitada é ruim (baixa, `rede`)
- **T-0021** Bandos que param no mesmo lugar ficam um dentro do outro por alguns segundos (baixa, `animais`)
- **T-0022** O teste chumbo falha por pressa quando a máquina está ocupada (baixa, `rede`)
- **T-0044** Ligar cada ferida de um amigo a um tiro que ele deu (baixa, `rede`)

## CONCLUÍDA (39)
- **T-0017** Amigo aceito pode dizer que feriu mais do que a arma permite e ficar com o prêmio (baixa, `rede`): O anfitrião conta, do que um amigo diz ter ferido, só o que a munição faria à queima-roupa naqueles órgãos (Fauna.teto), e só aceita morte que ela causaria. Nenhuma mensagem mudou; a conta do ferimento é a mesma na 1.1.1
- **T-0043** Teste t9 no mapa serra falhou (alta, `testes`): Era do teste: todo jogo aberto gravava as opções no mesmo arquivo. Com --perfil, que só os testes usam, cada um tem o seu. Quem joga continua com o mesmo arquivo de opções.
- **T-0026** O gancho diz "Teste registrado" a quem só leu o arquivo da bateria (baixa, `codigo`): O gancho só avisa quem executou a bateria ou o portão, e só com o resultado daquele comando.
- **T-0041** Vigia na nuvem com problema (alta, `testes`): A falha do vigia era um defeito do jogo, que aparecia por sorteio: caçador com água pela perna ficava a salvo. Corrigido na T-0042.
- **T-0042** Caçador com água pela perna fica a salvo dos ataques (média, `animais`): O animal que ataca entra na água atrás do caçador até a profundidade em que já desistia, 1,3 m. Antes ele fugia de água acima de 0,35 m e ficava rodeando.
- **T-0030** Quem é desligado na porta antes de entrar lê que o anfitrião encerrou a caçada (baixa, `rede`): Quem é desligado antes de entrar lê que não deu para entrar, por que pode ter sido e que tente de novo, e continua no menu. Nenhuma mensagem da rede mudou.
- **T-0032** Tronco caído não para bala nem chumbo (baixa, `fisica`): O tronco caído para bala e chumbo, com som de madeira, e deixa passar o tiro por cima. A forma é um cilindro de ponta a ponta do modelo; os galhos não contam. Ele também passa a tapar a vista do caçador para um animal, c
- **T-0033** Quem já mordeu e foge de um tiro às vezes ainda anda por cima do caçador (baixa, `animais`): Quem atacava e leva um tiro recua como quem larga o ataque, sem passar por cima do caçador nem dos outros do bando.
- **T-0014** Barraca e torre que o amigo já tinha guardadas não aparecem para os outros (baixa, `rede`): O amigo avisa das barracas e torres que já tinha guardadas quando chega a menos de 60 m de cada uma, uma vez por entrada. Nenhuma mensagem nova; limites iguais. Longe da obra os outros ainda não a veem no mapa; das guard
- **T-0029** No mapa, a torre que eu montei diz "Já mapeada." sem ter anotado zona nenhuma (baixa, `interface`): A ficha da torre que eu montei mostra só o título. A torre do mapa e a de um amigo não mudam.
- **T-0037** Quando o chumbo chega no animal, um quadro custa de 19 a 32 ms (média, `animais`): O quadro em que o chumbo chega ao bando ficou de 7 a 8 vezes mais leve, com os mesmos acertos. Bicho.raio pula o osso que a reta não alcança. Quase todo o custo era dele: os efeitos custavam até 0,3 ms com um disparo.
- **T-0040** Piorou no mapa savana: custo por quadro (média, `otimizacao`): Não é do jogo: na savana, o código de hoje e o de antes da T-0035 custam o mesmo nesta máquina, que está oscilando.
- **T-0039** Piorou no mapa pantanal: custo por quadro (média, `otimizacao`): Não é do jogo: esta máquina está mais lenta hoje. O código de antes da T-0035 também dá mais de 4 ms.
- **T-0028** A conta de tiros certos do diário soma duas vezes um disparo de chumbo (baixa, `programador`): Em Tiros certos, no diário, cada disparo que acerta soma um, em qualquer distância e ordem de chegada, também quando fere dois animais. A bala que só fere um continua somando um; a que atravessa e fere dois somava dois e
- **T-0034** Quando o anfitrião desmaia, os animais que atacavam os amigos também desistem (baixa, `programador`): Quando o anfitrião desmaia, só larga quem estava atrás dele. O animal que atacava ou espreitava um amigo continua atrás do amigo. No código, saiu de Jogo._desmaiou o laço que soltava todos: Fauna._atacar já larga quem ca
