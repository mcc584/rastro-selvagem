"""Esqueleto e animações por cinemática inversa plana. Tudo em alturas da cernelha."""
from quad import BONES,PAR,BI
import numpy as np, math
def qx(a): return np.array([math.sin(a/2),0,0,math.cos(a/2)])
def qy(a): return np.array([0,math.sin(a/2),0,math.cos(a/2)])
def qz(a): return np.array([0,0,math.sin(a/2),math.cos(a/2)])
def qm(a,b):
    x1,y1,z1,w1=a;x2,y2,z2,w2=b
    return np.array([w1*x2+x1*w2+y1*z2-z1*y2,w1*y2-x1*z2+y1*w2+z1*x2,w1*z2+x1*y2-y1*x2+z1*w2,w1*w2-x1*x2-y1*y2-z1*z2])
def qv(q,v): u=q[:3]; t=2*np.cross(u,v); return v+q[3]*t+np.cross(u,t)
def qi(q): return np.array([-q[0],-q[1],-q[2],q[3]])
S=lambda a,b,x:(lambda t:t*t*(3-2*t))(min(1,max(0,(x-a)/(b-a))))

def rest(sp):
    T=sp['trunk'];N=sp['neck'];H=sp['head'];JW=sp['jaw'];t=sp['tail'];J=sp['joints'];U=sp.get('u',1.)
    ty=lambda f:float(np.interp(f,[p[1] for p in T],[p[0] for p in T]))+.04*U
    hp=J['h']['hp']; wi=J['f']['wi']; L=wi[1]-hp[1]; r={'root':(0,hp[0],hp[1])}
    for b,k in(('spine1',.30),('spine2',.58),('chest',.86)): f=hp[1]+L*k; r[b]=(0,ty(f),f)
    P=np.array([(a,b) for a,b,_,_ in N]); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; at=lambda q:tuple(np.array([np.interp(q*d[-1],d,P[:,i]) for i in(0,1)]))
    r['neck1']=(0,*at(.22)); r['neck2']=(0,*at(.62)); r['head']=(0,*at(.97))
    r['jaw']=(0,JW[0][0]+.2*JW[0][3],JW[0][1]-.01*U); e=sp.get('ear')
    for s_,m in(('L',1),('R',-1)):
        r['ear'+s_]=(m*e['base'][0],e['base'][1],e['base'][2]) if e else (m*.2,.9,2.2)
        j=J['f'];x=sp['xf']; r[f'f{s_}0']=(m*x[0]*.8,wi[0]-.05*U,wi[1]); r[f'f{s_}1']=(m*x[0],*j['sh']); r[f'f{s_}2']=(m*x[1],*j['el']); r[f'f{s_}3']=(m*x[2],*j['ca']); r[f'f{s_}4']=(m*x[2],*j['fe'])
        j=J['h'];x=sp['xh']; r[f'h{s_}1']=(m*x[0],*j['hp']); r[f'h{s_}2']=(m*x[1],*j['st']); r[f'h{s_}3']=(m*x[2],*j['hk']); r[f'h{s_}4']=(m*x[2],*j['fe'])
    r['tail1']=(0,t[0][0],t[0][1]); k=max(1,len(t)//2); r['tail2']=(0,t[k][0],t[k][1])
    return np.array([r[b] for b in BONES],float)

PI=[BI[PAR[b]] if PAR[b] else -1 for b in BONES]
class Rig:
    def __init__(s,sp):
        s.sp=sp;s.R=rest(sp);s.O=np.array([s.R[i]-(s.R[p] if p>=0 else 0) for i,p in enumerate(PI)]); s.cr=sp.get('u',1.)>1
        J=sp['joints']; s.foot={'f':np.array(J['f']['ho'])-np.array(J['f']['fe']),'h':np.array(J['h']['ho'])-np.array(J['h']['fe'])}
        s.reset()
    def reset(s): s.sol={l:[0.,0.] for l in('fL','fR','hL','hR')}
    def pose(s): return {'q':[np.array([0,0,0,1.])]*len(BONES),'t':s.R[0].copy()}
    def set(s,p,b,q): p['q'][BI[b]]=qm(q,p['q'][BI[b]])
    def fk(s,p):
        G=[];P=[]
        for i,pa in enumerate(PI):
            if pa<0: G.append(p['q'][i]);P.append(p['t'])
            else: G.append(qm(G[pa],p['q'][i]));P.append(P[pa]+qv(G[pa],s.O[i]))
        return G,np.array(P)
    def leg(s,p,l,target,swing,pitch):
        """target: posição (y,f) do casco no mundo do modelo; pitch: inclinação do casco (0=repouso, + = ponta para trás)"""
        k=l[0]; ids=[BI[l+str(i)] for i in((1,2,3,4) if True else ())]; top=BI['chest'] if k=='f' else 0
        G,P=s.fk(p); g=G[top]
        ft=s.foot[k]; ca,sa=math.cos(pitch),math.sin(pitch); fo=np.array([ft[0]*ca-ft[1]*sa,ft[0]*sa+ft[1]*ca])   # casco girado
        fet=np.array([0,target[0]-fo[0],target[1]-fo[1]])
        up=BI[l+'0'] if k=='f' else ids[0]
        base=P[up]; loc=qv(qi(g),np.array([base[0],fet[1],fet[2]])-base)[1:]    # alvo no referencial do tronco, relativo à raiz do membro
        O=[s.O[i][1:] for i in ids]
        sw=swing
        if k=='f': pat=np.array([-.6+.25*sw,.6+.55*sw,-1.45*sw])
        else: pat=np.array([.6-.05*sw,-1.12-.03*sw,.52+.43*sw])
        rot=lambda v,a:np.array([v[0]*math.cos(a)+v[1]*math.sin(a),v[1]*math.cos(a)-v[0]*math.sin(a)])  # +a leva a ponta de baixo para a frente
        def f(a,c):
            if k=='f': sc=.22*a; q=rot(O[0],sc); ang=sc+.78*a+pat[0]*c
            else: q=np.zeros(2); ang=a+pat[0]*c
            q=q+rot(O[1],ang); ang2=ang+pat[1]*c; q=q+rot(O[2],ang2); ang3=ang2+pat[2]*c; return q+rot(O[3],ang3)
        def solve(a,c,nit):
            for _ in range(nit):
                e=loc-f(a,c)
                if e@e<1e-8: break
                h=1e-4; z=f(a,c); J=np.stack([(f(a+h,c)-z)/h,(f(a,c+h)-z)/h],1); d=np.linalg.solve(J.T@J+np.eye(2)*1e-3,J.T@e); d=np.clip(d,-.2,.2); a=float(np.clip(a+d[0],-1.25,1.25));c=float(np.clip(c+d[1],-.85,2.0))
            e=loc-f(a,c); return a,c,math.sqrt(e@e)
        a,c,er=solve(*s.sol[l],12)
        if er>.012:
            for sd in ((0.,.2),(.5,.4),(-.5,.4),(.3,1.2),(-.3,1.2),(.7,0.),(-.7,0.)):
                a2,c2,e2=solve(*sd,16)
                if e2<er-.004: a,c,er=a2,c2,e2
        s.sol[l]=[a,c]
        rx=lambda v:qx(-v)
        if k=='f': p['q'][BI[l+'0']]=rx(.22*a); p['q'][ids[0]]=rx(.78*a+pat[0]*c)
        else: p['q'][ids[0]]=rx(a+pat[0]*c)
        p['q'][ids[1]]=rx(pat[1]*c); p['q'][ids[2]]=rx(pat[2]*c)
        tot=(a+pat.sum()*c); gp=2*math.atan2(g[0],g[3])
        p['q'][ids[3]]=qx(pitch-gp+tot)
        return np.linalg.norm(loc-f(a,c))

LEGS=('hL','fL','hR','fR')
def gait(rg,ph,duty,stride,period,lift,n=None,bob=.012,pitch=0.,flex=0.,yaw=.03,roll=.02,low=0.,neck=0.,head=0.,nb=.03,tailup=0.,trot=False,fold=1.,jaw=0.):
    """Ciclo de passada: ph fase de cada pata (hL,fL,hR,fR), duty fração em apoio."""
    fps=30; n=n or max(10,int(round(period*fps))); J=rg.sp['joints']; out=[]; exc=stride*duty; err=0
    for it in range(2):
        out=[]; err=0
        for i in range(n):
            t=i/n; w=2*math.pi*t; p=rg.pose()
            p['t']=p['t']+np.array([0,-low+bob*math.cos(2*w+(0 if not flex else 0)) if not flex else -low+bob*math.sin(w+1.2),0])
            rg.set(p,'root',qm(qx(pitch*math.sin(w+.4)+flex*.55*math.sin(w+2.4)),qm(qz(roll*math.sin(w)),qy(yaw*math.sin(w)))))
            f=flex*math.sin(w+2.4)
            rg.set(p,'spine1',qx(-f*.6)); rg.set(p,'spine2',qx(-f*.6)); rg.set(p,'chest',qm(qx(-f*.25),qm(qy(-2*yaw*math.sin(w)),qz(-1.6*roll*math.sin(w)))))
            nn=nb*math.sin(2*w+1.) if not flex else nb*math.sin(w+.2)
            rg.set(p,'neck1',qx(neck*.5+nn-pitch*.6*math.sin(w+.4))); rg.set(p,'neck2',qm(qx(neck*.5+nn*.5),qy(yaw*.6*math.sin(w)))); rg.set(p,'head',qm(qx(head-1.5*nn),qy(yaw*.5*math.sin(w)))); rg.set(p,'jaw',qx(jaw))
            rg.set(p,'tail1',qm(qx(-tailup+.06*math.sin(w*2 if not flex else w)),qy(.10*math.sin(w+.6)))); rg.set(p,'tail2',qm(qx(-tailup*.3+.08*math.sin(w)),qy(.16*math.sin(w-.4))))
            for sd in 'LR': rg.set(p,'ear'+sd,qx(-.10*math.sin(w+1)*(1 if flex else .4)-(.5 if flex else 0)*1.0))
            for l,o in zip(LEGS,ph):
                u=(t-o)%1.; j=J[l[0]]['ho']; r=np.array(j,float); r0=r.copy()
                if u<duty:
                    k=u/duty; r[1]=r0[1]+exc*(.5-k); sw=0.; pt=.55*fold*S(.72,1.,k) if l[0]=='f' else .5*fold*S(.7,1.,k); r[0]+=.0
                    y=(math.sin(pt)*.055*rg.sp.get('u',1.)); r[0]=y
                    if k>.9: sw=S(.9,1.35,k)
                else:
                    k=(u-duty)/(1-duty); e=k*k*(3-2*k); e=.35*k+.65*e; r[1]=r0[1]+exc*(-.5+e); r[0]=lift*(math.sin(math.pi*k**.85))**1.15+math.sin(.55*fold)*.055*max(0,1-k*4); sw=math.sin(math.pi*min(1,k*1.05+.02))**.7 if k<.97 else .15
                    pt=fold*(.55*max(0,1-k*3.3)+1.05*math.sin(math.pi*min(1,k**.8))**1.2*(1-.4*(l[0]=='h')))-.18*fold*S(.75,.95,k)*(1-S(.95,1.,k))
                err=max(err,rg.leg(p,l,r,sw,pt))
            out.append(p)
    return out,err

def stand(rg,p,off={},low=0.):
    J=rg.sp['joints']; e=0
    for l in LEGS:
        r=np.array(J[l[0]]['ho'],float); o=off.get(l,(0,0,0,0)); r+=np.array(o[:2]); e=max(e,rg.leg(p,l,r,o[2] if len(o)>2 else 0.,o[3] if len(o)>3 else 0.))
    return e

def reach(rg,ytarget,hdir,chest=.0):
    """pescoço e cabeça para o focinho chegar a ytarget com a cabeça em ângulo hdir com a horizontal (rad, + = para baixo)"""
    sp=rg.sp; nose=np.array([0,sp['head'][-1][0],sp['head'][-1][1]]); hd=np.array(sp['head'][-1][:2])-np.array(sp['head'][1][:2]); h0=math.atan2(-hd[0],hd[1]); best=None
    for a in np.linspace(-.4,3.1,120):
        p=rg.pose(); rg.set(p,'chest',qx(chest)); rg.set(p,'neck1',qx(a*.55)); rg.set(p,'neck2',qx(a*.45)); hh=hdir-h0-a-chest; rg.set(p,'head',qx(hh)); G,P=rg.fk(p); y=(P[BI['head']]+qv(G[BI['head']],nose-rg.R[BI['head']]))[1]
        d=abs(y-ytarget)+.02*abs(a)
        if best is None or d<best[0]: best=(d,a,hh,y)
    return best

def clips(sp):
    rg=Rig(sp)
    if rg.cr: return croc(rg)
    C={}; E={}; g=sp.get('gait','hoof'); cat=g=='cat'; J=sp['joints']; leg=J['f']['el'][0]; k=min(1.,leg/.56)
    def G(name,**a):
        rg.reset(); o,e=gait(rg,**a); C[name]=dict(p=o,loop=True,speed=a['stride']/a['period'],len=a['period']); E[name]=round(float(e),4)
    hop=g=='hop'
    if not hop:
        G('walk',ph=(0,.25,.5,.75),duty=.62,stride=1.18*k**.5,period=1.13*k**.3,lift=.085*k,bob=.008,yaw=.035 if not cat else .05,roll=.02,nb=.035 if not cat else .015,neck=.10 if not cat else .18)
        G('trot',ph=(0,.5,.5,0),duty=.40,stride=1.75*k**.5,period=.68*k**.2,lift=.15*k,bob=.022,yaw=.02,roll=.012,nb=.02,neck=-.02)
        fx={'hoof':.20,'cat':.34,'dog':.30,'bear':.24}.get(g,.2); st={'hoof':3.3,'cat':3.5,'dog':3.4,'bear':2.6}.get(g,3.0)*k**.5
        G('run',ph=(0,.44,.11,.56),duty=.235,stride=st,period=.50 if g!='bear' else .60,lift=.20*k,bob=.05,pitch=.07,flex=fx,yaw=.01,roll=.01,nb=.07,neck=.30 if sp['neck'][-1][0]>1.05 else .05,head=-.12,tailup=.5 if g in('hoof','dog') else .3)
    else:
        G('walk',ph=(0,.45,.03,.50),duty=.60,stride=.95,period=.80,lift=.08,bob=.03,flex=.18,pitch=.05,yaw=.0,roll=0.,nb=.02,fold=.5)
        G('trot',ph=(0,.45,.04,.52),duty=.40,stride=2.2,period=.50,lift=.16,bob=.07,flex=.32,pitch=.08,yaw=0.,roll=0.,nb=.04,fold=.6)
        G('run',ph=(0,.45,.05,.54),duty=.24,stride=4.6,period=.38,lift=.24,bob=.12,flex=.46,pitch=.12,yaw=0.,roll=0.,nb=.06,neck=.1,fold=.7)
    if cat or g=='dog': G('stalk',ph=(0,.25,.5,.75),duty=.68,stride=.80,period=1.5,lift=.07,bob=.004,low=.13,yaw=.05,roll=.02,nb=.01,neck=.55,head=-.35)
    fps=30
    def loop(name,L,fn):
        rg.reset(); n=int(L*fps); o=[];e=0
        for i in range(n):
            t=i/n; p=rg.pose(); d=fn(p,t,2*math.pi*t) or {}; e=max(e,stand(rg,p,d)); o.append(p)
        C[name]=dict(p=o,loop=True,speed=0,len=L); E[name]=round(float(e),4)
    def flick(t,a,w=.05): d=(t-a); return math.exp(-(d/w*2.2)**2) 
    def ears(p,t,k_=1.):
        rg.set(p,'earL',qm(qy(.55*k_*(flick(t,.22)+flick(t,.71,.04))),qx(-.15*flick(t,.24)))); rg.set(p,'earR',qm(qy(-.6*k_*(flick(t,.47)+flick(t,.53,.03))),qx(-.12*flick(t,.5))))
    def idle(p,t,w):
        b=math.sin(w*3); p['t'][1]+=.003*b-.004; p['t'][0]+=.012*math.sin(w); rg.set(p,'chest',qx(.006*b)); rg.set(p,'root',qz(.012*math.sin(w)))
        lk=.38*(S(.10,.18,t)-S(.36,.44,t))-.45*(S(.55,.63,t)-S(.84,.92,t)); rg.set(p,'neck1',qm(qx(.10+.02*b),qy(lk*.35))); rg.set(p,'neck2',qm(qx(.05),qy(lk*.45))); rg.set(p,'head',qm(qx(-.05+.03*math.sin(w*2)),qy(lk*.6)))
        ears(p,t); rg.set(p,'tail1',qy(.25*math.sin(w*4)*(.4+.6*S(.3,.4,t)*(1-S(.7,.8,t))))); rg.set(p,'tail2',qy(.35*math.sin(w*4-.7)*(.4+.6*S(.3,.4,t)*(1-S(.7,.8,t)))))
    loop('idle',9.,idle)
    up=-.10 if sp['neck'][-1][0]>1.05 else -.20
    def alert(p,t,w):
        b=math.sin(w*2); p['t'][1]+=.003*b+.004; rg.set(p,'neck1',qx(up+.01*b)); rg.set(p,'neck2',qx(up*.6)); rg.set(p,'head',qm(qx(-up*1.5+.0*b),qy(.10*math.sin(w)))); rg.set(p,'earL',qy(.18*math.sin(w))); rg.set(p,'earR',qy(-.18*math.sin(w+1))); rg.set(p,'tail1',qx(-.25))
    loop('alert',4.,alert)
    yb=.045; hd=1.15 if sp['neck'][-1][0]>.95 else .95
    if g=='suid': hd=.85
    cp=.34 if leg>.45 else .18; rp=.05
    b=min((reach(rg,yb+.05,hd+q,cp+rp)+(hd+q,) for q in(-.3,-.15,0.,.15,.3)),key=lambda r:r[0]); 
    def graze(p,t,w):
        lift=.10*S(.80,.86,t)*(1-S(.93,.99,t)); sw=math.sin(w); rg.set(p,'root',qx(rp)); rg.set(p,'chest',qx(cp)); p['t'][1]-=.03; rg.set(p,'neck1',qm(qy(.10*sw),qx(b[1]*(.55-lift)))); rg.set(p,'neck2',qm(qy(.08*sw),qx(b[1]*(.45-lift)))); rg.set(p,'head',qm(qx(b[2]+.05*math.sin(w*6)),qy(.10*math.sin(w+1))))
        rg.set(p,'jaw',qx(.10+.10*math.sin(w*9))); ears(p,t); rg.set(p,'tail1',qy(.3*math.sin(w*5))); rg.set(p,'tail2',qy(.4*math.sin(w*5-.7)))
        return {'fL':(0,.07),'fR':(0,-.07)}
    loop('graze',7.,graze); E['graze_y']=round(b[3],3)
    def call(p,t,w):
        o=S(0,.15,t)*(1-S(.85,1,t)); v=math.sin(w*12)*.02*o; rg.set(p,'neck1',qx((up-.12)*o)); rg.set(p,'neck2',qx((up-.10)*o)); rg.set(p,'head',qx((-.25)*o+v)); rg.set(p,'jaw',qx(.42*o*S(.1,.25,t)*(1-S(.7,.85,t))+v)); p['t'][1]+=.01*o*math.sin(w*3); rg.set(p,'chest',qx(-.03*o))
    loop('call',3.,call); C['call']['loop']=False
    # deitado, descansando
    lat=max(a for _,_,a,_ in sp['trunk']); ver=max(q for _,_,_,q in sp['trunk']); ymin=min(y-q for y,_,_,q in sp['trunk']); drop=ymin-.01
    def lie(p,t,w):
        b_=math.sin(w*2); p['t'][1]-=drop-.004*b_; lk=.3*math.sin(w); rg.set(p,'neck1',qm(qx(.05+.01*b_),qy(lk*.4))); rg.set(p,'neck2',qy(lk*.5)); rg.set(p,'head',qm(qx(0),qy(lk*.5))); ears(p,t); rg.set(p,'tail1',qx(.3))
        f=J['f'];h=J['h']; r={}
        for q,s_ in(('fL',0),('fR',.04)): r[q]=(.035,f['el'][1]+.08+s_-f['ho'][1],1.,1.35) if not (cat or g in('dog','bear','hop')) else (.0,f['el'][1]+.30+s_-f['ho'][1],.55,.0)
        for q,s_ in(('hL',0),('hR',.05)): r[q]=(.035 if not cat else 0.,h['st'][1]-.02+s_-h['ho'][1],1.,.9 if not (cat or g in('dog','bear','hop')) else .0)
        return r
    loop('lie',6.,lie)
    # morte: tomba para um dos lados
    for side,nm in((1,'dieL'),(-1,'dieR')):
        rg.reset(); n=int(2.3*fps); o=[]
        for i in range(n+1):
            t=i/fps; p=rg.pose(); hunch=S(0,.12,t)*(1-S(.3,.8,t)); buck=S(.22,.75,t); roll=S(.50,1.22,t); set_=S(1.0,1.75,t); bn=math.exp(-max(0,t-1.22)*7)*math.sin(max(0,t-1.22)*22)*.05*(t>1.22)
            yc=sp['trunk'][3][0]; yr=rg.R[0][1]; low=ymin*.86*buck
            # altura final: lombo de lado, encostado no chão
            y0=rg.R[0][1]-low+.02*hunch; y1=lat*.93; ry=y0+(y1-y0)*S(.6,1.22,t); p['t'][1]=ry+abs(bn)*.3; p['t'][0]=-side*.10*roll; p['t'][2]+=.12*S(.2,1.1,t)
            ang=side*(math.pi/2*1.0*roll-bn); rg.set(p,'root',qm(qz(ang),qx(.10*hunch+.12*buck*(1-roll))))
            # colo mais baixo que a garupa enquanto ajoelha
            rg.set(p,'spine1',qx(-.10*hunch)); rg.set(p,'spine2',qx(.10*hunch)); 
            nk=side*(.16*set_); rg.set(p,'neck1',qm(qx(.35*buck*(1-roll)-.25*hunch+.10*roll),qy(nk*0)));
            # de lado, "para baixo" é o eixo x local: o pescoço cai girando em y
            rg.set(p,'neck1',qy(side*(.24*set_-.35*S(.6,1.,t)*(1-S(1.,1.4,t))))); rg.set(p,'neck2',qm(qx(.12*set_),qy(side*(.10*set_)))); rg.set(p,'head',qm(qx(.15*buck*(1-roll)-.10*set_),qy(side*(-.16*set_)))); rg.set(p,'jaw',qx(.16*set_))
            rg.set(p,'tail1',qx(.35*roll)); 
            for sd in 'LR': rg.set(p,'ear'+sd,qx(-.35*set_))
            kick=.10*math.sin(t*17)*S(.9,1.1,t)*(1-S(1.4,2.1,t))
            for l in LEGS:
                fr=l[0]=='f'; c=(.95*buck*(1-.72*S(.8,1.5,t)))+(.10 if l[1]=='L' else -.05)*roll; m=1. if l[1]=='L' else -1.
                if fr: v=(.10*buck-.05*roll,-.35*c+.15*roll+kick,1.1*c-.1*roll,-1.4*c,.7*c+.35*roll); nm_=(l+'0',l+'1',l+'2',l+'3',l+'4')
                else: v=(.30*c-.20*roll+kick,-1.1*c+.18*roll,1.05*c-.1*roll,-.3*c-.3*roll); nm_=(l+'1',l+'2',l+'3',l+'4')
                for b_,q in zip(nm_,v): rg.set(p,b_,qx(-q))
                # de lado, a pata de cima cai até o chão
                topside=(m*side)>0
                rg.set(p,l+'1',qz(-side*(.20 if topside else -.04)*set_*(1 if True else 0)))
            o.append(p)
        C[nm]=dict(p=o,loop=False,speed=0,len=2.3)
    # ataque: bote (carnívoros) ou cabeçada
    rg.reset(); n=int(.8*fps); o=[]
    for i in range(n+1):
        t=i/n; p=rg.pose(); a=S(0,.3,t)*(1-S(.3,.45,t)); h=S(.3,.45,t)*(1-S(.6,1.,t))
        if g in('hoof','suid'): p['t'][2]+=-.10*a+.22*h; rg.set(p,'root',qx(.06*a-.06*h)); rg.set(p,'neck1',qx(.55*a-.25*h)); rg.set(p,'neck2',qx(.35*a-.3*h)); rg.set(p,'head',qx(.35*a-.55*h)); d={'fL':(.0,.10*h),'fR':(.0,.10*h)}
        else: p['t'][2]+=-.12*a+.30*h; p['t'][1]+=-.10*a+.10*h; rg.set(p,'root',qx(.0*a-.30*h)); rg.set(p,'neck1',qx(-.1*a+.15*h)); rg.set(p,'head',qx(-.1*a+.10*h)); rg.set(p,'jaw',qx(.6*(a+h))); d={'fL':(.45*h,.38*h,h,-.5*h),'fR':(.36*h,.30*h,h,-.5*h)}
        stand(rg,p,d); o.append(p)
    C['attack']=dict(p=o,loop=False,speed=0,len=.8)
    return rg,C,E

def croc(rg):
    C={};fps=30;U=4.;lat=.85
    def leg(p,l,yaw,liftv,c=0.):
        m=1. if l[1]=='L' else -1.; b1=l+'1'
        # guinada do membro em torno do eixo vertical; levantar = girar em z para fora
        rg.set(p,b1,qm(qy(-m*yaw*(1)),qz(m*liftv))); rg.set(p,l+'4',qx(.5*liftv+c))
    def cyc(name,period,amp,lift,und,low,stride,jaw=0.):
        n=int(period*fps); o=[]
        for i in range(n):
            t=i/n;w=2*math.pi*t;p=rg.pose(); p['t'][1]+=-low+.02*math.sin(2*w); rg.set(p,'root',qy(und*math.sin(w)))
            for b,k,a in(('spine1',.6,.5),('spine2',1.1,.5),('chest',1.6,.5),('neck1',2.0,-.35),('neck2',2.2,-.45),('head',2.4,-.5)): rg.set(p,b,qy(-und*a*math.sin(w+k*.4)))
            rg.set(p,'tail1',qy(und*1.6*math.sin(w-.9))); rg.set(p,'tail2',qy(und*2.4*math.sin(w-1.9))); rg.set(p,'jaw',qx(jaw))
            for l,ph in zip(LEGS,(0,.5,.5,0)):
                u=(t-ph)%1.
                if u<.6: k=u/.6; leg(p,l,amp*(1-2*k),0.)
                else: k=(u-.6)/.4; leg(p,l,amp*(-1+2*k*k*(3-2*k)),lift*math.sin(math.pi*k))
            o.append(p)
        C[name]=dict(p=o,loop=True,speed=stride/period,len=period)
    cyc('walk',1.7,.42,.30,.09,.0,1.7); cyc('trot',.95,.50,.34,.12,-.02,2.1); cyc('run',.55,.60,.40,.16,-.05,2.7,.05)
    def loop(name,L,fn,lp=True):
        n=int(L*fps);o=[]
        for i in range(n): t=i/n;p=rg.pose();fn(p,t,2*math.pi*t);o.append(p)
        C[name]=dict(p=o,loop=lp,speed=0,len=L)
    def base(p,t,w,low=.10):
        p['t'][1]-=low+.012*math.sin(w*2); rg.set(p,'tail1',qy(.18)); rg.set(p,'tail2',qy(.35+.05*math.sin(w)))
        for l in LEGS: leg(p,l,.1,.16*low/.1)
    loop('idle',8.,lambda p,t,w:(base(p,t,w),rg.set(p,'jaw',qx(.28*S(.2,.3,t)*(1-S(.8,.9,t))))))
    loop('alert',4.,lambda p,t,w:(base(p,t,w,.04),rg.set(p,'neck1',qx(-.10)),rg.set(p,'head',qm(qx(-.05),qy(.12*math.sin(w))))))
    loop('graze',6.,lambda p,t,w:(base(p,t,w),rg.set(p,'jaw',qx(.12+.12*math.sin(w*4))),rg.set(p,'head',qy(.15*math.sin(w)))))
    loop('lie',6.,lambda p,t,w:base(p,t,w,.12)); loop('call',3.,lambda p,t,w:(base(p,t,w,.05),rg.set(p,'neck1',qx(-.22*S(0,.2,t)*(1-S(.8,1,t)))),rg.set(p,'jaw',qx(.40*S(.1,.25,t)*(1-S(.75,.9,t))))),False)
    def swim(p,t,w):
        for b,k,a in(('spine1',.4,.3),('spine2',.8,.3),('chest',1.2,.3),('neck1',1.6,-.3),('head',1.8,-.4)): rg.set(p,b,qy(-.10*a*math.sin(w+k)))
        rg.set(p,'tail1',qy(.32*math.sin(w-.9))); rg.set(p,'tail2',qy(.55*math.sin(w-2.)))
        for l in LEGS: m=1. if l[1]=='L' else -1.; rg.set(p,l+'1',qy(m*1.0)); rg.set(p,l+'2',qx(.5))
    loop('swim',1.6,swim); C['swim']['speed']=2.2
    for side,nm in((1,'dieL'),(-1,'dieR')):
        n=int(1.8*fps);o=[]
        for i in range(n+1):
            t=i/fps;p=rg.pose();k=S(0,.6,t);th=math.sin(t*16)*S(0,.2,t)*(1-S(.5,1.5,t)); p['t'][1]-=.13*k; rg.set(p,'root',qz(side*.10*k)); rg.set(p,'spine2',qy(.12*th)); rg.set(p,'neck1',qy(.25*th+side*.14*k)); rg.set(p,'jaw',qx(.10*k+.2*abs(th))); rg.set(p,'tail1',qy(-.4*th+side*.2*k)); rg.set(p,'tail2',qy(-.7*th+side*.4*k))
            for l in LEGS: leg(p,l,(-.45 if l[0]=='h' else .3)*k,.22*k)
            o.append(p)
        C[nm]=dict(p=o,loop=False,speed=0,len=1.8)
    n=int(.7*fps);o=[]
    for i in range(n+1): t=i/n;p=rg.pose();a=S(0,.35,t)*(1-S(.35,.5,t));h=S(.35,.5,t)*(1-S(.6,1.,t));p['t'][2]+=-.2*a+.9*h; rg.set(p,'neck1',qm(qy(.35*a-.35*h),qx(-.15*(a+h)))); rg.set(p,'jaw',qx(.65*S(.1,.35,t)*(1-S(.47,.55,t)))); rg.set(p,'tail1',qy(-.4*a+.5*h)); [leg(p,l,.3*a-.4*h,0.) for l in LEGS]; o.append(p)
    C['attack']=dict(p=o,loop=False,speed=0,len=.7)
    return rg,C,{}
