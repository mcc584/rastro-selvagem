"""Todos os sons do jogo, sintetizados aqui: 44,1 kHz, 16 bits. Uso: make_audio.py [grupo ...]
grupos: tela corpo arma tiro bate bicho ave fundo tempo motor musica"""
import numpy as np, wave, os, sys
from numba import njit
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/audio/'); os.makedirs(O,exist_ok=True); SR=44100; rng=np.random.default_rng(7); TAU=2*np.pi
quer=set(sys.argv[1:]); G=lambda n: not quer or n in quer
def save(n,x,peak=.85,laco=False,ganho=None):
    x=np.asarray(x,float); x=x-x.mean(axis=-1,keepdims=True); m=np.abs(x).max(); x=x/m*peak if ganho is None else np.clip(x*ganho,-1,1)
    if not laco: k=min(220,x.shape[-1]//8); x[...,-k:]*=np.linspace(1,0,k); x[...,:16]*=np.linspace(0,1,16)
    st=x.ndim==2; d=(x*32767).astype('<i2'); w=wave.open(O+n+'.wav','wb'); w.setnchannels(2 if st else 1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((d.T.reshape(-1) if st else d).tobytes()); w.close()
def filt(x,f): n=x.shape[-1]; return np.fft.irfft(np.fft.rfft(x)*f(np.fft.rfftfreq(n,1/SR)),n)
def filtl(x,f,k=8192):
    """filtro sem dar a volta: o começo de um som não pode vazar para o fim dele"""
    return filt(np.r_[np.zeros(k),x,np.zeros(k)],f)[k:-k]
def bp(lo,hi,o=2): return lambda f: 1/(1+(lo/np.maximum(f,1))**(2*o))/(1+(f/hi)**(2*o))
def lp(hi,o=2): return lambda f: 1/(1+(f/hi)**(2*o))
def res(ps): return lambda f: sum(g/(1+((f-c)/b)**2) for c,b,g in ps)
def rosa(n,e=.5): return filt(rng.normal(size=n),lambda f:1/np.maximum(f,20)**e*20**e)
def T(L): return np.arange(int(L*SR))/SR
def nz(L): return rng.normal(size=int(L*SR))
def lento(n,hz): x=filt(rng.normal(size=n),lp(hz,4)); return x/np.abs(x).max()
def soma(x,i,y):
    i=int(i); a=max(i,0); b=min(i+len(y),len(x)); 
    if b>a: x[a:b]+=y[a-i:b-i]
def somaL(x,i,y): np.add.at(x,(int(i)+np.arange(len(y)))%len(x),y)      # laço
def eco(x,t60,mix,corte=4000,pre=.0,cauda=None):
    """reverberação de campo aberto: ruído que decai, perdendo agudos"""
    L=cauda or t60*1.1; n=int(L*SR); t=np.arange(n)/SR; h=np.zeros(n); k=6
    for i in range(k): a=rng.normal(size=n)*np.exp(-6.9*t/t60*(1+.55*i)); h+=filtl(a,bp(90*1.9**i*.6,min(corte,180*2.1**i),1))/(1+.35*i)
    h[:int(.004*SR)]=0; h[-n//8:]*=np.linspace(1,0,len(h[-n//8:]))**2; h/=np.sqrt((h**2).sum()); m=len(x)+n; X=np.fft.rfft(np.concatenate([x,np.zeros(n)]),m); y=np.fft.irfft(X*np.fft.rfft(h,m),m); o=np.concatenate([x,np.zeros(n)]); return o+np.roll(y,int(pre*SR))*mix
def env(t,a,d,c=1.): return np.minimum(1,t/max(a,1e-4))**.7*np.exp(-np.maximum(t-a,0)*d)**c
def curva(t,p): return np.interp(t/t[-1],[q[0] for q in p],[q[1] for q in p])
def voz(L,f0,form,am=None,rugo=0.,jit=.01,sopro=.1,decl=1.15,nh=60,sub=0.,seed=None):
    """voz por harmônicos com formantes. f0: curva [(t,hz)]; form: [(hz,largura,ganho)] ou função t->lista"""
    t=T(L); n=len(t); f=curva(t,f0)*(1+jit*lento(n,28)+jit*.6*lento(n,90)); ph=TAU*np.cumsum(f)/SR; x=np.zeros(n)
    H=res(form); 
    for h in range(1,nh+1):
        fh=f*h; 
        if fh.min()>16000: break
        g=H(fh)*(fh<17000)/h**decl; x+=g*np.sin(h*ph+rng.uniform(0,TAU)*.35)
    if sub: 
        for h in range(1,24): fh=f*(h-.5); x+=sub*H(fh)/h**decl*np.sin((h-.5)*ph+rng.uniform(0,TAU))
    if rugo: x*=1+rugo*np.sin(ph*.5+lento(n,20)*3)*(.6+.4*lento(n,6))+rugo*.6*lento(n,70)
    if sopro: r=filt(rng.normal(size=n),H); r/=np.abs(r).max()+1e-9; x=x/np.abs(x).max()+sopro*r*(1+.8*np.maximum(np.sin(ph),0))
    a=np.ones(n) if am is None else curva(t,am); return x/np.abs(x).max()*a
def chilro(L,f,a=1.,harm=.12,am=.6): t=T(L); fr=curva(t,f); ph=TAU*np.cumsum(fr)/SR; return (np.sin(ph)+harm*np.sin(2*ph)+harm*.4*np.sin(3*ph))*np.sin(np.pi*np.arange(len(t))/len(t))**am*a
def estalos(L,taxa,lo,hi,dur=.004,e=1.): 
    n=int(L*SR); x=np.zeros(n)
    for i in rng.integers(0,n,int(taxa*L)): m=int(dur*SR*rng.uniform(.4,2)); q=np.arange(m); soma(x,i,rng.exponential(1.)**e*np.exp(-q/m*5)*np.sin(TAU*rng.uniform(lo,hi)*q/SR+rng.uniform(0,6))*rng.choice([-1,1]))
    return x
def bate(L,modos,at=.0005): t=T(L); return sum(g*np.sin(TAU*f*t+rng.uniform(0,.4))*np.exp(-t*d) for f,d,g in modos)*np.minimum(1,t/at)
def junta(*q):
    n=max(int(a*SR)+len(x) for a,x in q); o=np.zeros(n)
    for a,x in q: soma(o,a*SR,x)
    return o
def nota(f,L,d=3.,harm=(1,.5,.25,.12),a=.004): t=T(L); return sum(g*np.sin(TAU*f*(i+1)*t) for i,g in enumerate(harm))*np.minimum(1,t/a)*np.exp(-t*d)
def mid(m): return 440*2**((m-69)/12)

# ------------------------------------------------------------------ interface
if G('tela'):
    save('botao',junta((0,bate(.06,[(1150,90,1.),(2300,140,.4)])),(.0,filt(nz(.03),bp(800,5000))*np.exp(-T(.03)*180)*.5)),.5)
    save('passa',bate(.035,[(1700,150,1.)]),.35); save('clique',junta((0,bate(.05,[(2100,150,1.),(3900,220,.5)])),(0,filt(nz(.02),bp(1500,9000))*np.exp(-T(.02)*300))),.5)
    save('aviso',junta((0,nota(mid(76),.6,8,(1,.2,.05))),(.07,nota(mid(83),.7,7,(1,.2,.05))*.8)),.5); save('nao',junta((0,nota(mid(52),.3,14,(1,.6,.4,.2))),(.11,nota(mid(47),.35,12,(1,.6,.4,.2)))),.5)
    sino=lambda m,L=1.8,d=3.2: bate(L,[(mid(m),d,1.),(mid(m)*2.01,d*1.6,.45),(mid(m)*3.02,d*2.6,.22),(mid(m)*5.4,d*5,.10)],.002)
    save('descoberta',eco(junta((0,sino(69)*.6),(.12,sino(76)*.7),(.26,sino(81))),1.6,.5),.6); save('conquista',eco(junta(*[(i*.10,sino(m)*(.6+.08*i)) for i,m in enumerate((62,69,74,78,81))],(.52,sino(86,2.4,2.4))),2.,.5),.65); save('nivel',eco(junta(*[(i*.09,sino(m)*.8) for i,m in enumerate((67,71,74,79))]),1.8,.5),.6); save('medalha',eco(junta((0,sino(74)),(.16,sino(81)),(.34,sino(86,2.4,2.2)*.9)),1.8,.45),.65)
    moeda=lambda: bate(.35,[(rng.uniform(3100,3500),16,1.),(rng.uniform(5200,5900),22,.7),(rng.uniform(7600,8400),30,.4)])
    save('dinheiro',junta((0,filt(nz(.10),bp(1200,7000))*np.sin(np.pi*T(.10)/.1)*.6),*[(.05+i*.045+rng.uniform(0,.012),moeda()*rng.uniform(.4,1)) for i in range(5)]),.55)
    save('marca',junta((0,nota(1760,.12,30,(1,.1))),(.06,nota(2349,.16,24,(1,.1)))),.4); save('examina',junta((0,filt(nz(.22),bp(500,4200))*np.sin(np.pi*T(.22)/.22)**2),(.03,estalos(.2,120,900,4000)*.25)),.4)
    save('foto',junta((0,filt(nz(.03),bp(900,9000))*np.exp(-T(.03)*160)),(0,bate(.05,[(620,90,1.),(1900,140,.6)])),(.075,filt(nz(.04),bp(700,8000))*np.exp(-T(.04)*130)*.9),(.075,bate(.05,[(540,90,1.),(1500,140,.5)]))),.6)

# ------------------------------------------------------------------ corpo, passos e objetos
if G('corpo'):
    for i in range(4):
        def pisada(f,calc,sola,gao=0.,gc=(900,5000),L=.34):
            t=T(L); n=len(t); a=np.exp(-((t-.022)/.016)**2)+.62*np.exp(-((t-.115-rng.uniform(-.01,.012))/.030)**2); x=filt(nz(L),f)*a; x/=np.abs(x).max(); x=x*sola+filt(nz(L),lp(150))[:n]/2.*np.exp(-((t-.02)/.02)**2)*calc
            if gao: g=estalos(L,gao,*gc)*(.25+a); x+=g/np.abs(g).max()*.8
            return x
        save(f'passo_relva_{i+1}',pisada(bp(1300,6500,1),1.2,.9,90,(2200,7500)),.6); save(f'passo_folhas_{i+1}',pisada(bp(1500,8000,1),.8,.75,330,(1800,8500),.42),.7); save(f'passo_terra_{i+1}',pisada(bp(260,2400,1),2.2,.8,60,(700,3200)),.6); save(f'passo_areia_{i+1}',pisada(bp(500,3600,1),.9,1.,0,L=.38),.5)
        save(f'passo_pedra_{i+1}',pisada(bp(700,5200,1),1.0,.55,0)+np.pad(bate(.09,[(1350*rng.uniform(.9,1.1),75,.8),(2900,110,.45)]),(int(.012*SR),0))[:int(.34*SR)].copy() if False else junta((0,pisada(bp(700,5200,1),1.,.6,25,(1500,5000))),(.014,bate(.09,[(1350*rng.uniform(.85,1.15),75,.55),(2900*rng.uniform(.9,1.1),110,.3)]))),.6)
        save(f'passo_madeira_{i+1}',junta((0,pisada(bp(200,1800,1),1.,.35)),(.012,bate(.30,[(112*rng.uniform(.9,1.1),16,1.),(198*rng.uniform(.9,1.1),22,.8),(385,34,.4),(760,60,.18)]))),.75)
        agua=junta((0,pisada(bp(420,5200,1),.6,1.,0,L=.5)),*[(rng.uniform(.03,.34),chilro(rng.uniform(.018,.05),[(0,rng.uniform(420,900)),(1,rng.uniform(900,2200))],rng.uniform(.1,.4))) for _ in range(9)]); save(f'passo_agua_{i+1}',agua,.7)
    save('rasteja',junta((0,filt(nz(.55),bp(700,5200,1))*np.sin(np.pi*T(.55)/.55)**2),(.05,estalos(.45,140,1500,6500)*.18)),.5)
    for i in range(3): save(f'nado_{i+1}',junta((0,filt(nz(.9),bp(260,3200,1))*np.sin(np.pi*T(.9)/.9)**2),*[(rng.uniform(.1,.8),chilro(rng.uniform(.02,.06),[(0,rng.uniform(300,700)),(1,rng.uniform(700,1700))],rng.uniform(.1,.5))) for _ in range(22)]),.6)
    save('mergulho',junta((0,filt(nz(1.3),bp(160,5200,1))*env(T(1.3),.02,4.2)),(0,bate(.3,[(75,14,1.4)])),*[(rng.uniform(.1,1.),chilro(rng.uniform(.02,.07),[(0,rng.uniform(260,600)),(1,rng.uniform(600,1500))],rng.uniform(.1,.5))) for _ in range(40)]),.8)
    save('peixe',junta((0,filt(nz(.5),bp(420,5200,1))*env(T(.5),.012,9)),*[(rng.uniform(.03,.3),chilro(.03,[(0,500),(1,1400)],.4)) for _ in range(8)]),.6)
    for i in range(2): save(f'roupa_{i+1}',filt(nz(.34),bp(900,6200,1))*np.sin(np.pi*T(.34)/.34)**1.5*(1+.8*lento(int(.34*SR),30)),.4)
    resp=lambda L,a,b,c: filt(nz(L),res([(a,260,1.),(b,420,.7),(c,900,.4)]))
    save('inspira',resp(.85,600,1500,3100)*np.sin(np.pi*(T(.85)/.85)**.7)**1.4,.4); save('expira',resp(1.1,480,1150,2600)*env(T(1.1),.08,3.2),.45)
    n=int(3.2*SR); x=np.zeros(n)
    for i in range(4): L=.42; soma(x,i*.8*SR,resp(L,620,1500,3000)*np.sin(np.pi*T(L)/L)**1.3); soma(x,(i*.8+.42)*SR,resp(.36,460,1080,2500)*np.sin(np.pi*T(.36)/.36)**1.2*1.25)
    save('ofego',x,.5,True); n=int(1.7*SR); x=np.zeros(n)
    for i in range(2): soma(x,i*.85*SR,bate(.20,[(52,19,1.),(88,26,.5)],.006)); soma(x,(i*.85+.24)*SR,bate(.18,[(66,24,.8),(108,30,.35)],.006))
    save('coracao',x,.8,True)
    for i in range(2): save(f'dor_{i+1}',voz(.42+.1*i,[(0,150),(.25,196+20*i),(1,112)],[(640,110,1.),(1180,140,.7),(2500,260,.25),(3400,400,.12)],[(0,0),(.08,1),(.5,.7),(1,0)],.35,.02,.22),.7)
    save('curativo',junta((0,filt(nz(.5),bp(1700,9000,1))*np.sin(np.pi*T(.5)/.5)**.6*(1+.7*np.sign(np.sin(TAU*46*T(.5))))),(.62,filt(nz(.4),bp(700,4200,1))*np.sin(np.pi*T(.4)/.4)**2*.6),(1.1,filt(nz(.35),bp(900,5200,1))*np.sin(np.pi*T(.35)/.35)**2*.5)),.5)
    save('spray',filt(nz(1.1),bp(2600,13000,1))*np.minimum(1,T(1.1)*30)*np.minimum(1,(1.1-T(1.1))*9),.4)
    save('faca',junta((0,filt(nz(.30),bp(2400,11000,1))*np.sin(np.pi*T(.30)/.30)**2),(.02,bate(.5,[(3400,13,.35),(5150,17,.25)])),(.45,filt(nz(.5),bp(300,2400,1))*np.sin(np.pi*T(.5)/.5)**2*.9),(.95,filt(nz(.4),bp(260,2000,1))*np.sin(np.pi*T(.4)/.4)**2*.8)),.5)
    for i in range(3): save(f'degrau_{i+1}',junta((0,bate(.28,[(150*rng.uniform(.9,1.1),20,1.),(310,30,.7),(720,55,.35)])),(.02,filt(nz(.14),bp(500,3600))*np.exp(-T(.14)*34)*.4)),.6)
    save('porta',junta((0,bate(.10,[(900,60,.8),(1700,90,.5)])),(.12,voz(.62,[(0,210),(.4,290),(1,235)],[(700,300,1.),(1700,500,.6),(3000,700,.3)],[(0,0),(.2,.6),(.7,.5),(1,0)],.9,.07,.15,.7)*.35),(.80,bate(.4,[(92,12,1.3),(205,20,.8),(430,34,.4)]))),.7)
    ham=lambda: junta((0,bate(.16,[(240,30,1.),(620,48,.8),(1850,80,.4)])),(0,filt(nz(.05),bp(900,7000))*np.exp(-T(.05)*110)*.5)); save('constroi',junta(*[(i*.36+rng.uniform(0,.03),ham()*(.8+.1*i)) for i in range(4)],(1.55,filt(nz(.5),bp(700,5200,1))*np.sin(np.pi*T(.5)/.5)**2*.5)),.7)
    save('galho',junta((0,estalos(.3,60,900,4200,.006)),(.05,bate(.12,[(480,50,1.),(1250,80,.7)])),(.0,filt(nz(.5),bp(1500,6500,1))*np.exp(-T(.5)*9)*.25)),.6)
    save('metal',junta((0,bate(.8,[(310,9,1.),(742,13,.7),(1210,17,.5),(2290,24,.3)])),(0,filt(nz(.09),bp(500,5000))*np.exp(-T(.09)*50))),.7)
    save('batida',junta((0,filt(nz(.9),bp(45,800))*np.exp(-T(.9)*8)*3),(0,filt(nz(.6),bp(1100,6500))*np.exp(-T(.6)*14)*1.3),(0,bate(.9,[(178,10,.5),(420,14,.4),(960,19,.35),(1730,24,.2)])),(.12,estalos(.6,80,1500,6500)*.15)),.9)
    save('motor_liga',junta((0,bate(.06,[(900,80,.8)])),*[(.10+i*.115,filt(nz(.10),res([(240,120,1.),(900,300,.5),(2300,700,.35)]))*np.sin(np.pi*T(.10)/.10)*(.6+.05*i)) for i in range(5)],(.70,filt(nz(.55),res([(95,45,1.4),(230,90,.8),(700,300,.35)]))*env(T(.55),.03,5)*1.6)),.75)
    save('queda',junta((0,bate(.5,[(48,9,1.6),(82,14,1.)],.004)),(0,filt(nz(.6),bp(120,1800,1))*env(T(.6),.01,8)*.9),(.13,filt(nz(.5),bp(900,5200,1))*env(T(.5),.02,8)*.4),(.24,bate(.3,[(60,16,.6)],.004))),.85)
    save('carne',junta((0,bate(.16,[(96,26,1.3),(170,34,.9)])),(0,filt(nz(.13),bp(300,2600))*np.exp(-T(.13)*42)*1.1)),.85)

# ------------------------------------------------------------------ mecanismos
if G('arma'):
    met=lambda *f: bate(.14,[(a,d,g) for a,d,g in f]); arr=lambda L,lo,hi,g=1.: filt(nz(L),bp(lo,hi,1))*np.sin(np.pi*T(L)/L)**.8*g
    cl=lambda f=1.,g=1.: junta((0,met((1650*f,52,1.),(2900*f,70,.7),(4700*f,95,.45),(620*f,45,.5)))*g if False else (0,met((1650*f,52,1.),(2900*f,70,.7),(4700*f,95,.45),(620*f,45,.5))*g),(0,filt(nz(.03),bp(1200,9000))*np.exp(-T(.03)*190)*.7*g))
    save('ferrolho_abre',junta((0,cl(1.1,.8)),(.07,arr(.17,1100,6500,.35)),(.23,cl(.8,1.))),.65); save('ferrolho_fecha',junta((0,arr(.15,1000,6000,.35)),(.14,cl(.95,.9)),(.22,cl(.72,1.))),.7); save('pente_tira',junta((0,cl(1.2,.7)),(.05,arr(.15,900,5000,.35))),.55); save('pente_poe',junta((0,arr(.12,900,4800,.35)),(.12,cl(.7,1.1))),.65)
    for i in range(3): save(f'cartucho_{i+1}',junta((0,arr(.07,1500,7000,.25)),(.07,cl(rng.uniform(1.0,1.25),.8)),(.10,bate(.16,[(rng.uniform(3600,4300),32,.25)]))),.55)
    save('bomba_abre',junta((0,arr(.10,500,4500,.5)),(.09,cl(.58,1.2)),(.09,bate(.12,[(210,38,.8)]))),.8); save('bomba_fecha',junta((0,arr(.09,500,4500,.5)),(.08,cl(.66,1.2)),(.08,bate(.12,[(240,38,.8)]))),.8); save('alavanca_abre',junta((0,cl(.9,.6)),(.06,arr(.15,800,5000,.4)),(.19,cl(.75,.9))),.7); save('alavanca_fecha',junta((0,arr(.13,800,5000,.4)),(.12,cl(.68,1.1)),(.17,cl(1.1,.5))),.72)
    save('cao',junta((0,cl(1.3,.6)),(.055,cl(1.05,.9))),.55); save('tambor',junta(*[(i*.045,cl(1.35,.35+.05*i)) for i in range(5)],(.25,cl(.85,.9))),.6); save('seco',cl(.9,1.),.6); save('flecha_poe',junta((0,arr(.22,1800,8000,.3)),(.24,bate(.08,[(1300,70,.8),(2600,110,.5)]))),.5); save('arco_puxa',junta((0,arr(.7,300,2200,.25)),(.05,estalos(.6,34,500,1700,.010)*.22),(.0,voz(.7,[(0,84),(1,132)],[(420,200,1.),(1100,400,.5)],[(0,0),(.5,.6),(1,.2)],.8,.05,.1,.8)*.18)),.45)

# ------------------------------------------------------------------ tiros: onda de choque, gases, corpo grave e campo
def disparo(E,cano,crack=1.,abaf=False,L=1.7):
    """E: energia relativa (1 = .30-06); cano curto = mais estouro"""
    t=T(L); d=.00055*E**.33; fr=np.where(t<d*6,(1-t/d)*np.exp(-t/d*.9),0.)                     # onda N
    x=fr*2.2*crack; n=len(t); g=filt(rng.normal(size=n),bp(180,7500*cano,1)); x+=g/3.*np.exp(-t*(62/E**.25))*1.5; g=filt(rng.normal(size=n),bp(70,1300,1)); x+=g/2.*np.exp(-t*(17/E**.22))*1.25
    f=np.interp(t,[0,.03,.25],[118,74,44])/E**.10; x+=np.sin(TAU*np.cumsum(f)/SR)*np.exp(-t*(13/E**.18))*1.5*min(E,1.6)**.35
    if abaf: x=filtl(x,lp(2300,1))*.45+filt(rng.normal(size=n),bp(1500,9000,1))/4*np.exp(-t*34)*.28
    x=np.tanh(x*(2.4 if not abaf else 1.2)); return x
if G('tiro'):
    W={'cascavel':(.62,1.),'prea':(.10,1.15),'taquari':(1.15,.72),'cobra':(.70,1.25),'serrana':(1.,1.),'pampa':(1.05,.75),'trovao':(1.35,1.2),'manada':(1.6,.95)}
    for k,(E,c) in W.items():
        save('tiro_'+k,eco(disparo(E,c,1.1 if k!='prea' else .5),1.1+.35*E,.42,3600),.98 if k!='prea' else .72)
        if k in('cascavel','prea','serrana','trovao','manada'): save('tiro_'+k+'_abafado',eco(disparo(E,c,.25,True,1.1),.7,.30,2600),.62)
    save('tiro_longe',eco(filtl(disparo(1.,.8,.4),lp(900,1)),2.8,1.6,1500,.02),.9)
    def cauda(L,bat,corte):
        n=int(L*SR); x=np.zeros(n)
        for q,a in bat: y=filt(rng.normal(size=int(1.9*SR)),bp(60,corte,1)); y*=env(T(1.9),.05,3.0); soma(x,q*SR,y/np.abs(y).max()*a)
        return x*np.exp(-np.arange(n)/SR*.75)
    save('eco_mata',np.stack([cauda(3.6,[(.05,1.),(.22,.7),(.5,.5),(.95,.35),(1.5,.22)],1700) for _ in(0,1)]),.6); save('eco_campo',np.stack([cauda(4.6,[(.10,.7),(.62,.85),(1.25,.55),(2.1,.30)],1050) for _ in(0,1)]),.6)
    save('tiro_carcara',junta((0,bate(.22,[(118,22,1.),(236,34,.7),(470,50,.4)])),(0,filt(nz(.18),bp(500,5200))*np.exp(-T(.18)*30)*.7),(.02,filt(nz(.35),bp(1300,5200,1))*np.sin(np.pi*T(.35)/.35)**1.5*.22)),.6)
    for i in range(2): L=.34; save(f'zunido_{i+1}',junta((0,filt(nz(.012),bp(2000,14000))*np.exp(-T(.012)*300)*1.4),(.004,filt(nz(L),bp(1500,8000,1))*np.exp(-T(L)*13)*.5),(.004,chilro(L,[(0,2900-500*i),(1,1300)],.25))),.8)

if G('bate'):
    save('bate_terra',junta((0,bate(.12,[(130,34,1.2)])),(0,filt(nz(.22),bp(300,3600,1))*np.exp(-T(.22)*26)),(.05,estalos(.35,90,900,4200)*.22)),.75); save('bate_agua',junta((0,filt(nz(.6),bp(400,6500,1))*env(T(.6),.006,9)*1.1),(0,bate(.14,[(210,30,1.)])),*[(rng.uniform(.05,.5),chilro(.03,[(0,500),(1,1500)],.35)) for _ in range(14)]),.8)
    save('bate_madeira',junta((0,bate(.22,[(330,32,1.),(710,44,.8),(1480,70,.5)])),(0,filt(nz(.08),bp(900,8000))*np.exp(-T(.08)*70)),(.04,estalos(.25,50,1500,5200)*.2)),.85); save('bate_pedra',junta((0,filt(nz(.06),bp(1800,12000))*np.exp(-T(.06)*90)*1.2),(0,bate(.10,[(1900,60,.8),(3300,80,.6)])),(.01,chilro(.55,[(0,3600),(.3,2700),(1,1500)],.35,.3)*np.exp(-T(.55)*3)),(.08,estalos(.4,40,2000,6500)*.18)),.85)
    save('bate_metal',junta((0,bate(1.1,[(860,7,1.),(1730,9,.8),(2650,12,.6),(4120,16,.4)])),(0,filt(nz(.05),bp(1200,10000))*np.exp(-T(.05)*100))),.85)

# ------------------------------------------------------------------ vozes dos animais
def fora(x,t60=1.1,mix=.22,corte=2600): return eco(x,t60,mix,corte,.01)
def var(n,i,x,peak=.9): save(f'{n}_{i+1}',x,peak)
def ronco(L,taxa,f,am,sopro=.8,peso=.5):
    """rosnado: pulsos graves irregulares moldando ruído e corpo"""
    t=T(L); n=len(t); r=curva(t,taxa)*(1+.10*lento(n,9)+.06*lento(n,40)); ph=np.cumsum(r)/SR; p=ph%1.; pul=np.exp(-p*5.5)*(1-np.exp(-p*60)); H=res(f)
    x=filt(pul*(1+.35*lento(n,60)),H); x/=np.abs(x).max(); y=filt(rng.normal(size=n),H); y/=np.abs(y).max(); x=x*peso+y*(.25+1.1*pul)*sopro; x=np.tanh(x*1.6)*curva(t,am); return x
if G('bicho'):
    # cervo: bramido longo com o trato vocal alongando, seguido de roncos curtos
    def brama(L,f,alto=1.): 
        fm0=[(330,90,1.),(760,130,.9),(1250,180,.6),(1850,260,.35),(2600,350,.18)]; a=voz(L,[(0,f*.72),(.12,f*1.05),(.55,f*1.12),(.85,f*.95),(1,f*.62)],fm0,[(0,0),(.06,.7),(.25,1),(.75,.85),(1,0)],.42,.012,.30,.95,70,.25)
        b=voz(L,[(0,f*.72),(.12,f*1.05),(.55,f*1.12),(.85,f*.95),(1,f*.62)],[(210,70,1.),(520,100,.9),(930,150,.6),(1420,220,.35),(2100,300,.18)],[(0,0),(.06,.7),(.25,1),(.75,.85),(1,0)],.42,.012,.30,.95,70,.25); k=np.linspace(0,1,len(a))**.6; return (a*(1-k)+b*k)*alto
    for i in range(3): f=rng.uniform(112,138); var('b_cervo_chama',i,fora(junta((0,brama(rng.uniform(2.1,2.9),f)),*[(rng.uniform(2.9,3.1)+j*.62,brama(.42,f*.85,.7-.12*j)) for j in range(rng.integers(1,4))]),1.6,.30))
    for i in range(2): var('b_cervo_alerta',i,fora(voz(.34,[(0,250),(.25,330),(1,170)],[(560,120,1.),(1150,180,.8),(2100,300,.4)],[(0,0),(.08,1),(.4,.6),(1,0)],.4,.02,.4),.9))
    var('b_cervo_dor',0,fora(voz(.8,[(0,210),(.2,330),(1,150)],[(420,110,1.),(1020,170,.8),(1900,260,.4)],[(0,0),(.05,1),(.5,.7),(1,0)],.6,.03,.35),.9))
    # corça: latido rouco e pio
    for i in range(3): L=rng.uniform(.26,.36); k=rng.integers(1,4); var('b_corca_chama',i,fora(junta(*[(j*rng.uniform(.62,.75),voz(L,[(0,360),(.22,520),(1,270)],[(780,170,1.),(1500,260,.8),(2600,400,.35)],[(0,0),(.06,1),(.45,.7),(1,0)],.55,.03,.55)*(1-.14*j)) for j in range(k)]),1.2,.26))
    var('b_corca_alerta',0,fora(voz(.30,[(0,420),(.2,600),(1,300)],[(860,170,1.),(1650,260,.8),(2800,400,.4)],[(0,0),(.05,1),(.5,.6),(1,0)],.6,.03,.6),1.1)); var('b_corca_dor',0,fora(voz(.55,[(0,820),(.3,1150),(1,640)],[(1100,250,1.),(2300,400,.7),(3500,500,.3)],[(0,0),(.08,1),(.7,.8),(1,0)],.3,.03,.25),.9))
    # alce: macho rouco curto, fêmea gemendo comprido
    for i in range(3): L=rng.uniform(.55,.8); f=rng.uniform(88,104); var('b_alce_chama',i,fora(junta((0,voz(L,[(0,f*.8),(.3,f*1.25),(1,f*.7)],[(260,70,1.),(620,110,.75),(1050,180,.4),(2300,300,.12)],[(0,0),(.12,1),(.6,.8),(1,0)],.35,.015,.25,1.05,70)),(1.3,voz(L*.9,[(0,f*.8),(.3,f*1.2),(1,f*.7)],[(260,70,1.),(620,110,.75),(1050,180,.4)],[(0,0),(.12,1),(.6,.8),(1,0)],.35,.015,.25,1.05,70)*.8)),1.7,.3))
    var('b_alce_alerta',0,fora(ronco(.6,[(0,34),(1,22)],[(300,120,1.),(800,250,.6)],[(0,0),(.1,1),(.6,.7),(1,0)],1.),.9)); var('b_alce_ataca',0,fora(ronco(1.1,[(0,30),(.4,46),(1,24)],[(220,90,1.),(560,160,.8),(1300,300,.35)],[(0,0),(.12,1),(.7,.8),(1,0)],.9,.8),1.2)); var('b_alce_dor',0,fora(voz(1.1,[(0,120),(.25,190),(1,84)],[(300,80,1.),(700,130,.7),(1300,200,.35)],[(0,0),(.08,1),(.6,.7),(1,0)],.6,.02,.3),1.2))
    # suínos
    def grunhe(f,L,a=1.): return ronco(L,[(0,f*.9),(.3,f*1.2),(1,f*.7)],[(240,90,1.),(520,140,.9),(1080,260,.55),(2200,420,.22)],[(0,0),(.12,a),(.55,a*.75),(1,0)],.65,1.)
    guincho=lambda L,f: voz(L,[(0,f*.75),(.2,f*1.2),(.5,f),(.8,f*1.25),(1,f*.6)],[(1300,300,1.),(2500,450,.9),(3900,600,.5)],[(0,0),(.06,1),(.8,.85),(1,0)],.45,.03,.3,.8,30)
    for sp,g in (('javali',1.),('facochero',1.35)):
        for i in range(3): var(f'b_{sp}_chama',i,fora(junta(*[(j*rng.uniform(.26,.42),grunhe(rng.uniform(44,62)*g,rng.uniform(.16,.30),rng.uniform(.6,1))) for j in range(rng.integers(3,6))]),.8,.2))
        var(f'b_{sp}_alerta',0,fora(grunhe(70*g,.28),.8,.2)); var(f'b_{sp}_ataca',0,fora(junta((0,grunhe(58*g,.7)),(.35,guincho(.5,760*g)*.4),(.8,grunhe(66*g,.6))),.9,.2))
        for i in range(2): var(f'b_{sp}_dor',i,fora(guincho(rng.uniform(.6,1.),rng.uniform(820,1050)*g),.9,.22))
    # urso, felinos
    grave=[(150,60,1.),(390,110,.95),(820,190,.6),(1500,320,.3),(2600,500,.12)]
    for i in range(2): var('b_urso_chama',i,fora(junta((0,ronco(1.5,[(0,22),(.4,34),(1,18)],grave,[(0,0),(.2,.8),(.6,1),(1,0)],.8,.9)),(1.7,filt(nz(.5),bp(260,1900,1))*np.sin(np.pi*T(.5)/.5)**1.6/4)),1.2,.24))
    for i in range(2): L=1.9; a=voz(L,[(0,70),(.25,128),(.7,112),(1,60)],grave,[(0,0),(.12,.9),(.4,1),(.8,.7),(1,0)],.8,.03,.5,.8,80,.5); var('b_urso_ataca',i,fora(np.tanh(a*1.8)+ronco(L,[(0,28),(.4,44),(1,22)],grave,[(0,0),(.15,1),(.7,.8),(1,0)],.9)*.6,1.6,.3))
    var('b_urso_alerta',0,fora(junta(*[(j*.42,filt(nz(.3),bp(240,1700,1))*env(T(.3),.03,12)/3) for j in range(3)]),.9)); var('b_urso_dor',0,fora(voz(1.1,[(0,110),(.2,190),(1,80)],grave,[(0,0),(.08,1),(.6,.7),(1,0)],.8,.03,.4,.85,80,.4),1.2))
    leao=[(210,70,1.),(520,110,1.),(1050,220,.6),(1900,400,.28),(3000,600,.10)]
    def ruge(L,f,a=1.): x=voz(L,[(0,f*.62),(.25,f*1.08),(.6,f),(1,f*.55)],leao,[(0,0),(.16,.9),(.45,1),(.8,.6),(1,0)],.85,.03,.55,.75,90,.75); return np.tanh(x*2.)*a
    for i in range(2):
        f=rng.uniform(138,160); q=[(0,ruge(1.6,f,.8)),(1.9,ruge(1.9,f*1.12)),(4.0,ruge(1.7,f*1.05)),(5.9,ruge(1.2,f*.95,.9))]; u=7.3
        for j in range(6): q.append((u,ruge(.55,f*.72,.75-.09*j))); u+=.80+.04*j
        var('b_leao_chama',i,fora(junta(*q),2.4,.36,1900))
    for i in range(2): var('b_leao_ataca',i,fora(ruge(1.3,190)+ronco(1.3,[(0,36),(.4,58),(1,30)],leao,[(0,0),(.1,1),(.7,.8),(1,0)],.9)*.55,1.3,.28))
    var('b_leao_alerta',0,fora(ronco(1.7,[(0,24),(.5,32),(1,20)],leao,[(0,0),(.2,.7),(.6,1),(1,0)],.7),1.,.2)); var('b_leao_dor',0,fora(ruge(.8,210),1.2))
    serra=lambda L,f,s: ronco(L,[(0,f),(1,f*1.15)],[(330,140,1.),(760,220,.9),(1500,420,.5)] if s else [(480,180,1.),(1100,300,.7),(2300,500,.3)],[(0,0),(.25,1),(.7,.85),(1,0)],1.2,.8)
    for sp,f in (('leopardo',36),('onca',29)):
        for i in range(2):
            q=[]; u=0.
            for j in range(rng.integers(6,10)): c=np.sin(np.pi*min(1,(j+1.5)/7)); q+=[(u,serra(.30,f,1)*c),(u+.38,serra(.24,f*1.35,0)*.5*c)]; u+=.80 if sp=='leopardo' else .62
            var(f'b_{sp}_chama',i,fora(junta(*q),1.6,.3,2200))
        for i in range(2): x=voz(.95,[(0,150),(.2,260),(1,130)],leao,[(0,0),(.08,1),(.5,.8),(1,0)],.9,.04,.8,.6,70,.6); var(f'b_{sp}_ataca',i,fora(np.tanh(x*2.2)+ronco(.95,[(0,44),(1,34)],[(500,200,1.),(1400,350,.8),(2800,600,.4)],[(0,0),(.1,1),(.7,.7),(1,0)],1.2)*.7,1.1,.26))
        var(f'b_{sp}_alerta',0,fora(ronco(1.4,[(0,26),(1,30)],leao,[(0,0),(.3,.8),(.7,1),(1,0)],.8),.9,.2)); var(f'b_{sp}_dor',0,fora(voz(.6,[(0,300),(.2,420),(1,190)],[(700,200,1.),(1500,300,.8),(2700,500,.4)],[(0,0),(.05,1),(.5,.7),(1,0)],.8,.04,.6),1.))
    # canídeos
    for i in range(3): f=rng.uniform(360,430); L=rng.uniform(4.2,5.6); var('b_lobo_chama',i,fora(voz(L,[(0,f*.62),(.10,f*1.18),(.16,f*1.28),(.55,f*1.22),(.75,f*1.05),(1,f*.72)],[(520,160,1.),(950,220,.55),(1600,400,.2)],[(0,0),(.07,.8),(.3,1),(.75,.8),(1,0)],0,.004,.05,1.3,14),3.,.6,2600))
    dente=[(420,140,1.),(980,220,.9),(2100,420,.5)]
    var('b_lobo_ataca',0,fora(ronco(1.2,[(0,42),(.5,66),(1,48)],dente,[(0,0),(.15,1),(.8,.9),(1,0)],.9),.8)); var('b_lobo_alerta',0,fora(junta(*[(j*.5,voz(.18,[(0,330),(.3,480),(1,260)],dente,[(0,0),(.08,1),(.5,.6),(1,0)],.5,.03,.6)) for j in range(2)]),1.))
    for i in range(2): var('b_lobo_dor',i,fora(voz(.42,[(0,900),(.2,1400),(1,700)],[(1100,300,1.),(2400,500,.6)],[(0,0),(.05,1),(.5,.7),(1,0)],.1,.02,.12,1.2,14),.9))
    for i in range(3): var('b_raposa_chama',i,fora(junta(*[(j*.33,voz(.15,[(0,520),(.3,820+60*i),(1,430)],[(900,220,1.),(1900,350,.8),(3000,500,.35)],[(0,0),(.1,1),(.5,.6),(1,0)],.5,.03,.5)*(.8+.07*j)) for j in range(3+i%2)]),1.3,.28))
    var('b_raposa_alerta',0,fora(voz(.9,[(0,640),(.3,980),(.8,900),(1,520)],[(1100,250,1.),(2300,400,.8),(3700,600,.4)],[(0,0),(.12,1),(.75,.9),(1,0)],.8,.04,.5),1.2)); var('b_raposa_dor',0,fora(voz(.5,[(0,900),(.2,1500),(1,760)],[(1300,300,1.),(2600,500,.6)],[(0,0),(.05,1),(.6,.7),(1,0)],.2,.03,.2,1.1,14),.9)); var('b_raposa_ataca',0,fora(ronco(.8,[(0,60),(1,80)],[(700,200,1.),(1700,350,.8)],[(0,0),(.1,1),(.8,.8),(1,0)],1.),.7))
    # bovinos
    for sp,f,nz_ in (('bufalo',92,.45),('agua',118,.25)):
        for i in range(3): L=rng.uniform(1.3,2.2); f2=f*rng.uniform(.92,1.08); var(f'b_{sp}_chama',i,fora(voz(L,[(0,f2*.8),(.2,f2*1.06),(.7,f2*1.12),(1,f2*.75)],[(230,60,1.),(560,110,.7),(980,170,.45),(2350,350,.14)],[(0,0),(.15,.9),(.6,1),(1,0)],nz_*.6,.010,nz_*.5,1.05,80),1.5,.28))
        sop=lambda: filt(nz(.42),res([(420,160,1.),(900,300,.7),(2300,700,.35)]))*env(T(.42),.025,9)
        var(f'b_{sp}_alerta',0,fora(junta((0,sop()),(.55,sop()*.7)),.8,.2)); var(f'b_{sp}_ataca',0,fora(ronco(1.3,[(0,26),(.4,40),(1,24)],[(210,80,1.),(520,140,.9),(1100,280,.4)],[(0,0),(.12,1),(.8,.8),(1,0)],.8)+np.pad(sop()/3,(0,int(1.3*SR)-int(.42*SR))),1.2)); var(f'b_{sp}_dor',0,fora(voz(1.5,[(0,f),(.2,f*1.7),(.7,f*1.4),(1,f*.8)],[(280,80,1.),(680,130,.8),(1200,200,.5)],[(0,0),(.08,1),(.7,.8),(1,0)],.6,.02,.35),1.4))
    # antílopes
    for i in range(2): var('b_impala_chama',i,fora(junta(*[(j*.45,ronco(.32,[(0,60),(1,46)],[(420,120,1.),(980,200,.8),(1900,350,.4)],[(0,0),(.15,1),(.7,.7),(1,0)],.9)*(1-.08*j)) for j in range(4)],(1.95,filt(nz(.35),bp(1100,5200,1))*env(T(.35),.02,10)/3)),1.1,.24))
    for i in range(2): var('b_impala_alerta',i,fora(junta((0,filt(nz(.24),res([(1500,500,1.),(3100,800,.7)]))*env(T(.24),.012,16)*2.2),(.03,voz(.16,[(0,520),(1,380)],[(1200,300,1.),(2600,500,.6)],[(0,0),(.1,1),(1,0)],.4,.03,.6)*.5)),.9,.2))
    var('b_impala_dor',0,fora(voz(.6,[(0,480),(.2,700),(1,360)],[(900,220,1.),(1900,350,.7)],[(0,0),(.06,1),(.6,.7),(1,0)],.5,.03,.3),.9))
    for i in range(2): var('b_cudo_chama',i,fora(voz(.7+.2*i,[(0,92),(.3,120),(1,78)],[(260,80,1.),(640,130,.8),(1200,220,.4)],[(0,0),(.15,1),(.6,.8),(1,0)],.5,.02,.35),1.3,.26))
    for i in range(2): x=voz(.30,[(0,190),(.18,340),(1,150)],[(520,130,1.),(1100,200,.9),(2000,350,.5)],[(0,0),(.05,1),(.4,.7),(1,0)],.6,.03,.6,.8); var('b_cudo_alerta',i,fora(np.tanh(x*2),1.5,.34))
    var('b_cudo_dor',0,fora(voz(.9,[(0,170),(.2,270),(1,120)],[(480,120,1.),(1050,200,.8)],[(0,0),(.06,1),(.6,.7),(1,0)],.6,.03,.4),1.1))
    for i in range(2): var('b_pantaneiro_chama',i,fora(voz(.55+.2*i,[(0,230),(.25,300),(1,180)],[(480,120,1.),(1120,190,.8),(2000,300,.35)],[(0,0),(.1,1),(.6,.8),(1,0)],.4,.02,.3),1.2,.26))
    var('b_pantaneiro_alerta',0,fora(junta((0,filt(nz(.30),res([(2100,420,1.),(3500,700,.5)]))*env(T(.30),.015,13)*2),(0,chilro(.26,[(0,2300),(.3,2700),(1,2000)],.4))),1.1,.24)); var('b_pantaneiro_dor',0,fora(voz(.8,[(0,300),(.2,470),(1,210)],[(600,150,1.),(1300,230,.8),(2300,350,.4)],[(0,0),(.06,1),(.6,.7),(1,0)],.6,.03,.4),1.))
    # capivara: assobio e pigarro; o alarme é um latido seco
    for i in range(3): var('b_capivara_chama',i,fora(junta(*[(j*.13+rng.uniform(0,.03),chilro(.09,[(0,1250),(.5,1650+80*i),(1,1350)],rng.uniform(.4,.8),.25)) for j in range(5)],*[(.8+j*.055,bate(.05,[(420,70,.6),(980,110,.4)])*rng.uniform(.5,1)) for j in range(9)]),.8,.2))
    for i in range(2): var('b_capivara_alerta',i,fora(voz(.17,[(0,260),(.2,430),(1,190)],[(620,160,1.),(1350,250,.9),(2500,420,.5)],[(0,0),(.05,1),(.4,.6),(1,0)],.6,.03,.7,.8),1.,.26))
    var('b_capivara_dor',0,fora(voz(.5,[(0,900),(.25,1350),(1,760)],[(1300,300,1.),(2500,450,.7)],[(0,0),(.08,1),(.7,.8),(1,0)],.4,.03,.3),.9))
    # lebre, jacaré e hiena
    for i in range(2): var('b_lebre_dor',i,fora(junta(*[(j*.30,voz(.24,[(0,900),(.3,1450),(1,1050)],[(1500,350,1.),(3000,600,.8)],[(0,0),(.1,1),(.7,.8),(1,0)],.45,.03,.3,.9,20)) for j in range(3)]),.9)); 
    var('b_lebre_chama',0,fora(junta(*[(j*.22,bate(.05,[(1300,90,.6),(2400,130,.4)])) for j in range(4)]),.5,.15),.5); var('b_lebre_alerta',0,fora(junta(*[(j*.16,bate(.09,[(82,40,1.),(150,55,.6)])) for j in range(2)]),.5,.15),.7)
    pap=[(62,26,1.),(135,45,1.),(290,90,.6),(620,200,.3)]
    for i in range(2): L=2.4+.4*i; var('b_jacare_chama',i,fora(ronco(L,[(0,20),(.4,30),(1,17)],pap,[(0,0),(.2,.8),(.5,1),(.8,.7),(1,0)],.5,1.3)+voz(L,[(0,46),(.5,66),(1,40)],pap,[(0,0),(.2,.8),(.5,1),(1,0)],.6,.03,.1,.8,40)*.6,1.8,.3,1500))
    silva=lambda L: filt(nz(L),res([(900,500,.7),(2600,1200,1.),(5200,2000,.6)]))*env(T(L),.12,2.4)/2
    var('b_jacare_alerta',0,fora(silva(1.2),.8,.2)); var('b_jacare_ataca',0,fora(junta((0,ronco(.9,[(0,34),(1,24)],pap+[(1300,400,.3)],[(0,0),(.1,1),(.7,.7),(1,0)],.9)),(.05,silva(.8)*.6),(.62,bate(.12,[(260,40,1.),(700,60,.8),(1500,90,.5)])*1.4)),1.,.24)); var('b_jacare_dor',0,fora(ronco(.7,[(0,40),(1,26)],pap,[(0,0),(.08,1),(.6,.7),(1,0)],1.),1.))
    for i in range(2): var('hiena',i,fora(junta(*[(j*1.7,voz(1.25,[(0,230),(.35,290),(.75,620+60*j),(1,520)],[(520,160,1.),(1100,240,.7),(1900,350,.3)],[(0,0),(.15,.7),(.7,1),(1,0)],.15,.012,.12,1.1,24)*(.7+.1*j)) for j in range(3)]),3.,.55,2200),.8)
    # chamarizes: o caçador imita o bicho
    save('ch_bramido',eco(junta((0,brama(1.9,150)*.9),(2.2,brama(.5,130)*.6)),.7,.18),.6); save('ch_pio',eco(junta(*[(j*.45,chilro(.20,[(0,3300),(.4,3900),(1,2900)],.8,.2)+np.pad(filt(nz(.18),bp(2500,8000))*.05,(0,int(.20*SR)-int(.18*SR)))) for j in range(4)]),.6,.15),.45); save('ch_grunhido',eco(junta(*[(j*.33,grunhe(60,.22)) for j in range(5)]),.6,.15),.6); save('ch_presa',eco(junta(*[(j*.34,voz(.27,[(0,850),(.3,1350),(1,980)],[(1400,350,1.),(2900,600,.8)],[(0,0),(.1,1),(.7,.8),(1,0)],.4,.03,.3,.9,20)*(1-.08*j)) for j in range(6)]),.6,.15),.5)

# ------------------------------------------------------------------ aves e bichos do fundo
if G('ave'):
    for i in range(4):
        q=[]; u=0.
        for f in range(rng.integers(3,5)):
            m=rng.integers(0,4); b=rng.uniform(2200,3600)
            if m==0: q+=[(u+j*.13,chilro(.10,[(0,b),(.5,b*1.25),(1,b*.9)],.8)) for j in range(3)]; u+=.55
            elif m==1: q.append((u,chilro(.45,[(0,b*.9),(.3,b*1.15),(.6,b*.95),(1,b*1.3)],.9))); u+=.62
            elif m==2: q+=[(u+j*.055,chilro(.05,[(0,b*1.4),(1,b*1.1)],.6)) for j in range(8)]; u+=.6
            else: q+=[(u,chilro(.28,[(0,b*1.1),(1,b*.75)],.9)),(u+.32,chilro(.22,[(0,b*.8),(1,b*1.05)],.8))]; u+=.7
            u+=rng.uniform(.08,.3)
        var('ave_canto',i,fora(junta(*q),1.6,.35,5000),.6)
    for i in range(3): b=rng.uniform(3400,4800); m=rng.integers(12,24); var('ave_trinado',i,fora(junta(*[(j*.052,chilro(.046,[(0,b*1.12),(1,b*.9)],np.sin(np.pi*(j+1)/(m+1))**.5)) for j in range(m)]),1.5,.3,5500),.5)
    for i in range(2): k=rng.integers(3,6); var('ave_cuco',i,fora(junta(*[(j*1.15+u,chilro(.24,[(0,f),(.2,f*1.02),(1,f*.98)],a,.10,.4)) for j in range(k) for u,f,a in((0,668,1.),(.36,532,.9))]),2.4,.5,2500),.6)
    for i in range(3): var('ave_corvo',i,fora(junta(*[(j*.55,voz(.34,[(0,430),(.3,560),(1,420)],[(1150,240,1.),(1900,320,.9),(3100,500,.4)],[(0,0),(.12,1),(.7,.8),(1,0)],.85,.03,.5,.7,30)) for j in range(rng.integers(2,5))]),1.8,.35,3500),.6)
    for i in range(2): m=16+3*i; var('ave_picapau',i,fora(junta(*[(j*(.048+.0006*j),bate(.05,[(780,70,1.),(1430,100,.6),(2600,150,.3)])*(1-.035*j)) for j in range(m)]),2.,.5,3500),.6)
    for i in range(2): f=rng.uniform(330,380); H=lambda L,a,c=1.: chilro(L,[(0,f*.93*c),(.3,f*c),(1,f*.95*c)],a,.18,.7); var('ave_coruja',i,fora(junta((0,H(.7,.8)),(2.1,H(.10,.4)),(2.28,H(.14,.5)),(2.50,H(1.1,1.,1.04)*(1+.35*np.sin(TAU*7*T(1.1))))),2.6,.5,2200),.6)
    for i in range(2): var('ave_arara',i,fora(junta(*[(j*.52+rng.uniform(0,.06),voz(.40,[(0,560),(.3,760),(1,500)],[(1300,260,1.),(2300,380,.95),(3700,600,.55)],[(0,0),(.1,1),(.75,.8),(1,0)],.95,.05,.6,.5,30)) for j in range(3+i)]),1.7,.32,4500),.6)
    for i in range(2): var('ave_aracua',i,fora(junta(*[(j*.21,voz(.16,[(0,[620,700,540][j%3]),(1,[560,640,480][j%3])],[(1100,240,1.),(2100,380,.8),(3300,500,.35)],[(0,0),(.12,1),(.7,.8),(1,0)],.7,.04,.4,.6,26)*(.6+.4*(j%3==1))) for j in range(15)]),1.7,.34,4000),.55)
    for i in range(2): b=rng.uniform(.95,1.05); var('ave_bemtevi',i,fora(junta((0,chilro(.22,[(0,2700*b),(.6,3700*b),(1,3500*b)],.8,.35)),(.28,chilro(.13,[(0,2900*b),(1,3000*b)],.6,.35)),(.44,chilro(.34,[(0,3900*b),(.3,3700*b),(1,2700*b)],1.,.35))),1.4,.3,5500),.55)
    for i in range(2): var('sapo_boi',i,fora(junta(*[(j*.95,voz(.62,[(0,88),(.3,104),(1,92)],[(230,60,1.),(420,90,.6),(1250,200,.25)],[(0,0),(.2,1),(.7,.9),(1,0)],.3,.01,.06,1.1,40)) for j in range(2+i)]),1.6,.3,1800),.6)
    for i in range(3): f=rng.uniform(440,520); var('ave_rola',i,fora(junta(*[(k*1.35+u,chilro(L,[(0,f*c*.94),(.35,f*c*1.05),(1,f*c*.95)],a,.10,.8)*(1+.25*np.sin(TAU*26*T(L)))) for k in range(3) for u,L,c,a in((0,.16,.95,.6),(.22,.34,1.08,1.),(.64,.26,.95,.8))]),1.8,.35,2500),.5)
    for i in range(2): var('ave_galinha',i,fora(junta(*[(j*.23,voz(.13,[(0,900),(1,700)],[(1500,280,1.),(2700,420,.9),(4100,600,.4)],[(0,0),(.08,1),(.6,.6),(1,0)],.85,.05,.6,.5,24)*rng.uniform(.6,1)) for j in range(9)]),1.3,.28,4500),.5)
    for i in range(2): var('ave_aguia',i,fora(junta(*[(u,chilro(L,[(0,2100*c),(.25,2550*c),(1,1500*c)],a,.30)) for u,L,c,a in((0,.55,1.,1.),(.70,.40,.92,.9),(1.20,.34,.86,.8),(1.62,.30,.80,.7),(2.0,.28,.76,.6))]),2.6,.5,4500),.55)
    for i in range(2): L=5.; t=T(L); x=np.sin(TAU*(1180+60*i)*t)*np.clip(np.sin(TAU*(31+3*i)*t),0,1)**1.4*np.sin(np.pi*t/L)**.4; var('ave_noite',i,fora(x,1.4,.25,3000),.4)

# ------------------------------------------------------------------ fundos (estéreo, laço perfeito: tudo é somado em círculo)
def est(f): return np.stack([f(),f()])
def circ(n,hz): x=filt(rng.normal(size=n),lp(hz,4)); return x/np.abs(x).max()
def poe(x,i,y,p):
    """soma em laço com posição p (-1 esquerda, 1 direita) e um tiquinho de atraso entre os ouvidos"""
    a=np.cos((p+1)*np.pi/4); b=np.sin((p+1)*np.pi/4); d=int(24*p); somaL(x[0],i+max(d,0),y*a); somaL(x[1],i+max(-d,0),y*b)
def inseto(n,f,puls,am,fase=0.,duty=2.): t=np.arange(n)/SR; Lx=n/SR; k=lambda q: round(q*Lx)/Lx; return np.sin(TAU*k(f)*t)*np.clip(np.sin(TAU*k(puls)*t+fase),0,1)**duty*(am(t/Lx) if callable(am) else am)
def grilo(x,f,cri,rep,a,p):
    """estrilar em rajadas: cri pulsos por canto, um canto a cada rep segundos"""
    n=x.shape[1]; m=max(1,int(n/SR/rep)); pp=n/m
    for i in range(m):
        if rng.random()<.12: continue
        g=a*rng.uniform(.75,1.)
        for j in range(cri): y=np.sin(TAU*f*(1+.004*j)*T(.018))*np.sin(np.pi*T(.018)/.018)**.7*g; poe(x,i*pp+j*.027*SR,y,p)
def cigarra(x,f,b,ciclo,a,p):
    n=x.shape[1]; Lx=n/SR; k=max(1,round(Lx/ciclo)); t=np.arange(n)/n; e=np.clip(np.sin(TAU*k*t+rng.uniform(0,6)),0,1)**1.4; r=filt(rng.normal(size=n),res([(f,b,1.),(f*1.5,b*1.4,.4)])); r/=np.abs(r).max(); r*=.55+.45*np.sin(TAU*round(140*Lx)/Lx*np.arange(n)/SR); y=r*e*a; q=np.cos((p+1)*np.pi/4),np.sin((p+1)*np.pi/4); x[0]+=y*q[0]; x[1]+=y*q[1]
def pio_longe(x,qtd,lo,hi,a):
    for _ in range(qtd):
        b=rng.uniform(lo,hi); i=rng.uniform(0,x.shape[1]); p=rng.uniform(-1,1); r=rng.integers(1,6); L=rng.uniform(.06,.2); g=rng.uniform(.08,.18); c=rng.uniform(.75,1.3); y=filt(np.concatenate([chilro(L,[(0,b),(.5,b*(1+c)/2),(1,b*c)],a*rng.uniform(.3,1.)),np.zeros(2000)]),lp(rng.uniform(3000,7000),1))
        for j in range(r): poe(x,i+j*(L+g)*SR,y,p); poe(x,i+j*(L+g)*SR+.19*SR,y*.25,-p)
if G('fundo'):
    N=int(36*SR); ar=lambda lo,hi,g: est(lambda: filt(rng.normal(size=N),bp(lo,hi,1)))*g
    x=ar(120,1100,.035)*(1+.35*circ(N,.3)); pio_longe(x,46,2100,5200,.10)
    for f,p in((4300,-.6),(5200,.5)): x+=np.stack([inseto(N,f,11,.010)*(1-p)/2,inseto(N,f,11,.010)*(1+p)/2])
    poe(x,9.*SR,filt(np.concatenate([chilro(.24,[(0,668),(1,655)],.10),np.zeros(int(.12*SR)),chilro(.24,[(0,532),(1,522)],.09)]),lp(1200,1)),.7); save('mata_dia',x,.5,True)
    x=ar(90,700,.030)*(1+.3*circ(N,.25)); 
    for f,c,r,a,p in((4050,3,.62,.055,-.7),(4420,3,.71,.045,.6),(3650,4,.95,.040,.1),(4800,2,.50,.028,-.2)): grilo(x,f,c,r,a,p)
    f=345; poe(x,12*SR,filt(eco(np.concatenate([chilro(.5,[(0,f*.93),(.3,f),(1,f*.95)],.10,.15),np.zeros(int(.9*SR)),chilro(.8,[(0,f*.95),(.3,f*1.03),(1,f*.95)],.11,.15)]),2.2,.5,1500),lp(900,1)),-.5); save('mata_noite',x,.42,True)
    x=ar(150,1300,.030)*(1+.3*circ(N,.3)); cigarra(x,5200,500,9.,.10,-.5); cigarra(x,6100,600,12.,.07,.6); pio_longe(x,34,1500,4200,.09)
    for _ in range(9): b=rng.uniform(.95,1.05); i=rng.uniform(0,N); p=rng.uniform(-1,1); poe(x,i,filt(junta((0,chilro(.22,[(0,2700*b),(1,3500*b)],.05)),(.28,chilro(.13,[(0,2950*b),(1,3000*b)],.04)),(.44,chilro(.34,[(0,3900*b),(1,2700*b)],.06))),lp(4200,1)),p)
    save('brejo_dia',x,.5,True)
    x=ar(100,800,.022)
    for f,c,r,a,p in((3900,4,.55,.030,.7),(4600,3,.80,.028,-.6)): grilo(x,f,c,r,a,p)
    for k in range(9):      # pererecas em coro
        f=rng.uniform(1400,2900); per=rng.uniform(.34,.9); m=int(36/per); p=rng.uniform(-1,1); a=rng.uniform(.02,.06); fr=rng.uniform(0,TAU)
        for i in range(m):
            if np.sin(TAU*i/m*3+fr)<-.25: continue
            y=chilro(.055,[(0,f*.92),(.5,f),(1,f*.97)],a*rng.uniform(.7,1.),.2,.5); poe(x,(i+rng.uniform(-.04,.04))*N/m,y,p)
    for k in range(4):      # sapos graves
        f=rng.uniform(210,420); per=rng.uniform(1.1,2.4); m=int(36/per); p=rng.uniform(-1,1)
        for i in range(m): y=voz(.20,[(0,f*.9),(.4,f),(1,f*.9)],[(f*2,160,1.),(f*4.2,300,.6)],[(0,0),(.2,1),(.7,.8),(1,0)],.6,.02,.1,1.,16)*.07; poe(x,(i+rng.uniform(-.06,.06))*N/m,y,p)
    save('brejo_noite',x,.46,True)
    x=ar(160,1500,.036)*(1+.45*circ(N,.35)); cigarra(x,4700,420,11.,.055,.4); cigarra(x,5600,500,14.,.045,-.6); pio_longe(x,24,1700,3900,.07)
    for _ in range(7):
        f=rng.uniform(450,510); p=rng.uniform(-1,1); i=rng.uniform(0,N)
        for u,L,c,a in((0,.16,.95,.035),(.22,.34,1.08,.05),(.64,.26,.95,.04)): poe(x,i+u*SR,filt(chilro(L,[(0,f*c*.94),(.35,f*c*1.05),(1,f*c*.95)],a),lp(1200,1)),p)
    save('campo_dia',x,.48,True)
    x=ar(100,700,.024)*(1+.35*circ(N,.3))
    for f,c,r,a,p in((3300,5,.48,.045,-.6),(3900,4,.66,.040,.6),(4500,3,.58,.030,0.),(2900,7,1.4,.032,.3)): grilo(x,f,c,r,a,p)
    x+=np.stack([inseto(N,6100,47,.010,0,1.),inseto(N,6100,47,.013,.4,1.)]); save('campo_noite',x,.42,True)

if G('tempo'):
    N=int(24*SR); raj=lambda: (1+.55*circ(N,.22)+.25*circ(N,.8))
    a=raj(); x=est(lambda: filt(rng.normal(size=N),bp(90,620,1)))*a+est(lambda: filt(rng.normal(size=N),bp(500,1900,1)))*.22*np.clip(a-.5,0,None)**1.6; save('vento_campo',x,.62,True)
    a=raj(); x=est(lambda: filt(rng.normal(size=N),bp(1100,6800,1)))*np.clip(a-.35,0.03,None)**1.7+est(lambda: filt(rng.normal(size=N),bp(120,700,1)))*.45*a; save('vento_folhas',x,.60,True)
    def gotas(x,taxa,lo,hi,a,dur=(.004,.014)):
        m=int(taxa*N/SR); I=rng.integers(0,N,m); 
        for i in I:
            L=int(rng.uniform(*dur)*SR); q=np.arange(L)/SR; f=rng.uniform(lo,hi); y=np.sin(TAU*f*q*(1+q*18))*np.exp(-q*rng.uniform(260,900))*min(rng.exponential(1.),4.)*a; poe(x,i,y,rng.uniform(-1,1))
        return x
    N=int(14*SR); x=est(lambda: filt(rng.normal(size=N),bp(1800,9500,1)))*.10; gotas(x,420,900,5200,.16); save('chuva_leve',x,.55,True)
    x=est(lambda: filt(rng.normal(size=N),bp(500,9000,1)))*.42*(1+.10*circ(N,.5))+est(lambda: filt(rng.normal(size=N),bp(120,600,1)))*.35; gotas(x,900,700,4200,.22); save('chuva_forte',x,.7,True)
    x=est(lambda: filt(rng.normal(size=N),res([(420,200,1.),(900,350,.6),(2100,900,.35)])))*.22; gotas(x,520,320,1500,.42,(.010,.030)); save('chuva_telhado',x,.65,True)
    x=est(lambda: filt(rng.normal(size=N),bp(180,2600,1)))*(1+.18*circ(N,1.2))+est(lambda: filt(rng.normal(size=N),bp(1500,7000,1)))*.30*(1+.3*circ(N,2.))
    for _ in range(620): L=rng.uniform(.012,.05); f=rng.uniform(380,1500); poe(x,rng.uniform(0,N),chilro(L,[(0,f),(1,f*rng.uniform(1.3,2.2))],rng.uniform(.1,.6),.05),rng.uniform(-1,1))
    save('rio',x,.6,True)
    N=int(42*SR); t=np.arange(N)/N; x=est(lambda: filt(rng.normal(size=N),bp(60,420,1)))*.55
    for k in range(6):      # cada onda: sobe grave, quebra e escorre chiando
        c=(k+rng.uniform(-.12,.12))/6; q=((t-c+.5)%1.-.5)*42; g=rng.uniform(.75,1.15); q1=np.exp(-np.where(q<0,(q/1.7)**2,(q/1.1)**2)); q2=np.where(q>0,1-np.exp(-q*3.5),0)*np.exp(-np.maximum(q,0)*.62); p=rng.uniform(-.35,.35)
        x+=np.stack([(filt(rng.normal(size=N),bp(110,1300,1))*q1*1.5+filt(rng.normal(size=N),bp(900,7500,1))*q2*.85)*g*(1-s*p) for s in(1,-1)])
    save('mar',x,.68,True)
    # trovões: estalo rasgado e rolar grave com várias chegadas
    def trov(L,perto):
        n=int(L*SR); t=np.arange(n)/SR; x=np.zeros((2,n))
        for c in(0,1):
            y=np.zeros(n)
            for i in range(26 if perto else 18): u=rng.uniform(0,L*.55)**(1.3 if perto else 1.); m=int(rng.uniform(.5,1.7)*SR); z=filt(rng.normal(size=m),bp(24,rng.uniform(90,240)*(1.5 if perto else .8),1)); z*=env(np.arange(m)/SR,.05,3.2); soma(y,u*SR,z/np.abs(z).max()*rng.uniform(.3,1.)*np.exp(-u*.33))
            if perto: k=estalos(.7,420,300,3800,.010); y+=np.pad(k/np.abs(k).max()*env(T(.7),.004,6.),(0,n-len(k)))*1.4; y+=filt(rng.normal(size=n),bp(90,2600,1))*np.exp(-t*4.2)*.9
            x[c]=y
        return np.tanh(x/np.abs(x).max()*1.7)*np.minimum(1,(L-t)*1.2)
    for i in range(3): save(f'trovao_perto_{i+1}',trov(7.,True),.95); save(f'trovao_longe_{i+1}',trov(9.,False),.8)

if G('motor'):
    def motor(nome,cil,refs,corpo,rugo,esc):
        for tag,rpm in refs:
            cyc=rpm/120.; per=int(round(SR/cyc)); nc=max(12,int(2.6*cyc)); n=per*nc; x=np.zeros(n); amp=1+rng.normal(0,rugo,cil); jit=rng.normal(0,.05*rugo,cil)
            for c in range(nc):
                for k in range(cil):
                    p=(c+(k+jit[k])/cil)*per; a=amp[k]*(1+rng.normal(0,.05)); w=min(per/cil*.22,.0042*SR); L=int(w*9); q=np.arange(L); y=a*(np.exp(-((q-w)/(w*.42))**2)-.5*np.exp(-((q-w*2.4)/(w*.8))**2)+.18*np.exp(-((q-w*4.4)/(w*1.2))**2)); np.add.at(x,(int(p)+q)%n,y)
            e=np.abs(filt(x,lp(700,1))); e/=e.max(); r=filt(rng.normal(size=n),bp(260,5200)); r/=np.abs(r).max(); mec=np.sin(TAU*round(rpm/60*8.*n/SR)/n*np.arange(n))*.035+np.sin(TAU*round(rpm/60*19.*n/SR)/n*np.arange(n))*.018
            y=x/np.abs(x).max()+r*e*.55; y=filt(y,lambda f: res(corpo)(f)+esc/(1+(f/2400)**2)+.02); y=np.tanh(y/np.abs(y).max()*2.0)+mec+r*.03; save(f'motor_{nome}_{tag}',y,.8,True)
    motor('quad',1,(('baixo',1300),('medio',3778),('alto',6315)),[(92,40,1.5),(185,60,1.),(410,120,.7),(980,300,.4),(2100,700,.22)],.05,.18)
    motor('jipe',4,(('baixo',800),('medio',2396),('alto',4030)),[(70,30,1.4),(140,45,1.2),(300,90,.7),(720,220,.4),(1700,600,.2)],.10,.14)
    n=int(4.*SR); x=filt(rng.normal(size=n),bp(70,900,1))/2.+filt(rng.normal(size=n),bp(900,4200,1))*.22; g=np.zeros(n)
    for i in rng.integers(0,n,900): L=int(rng.uniform(.002,.012)*SR); q=np.arange(L); somaL(g,i,rng.exponential(1.)*np.exp(-q/L*5)*np.sin(TAU*rng.uniform(500,3400)*q/SR))
    save('pneu_terra',x+g*.35,.65,True)

# ------------------------------------------------------------------ música: peças originais curtas, instrumentos sintetizados
@njit(cache=True)
def _corda(b,n,g,s,br):
    m=len(b); y=np.zeros(n); d=b.copy(); i=0; a=0.
    for k in range(n):
        v=d[i]; y[k]=v; a=(1-br)*v+br*a; d[i]=g*(s*a+(1-s)*d[(i+1)%m]); i=(i+1)%m
    return y
def corda(f,L,v=1.,br=.35,dec=1.,pos=.22,aco=False):
    """corda dedilhada (Karplus-Strong) com ponto de ataque e caixa do violão"""
    os_=4; sr=SR*os_; q=br*.5; n=int(L*sr); per=sr/f-q/(1-q); m=max(8,int(per)); j=9 if not aco else 4; b=rng.uniform(-1,1,m); b=np.convolve(np.r_[b,b,b],np.ones(j)/j,'same')[m:2*m]; w=max(1,int(m*pos)); b=b-np.roll(b,w); b-=b.mean(); g=.5**(1/(f*(1.9*dec*(220/f)**.35))); y=_corda(b,n,g,np.clip(1-(per-m),.2,.8),q); y=y[::os_]
    t=np.arange(len(y))/SR; y*=np.minimum(1,t*700)*np.minimum(1,(L-t)*12); caixa=res([(105,45,.8),(205,60,.6),(420,160,.35),(1200,900,.35),(3200,2600,.35 if not aco else .6)]); y=filt(np.r_[y,np.zeros(512)],lambda q: caixa(q)+.25)[:len(y)]; return y/np.abs(y).max()*v
def cordas_arco(f,L,v=1.,at=.9,sol=1.4,brilho=1500):
    t=T(L+sol); x=np.zeros((2,len(t)))
    for k in range(6):
        d=1+rng.normal(0,.0022); vb=1+.0032*np.sin(TAU*rng.uniform(4.6,5.8)*t+rng.uniform(0,6))*np.clip(t-.4,0,1); ph=TAU*np.cumsum(f*d*vb)/SR+rng.uniform(0,6); y=sum(np.sin(h*ph+rng.uniform(0,6))/h**1.15/(1+(f*h/brilho)**2) for h in range(1,15) if f*h<9000); p=(k-2.5)/3.2; x[0]+=y*np.cos((p+1)*np.pi/4); x[1]+=y*np.sin((p+1)*np.pi/4)
    e=np.minimum(1,t/at)**1.3*np.minimum(1,np.maximum(0,(L+sol-t)/sol))**1.5; x*=e; return x/np.abs(x).max()*v
def flauta(f,L,v=1.,at=.07,vib=.006,ar=.10):
    t=T(L); fr=f*(1+vib*np.sin(TAU*5.1*t)*np.clip((t-.25)*2.5,0,1))*(1-.022*np.exp(-t*26)); ph=TAU*np.cumsum(fr)/SR; y=np.sin(ph)+.32*np.sin(2*ph+.4)+.14*np.sin(3*ph)+.05*np.sin(4*ph); r=filt(rng.normal(size=len(t)),res([(f,f*.10,1.),(f*2,f*.2,.5),(3200,2000,.10)])); r/=np.abs(r).max(); e=np.minimum(1,t/at)*np.minimum(1,(L-t)/.12); return (y/1.4+r*ar*(1+2*np.exp(-t*16)))*e*(1+.08*np.sin(TAU*5.1*t+1)*np.clip(t-.3,0,1))*v
def kalimba(f,v=1.,L=2.4): return bate(L,[(f,2.0,1.),(f*2.76,9,.26),(f*5.4,26,.18),(f*1.003,2.3,.4)],.0015)*v+np.pad(filt(nz(.03),bp(700,5000))*np.exp(-T(.03)*150)*.05,(0,int(L*SR)-int(.03*SR)))*v
def piano(f,v=1.,L=4.):
    t=T(L); B=.00035*(f/220)**1.2; y=np.zeros(len(t))
    for d in(-.0006,.0007): 
        for h in range(1,13):
            fh=f*(1+d)*h*np.sqrt(1+B*h*h)
            if fh<9500: y+=np.sin(TAU*fh*t+rng.uniform(0,1))*np.exp(-t*(.9+.35*h)*(f/260)**.5)/h**(1.25+.5*(1-v))
    return (y*np.minimum(1,t/.004)+np.pad(filt(nz(.05),bp(150,1800))*np.exp(-T(.05)*80)*.12,(0,len(t)-int(.05*SR))))*np.minimum(1,(L-t)*3)*v*.5
def tambor(f,v=1.,L=.9): t=T(L); return (np.sin(TAU*np.cumsum(f*(1+.55*np.exp(-t*32)))/SR)*np.exp(-t*7.5)+filt(rng.normal(size=len(t)),bp(180,1600,1))/3*np.exp(-t*48)*.5)*v
def sala(x,t60,mix,corte=4200):
    """reverberação de sala, um pouco cruzada entre os lados"""
    n=x.shape[1]; pre=np.zeros(int(.018*SR)); q=[]
    for c in(0,1): w=np.r_[pre,.65*x[c]+.35*x[1-c]]; y=eco(w,t60,1.,corte); y[:len(w)]-=w; q.append(y*mix)
    o=np.stack(q); o[:,:n]+=x; return o
class Faixa:
    def __init__(s,L): s.x=np.zeros((2,int(L*SR)))
    def poe(s,t,y,p=0.,g=1.):
        i=int(t*SR); y=np.asarray(y)*g
        if y.ndim==1: y=np.stack([y*np.cos((p+1)*np.pi/4),y*np.sin((p+1)*np.pi/4)])*1.2
        b=min(i+y.shape[1],s.x.shape[1]); 
        if i<b: s.x[:,i:b]+=y[:,:b-i]
def ogg(n,x,peak=.72,sobe=.05,desce=3.):
    k=int(desce*SR); x=x.copy(); x[:,-k:]*=np.linspace(1,0,k)**1.5; j=int(sobe*SR); x[:,:j]*=np.linspace(0,1,j); x=np.tanh(x/np.abs(x).max()*1.35); save('_tmp',x,peak); import subprocess
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',O+'_tmp.wav','-c:a','libvorbis','-q:a','6',O+n+'.ogg'],check=True); os.remove(O+'_tmp.wav')
N_={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def nm(s): o=int(s[-1]); k=N_[s[0]]+(1 if '#' in s else -1 if 'b' in s[1:] else 0); return mid(12*(o+1)+k)
def melodia(F,t0,bpm,seq,inst,p=0.,g=1.,hum=.012):
    t=t0
    for n_,d in seq:
        L=d*60/bpm
        if n_!='-': F.poe(max(0,t+rng.normal(0,hum)),inst(nm(n_),L),p,g*rng.uniform(.88,1.04))
        t+=L
    return t
if G('musica'):
    # menu: violão dedilhado em ré, cordas e flauta; 72 bpm, 32 compassos de 4
    def dedilha(F,t0,bpm,acordes,pad,g=.5,aco=False,br=.35,p=-.15):
        b=60/bpm
        for k,ac in enumerate(acordes):
            fs=[nm(a) for a in ac]
            for q,(tempo,ix) in enumerate(pad): 
                if ix<len(fs): F.poe(t0+(k*4+tempo)*b+max(0,rng.normal(.004,.006)),corda(fs[ix],min(3.4,b*4.4),1.,br,1.,.2+.05*(ix%2),aco),p+.05*ix,g*(1. if q==0 else rng.uniform(.62,.84)))
    PAD=[(0,0),(.5,2),(1,3),(1.5,4),(2,1),(2.5,3),(3,4),(3.5,2)]
    A=[('D2','A2','D3','F#3','A3'),('A2','E3','A3','C#4','E4'),('B2','F#3','B3','D4','F#4'),('G2','D3','G3','B3','D4')]; B_=[('G2','D3','G3','B3','D4'),('A2','E3','A3','C#4','E4'),('D2','A2','D3','F#3','A3'),('B2','F#3','B3','D4','F#4')]
    bpm=72; b=60/bpm; F=Faixa(32*4*b+6); acs=A*2+B_+[A[3],A[1],A[0],A[0]]+A*2+B_+[A[3],A[1],A[0],A[0]]; dedilha(F,0,bpm,acs,PAD,.55)
    for k in range(4,32): 
        ac=acs[k]; g=.16 if k<16 else .22
        for j,a in enumerate((ac[1],ac[3],ac[4])): F.poe(k*4*b,cordas_arco(nm(a),4*b,1.,.7,1.2),0,g*(1.,.8,.7)[j])
        if k>=16: F.poe(k*4*b,cordas_arco(nm(ac[0]),4*b,1.,.5,1.,700),0,.20)
    fl=lambda f,L: flauta(f,L*1.02)
    m1=[('F#5',1.5),('E5',.5),('D5',2),('E5',1.5),('C#5',.5),('A4',2),('D5',1.5),('E5',.5),('F#5',1),('A5',1),('G5',3),('-',1)]; m2=[('B5',1.5),('A5',.5),('G5',1),('D5',1),('E5',1.5),('F#5',.5),('E5',1),('C#5',1),('F#5',1),('A5',1),('D5',2),('D5',1),('C#5',1),('B4',2)]; m3=[('B4',1),('D5',1),('G5',2),('F#5',1),('E5',1),('C#5',2),('D5',6),('-',2)]
    t=melodia(F,8*4*b,bpm,m2,fl,.18,.30); melodia(F,t,bpm,m3,fl,.18,.30); t=melodia(F,16*4*b,bpm,m1,fl,.18,.34); t=melodia(F,t,bpm,m1[:-2]+[('G5',2),('F#5',1),('E5',1)],fl,.18,.34); t=melodia(F,t,bpm,m2,fl,.18,.36); melodia(F,t,bpm,m3,fl,.18,.34)
    for k in range(16,31): 
        for q,v in((0,.5),(2.5,.26)): F.poe((k*4+q)*b,tambor(62,1.,1.),0,v)
    ogg('mus_menu',sala(F.x,2.4,.55),.72,.02,4.)
    # serra: piano esparso, cordas altas e trompa distante, lá menor dórico, 58 bpm
    bpm=58; b=60/bpm; acs=[('A2','E3','A3','C4','E4'),('G2','D3','G3','B3','D4'),('D2','A2','D3','F#3','A3'),('A2','E3','A3','C4','E4'),('F2','C3','F3','A3','C4'),('G2','D3','G3','B3','D4'),('A2','E3','A3','C4','E4'),('A2','E3','A3','C4','E4')]*2; F=Faixa(len(acs)*4*b+7)
    for k,ac in enumerate(acs):
        for q,ix,v in((0,0,.8),(0,2,.45),(1,3,.5),(2,4,.55),(3,3,.4),(3.5,2,.35)): F.poe((k*4+q)*b+rng.uniform(0,.02),piano(nm(ac[ix]),v,4.5),-.25+.12*ix,.55)
        for j,a in enumerate((ac[2],ac[3],ac[4])): F.poe(k*4*b,cordas_arco(nm(a)*(2 if j==2 else 1),4*b,1.,1.3,1.8),0,(.13,.12,.07)[j]*(1 if k>=2 else .5))
    tr=lambda f,L: cordas_arco(f,L*.92,1.,.16,.35,620).mean(0)*1.4
    t=melodia(F,4*4*b,bpm,[('E4',2),('C4',1),('D4',1),('A3',4),('C4',1.5),('D4',.5),('E4',2),('D4',4)],tr,.35,.30); melodia(F,8*4*b,bpm,[('E5',1.5),('D5',.5),('C5',1),('A4',1),('B4',3),('G4',1),('A4',1.5),('B4',.5),('D5',2),('C5',4),('A4',1),('C5',1),('F5',2),('E5',1),('D5',1),('B4',2),('A4',6),('-',2)],lambda f,L: flauta(f,L*1.02,1.,.10),.1,.30)
    ogg('mus_serra',sala(F.x,3.2,.7,3600),.66,.05,5.)
    # pantanal: viola de cordas de aço em sol, terças e chamamé lento em três
    bpm=96; b=60/bpm; F=Faixa(36*3*b+6); acs=[('G2','D3','G3','B3','D4','G4'),('G2','D3','G3','B3','D4','G4'),('C3','E3','G3','C4','E4','G4'),('G2','D3','G3','B3','D4','G4'),('D3','A3','D4','F#4','A4','C5'),('D3','A3','D4','F#4','A4','C5'),('G2','D3','G3','B3','D4','G4'),('G2','D3','G3','B3','D4','G4'),('C3','E3','G3','C4','E4','G4'),('D3','A3','D4','F#4','A4','C5'),('G2','D3','G3','B3','D4','G4'),('G2','D3','G3','B3','D4','G4')]*3
    def viola(f,L=1.6,v=1.): a=corda(f,L,v,.16,.8,.13,True); c=corda(f*2.003,L*.8,v*.42,.14,.7,.13,True); a[:len(c)]+=c; return a
    for k,ac in enumerate(acs):
        F.poe(k*3*b,corda(nm(ac[0]),2.4,1.,.5,1.),-.05,.62)
        for q,ixs,v in((1,(2,3,4),.40),(1.5,(3,4),.24),(2,(2,3,4),.36)): 
            for j,ix in enumerate(ixs): F.poe((k*3+q)*b+j*.013,viola(nm(ac[ix]),1.2),-.3,v*.55)
        if k>=12: 
            for j,a in enumerate((ac[2],ac[3],ac[4])): F.poe(k*3*b,cordas_arco(nm(a),3*b,1.,.35,.6,1900),.25,.085)
    ter={'G4':'B4','A4':'C5','B4':'D5','C5':'E5','D5':'F#5','E5':'G5','F#4':'A4','E4':'G4','D4':'F#4','G5':'B5','F#5':'A5'}
    mel=[('D5',2),('B4',1),('G4',2),('A4',1),('B4',1),('C5',1),('E5',1),('D5',3),('C5',2),('A4',1),('F#4',2),('A4',1),('G4',1),('B4',1),('A4',1),('G4',3),('E5',2),('C5',1),('D5',1),('C5',1),('A4',1),('B4',1),('A4',1),('G4',1),('G4',3)]
    for rep in(1,2):
        melodia(F,rep*12*3*b,bpm,mel,lambda f,L: viola(f,min(2.2,L+.7)),.12,.55,.010); melodia(F,rep*12*3*b,bpm,[(ter[n_],d) for n_,d in mel],lambda f,L: viola(f,min(2.2,L+.7)),.30,.40,.010)
        if rep==2: melodia(F,rep*12*3*b,bpm,mel,lambda f,L: flauta(f,L*1.0,1.,.05),-.2,.16)
    ogg('mus_pantanal',sala(F.x,1.7,.38,4600),.68,.02,3.)
    # savana: kalimba em 12/8, tambores longe e coro de cordas; pentatônica de mi bemol
    bpm=66; b=60/bpm; F=Faixa(28*4*b+6); P1=['Eb4','Bb4','G4','Eb5','Bb4','F4','C5','G4','Eb5','F5','Bb4','G4']; P2=['Ab3','Eb4','C5','G4','Eb5','C5','Bb3','F4','D5','Bb4','F5','D5']
    for k in range(28):
        P=P1 if k%4 in(0,1,3) else P2
        for i,a in enumerate(P):
            if k<2 and i%3: continue
            if rng.random()<.08: continue
            F.poe((k*4+i/3)*b+rng.normal(.004,.004),kalimba(nm(a),1.),(-.4,.4,0)[i%3],(.55 if i%3==0 else .34)*(1 if k<25 else .7))
        if k>=6:
            for q,f,v in((0,58,.62),(1.667,84,.30),(2,58,.44),(3,96,.26),(3.333,84,.22),(3.667,96,.28)): F.poe((k*4+q)*b,tambor(f,1.,1.),-.1 if f<60 else .3,v*(1 if k<25 else .5))
            for q in range(12): F.poe((k*4+q/3)*b,filt(nz(.09),bp(3800,11000,1))*np.sin(np.pi*T(.09)/.09)**2,.45,.030*(1.5 if q%3==0 else 1))
        ac=('Eb3','Bb3','G4') if k%4 in(0,1,3) else ('Ab2','Eb3','C4')
        if k>=4:
            for j,a in enumerate(ac): F.poe(k*4*b,cordas_arco(nm(a),4*b,1.,1.,1.4,1300),0,(.18,.14,.10)[j])
    fl=lambda f,L: flauta(f,L*1.02,1.,.06,.008,.18); m=[('Bb4',1),('C5',.5),('Eb5',2.5),('F5',.667),('Eb5',.667),('C5',.667),('Bb4',2),('C5',1),('Eb5',1),('G5',1.5),('F5',.5),('Eb5',3),('-',1)]; t=melodia(F,10*4*b,bpm,m,fl,.15,.30); melodia(F,18*4*b,bpm,m,fl,.15,.32)
    ogg('mus_savana',sala(F.x,2.6,.5,4000),.68,.02,4.)
    # noite: cordas graves, sinos de vidro e poucas notas de violão
    F=Faixa(86); 
    for k,(a,c,d) in enumerate((('D2','A2','F3'),('Bb1','F2','D3'),('G1','D2','Bb2'),('A1','E2','C#3'),('D2','A2','F3'),('F2','C3','A3'),('G1','D2','Bb2'),('D2','A2','F3'))):
        for j,q in enumerate((a,c,d)): F.poe(k*10,cordas_arco(nm(q),9.,1.,3.2,3.6,520),0,(.42,.30,.24)[j])
    for t,n_,v in((4,'A5',.5),(7,'F5',.35),(12.5,'D5',.45),(17,'Bb5',.35),(23,'G5',.4),(26,'D5',.3),(33,'E5',.45),(36.5,'C#5',.3),(43,'A5',.45),(45,'D6',.3),(53,'C6',.35),(56,'A5',.35),(63,'Bb5',.35),(66,'G5',.3),(73,'A5',.4),(76,'D5',.35)): F.poe(t,kalimba(nm(n_),1.,4.),rng.uniform(-.6,.6),v*.42)
    for t,n_ in((14,'D3'),(15.2,'F3'),(16.6,'A3'),(34,'A2'),(35.2,'C#3'),(36.6,'E3'),(54,'F3'),(55.2,'A3'),(56.8,'C4'),(74,'D3'),(75.3,'A3'),(77,'F4')): F.poe(t,corda(nm(n_),4.,1.,.55,1.4),-.2,.34)
    ogg('mus_noite',sala(F.x,4.2,.8,2600),.60,.3,7.)
