"""Pelagem: ruído de fio seguindo a direção do pelo, manchas e cores por espécie."""
import numpy as np, numba as nb, math
from quad import BI
@nb.njit(fastmath=True,cache=True)
def _h(x,y,z,s):
    n=(x*374761393+y*668265263+z*1274126177+s*1013904223)&0xffffffff
    n=((n^(n>>13))*1274126177)&0xffffffff; n=((n^(n>>16))*2246822519)&0xffffffff
    return ((n^(n>>15))&0xffffff)/16777215.
@nb.njit(fastmath=True,cache=True)
def _vn(x,y,z,s):
    i=math.floor(x);j=math.floor(y);k=math.floor(z);u=x-i;v=y-j;w=z-k;u=u*u*(3-2*u);v=v*v*(3-2*v);w=w*w*(3-2*w);i=int(i);j=int(j);k=int(k)
    a=_h(i,j,k,s)*(1-u)+_h(i+1,j,k,s)*u;b=_h(i,j+1,k,s)*(1-u)+_h(i+1,j+1,k,s)*u;c=_h(i,j,k+1,s)*(1-u)+_h(i+1,j,k+1,s)*u;d=_h(i,j+1,k+1,s)*(1-u)+_h(i+1,j+1,k+1,s)*u
    return (a*(1-v)+b*v)*(1-w)+(c*(1-v)+d*v)*w
@nb.njit(parallel=True,fastmath=True,cache=True)
def noise(P,f,s):
    o=np.empty(len(P),np.float32)
    for i in nb.prange(len(P)): o[i]=_vn(P[i,0]*f,P[i,1]*f,P[i,2]*f,s)
    return o
def fbm(P,f,s,o=4): 
    r=0;a=.5;t=0
    for i in range(o): r=r+a*noise(P,f*2**i,s+i); t+=a; a*=.5
    return r/t
@nb.njit(parallel=True,fastmath=True,cache=True)
def strand(P,D,cell,half,K,s):
    """média de ruído fino ao longo da direção do pelo: vira fio"""
    o=np.empty(len(P),np.float32); f=1/cell
    for i in nb.prange(len(P)):
        t=0.
        for k in range(-K,K+1):
            q=half*k/K; t+=_vn((P[i,0]+D[i,0]*q)*f,(P[i,1]+D[i,1]*q)*f,(P[i,2]+D[i,2]*q)*f,s)
        o[i]=t/(2*K+1)
    return o
S=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
c=lambda *v:np.array(v,np.float32)
def mix(a,b,t): t=t[:,None]; return a*(1-t)+b*t
def stripes(v,cs): return None

def combs(sp,R):
    """direção do pelo em cada osso (repouso)"""
    D=np.zeros((len(BI),3)); n=lambda v:np.array(v,float)/np.linalg.norm(v); d=lambda a,b:R[BI[b]]-R[BI[a]]
    for b in('root','spine1','spine2','chest'): D[BI[b]]=n((0,-.38,-1))
    nk=d('neck1','head'); D[BI['neck1']]=n(-n(nk)+np.array([0,-.55,0])); D[BI['neck2']]=n(-n(nk)+np.array([0,-.35,0]))
    H=sp['head']; hd=np.array([0,H[-1][0]-H[1][0],H[-1][1]-H[1][1]]); D[BI['head']]=D[BI['jaw']]=-n(hd)
    for s in 'LR':
        e=sp.get('ear'); D[BI['ear'+s]]=n(np.array(e['tip'])-np.array(e['base']))*np.array([1 if s=='L' else -1,1,1]) if e else (0,0,-1)
        for l in('f','h'):
            for i in range(5):
                k=f'{l}{s}{i}'
                if k in BI: D[BI[k]]=n((0,-1,-.45 if i<2 else -.12))
    t=sp['tail']; D[BI['tail1']]=D[BI['tail2']]=n((0,t[-1][0]-t[0][0],t[-1][1]-t[0][1])); return D

def poisson(v,f,spacing,seed):
    """pontos espaçados na superfície; spacing(p)->distância"""
    import trimesh
    rs=np.random.default_rng(seed); t=trimesh.Trimesh(v,f,process=False); p,_=trimesh.sample.sample_surface(t,60000,seed=seed); sp=spacing(p); o=rs.permutation(len(p)); keep=[]; from collections import defaultdict
    cell=sp.min(); grid=defaultdict(list); mx=int(math.ceil(sp.max()/cell))
    for i in o:
        k=tuple((p[i]/cell).astype(int)); r=int(math.ceil(sp[i]/cell)); ok=True
        for a in range(-r,r+1):
            for b in range(-r,r+1):
                for d in range(-r,r+1):
                    for j in grid.get((k[0]+a,k[1]+b,k[2]+d),()):
                        if ((p[j]-p[i])**2).sum()<sp[i]**2: ok=False;break
                    if not ok:break
                if not ok:break
            if not ok:break
        if ok: grid[k].append(i);keep.append(i)
    return p[keep],sp[keep]

def paint(name,sp,P,N,W,v,f):
    """devolve cor sRGB, aspereza, comprimento do pelo 0..1, peso do fio no tom, relevo extra"""
    w=lambda *b:sum(W[:,BI[q]] for q in b); x,y,z=P[:,0],P[:,1],P[:,2]; ax=np.abs(x); up=N[:,1]
    U=sp.get('u',1.); tr=sp['trunk']; J=sp['joints']
    leg=w(*[f'{l}{s}{i}' for l in'fh' for s in'LR' for i in range(1,5)]); low=w(*[f'{l}{s}{i}' for l in'fh' for s in'LR' for i in(2,3,4)]); can=w(*[f'{l}{s}{i}' for l in'fh' for s in'LR' for i in(3,4)]); fr=w(*[f'f{s}{i}' for s in'LR' for i in range(5)])
    head=w('head','jaw'); neck=w('neck1','neck2'); ear=w('earL','earR'); tail=w('tail1','tail2'); body=np.clip(1-head-neck-ear-tail-leg,0,1)
    n1=fbm(P/U,6,11); n2=fbm(P/U,22,23); n3=fbm(P/U,70,31,3)
    # altura relativa no tronco: 0 barriga, 1 lombo
    F=[q[1] for q in tr]; cy=np.interp(z,F,[q[0] for q in tr]); vr=np.interp(z,F,[q[3] for q in tr]); lx=np.interp(z,F,[q[2] for q in tr]); h=np.clip((y-cy)/vr*.5+.5,0,1)
    H=np.array([(q[0],q[1]) for q in sp['head']]); nose=H[-1]+np.array([-.0,.02*U]); eye=np.array(sp['eye'][:3]); er=sp['eye'][3]
    de=np.sqrt((ax-eye[0])**2+(y-eye[1])**2+(z-eye[2])**2)/er; dn=np.sqrt((x/1.15)**2+(y-nose[0])**2+(z-nose[1])**2)
    hd=H[-1]-H[1]; hl=np.linalg.norm(hd); hd=hd/hl; ht=((y-H[1][0])*hd[0]+(z-H[1][1])*hd[1])/hl     # 0 testa .. 1 focinho
    hu=((y-H[1][0])*hd[1]-(z-H[1][1])*hd[0])                                                          # acima/abaixo do eixo da cabeça
    jw=W[:,BI['jaw']]; lip=head*S(.34,.47,jw)*(1-S(.53,.66,jw))*S(.35,.55,ht)
    if sp.get('ear'):
        e=sp['ear']; en=np.array(e['n'],float); ea=np.array(e['tip'])-np.array(e['base']); eL=np.linalg.norm(ea); ea/=eL; en-=ea*(ea@en); en/=np.linalg.norm(en); sg=np.where(x>0,1.,-1.); inn=ear*S(.0,.45,N[:,0]*sg*en[0]+N[:,1]*en[1]+N[:,2]*en[2]); et=((ax-e['base'][0])*ea[0]+(y-e['base'][1])*ea[1]+(z-e['base'][2])*ea[2])/eL; dst=np.array([1.]) 
    else: inn=ear*0; et=ear*0
    hoofy=sp['hoof'][1]*.86 if sp['foot']=='hoof' else 0; hoof=S(.25,.6,can)*(1-S(hoofy*.86,hoofy*1.05,y+.012*(n2-.5))) if hoofy else 0*y
    belly=S(.30,.85,-up+.15*(n1-.5))*(1-head-ear-tail).clip(0,1)*(1-neck*.85)*(1-S(.15,.6,low))*S(.55*vr.max(),.10*vr.max(),y-(cy-vr))
    rough=np.full(len(P),.82,np.float32); fur=np.ones(len(P),np.float32); amp=np.full(len(P),.30,np.float32); bump=np.zeros(len(P),np.float32)
    dors=S(.90,.99,h)*S(.25*lx.max(),.0,ax) if False else (1-S(.02,.06,ax))*S(.5,.9,up)*np.clip(body+neck+tail,0,1)
    inner=S(.35,.8,leg)*S(.2,.7,-N[:,0]*np.sign(x))                                                   # parte de dentro das pernas
    rump=np.clip(1-np.sqrt((x/.16)**2+((y-(sp['tail'][0][0]-.045))/.17)**2+((z-(sp['tail'][0][1]+.0))/.15)**2),0,1)
    def nosepad(C,r,col=(.045,.04,.04),rr=.35):
        nonlocal rough,fur,amp
        m=(1-S(r*.80,r,dn+r*.25*(n3-.5)))*head; C=mix(C,c(*col),m); rough=rough*(1-m)+rr*m; fur=fur*(1-m); amp=amp*(1-m*.8); bump[:]+=m*.5*(n3-.5); return C
    def common(C,lipc=(.07,.05,.045),eyering=(.06,.045,.04),inc=None,ring=1.22):
        nonlocal fur,rough
        if inc is not None: C=mix(C,c(*inc),inn*(1-S(.75,1.,et)*.3)*(.75+.5*(n3-.5))); 
        fur=fur*(1-.45*inn)*(1-.35*ear)
        C=mix(C,c(*lipc),lip*.85); fur=fur*(1-lip*.8); m=(1-S(ring,ring+.35,de))*head; C=mix(C,c(*eyering),m); fur=fur*(1-(1-S(1.3,3.,de))*head)
        C=mix(C,c(.075,.062,.055)*(.8+.5*n2[:,None]),hoof); rough=rough*(1-hoof)+.5*hoof; fur=fur*(1-hoof); amp[:]=amp*(1-hoof*.7); return C
    if name in('cervo','corca','alce','pantaneiro','impala','cudo'):
        L=dict(cervo=.34,corca=.36,alce=.9,pantaneiro=.6,impala=.2,cudo=.18)[name]; fur*=1; ln=1-.55*head-.55*S(.2,.7,low)-.3*leg
        if name=='cervo':
            C=mix(c(.435,.325,.225),c(.335,.24,.165),S(.55,.95,h)); C=mix(C,c(.275,.205,.15),neck*.85); C=mix(C,c(.60,.52,.41),belly); C=mix(C,c(.33,.245,.175),S(.15,.75,low)); C=mix(C,c(.43,.335,.25),head*.85); C=mix(C,c(.58,.49,.38),head*S(.0,-.045,hu)*.8)
            C=mix(C,c(.80,.67,.48),S(.10,.38,rump+.12*(n2-.5))); C=mix(C,c(.50,.33,.19),tail*S(-.2,.5,up)*.7); C=mix(C,c(.27,.19,.13),dors*.6); C=mix(C,c(.33,.25,.19),head*S(.55,.9,ht)*.6); ln=ln+1.1*neck*S(.3,-.4,up)*1.0+.35*neck; C=common(C,inc=(.74,.67,.56)); C=nosepad(C,.040)
        if name=='corca':
            C=mix(c(.555,.375,.225),c(.46,.30,.175),S(.5,.95,h)); C=mix(C,c(.72,.60,.44),belly); C=mix(C,c(.53,.33,.18),S(.2,.8,low)); C=mix(C,c(.47,.36,.27),head*.9); C=mix(C,c(.86,.80,.70),S(.12,.35,rump+.1*(n2-.5))); C=mix(C,c(.88,.85,.79),head*S(.0,-.02,hu)*S(.45,.75,ht)); C=mix(C,c(.08,.06,.055),head*S(.72,.86,ht)*S(-.02,.02,hu)*.9); C=mix(C,c(.66,.52,.36),neck*S(.0,-.6,up)*.6); C=common(C,inc=(.85,.79,.69)); C=nosepad(C,.043)
        if name=='alce':
            C=mix(c(.19,.135,.10),c(.25,.185,.14),S(.6,.95,h)); C=mix(C,c(.13,.095,.075),belly*.7); C=mix(C,c(.55,.49,.42),S(.35,.95,low+.2*(n1-.5))); C=mix(C,c(.27,.20,.15),head*.8); C=mix(C,c(.36,.29,.24),head*S(.55,.95,ht)*.8); C=mix(C,c(.33,.26,.20),neck*S(.2,.8,up)*.6); ln=ln+.5*neck+.6*S(.7,1.,h)*S(.0,.3,z)+1.2*S(.93,.80,y)*head*(1-S(.03,.06,ax))*S(.86,.80,z); C=common(C,inc=(.42,.35,.29)); C=nosepad(C,.034,(.10,.08,.075),.55)
        if name=='pantaneiro':
            C=mix(c(.63,.40,.24),c(.53,.315,.18),S(.5,.95,h)); C=mix(C,c(.80,.62,.42),belly); lg=S(.40,.62,can+.0*y)*S(.0,.03,.345-y); C=mix(C,c(.075,.055,.05),lg); C=mix(C,c(.64,.36,.18),head*.7); C=mix(C,c(.86,.76,.62),head*(1-S(1.3,2.2,de+.6*(n2-.5)))*.6); C=mix(C,c(.86,.78,.66),head*S(-.01,-.05,hu)); C=mix(C,c(.10,.07,.06),head*S(.70,.90,ht)*S(-.015,.02,hu)*.85); C=mix(C,c(.80,.68,.50),neck*S(-.1,-.7,up)*.7); C=mix(C,c(.80,.45,.20),tail); C=mix(C,c(.08,.06,.05),S(.6,.9,W[:,BI['tail2']])*.8); ln=ln+.4*neck; C=common(C,inc=(.90,.86,.78)); C=nosepad(C,.041)
        if name=='impala':
            sd=S(.55,.62,h+.03*(n2-.5)); C=mix(c(.76,.585,.40),c(.565,.355,.205),sd); C=mix(C,c(.93,.89,.82),S(.27,.20,h+.03*(n2-.5))*np.clip(body+.6*leg*(1-S(.2,.6,low)),0,1)*(1-head)); C=mix(C,c(.77,.57,.38),S(.2,.8,low)); C=mix(C,c(.92,.87,.80),inner*.8); C=mix(C,c(.70,.47,.28),head*.85); C=mix(C,c(.90,.85,.76),head*np.maximum(S(2.1,1.5,de+.5*(n2-.5))*.55,S(-.02,-.05,hu))); st=S(.012,.006,np.abs(ax-.075-.02*n1))*S(-.42,-.52,z)*S(.52,.62,y)*S(.92,.88,y); C=mix(C,c(.05,.04,.04),st); C=mix(C,c(.93,.90,.84),S(.12,.32,rump)*S(.07,.05,ax)); C=mix(C,c(.05,.04,.04),tail*S(.012,.006,ax)*S(0,.5,-N[:,2])); C=mix(C,c(.06,.05,.045),S(.5,.9,can)*S(-.35,-.42,z)*S(.09,.115,y)*S(.19,.165,y)); C=common(C,inc=(.90,.86,.80)); C=mix(C,c(.05,.04,.04),ear*S(.80,.90,et)*.95); C=nosepad(C,.038)
        if name=='cudo':
            C=mix(c(.565,.475,.385),c(.50,.405,.315),S(.5,.95,h)); C=mix(C,c(.52,.44,.36),belly*.6); C=mix(C,c(.60,.45,.31),S(.25,.85,low)); s_=np.zeros(len(P))
            for i,q in enumerate(np.linspace(-.50,.22,9)): s_=np.maximum(s_,S(.0085,.0045,np.abs(z-q-.035*(h-.5)-.012*(n1-.5)*2)))
            C=mix(C,c(.92,.89,.84),s_*S(.24,.34,h)*S(1.02,.97,h)*(body+.8*leg*(1-low)).clip(0,1)); C=mix(C,c(.94,.91,.86),(1-S(.018,.03,ax))*S(.90,1.0,up+.2)*S(.955,.985,y)*body*0+(1-S(.008,.016,ax))*S(.3,.8,up)*body*.9); C=mix(C,c(.42,.32,.24),head*.75); C=mix(C,c(.93,.90,.85),head*S(.010,.006,np.abs(ht-.42+ax*2.2))*S(.0,.02,hu)); C=mix(C,c(.90,.86,.80),head*S(-.035,-.06,hu)*S(.6,.8,ht)); C=mix(C,c(.20,.15,.12),neck*S(-.4,-.8,up)*.7+dors*neck*.7); ln=ln+1.4*neck*S(-.55,-.9,up)+.5*neck*dors; C=common(C,inc=(.80,.73,.66)); C=mix(C,c(.10,.07,.06),S(.75,1.,W[:,BI['tail2']])*S(.62,.56,y)); C=nosepad(C,.040)
        fur*=np.clip(ln*L/.36*.36,.03,1.6); amp*=1.05
    elif name in('javali','facochero','capivara'):
        if name=='javali':
            C=mix(c(.235,.185,.145),c(.165,.13,.105),S(.35,.9,h)); C=mix(C,c(.30,.25,.20),belly*.5); C=mix(C,c(.095,.08,.07),S(.1,.7,low)); C=mix(C,c(.22,.18,.15),head*.8); C=mix(C,c(.40,.35,.30),head*S(.10,.0,np.abs(ht-.55))*S(.01,-.04,hu)*.7); C=mix(C,c(.075,.06,.05),dors); C=common(C,inc=(.25,.19,.16)); C=nosepad(C,.056,(.17,.125,.115),.45); fur*=(.75-.45*head-.45*low+.9*S(.88,1.,h)*S(-.55,-.2,z)*S(.6,.3,z)*(1-S(.05,.10,ax))).clip(.05,1.7); amp[:]=.62
        elif name=='facochero':
            C=mix(c(.43,.37,.32),c(.36,.305,.26),S(.4,.9,h)); C=mix(C,c(.50,.44,.38),belly*.5); C=mix(C,c(.33,.28,.245),head*.8); C=mix(C,c(.52,.36,.25),n1[:]**2*.6*S(.3,.7,n2)); C=mix(C,c(.80,.75,.68),head*S(.10,.03,np.abs(ht-.30))*S(-.02,-.06,hu)*.8); m=S(.90,.99,h)*S(-.5,-.3,z)*(1-S(.04,.085,ax))*np.clip(body+neck,0,1); C=mix(C,c(.24,.14,.085),m); C=common(C,inc=(.42,.33,.29)); C=nosepad(C,.055,(.20,.16,.15),.5); fur*=(.12+2.*m-.06*head).clip(.03,1.7); amp[:]=.35; wr=strand(P,np.tile(np.array([[.1,1.,.15]]),(len(P),1)),.006,.03,5,77); bump+=(wr-.5)*1.4*(1-m); rough[:]=.78
        else:
            C=mix(c(.44,.335,.23),c(.355,.262,.178),S(.45,.95,h)); C=mix(C,c(.50,.41,.29),belly*.6); C=mix(C,c(.32,.24,.17),S(.1,.8,low)); C=mix(C,c(.36,.27,.19),head*.8); C=mix(C,c(.21,.155,.12),head*S(.72,.98,ht+.15*(n1-.5))*.9); C=common(C,inc=(.26,.19,.16)); C=nosepad(C,.055,(.12,.09,.08),.5); fur*=(.62-.32*head-.40*low).clip(.05,1); amp[:]=.5
    elif name in('onca','leopardo','leoa','leao'):
        gold={'onca':(.83,.585,.30),'leopardo':(.83,.64,.39),'leoa':(.76,.595,.41),'leao':(.735,.565,.385)}[name]
        C=mix(c(*gold),c(*gold)*c(.90,.84,.78),S(.6,.97,h)); wh=c(.93,.88,.79); C=mix(C,wh,belly*(.95 if name in('onca','leopardo') else .55)); C=mix(C,wh,inner*.7); C=mix(C,wh,head*S(-.01,-.05,hu)*.9); C=mix(C,wh,head*(1-S(1.35,2.4,de))*S(-.2,.4,y-eye[1]+.012)*.65); C=mix(C,wh,neck*S(-.2,-.8,up)*.7)
        if name in('onca','leopardo'):
            from scipy.spatial import cKDTree
            big=.135 if name=='onca' else .080; hb=BI
            spc=lambda q:np.where((q[:,2]>sp['neck'][2][1])|(q[:,1]<J['f']['el'][0]-.03),.042,np.where(q[:,2]>sp['trunk'][5][1]+.08,.066,big*np.where(q[:,1]<cy.mean()-.09,.72,1.)))
            Q,qs=poisson(v,f,spc,5); T=cKDTree(Q); d,i=T.query(P,k=2,workers=-1); r=d[:,0]/qs[i[:,0]]; ed=(d[:,1]-d[:,0])/qs[i[:,0]]; jit=(n3-.5)*.16+(fbm(P,38,91,3)-.5)*.30; ros=qs[i[:,0]]>(.075 if name=='leopardo' else .09)
            if name=='onca': ros=qs[i[:,0]]>.09
            rng=np.random.default_rng(3); ph=rng.uniform(0,6.28,len(Q)); rel=P-Q[i[:,0]]; an=np.arctan2(rel[:,1],rel[:,2])+ph[i[:,0]]; brk=.5+.5*np.sin(an*np.where(i[:,0]%2,4.,5.)+n2*5); 
            R0=.40 if name=='onca' else .37; ring=S(.125,.070,np.abs(r+jit*1.25-R0))*S(.16,.34,brk+.10); core=S(R0,R0-.10,r+jit); C=mix(C,C*c(.88,.80,.70),core*ros); 
            dot=S(.10,.06,r+jit*.4)*(rng.uniform(0,1,len(Q))[i[:,0]]>.35) if name=='onca' else 0*r
            solid=S(.36,.27,r+jit*.7); bl=c(.055,.042,.038); m=np.where(ros,np.maximum(ring,dot),solid); m=m*(1-S(.55,.95,ht)*head)*(1-ear*.9)*(1-S(3.2,2.0,de)*head); C=mix(C,bl,m*.96)
            rg=S(.62,.72,.5+.5*np.sin((z*18 if True else z)+n1*2))*W[:,BI['tail2']]; C=mix(C,bl,rg*.95)
        else: C=mix(C,c(.16,.10,.07),S(.0,.05,-.235-z*0-(y-.50))*W[:,BI['tail2']]*S(-1.0,-1.04,z))
        C=mix(C,c(.06,.045,.04),ear*(1-inn)*S(.05,.3,et)*.92); C=mix(C,c(.10,.07,.06),head*S(.05,.0,np.abs(ht-.72-ax*1.2))*S(.0,-.03,hu)*0); C=common(C,inc=(.82,.75,.66)); C=nosepad(C,.030,(.42,.25,.215) if name!='leopardo' else (.38,.22,.19),.5)
        # linha do focinho e bigodes
        wk=head*S(.62,.78,ht)*S(.018,-.0,hu)*S(-.05,-.02,hu)*S(.018,.026,ax); C=mix(C,c(.10,.07,.06),wk*S(.62,.75,np.sin(hu*420)*.5+.5)*.5)
        ln=.34-.18*head-.12*low+.25*belly+.15*tail; 
        if name=='leao':
            m=S(.35,.75,neck+.0*head)+S(.32,.52,z)*S(.62,.35,z)*0; m=np.clip(neck*1.25+S(.24,.42,z)*body*S(.85,.95,1.-0*h)*.0+w('chest','fL0','fR0')*S(.30,.46,z)*1.1+head*S(.20,-.05,ht)*1.0,0,1)*(1-ear*.8); C=mix(C,c(.46,.27,.13),m); C=mix(C,c(.17,.095,.055),m*S(.3,-.6,up)*.85); C=mix(C,c(.60,.41,.22),m*S(.45,.62,z)*S(.1,.6,up)*.5); C=mix(C,c(.26,.15,.09),belly*S(-.3,.1,z)*.6); ln=ln+m*1.6; amp+=m*.35
        fur*=ln.clip(.04,2.); amp*=.85
    elif name in('lobo','raposa'):
        if name=='lobo':
            C=mix(c(.62,.545,.45),c(.40,.36,.32),S(.40,.85,h+.25*(n1-.5))); C=mix(C,c(.17,.155,.145),S(.78,1.,h+.25*(n2-.5))*.8*np.clip(body+neck,0,1)); C=mix(C,c(.80,.75,.66),belly); C=mix(C,c(.71,.60,.46),S(.1,.8,low)); C=mix(C,c(.80,.75,.66),inner*.7); C=mix(C,c(.52,.45,.37),head*.8); C=mix(C,c(.86,.82,.75),head*S(.0,-.03,hu)*.9); C=mix(C,c(.84,.79,.71),head*S(.06,.0,np.abs(de-3.2)*er)*S(-.01,-.03,hu)*.6); C=mix(C,c(.50,.40,.31),ear*(1-inn)*.8); C=mix(C,c(.80,.74,.65),neck*S(-.2,-.8,up)*.7); C=mix(C,c(.10,.09,.085),W[:,BI['tail2']]*S(.48,.40,y)*.9+tail*dors*.6); C=common(C,inc=(.76,.70,.61)); C=nosepad(C,.030); ln=.85+.55*neck-.62*head-.6*low+.3*tail
        else:
            C=mix(c(.74,.43,.20),c(.64,.335,.14),S(.45,.95,h)); C=mix(C,c(.90,.87,.82),belly); C=mix(C,c(.085,.065,.06),S(.55,.80,low+.2*(n2-.5))*S(.46,.36,y)); C=mix(C,c(.78,.41,.17),head*.7); C=mix(C,c(.93,.91,.87),head*S(.0,-.022,hu+.15*er*(n2-.5))*S(-.2,.1,ht)); C=mix(C,c(.92,.89,.85),neck*S(-.1,-.6,up)); C=mix(C,c(.95,.93,.90),W[:,BI['tail2']]*S(-1.12,-1.18,z+.05*(n2-.5))); C=mix(C,c(.42,.20,.09),dors*.5+tail*S(.35,.7,n2)*.35); C=common(C,inc=(.90,.86,.80)); C=mix(C,c(.07,.055,.05),ear*(1-inn)*S(.15,.45,et)*.95); C=nosepad(C,.020); ln=.75+.4*neck-.55*head-.5*low+.6*tail
        fur*=ln.clip(.06,1.8); amp*=1.25
    elif name=='urso':
        C=mix(c(.31,.205,.13),c(.36,.245,.155),S(.55,.95,h)); C=mix(C,c(.20,.135,.095),S(.1,.8,low)); C=mix(C,c(.44,.315,.205),S(.5,1.,up)*S(.05,.3,z)*np.clip(body+neck,0,1)*.7); C=mix(C,c(.37,.255,.165),head*.8); C=mix(C,c(.52,.395,.28),head*S(.50,.80,ht)*.75); C=mix(C,c(.22,.15,.10),belly*.7); C=mix(C,c(.42,.30,.19),S(.45,.75,n1)*.35); C=common(C,inc=(.33,.235,.16)); C=nosepad(C,.034); fur*=(1.25-.85*head-.55*low+.3*neck).clip(.08,1.6); amp[:]=.42
    elif name in('bufalo','agua'):
        b0=c(.155,.135,.122) if name=='bufalo' else c(.225,.21,.205); C=mix(np.tile(b0*1.12,(len(P),1)),b0*.85,S(.5,.95,h)); mud=S(.50,.68,fbm(P,3.2,55)+.25*S(.5,.1,h)-.05)*(1-head*.4); C=mix(C,c(.40,.325,.25),mud*(.55 if name=='bufalo' else .35)); C=mix(C,b0*1.3,head*.4)
        if name=='agua': C=mix(C,c(.60,.55,.50),S(.45,.85,can)*S(.30,.24,y)*.7); C=mix(C,c(.62,.57,.52),neck*S(-.3,-.8,up)*S(.018,.010,np.abs(z-.50-ax*.5))*.8)
        C=common(C,inc=(.30,.25,.22)); C=nosepad(C,.070,(.055,.05,.05),.28); wr=strand(P,np.tile(np.array([[.1,1.,.1]]),(len(P),1)),.008,.05,5,77); wn=neck+.5*body+.4*leg; bump+=(wr-.5)*1.1*wn+(n3-.5)*.5; fur*=(.10+.25*ear+.6*S(.75,1.,W[:,BI['tail2']])*S(.36,.30,y)).clip(.02,1.); amp[:]=.22; rough[:]=np.minimum(rough,.70)+mud*.15
    elif name=='lebre':
        C=mix(c(.66,.535,.38),c(.50,.385,.255),S(.4,.95,h)); C=mix(C,c(.20,.155,.115),S(.55,.8,n3)*.45*S(.3,.8,h)); C=mix(C,c(.93,.90,.84),belly); C=mix(C,c(.70,.55,.38),S(.1,.8,low)); C=mix(C,c(.60,.475,.33),head*.8); C=mix(C,c(.88,.82,.72),head*(1-S(1.3,2.,de))*.7); C=mix(C,c(.92,.88,.82),head*S(-.03,-.07,hu)); C=mix(C,c(.94,.92,.88),tail); C=mix(C,c(.10,.08,.075),tail*S(.3,.8,up)); C=common(C,inc=(.76,.62,.50)); C=mix(C,c(.07,.055,.05),ear*S(.84,.92,et)); C=nosepad(C,.018,(.45,.30,.27),.6); fur*=(.95-.45*head-.45*low+.5*tail).clip(.08,1.5); amp*=1.2
    else: # jacaré
        from scipy.spatial import cKDTree
        hb=np.clip((y-cy)/vr*.5+.5,0,1); T_=sp['tail'][::-1]; tb=np.interp(z,[q[1] for q in T_],[q[0] for q in T_]); tv=np.interp(z,[q[1] for q in T_],[q[3] for q in T_]); hb=np.where(z<-1.9,np.clip((y-tb)/tv*.5+.5,0,1),hb); bel=S(.30,.16,hb+.06*(n1-.5)); bel=np.where(z>1.9,W[:,BI['jaw']]*S(.2,-.3,up)+0,bel)*(1-leg*.7)
        C=mix(c(.33,.325,.235),c(.215,.215,.165),S(.45,.85,hb)); C=mix(C,c(.13,.13,.105),S(.52,.66,fbm(P/U,7,61))*S(.3,.5,hb)*.8); band=S(.60,.85,.5+.5*np.sin(z*5.2+n1*2.5)); C=mix(C,c(.10,.10,.085),band*tail*.75); C=mix(C,c(.80,.75,.60),bel); C=mix(C,c(.30,.29,.215),leg*.7)
        rows=np.abs(((z+20)/.235)%1.-.5); wd=np.where(z<-1.9,np.interp(z,[q[1] for q in T_],[q[2] for q in T_]),lx); colm=np.abs((ax/np.maximum(wd,.05)*3.6)%1.-.5); back=S(.42,.62,hb)*(1-head)*(1-leg); g1=np.maximum(S(.40,.49,rows),S(.40,.49,colm)); 
        spc=lambda q:np.where(np.abs(q[:,2])>1.9,.075,.085)*np.where(q[:,1]<.35,.85,1.); Q,qs=poisson(v,f,spc,8); d,i=cKDTree(Q).query(P,k=2,workers=-1); ed=(d[:,1]-d[:,0])/qs[i[:,0]]; g2=S(.28,.04,ed); gr=np.where(back>.5,np.maximum(g1,.35*g2),g2); C=mix(C,C*c(.45,.43,.40),gr*.75); tone=np.random.default_rng(2).uniform(.82,1.15,len(Q))[i[:,0]]; C=C*tone[:,None]; bump=(1-gr)*2.2+(n3-.5)*.7+back*(1-2*colm)*1.2; C=common(C,eyering=(.16,.155,.11)); fur[:]=0; amp[:]=.05; rough[:]=.50-.10*bel+.1*n2
    if sp['foot']!='hoof': fur=fur*(1-.88*S(.18,.05,y/U)*np.clip(leg*1.4,0,1))
    return C.astype(np.float32),rough,fur,amp,bump
