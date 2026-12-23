# Fila da equipe

## Pedidos do dono
(vazio)

## Decisões do dono
(vazio)

## Achados
Rodada 1, escolhida pelo gerente. "Por leitura" quer dizer que ninguém rodou ainda: pode não se confirmar.

### 1. Agente `testes`: desmaiar, dormir e perder o veículo no meio de outra ação
**Motivo.** A bateria só desmaia a pé, parado e sem nada acontecendo junto. Por leitura, há dois caminhos que deixam quem joga preso:
- **Desmaio perdido.** Quem desmaia só acorda 1,6 s depois, por `_apagar` (`scripts/jogo.gd:368-374`). Se a tela ainda estiver escurecendo ou clareando por causa de dormir ou viajar, `jogo.gd:351` descarta o pedido e o caçador não acorda mais. `descansar` (`jogo.gd:333`) não confere se ele está vivo nem se há perigo. Em rede dá para chegar nisso jogando, porque o jogo não pausa com a tela aberta (`scripts/telas.gd:82`).
- **Veículo apagado com gente dentro.** "Trazer para cá" do anfitrião não confere se há alguém no veículo dele (`jogo.gd:404` e `:407-408`). Acima de 6 m/s o motorista não desce (`jogo.gd:432`), mas o veículo é apagado assim mesmo (`jogo.gd:395-396`), e o caçador continua com ele em `veic`.

**Verificar, nos três mapas:**
1. Desmaiar e, 1 s depois, dormir: `e.levar(500.0, e.global_position + Vector3(3, 0, 0), "teste")`, `await fisica(60)`, `j.descansar(6.0)`. Repetir com `j.viajar(...)`.
2. Mandar dormir e desmaiar no quadro seguinte, com o computador lento (`--fixed-fps 5`, chamando o godot direto como em `tools/testes/rodar.sh:9`).
3. Desmaiar dirigindo acima de 6 m/s, de quadriciclo e de jipe.
4. Perder o veículo ao volante acima de 6 m/s. Primeiro em um jogo só: `j.novo_veiculo(v.id, v.modelo, v.dono, t)`. Depois com dois jogadores: o amigo dirige o veículo do anfitrião, e o anfitrião chama `j.trazer_veiculo(...)`.

**Onde olhar:** `scripts/jogo.gd` 333-374, 388-440; `scripts/cacador.gd` 386, 462-468, 485-488, 506, 534-543; `scripts/rede.gd` 260-272; `scripts/telas.gd` 82, 238; `scripts/tela_posto.gd` 160.

**Prova:** teste novo em `tools/testes/` (`extends "base.gd"`, função `roda`). Até 15 s depois de cada caso: `e.vivo` e `j.livre` verdadeiros; `e.veic` vazio ou um veículo que está em `j.veiculos`; câmera a menos de 2,5 m do caçador; anda mais de 2,5 m em 120 quadros (medida de `t5.gd:47`); o menu de pausa abre; nenhum `SCRIPT ERROR`.

**Limites:** não corrige nada em `scripts/`. Caso vermelho vira achado aqui, para `bugs`, com o caminho para repetir.

**Sem cobertura hoje:** `t5.gd:49` (único desmaio), `t5.gd:44` e `:46`, `t7.gd:34`, `mp.gd:48` (dormir e viajar sempre com todos bem), `t6.gd:19` e `:35` (não desce a 9 m/s; a batida machuca, mas não mata), `t2.gd:6`, `t6.gd:11`, `mp.gd:39` (veículo chamado sempre vazio), `mp.gd:40` e `:66` (amigo só de carona ou no próprio quadriciclo).

### 2. Agente `seguranca`: o progresso não pode se perder nem impedir o jogo de abrir
**Motivo.** Todo teste começa com o perfil apagado e só relê um arquivo perfeito. Atinge também quem joga sozinho, e progresso perdido não volta. Por leitura, em `scripts/perfil.gd`:
- **Gravar** (`:87-93`) não confere se a escrita deu certo. Com o disco cheio, a primeira gravação deixa o arquivo principal cortado e o bom no `.bak`; a segunda põe o cortado por cima do `.bak`. Se o arquivo não abrir, nem ao fechar o jogo ele tenta de novo (`_sujo` já virou falso na linha 88).
- **Limpar** (`_sanear`, `:52-66`) converte sem conferir o tipo e não olha `veic`, `mapas`, `diario`, `colheitas`, `trofeus` nem `contratos`, que o menu inicial e a caçada usam direto.
- **Carregar** (`:39-45`), com os dois arquivos ruins, começa do zero sem avisar, e a gravação seguinte cobre o arquivo danificado.

**Verificar:**
1. Principal cortado, vazio, só com zeros ou com JSON de outro tipo, e `.bak` bom: carrega o `.bak`.
2. Os dois ruins: abre com perfil novo, guarda o arquivo danificado com outro nome e avisa quem joga.
3. Gravação que falha três vezes seguidas (disco cheio; arquivo que não abre): continua no disco uma cópia legível com o progresso anterior, e a mudança é gravada quando o disco voltar.
4. JSON válido com nulo, texto, lista, número negativo, 1e308 e nome desconhecido em cada chave, inclusive dentro de `mapas`, `diario`, `colheitas`, `trofeus`, `contratos`, `veic`, `equip`, `mun` e `itens`: `_sanear()` vai até o fim, e o menu inicial, as seis abas do diário, o posto e um mapa abrem.

**Onde olhar:** `scripts/perfil.gd` 39-66, 81-97, 169-183. Onde o dado ruim estoura: `scripts/telas.gd` 145-155, 174, 256-259; `scripts/contratos.gd` 41-42, 82-86; `scripts/jogo.gd` 69-70; `scripts/lugares.gd` 41, 198-203; `scripts/tela_diario.gd` 45-102; `scripts/tela_posto.gd` 27, 108-134.

**Prova:** teste novo em `tools/testes/` que falha no código de agora e passa no corrigido, sem `SCRIPT ERROR`. `t5` e `t8` continuam passando (perfil bom volta igual).

**Limites:** o conserto fica na entrada, em `scripts/perfil.gd`; fora dele, só o aviso a quem joga. Usar só perfis `ci_...`, nunca `perfil.json`. Não mexer em `scripts/rede.gd` nem em `scripts/fauna.gd`.

**Sem cobertura hoje:** `rodar.sh:8` e `:14` (apagam o perfil antes de cada teste), `t5.gd:91-93` e `t8.gd:7` (relê o que acabou de gravar), `t8.gd:9` (campo que falta, só na memória), `t9.gd:15` (só o arquivo de opções). Nenhum teste cita `.bak` nem `_sanear`.

### 3. Agente `bugs` (em andamento): animais do mesmo bando ficam um dentro do outro
Medido na savana pela conversa principal: 4,4% das medidas durante o ataque, 0,9% com o bando calmo e 0,7% na fuga. Arquivos: `scripts/fauna.gd` e um teste novo. Cópia de antes: 0003. Até ele entregar, ninguém mais mexe em `scripts/fauna.gd`.

### Combinado para as tarefas 1 e 2
- Ordem: `seguranca` junto com `bugs`; `testes` entra quando um dos dois entregar (no máximo dois agentes juntos).
- Teste novo roda pelo nome, nos três mapas: `SAIDA=<pasta própria> tools/testes/rodar.sh <nome>`. A pasta própria evita escrever por cima do resultado dos outros.
- Ninguém edita `tools/testes/rodar.sh`: quem conduz a rodada põe os testes novos na lista, depois do conserto, e roda o portão `tudo`.
- Jogo em rede só com a máquina livre: a porta é sempre a mesma (24690). Usar outra pasta no lugar de `/tmp/mpx`.

## Feito
(vazio)
