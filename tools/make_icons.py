"""Ícones da interface: SVG de game-icons.net (CC BY 3.0) e Phosphor (MIT), só o contorno branco."""
import json,glob,os
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/ui/ico/')
G=json.load(open(glob.glob('/opt/src/ico/x_iconify-json-game-icons*/package/icons.json')[0])); H=json.load(open(glob.glob('/opt/src/ico/x_iconify-json-ph*/package/icons.json')[0]))
M=dict(respira='lungs',mira='on-target',passo='footsteps',pegada='paw-print',olho='eye-target',recarga='bullets',dinheiro='coins',chama='hunting-horn',vento='windy-stripes',escudo='shield',corre='run',trofeu='trophy',
 cama='bed',mapa='treasure-map',loja='shop',carro='jeep',quadri='car-wheel',lobo='wolf-head',cervo='deer-head',casa='wood-cabin',torre='watchtower',barraca='camping-tent',fogo='campfire',binoculo='binoculars',arma='rifle',municao='heavy-bullets',luneta='crosshair',mochila='backpack',curativo='medical-pack',odor='spray',chamariz='hunting-horn',lanterna='flashlight',coracao='hearts',sangue='blood',agua='water-drop',come='grass',lua='moon',sol='sun',nuvem='sun-cloud',chuva='raining',temporal='lightning-storm',neblina='fog',contrato='scroll-unfurled',estrela='flat-star',cadeado='padlock',medalha='medal',camera='photo-camera',som='sound-waves',visivel='semi-closed-eye',morto='animal-skull',carne='meat',flecha='arrow-flights',camuflagem='cape',botas='boots',silenciador='silenced',telemetro='binoculars',viagem='compass',jogadores='three-friends',relogio='alarm-clock',seta='plain-arrow',faca='bowie-knife',casco='deer-track',pata='paw-print',raro='diamond-trophy',missao='scroll-quill')
P=dict(ok='check-bold',x='x-bold',menu='list-bold',opcoes='gear-six-fill',sair='sign-out-bold',ajuda='question-bold',play='play-fill',rede='users-three-fill',seta_d='caret-right-bold',seta_e='caret-left-bold',seta_c='caret-up-bold',mais='plus-bold',menos='minus-bold',pin='map-pin-fill',voce='navigation-arrow-fill',livro='book-open-fill',tenda='tent-fill')
def put(n,J,k):
    if k not in J['icons']:
        c=[x for x in J['icons'] if k.split('-')[0] in x][:12]; print('FALTA',n,k,c); return
    q=J['icons'][k]; w=q.get('width',J.get('width',16)); h=q.get('height',J.get('height',16)); b=q['body'].replace('currentColor','#ffffff'); open(O+n+'.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 {w} {h}">{b}</svg>')
for n,k in M.items(): put(n,G,k)
for n,k in P.items(): put(n,H,k)
print(len(os.listdir(O)))
