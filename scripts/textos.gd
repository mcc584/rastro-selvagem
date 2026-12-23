class_name Textos
extends RefCounted
## Textos do jogo: mapas, espécies, dicas, ajuda e créditos.

const MAPAS := {
	"serra": {"nome": "Serra Alta", "na": "na Serra Alta", "sub": "Montanha temperada, lago e corredeiras", "txt": "Mata de pinheiro e carvalho, pasto de altitude e um lago frio no meio. Bom lugar para começar: muita caça de porte médio, e lobo e urso para quem se aventurar mais acima.", "cor": Color(0.52, 0.70, 0.52)},
	"pantanal": {"nome": "Pantanal do Sul", "na": "no Pantanal do Sul", "sub": "Planície alagada, corixos e capões de mata", "txt": "Água por todo lado e capim alto. Jacaré na margem, capivara no barranco, búfalo-d'água solto e a onça, que quase sempre te vê primeiro.", "cor": Color(0.62, 0.72, 0.36)},
	"savana": {"nome": "Costa da Savana", "na": "na Costa da Savana", "sub": "Campo aberto que termina no mar", "txt": "Capim dourado, acácias, morros de pedra e praia. Tiros longos, manadas grandes e as caças mais perigosas do jogo: leão, leopardo e búfalo.", "cor": Color(0.93, 0.70, 0.34)},
}
const BICHOS := {
	"cervo": "Vive em grupo na borda da mata. Come ao amanhecer e no fim da tarde e passa o meio do dia deitado na sombra. O macho responde ao bramido, quase sempre dando a volta para sentir o vento.",
	"corca": "Pequena, nervosa e de ouvido afiado. Anda sozinha ou em dupla por clareiras com arbusto. O pio traz o macho até bem perto, se você não se mexer.",
	"alce": "O gigante da serra. Gosta de beira d'água e de várzea. Enxerga mal, mas um macho ferido parte para cima. Precisa de munição de classe alta e de um tiro no pulmão.",
	"pantaneiro": "O maior cervo do continente, de pata larga para andar no brejo. Fica no capim alto perto da água e se esconde deitado. Procure a galhada acima do capim.",
	"impala": "Manadas atentas, com muitos olhos de sentinela. Correm em saltos longos ao primeiro susto. Chegue pela baixada, com o vento no rosto.",
	"cudo": "O fantasma da savana. Ouve tudo e fica parado na sombra dos arbustos. O macho tem chifres em espiral e responde ao bramido.",
	"javali": "Fuça o chão à noite e dorme em mata fechada de dia. Enxerga mal, mas o faro não perdoa. Ferido ou encurralado, ataca. O grunhido chama o bando.",
	"facochero": "Corre com o rabo em pé e se ajoelha para comer. Ativo de dia, perto de barro e capim curto. Presas grandes dão bom troféu, e ele sabe usá-las.",
	"onca": "Caçadora da beira do rio. Sai à noite, segue você em silêncio e ataca de perto. O chamariz de presa funciona, mas então a caça passa a ser você.",
	"leopardo": "Pequeno, manchado e paciente. Caça de madrugada, perto de pedras e mata de galeria. Um tiro só costuma ser a única chance.",
	"leao": "Anda em bando e defende o território. Caça ao anoitecer e ao amanhecer. Não corra: mire no peito com calibre grosso e mantenha uma árvore nas costas.",
	"lobo": "Alcateia que se fala por uivos. À noite cerca a presa em leque. Se ouvir um uivo perto, há mais de um.",
	"raposa": "Leve, esperta e quase toda ouvido. Vem correndo ao chamariz de presa. Munição grande estraga a pele: use calibre pequeno.",
	"urso": "Fareja você a centenas de metros. Come cedo e no fim da tarde perto de rios. Se levantar as orelhas e vier na sua direção, atire ou saia de perto.",
	"bufalo": "Nunca dê as costas para um búfalo ferido. Couro grosso, chifre pesado e memória boa. Só calibre de classe 8 ou 9 resolve.",
	"agua": "Solto no brejo há gerações. Passa horas na água rasa. Ferido, atropela o que estiver na frente. Exige munição pesada.",
	"capivara": "Vive em bandos na beira da água e mergulha ao menor susto. Boa caça para começar no Pantanal.",
	"lebre": "Miúda e rápida, some no capim. Calibre .22 ou chumbo fino para não estragar a carne.",
	"jacare": "Fica imóvel na margem ou só com os olhos fora d'água. O cérebro é do tamanho de uma noz: mire no pulmão ou atrás do olho. Não ande com água pela cintura.",
}
const DICAS := [
	"O vento leva o seu cheiro. Chegue sempre com ele batendo no seu rosto.",
	"Agachado você faz menos barulho; deitado, quase nenhum.",
	"Sangue rosado com bolhas é pulmão: o bicho não vai longe. Sangue escuro é fígado: espere antes de seguir.",
	"Munição forte demais estraga a carne e o couro. Veja a classe da espécie no diário.",
	"Bichos têm hora para comer, beber e descansar. Examine rastros perto da água para descobrir as zonas.",
	"Segure %correr% mirando para prender a respiração.",
	"Zere a luneta com %zero_mais% e %zero_menos% para a distância do tiro.",
	"Uma torre mostra as zonas de caça ao redor e esconde você dos bichos.",
	"Quadriciclo e jipe assustam a caça num raio enorme. Pare longe e ande o resto.",
	"Depois de chamar, fique parado. O bicho procura de onde veio o som.",
	"Chuva abafa seus passos e apaga pegadas mais depressa.",
	"Neblina ajuda a chegar perto e atrapalha o tiro longo.",
	"Um animal ferido que não é perseguido costuma deitar por perto.",
	"No posto dá para vender espaço: troque um troféu antigo do salão por um melhor.",
	"De perto e com fera, revólver ou balote valem mais que luneta.",
	"Dormir na cama de um posto faz o tempo passar até a hora boa de caçar.",
	"Caçar com o mesmo tipo de arma dá perícia: mira mais firme e recarga mais rápida.",
]
const AJUDA := [
	["Achar", "pegada", "Olhe para o chão. Pegadas, fezes, camas e capim comido podem ser examinados com %usar%. O painel diz a espécie, a idade do rastro e para onde ela foi. Examinar marcas perto da água ou do pasto revela zonas com horário, que ficam no mapa. Do alto, use o binóculo (%binoculo%) e mantenha o bicho no centro para marcá-lo; %mirar% baixa e levanta o binóculo."],
	["Chegar perto", "vento", "Três coisas te entregam: o cheiro, o barulho e o movimento. A seta do vento no canto mostra para onde o seu cheiro vai. As duas barras ao lado mostram barulho e visibilidade. Agache com %agachar%, deite com %deitar% e aproveite moita, relevo e chuva. O chamariz (%chamar%) traz o bicho até você."],
	["Atirar", "mira", "Mire com o botão direito e prenda a respiração com %correr%. Coração e pulmão ficam logo atrás da perna da frente, no terço de baixo do corpo. A bala cai com a distância e o vento empurra: ajuste o zero com %zero_mais% e %zero_menos%. Com a luneta aberta, a roda do mouse muda o aumento. %recarregar% recarrega; com o pente cheio, troca o tipo de munição."],
	["Recolher", "sangue", "Bicho acertado foge. Espere um pouco e siga o sangue. Ao encontrar, aperte %usar% para recolher. Você recebe pela carne, pelo couro e pelo troféu, com bônus por tiro único, órgão vital e munição da classe certa. Medalhas de bronze para cima podem ser empalhadas para o salão da sede."],
	["Dinheiro", "dinheiro", "Caça, contratos, missões do guarda-parque, zonas e conquistas dão dinheiro e experiência. Gaste nos postos: armas, munição, lunetas, equipamentos e veículos. Cada nível dá um ponto de habilidade, usado no diário (%diario%). Caçar com o mesmo tipo de arma dá perícia: a mira balança menos e a recarga fica mais rápida."],
	["Abrigo", "casa", "A sede e os postos ficam de porta aberta. Lá dentro dá para dormir na cama, abrir o baú, comprar no balcão, ler os contratos e, na sede, escolher uma viagem no mapa da mesa. As torres de observação têm cabine com janela para todo lado: %usar% na escada sobe e desce. Barraca e plataforma de caça você compra e monta onde quiser."],
	["Veículos", "carro", "Compre o quadriciclo ou o jipe na loja e traga da garagem de qualquer posto. %usar% entra e sai, %pular% puxa o freio de mão e %lanterna% liga o farol. A visão é sempre de dentro. O jipe leva quatro pessoas. Água funda afoga o motor."],
	["Feras", "pata", "Lobo, urso, onça, leopardo, leão e jacaré atacam. Javali, búfalo e alce revidam quando feridos. Leve curativos (%item% usa o item, %troca_item% troca). Se desmaiar, você acorda no posto mais perto e perde um pouco de dinheiro."],
	["Amigos", "jogadores", "No menu inicial, escolha Caçar com amigos. Quem abre a sala passa o código de dez letras. Na mesma rede a sala aparece sozinha na lista. Todos precisam da mesma versão do jogo. Cada um fica com o próprio dinheiro e progresso, e quem ajuda numa caça também ganha."],
]
const CREDITOS := [
	["Jogo", "Rastro Selvagem. Animais, armas, veículos, construções, roupas, mapas, sons e interface feitos para este jogo."],
	["Motor", "Godot Engine 4.6, licença MIT, © Juan Linietsky, Ariel Manzur e colaboradores. Física Jolt, licença MIT, © Jorrit Rouwe."],
	["Texturas", "ambientCG, domínio público (CC0). Texturas de cascas e folhas da biblioteca Webots, © Cyberbotics, CC BY 4.0, modificadas."],
	["Árvores", "Geradas com ez-tree, licença MIT, © Daniel Greenheck."],
	["Corpo do caçador", "Malha base MakeHuman, domínio público (CC0)."],
	["Ícones", "game-icons.net, CC BY 3.0, por Lorc, Delapouite e colaboradores. Phosphor Icons, licença MIT. Recoloridos."],
	["Letras", "Barlow Condensed, © The Barlow Project Authors, e Overpass, © Red Hat. SIL Open Font License 1.1."],
]

## Troca %comando% pela tecla atual.
static func teclas(s: String) -> String:
	for m: Array in Cfg.MAPA: s = s.replace("%" + str(m[0]) + "%", Cfg.tecla(m[0]))
	return s
