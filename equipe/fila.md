# Fila da equipe

Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.

## PENDENTE
- **T-0044** Ligar cada ferida de um amigo a um tiro que ele deu (baixa, `rede`)

## CONCLUÍDA (49)
- **T-0020** O teste de três jogadores falha por pressa quando a internet imitada é ruim (baixa, `rede`): O teste de três jogadores olha até 10 s em vez de esperar um tempo fixo. As conferências são as mesmas. Foi ele que mostrou a T-0049 e a T-0050.
- **T-0049** Veículos de amigos nascem um dentro do outro na garagem e ficam presos (alta, `rede`): O anfitrião escolhe uma vaga livre para cada veículo: a garagem ou o lugar mais próximo ao lado, sem outro veículo, pessoa, parede, árvore ou água. Nenhuma mensagem mudou; com anfitrião na 1.1.2 o defeito continua.
- **T-0050** Quem fecha o jogo com a internet ruim fica parado no mapa dos amigos por até 30 segundos (média, `rede`): Fechar o jogo espera os amigos saberem da saída, no máximo 2 s; sem perda de pacote é um instante.
- **T-0048** O teste dos bandos chega perto do tempo limite em máquina lenta (média, `testes`): O teste dos bandos virou dois, juntos e bandos, que rodam ao mesmo tempo. Nenhuma conferência saiu.
- **T-0022** O teste chumbo falha por pressa quando a máquina está ocupada (baixa, `rede`): O tempo do veículo não conta mais a leitura do disco nem os quadros longos da própria máquina; o limite de 0,3 s é o mesmo.
- **T-0047** Piorou no mapa savana: custo por quadro (média, `otimizacao`): Não é do jogo: a máquina está mais lenta. Desde a última medida boa só mudou a porta da sala, que não trabalha com um jogador só.
- **T-0045** Piorou no mapa serra: custo por quadro (média, `otimizacao`): Não é do jogo: a máquina está mais lenta. Desde a última medida boa só mudou a porta da sala, que não trabalha com um jogador só.
- **T-0046** Piorou no mapa pantanal: custo por quadro (média, `otimizacao`): Não é do jogo: a máquina está mais lenta. Desde a última medida boa só mudou a porta da sala, que não trabalha com um jogador só.
- **T-0012** Pacote que nem o Godot entende enche o registro do anfitrião (baixa, `seguranca`): A porta da sala sabe de quem é cada mensagem que o motor não entende. Com 30 em um segundo, o resto nem é lido e a pessoa é desligada. Nenhuma mensagem do jogo mudou.
- **T-0021** Bandos que param no mesmo lugar ficam um dentro do outro por alguns segundos (baixa, `animais`): O animal calmo escolhe onde parar, e por onde andar, olhando também os bandos vizinhos (centros a menos de 70 m). No ataque e na fuga nada muda.
- **T-0017** Amigo aceito pode dizer que feriu mais do que a arma permite e ficar com o prêmio (baixa, `rede`): O anfitrião conta, do que um amigo diz ter ferido, só o que a munição faria à queima-roupa naqueles órgãos (Fauna.teto), e só aceita morte que ela causaria. Nenhuma mensagem mudou; a conta do ferimento é a mesma na 1.1.1
- **T-0043** Teste t9 no mapa serra falhou (alta, `testes`): Era do teste: todo jogo aberto gravava as opções no mesmo arquivo. Com --perfil, que só os testes usam, cada um tem o seu. Quem joga continua com o mesmo arquivo de opções.
- **T-0026** O gancho diz "Teste registrado" a quem só leu o arquivo da bateria (baixa, `codigo`): O gancho só avisa quem executou a bateria ou o portão, e só com o resultado daquele comando.
- **T-0041** Vigia na nuvem com problema (alta, `testes`): A falha do vigia era um defeito do jogo, que aparecia por sorteio: caçador com água pela perna ficava a salvo. Corrigido na T-0042.
- **T-0042** Caçador com água pela perna fica a salvo dos ataques (média, `animais`): O animal que ataca entra na água atrás do caçador até a profundidade em que já desistia, 1,3 m. Antes ele fugia de água acima de 0,35 m e ficava rodeando.
