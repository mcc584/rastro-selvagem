# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.

## EM EXECUÇÃO
- **T-0030** Quem é desligado na porta antes de entrar lê que o anfitrião encerrou a caçada (baixa, `rede`)
- **T-0032** Tronco caído não para bala nem chumbo (baixa, `fisica`)
- **T-0033** Quem já mordeu e foge de um tiro às vezes ainda anda por cima do caçador (baixa, `animais`)

## PENDENTE
- **T-0012** Pacote que nem o Godot entende enche o registro do anfitrião (baixa, `seguranca`)
- **T-0017** Amigo aceito pode dizer que feriu mais do que a arma permite e ficar com o prêmio (baixa, `rede`)
- **T-0020** O teste de três jogadores falha por pressa quando a internet imitada é ruim (baixa, `rede`)
- **T-0021** Bandos que param no mesmo lugar ficam um dentro do outro por alguns segundos (baixa, `animais`)
- **T-0022** O teste chumbo falha por pressa quando a máquina está ocupada (baixa, `rede`)
- **T-0026** O gancho diz "Teste registrado" a quem só leu o arquivo da bateria (baixa, `codigo`)

## CONCLUÍDA (31)
- **T-0014** Barraca e torre que o amigo já tinha guardadas não aparecem para os outros (baixa, `rede`): O amigo avisa das barracas e torres que já tinha guardadas quando chega a menos de 60 m de cada uma, uma vez por entrada. Nenhuma mensagem nova; limites iguais. Longe da obra os outros ainda não a veem no mapa; das guard
- **T-0029** No mapa, a torre que eu montei diz "Já mapeada." sem ter anotado zona nenhuma (baixa, `interface`): A ficha da torre que eu montei mostra só o título. A torre do mapa e a de um amigo não mudam.
- **T-0037** Quando o chumbo chega no animal, um quadro custa de 19 a 32 ms (média, `animais`): O quadro em que o chumbo chega ao bando ficou de 7 a 8 vezes mais leve, com os mesmos acertos. Bicho.raio pula o osso que a reta não alcança. Quase todo o custo era dele: os efeitos custavam até 0,3 ms com um disparo.
- **T-0040** Piorou no mapa savana: custo por quadro (média, `otimizacao`): Não é do jogo: na savana, o código de hoje e o de antes da T-0035 custam o mesmo nesta máquina, que está oscilando.
- **T-0039** Piorou no mapa pantanal: custo por quadro (média, `otimizacao`): Não é do jogo: esta máquina está mais lenta hoje. O código de antes da T-0035 também dá mais de 4 ms.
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
