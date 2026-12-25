#!/usr/bin/env python3
"""Acha partes escritas que ninguém usa: função nunca chamada, variável nunca lida, sinal sem ouvinte, tecla sem função, som que não existe."""
import collections,re,glob,os
RAIZ=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..')); achou=0
def diz(*a):
    global achou
    achou+=1; print(*a)
fs=[f for f in sorted(glob.glob(RAIZ+'/scripts/*.gd')) if '/dev_' not in f]
T={f:open(f).read() for f in fs}; tudo='\n'.join(T.values())+open(RAIZ+'/scenes/main.tscn').read()
sem=re.sub(r'(?m)#.*$','',tudo); onde=collections.defaultdict(list)      # onde cada palavra aparece, em uma leitura só
for m in re.finditer(r'\w+',sem): onde[m.group()].append(m)
motor={'_ready','_process','_physics_process','_input','_unhandled_input','_notification','_draw','_integrate_forces','_enter_tree','_exit_tree','_gui_input','_init','_unhandled_key_input','_shortcut_input','_static_init'}
# quem chama é o motor, e só em quem estende MultiplayerPeerExtension
conexao={'_poll','_close','_disconnect_peer','_is_server','_is_server_relay_supported','_get_unique_id','_get_connection_status','_get_packet_script','_put_packet_script','_get_available_packet_count','_get_max_packet_size','_get_packet_peer','_get_packet_channel','_get_packet_mode','_set_target_peer','_set_transfer_mode','_get_transfer_mode','_set_transfer_channel','_get_transfer_channel'}
print('== funções que ninguém chama')
for f in fs:
    for m in re.finditer(r'(?m)^(?:static )?func (\w+)\(',T[f]):
        n=m.group(1)
        if n in motor or n in conexao and 'extends MultiplayerPeerExtension' in T[f]: continue
        k=len(onde[n])
        if k<=1: diz(f.split('/')[-1],n)
print('== variáveis de classe citadas uma vez só')
for f in fs:
    for m in re.finditer(r'(?m)^(?:@\w+(?:\([^)]*\))? )?(?:static )?(?:var|const) (\w+)',T[f]):
        n=m.group(1); k=len(onde[n])
        if k<=1: diz(f.split('/')[-1],n)
print('== variáveis de classe só escritas, nunca lidas')
for f in fs:
    for m in re.finditer(r'(?m)^var (\w+)',T[f]):
        n=m.group(1); usos=onde[n]
        lidos=0
        for x in usos:
            dep=sem[x.end():x.end()+4]; ant=sem[max(0,x.start()-5):x.start()]
            if ant.endswith('var '): continue
            if re.match(r'\s*[-+*/]?=(?!=)',dep): continue
            lidos+=1
        if lidos==0 and len(usos)>1: diz(f.split('/')[-1],n,len(usos))
print('== sinais')
for f in fs:
    for m in re.finditer(r'(?m)^signal (\w+)',T[f]):
        n=m.group(1); e=len(re.findall(r'\b%s\.emit\b'%n,sem)); c=len(re.findall(r'\b%s\.connect\b'%n,sem))
        if not e or not c: diz(f.split('/')[-1],n,'emite',e,'liga',c)
print('== ações do teclado sem uso')
cfg=T[RAIZ+'/scripts/cfg.gd']
for m in re.finditer(r'(?m)\["(\w+)", "[^"]*", (?:KEY|MOUSE|\[)',cfg):
    n=m.group(1); k=len(re.findall(r'"%s"'%n,sem))
    if k<2 and not (n.startswith('arma') and '"arma%d"' in sem): diz(n,k)
print('== sons citados e que não existem')
sons={os.path.splitext(x)[0] for x in os.listdir(RAIZ+'/assets/audio')}
for m in re.finditer(r'\b(?:Som\.)?tocar(?:_em)?\("(\w+)"',sem):
    if m.group(1) not in sons and not any(s.startswith(m.group(1)) for s in sons): diz(m.group(1))
print('total',achou)
