"""Desenha as texturas de folhagem (RGBA) e copia as fotográficas livres. Saída: assets/plants/leaf_*.png, bark_*.jpg"""
import os,sys,math,numpy as np
from PIL import Image,ImageDraw,ImageFilter
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/plants/'); K=3; rng=np.random.default_rng(7)
EZ='/opt/tx/ez/'; WB='/opt/src/webots/projects/objects/trees/protos/textures/'
class Cv:
    def __init__(s,w,h): s.w,s.h=w,h; s.im=Image.new('RGBA',(w*K,h*K),(0,0,0,0)); s.d=ImageDraw.Draw(s.im)
    def poly(s,P,c): s.d.polygon([(float(x)*K,float(y)*K) for x,y in P],fill=tuple(int(np.clip(v,0,255)) for v in c)+(255,))
    def line(s,a,b,w,c): s.d.line([(a[0]*K,a[1]*K),(b[0]*K,b[1]*K)],fill=tuple(int(np.clip(v,0,255)) for v in c)+(255,),width=max(1,int(round(w*K))))
    def leaf(s,p,d,L,W,c,k=1.5,mid=None):
        """folha: base p, direção d (unitária), comprimento L, largura W"""
        p=np.array(p,float);d=np.array(d,float);n=np.array([-d[1],d[0]]);t=np.linspace(0,1,9); w=W/2*np.sin(np.pi*t**(1/k))**.9; A=p+np.outer(t*L,d); s.poly(np.vstack([A+w[:,None]*n,(A-w[:,None]*n)[::-1]]),c)
        if mid is not None: s.line(p,p+d*L*.95,max(.5,W*.07),mid)
    def save(s,name,pad=None):
        a=np.array(s.im.resize((s.w,s.h),Image.LANCZOS)).astype(np.float32); al=a[...,3:4]/255; bleed(a); Image.fromarray(np.clip(a,0,255).astype('u1')).save(OUT+f'leaf_{name}.png'); print(name,s.w,s.h,'cobertura %.2f'%al.mean())
def bleed(a,n=9):
    """espalha a cor da folha para fora do recorte: evita borda escura nos mips"""
    al=a[...,3]/255; c=a[...,:3]*(al>.35)[...,None]; m=(al>.35).astype(np.float32); L=[(c,m)]
    while min(c.shape[:2])>2:
        h,w=c.shape[0]//2*2,c.shape[1]//2*2; c=(c[:h:2,:w:2]+c[1:h:2,:w:2]+c[:h:2,1:w:2]+c[1:h:2,1:w:2])/4; m=(m[:h:2,:w:2]+m[1:h:2,:w:2]+m[:h:2,1:w:2]+m[1:h:2,1:w:2])/4; L.append((c,m))
    C,M=L[-1]
    for c,m in L[-2::-1]:
        U=np.repeat(np.repeat(C/np.maximum(M,1e-6)[...,None],2,0),2,1)[:c.shape[0],:c.shape[1]]; U=np.pad(U,((0,c.shape[0]-U.shape[0]),(0,c.shape[1]-U.shape[1]),(0,0)),mode='edge'); C=np.where(m[...,None]>.02,c,U*1.); M=np.where(m>.02,m,1.)
    a[...,:3]=np.where((al>.35)[...,None],a[...,:3],C/np.maximum(M,1e-6)[...,None])
rot=lambda d,a:np.array([d[0]*math.cos(a)-d[1]*math.sin(a),d[0]*math.sin(a)+d[1]*math.cos(a)])
j=lambda c,a=.12:np.array(c)*(1+rng.normal(0,a))

def abeto():
    c=Cv(1024,1024)
    def twig(p,d,L,nl,tone):
        n=int(L/3.1); d=np.array(d,float); bend=rng.normal(0,.10)
        pts=[np.array(p,float)]
        for i in range(n): pts.append(pts[-1]+rot(d,bend*i/n)*L/n)
        for i in range(0,n): c.line(pts[i],pts[i+1],2.4*(1-i/n)+.8,j((74,52,34)))
        for i in range(1,n+1):
            t=i/n; q=pts[i]; dd=rot(d,bend*t); ln=nl*(1-.55*t**4)*(.55+.45*min(1,t*6))
            for s in(-1,1,-1,1):
                a=s*rng.uniform(.45,1.05); g=np.array([44,66,34])*(.75+.55*t)+np.array([22,26,8])*(t**2)*rng.random(); c.line(q,q+rot(dd,a)*ln*rng.uniform(.75,1.1),1.55,j(g*tone,.16))
    top=np.array([512,18.]);bot=np.array([512,1016.]); T=[]
    for i in range(30):
        t=i/29; y=1016-(t**.92)*940; ln=(350*np.interp(t,[0,.12,.35,1],[.40,.85,1.,.10]))
        for s in(-1,1): T.append((rng.random(),(512+rng.normal(0,3),y),s,ln*rng.uniform(.82,1.1),t))
    T.sort()
    for _,p,s,ln,t in T:
        a=s*np.interp(t,[0,1],[1.12,.62]); d=rot(np.array([0,-1.]),a); tone=rng.uniform(.72,1.12)
        if ln>120:
            for q in range(int(ln/52)):
                f=.28+q*52/ln; 
                if f<.92: b=np.array(p)+d*ln*f; twig(b,rot(d,rng.choice([-1,1])*.62),ln*(1-f)*.62+16,17,tone*.95)
        twig(p,d,ln,19,tone)
    twig((512,1016),(0,-1),985,20,1.05); c.save('abeto')
def acacia():
    c=Cv(1024,1024)
    def pin(p,d,L,tone):
        n=9; c.line(p,np.array(p)+np.array(d)*L,1.6,(88,84,44))
        for i in range(n):
            q=np.array(p)+np.array(d)*L*(.14+.86*i/(n-1)); l=L*.36*np.sin(np.pi*(.25+.6*i/n))
            for s in(-1,1):
                e=rot(np.array(d),s*1.05); m=11
                for k in range(1,m+1):
                    b=q+e*l*k/m; w=l*.21*np.sin(np.pi*(.2+.75*k/m)); g=np.array([104,118,56])*rng.uniform(.72,1.16)*tone
                    for s2 in(-1,1): c.leaf(b,rot(e,s2*1.15),w,3.6,g)
    def stem(p,d,L,lv,w):
        n=max(4,int(L/30)); q=np.array(p,float); d=np.array(d,float); al=1
        for i in range(n):
            d=rot(d,rng.normal(0,.10)-(.35*math.atan2(d[0],-d[1]) if lv==2 else 0)); e=q+d*L/n; c.line(q,e,w*(1-.6*i/n),j((104,86,66))); q=e; al=-al
            if lv>0 and i%2==0 and i<n-1: stem(q,rot(d,al*rng.uniform(.6,.95)),L*rng.uniform(.38,.52)*(1-.4*i/n),lv-1,w*.6)
            if lv<2 or i>n*.3: Q.append((q.copy(),rot(d,-al*rng.uniform(.5,1.1)),rng.uniform(78,108)*(1-.12*(2-lv))))
            if rng.random()<.45: c.line(q,q+rot(d,rng.choice([-1,1])*1.2)*20,1.3,(214,204,186))
        Q.append((q,d,90.))
    Q=[]; stem((512,1015),(0,-1),820,2,7); rng.shuffle(Q) if False else None
    for p,d,L in Q: 
        if 60<p[0]<964 and p[1]>70: pin(p,d,L,rng.uniform(.75,1.12))
    c.save('acacia')
def pinnate(name,w,h,n,shape,lw,col,ang,droop=.0,stem=(96,104,48),serr=False):
    c=Cv(w,h); cx=w/2; L=h-18
    for i in range(n):
        t=(i+.5)/n; y=h-8-L*t; ln=shape(t)*w/2
        for s in(-1,1):
            a=s*np.interp(t,[0,1],ang)+rng.normal(0,.04); d=rot(np.array([0,-1.]),a); p=np.array([cx,y]); tone=rng.uniform(.70,1.12)
            if serr:
                m=max(4,int(ln/9)); c.line(p,p+d*ln,1.5,np.array(col)*.8)
                for k in range(m):
                    f=(k+.4)/m; b=p+d*ln*f; ll=ln*.17*(1-f)**.6+3.5
                    for s2 in(-1,1): c.leaf(b,rot(d,s2*1.0),ll*1.25,ll*.62,np.array(col)*tone*rng.uniform(.85,1.12),1.2)
            else:
                q=p;pts=[p]; dd=d
                for k in range(7): dd=rot(dd,s*droop/7); q=q+dd*ln/7; pts.append(q)
                pts=np.array(pts); tt=np.linspace(0,1,8); nn=np.array([-d[1],d[0]]); ww=lw*np.sin(np.pi*np.clip(tt*.92+.08,0,1))**.7; c.poly(np.vstack([pts+ww[:,None]/2*nn,(pts-ww[:,None]/2*nn)[::-1]]),np.array(col)*tone); c.line(pts[0],pts[5],1.,np.array(col)*tone*1.25)
    c.line((cx,h),(cx,h-L*.6),5.,stem); c.line((cx,h-L*.55),(cx,16),2.8,stem); c.save(name)
def taboa():
    c=Cv(512,1024)
    for i in range(46):
        x=rng.uniform(150,362); h=rng.uniform(.62,.97)*1000; le=rng.normal(0,.10)*h+(x-256)*.35; w=rng.uniform(7,12); t=np.linspace(0,1,14); X=x+le*t**2.2; Y=1022-h*t; ww=w*(1-t)**.45; g=np.array([104,122,54])*rng.uniform(.62,1.15)
        if rng.random()<.22: g=np.array([158,136,78])*rng.uniform(.75,1.1)
        if rng.random()<.25: k=rng.integers(7,11); X[k:]=X[k]+(X[k:]-X[k])*1.+np.sign(le+1e-3)*(np.arange(14-k))*22; Y[k:]=Y[k]+np.arange(14-k)*18
        for q in range(13): c.poly([(X[q]-ww[q]/2,Y[q]),(X[q]+ww[q]/2,Y[q]),(X[q+1]+ww[q+1]/2,Y[q+1]),(X[q+1]-ww[q+1]/2,Y[q+1])],g*(.62+.5*t[q]))
    for i in range(6):
        x=rng.uniform(190,322); h=rng.uniform(.72,.93)*1000; le=rng.normal(0,.05)*h; t=np.linspace(0,1,12); X=x+le*t**2; Y=1022-h*t
        for q in range(11): c.line((X[q],Y[q]),(X[q+1],Y[q+1]),4,(140,132,78))
        a=np.array([X[8],Y[8]]);b=np.array([X[10],Y[10]]); c.line(a,b,17,(92,54,28)); c.line(a+[-4,0],b+[-4,0],5,(122,76,42)); c.line(b,b+(b-a)*.35,3,(150,130,84))
    c.save('taboa')
def pacova():
    c=Cv(512,1024); t=np.linspace(0,1,60); w=205*np.sin(np.pi*np.clip(t*.93+.05,0,1)**.8)**.75; Y=1016-t*1000
    c.poly(np.vstack([np.c_[256-w,Y],np.c_[256+w,Y][::-1]]),(72,112,38))
    for i in range(150):
        f=rng.uniform(.03,.97); y=1016-f*1000; wd=np.interp(f,t,w); s=rng.choice([-1,1]); g=np.array([78,120,42])*rng.uniform(.80,1.20); c.line((256,y),(256+s*wd*.98,y-wd*.42),rng.uniform(1.5,6),g)
    er=Cv(512,1024)
    for i in range(15):
        f=rng.uniform(.12,.92); y=1016-f*1000; wd=np.interp(f,t,w); s=rng.choice([-1,1]); l=rng.uniform(.25,.8); a=np.array([256+s*wd*1.04,y-wd*.46]); b=np.array([256+s*wd*(1-l),y-wd*.42*(1-l)]); th=rng.uniform(5,16); er.poly([a+[0,-th],a+[0,th],b],(0,0,0))
    a=np.array(c.im); a[np.array(er.im)[...,3]>0]=0; c.im=Image.fromarray(a); c.d=ImageDraw.Draw(c.im); c.line((256,1022),(256,300),9,(150,166,84)); c.line((256,300),(256,20),5,(140,160,80)); c.save('pacova')
def ipe(name,col,core):
    c=Cv(1024,1024); Q=[]
    def stem(p,d,L,lv,w):
        n=6; q=np.array(p,float); d=np.array(d,float); al=1
        for i in range(n):
            d=rot(d,rng.normal(0,.13)); e=q+d*L/n; c.line(q,e,w*(1-.55*i/n),j((98,84,72))); q=e; al=-al
            if lv>0 and i>0: stem(q,rot(d,al*rng.uniform(.5,.9)),L*rng.uniform(.42,.58)*(1-.35*i/n),lv-1,w*.6)
        Q.append(q)
    stem((512,1015),(0,-1),720,2,9)
    for q in sorted(Q,key=lambda e:e[1]):
        if not(70<q[0]<954 and 70<q[1]<985): continue
        R=rng.uniform(48,72); F=[(rng.uniform(0,6.28),math.sqrt(rng.random())*R) for _ in range(20)]
        for a,r in sorted(F,key=lambda e:-e[1]):
            p=q+np.array([math.cos(a),math.sin(a)])*r; sz=rng.uniform(17,25); tone=rng.uniform(.80,1.12)*(1.04-.25*(p[1]-q[1])/R*.5); b=rng.uniform(0,6.28)
            for k in range(5): c.leaf(p,(math.cos(b+k*1.2566),math.sin(b+k*1.2566)),sz,sz*.86,np.array(col)*tone*rng.uniform(.93,1.06),.9)
            c.d.ellipse([(p[0]-4)*K,(p[1]-4)*K,(p[0]+4)*K,(p[1]+4)*K],fill=core+(255,))
    c.save(name)
def flor(name,col,core):
    c=Cv(512,512)
    for i in range(26): x=rng.uniform(190,322); h=rng.uniform(120,300); le=rng.normal(0,.35)*h; c.leaf((x,510),rot(np.array([0,-1.]),math.atan2(le,h)),h,9,j((82,108,42)))
    for i in range(13):
        x=rng.uniform(200,312); h=rng.uniform(210,455); X=x+(x-256)*rng.uniform(.4,1.7); q=np.array([X,510-h]); c.line((x,510),q,3,(96,116,56)); r=rng.uniform(17,26); sq=rng.uniform(.45,.95)
        for k in range(13): a=k/13*6.283; c.leaf(q,np.array([math.cos(a),math.sin(a)*sq]),r,7.5,np.array(col)*rng.uniform(.86,1.05),.9)
        c.d.ellipse([(q[0]-6)*K,(q[1]-6*sq)*K,(q[0]+6)*K,(q[1]+6*sq)*K],fill=core+(255,))
    c.save(name)
def aguape():
    c=Cv(1024,512)       # esquerda: folha arredondada; direita: espiga de flores
    c.leaf((256,505),(0,-1),230,34,(118,146,66),1.2); t=np.linspace(0,2*np.pi,40); c.poly(np.c_[256+190*np.sin(t),190-170*np.cos(t)*(1-.12*np.sin(t)**2)],(74,124,44))
    for i in range(26): a=rng.uniform(-1.25,1.25); p=np.array([256,350.]); q=p+np.array([math.sin(a)*185,-300*math.cos(a*.8)]); c.line(p,(p+q)/2+[math.sin(a)*22,0],2.4,np.array([92,144,56])*rng.uniform(.9,1.15)); c.line((p+q)/2+[math.sin(a)*22,0],p+(q-p)*.86,1.8,np.array([92,144,56])*rng.uniform(.9,1.15))
    c.line((768,510),(768,90),12,(104,136,60))
    for i in range(34):
        f=i/33; a=rng.uniform(0,6.28); q=np.array([768+math.cos(a)*(78*(1-f*.55)),330-f*285]); b=rng.uniform(0,6.28); tn=rng.uniform(.85,1.12)
        for k in range(6): c.leaf(q,(math.cos(b+k*1.047),math.sin(b+k*1.047)*.85),36,23,np.array([158,132,206])*tn,.95)
        c.d.ellipse([(q[0]-6)*K,(q[1]-6)*K,(q[0]+6)*K,(q[1]+6)*K],fill=(232,206,90,255))
    c.save('aguape')
def vitoria():
    S=1024; y,x=np.mgrid[0:S,0:S]; x=(x-S/2)/(S/2);y=(y-S/2)/(S/2); r=np.hypot(x,y);a=np.arctan2(y,x); n=np.array(Image.fromarray((rng.random((64,64))*255).astype('u1')).resize((S,S),Image.BICUBIC))/255.; v=np.abs(np.mod(a/(2*np.pi)*22,1)-.5)*2; vein=np.clip(1-(1-v)*22*r,0,1)*0+np.clip((v-.93)*16,0,1)*np.clip(r*2.4,0,1); cc=np.clip((np.abs(np.mod(r*9+.5*n,1)-.5)*2-.90)*9,0,1)*.5
    g=np.array([92,132,52])*(.78+.4*n)[...,None]; g=g*(1-.35*r[...,None]**3); g=g+(np.array([150,170,92])-g)*np.clip(vein+cc*.6,0,1)[...,None]*.55; rim=np.clip((r-.93)*22,0,1)[...,None]; g=g*(1-rim)+np.array([150,84,62])*rim; al=(r<.985)*255.
    Image.fromarray(np.dstack([np.clip(g,0,255),al]).astype('u1')).save(OUT+'leaf_vitoria.png'); print('vitoria')
def capim(name,col,dry,seedh,n=300,lean=.13,spread=.40):
    """touceira em cartão para relva distante"""
    c=Cv(512,512)
    for q in range(n):
        x=256+rng.normal(0,spread*.5)*512*.8; x=np.clip(x,24,488); h=rng.uniform(.38,.97)*505*(1-.55*(abs(x-256)/256)**1.5); le=rng.normal(0,lean)*512+(x-256)*.25; t=np.linspace(0,1,9); X=x+le*t**2; Y=511-h*t; w=rng.uniform(2.6,5.4); ww=w*(1-t)**.7; g=np.array(dry if rng.random()<.25 else col)*rng.uniform(.62,1.14)
        for i in range(8): c.poly([(X[i]-ww[i]/2,Y[i]),(X[i]+ww[i]/2,Y[i]),(X[i+1]+ww[i+1]/2,Y[i+1]),(X[i+1]-ww[i+1]/2,Y[i+1])],g*(.55+.55*t[i]))
        if seedh and rng.random()<.30:
            p=np.array([X[-1],Y[-1]]); d=np.array([X[-1]-X[-2],Y[-1]-Y[-2]]); d/=np.linalg.norm(d)+1e-6
            for i in range(9): c.leaf(p-d*i*5,rot(d,(-1)**i*.5),9,3.4,np.array([196,168,112])*rng.uniform(.8,1.1))
    c.save(name)
def faixa(name,col,dry,ponta,n=620,secas=.25,semente=.10,alto=(.30,.98),lean=.16):
    """capim contínuo em faixa larga: emenda dos lados, denso embaixo e ralo em cima, para o campo parecer fechado"""
    W,H=1024,512; c=Cv(W,H); r=np.random.default_rng(23); L=[]
    for q in range(n): L.append((r.random()**1.35,r.uniform(0,W)))
    L.sort(key=lambda k:-k[0])      # as altas ficam atrás
    for u,x in L:
        h=(alto[0]+(alto[1]-alto[0])*u*r.uniform(.86,1.))*H*.985; le=r.normal(0,lean)*h*(.5+.8*u)+r.normal(0,8); t=np.linspace(0,1,10); X=x+le*t**1.9; Y=H-h*(t-.06*abs(le)/H*t**3); w=r.uniform(2.8,5.6); ww=w*(1-t**1.6)**.8+.35; se=r.random()<secas; g=np.array(dry if se else col)*r.uniform(.70,1.16)*(.74+.30*(1-u) if not se else 1.); po=np.array(ponta)*r.uniform(.85,1.1); sd=u>.55 and r.random()<semente
        for of in(-W,0,W):
            if x+of+abs(le)+12<0 or x+of-abs(le)-12>W: continue
            for i in range(9): k=(t[i]+t[i+1])/2; m=np.clip((k-.55)/.45,0,1)**1.4*.55; c.poly([(X[i]-ww[i]/2+of,Y[i]),(X[i]+ww[i]/2+of,Y[i]),(X[i+1]+ww[i+1]/2+of,Y[i+1]),(X[i+1]-ww[i+1]/2+of,Y[i+1])],(g*(1-m)+po*m)*(.50+.58*k**.7))
            if sd:
                p=np.array([X[-1]+of,Y[-1]]); d=np.array([X[-1]-X[-2],Y[-1]-Y[-2]]); d/=np.linalg.norm(d)+1e-6
                for i in range(11): c.leaf(p-d*(i*4.6-10),rot(d,(-1)**i*r.uniform(.25,.6)),r.uniform(7,11),3.0,np.array(ponta)*r.uniform(.72,1.12))
    c.save(name)
def photo(src,name,mul=(1,1,1),sat=1.,size=1024,gam=1.):
    a=np.array(Image.open(src).convert('RGBA').resize((size,size),Image.LANCZOS)).astype(np.float32); c=(a[...,:3]/255)**gam*np.array(mul)*255; l=c@np.array([.3,.55,.15]); a[...,:3]=np.clip(l[...,None]+(c-l[...,None])*sat,0,255); bleed(a); Image.fromarray(a.astype('u1')).save(OUT+f'leaf_{name}.png'); print(name,'foto')
def ramo(src,name,mul=(1,1,1),sat=1.,gam=1.,esc=.50,n=11,abre=58,cor=(96,78,56),seed=5,larg=1.):
    """galho cheio: vários raminhos fotografados presos num galho só, para a folha ficar do tamanho certo na árvore"""
    from PIL import ImageFilter
    a=np.array(Image.open(src).convert('RGBA').resize((1024,1024),Image.LANCZOS)).astype(np.float32); c=(a[...,:3]/255)**gam*np.array(mul)*255; l=c@np.array([.3,.55,.15]); a[...,:3]=np.clip(l[...,None]+(c-l[...,None])*sat,0,255); bleed(a)
    ys,xs=np.where(a[...,3]>40); base=np.median(xs[ys>ys.max()-14]); H=ys.max(); S=Image.fromarray(a.astype('u1')); r=np.random.default_rng(seed); N=1024; Q=2; alto=996-esc*.99*1024*(H/1024)**2; o=Image.new('RGBA',(N*Q,N*Q),(0,0,0,0)); d=ImageDraw.Draw(o)
    f=lambda t:np.array([512+46*np.sin(t*2.6+.3)-14,1023-t*alto]); T=np.linspace(0,1,24); P=[f(t) for t in T]
    for i in range(23): d.line([tuple(P[i]*Q),tuple(P[i+1]*Q)],fill=cor+(255,),width=max(3,int((9-6.5*T[i])*Q)))
    G=[]
    for i in range(n):
        t=.10+.90*(i/(n-1))**.92; la=0 if i==n-1 else (-1)**i; ang=la*(abre*(1-.42*t)+r.uniform(-9,9))+(r.uniform(-6,6) if la==0 else 0); G.append((t,ang,min(esc*(1.06-.20*t)*r.uniform(.92,1.08)*(1.04 if la==0 else 1.),470/(1024*max(.1,np.sin(np.radians(abs(ang)+14)))))))
    ordem=sorted(range(n),key=lambda i:(i%3!=0,r.random()))      # um terço vai atrás, mais escuro
    for z,i in enumerate(ordem):
        t,ang,e=G[i]; b=f(t); k=e*H/1024*Q; th=np.radians(ang); co,si=np.cos(th),np.sin(th); esp=-1 if r.random()<.5 else 1
        # saída → entrada: gira em torno do pé do raminho
        def af(px,py): return ((co*px+si*py)/k*esp/larg,(-si*px+co*py)/k)
        ux=af(1,0);uy=af(0,1); bx,by=b*Q; q=S.transform((N*Q,N*Q),Image.AFFINE,(ux[0],uy[0],base-ux[0]*bx-uy[0]*by,ux[1],uy[1],H-ux[1]*bx-uy[1]*by),Image.BICUBIC); A=np.array(q).astype(np.float32); tom=(.66+.40*z/(n-1))*r.uniform(.94,1.06); A[...,:3]=np.clip(A[...,:3]*tom,0,255); q=Image.fromarray(A.astype('u1'))
        so=q.getchannel('A').filter(ImageFilter.GaussianBlur(9*Q)); O=np.array(o).astype(np.float32); O[...,:3]*=1-.42*(np.array(so).astype(np.float32)/255)[...,None]; o=Image.fromarray(O.astype('u1')); o.alpha_composite(q)
    # tamanho final com cor sem franja preta
    O=np.array(o).astype(np.float32)/255; al=O[...,3:]; h=lambda x:x.reshape(N,Q,N,Q,-1).mean((1,3)); A2=h(al); C=h(O[...,:3]*al)/np.maximum(A2,1e-4); R=np.dstack([C*255,A2*255]).astype(np.float32); bleed(R); R[:2,:,3]=0; R[:,:2,3]=0; R[:,-2:,3]=0; Image.fromarray(np.clip(R,0,255).astype('u1')).save(OUT+f'leaf_{name}.png'); print(name,'ramo, cobertura %.2f (antes %.2f)'%(A2.mean(),a[...,3].mean()/255))
def subbosque(name='faixa_mata',seed=31):
    """faixa contínua do chão da mata: samambaias, brotos de folha larga, capim ralo e gravetos, emendando dos lados"""
    from PIL import ImageFilter
    W,H,Q=1024,512,2; r=np.random.default_rng(seed); o=Image.new('RGBA',(W*Q,H*Q),(0,0,0,0))
    def L(n,mul=(1,1,1)):
        a=np.array(Image.open(OUT+f'leaf_{n}.png').convert('RGBA')).astype(np.float32); a[...,:3]=np.clip(a[...,:3]*np.array(mul),0,255); ys,xs=np.where(a[...,3]>60); b=np.median(xs[ys>ys.max()-12]); return Image.fromarray(a.astype('u1')),float(b),float(ys.max())
    def curva(S,c):
        # dobra a fronde num arco de circunferência de c radianos
        from scipy.ndimage import map_coordinates
        im,bx,by=S; a=np.array(im).astype(np.float32); M=1100; R=(by-8)/c; Y,X=np.mgrid[0:M,0:M].astype(np.float32); X=X-M/2; Y=M-40-Y; ro=np.hypot(R-X,Y); fi=np.arctan2(Y,abs(R)-X*np.sign(c)); t=fi*abs(R); u=np.sign(c)*(abs(R)-ro)
        q=np.dstack([map_coordinates(a[...,k],[by-t,bx+u],order=1,cval=0.) for k in range(4)]); q[...,3]*=(t>=0)*(t<by); return Image.fromarray(np.clip(q,0,255).astype('u1')),M/2.,M-40.
    sam=L('samambaia',(1.02,1.05,.95)); arcos=[curva(sam,c) for c in(-1.55,-1.15,-.75,-.3,.3,.75,1.15,1.55)]; fre=L('freixo',(1.10,1.12,1.0)); mat=L('mata',(.92,.98,.90)); cap=L('capim_verde',(1.,1.,.9))
    def cola(o,S,x,y,esc,ang,tom,ax=1.,sombra=.30):
        im,bx,by=S; th=np.radians(ang); co,si=np.cos(th),np.sin(th); k=esc*Q; f=lambda px,py:((co*px+si*py)/k/ax,(-si*px+co*py)/k); u=f(1,0);v=f(0,1); X,Y=x*Q,y*Q
        q=im.transform((W*Q,H*Q),Image.AFFINE,(u[0],v[0],bx-u[0]*X-v[0]*Y,u[1],v[1],by-u[1]*X-v[1]*Y),Image.BICUBIC); A=np.array(q).astype(np.float32)
        if A[...,3].max()<8: return o
        A[...,:3]=np.clip(A[...,:3]*np.array(tom),0,255); q=Image.fromarray(A.astype('u1')); O=np.array(o).astype(np.float32); so=np.array(q.getchannel('A').filter(ImageFilter.GaussianBlur(5*Q))).astype(np.float32)/255; O[...,:3]*=1-sombra*so[...,None]; o=Image.fromarray(O.astype('u1')); o.alpha_composite(q); return o
    P=[]
    for i in range(15): P.append(('cap',r.uniform(0,W),r.uniform(.55,.95),0.))
    for i in range(9): P.append(('sam',(i+r.uniform(.1,.9))*W/9,r.uniform(.66,1.),r.random()))
    for i in range(13): P.append(('fre',(i+r.uniform(.1,.9))*W/13,r.uniform(.34,.66),r.random()))
    for i in range(8): P.append(('mat',(i+r.uniform(.1,.9))*W/8,r.uniform(.30,.56),r.random()))
    P.sort(key=lambda k:-k[2]*(1.25 if k[0]=='cap' else 1.)-r.uniform(0,.12))
    for z,(t,x,h,q) in enumerate(P):
        to=(.62+.46*z/len(P))
        for of in(-W,0,W):
            X=x+of
            if X<-330 or X>W+330: continue
            rr=np.random.default_rng(int(x*97)+1)
            if t=='cap': o=cola(o,cap,X,H-1,h*H/512*.98,0,np.array([1.,1.,.92])*to*1.05,1.,.12)
            elif t=='fre': o=cola(o,fre,X,H+4,h*H/1010,rr.uniform(-24,24),np.array([1.08 if q<.75 else 1.55,1.05 if q<.75 else 1.05,.95 if q<.75 else .55])*to)
            elif t=='mat': o=cola(o,mat,X,H+6,h*H/1010,rr.uniform(-20,20),np.array([1.05 if q<.8 else 1.7,1.05 if q<.8 else .98,.95 if q<.8 else .5])*to)
            else:
                nf=9
                for i in sorted(range(nf),key=lambda i:-abs(i-3)*0+rr.random()):
                    an=(i-(nf-1)/2)/((nf-1)/2)*66+rr.uniform(-7,7); S_=arcos[int(np.clip(3.5+an/66*3.6+rr.uniform(-.7,.7),0,7))]; o=cola(o,S_,X,H+2,h*H/1010*1.06,an*.62,np.array([1.02,1.05,.92] if q<.72 else [1.62,1.12,.62])*to*rr.uniform(.86,1.12),.92,.22)
    O=np.array(o).astype(np.float32)/255; al=O[...,3:]; h2=lambda x:x.reshape(H,Q,W,Q,-1).mean((1,3)); A2=h2(al); C=h2(O[...,:3]*al)/np.maximum(A2,1e-4); R=np.dstack([C*255,A2*255]).astype(np.float32); bleed(R); R[0,:,3]=0; Image.fromarray(np.clip(R,0,255).astype('u1')).save(OUT+f'leaf_{name}.png')
    lin=np.where(C<=.04045,C/12.92,((C+.055)/1.055)**2.4); m=A2[...,0]>.4; print(name,'cobertura %.2f brilho %.3f'%(A2.mean(),(lin@np.array([.299,.587,.114]))[m].mean()))
def bark(src,nrm,name,mul=(1,1,1),sat=1.,size=(1024,1024)):
    a=np.array(Image.open(src).convert('RGB').resize(size,Image.LANCZOS)).astype(np.float32)*np.array(mul); l=a@np.array([.3,.55,.15]); a=l[...,None]+(a-l[...,None])*sat; Image.fromarray(np.clip(a,0,255).astype('u1')).save(OUT+f'bark_{name}.png')
    if nrm: Image.open(nrm).convert('RGB').resize(size,Image.LANCZOS).save(OUT+f'bark_{name}_n.png')
    else:      # normal a partir da luminância
        from scipy.ndimage import gaussian_filter; h=gaussian_filter(l,1.2,mode='wrap')-gaussian_filter(l,22,mode='wrap')*.8; gx=(np.roll(h,-1,1)-np.roll(h,1,1))/60;gy=(np.roll(h,-1,0)-np.roll(h,1,0))/60; n=np.dstack([-gx,gy,np.ones_like(gx)]); n/=np.linalg.norm(n,axis=2,keepdims=True); Image.fromarray(((n*.5+.5)*255).astype('u1')).save(OUT+f'bark_{name}_n.png')
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); T=dict(abeto=abeto,acacia=acacia,taboa=taboa,pacova=pacova,aguape=aguape,vitoria=vitoria,
     samambaia=lambda:pinnate('samambaia',512,1024,34,lambda t:np.interp(t,[0,.12,.35,1],[.35,.80,.96,.03]),0,(92,124,46),(1.30,.75),serr=True,stem=(104,92,48)),
     palma=lambda:pinnate('palma',512,1024,64,lambda t:np.interp(t,[0,.08,.3,.8,1],[.45,.80,.97,.70,.20]),8.5,(84,116,42),(1.25,.45),droop=.25,stem=(150,150,78)),
     ipe_rosa=lambda:ipe('ipe_rosa',(226,128,184),(236,206,120)),ipe_amarelo=lambda:ipe('ipe_amarelo',(248,200,40),(214,130,24)),flor_branca=lambda:flor('flor_branca',(238,238,232),(226,180,40)),flor_amarela=lambda:flor('flor_amarela',(246,204,52),(170,104,24)),
     capim_verde=lambda:capim('capim_verde',(92,118,44),(160,146,82),True),capim_seco=lambda:capim('capim_seco',(190,160,92),(158,128,74),True,340,.16),
     faixa_mata=subbosque,faixa_verde=lambda:faixa('faixa_verde',(96,120,50),(176,156,92),(168,166,92)),faixa_seca=lambda:faixa('faixa_seca',(186,154,88),(158,124,70),(216,188,122),680,.35,.16,(.28,.98),.20),faixa_outono=lambda:faixa('faixa_outono',(136,130,68),(182,152,92),(206,176,110),660,.40,.14),
     fotos=lambda:(ramo(EZ+'16.png','freixo',(.80,.84,.66),.85,1.,.56,9,56,(74,62,48),3),ramo(EZ+'17.png','alamo',(1.,.93,.80),.92,1.,.50,12,60,(120,108,88),5),ramo(EZ+'18.png','carvalho',(.86,.80,.62),.80,1.,.50,10,58,(84,70,54),7),photo(EZ+'19.png','pinheiro',(.78,.82,.70),.80),ramo(WB+'sassafras_leaves.png','mata',(1.25,1.2,1.0),.95,.92,.46,11,60,(92,80,58),9),photo(WB+'palm_tree_leaf.png','leque',(.80,.88,.72),.85)),
     cascas=lambda:(bark(EZ+'01.jpeg',EZ+'02.jpeg','alamo'),bark(EZ+'05.jpeg',EZ+'06.jpeg','carvalho',(.95,.95,.95),.75),bark(EZ+'09.jpeg',EZ+'10.jpeg','pinheiro',(1.05,1.,1.),.75),bark(EZ+'13.jpeg',EZ+'14.jpeg','salgueiro'),bark(WB+'sassafras_trunk.jpg',None,'mata',(1.05,1.0,.92),.8,(512,1024)),bark(WB+'pine_trunk.jpg',None,'abeto',(1.35,1.25,1.15),.9,(512,1024)),bark(WB+'palm_tree_trunk.jpg',None,'palma',(.80,.78,.74),.7,(512,512))))
    for k in sys.argv[1:] or T: T[k]()
