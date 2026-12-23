"""Construções: sede, posto, torre, barraca, ponte e objetos de acampamento."""
from moveis import *
from hard import rays
MOV_CASA={k:v for k,v in MOV.items() if k not in('tabua','tabuay','tabuaz')}      # nas construções a tábua é a de fora, sem verniz
LAD=2.4      # metros de um ladrilho de tábuas (tools/make_tabuas.py)
class Forro:
    """faces planas de tábuas repetidas (parede, chão e teto de dentro), com a sombra dos cantos na cor do vértice"""
    def __init__(s): s.q={}
    def face(s,mat,o,a,b,La,Lb,passo,furos=(),desl=0.,topo=None):
        """o: origem; a: eixo que atravessa as tábuas; b: eixo do veio; furos=[(a0,a1,b0,b1)]; topo(a)=altura em b"""
        o,a,b=V(*o),V(*a),V(*b); n=np.cross(a,b); ka=[0,La]+[t for f in furos for t in f[:2] if 0<t<La]; kb=[0,Lb]+[t for f in furos for t in f[2:] if 0<t<Lb]
        if topo: ka.append(La/2)
        g=lambda k:(lambda k:np.unique(np.round(np.concatenate([np.linspace(k[i],k[i+1],max(1,int(math.ceil((k[i+1]-k[i])/passo-1e-6)))+1) for i in range(len(k)-1)]),6)))(np.unique(np.round(k,6))); A_,B_=g(ka),g(kb); X,Y=np.meshgrid(A_,B_,indexing='ij'); Z=Y.copy()
        if topo: Z=Y/Lb*topo(X)
        pos=o+X[...,None]*a+Z[...,None]*b; am=o+np.clip(X,.02,La-.02)[...,None]*a+np.clip(Z,.02,None)[...,None]*b+n*.012; uv=np.stack([(X+desl)/LAD,Z/LAD],-1); i,j=np.meshgrid(np.arange(len(A_)-1),np.arange(len(B_)-1),indexing='ij'); ca=(A_[i]+A_[i+1])/2; cb=(B_[j]+B_[j+1])/2; k=np.ones(i.shape,bool)
        for f in furos: k&=~((ca>f[0])&(ca<f[1])&(cb>f[2])&(cb<f[3]))
        w=len(B_); t=(i*w+j)[k]; f=np.vstack([np.c_[t,t+w,t+w+1],np.c_[t,t+w+1,t+1]]); s.q.setdefault(mat,[]).append((pos.reshape(-1,3),np.tile(n,(pos.size//3,1)),uv.reshape(-1,2),f,am.reshape(-1,3)))
    def pecas(s): return [P(q[0],q[3],mat=m) for m,l in s.q.items() for q in l]
    def pronto(s,occ,dist=.9):
        ob=np.vstack([p.v for p in occ]); ini=np.r_[0,np.cumsum([len(p.v) for p in occ])]; of=np.vstack([p.f+ini[i] for i,p in enumerate(occ)]); R=[]
        for m,l in s.q.items():
            v=np.vstack([q[0] for q in l]); n=np.vstack([q[1] for q in l]); uv=np.vstack([q[2] for q in l]); o=np.r_[0,np.cumsum([len(q[0]) for q in l])]; f=np.vstack([q[3]+o[i] for i,q in enumerate(l)]); u=np.unique(f); mp=np.full(len(v),-1); mp[u]=np.arange(len(u)); am=np.vstack([q[4] for q in l])[u]; ao=np.clip(1-rays(ob,of,am,n[u],96,dist)*1.1,.06,1); R.append((m,(v[u],n[u],uv[u],mp[f],np.c_[ao,ao,ao,np.ones(len(ao))])))
        return R
def parede(L,H,r,aberturas,troncos=True,z=0.,K=10):
    """parede de troncos ao longo de x, centrada; aberturas = [(x0,x1,y0,y1)]"""
    P_=[]; n=int(round(H/(2*r*.93))); 
    for i in range(n):
        y=r+i*2*r*.93; seg=[(-L/2-r*2.2,L/2+r*2.2)]
        for a,b,c,d in aberturas:
            if c-r*.6<y<d+r*.6:
                s2=[]
                for u,v in seg:
                    if b<=u or a>=v: s2.append((u,v)); continue
                    if a>u: s2.append((u,a))
                    if b<v: s2.append((b,v))
                seg=s2
        for u,v in seg:
            if v-u<.12: continue
            j=.012*math.sin(i*2.3+u*3); m_=r*(1.02+.03*math.sin(i*5.1)); q=[(u,0),(u+.012,r*.94),(u+.03,r)]+([(-L/2-r*.4,(r+m_)/2)] if u<-L/2-r else [])+[((u+v)/2,m_)]+([(L/2+r*.4,(r+m_)/2)] if v>L/2+r else [])+[(v-.03,r),(v-.012,r*.94),(v,0)]; P_.append(lathe(q,K,'x',at=(0,y,z+j),mat='tora',crease=.4))
    return P_
def sem_escondido(ps,W,D,H,alto):
    """tira as faces dos troncos e do piso que ficam atrás do forro de dentro"""
    o=[]
    for p in ps:
        if p.mat in('tora','piso'):
            c=p.v[p.f].mean(1); k=(np.abs(c[:,0])<W/2-.004)&(np.abs(c[:,2])<D/2-.004)&(c[:,1]>-.03)&(c[:,1]<H+alto*(1-np.abs(c[:,2])/(D/2)))
            if k.all(): continue
            if k.any(): p=P(p.v,p.f[~k],p.mat,p.no,p.cr,p.tag)
        o.append(p)
    return o
def caixilho(x0,x1,y0,y1,z,e=.30,janela=True,m='tabuay'):
    P_=[rbox(x0-.05,(y0+y1)/2,z,.11,y1-y0+.22,e,.012,mat=m),rbox(x1+.05,(y0+y1)/2,z,.11,y1-y0+.22,e,.012,mat=m),rbox((x0+x1)/2,y1+.055,z,x1-x0+.24,.12,e+.03,.012,mat='tabua')]
    if janela: P_+=[rbox((x0+x1)/2,y0-.05,z,x1-x0+.30,.10,e+.10,.012,mat='tabua'),rbox((x0+x1)/2,(y0+y1)/2,z,.05,y1-y0,.05,.006,mat=m),rbox((x0+x1)/2,(y0+y1)/2,z,x1-x0,.05,.05,.006,mat='tabua')]
    return P_
def vidro(x0,x1,y0,y1,z): return rbox((x0+x1)/2,(y0+y1)/2,z,x1-x0,y1-y0,.008,.002,1,mat='Vidro',no='vidro')
def gira(ps,deg,dx,dz): return [p.rot('y',deg).move(dx,0,dz) for p in ps]
def telhado(W,D,y,inc,beira=.55,e=.09,m='telha'):
    """duas águas com cumeeira ao longo de x; W largura em x, D profundidade em z"""
    a=math.radians(inc); half=D/2+beira; comp=half/math.cos(a); alto=D/2*math.tan(a); P_=[]
    for s in(-1,1): q=rbox(0,0,0,W+2*beira,e,comp,.01,mat=m); q.v[:,2]+=comp/2*1; q.rot('x',inc); 
    P_=[]
    for s in(-1,1): q=rbox(0,0,comp/2,W+2*beira,e,comp,.01,mat=m).rot('x',inc); 
    out=[]
    for s in(-1,1):
        q=rbox(0,0,comp/2,W+2*beira,e,comp,.01,mat=m).rot('x',inc).move(0,y+alto+e*.5,0)
        if s<0: q=q.rot('y',180)
        out.append(q)
    out.append(rbox(0,y+alto+e*.9,0,W+2*beira+.04,.09,.26,.03,mat='tabua')); out+=[tube([(sx*(W/2+beira),y+alto-.02,0),(sx*(W/2+beira),y+alto-half*math.tan(a)-.02,s*half)],.001,8,flat=(.05,.20),up=(1,0,0),mat='tabuaz') for sx in(-1,1) for s in(-1,1)]
    for x in np.linspace(-W/2+.3,W/2-.3,max(3,int(W/1.6))):
        for s in(-1,1): out.append(tube([(x,y+alto-.09,s*.02),(x,y-beira*math.tan(a)*.6-.09,s*(D/2+beira*.6))],.055,8,mat='tora'))
    return out,alto
def empena(W,D,y,alto,r,x):
    """triângulo da parede lateral, em troncos ao longo de z"""
    P_=[]; k=0; yy=y+r
    while yy<y+alto-r*.6: h=(D/2+r)*(1-(yy-y)/alto); P_.append(lathe([(-h,0),(-h+.02,r),(h-.02,r),(h,0)],10,at=(x,yy,0),mat='tora',crease=.4)); yy+=2*r*.93
    return P_
def casa(W,D,H,r,porta,janelas,var,inc,nome,frente_z,interior,N,chamine=None,fixo=None,cano=None):
    """porta=(x0,x1); janelas: {'f':[(x0,x1,y0,y1)],'t':..., 'e':..., 'd':...}; frente = -z; interior: Sala com a mobília"""
    base=.42; P_=[]; V_=[]; ab=[(porta[0],porta[1],0,2.10)]+janelas.get('f',[]); f=parede(W,H,r,ab,z=-D/2); t=parede(W,H,r,janelas.get('t',[]),z=D/2); P_+=f+t; c=r*1.05+.024; xi,zi=W/2-c,D/2-c; esp=2*c+.05
    e=parede(D,H,r,janelas.get('e',[])); d=parede(D,H,r,janelas.get('d',[])); [q.move(0,r*.93,0) for q in e+d]; P_+=gira(e,90,-W/2,0)+gira(d,90,W/2,0)
    for a in janelas.get('f',[]): P_+=caixilho(*a,-D/2,esp); V_.append(vidro(*a,-D/2))
    for a in janelas.get('t',[]): P_+=caixilho(*a,D/2,esp); V_.append(vidro(*a,D/2))
    for k,x in(('e',-W/2),('d',W/2)):
        for a in janelas.get(k,[]): P_+=gira(caixilho(*a,0,esp),90,x,0); V_+=gira([vidro(*a,0)],90,x,0)
    P_+=caixilho(porta[0],porta[1],0,2.10,-D/2,esp,janela=False); tl,alto=telhado(W,D+0,H,inc); P_+=tl; P_+=empena(W,D,H,alto,r,-W/2)+empena(W,D,H,alto,r,W/2)
    # assoalho, varanda e fundação
    P_+=[rbox(0,-.05,0,W-.02,.10,D-.02,.01,mat='piso')]; va=var
    if va:
        zc=-D/2-va/2-r*.4; P_+=[rbox(0,-.05,zc,W+.6,.10,va,.01,mat='piso')]; ya=H-.10; 
        q=rbox(0,0,0,W+1.5,.08,va+.95,.01,mat='telha').rot('x',-13).move(0,H+.02,zc-.18); P_.append(q); xs=[-W/2-.15,porta[0]-.35,porta[1]+.35,W/2+.15]
        for x in xs: P_+=[lathe([(0,0),(0,.085),(ya-.02,.075),(ya-.02,0)],10,'y',at=(x,0,zc-va/2+.12),mat='tora')]
        P_+=[lathe([(-W/2-.5,0),(-W/2-.48,.085),(W/2+.48,.085),(W/2+.5,0)],10,'x',at=(0,ya+.0,zc-va/2+.12),mat='tora')]
        for a,b in((xs[0],xs[1]),(xs[2],xs[3])):
            P_+=[lathe([(a,0),(a,.045),(b,.045),(b,0)],8,'x',at=(0,y_,zc-va/2+.12),mat='tora') for y_ in(.92,.22)]+[lathe([(.2,0),(.2,.026),(.92,.026),(.92,0)],7,'y',at=(x,0,zc-va/2+.12),mat='tora') for x in np.arange(a+.16,b-.05,.17)]
        for k in(0,1): P_.append(rbox((porta[0]+porta[1])/2,-.17-.15*k,zc-va/2-.16-.28*k,1.7,.06,.30,.01,mat='piso'))
    P_+=[rbox(x,-.10-base*1.1,z,.34,base*2.2,.34,.04,mat='pedra') for x in np.linspace(-W/2+.1,W/2-.1,max(3,int(W/2.4))) for z in([-D/2,0,D/2]+([-D/2-va+.1] if va else []))]+[rbox(0,-.18,s*D/2,W+.1,.18,.20,.02,mat='tora') for s in(-1,1)]
    if chamine: x,z=chamine; P_+=[rbox(x,H*.5+.9,z,1.05,H+3.6,.75,.03,mat='pedra'),rbox(x,H+2.78,z,1.25,.16,.95,.03,mat='pedra')]
    if cano: x,z=cano; y=H+alto*(1-abs(z)/(D/2)); P_+=[lathe([(y-.10,0),(y-.10,.075),(y+.95,.075),(y+.95,0)],20,'y',at=(x,0,z),mat='aco'),lathe([(y+.04,0),(y+.04,.17),(y+.12,.10),(y+.12,0)],20,'y',at=(x,0,z),mat='aco'),lathe([(y+1.02,0),(y+1.02,.15),(y+1.13,.02),(y+1.13,0)],20,'y',at=(x,0,z),mat='aco')]+[tube([(x+math.cos(a)*.07,y+.94,z+math.sin(a)*.07),(x+math.cos(a)*.10,y+1.04,z+math.sin(a)*.10)],.006,6,mat='aco') for a in(0,2.1,4.2)]
    # por dentro: tábuas de pinho nas paredes e no teto, assoalho, rodapé e cantoneiras
    tg=math.tan(math.radians(inc)); hp=H+c*tg-.035; F_=Forro(); fr=lambda l,m,o:[(m*x0+o if m>0 else o-x1,m*x1+o if m>0 else o-x0,y0,y1) for x0,x1,y0,y1 in l]
    F_.face('assoalho',(-xi,.004,zi),(1,0,0),(0,0,-1),2*xi,2*zi,.10)
    F_.face('pinho',(-xi,0,-zi),(1,0,0),(0,1,0),2*xi,hp,.14,fr(ab,1,xi)); F_.face('pinho',(xi,0,zi),(-1,0,0),(0,1,0),2*xi,hp,.14,fr(janelas.get('t',[]),-1,xi),.37)
    # nas laterais o eixo da janela gira com a parede: x da janela vira -z
    F_.face('pinho',(-xi,0,zi),(0,0,-1),(0,1,0),2*zi,H,.14,fr(janelas.get('e',[]),1,zi),.81); F_.face('pinho',(xi,0,-zi),(0,0,1),(0,1,0),2*zi,H,.14,fr(janelas.get('d',[]),-1,zi),1.13)
    cume=lambda a:np.maximum((D/2-np.abs(a-zi))*tg-.035,.0)
    F_.face('pinho',(-xi,H,zi),(0,0,-1),(0,1,0),2*zi,alto-.035,.22,(),.81,cume); F_.face('pinho',(xi,H,-zi),(0,0,1),(0,1,0),2*zi,alto-.035,.22,(),1.13,cume)
    ca,sa=math.cos(math.radians(inc)),math.sin(math.radians(inc)); Lr=(D/2-c+.01)/ca
    F_.face('pinho',(xi,H+alto-.035,0),(0,-sa,ca),(-1,0,0),Lr,2*xi,.25,(),.2); F_.face('pinho',(-xi,H+alto-.035,0),(0,-sa,-ca),(1,0,0),Lr,2*xi,.25,(),1.5)
    vao=lambda l:sorted([(x0-.11,x1+.11) for x0,x1,y0,_ in l if y0<=.01])
    def roda(L,l):
        q=[-L]+[t for v_ in vao(l) for t in v_]+[L]; return [(q[i],q[i+1]) for i in range(0,len(q),2)]
    P_+=[cx((a+b)/2,.055,-zi+.009,b-a,.11,.018,'rodape',.004) for a,b in roda(xi,ab)]+[cx(0,.055,zi-.009,2*xi,.11,.018,'rodape',.004)]+[cx(s*(xi-.009),.055,0,.018,.11,2*zi,'rodapez',.004) for s in(-1,1)]+[cx(sx*(xi-.018),H/2,sz*(zi-.018),.036,H,.036,'rodapey',.008) for sx in(-1,1) for sz in(-1,1)]+[cx(0,H-.02,sz*(zi-.012),2*xi,.07,.024,'rodape',.006) for sz in(-1,1)]+[cx(sx*(xi-.012),H-.02,0,.024,.07,2*zi,'rodapez',.006) for sx in(-1,1)]
    P_=sem_escondido(P_,W,D,H,alto)
    if fixo: P_+=fixo(xi,zi,H)
    sala=interior(xi,zi,H) if interior else None; fora=[p for p in P_ if p.mat!='telha']; tampa=F_.pecas()
    liso=F_.pronto(fora+tampa+(sala.p if sala else []))
    arq=dict(porta=[(porta[0]+porta[1])/2,0,-D/2],dim=[W,D,H,var],alto=alto,base=base,dentro=[round(xi,3),round(zi,3)])
    if not os.environ.get('SO_SALA'): salva(nome,P_,dict(rodape=MOV['claro'],rodapez=MOV['claroz'],rodapey=MOV['claroy']),arq,V_,N,ao=.9,ed=.03,n=20,occ=tampa,lisos=liso)
    if sala and not os.environ.get('SO_CASCA'): sala.salva(nome+'_in',int(os.environ.get('NI',N)),fora+tampa,(-xi+.12,.25,-zi+.12),(xi-.12,H-.45,zi-.12))
def cortinas(s,parede_,l,xi,zi,m='cortina'):
    """cortinas nas janelas de uma parede, vistas de dentro"""
    for x0,x1,y0,y1 in l:
        if parede_=='t': s(janela_cortina(x0,x1,y0,y1,m),0,0,zi-.012)
        elif parede_=='f': s(janela_cortina(-x1,-x0,y0,y1,m),0,0,-zi+.012,180)
        elif parede_=='e': s(janela_cortina(-x1,-x0,y0,y1,m),-xi+.012,0,0,-90)
        else: s(janela_cortina(x0,x1,y0,y1,m),xi-.012,0,0,90)
def sede():
    W,D,H=13.,9.,2.95; J=dict(f=[(-4.7,-3.2,.95,2.0),(3.2,4.7,.95,2.0)],t=[(-4.2,-2.9,.95,2.0),(-.65,.65,.95,2.0),(2.9,4.2,.95,2.0)],e=[(-.7,.7,.95,2.0)])
    def fixo(xi,zi,H):
        x=W/2-.62; q=[boolean(rbox(x,1.30,0,1.15,2.60,2.5,.04,mat='pedra'),rbox(x-.35,.62,0,.95,1.05,1.30,.05,mat='pedra')),rbox(x+.12,3.95,0,.80,2.75,1.35,.05,mat='pedra'),rbox(x-.45,1.42,0,.50,.12,2.8,.02,mat='rodapez'),rbox(x-.9,.03,0,.9,.08,2.0,.02,mat='pedra')]+[lathe([(-.45,0),(-.45,.07),(.45,.07),(.45,0)],12,at=(x-.25+dx,.16+dy,0),mat='tora') for dx,dy in((-.10,0),(.09,.01),(0,.12))]
        return q+[lathe([(-zi-.05,0),(-zi-.05,.105),(zi+.05,.105),(zi+.05,0)],14,at=(x_,H-.05,0),mat='tora') for x_ in(-3.2,0.,3.2)]
    def dentro(xi,zi,H):
        s=Sala()
        # sala da lareira
        s(tapete(3.3,2.7),3.85,.005,0); s(sofa(1.95),2.45,0,0,-90,True); s(poltrona(),4.10,0,2.02,14,True); s(poltrona(),4.10,0,-2.02,166,True); s(mesinha(),3.85,0,0,90,True); s(caneca(),3.75,.378,.22,40); s(livros(3,9),3.95,.378,-.20,70); s(caderno(),3.72,.378,-.12,20)
        s(lampiao_mesa(),5.36,1.48,1.12); s(lampiao_mesa(),5.36,1.48,-1.12); s(latas(3,.11,21),5.40,1.48,.55,90); s(pote('esmaltea'),5.40,1.48,-.62); s(relogio(),5.44,1.70,0,90); s(suporte_armas(1.45,2),5.268,2.18,0,90); s.arma+=[[5.18,2.33,0,90],[5.18,2.06,0,90]]
        s(lenha(12,.52,6),5.75,0,1.72,0,True)
        # balcão da loja
        s(estante(1.15,2.0,.30,5),2.62,0,-zi+.165,180,True); s(estante(1.15,2.0,.30,11),5.45,0,-zi+.165,180,True); s(balcao_loja(2.7),4.05,0,-2.98,180,True,('loja','loja','Loja')); s(radio(),5.02,1.028,-3.02,170); s(caixa_mun(),3.00,1.028,-2.98,75); s(caixa_mun('tinta'),3.24,1.028,-3.10,100); s(cartuchos(6),3.52,1.028,-2.86,10); s(balanca(),4.42,1.028,-2.98,180); s(caderno(),3.98,1.028,-2.90,186)
        # cozinha
        s(balcao(2.25,.35),-3.95,0,-zi+.295,180,True); s(garrafao(),-3.12,.898,-zi+.30,30); s(panela(),-4.86,.898,-zi+.34,20); s(caneca('esmaltev'),-4.42,.898,-zi+.44,110); s(fogao(3.34),-5.72,0,-zi+.44,180,True); s(chaleira(),-5.60,.783,-zi+.42,200); s(panela('esmaltea'),-5.86,.783,-zi+.52,80); s(lenha(10,.50,8),-6.02,0,-3.05,90,True)
        for y,k in((1.42,31),(1.80,32)): s(prateleira(1.15),-xi+.115,y,-2.05,-90); s(latas(6,.12,k),-xi+.12,y+.016,-2.25,90); s(pote(),-xi+.12,y+.016,-1.66); s(pote('esmalte'),-xi+.12,y+.016,-1.80)
        # mesa de comer
        s(tapete(3.3,2.5,'trancav'),-3.1,.005,.05); s(mesa(2.2,.95),-3.1,0,.05,0,True)
        for x,z,g in((-3.65,-.72,184),(-2.50,-.76,176),(-3.62,.84,-5),(-2.48,.98,14)): s(cadeira(),x,0,z,g,True)
        s(pao(),-3.35,.75,.02,12); s(lampiao_mesa(),-2.85,.75,.05); s(prato(),-3.65,.75,-.24); s(prato(),-2.50,.75,.36); s(caneca(),-2.28,.75,-.18,60); s(caneca('esmaltev'),-3.92,.75,.24,-50)
        # beliches, baú e cabide
        s(beliche(),-xi+.56,0,zi-1.03,0,True,('dormir','cama','Cama')); s(beliche(),-2.16,0,zi-1.03,0,True,('dormir','cama','Cama')); s(bau(.95),-3.55,0,zi-.27,0,True,('equipar','mochila','Baú de equipamento')); s(cabide(.95,4),-xi+.004,1.66,1.48,-90); s(casaco(),-xi+.07,1.665,1.24,-90); s(corda(),-xi+.09,1.53,1.72,-90); s(banco(1.05),-xi+.19,0,1.48,-90,True); s(chapeu(),-xi+.20,.452,1.66,-60); s(bota(),-xi+.24,.0,1.20,-84); s(bota(),-xi+.25,.0,1.36,-97)
        # mapa, contratos e estante de livros
        s(mesa(1.35,.68),.02,0,zi-.37,0,True,('viajar','viagem','Mapa de viagem')); s(mapa_aberto(.70,.48),-.10,.752,zi-.37,4); s(lampiao_mesa(),.52,.75,zi-.22); s(caderno(),.42,.752,zi-.50,-20); s(cadeira(),.0,0,zi-1.02,186,True); s(mural(),1.78,1.55,zi-.022,0,False,('contratos','contrato','Quadro de contratos')); s(banco(1.35),3.55,0,zi-.18,0,True); s(estante(1.3,2.0,.30,17),5.35,0,zi-.165,0,True)
        s(porta(1.34),-.66,0,-zi+.055,-169,True); s(capacho(1.0,.55),0,.004,-zi+.46); s(lustre(),-3.2,H-.155,.05); s(lustre(),3.2,H-.155,.0); s.luz+=[[-3.2,2.02,.05],[3.2,2.02,0.]]
        for k in J: cortinas(s,k,J[k],xi,zi)
        return s
    casa(W,D,H,.135,(-.70,.70),J,2.6,30,'sede',-1,dentro,4096,(W/2+.42,0),fixo,(-5.86,-4.336+.37))
def salao():
    W,D,H=19.,11.6,3.35; J=dict(f=[(-6.4,-4.8,1.1,2.1),(4.8,6.4,1.1,2.1)],e=[(-.8,.8,1.1,2.1)],d=[(-.8,.8,1.1,2.1)])
    fixo=lambda xi,zi,H:[lathe([(-zi-.05,0),(-zi-.05,.12),(zi+.05,.12),(zi+.05,0)],14,at=(x_,H-.05,0),mat='tora') for x_ in np.linspace(-W/2+2.4,W/2-2.4,6)]
    def dentro(xi,zi,H):
        s=Sala(); xs=np.linspace(-W/2+2.4,W/2-2.4,6); s(tapete(5.2,1.9),-4.4,.005,0); s(tapete(5.2,1.9,'trancav'),4.4,.005,0); s(banco(1.7,.38),-4.4,0,0,0,True); s(banco(1.7,.38),4.4,0,0,0,True); s(capacho(1.3,.6),0,.004,-zi+.48); s(porta(.96),-.96,0,-zi+.055,-168,True); s(porta(.96),.96,0,-zi+.055,180+168-360,True)
        for i in(1,4): s(lustre(.70,7),float(xs[i]),H-.165,0); s.luz.append([float(xs[i]),2.40,0])
        for k in J: cortinas(s,k,J[k],xi,zi)
        return s
    casa(W,D,H,.145,(-1.0,1.0),J,1.9,27,'salao',-1,dentro,4096,None,fixo)
def pedestal():
    salva('pedestal',[rbox(0,.06,0,1.,.12,2.,.012,mat='tabuaz'),rbox(0,.125,0,.94,.03,1.94,.010,mat='tabua'),rbox(0,.10,-1.02,.30,.075,.012,.004,mat='latao')],{},{},N=512)
def posto():
    W,D,H=5.4,4.2,2.55; J=dict(f=[(1.0,1.9,.95,1.85)],e=[(-.5,.5,.95,1.85)],t=[(-.5,.5,.95,1.85)])
    fixo=lambda xi,zi,H:[lathe([(-xi-.05,0),(-xi-.05,.08),(xi+.05,.08),(xi+.05,0)],14,'x',at=(0,H-.04,0),mat='tora')]
    def dentro(xi,zi,H):
        s=Sala(); s(tapete(1.9,1.35),-.10,.005,-.30); s(capacho(),0,.004,-zi+.40)
        s(cama(),-xi+.53,0,zi-1.03,0,True,('dormir','cama','Cama')); s(bau(),-xi+.50,0,zi-2.36,0,True,('equipar','mochila','Baú de equipamento')); s(quadro(.72,.50),-1.62,1.62,zi-.020); s([p.rot('x',-90) for p in mapa_aberto(.70,.48)],-1.62,1.62,zi-.034)
        s(balcao(1.70),.25,0,zi-.295,0,True); s(garrafao(),.86,.898,zi-.30,-40); s(caneca(),.42,.898,zi-.44,30); s(prateleira(.80),1.10,1.52,zi-.115); s(latas(5,.115,3),1.02,1.536,zi-.12); s(pote(),1.40,1.536,zi-.12)
        s(fogao(3.0),xi-.50,0,zi-.42,0,True); s(chaleira(),xi-.62,.783,zi-.36,150); s(panela('esmaltea'),xi-.34,.783,zi-.56,20); s(lenha(9,.50),xi-.30,0,zi-1.22,90,True)
        s(mesa(1.18,.66),xi-.35,0,-.62,90,True,('loja','loja','Rádio e loja')); s(cadeira(),xi-1.02,0,-.58,-97,True); s(radio(),xi-.22,.75,-.98,97); s(lampiao_mesa(),xi-.18,.75,-.14); s(mapa_aberto(),xi-.42,.752,-.50,86); s(caneca('esmaltev'),xi-.55,.75,-.16,200); s(caderno(),xi-.50,.753,-.90,70)
        for y,k in((1.45,6),(1.82,12)): s(prateleira(1.10),xi-.115,y,-.62,90); s(latas(4,.11,k),xi-.12,y+.016,-.40,90); s(livros(7,k),xi-.11,y+.016,-.95,90)
        s(caixa_mun(),xi-.32,.0,-1.42,14); s(cabide(.85,4),-xi+.004,1.66,-zi+.66,-90); s(casaco(),-xi+.07,1.665,-zi+.44,-90); s(corda(),-xi+.09,1.53,-zi+.87,-90); s(banco(1.05),-xi+.19,0,-zi+.66,-90,True); s(chapeu(),-xi+.20,.452,-zi+.86,-60); s(bota(),-xi+.24,.0,-zi+.42,-84); s(bota(),-xi+.25,.0,-zi+.58,-97)
        s(porta(1.05),-.51,0,-zi+.055,-167,True); s([p.scale(.9) for p in lampada(.50)],.12,H-.115,0); s.luz.append([.12,H-.50,0]); s(mural(.62,.46),.86,1.55,-zi+.022,180,False,('contratos','contrato','Contratos'))
        for k in J: cortinas(s,k,J[k],xi,zi)
        return s
    casa(W,D,H,.115,(-.55,.55),J,1.7,28,'posto',-1,dentro,4096,None,fixo,(2.7-.145-.50+.14,2.1-.145-.42+.07))
def torre():
    """torre de observação fechada: cabine com janelas em volta, bancada, sacada e escada em +x"""
    A_=5.2; h=1.30; P_=[]; e_=.045; pr,tp,ps=.95,1.74,2.14      # peitoril, alto da janela e alto da parede
    pe=lambda y:1.98+(h+.05-1.98)*(y+1.4)/(A_+1.4)
    for sx in(-1,1):
        for sz in(-1,1): P_+=[tube([(sx*pe(-1.4),-1.4,sz*pe(-1.4)),(sx*pe(1.9),1.9,sz*pe(1.9)),(sx*pe(A_),A_-.1,sz*pe(A_))],[.150,.135,.120],12,mat='tora'),rbox(sx*(h+.04),A_+ps/2,sz*(h+.04),.13,ps+.02,.13,.010,mat='tabuay')]
    for y0,y1 in((.35,2.55),(2.65,4.85)):
        for s in(-1,1): a,b=pe(y0),pe(y1); P_+=[tube([(-a,y0,s*(a+.09)),(b,y1,s*(b+.09))],.058,9,mat='tora'),tube([(a,y0,s*(a-.09)),(-b,y1,s*(b-.09))],.058,9,mat='tora'),tube([(s*(a+.09),y0,-a),(s*(b+.09),y1,b)],.058,9,mat='tora'),tube([(s*(a-.09),y0,a),(s*(b-.09),y1,-b)],.058,9,mat='tora')]
    for y in(2.60,): a=pe(y)+.22; P_+=[lathe([(-a,0),(-a,.075),(a,.075),(a,0)],10,'x',at=(0,y,s*pe(y)),mat='tora') for s in(-1,1)]+[lathe([(-a,0),(-a,.075),(a,.075),(a,0)],10,at=(s*pe(y),y+.12,0),mat='tora') for s in(-1,1)]
    # vigas, assoalho e sacada
    P_+=[lathe([(-1.72,0),(-1.72,.10),(2.52,.10),(2.52,0)],12,'x',at=(0,A_-.16,z),mat='tora') for z in(-1.22,0,1.22)]+[lathe([(-1.62,0),(-1.62,.09),(1.62,.09),(1.62,0)],12,at=(x,A_-.33,0),mat='tora') for x in(-1.22,1.22)]+[tube([(pe(3.75)+.05,3.75,s*1.22),(2.30,A_-.20,s*1.22)],.060,10,mat='tora') for s in(-1,1)]
    P_+=[rbox(-1.45+.145*(i+.5),A_-.028,0,.139,.056,2.92,.006,mat='piso') for i in range(27)]
    def face(L,vaos,giro,porta=None):
        """parede ao longo de x, de costas em -z (fora) e z=0 por dentro; vaos=[(x0,x1)]"""
        q=[]; lim=[-L/2]+([porta[0],porta[1]] if porta else [])+[L/2]
        for i in range(0,len(lim),2):
            a,b=lim[i],lim[i+1]; q+=[rbox((a+b)/2,pr/2,0,b-a,pr,e_,.006,mat='tabuay'),rbox((a+b)/2,pr+.012,.012,b-a+.02,.040,.15,.008,mat='tabua'),rbox((a+b)/2,.05,.032,b-a,.10,.022,.005,mat='tabua')]
        q+=[rbox(0,(tp+ps)/2,0,L,ps-tp,e_,.006,mat='tabuay'),rbox(0,tp-.012,.004,L,.045,.105,.008,mat='tabua'),rbox(0,ps+.03,0,L+.10,.10,.12,.010,mat='tabua')]
        v=sorted(vaos); borda=[-L/2]+[t for w in v for t in w]+[L/2]
        for i in range(0,len(borda),2):
            a,b=borda[i],borda[i+1]
            if b-a>.03 and not(porta and a>=porta[0]-.01 and b<=porta[1]+.01): q.append(rbox((a+b)/2,(pr+tp)/2,0,b-a,tp-pr,.075,.006,mat='tabuay'))
        if porta: q+=[rbox(x,1.0,0,.075,2.0,.13,.008,mat='tabuay') for x in porta]
        return [p.move(0,A_,h+.02).rot('y',giro) for p in q]
    jan=[(-1.24,-.045),(.045,1.24)]
    P_+=face(2*h+.04,jan,180)+face(2*h+.04,jan,0)+face(2*h+.04,jan,-90)      # -z, +z e -x
    P_+=face(2*h+.04,[(-1.22,-.52),(-.42,.42),(.52,1.22)],90,(-.42,.42))      # +x: porta no meio, janela dos dois lados; a bancada e o baú ficam fora da passagem
    # abas de madeira levantadas por fora
    for giro in(180,0,-90):
        for a,b in jan: P_+=[p.move((a+b)/2,A_+tp+.02,h+.055).rot('y',giro) for p in [rbox(0,0,.345,b-a-.02,.024,.69,.005,mat='tabua').rot('x',-16),rbox(0,-.020,.18,.06,.022,.30,.004,mat='tabua').rot('x',-16)]+[rbox(sx*(b-a-.2)/2,-.020,.345,.06,.022,.62,.004,mat='tabuaz').rot('x',-16) for sx in(-1,1)]+[tube([(sx*(b-a-.12)/2,-.44,.0),(sx*(b-a-.12)/2,.135,.56)],.011,7,mat='tabuaz') for sx in(-1,1)]]
    # telhado de duas águas, cumeeira em z
    inc=23; al=math.tan(math.radians(inc)); R0=h+.62; topo=A_+ps+.06+(h+.05)*al
    for s in(-1,1): L=R0/math.cos(math.radians(inc)); P_+=[p.rot('y',90*s).move(0,topo,0) for p in [rbox(0,.075,L/2,2*h+1.15,.030,L+.03,.008,mat='telha').rot('x',inc),rbox(0,.040,L/2,2*h+1.05,.032,L-.05,.006,mat='tabua').rot('x',inc)]+[rbox(x,-.012,L/2,.07,.085,L-.04,.008,mat='tabuaz').rot('x',inc) for x in(-1.62,-.81,0,.81,1.62)]]
    P_+=[rbox(0,topo+.105,0,.24,.05,2*h+1.20,.015,mat='tabuaz'),rbox(0,topo-.075,0,.09,.13,2*h+1.05,.010,mat='tabuaz')]
    for s in(-1,1):      # empenas de tábuas
        for i in range(18): x=-h+.146*(i+.5); hh=(h+.05-abs(x))*al-.03; hh>.03 and P_.append(rbox(x,A_+ps+.06+hh/2,s*(h+.02),.142,hh,.030,.004,mat='tabuay'))
    # guarda-corpo da sacada, com a passagem da escada
    X=2.34; gu=lambda a,b,m,**k:tube([a,b],.040,10,mat='tora')
    for x,z in((X,-1.38),(X,.30),(X,1.10),(X,1.38),(1.46,-1.40),(1.46,1.40)): P_.append(lathe([(-.05,0),(-.05,.050),(1.04,.046),(1.05,0)],12,'y',at=(x,A_,z),mat='tora'))
    for y in(.52,.97): P_+=[gu((X,A_+y,-1.40),(X,A_+y,.32),0),gu((X,A_+y,1.08),(X,A_+y,1.40),0)]+[gu((1.44,A_+y,s*1.39),(X+.03,A_+y,s*1.39),0) for s in(-1,1)]
    P_+=[lathe([(.05,0),(.05,.020),(.97,.020),(.97,0)],7,'y',at=(X,A_,z),mat='tora') for z in np.arange(-1.22,.25,.17)]+[lathe([(.05,0),(.05,.020),(.97,.020),(.97,0)],7,'y',at=(x,A_,s*1.39),mat='tora') for x in np.arange(1.62,2.28,.17) for s in(-1,1)]
    ex=lambda y:3.32+(2.44-3.32)*(y+1.4)/(A_+2.4)
    for z in(.40,1.00): P_.append(tube([(ex(-1.4),-1.4,z),(ex(A_+1.0),A_+1.0,z)],.050,11,mat='tora'))
    P_+=[lathe([(.38,0),(.38,.026),(1.02,.026),(1.02,0)],10,at=(ex(y),y,0),mat='tora') for y in np.arange(-1.2,A_+.02,.30)]
    # mobília da cabine
    s=Sala(); at=lambda ps,x,y,z,g=0,**k:s(ps,x,A_+y,z,g,**k)
    mesa_=[cx(0,.80,0,2.50,.036,.46,'claro',.007)]+[cx(x,.39,0,.032,.78,.42,'claroy',.004) for x in(-1.23,-.42,.42,1.23)]+[cx(sx*.825,.685,-.215,.76,.155,.022,'claro',.004) for sx in(-1,1)]+[puxador(sx*.825+d,.685,-.226) for sx in(-1,1) for d in(-.2,.2)]+[cx(sx*.825,.46,-.215,.76,.25,.022,'claro',.004) for sx in(-1,1)]+[puxador(sx*.825,.46,-.226) for sx in(-1,1)]
    at(mesa_,0,0,-h+.24,180,solido=True); at(radio(),.98,.818,-h+.22,150); at(caderno(),-.18,.819,-h+.27,12); at(mapa_aberto(.50,.34),.38,.819,-h+.26,184); at(caneca(),-.46,.818,-h+.20,70); at(latas(3,.10,14),-.98,.818,-h+.17); at(lampiao_mesa(),-.74,.818,-h+.17); at(cartuchos(4),.02,.818,-h+.40,30); at(banqueta(),.05,0,-.42,20,solido=True)
    at(banco(1.75,.38,.44),-h+.22,0,.25,-90,solido=True); at([p.move(0,0,0) for p in [coberta(.36,1.05,.445,.16,'xadrezv',amp=.8)]],-h+.22,0,.45); at(caixa_mun(),-h+.24,0,.70,80); at(caixa_mun('tinta'),-h+.24,0,.36,100); at(garrafao(),1.02,0,h-.24,200); at(bau(.70,.36,.30),.35,0,h-.24,180,solido=True); at(corda(),-.04+.0,.62,h-.03,0); at([p.scale(.85) for p in lampada(.46)],0,ps+.06+(h+.05)*al-.145,.10); s.luz.append([0,A_+ps+.0,.10])
    at([p.rot('x',-90) for p in mapa_aberto(.52,.36)],-.72,.62,h-.012)
    fixo=[p for p in P_]; S_=visiveis(s.p,fixo,(-h+.1,A_+.25,-h+.1),(2.3,A_+2.1,h-.1),s.col)
    salva('torre',P_+S_,MOV_CASA,dict(piso=A_+.01,pe=[3.95,0,.70],esc=[3.46,0,.70],esc2=[2.92,A_,.70],topo=[1.90,A_+.02,.66],zona=[.48,0,1.86,1.38],raio=.80,col=s.col,luz=s.luz),N=4096,ao=.7,ed=.02)
def palanque():
    """torre simples que o jogador compra e monta"""
    A_=5.2; P_=[]
    for sx in(-1,1):
        for sz in(-1,1): P_.append(tube([(sx*1.75,-.6,sz*1.75),(sx*1.25,A_*.55,sz*1.25),(sx*1.02,A_+2.25,sz*1.02)],[.125,.110,.095],10,mat='tora'))
    at=lambda y:1.75+(1.02-1.75)*(y+.6)/(A_+2.85)
    for y0,y1 in((.5,2.6),(2.6,4.7)):
        for s in(-1,1): a,b=at(y0),at(y1); P_+=[tube([(-a,y0,s*(a+.06)),(b,y1,s*(b+.06))],.05,8,mat='tora'),tube([(a,y0,s*(a-.06)),(-b,y1,s*(b-.06))],.05,8,mat='tora'),tube([(s*(a+.06),y0,-a),(s*(b+.06),y1,b)],.05,8,mat='tora')]
    for s in(-1,1): P_+=[lathe([(-1.55,0),(-1.55,.085),(1.55,.085),(1.55,0)],10,'x',at=(0,A_-.13,s*1.12),mat='tora'),lathe([(-1.55,0),(-1.55,.075),(1.55,.075),(1.55,0)],10,at=(s*.9,A_-.13-.0,0),mat='tora')]
    P_+=[rbox(0,A_-.02,0,2.6,.06,2.6,.01,mat='piso')]
    for s in(-1,1): P_+=[rbox(0,A_+.48,s*1.20,2.5,.86,.045,.008,mat='tabua')]+[rbox(s*1.20,A_+.48,0 if s<0 else -.55,.045,.86,2.4 if s<0 else 1.3,.008,mat='tabuaz')]+[rbox(0,A_+.94,s*1.20,2.6,.07,.13,.01,mat='tabua')]
    P_+=[rbox(-1.20,A_+.94,0,.13,.07,2.5,.01,mat='tabuaz'),rbox(1.20,A_+.94,-.55,.13,.07,1.35,.01,mat='tabuaz'),rbox(-.55,A_+.42,.0,.42,.05,1.7,.012,mat='tabuaz')]+[rbox(-.55,A_+.20,z,.36,.40,.07,.01,mat='tabuay') for z in(-.7,.7)]
    for s in(-1,1): q=rbox(0,0,.80,3.1,.06,1.65,.01,mat='telha').rot('x',20).move(0,A_+2.78,0); P_.append(q if s>0 else q.rot('y',180))
    P_+=[rbox(0,A_+2.80,0,3.12,.07,.16,.02,mat='tabua')]
    for z in(.42,.98): P_.append(tube([(2.35,-.35,z),(1.28,A_+.95,z)],.045,9,mat='tora'))
    for i in range(18): y=.05+i*.30; x=2.35+(1.28-2.35)*(y+.35)/(A_+1.3); P_.append(lathe([(.40,0),(.40,.024),(1.0,.024),(1.0,0)],8,at=(x,y,0),mat='tora'))
    salva('palanque',P_,{},dict(piso=A_+.01,pe=[3.05,0,.70],esc=[2.67,0,.70],esc2=[1.76,A_,.70],topo=[.65,A_+.02,.62],zona=[0,0,1.10,1.10],raio=1.35),N=2048,ao=.8,ed=.03)
def barraca():
    P_=[]; W,L,H=2.5,2.9,1.65; S_=[]
    def perfil(t): return A([(-W/2,.0),(-W/2-.02,.05),(-W*.40,H*.36),(-W*.20,H*.72),(-.05,H),(.05,H),(W*.20,H*.72),(W*.40,H*.36),(W/2+.02,.05),(W/2,.0)])
    def pele(k,z0,z1,m='lona',esp=.012):
        R_=[]
        for z in np.linspace(z0,z1,14): u=(z-z0)/(z1-z0); q=perfil(0)*V(k,k-.035*math.sin(np.pi*u)); i=q*V(.985,.985); R_.append(np.vstack([np.c_[q,np.full(len(q),z)],np.c_[i[::-1]-V(0,esp),np.full(len(q),z)]]))
        return loft(R_,mat=m,crease=.35)
    P_+=[pele(1.,-L/2,L/2),pele(1.10,-L/2-.55,L/2+.15,'lona2')]; tri_=lambda z,m:extrude([(z,0)],0,1)
    fu=perfil(0); c=loft([np.c_[fu*.985,np.full(len(fu),L/2-.02)],np.c_[fu*.985,np.full(len(fu),L/2)]],mat='lona'); P_.append(c)
    for s in(-1,1): f=A([(s*W/2,.02),(s*W*.40,H*.36),(s*W*.20,H*.72),(s*.02,H*.98),(s*W*.26,.55),(s*W*.36,.02)]); P_.append(fixn(loft([np.c_[f,np.full(6,-L/2)],np.c_[f,np.full(6,-L/2+.015)]],mat='lona')))
    P_+=[rbox(0,.02,0,W*.98,.03,L*.98,.008,mat='lona2'),rbox(-.55,.09,.1,.70,.11,1.9,.05,4,mat='pano'),rbox(.55,.09,.1,.70,.11,1.9,.05,4,mat='manta'),rbox(-.55,.18,.85,.45,.10,.28,.04,3,mat='branco'),rbox(.55,.18,.85,.45,.10,.28,.04,3,mat='branco')]
    for z in(-L/2-.45,L/2+.05): P_+=[lathe([(0,0),(0,.018),(H*1.12,.016),(H*1.12,0)],8,'y',at=(0,0,z),mat='aco')]
    for s in(-1,1):
        for z in(-L/2-.4,0,L/2): P_+=[tube([(s*W*.46,H*.22,z),(s*W*.78,-.03,z*1.08)],.005,5,mat='branco'),tube([(s*W*.76,.10,z*1.08),(s*W*.80,-.15,z*1.08)],.010,6,mat='aco')]
    salva('barraca',P_,dict(lona=lona((.165,.150,.090)),lona2=lona((.085,.100,.060))),dict(dim=[W,L,H]),N=2048,ao=.5)
def ponte():
    P_=[]; W=3.4
    for i in range(9): z=-1+.222*i+.11; P_.append(rbox(.02*math.sin(i*3.1),-.035,z,W,.075,.205,.012,mat='tabua').rot('y',.6*math.sin(i*5.3)))
    for x in(-1.25,0,1.25): P_.append(lathe([(-1,0),(-1,.17),(1,.17),(1,0)],12,at=(x,-.25,0),mat='tora'))
    for s in(-1,1): P_+=[lathe([(-.35,0),(-.35,.085),(1.08,.075),(1.10,0)],10,'y',at=(s*W*.47,0,0),mat='tora'),lathe([(-1,0),(-1,.06),(1,.06),(1,0)],10,at=(s*W*.47,1.02,0),mat='tora'),lathe([(-1,0),(-1,.045),(1,.045),(1,0)],9,at=(s*W*.47,.55,0),mat='tora'),rbox(s*W*.44,.07,0,.12,.13,2.0,.015,mat='tabuaz')]
    P_+=[lathe([(-W/2-.1,0),(-W/2-.1,.14),(W/2+.1,.14),(W/2+.1,0)],10,'x',at=(0,-.52,0),mat='tora')]+[lathe([(-7,0),(-7,.17),(-.4,.15),(-.4,0)],10,'y',at=(s*1.30,0,0),mat='tora') for s in(-1,1)]; salva('ponte',P_,{},dict(comp=2.0,larg=W),N=2048)
def fogueira():
    P_=[]; r=np.random.default_rng(4)
    for i in range(11): a=i*2*np.pi/11; s=.13+.04*r.random(); q=rbox(0,0,0,s*1.5,s*1.1,s*1.2,s*.45,4,mat='pedra').rot('y',r.random()*180).move(math.cos(a)*.52,.05,math.sin(a)*.52); P_.append(q)
    for i in range(6): a=i*np.pi/3+.3; P_.append(tube([(math.cos(a)*.40,.05,math.sin(a)*.40),(math.cos(a)*.03,.36,math.sin(a)*.03)],.040,9,mat='carvao'))
    P_+=[lathe([(0,0),(.0,.44),(.03,.36),(.05,.0)],20,'y',mat='cinza')]+[lathe([(-.55,0),(-.55,.17),(.55,.17),(.55,0)],12,'x',at=(0,.15,1.55),mat='tora'),lathe([(-.55,0),(-.55,.16),(.55,.16),(.55,0)],12,at=(1.55,.15,0),mat='tora')]
    salva('fogueira',P_,dict(carvao=tora((.012,.010,.009),(.050,.040,.034)),cinza=T.plastico((.10,.095,.09),.95)),{},N=1024)
def caixote():
    P_=[rbox(0,.36,0,.92,.70,.62,.01,mat='tabua')]+[rbox(sx*.42,.36,sz*.325,.09,.72,.03,.006,mat='tabuay') for sx in(-1,1) for sz in(-1,1)]+[rbox(0,y,sz*.325,.76,.09,.03,.006,mat='tabua') for y in(.05,.67) for sz in(-1,1)]+[rbox(.95,.22,.05,.55,.42,.42,.02,mat='verdinho'),rbox(.95,.44,.05,.57,.04,.44,.015,mat='verdinho'),rbox(-.12,.80,0,.30,.17,.22,.012,mat='papelao')]
    salva('caixote',P_,dict(verdinho=T.plastico((.055,.080,.045),.55),papelao=T.plastico((.30,.19,.10),.9)),{},N=1024)
def placa():
    P_=[lathe([(-.5,0),(-.5,.075),(2.35,.065),(2.38,0)],10,'y',mat='tora'),rbox(0,1.85,-.085,1.35,.42,.05,.012,mat='tabua'),rbox(0,1.42,-.085,1.05,.28,.05,.012,mat='tabua')]; salva('placa',P_,{},{},N=1024)
def lampiao():
    P_=[lathe([(-.5,0),(-.5,.07),(2.6,.055),(2.6,0)],10,'y',mat='tora'),tube([(0,2.45,0),(0,2.55,-.25),(0,2.50,-.48)],.018,8,mat='preto'),lathe([(2.14,0),(2.14,.075),(2.17,.085),(2.19,.060),(2.20,.0)],16,'y',at=(0,0,-.48),mat='preto'),lathe([(2.37,0),(2.37,.09),(2.40,.095),(2.45,.045),(2.49,.012),(2.49,0)],16,'y',at=(0,0,-.48),mat='preto'),lathe([(2.20,0),(2.20,.055),(2.28,.066),(2.37,.050),(2.37,0)],16,'y',at=(0,0,-.48),mat='farol',no='luz')]; salva('lampiao',P_,{},{},N=512)
def escudo():
    """base de madeira para troféu de parede"""
    f=[(-.0,-.34),(.12,-.30),(.22,-.18),(.26,.02),(.24,.20),(.15,.30),(0,.33),(-.15,.30),(-.24,.20),(-.26,.02),(-.22,-.18),(-.12,-.30)]; c=curve([(a,b,0) for a,b in f]+[(f[0][0],f[0][1],0)],48)[:-1]; p=extrude([(q[0],q[1]) for q in c],-.018,.018,.012,mat='tabuay').rot('y',90); salva('escudo',[p,rbox(0,-.25,-.022,.16,.045,.006,.002,mat='latao')],{},{},N=512)
CASAS=dict(sede=sede,posto=posto,torre=torre,barraca=barraca,ponte=ponte,fogueira=fogueira,caixote=caixote,placa=placa,lampiao=lampiao,salao=salao,pedestal=pedestal,palanque=palanque)
