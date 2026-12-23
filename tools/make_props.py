"""Veículos e construções: modelos próprios. Metros; frente = -z; chão em y=0."""
import sys,json
from hard import *
import mats as T
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/props/'); os.makedirs(OUT,exist_ok=True)
def tinta(c,barro=.35):
    def f(P,N,ao,ed,p):
        n=T.F(P,9,3,4); m=T.F(P,60,8,3); C=np.tile(V(*c),(len(P),1))*(.92+.16*n)[:,None]; w=S(.72,.45,ed)*S(.42,.62,T.F(P,40,5,3))*.8; C=T.mix(C,(.13,.115,.10),w); b=np.clip(S(.95,.25,P[:,1]+(m-.5)*.35)*barro*1.5+S(.7,.25,ao)*barro*.8,0,.9)*S(.25,.6,n*.6+m*.5); C=T.mix(C,(.17,.105,.06),b); C*=(.45+.55*ao)[:,None]; return C,np.clip(.26+.10*m+b*.6+w*.2,0,1),T.full(P,.0),m*2e-4*b
    return f
def metal(c,r=.45,m=1.,ferr=.25):
    def f(P,N,ao,ed,p):
        n=T.F(P,14,3,4);k=T.F(P,90,8,3); C=np.tile(V(*c),(len(P),1))*(.85+.3*k)[:,None]; fe=S(.55,.75,n*.7+k*.3+(1-ao)*.25)*ferr; C=T.mix(C,(.17,.075,.035),fe); w=S(.75,.5,ed)*.5*(1-fe); C=T.mix(C,V(*c)*1.8+.05,w); return C*(.4+.6*ao)[:,None],np.clip(r+.15*k+.35*fe,0,1),T.full(P,m)*(1-fe),k*1.5e-4
    return f
def tabua(c0,c1,eixo=2,larg=.14,face=None,seed=3,rug=.72,sulco=.0035,liso=.0):
    """madeira em tábuas: eixo do veio; as juntas correm no outro eixo da face"""
    def f(P,N,ao,ed,p):
        a=np.abs(N); ax=np.argmax(a,1); u=P[:,eixo]; o=[i for i in range(3) if i!=eixo]; k=face if face is not None else None
        v=np.where(ax==o[0],P[:,o[1]],P[:,o[0]]) if k is None else P[:,k]; i=np.floor(v/larg+.37); fr=v/larg+.37-i; h=coat._h.py_func; rnd=((np.sin(i*127.1+seed*3.7)*43758.5)%1+1)%1; rn2=((np.sin(i*311.7+seed)*24634.6)%1+1)%1
        Q=np.stack([u*.9+rnd*31,v*14,(P[:,o[0]]+P[:,o[1]])*3+rn2*17],1); g=T.F(Q,3.2,seed,4); g2=T.F(Q*V(1,3.2,1),6.,seed+5,3); no_=T.F(np.stack([u*1.1+rnd*50,v*5,rn2*9],1),2.1,seed+9,2); kn=S(.70,.80,no_); t=np.clip(.25+.55*g+.35*(g2-.5)+.30*(rnd-.5),0,1); C=T.mix(c0,c1,t); C=T.mix(C,V(*c0)*.45,kn*.8); j=np.minimum(fr,1-fr)*larg; s=S(sulco,sulco*.25,j); C*=(1-.72*s)[:,None]; C*=(.82+.30*T.F(P,1.3,seed+2,3))[:,None]*(.35+.65*ao)[:,None]; return C,np.clip(rug+.15*g2-.25*liso,0,1),T.full(P,0.),-s*.0045+(g2-.5)*.0012*(1-liso)
    return f
def tora(c0,c1,seed=5):
    def f(P,N,ao,ed,p):
        L=np.ptp(p.v,axis=0); ax=int(np.argmax(L)); o=[i for i in range(3) if i!=ax]; c=p.v.mean(0); th=np.arctan2(P[:,o[1]]-c[o[1]],P[:,o[0]]-c[o[0]]); u=P[:,ax]; cap=np.abs(N[:,ax])>.75; r=np.hypot(P[:,o[0]]-c[o[0]],P[:,o[1]]-c[o[1]]); sd=seed+int(abs(c.sum()*91))%50
        Q=np.stack([u*.8+sd,np.cos(th)*1.2,np.sin(th)*1.2+c.sum()*7],1); g=T.F(Q*V(1,6,6),1.6,sd,4); cr=S(.62,.72,T.F(Q*V(.5,3.4,3.4),2.1,sd+3,3)); t=np.clip(.2+.75*g,0,1); C=T.mix(c0,c1,t); C=T.mix(C,V(*c0)*.35,cr*.7); an=np.sin(r*480+T.F(P,25,3,2)*4)*.5+.5; Cc=T.mix(V(*c1)*1.35,V(*c1)*.75,an*.6); C=np.where(cap[:,None],Cc,C)*(.35+.65*ao)[:,None]; return C,T.full(P,.80),T.full(P,0.),np.where(cap,an*.0006,-cr*.004+(g-.5)*.002)
    return f
def telha(c0,c1,esc=.24):
    def f(P,N,ao,ed,p):
        s=P[:,1]*1.6+np.abs(P[:,2])*0; r=np.hypot(P[:,1],0)*0+(np.abs(P[:,2]) if np.ptp(p.v[:,2])>np.ptp(p.v[:,0]) or True else 0); w=np.sqrt(1+0)*0+P[:,1]; k=np.floor(w/(esc*.55)); fr=w/(esc*.55)-k; off=(k%2)*.5; x=P[:,0] if abs(N[:,0].mean())<abs(N[:,2].mean())+1e-3 else P[:,2]; i=np.floor(x/esc+off); fx=x/esc+off-i; rnd=((np.sin(i*127.1+k*311.7)*43758.5)%1+1)%1; C=T.mix(c0,c1,rnd*.7+.3*T.F(P,7,5,3)); e=S(.0,.14,fr); g=S(.0,.04,np.minimum(fx,1-fx)); C*=(.35+.65*e*g)[:,None]; C=T.mix(C,(.055,.070,.025),S(.52,.70,T.F(P,2.2,9,4))*.55); return C*(.45+.55*ao)[:,None],T.full(P,.85),T.full(P,0.),(1-fr)*.010*g+rnd*.003
    return f
def lona(c):
    def f(P,N,ao,ed,p): tr=T.tri(P[:,0]*300)*T.tri((P[:,1]+P[:,2])*300); d=T.F(P*V(1,.4,1),5,3,4); return np.tile(V(*c),(len(P),1))*(.75+.35*d+.12*tr)[:,None]*(.4+.6*ao)[:,None],T.full(P,.82),T.full(P,0.),d*.010+tr*1e-4
    return f
def pedra(c0=(.13,.125,.115),c1=(.27,.255,.23)):
    def f(P,N,ao,ed,p):
        Q=P*V(1,1.7,1)/.30; i=np.floor(Q); best=np.full(len(P),9.);sec=np.full(len(P),9.);idv=np.zeros(len(P)); H_=lambda a,s:((np.sin(a@V(127.1,311.7,74.7)+s)*43758.5453)%1+1)%1
        for dx in(-1,0,1):
            for dy in(-1,0,1):
                for dz in(-1,0,1): c=i+V(dx,dy,dz); q=c+np.stack([H_(c,1),H_(c,2),H_(c,3)],1)*.8+.1; d=np.linalg.norm(Q-q,axis=1); m=d<best; sec=np.where(m,best,np.minimum(sec,d)); idv=np.where(m,H_(c,7),idv); best=np.where(m,d,best)
        j=S(.03,.13,sec-best); C=T.mix(c0,c1,idv*.7+.3*T.F(P,11,3,4)); C=T.mix((.10,.095,.085),C,j)*(.4+.6*ao)[:,None]; return C,T.full(P,.88),T.full(P,0.),j*.018+T.F(P,30,5,3)*.004
    return f
BASE=dict(azul=T.aco_azul,latao=T.latao,aco=metal((.42,.42,.41),.38),preto=metal((.030,.030,.032),.52,.4,.10),poli=T.polimero,borracha=T.borracha,cromo=T.inox,couro=T.couro,banco=T.plastico((.030,.029,.027),.62),laranja=T.plastico((.80,.22,.02)),vermelho=T.plastico((.45,.015,.01),.25),farol=T.plastico((.75,.75,.70),.08),branco=T.plastico((.6,.6,.56)),lona=lona((.150,.140,.085)),tora=tora((.075,.045,.025),(.230,.150,.085)),tabua=tabua((.085,.050,.027),(.260,.165,.090),0),tabuaz=tabua((.085,.050,.027),(.260,.165,.090),2),tabuay=tabua((.070,.042,.024),(.215,.140,.080),1),piso=tabua((.095,.058,.032),(.250,.160,.092),2,.16),telha=telha((.045,.040,.036),(.115,.095,.080)),pedra=pedra(),manta=T.plastico((.30,.05,.03),.9),pano=T.plastico((.17,.20,.24),.9),osso=T.plastico((.62,.55,.42),.6))
def salva(name,parts,mats,info=None,extra=(),N=2048,ao=.45,ed=.02,n=16,occ=(),lisos=()): info=info or {}; info.setdefault('pivo',{}); bake(parts,name,OUT,N,{**BASE,**mats},info=info,extra=extra,rays_n=n,ao_d=ao,ed_d=ed,occ=occ,lisos=lisos); json.dump(info,open(OUT+name+'.json','w'))
pt=lambda pts,r,n=30,K=12,**k:tube(curve(pts,n),r,K,**k); reta=lambda a,b,r,K=12,**k:tube([a,V(*a)*.5+V(*b)*.5,b],r,K,**k)
anel=lambda pr,K=40,ax='x',**k:lathe(list(pr)+[pr[0]],K,ax,closed_caps=False,**k)
def cant(pts,r,fecha=False,k=6):
    """caminho com cantos arredondados"""
    p=[V(*q) for q in pts]; n=len(p); o=[]
    for i in range(n):
        if not fecha and i in(0,n-1): o.append(p[i]); continue
        a,b,c=p[i-1],p[i],p[(i+1)%n]; u=nz(a-b);w=nz(c-b); d=min(r,np.linalg.norm(a-b)*.48,np.linalg.norm(c-b)*.48); o+=[(b+u*d)*(1-t)**2+2*t*(1-t)*b+(b+w*d)*t**2 for t in np.linspace(0,1,k)]
    if fecha: o+=[o[0],o[1]]
    return o
def roda(R,L,ra,no,x,z,mat_aro='aco',gomos=18,raios=5,sulco=.018):
    """pneu com garras e aro de raios"""
    s=1 if x>0 else -1; pr=[(-L*.40,ra),(-L*.47,ra+.012),(-L*.50,R*.80),(-L*.47,R*.93),(-L*.36,R-.006),(0,R),(L*.36,R-.006),(L*.47,R*.93),(L*.50,R*.80),(L*.47,ra+.012),(L*.40,ra)]; P_=[anel(pr,44,mat='borracha',no=no)]
    for i in range(gomos):
        a=i*2*np.pi/gomos
        for sd in(-1,1):
            b=rbox(sd*L*.24,R+sulco*.32,0,L*.46,sulco*1.25,R*.105,.004,1,mat='borracha',no=no).rot('y',sd*24); b.rot('x',math.degrees(a+(sd>0)*np.pi/gomos)); P_.append(b)
            c=rbox(sd*L*.495,R*.90,0,sulco*.8,R*.16,R*.075,.003,1,mat='borracha',no=no).rot('x',math.degrees(a+(sd>0)*np.pi/gomos)); P_.append(c)
    P_+=[anel([(-L*.41,ra-.004),(-L*.43,ra+.010),(-L*.40,ra+.012),(-L*.36,ra+.002),(L*.36,ra+.002),(L*.40,ra+.012),(L*.43,ra+.010),(L*.41,ra-.004),(L*.34,ra-.014),(-L*.34,ra-.014)],44,mat=mat_aro,no=no)]; xo=s*L*.18
    P_+=[lathe([(-s*L*.10-.006,0),(-s*L*.10-.006,ra*.72),(-s*L*.10+.006,ra*.72),(-s*L*.10+.006,0)],30,'x',mat='preto',no=no),rbox(-s*L*.10,ra*.60,0,.055,ra*.34,ra*.62,.012,mat='vermelho',no=no)]+[lathe([(xo+s*.030-.006,0),(xo+s*.030-.006,.0075),(xo+s*.030+.006,.0075),(xo+s*.030+.006,0)],6,'x',at=(0,math.cos(a)*ra*.27,math.sin(a)*ra*.27),mat='aco',no=no) for a in np.arange(5)*2*np.pi/5]
    P_+=[lathe([(-.030,0),(-.030,ra*.36),(.012,ra*.36),(.030,ra*.24),(.034,0)] if s>0 else [(-.034,0),(-.030,ra*.24),(-.012,ra*.36),(.030,ra*.36),(.030,0)],24,'x',at=(xo,0,0),mat=mat_aro,no=no)]
    for i in range(raios): P_.append(loft([np.c_[xo+q[:,1]*1.,np.full(16,y),q[:,0]] for y,q in[(ra*.25,sup(ra*.16,.014,-.014,3,16)),(ra*.62,sup(ra*.13,.012,-.012,3,16)),(ra*.99,sup(ra*.21,.011,-.011,3,16))]],mat=mat_aro,no=no).rot('x',i*360/raios))
    return [q.move(x,R,z) for q in P_]
def quadriciclo():
    P_=[]; pv={}; wb=.64; R=.31
    for no,x,z in(('roda_fe',-.44,-wb),('roda_fd',.44,-wb),('roda_te',-.43,wb),('roda_td',.43,wb)): P_+=roda(R,.24 if z<0 else .27,.150,no,x,z,'aco',16); pv[no]=[x,R,z]
    # quadro e suspensão
    for s in(-1,1):
        P_+=[pt([(s*.17,.40,-.78),(s*.19,.34,-.45),(s*.20,.32,0),(s*.19,.36,.45),(s*.16,.46,.80)],.021,24,mat='preto'),pt([(s*.14,.62,-.80),(s*.15,.68,-.45),(s*.15,.70,-.05),(s*.15,.62,.45),(s*.15,.58,.85)],.019,24,mat='preto')]
        for z in(-wb,wb): P_+=[reta((s*.17,.33,z-.10),(s*.36,.30,z),.015,10,mat='preto'),reta((s*.17,.33,z+.10),(s*.36,.30,z),.015,10,mat='preto'),reta((s*.15,.46,z),(s*.35,.36,z),.013,10,mat='preto')]+[lathe([(q*.022,.030 if q%2 else .034) for q in range(13)],14,'y',mat='vermelho').rot('z',s*24).move(s*.27,.36,z*1.02),reta((s*.30,.33,z*1.02),(s*.165,.70,z*1.02),.011,10,mat='cromo')]
        P_+=[rbox(s*.30,.285,.02,.18,.030,.42,.012,mat='poli')]+[rbox(s*.30,.305,-.14+q*.07,.16,.014,.012,.003,1,mat='preto') for q in range(5)]   # estribo
    P_+=[zloft([(-.24,.10,.55,.30),(-.18,.15,.60,.27),(.10,.16,.60,.26),(.22,.12,.52,.30)],20,28,3.,mat='aco')]+[lathe([(-.105,0),(-.105,.085),(.105,.085),(.105,0)],26,'x',at=(0,.40,-.02),mat='preto')]+[rbox(0,.44+q*.022,-.02,.25,.007,.20,.002,1,mat='aco') for q in range(6)]
    P_+=[pt([(.12,.50,-.10),(.20,.44,-.05),(.23,.42,.20),(.21,.50,.50),(.19,.58,.72)],.019,24,mat='aco'),lathe([(.0,0),(.0,.045),(.02,.052),(.24,.052),(.27,.030),(.275,.012),(.24,.012),(.24,0)],22,at=(.19,.60,.66),mat='preto')]
    # carenagem: tanque, capô, para-lamas
    P_+=[zloft([(-.86,.03,.70,.62),(-.83,.13,.76,.56),(-.72,.17,.83,.60),(-.55,.17,.88,.68),(-.40,.16,.90,.70),(-.20,.145,.905,.66),(-.05,.12,.86,.64),(.02,.08,.80,.66)],34,36,2.6,mat='tinta')]
    for s in(-1,1):
        def para(z0,rr,l0,l1,a0,a1,xm,esp=.012,ab=.09):
            R_=[]
            for a in np.linspace(a0,a1,18):
                k=math.sin(np.pi*(a-a0)/(a1-a0))**.35; c=V(0,R+.03+math.sin(a)*rr,z0-math.cos(a)*rr); n=V(0,math.sin(a),-math.cos(a)); q=[]
                for u in np.linspace(0,1,9): q.append(c+V(s*(l0+(l1-l0)*u*(.80+.20*k)),0,0)-n*ab*u**3*k)
                for u in np.linspace(1,0,9): q.append(c+V(s*(l0+(l1-l0)*u*(.80+.20*k)),0,0)-n*(ab*u**3*k+esp))
                R_.append(A(q))
            return loft(R_,mat='tinta')
        P_+=[para(-wb,.42,.13,.60,.15,2.75,0),para(wb,.44,.13,.61,.40,2.95,0)]
        P_+=[lathe([(-.03,0),(-.03,.050),(.0,.058),(.045,.052),(.05,0)][::1],24,at=(s*.115,.735,-.845),mat='preto'),lathe([(-.012,0),(-.010,.020),(-.004,.040),(0,.047),(.004,.047),(.004,0)],24,at=(s*.115,.735,-.873),mat='farol',no='farois'),rbox(s*.20,.80,.985,.09,.045,.03,.010,mat='vermelho',no='lanternas')]
    # banco
    P_+=[zloft([(-.06,.07,.875,.76),(-.02,.105,.895,.75),(.12,.135,.885,.74),(.30,.160,.895,.74),(.42,.165,.935,.75),(.62,.160,.945,.77),(.74,.130,.930,.79),(.77,.09,.90,.81)],34,34,3.,mat='banco')]
    # guidão
    g=dict(no='guidao'); n0=len(P_); P_+=[reta((0,.70,-.44),(0,1.02,-.30),.020,12,mat='preto',**g),pt([(-.39,1.075,-.13),(-.24,1.06,-.22),(-.10,1.03,-.29),(.10,1.03,-.29),(.24,1.06,-.22),(.39,1.075,-.13)],.0115,40,mat='preto',**g),rbox(0,1.06,-.31,.15,.075,.055,.014,mat='poli',**g).rot('x',0),rbox(0,1.085,-.283,.105,.045,.008,.003,mat='banco',**g)]
    for s in(-1,1): P_+=[tube([(s*.40,1.076,-.125),(s*.335,1.070,-.168),(s*.27,1.063,-.203)],.0175,14,mat='borracha',**g),pt([(s*.255,1.058,-.225),(s*.31,1.062,-.235),(s*.39,1.070,-.195)],.0055,14,8,mat='aco',**g),rbox(s*.235,1.062,-.222,.035,.032,.035,.006,mat='poli',**g)]
    for q in P_[n0+1:]: q.move(0,.14,-.07)
    P_[n0]=reta((0,.70,-.44),(0,1.175,-.365),.020,12,mat='preto',**g)
    # bagageiros e para-choque
    for z0,z1,y,w in((-.93,-.50,.93,.36),(.60,1.02,.955,.38)):
        P_+=[tube(cant([(-w,y,z0),(-w,y,z1),(w,y,z1),(w,y,z0)],.07,True),.011,10,mat='preto')]+[reta((-w+2*w*q/5,y,z0),(-w+2*w*q/5,y,z1),.0075,8,mat='preto') for q in range(1,5)]+[reta((s*.15,y-.20,(z0+z1)/2+k*.12),(s*.17,y,(z0+z1)/2+k*.12),.009,8,mat='preto') for s in(-1,1) for k in(-1,1)]
    P_+=[pt([(-.20,.50,-.86),(-.24,.52,-1.00),(-.22,.74,-1.03),(0,.78,-1.04),(.22,.74,-1.03),(.24,.52,-1.00),(.20,.50,-.86)],.014,44,mat='preto'),pt([(-.23,.56,-1.01),(0,.56,-1.02),(.23,.56,-1.01)],.012,12,mat='preto'),rbox(0,.455,-.93,.17,.09,.10,.012,mat='preto'),lathe([(-.055,0),(-.055,.034),(.055,.034),(.055,0)],20,'x',at=(0,.46,-.985),mat='aco')]
    pv['guidao']=[0,.70,-.44]; pv['farois']=[0,.735,-.87]; pv['lanternas']=[0,.80,.985]
    salva('quadriciclo',P_,dict(tinta=tinta((.055,.115,.045))),dict(pivo=pv,raio=R,rodas={k:pv[k] for k in pv if k.startswith('roda')},assentos=[[0,.90,.12],[0,.95,.56]],manopla=[.335,1.210,-.238],guidao=[0,.70,-.44],farol=[0,.735,-.90],eixo=[0,.32,-.14]),N=4096)
def jipe():
    P_=[]; pv={}; wb=1.22; R=.385; tr=.72; bd='tinta'
    for no,x,z in(('roda_fe',-tr,-wb),('roda_fd',tr,-wb),('roda_te',-tr,wb),('roda_td',tr,wb)): P_+=roda(R,.235,.205,no,x,z,'aro',20,6,.020); pv[no]=[x,R,z]
    P_+=[q.rot('y',90,(0,R,0)) for q in roda(R,.235,.205,'corpo',.12,0,'aro',20,6,.020)]; est=P_[-(20*4+3+6+7):]
    for q in est: q.move(0,.52,1.93)
    # chassi
    for s in(-1,1): P_+=[rbox(s*.40,.50,0,.075,.12,3.55,.012,mat='preto'),rbox(s*.40,.47,-wb,.06,.05,1.05,.01,mat='preto'),rbox(s*.40,.47,wb,.06,.05,1.05,.01,mat='preto')]+[reta((s*.52,.42,z),(s*.44,.86,z),.028,12,mat='vermelho') for z in(-wb-.12,wb+.12)]
    for z in(-wb,wb): P_+=[reta((-tr+.10,R,z),(tr-.10,R,z),.042,14,mat='preto'),lathe([(-.12,0),(-.10,.09),(0,.14),(.10,.09),(.12,0)],20,'x',at=(.16,R,z),mat='preto')]
    P_+=[reta((.16,R+.05,-wb),(.05,.52,-.2),.03,10,mat='preto'),reta((.16,R+.05,wb),(.05,.52,.2),.03,10,mat='preto')]
    # carroceria: capô, cofre, tub
    cap=loft([np.c_[sup(w,t,b,5.,44),np.full(44,z)] for z,w,t,b in((-1.73,.40,1.10,.66),(-1.70,.415,1.135,.64),(-1.40,.450,1.165,.62),(-.80,.500,1.195,.60),(-.62,.52,1.20,.58),(-.60,.52,1.195,.58))],mat=bd); P_+=[cap]
    P_+=[rbox(0,.905,-1.745,.80,.50,.045,.02,mat=bd)]+[rbox(-.21+.07*q,.93,-1.770,.030,.30,.014,.008,mat='preto') for q in range(7)]
    for s in(-1,1): P_+=[lathe([(-.035,0),(-.030,.095),(-.010,.108),(.02,.105),(.02,0)],28,at=(s*.325,.955,-1.77),mat='cromo'),lathe([(-.018,0),(-.014,.040),(-.006,.075),(0,.090),(.004,.090),(.004,0)],28,at=(s*.325,.955,-1.795),mat='farol',no='farois'),lathe([(-.012,0),(-.010,.020),(0,.030),(.01,.030),(.01,0)],16,at=(s*.325,.785,-1.775),mat='laranja'),rbox(s*.20,1.215,-.95,.02,.022,.10,.005,mat='preto')]
    def lado(pts,x0,x1,m=bd,b=.008): return extrude(pts,x0,x1,b,mat=m)
    for s in(-1,1):
        x0,x1=sorted((s*.700,s*.735)); P_+=[lado([(-.62,.58),(-.62,1.20),(-.30,1.20),(-.24,1.02),(-.18,.80),(.52,.80),(.58,.98),(.66,1.17),(1.70,1.17),(1.70,.60),(1.66,.60),(1.60,.78),(1.45,.90),(wb-.24,.91),(.86,.80),(.78,.60),(.70,.56),(-.55,.56)],x0,x1)]
        # para-lama dianteiro e traseiro
        fx0,fx1=sorted((s*.47,s*.86)); P_+=[lado([(-1.74,.86),(-1.68,.925),(-1.54,.955),(-.94,.955),(-.80,.90),(-.68,.66),(-.71,.65),(-.83,.87),(-.96,.925),(-1.54,.925),(-1.66,.90),(-1.72,.85)],fx0,fx1,'preto',.006)]; fx0,fx1=sorted((s*.70,s*.86)); P_+=[lado([(.74,.70),(.84,.88),(.98,.945),(1.46,.945),(1.62,.86),(1.69,.68),(1.66,.67),(1.58,.84),(1.44,.915),(.98,.915),(.87,.86),(.77,.69)],fx0,fx1,'preto',.006)]
        P_+=[rbox(s*.80,.50,.05,.17,.035,1.15,.012,mat='preto')]+[reta((s*.45,.50,z),(s*.78,.49,z),.018,8,mat='preto') for z in(-.35,.1,.5)]+[lathe([(-.006,0),(-.006,.055),(0,.075),(.012,.080),(.02,.06),(.02,0)],20,'x',at=(s*.92-(0 if s>0 else .0),1.30,-.42),mat='preto').rot('y',0),reta((s*.72,1.18,-.45),(s*.90,1.27,-.42),.010,8,mat='preto')]
        # interior dos paralamas (caixas de roda) e bancos traseiros sobre elas
        P_+=[rbox(s*.585,.86,1.18,.25,.10,1.00,.02,mat=bd),rbox(s*.575,.74,1.18,.02,.30,1.0,.005,mat=bd)]
        # bancos dianteiros
        for y,z,sx,sy,sz,rx in((.825,.16,.46,.13,.48,-6),(1.14,.44,.44,.56,.11,14),(1.465,.505,.25,.16,.09,14)): P_.append(rbox(0,0,0,sx,sy,sz,.045 if sy>.1 else .03,4,mat='banco').rot('x',rx).move(s*.36,y,z))
        P_+=[rbox(s*.36,.72,.16,.36,.09,.38,.01,mat='preto'),rbox(s*.36,1.12,.375,.30,.40,.02,.012,mat='couro').rot('x',14,(0,1.12,.375))]
    P_+=[rbox(0,.850,1.02,.90,.12,.42,.04,4,mat='banco'),rbox(0,1.13,1.28,.90,.44,.10,.04,4,mat='banco').rot('x',10,(0,1.13,1.28)),rbox(0,.725,1.02,.86,.12,.34,.01,mat='preto')]
    P_+=[rbox(0,.615,.52,1.42,.045,2.30,.006,mat='borracha'),rbox(0,.885,1.685,1.42,.57,.035,.010,mat=bd),rbox(0,.86,-.60,1.42,.60,.03,.006,mat=bd),rbox(0,1.12,1.71,.24,.05,.02,.006,mat='preto')]
    # painel e volante
    P_+=[zloft([(-.60,.70,1.205,.98),(-.52,.70,1.225,.96),(-.46,.69,1.205,.98),(-.44,.67,1.17,1.01)],10,36,6.,mat='poli')]+[lathe([(0,0),(0,.045),(.010,.050),(.014,.046),(.014,0)],20,at=(x,1.10,-.447),mat='preto') for x in(-.46,-.35,-.24)]+[rbox(.12,1.09,-.445,.20,.10,.02,.008,mat='preto'),rbox(.44,1.08,-.445,.36,.13,.02,.012,mat='preto'),reta((.0,.64,.02),(.02,.98,-.06),.010,10,mat='preto'),lathe([(-.028,0),(-.020,.022),(0,.030),(.020,.022),(.028,0)],16,'y',at=(.02,1.0,-.065),mat='banco')]
    g=dict(no='volante'); vo=[tube([(math.cos(a)*.185,math.sin(a)*.185,0) for a in np.linspace(0,2*np.pi,37)],.0135,12,mat='borracha',**g),lathe([(-.03,0),(-.03,.040),(.005,.052),(.016,.040),(.016,0)],22,mat='poli',**g)]+[tube([(0,0,0),(math.cos(a)*.09,math.sin(a)*.09,.004),(math.cos(a)*.182,math.sin(a)*.182,0)],.009,10,mat='preto',**g) for a in(0,np.pi,-np.pi/2)]+[reta((0,0,-.02),(0,0,-.32),.016,10,mat='preto',**g)]
    for q in vo: q.rot('x',-24).move(-.36,1.235,-.255); P_.append(q)
    # para-brisa e santantônio
    P_+=[pt([(-.66,1.19,-.52),(-.665,1.44,-.425),(-.655,1.755,-.307),(-.60,1.80,-.292),(0,1.805,-.290),(.60,1.80,-.292),(.655,1.755,-.307),(.665,1.44,-.425),(.66,1.19,-.52)],.019,74,12,mat=bd),reta((-.66,1.215,-.51),(.66,1.215,-.51),.022,12,mat=bd)]
    for s in(-1,1): P_+=[pt([(s*.64,1.18,.62),(s*.64,1.60,.60),(s*.62,1.90,.58),(s*.55,1.955,.575)],.030,24,mat='preto'),pt([(s*.60,1.935,.58),(s*.64,1.89,.85),(s*.66,1.53,1.35),(s*.66,1.18,1.60)],.030,28,mat='preto'),pt([(s*.60,1.93,.57),(s*.635,1.90,.10),(s*.625,1.80,-.29)],.021,20,mat='preto')]
    P_+=[reta((-.57,1.952,.575),(.57,1.952,.575),.030,14,mat='preto')]+[lathe([(-.05,0),(-.045,.055),(.0,.070),(.03,.065),(.05,.03),(.05,0)],22,at=(x,2.03,.545),mat='preto') for x in(-.42,-.14,.14,.42)]+[lathe([(-.012,0),(-.008,.030),(0,.060),(.004,.060),(.004,0)],22,at=(x,2.03,.495),mat='farol',no='farois') for x in(-.42,-.14,.14,.42)]
    # para-choques, guincho, lanternas, galão
    P_+=[rbox(0,.60,-1.90,1.50,.16,.14,.03,3,mat='preto'),rbox(0,.60,1.82,1.36,.14,.10,.025,3,mat='preto'),pt([(-.42,.66,-1.93),(-.40,.92,-1.97),(-.30,1.00,-1.96),(.30,1.00,-1.96),(.40,.92,-1.97),(.42,.66,-1.93)],.022,50,mat='preto'),lathe([(-.17,0),(-.17,.060),(.17,.060),(.17,0)],22,'x',at=(0,.735,-1.90),mat='aco'),rbox(-.22,.735,-1.90,.09,.15,.15,.02,mat='preto'),rbox(.22,.735,-1.90,.09,.15,.15,.02,mat='preto'),rbox(0,.60,-1.985,.16,.07,.05,.02,mat='aco')]
    for s in(-1,1): P_+=[rbox(s*.64,1.00,1.712,.09,.17,.035,.010,mat='vermelho',no='lanternas'),lathe([(-.02,0),(-.02,.03),(.015,.045),(.02,.03),(.02,0)],14,at=(s*.55,.60,-1.985),mat='laranja'),tube([(s*.55,.58,-1.97),(s*.55,.56,-2.03),(s*.55,.62,-2.05),(s*.55,.65,-1.99)],.012,8,mat='vermelho')]
    P_+=[rbox(-.46,1.02,1.80,.33,.44,.13,.03,3,mat='verde'),rbox(-.46,1.26,1.80,.12,.04,.04,.01,mat='preto')]+[tube([(-.62,1.0,1.80),(-.46,1.0,1.875),(-.30,1.0,1.80)],.012,8,flat=(.03,.006),mat='nylon')]
    pv.update(volante=[-.36,1.235,-.255],farois=[0,.955,-1.79],lanternas=[0,1.0,1.71]); vid=[rbox(0,0,0,1.27,.585,.006,.002,1,mat='Vidro',no='vidro').rot('x',20.5).move(0,1.508,-.400)]
    salva('jipe',P_,dict(tinta=tinta((.165,.150,.095)),aro=metal((.035,.035,.036),.5,.3,.06),verde=T.plastico((.07,.10,.05),.6),nylon=T.nylon((.02,.02,.02))),dict(pivo=pv,raio=R,rodas={k:pv[k] for k in pv if k.startswith('roda')},assentos=[[-.36,.89,.13],[.36,.89,.13],[-.25,.915,.96],[.25,.915,.96]],volante=[-.36,1.235,-.255],farol=[0,.955,-1.82],eixo=[0,.5,0]),vid,N=4096)
ALL=dict(quadriciclo=quadriciclo,jipe=jipe)
if __name__=='__main__':
    try:
        from casas import CASAS; ALL.update(CASAS)
    except ImportError: pass
    for k in sys.argv[1:] or ALL: ALL[k]()
