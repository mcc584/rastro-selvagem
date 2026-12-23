"""Mobília das cabanas, da sede e da torre: peças próprias, no espaço da construção (x direita, y cima, frente = -z)."""
from make_props import *
R_=np.random.default_rng
def poe(ps,x=0,y=0,z=0,giro=0): return [p.rot('y',giro).move(x,y,z) for p in ps]
def cx(x,y,z,sx,sy,sz,m='tabua',b=.006,seg=1,**k): return rbox(x,y,z,sx,sy,sz,b,seg,mat=m,**k)
# ---------------------------------------------------------------- materiais
def tecido(c,esc=900,rug=.92,sujo=.25):
    def f(P,N,ao,ed,p):
        a=np.argmax(np.abs(N),1); u=np.where(a==0,P[:,2],P[:,0]); v=np.where(a==1,P[:,2],P[:,1]); t=T.tri(u*esc)*.5+T.tri(v*esc)*.5; n=T.F(P,8,3,4); C=np.tile(V(*c),(len(P),1))*(.70+.35*n+.25*t)[:,None]; C*=(1-sujo*S(.45,.75,T.F(P,3,9,4)))[:,None]; return C*(.35+.65*ao)[:,None],T.full(P,rug),T.full(P,0.),t*1.3e-4+n*.0012
    return f
def xadrez(c0,c1,c2,passo=.16):
    """manta de lã em xadrez"""
    def f(P,N,ao,ed,p):
        a=np.argmax(np.abs(N),1); u=np.where(a==0,P[:,2],P[:,0]); v=np.where(a==1,P[:,2],np.where(a==0,P[:,1],P[:,1])); q=lambda x:S(.0,.02,T.tri(x/passo)-.5); fi=lambda x:S(.90,.93,T.tri(x/passo+.5)); k=(q(u)+q(v))/2; C=T.mix(c0,c1,k); C=T.mix(C,c2,np.clip(fi(u)*.5+fi(v)*.5,0,1)); t=T.tri(u*620+v*620); n=T.F(P,240,4,3); return C*(.72+.22*t+.25*n)[:,None]*(.35+.65*ao)[:,None],T.full(P,.95),T.full(P,0.),t*2e-4+n*4e-4
    return f
def tranca(cs):
    """tapete de tranças em anéis ovais; a forma vem da caixa da peça"""
    def f(P,N,ao,ed,p):
        c=(p.v.max(0)+p.v.min(0))/2; h=(p.v.max(0)-p.v.min(0))/2; q=(P-c)/h; r=np.hypot(q[:,0],q[:,2]); m=min(h[0],h[2]); k=r*m/.034; i=np.floor(k); fr=k-i; th=np.arctan2(q[:,2],q[:,0]); cor=A([V(*c_) for c_ in cs]); id_=((i*7+3)%len(cs)).astype(int); C=cor[id_]; tr=T.tri(th*(i+2)*2.3+T.tri(fr)*.35); C=C*(.60+.45*tr)[:,None]; s=S(0,.16,np.minimum(fr,1-fr)); C*=(.40+.60*s)[:,None]; return C*(.45+.55*ao)[:,None],T.full(P,.95),T.full(P,0.),s*.0035+tr*.0012
    return f
def esmalte(c,borda=(.02,.03,.06)):
    def f(P,N,ao,ed,p): k=S(.80,.55,ed); C=T.mix(np.tile(V(*c),(len(P),1)),borda,k*.85); n=T.F(P,60,4,3); C=T.mix(C,(.03,.025,.02),S(.74,.80,n)*.8); return C*(.45+.55*ao)[:,None],.16+.25*k,T.full(P,0.),n*2e-5
    return f
CORES=[(.42,.05,.03),(.05,.12,.24),(.55,.40,.10),(.06,.16,.07),(.45,.42,.34),(.20,.08,.04),(.10,.10,.11),(.48,.20,.05)]
def lata(P,N,ao,ed,p):
    k=int(p.tag or 0); c=V(*CORES[k%8]); y=P[:,1]-p.v[:,1].min(); h=np.ptp(p.v[:,1]); u=y/h; lab=S(.10,.12,u)*S(.90,.88,u)*S(.6,.4,np.abs(N[:,1])); C=np.tile(V(.46,.45,.43),(len(P),1)); L=np.tile(c,(len(P),1)); L=T.mix(L,(.72,.66,.50),S(.36,.38,u)*S(.66,.64,u)); th=np.arctan2(P[:,2]-p.v[:,2].mean(),P[:,0]-p.v[:,0].mean()); L=T.mix(L,c*.5,S(.44,.46,u)*S(.57,.55,u)*S(.45,.55,T.tri(th*3.1+k))); C=T.mix(C,L,lab); H=(1-lab)*T.tri(u*9)*2e-4; return C*(.4+.6*ao)[:,None],.32+.35*lab,1-lab,H
def livro(P,N,ao,ed,p):
    k=int(p.tag or 0); c=V(*CORES[(k*5+1)%8])*.8; b0=p.v.min(0);b1=p.v.max(0); y=(P[:,1]-b0[1])/(b1[1]-b0[1]); pag=S(.7,.9,np.abs(N[:,1])); C=np.tile(c,(len(P),1))*(.8+.4*T.F(P,70,k+3,3))[:,None]; C=T.mix(C,(.70,.52,.18),S(.80,.81,y)*S(.86,.85,y)*(1-pag)); C=T.mix(C,(.70,.52,.18),S(.16,.17,y)*S(.21,.20,y)*(1-pag)); C=T.mix(C,V(.62,.56,.42)*1.,pag*S(.0016,.0030,np.minimum(P[:,0]-b0[0],b1[0]-P[:,0]))); return C*(.4+.6*ao)[:,None],T.full(P,.65),T.full(P,0.),T.F(P,300,2,2)*1e-4
def papel_mapa(P,N,ao,ed,p):
    c=p.v.mean(0); h=np.ptp(p.v,axis=0)/2; e=np.argsort(-h); q=np.zeros_like(P); q[:,0]=(P-c)[:,e[0]]/h[e[0]]; q[:,2]=(P-c)[:,e[1]]/h[e[1]]; n=T.F(np.c_[(P-c)[:,e[0]],np.full(len(P),c.sum()*3),(P-c)[:,e[1]]],5.5,31,4); cv=T.tri(n*11); C=np.tile(V(.60,.54,.38),(len(P),1)); C=T.mix(C,(.34,.42,.20),S(.42,.55,n)*.55); C=T.mix(C,(.22,.36,.46),S(.36,.33,n)*.8); C=T.mix(C,(.32,.20,.10),S(.90,.97,cv)*.7); C=T.mix(C,(.50,.06,.03),S(.012,.006,np.abs(q[:,0]*.9-np.sin(q[:,2]*4)*.25))*S(.95,.9,np.abs(q[:,2]))*.9); b=np.maximum(np.abs(q[:,0]),np.abs(q[:,2])); C=T.mix(C,(.62,.56,.42),S(.90,.91,b)); do=S(.012,.004,np.minimum(np.abs(np.abs(q[:,0])-.33),np.abs(q[:,2]))); C*=(1-.18*do)[:,None]; return C*(.4+.6*ao)[:,None],T.full(P,.80),T.full(P,0.),do*4e-4
def aviso(P,N,ao,ed,p):
    """folha impressa: título, foto e linhas de texto"""
    c=p.v.mean(0); h=np.ptp(p.v,axis=0)/2; u=(P[:,0]-c[0])/max(h[0],1e-4); v=(P[:,1]-c[1])/max(h[1],1e-4); k=int(p.tag or 0); C=np.tile(V(.66,.61,.49)*(.92+.04*(k%3)),(len(P),1)); tit=S(.60,.62,v)*S(.84,.82,v)*S(.72,.70,np.abs(u)); C=T.mix(C,CORES[k%5],tit*.9); foto=S(.70,.68,np.abs(u))*S(-.02,.0,v)*S(.52,.50,v); C=T.mix(C,V(.20,.17,.11)*(.6+1.1*T.F(P,38,k+2,3))[:,None],foto*.9); l=S(-.10,-.12,v)*S(-.86,-.84,v)*(T.tri(v*7.5+.3)>.55)*S(.74+.0*u,.72,np.abs(u))*(T.F(P*V(1,.0,1),230,k+4,2)>.36); C=T.mix(C,(.07,.065,.06),l*.75); n=T.F(P,9,k,3); return C*(.45+.55*ao)[:,None]*(.86+.22*n)[:,None],T.full(P,.85),T.full(P,0.),n*.001
def cortica(P,N,ao,ed,p): n=T.F(P,190,3,4); m=T.F(P,520,8,2); return T.mix(T.mix((.20,.115,.055),(.42,.27,.145),n),(.10,.055,.025),S(.62,.75,m)*.6)*(.4+.6*ao)[:,None],T.full(P,.92),T.full(P,0.),(n-.5)*.0009
def capim(P,N,ao,ed,p): n=T.F(P*V(1,.2,1),420,3,3); return T.mix((.10,.070,.038),(.24,.17,.095),n)*(.4+.6*ao)[:,None],T.full(P,.97),T.full(P,0.),n*.003
def brasa(P,N,ao,ed,p): n=T.F(P,34,5,4); return T.mix((.90,.16,.02),(1.,.62,.16),S(.40,.62,n)),T.full(P,.6),T.full(P,0.),n*.002
def ferro(P,N,ao,ed,p): n=T.F(P,420,3,3); w=S(.75,.5,ed)*.35; C=T.mix((.018,.018,.019),(.034,.033,.032),n); C=T.mix(C,(.13,.12,.11),w); return C*(.4+.6*ao)[:,None],.56+.12*n,T.full(P,.25),n*2.2e-4
MOV=dict(tabua=tabua((.115,.062,.028),(.330,.200,.105),0,.12,liso=.35,rug=.55),tabuay=tabua((.100,.055,.026),(.290,.175,.092),1,.13,liso=.35,rug=.55),tabuaz=tabua((.115,.062,.028),(.330,.200,.105),2,.12,liso=.35,rug=.55),claro=tabua((.24,.145,.072),(.50,.335,.190),0,.11,liso=.4,rug=.55),claroy=tabua((.24,.145,.072),(.50,.335,.190),1,.11,liso=.4,rug=.55),claroz=tabua((.24,.145,.072),(.50,.335,.190),2,.11,liso=.4,rug=.55),
 verdem=T.plastico((.050,.085,.052),.55),lencol=tecido((.62,.60,.54),1100,.9,.12),colchao=tecido((.50,.47,.40),800),xadrez=xadrez((.30,.022,.016),(.012,.011,.011),(.42,.05,.03)),xadrezv=xadrez((.045,.090,.045),(.012,.016,.012),(.30,.27,.18)),cortina=tecido((.045,.110,.052),700,.9,.1),trancar=tranca([(.26,.050,.030),(.34,.29,.20),(.055,.075,.050),(.12,.055,.030)]),trancav=tranca([(.050,.090,.055),(.34,.29,.20),(.10,.070,.040),(.030,.050,.060)]),esmalte=esmalte((.62,.62,.58)),esmaltea=esmalte((.030,.085,.20)),esmaltev=esmalte((.42,.030,.020)),lata=lata,livro=livro,mapa=papel_mapa,papel=T.plastico((.62,.57,.45),.85),capacho=capim,corda=T.nylon((.36,.26,.14)),brasa=brasa,ferro=ferro,galao=T.plastico((.07,.24,.42),.16),feltro=tecido((.125,.082,.048),2600,.95,.1),pao=T.plastico((.34,.165,.055),.85),lonav=lona((.085,.100,.060)),sofa=T.couro,vidrol=T.plastico((.80,.62,.34),.12),verdinho=T.plastico((.05,.075,.045),.6),cobre=T.cobre if hasattr(T,'cobre') else metal((.55,.27,.15),.3),aviso=aviso,cortica=cortica,tinta=T.plastico((.30,.045,.030),.45))
# ---------------------------------------------------------------- peças
def travesseiro(w=.58,d=.36,h=.13,m='lencol'):
    R=[]
    for t in np.linspace(-1,1,22): k=max(1-abs(t)**5,1e-3)**.34; R.append(np.c_[np.full(26,t*w/2),(lambda q:np.c_[q[:,1],q[:,0]])(sup(d/2*k*(1-.05*abs(t)),h/2*k,-h/2*k*.75,2.7,26))])
    return loft(R,mat=m,crease=.9)
def coberta(W,L,y,cai=.20,m='xadrez',e=.014,z0=None,amp=1.):
    """manta caída dos lados, com pregas; z0 = até onde sobe na cama"""
    z0=-L/2 if z0 is None else z0; zs=np.linspace(z0,L/2+.02,24); R=[]
    def linha(z,k):
        o=[]
        for s in(-1,1):
            q=[]
            for j in range(7): t=j/6; f=t*t*amp; q.append((s*(W/2+.012+k+f*(.012+.016*math.sin(z*17+s)+.008*math.sin(z*41+s*2))),y-.035-t*(cai+.018*math.sin(z*9+s*1.7)),z))
            q=q[::-1] if s<0 else q; o.append(q)
        topo=[(x*(W/2-.02),y+k+.006*math.sin(z*6+x*5)+.004*math.sin(x*11+z*3)-.018*S(.86,1.,abs(x)),z) for x in np.linspace(-1,1,13)]; return A(o[0]+topo+o[1])
    for i,z in enumerate(zs): a=linha(z,e); b=linha(z,0.); R.append(np.vstack([a,b[::-1]]))
    return loft(R,mat=m,crease=.8)
def cama(L=2.0,W=.96,manta='xadrez',alto=1.):
    """cabeceira em +z"""
    P_=[cx(sx*(W/2-.035),.21,-L/2+.035,.07,.42,.07,'claroy') for sx in(-1,1)]+[cx(sx*(W/2-.035),.46,L/2-.035,.07,.92,.07,'claroy') for sx in(-1,1)]+[cx(sx*(W/2-.022),.29,0,.032,.15,L-.12,'claroz') for sx in(-1,1)]+[cx(0,.29,-L/2+.03,W-.12,.15,.03,'claro')]+[cx(0,.50+i*.135,L/2-.035,W-.12,.115,.026,'claro') for i in range(3)]
    P_+=[cx(0,.42,-.02,W-.07,.17,L-.14,'colchao',.045,seg=4),coberta(W-.05,L-.13,.515,.21,manta,z0=-L/2+.05).move(0,0,-.10),coberta(W-.045,.30,.520,.17,'lencol',.017,z0=-.15,amp=.8).move(0,0,L/2-.36)]
    P_+=[travesseiro(.60,.36,.15).rot('x',-9).move(.01,.60,L/2-.22)]; return P_
def cama_pano(P_): return P_
def bau(w=.86,d=.44,h=.40):
    P_=[cx(0,h/2+.02,0,w,h,d,'tabua',.008)]; a=np.linspace(0,np.pi,13); an=[(math.cos(t)*d/2*1.02,h+.025+math.sin(t)*.13) for t in a]; P_.append(extrude([(q[0],q[1]) for q in an],-w/2-.008,w/2+.008,.006,mat='tabua'))
    for x in(-w*.33,w*.33): P_.append(tube([(x,.03,-d/2-.004),(x,h+.02,-d/2-.004)]+[(x,h+.03+math.sin(t)*.134,-math.cos(t)*(d/2*1.03)) for t in np.linspace(.06,np.pi-.06,12)]+[(x,h+.02,d/2+.004),(x,.03,d/2+.004)],.001,8,flat=(.045,.006),up=(1,0,0),mat='ferro'))
    P_+=[cx(0,h+.005,-d/2-.010,.075,.10,.016,'latao',.004),lathe([(-.006,0),(-.006,.012),(.006,.012),(.006,0)],14,'z',at=(0,h-.005,-d/2-.020),mat='ferro')]+[cx(sx*(w/2+.012),h*.62,0,.02,.02,.16,'ferro',.006) for sx in(-1,1)]; return P_
def torneira(): return [tube(curve([(0,0,.0),(0,.20,.0),(0,.275,-.03),(0,.285,-.10),(0,.255,-.150),(0,.235,-.152)],26),.011,12,mat='cromo'),lathe([(0,0),(0,.026),(.012,.026),(.022,.015),(.022,0)],20,'y',mat='cromo'),tube([(.0,.055,.0),(.055,.075,.0)],.007,10,mat='cromo'),lathe([(-.010,0),(-.010,.014),(.010,.014),(.010,0)],14,'x',at=(.060,.077,0),mat='cromo')]
def puxador(x,y,z): return lathe([(-.030,0),(-.026,.014),(-.018,.015),(-.012,.006),(0,.007),(0,0)],16,'z',at=(x,y,z),mat='ferro')
def balcao(w=1.70,pia=-.35,d=.56,gavetas=True):
    """balcão de cozinha com pia; encosta em +z, portas para -z"""
    P_=[cx(0,.44,.02,w,.76,d-.05,'tabuay',.006),cx(0,.03,.05,w-.04,.07,d-.10,'tabua')]; n=max(2,int(round(w/.56))); lw=w/n
    for i in range(n):
        x=-w/2+lw*(i+.5); P_+=[cx(x,.37,-d/2+.032,lw-.03,.56,.022,'claroy',.004),cx(x,.37,-d/2+.018,lw-.15,.42,.014,'claroy',.004),cx(x,.745,-d/2+.032,lw-.03,.125,.022,'claro',.004)]+[puxador(q[0],q[1],-d/2+.014) for q in((x+(lw/2-.07)*(1 if i%2 else -1),.60),(x,.745))]
    topo=cx(0,.875,-.01,w+.04,.045,d+.03,'claro',.008); fu=rbox(pia,.875,-.02,.50,.20,.36,.05,4); topo=boolean(topo,fu); cuba=boolean(rbox(pia,.80,-.02,.515,.17,.375,.055,4,mat='cromo'),rbox(pia,.815,-.02,.490,.17,.350,.050,4,mat='cromo')); cuba.v=cuba.v.copy(); aba=boolean(rbox(pia,.899,-.02,.56,.006,.42,.0028,2,mat='cromo'),rbox(pia,.899,-.02,.490,.05,.350,.050,4)); P_+=[topo,cuba,aba,lathe([(0,0),(0,.026),(.004,.024),(.004,0)],20,'y',at=(pia,.732,-.02),mat='ferro')]+poe(torneira(),pia,.898,d/2-.085); return P_
def garrafao(): return [lathe([(0,0),(0,.118),(.012,.132),(.060,.135),(.066,.129),(.075,.135),(.130,.135),(.136,.129),(.145,.135),(.200,.135),(.206,.129),(.215,.135),(.265,.133),(.300,.110),(.325,.050),(.335,.030),(.372,.029),(.372,0)],34,'y',mat='galao'),lathe([(.355,0),(.355,.034),(.388,.034),(.390,.028),(.390,0)],26,'y',mat='branco'),tube(curve([(.128,.10,0),(.165,.11,0),(.168,.18,0),(.128,.20,0)],16),.009,8,mat='galao')]
def chaleira(m='esmaltev'): return [lathe([(0,0),(0,.085),(.006,.096),(.045,.104),(.090,.098),(.125,.078),(.140,.055),(.140,0)],34,'y',mat=m),lathe([(.136,0),(.136,.058),(.142,.056),(.150,.034),(.154,.010),(.160,.012),(.172,.014),(.178,0)],26,'y',mat=m),tube(curve([(.088,.055,0),(.130,.085,0),(.150,.125,0),(.168,.132,0)],16),np.linspace(.020,.010,16),12,mat=m),tube(curve([(-.075,.125,0),(-.070,.200,0),(0,.235,0),(.070,.200,0),(.075,.125,0)],24),.006,8,mat='ferro')]
def panela(m='ferro'): return [lathe([(0,0),(0,.105),(.006,.114),(.110,.122),(.114,.126),(.118,.122),(.118,0)],34,'y',mat=m),lathe([(.118,0),(.118,.124),(.123,.122),(.136,.060),(.140,.012),(.148,.014),(.160,.018),(.166,0)],30,'y',mat=m)]+[tube(curve([(sx*.118,.085,-.030),(sx*.150,.090,-.022),(sx*.150,.090,.022),(sx*.118,.085,.030)],14),.006,8,mat=m) for sx in(-1,1)]
def caneca(m='esmaltea'): return [lathe([(0,0),(0,.036),(.004,.040),(.078,.041),(.081,.043),(.082,.041),(.080,.038),(.012,.036),(.012,0)],28,'y',mat=m),tube(curve([(.040,.066,0),(.062,.062,0),(.064,.030,0),(.039,.018,0)],14),.0042,8,mat=m)]
def prato(): return [lathe([(0,0),(0,.060),(.004,.066),(.016,.112),(.018,.114),(.019,.112),(.007,.064),(.005,0)],34,'y',mat='esmalte')]
def lampiao_mesa():
    """lampião a querosene"""
    return [lathe([(0,0),(0,.070),(.006,.074),(.040,.072),(.052,.040),(.064,.030),(.070,.044),(.078,.044),(.080,0)],30,'y',mat='tinta'),lathe([(.080,0),(.080,.034),(.115,.048),(.150,.044),(.185,.030),(.185,0)],26,'y',mat='vidrol',no='luz'),lathe([(.183,0),(.183,.034),(.190,.040),(.205,.030),(.215,.022),(.232,.024),(.238,0)],24,'y',mat='ferro')]+[tube(curve([(sx*.046,.074,0),(sx*.066,.120,0),(sx*.058,.180,0),(sx*.036,.192,0)],16),.0032,7,mat='ferro') for sx in(-1,1)]+[tube(curve([(-.040,.190,0),(-.062,.255,0),(0,.300,0),(.062,.255,0),(.040,.190,0)],22),.0026,7,mat='ferro')]
def fogao(cano=2.6,sobe=0.):
    """salamandra de ferro; porta para -z"""
    P_=[cx(0,.50,0,.54,.50,.42,'ferro',.030,seg=3),cx(0,.765,0,.62,.035,.50,'ferro',.010),cx(0,.238,0,.58,.030,.46,'ferro',.010)]+[tube([(sx*.22,.235,sz*.17),(sx*.245,.115,sz*.185),(sx*.265,.0,sz*.20)],[.026,.018,.024],10,mat='ferro') for sx in(-1,1) for sz in(-1,1)]
    P_+=[cx(0,.52,-.222,.38,.32,.030,'ferro',.012,seg=3),cx(0,.545,-.236,.28,.18,.010,'brasa',.004,no='luz')]+[cx(x,.545,-.243,.010,.18,.008,'ferro',.002) for x in(-.07,0,.07)]+[tube(curve([(.165,.46,-.238),(.170,.47,-.275),(.170,.55,-.275),(.165,.56,-.238)],14),.007,8,mat='cromo'),cx(0,.305,-.225,.30,.055,.020,'ferro',.006),lathe([(0,0),(0,.012),(.018,.012),(.018,0)],14,'z',at=(0,.305,-.255),mat='cromo')]
    P_+=[lathe([(.782,0),(.782,.088),(.788,.088),(.788,0)],26,'y',at=(-.13,0,-.05),mat='ferro'),lathe([(.780,0),(.780,.085),(.80,.085),(.80,.068),(cano,.068),(cano,0)],26,'y',at=(.14,0,.07),mat='ferro')]+[lathe([(y,0),(y,.075),(y+.022,.075),(y+.022,0)],26,'y',at=(.14,0,.07),mat='ferro') for y in(1.35,1.95)]; return P_
def lenha(n=9,w=.52,semente=3):
    r=R_(semente); P_=[]; k=0; l=0
    while k<n:
        m=4-l
        for i in range(max(m,1)):
            if k>=n: break
            ra=.050+.016*r.random(); x=(i-(m-1)/2)*.125; P_.append(lathe([(-w/2,0),(-w/2,ra),(w/2,ra*.96),(w/2,0)],11,at=(x+.01*r.normal(),.058+l*.105,.02*r.normal()),mat='tora',crease=.5)); k+=1
        l+=1
    return P_
def prateleira(w=1.0,d=.22): return [cx(0,0,0,w,.030,d,'claro',.004)]+[tube([(x,-.012,d/2-.012),(x,-.17,d/2-.012)],.001,6,flat=(.026,.005),up=(1,0,0),mat='ferro') for x in(-w*.36,w*.36)]+[tube(curve([(x,-.018,-d*.32),(x,-.075,d*.05),(x,-.16,d/2-.014)],10),.001,6,flat=(.020,.005),up=(1,0,0),mat='ferro') for x in(-w*.36,w*.36)]
def latas(n,passo=.095,semente=1,dois=False):
    r=R_(semente); P_=[]
    for i in range(n):
        ra=.034+.010*r.random(); h=.075+.055*r.random(); x=(i-(n-1)/2)*passo+.008*r.normal(); z=.02*r.normal(); P_.append(lathe([(0,0),(0,ra*.96),(.002,ra),(.006,ra),(.007,ra*.965),(h-.007,ra*.965),(h-.006,ra),(h-.002,ra),(h,ra*.95),(h-.003,ra*.90),(h-.003,0)],16,'y',at=(x,0,z),mat='lata',tag=str(int(r.integers(0,8)))).rot('y',r.random()*360,(x,0,z)))
    return P_
def pote(c='pao'): return [lathe([(0,0),(0,.042),(.004,.046),(.100,.046),(.112,.038),(.112,0)],24,'y',mat=c),lathe([(.110,0),(.110,.041),(.126,.041),(.128,.036),(.128,0)],24,'y',mat='ferro')]
def livros(n=8,semente=2):
    r=R_(semente); P_=[]; x=0
    for i in range(n): w=.020+.026*r.random(); h=.17+.07*r.random(); d=.12+.04*r.random(); p=cx(x+w/2,h/2,0,w,h,d,'livro',.003,tag=str(int(r.integers(0,40)))); x+=w+.002; P_.append(p.rot('z',-9,(x,0,0)) if i==n-1 else p)
    return [p.move(-x/2,0,0) for p in P_]
def mesa(w=1.0,d=.70,h=.75):
    P_=[cx(0,h-.018,0,w,.036,d,'claro',.007)]+[cx(0,h-.080,s*(d/2-.075),w-.16,.09,.022,'claro',.003) for s in(-1,1)]+[cx(s*(w/2-.075),h-.080,0,.022,.09,d-.16,'claroz',.003) for s in(-1,1)]
    return P_+[tube([(sx*(w/2-.075),h-.036,sz*(d/2-.075)),(sx*(w/2-.065),0,sz*(d/2-.065))],[.036,.024],8,mat='claroy') for sx in(-1,1) for sz in(-1,1)]
def cadeira():
    """encosto em +z"""
    P_=[cx(0,.445,0,.42,.030,.40,'claro',.012,seg=3)]+[tube([(sx*.165,.44,-.155),(sx*.185,0,-.175)],[.020,.015],10,mat='claroy') for sx in(-1,1)]+[tube([(sx*.185,0,.195),(sx*.170,.44,.165),(sx*.165,.90,.225)],[.016,.020,.015],10,mat='claroy') for sx in(-1,1)]
    P_+=[tube(curve([(-.165,y,.180+(y-.44)*.13),(0,y+.006,.208+(y-.44)*.13),(.165,y,.180+(y-.44)*.13)],10),.001,8,flat=(.060 if y>.8 else .038,.014),up=(0,1,0),mat='claro') for y in(.60,.72,.85)]+[tube([(-.175,.20,-.166),(.175,.20,-.166)],.010,8,mat='claro'),tube([(-.176,.16,.180),(.176,.16,.180)],.010,8,mat='claro')]+[tube([(sx*.176,.18,-.165),(sx*.176,.18,.18)],.010,8,mat='claroz') for sx in(-1,1)]; return P_
def banqueta(): return [lathe([(.42,0),(.42,.150),(.428,.158),(.448,.158),(.455,.150),(.455,0)],30,'y',mat='claro')]+[tube([(math.cos(a)*.10,.42,math.sin(a)*.10),(math.cos(a)*.175,0,math.sin(a)*.175)],[.019,.015],10,mat='claroy') for a in(.5,2.6,4.7)]+[lathe([(.16,.138),(.16,.146),(.168,.146),(.168,.138),(.16,.138)],26,'y',mat='ferro',crease=.5)]
def banco(w=1.2,d=.32,h=.45): return [cx(0,h-.02,0,w,.04,d,'claro',.008)]+[cx(sx*(w/2-.10),h/2-.02,0,.045,h-.04,d-.05,'claroy',.006) for sx in(-1,1)]+[cx(0,h-.09,0,w-.22,.08,.03,'claro',.004)]
def bota(s=1,m='couro'):
    st=[(-.200,.030,.045,.012),(-.185,.040,.062,.012),(-.140,.048,.085,.012),(-.090,.047,.110,.012),(-.045,.041,.140,.012),(.000,.040,.150,.012),(.050,.041,.140,.012),(.078,.034,.110,.014),(.088,.024,.085,.020)]; pe=zloft([(z,hw,t,b) for z,hw,t,b in st],26,26,2.7,mat=m); so=zloft([(-.206,.026,.014,0.),(-.190,.044,.016,0.),(-.120,.052,.016,0.),(-.050,.043,.016,0.),(.02,.041,.016,0.),(.075,.040,.016,0.),(.094,.026,.016,0.)],20,22,3.,mat='borracha'); R=[]
    for y,hx,hz,z in((.10,.042,.060,.018),(.15,.043,.058,.020),(.20,.050,.064,.024),(.26,.054,.068,.026),(.30,.055,.069,.026),(.305,.050,.064,.026),(.27,.047,.061,.026),(.20,.044,.056,.024)): a=np.linspace(0,2*np.pi,26,endpoint=False); R.append(np.c_[np.cos(a)*hx,np.full(26,y),np.sin(a)*hz+z])
    return [pe,so,loft(R,mat=m,crease=.9)]+[tube(curve([(-.030,y,-.040-(.16-y)*.35),(0,y+.012,-.050-(.16-y)*.35),(.030,y,-.040-(.16-y)*.35)],8),.0028,6,mat='corda') for y in(.125,.150,.175,.200,.225)]
def cabide(w=.9,n=4): return [cx(0,0,.012,w,.095,.022,'claro',.005)]+[tube(curve([(x,.010,0),(x,.004,-.040),(x,-.018,-.062),(x,.012,-.082),(x,.030,-.080)],16),.0055,8,mat='ferro') for x in((np.arange(n)-(n-1)/2)*w/n)]
def chapeu():
    a=np.linspace(0,2*np.pi,40,endpoint=False); C=[]
    for y,r in((0,.090),(.04,.089),(.09,.084),(.115,.070),(.122,.040),(.110,.004)): C.append(np.c_[np.cos(a)*r*.86,np.full(40,y)-(.022*np.exp(-(np.cos(a)*r/.03)**2) if y>.1 else 0),np.sin(a)*r*1.08])
    B_=[]
    for r,y in((.088,.002),(.120,.0),(.160,.010),(.162,.007),(.120,-.004),(.088,-.002)): B_.append(np.c_[np.cos(a)*r*.86,np.full(40,y)+np.abs(np.cos(a))**2*(r-.088)*.35,np.sin(a)*r*1.08])
    return [loft(C,mat='feltro',crease=.9),loft(B_,mat='feltro',crease=.9),lathe([(.004,.0905),(.004,.093),(.026,.0925),(.026,.0895),(.004,.0905)],40,'y',closed_caps=False,mat='couro').scale(.86,1,1.08)]
def corda(): return [tube([(math.cos(t)*(.095+.006*math.sin(t*2.3)),math.sin(t)*(.125+.006*math.cos(t*1.7)),.006*math.sin(t*.37)+.004*(t/6.28)) for t in np.linspace(0,2*np.pi*4.2,110)],.0062,8,mat='corda')]
def cortina(L,ytop,ybot,lado=1,m='cortina'):
    """um pano preso ao meio, recolhido para o lado; no plano z=0"""
    R=[]; n=40
    for y in np.linspace(ytop,ybot,13):
        t=(ytop-y)/(ytop-ybot); k=1-.58*math.exp(-((t-.60)/.17)**2)-.10*S(.62,1.,t); larg=L*k; u=np.linspace(0,1,n); x=lado*(L/2-larg*u*1.0); pr=.018*(.55+.45*k)+.006*(1-k); z=pr*np.sin(u*2*np.pi*6.5+t*.8)+.006*np.sin(u*9+t*5); a=np.c_[x,np.full(n,y),z-.004]; b=np.c_[x,np.full(n,y),z+.004]; R.append(np.vstack([a,b[::-1]]))
    return [loft(R,mat=m,crease=.9),tube(curve([(lado*(L/2+.03),ytop-(ytop-ybot)*.56,.01),(lado*(L/2-L*.20),ytop-(ytop-ybot)*.61,-.034),(lado*(L/2-L*.42),ytop-(ytop-ybot)*.60,.0),(lado*(L/2-L*.20),ytop-(ytop-ybot)*.60,.034),(lado*(L/2+.03),ytop-(ytop-ybot)*.56,.012)],26),.001,8,flat=(.030,.003),up=(0,1,0),mat='corda')]
def janela_cortina(x0,x1,y0,y1,m='cortina'):
    """varão e par de cortinas de uma janela vista por dentro, no plano z=0, sala em -z"""
    w=x1-x0; c=(x0+x1)/2; L=w/2+.10; yt=y1+.13; f=-.112; P_=[tube([(c-w/2-.22,yt,f),(c+w/2+.22,yt,f)],.010,10,mat='ferro')]+[lathe([(-.018,0),(-.012,.016),(.004,.020),(.016,.012),(.018,0)],16,'x',at=(c+s*(w/2+.225),yt,f),mat='ferro') for s in(-1,1)]+[tube([(c+s*(w/2+.17),yt,0),(c+s*(w/2+.17),yt,f)],.007,8,mat='ferro') for s in(-1,1)]
    for s in(-1,1): P_+=[p.move(c+s*(w/2+.10-L/2),0,f) for p in cortina(L,yt+.018,y0-.16,s,m)]
    return P_
def tapete(w,d,m='trancar'): return [lathe([(0,0),(0,.97),(.006,1.),(.012,.985),(.013,0)],64,'y',mat=m).scale(w/2,1,d/2)]
def capacho(w=.78,d=.48): return [cx(0,.009,0,w,.018,d,'capacho',.006)]
def porta(w=1.00,h=2.04,m='tabuay'):
    """folha de tábuas; dobradiça na origem, a folha vai para +x"""
    P_=[cx(w/2,h/2+.005,0,w,h,.040,m,.005)]+[cx(w/2,y,.031,w-.10,.13,.024,'tabua',.004) for y in(.26,1.02,1.80)]+[tube([(.10,.33,.031),(w-.10,.95,.031)],.001,6,flat=(.12,.022),up=(0,0,1),mat='tabua'),tube([(.10,1.09,.031),(w-.10,1.73,.031)],.001,6,flat=(.12,.022),up=(0,0,1),mat='tabua')]
    P_+=[tube([(-.012,y,s*.024 if s<0 else .046),(.46,y,s*.024 if s<0 else .046)],.001,6,flat=(.040,.005),up=(0,0,1),mat='ferro') for y in(.26,1.80) for s in(-1,1)]+[lathe([(y-.05,0),(y-.05,.012),(y+.05,.012),(y+.05,0)],14,'y',at=(-.004,0,0),mat='ferro') for y in(.26,1.80)]+[tube(curve([(w-.075,.93,s*.020),(w-.075,.945,s*.065),(w-.075,1.075,s*.065),(w-.075,1.09,s*.020)],16),.008,8,mat='ferro') for s in(-1,1)]; return P_
def radio():
    """rádio de comunicação com microfone"""
    P_=[cx(0,.085,0,.36,.17,.22,'verdinho',.012,seg=3),cx(-.075,.095,-.113,.17,.105,.008,'preto',.003)]+[cx(-.075,.060+i*.014,-.118,.15,.005,.004,'preto',.001) for i in range(6)]+[cx(.095,.125,-.113,.11,.042,.006,'vidrol',.002,no='luz')]+[lathe([(-.022,0),(-.022,.014),(-.004,.017),(0,.017),(0,0)],20,'z',at=(x,.055,-.112),mat='preto') for x in(.060,.100,.140)]+[tube([(.145,.17,.07),(.150,.62,.085)],[.0035,.0016],7,mat='cromo'),tube(curve([(-.12,.17,.0),(-.07,.215,.0),(.07,.215,.0),(.12,.17,.0)],16),.007,8,mat='preto')]
    cabo=[(.15+.012*math.cos(t)+t*.0009,.045-.018*min(t/8,1),-.115-.055-t*.0016+.012*math.sin(t)) for t in np.linspace(0,2*np.pi*9,100)]; return P_+[tube(cabo,.0026,6,mat='borracha'),cx(.245,.022,-.255,.055,.032,.085,'preto',.012,seg=3)]
def caixa_mun(m='verdinho'): return [cx(0,.080,0,.17,.16,.28,m,.006),cx(0,.168,0,.18,.018,.29,m,.005),tube(curve([(0,.176,-.06),(0,.205,-.045),(0,.205,.045),(0,.176,.06)],14),.006,8,mat='ferro'),cx(0,.135,-.147,.040,.060,.010,'ferro',.003)]
def cartuchos(n=5,semente=4):
    r=R_(semente); return [q for i in range(n) for q in poe([lathe([(0,0),(0,.0062),(.004,.0062),(.006,.0056),(.050,.0056),(.056,.0040),(.062,.0040),(.062,0)],14,'y',mat='latao'),lathe([(.060,0),(.060,.0038),(.074,.0026),(.080,0)],12,'y',mat='cobre')],.022*i+.004*r.normal(),0,.012*r.normal())]
def mapa_aberto(w=.52,d=.36):
    R=[]
    for x in np.linspace(-w/2,w/2,25): u=T.tri(np.array([x/(w/3)+.5]))[0]; y=.003+.010*(1-u)**2; R.append(A([(x,y,-d/2),(x,y,d/2),(x,y-.0012,d/2),(x,y-.0012,-d/2)]))
    return [loft(R,mat='mapa',crease=.6)]
def caderno(): return [cx(0,.010,0,.15,.018,.21,'couro',.004),cx(.004,.010,0,.146,.013,.204,'papel',.002),tube([(.03,.026,-.07),(.095,.024,.08)],.0036,8,mat='tinta')]
def pao(): return [cx(0,.010,0,.36,.020,.22,'claro',.006),zloft([(-.13,.020,.055,.020),(-.11,.048,.090,.020),(0,.062,.112,.020),(.10,.050,.092,.020),(.13,.018,.055,.020)],20,22,2.4,mat='pao').rot('y',74),tube([(.10,.026,-.05),(.15,.026,.03)],.001,8,flat=(.028,.0022),up=(0,1,0),mat='cromo'),tube([(.15,.026,.03),(.185,.026,.085)],.009,8,mat='tabua')]
def lampada(h=.55):
    """lampião pendurado no teto; origem no teto"""
    return [tube([(0,0,0),(0,-h+.30,0)],.0035,7,mat='ferro')]+[p.move(0,-h,0) for p in lampiao_mesa()]+[lathe([(-h+.232,0),(-h+.232,.020),(-h+.215,.150),(-h+.205,.158),(-h+.209,.148),(-h+.226,.018),(-h+.226,0)][::-1],34,'y',mat='verdem')]
def quadro(w,h,m='tabua'): return [cx(0,s*(h/2+.018),0,w+.075,.040,.028,'tabua',.004) for s in(-1,1)]+[cx(s*(w/2+.018),0,0,.040,h,.028,'tabuay',.004) for s in(-1,1)]+[cx(0,0,.006,w,h,.010,'papel',.002)]
def sofa(w=1.75,m='sofa'):
    """encosto em +z"""
    n=2; P_=[cx(0,.17,.02,w-.10,.20,.76,'tabua',.02),cx(0,.62,.36,w-.02,.62,.20,m,.075,seg=5).rot('x',-9,(0,.3,.36))]+[cx(sx*(w/2-.085),.42,-.01,.19,.44,.86,m,.080,seg=5) for sx in(-1,1)]; lw=(w-.38)/n
    P_+=[cx((i-(n-1)/2)*lw,.345,-.06,lw-.012,.17,.66,m,.060,seg=5) for i in range(n)]+[cx((i-(n-1)/2)*lw,.63,.225,lw-.02,.42,.16,m,.070,seg=5).rot('x',-13,(0,.45,.225)) for i in range(n)]+[lathe([(0,0),(0,.024),(.07,.030),(.07,0)],14,'y',at=(sx*(w/2-.12),0,sz*.30),mat='tabuay') for sx in(-1,1) for sz in(-1,1)]; return P_
def poltrona(m='sofa'):
    P_=[cx(0,.17,.02,.66,.20,.70,'tabua',.02),cx(0,.64,.32,.72,.66,.19,m,.075,seg=5).rot('x',-9,(0,.3,.32))]+[cx(sx*.32,.42,-.01,.18,.42,.78,m,.075,seg=5) for sx in(-1,1)]+[cx(0,.345,-.05,.46,.17,.62,m,.060,seg=5)]+[lathe([(0,0),(0,.024),(.07,.030),(.07,0)],14,'y',at=(sx*.29,0,sz*.28),mat='tabuay') for sx in(-1,1) for sz in(-1,1)]; return P_
def mesinha(): return [lathe([(.33,0),(.33,.36),(.335,.375),(.375,.378),(.385,.365),(.385,0)],40,'y',mat='claro').scale(1.35,1,.85)]+[tube([(sx*.27,.33,sz*.15),(sx*.34,0,sz*.20)],[.026,.018],10,mat='claroy') for sx in(-1,1) for sz in(-1,1)]
def estante(w=1.3,h=2.0,d=.30,semente=5):
    """fundo em +z"""
    P_=[cx(sx*(w/2-.014),h/2,0,.028,h,d,'claroy',.003) for sx in(-1,1)]+[cx(0,h/2,d/2-.008,w-.03,h-.02,.012,'claroy',.002)]; n=5; r=R_(semente)
    for i in range(n+1):
        y=.06+i*(h-.09)/n; P_.append(cx(0,y,0,w-.04,.026,d-.012,'claro',.003))
        if i<n:
            k=r.integers(0,4)
            if k in(0,3): P_+=poe(livros(int(9+r.integers(0,5)),int(20+i)),-w*.22,y+.013,.02)+poe(latas(3,.10,int(40+i)),w*.26,y+.013,.0)
            elif k==1: P_+=poe(livros(int(8+r.integers(0,4)),int(30+i)),w*.20,y+.013,.02)+poe(pote(),-w*.30,y+.013,0)+poe(pote('esmalte'),-w*.18,y+.013,.02)
            else: P_+=poe(latas(6,.10,int(50+i)),-w*.08,y+.013,.0)+poe(caixa_mun(),w*.34,y+.013,.0,90)
    return P_
def beliche(L=2.0,W=.96):
    P_=cama(L,W,'xadrezv'); alto=[p.move(0,1.12,0) for p in cama(L,W,'xadrez')]; P_=[p for p in P_ if not(p.mat=='claroy' and np.ptp(p.v[:,1])>.3)]; alto=[p for p in alto if not(p.mat=='claroy' and np.ptp(p.v[:,1])>.3)]; P_+=alto+[cx(sx*(W/2-.035),.98,sz*(L/2-.035),.075,1.96,.075,'claroy') for sx in(-1,1) for sz in(-1,1)]
    P_+=[cx(-W/2-.002,1.80,.15,.026,.09,L-.60,'claroz',.004),tube([(-W/2-.03,0,-L/2+.16),(-W/2-.03,1.75,-L/2+.16)],.018,8,mat='claroy'),tube([(-W/2-.03,0,-L/2+.52),(-W/2-.03,1.75,-L/2+.52)],.018,8,mat='claroy')]+[tube([(-W/2-.03,y,-L/2+.14),(-W/2-.03,y,-L/2+.54)],.014,8,mat='claroz') for y in(.30,.60,.90,1.20,1.50)]; return P_
def suporte_armas(w=1.35,n=3): return [cx(sx*(w/2-.16),0,.012,.10,.30*n,.026,'tabuay',.006) for sx in(-1,1)]+[q for i in range(n) for sx in(-1,1) for q in [tube(curve([(sx*(w/2-.16),(i-(n-1)/2)*.27-.02,0),(sx*(w/2-.16),(i-(n-1)/2)*.27-.03,-.045),(sx*(w/2-.16),(i-(n-1)/2)*.27-.022,-.085),(sx*(w/2-.16),(i-(n-1)/2)*.27+.018,-.095)],14),.010,9,mat='couro')]]
def lustre(R=.62,n=6):
    """roda de carroça com lampiões; origem no teto"""
    P_=[lathe([(-.02,R-.045),(-.02,R),(.035,R),(.035,R-.045),(-.02,R-.045)],60,'y',at=(0,-.72,0),mat='tabua',crease=.4),lathe([(-.05,0),(-.05,.070),(.060,.070),(.060,0)],24,'y',at=(0,-.72,0),mat='tabuay')]+[tube([(math.cos(a)*.05,-.712,math.sin(a)*.05),(math.cos(a)*(R-.03),-.712,math.sin(a)*(R-.03))],.020,9,mat='tabua') for a in np.arange(8)*np.pi/4]+[tube([(math.cos(a)*(R-.03),-.69,math.sin(a)*(R-.03)),(0,0,0)],.005,6,mat='ferro') for a in np.arange(4)*np.pi/2+.4]
    for i in range(n): a=i*2*np.pi/n+.2; P_+=[p.scale(.72).move(math.cos(a)*(R-.022),-.685,math.sin(a)*(R-.022)) for p in lampiao_mesa()[:3]]
    return P_
def balcao_loja(w=2.6,d=.58):
    """balcão de atendimento; o cliente fica em -z"""
    n=int(w/.145); lw=w/n; return [cx(-w/2+lw*(i+.5),.50,-d/2+.015,lw-.004,.94,.024,'claroy',.003) for i in range(n)]+[cx(0,.50,-d/2-.004,w+.01,.075,.020,'tabua',.004),cx(0,.06,-d/2-.004,w+.01,.12,.022,'tabua',.004),cx(0,1.00,0,w+.10,.055,d+.10,'claro',.014,seg=3)]+[cx(sx*(w/2-.014),.49,.01,.028,.96,d-.03,'claroy',.003) for sx in(-1,1)]+[cx(0,y,.03,w-.06,.026,d-.10,'claro',.003) for y in(.10,.52)]+poe(latas(8,.14,7),-.55,.533,.12)+poe(caixa_mun(),.75,.113,.05,90)+poe(caixa_mun('tinta'),.40,.113,.05,90)
def balanca(): return [cx(0,.045,0,.26,.09,.20,'tinta',.014,seg=3),lathe([(.09,0),(.09,.018),(.150,.012),(.150,0)],16,'y',mat='ferro'),lathe([(.150,0),(.150,.105),(.160,.125),(.166,.128),(.160,.112),(.155,0)],34,'y',mat='cromo'),lathe([(-.004,0),(-.004,.050),(0,.050),(0,0)],26,'z',at=(0,.052,-.100),mat='branco')]
def mural(w=1.5,h=1.0):
    """quadro de avisos: moldura, cortiça e folhas presas"""
    r=R_(8); P_=[cx(0,s*(h/2+.022),0,w+.10,.055,.034,'claro',.005) for s in(-1,1)]+[cx(s*(w/2+.022),0,0,.055,h,.034,'claroy',.005) for s in(-1,1)]+[cx(0,0,.010,w,h,.012,'cortica',.002)]; k=0
    for x,y,a,b in((-.52,.20,.25,.33),(-.18,.24,.22,.30),(.18,.20,.27,.36),(.54,.24,.21,.29),(-.50,-.24,.22,.30),(-.14,-.22,.27,.35),(.24,-.26,.22,.29),(.56,-.20,.23,.31)):
        gi=r.normal(0,2.6); P_+=[q.rot('z',gi).move(x*w/1.5,y*h,0) for q in(rbox(0,0,.002,a,b,.0016,.0006,1,mat='aviso',tag=str(k)),lathe([(-.010,0),(-.009,.006),(-.004,.007),(-.003,.003),(.004,.0025),(.004,0)],10,'z',at=(0,b/2-.022,0),mat=['vermelho','laranja','latao','esmaltea'][k%4]))]; k+=1
    return P_
def casaco(m='lonav'):
    """casaco pendurado; o gancho fica na origem"""
    R=[]; 
    for y,hx,hz,z in((-.02,.055,.030,-.055),(-.05,.10,.050,-.060),(-.09,.175,.060,-.062),(-.16,.195,.068,-.066),(-.32,.185,.075,-.070),(-.50,.190,.078,-.070),(-.68,.205,.080,-.070),(-.84,.215,.082,-.070),(-.845,.200,.070,-.070)):
        a=np.linspace(0,2*np.pi,44,endpoint=False); pr=1+.055*np.sin(a*7+y*4)*S(-.15,-.6,y)+.03*np.sin(a*13+y*9)*S(-.2,-.7,y); R.append(np.c_[np.cos(a)*hx*pr,np.full(44,y)+.010*np.sin(a*3),np.sin(a)*hz*pr+z])
    P_=[loft(R,mat=m,crease=.9)]
    for s in(-1,1): P_.append(tube(curve([(s*.155,-.095,-.062),(s*.205,-.20,-.060),(s*.228,-.42,-.070),(s*.222,-.66,-.090),(s*.218,-.70,-.093)],26),np.interp(np.arange(26),[0,5,20,25],[.050,.060,.050,.052]),18,mat=m,crease=.9))
    return P_+[tube(curve([(-.09,-.045,-.045),(-.06,-.01,-.085),(0,-.012,-.108),(.06,-.01,-.085),(.09,-.045,-.045)],18),.001,8,flat=(.075,.012),up=(0,1,0),mat=m)]+[lathe([(-.005,0),(-.005,.009),(.003,.009),(.003,0)],12,'z',at=(.006,y,-.150),mat='ferro') for y in(-.24,-.38,-.52,-.66)]+[tube([(-.004,-.09,-.128),(-.004,-.45,-.150),(-.004,-.82,-.153)],.001,6,flat=(.030,.005),up=(1,0,0),mat=m)]
def relogio(): return [lathe([(-.045,0),(-.045,.150),(-.030,.165),(.010,.165),(.010,0)],44,'z',mat='tabua'),lathe([(-.036,.0),(-.036,.138),(-.030,.138),(-.030,0)][::-1],44,'z',at=(0,0,-.012),mat='branco')]+[lathe([(-.052,0),(-.052,.006),(-.046,.006),(-.046,0)],10,'z',at=(math.sin(a)*.115,math.cos(a)*.115,0),mat='preto') for a in np.arange(12)*np.pi/6]+[cx(math.sin(a)*l/2,math.cos(a)*l/2,-.054,.010,l,.004,'preto',.001).rot('z',0) if abs(a)<.01 else tube([(0,0,-.054),(math.sin(a)*l,math.cos(a)*l,-.054)],.0045,6,mat='preto') for a,l in((.9,.070),(5.2,.105))]
def visiveis(ps,occ,lo,hi,cols,n=220):
    """tira as faces que ninguém consegue ver de dentro do cômodo (fundos encostados, interior de armário, avesso de tapete)"""
    import trimesh; from trimesh.ray.ray_pyembree import RayMeshIntersector as RI
    livre=[p for p in ps if p.mat=='cortina']; ps=[p for p in ps if p.mat!='cortina']; td=ps+livre+list(occ); ini=np.r_[0,np.cumsum([len(p.v) for p in td])]; v=np.vstack([p.v for p in td]); f=np.vstack([p.f+ini[i] for i,p in enumerate(td)]); M=sum(len(p.f) for p in ps); R=RI(trimesh.Trimesh(v,f,process=False)); r=np.random.default_rng(1); T_=v[f[:M]]; N_=np.cross(T_[:,1]-T_[:,0],T_[:,2]-T_[:,0]); O=r.uniform(lo,hi,(9000,3)); k=np.ones(len(O),bool)
    for c in cols: g=math.radians(c[6]); d=O-V(*c[:3]); x=d[:,0]*math.cos(g)-d[:,2]*math.sin(g); z=d[:,0]*math.sin(g)+d[:,2]*math.cos(g); k&=~((np.abs(x)<c[3]/2)&(np.abs(d[:,1])<c[4]/2)&(np.abs(z)<c[5]/2))
    O=O[k]; ok=np.zeros(M,bool)
    for i in range(n):
        q=np.flatnonzero(~ok)
        if not len(q): break
        p=(T_[q]*r.dirichlet((1.2,1.2,1.2),len(q))[...,None]).sum(1); o=O[r.integers(0,len(O),len(q))]; s_=np.einsum('ij,ij->i',o-p,N_[q])>0; q,p,o=q[s_],p[s_],o[s_]; ok[q[R.intersects_first(o,nz(p-o))==q]]=True
    a=0; S_=[]
    for p in ps:
        k=ok[a:a+len(p.f)]; a+=len(p.f)
        if k.any(): S_.append(P(p.v,p.f[k],p.mat,p.no,p.cr,p.tag))
    print('faces',M,'->',int(ok.sum()),flush=True); return S_+livre
class Sala:
    """junta a mobília de um cômodo, as caixas de colisão e os pontos de uso"""
    def __init__(s): s.p=[]; s.col=[]; s.uso=[]; s.luz=[]; s.arma=[]
    def __call__(s,ps,x=0,y=0,z=0,giro=0,solido=False,uso=None):
        ps=[p.c() for p in (ps if isinstance(ps,list) else [ps])]
        if solido or uso:
            v=np.vstack([p.v for p in ps]); a,b=v.min(0),v.max(0); c=(a+b)/2; g=math.radians(giro); q=(c[0]*math.cos(g)+c[2]*math.sin(g)+x,c[1]+y,-c[0]*math.sin(g)+c[2]*math.cos(g)+z)
            if solido: s.col.append([round(float(k),3) for k in(*q,*(b-a),giro)])
            if uso: s.uso.append([round(float(q[0]),3),round(float(min(b[1]+y,1.35)),3),round(float(q[2]),3),round(float(min(q[1],1.1)),3),*uso])
        s.p+=poe(ps,x,y,z,giro); return s
    def salva(s,nome,N,occ,lo,hi): s.p=visiveis(s.p,occ,lo,hi,s.col); salva(nome,s.p,MOV,dict(col=s.col,usos=s.uso,luz=s.luz,armas=s.arma),N=N,ao=.55,ed=.010,n=22,occ=occ)
