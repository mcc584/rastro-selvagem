"""Rastros (atlas 4x4) e sprites de efeito, tudo desenhado por conta."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter as G
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/tex/'); N=512; R=np.random.default_rng(5)
y,x=np.mgrid[0:N,0:N]; X=(x+.5)/N*2-1; Y=1-(y+.5)/N*2          # y para cima = direção do movimento
S=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def ruido(e,s=0): r=np.random.default_rng(s); a=G(r.normal(size=(N,N)),e,mode='wrap'); return (a-a.min())/(a.max()-a.min())
def el(cx,cy,rx,ry,rot=0,p=2.):
    c,s=np.cos(rot),np.sin(rot); u=((X-cx)*c+(Y-cy)*s)/rx; v=(-(X-cx)*s+(Y-cy)*c)/ry; return 1-(np.abs(u)**p+np.abs(v)**p)**(1/p)      # >0 dentro
u=lambda *a:np.maximum.reduce(a)
def casco(cx,cy,k,rot=0):
    c,s=np.cos(rot),np.sin(rot); o=[]
    for d in(-1,1):
        px,py=cx+(d*.115*c)*k,cy+(d*.115*s)*k; e=el(px,py,.098*k,.25*k,rot+d*.10,2.2); w=((X-px)*c+(Y-py)*s)*d; t=(-(X-px)*s+(Y-py)*c)/(.25*k); e=np.minimum(e,1.0-np.abs(w+.035*k*np.clip(t,0,1))/(.115*k)*(1+.35*np.clip(t,0,1))); o.append(e); o.append(el(cx+(d*.10*c+.30*s)*k,cy+(d*.10*s-.30*c)*k,.032*k,.045*k,rot)*.7)
    return u(*o)
def pata(cx,cy,k,rot=0,unha=False,longo=0.):
    c,s=np.cos(rot),np.sin(rot); T=lambda a,b:(cx+(a*c-b*s)*k,cy+(a*s+b*c)*k); o=[]; px,py=T(0,-.07-longo*.12); al=el(px,py,.17*k,(.125+longo*.16)*k,rot,2.4); q1,q2=T(-.085,-.17-longo*.27);w1,w2=T(.085,-.17-longo*.27); o+=[al,el(q1,q2,.075*k,.06*k,rot),el(w1,w2,.075*k,.06*k,rot)]
    for a,b,r in((-.185,.075,.35),(-.068,.175,.10),(.068,.175,-.10),(.185,.075,-.35)):
        qx,qy=T(a,b+longo*.05); o.append(el(qx,qy,.055*k,.078*k,rot+r))
        if unha: qx,qy=T(a*1.12,b*1.05+.115+longo*.05); o.append(el(qx,qy,.013*k,.034*k,rot+r)*.8)
    if longo>.5: qx,qy=T(-.27,.0); o.append(el(qx,qy,.050*k,.07*k,rot+.6)); qx,qy=T(-.30,.10); o.append(el(qx,qy,.012*k,.03*k,rot+.5))
    return u(*o)
def marca(d,prof=1.,cor=(.115,.085,.058)):
    """d>0 dentro da pegada; borda de terra empurrada"""
    d=np.clip(d,-1,1); n=ruido(5,int(abs(d.sum())))*.10-.05; e=d+n*.5; ins=S(-.02,.20,e); bor=np.exp(-((e+.10)/.085)**2)*(1-ins); a=np.clip(ins*.86+bor*.36,0,1); C=np.array(cor)*(1-.38*ins[...,None])+bor[...,None]*np.array([.075,.06,.045]); h=-ins*prof+bor*.35*prof; return C*(0.85+.3*ruido(3,3)[...,None]),a,h
def gotas(n,smin,smax,sp,seed,alonga=1.):
    r=np.random.default_rng(seed); d=np.full((N,N),-1.)
    for _ in range(n): a=r.random()*6.28; q=sp*np.sqrt(r.random()); s=smin+(smax-smin)*r.random()**2.5; d=np.maximum(d,el(np.cos(a)*q,np.sin(a)*q,s,s*r.uniform(1,1.5)*alonga,r.random()*3)*min(1,s*18))
    return d
cel=[]
cel.append(marca(u(casco(-.26,.38,1.25),casco(.24,-.30,1.25,-.05),casco(-.22,.02,1.12,.06),casco(.28,.02+.60,1.12,-.04))))
cel.append(marca(u(pata(-.30,.36,1.30,.05),pata(.28,-.34,1.30,-.05),pata(-.26,-.26,1.18,.02),pata(.30,.40,1.18,-.06))))
cel.append(marca(u(pata(-.30,.36,1.30,.05,True),pata(.28,-.34,1.30,-.05,True),pata(-.26,-.26,1.18,.02,True),pata(.30,.40,1.18,-.06,True))))
cel.append(marca(u(pata(-.42,.30,1.0,.3,True,.7),pata(.42,-.22,1.0,-.3,True,.7),pata(.44,.42,.85,-.4,True,.3),pata(-.44,-.34,.85,.4,True,.3),(1-np.abs(X-.06*np.sin(Y*5))/.085)*.7*(np.abs(Y)<.96))))
def sangue(d,cor,br=0.):
    e=d+(ruido(4,9)-.5)*.10; a=S(-.01,.07,e)*.94; C=np.array(cor)*(.65+.7*ruido(6,2)[...,None]); return C,a,S(0,.3,e)*.35+br*0
cel.append(sangue(gotas(26,.016,.075,.72,11),(.145,.006,.005)))
cel.append(sangue(u(gotas(60,.018,.10,.80,12),el(.05,.05,.42,.30,.5)+(ruido(16,4)-.5)*1.1),(.150,.005,.004)))
d=u(gotas(46,.018,.085,.74,13),el(-.05,.0,.30,.24,.2)+(ruido(14,8)-.5)*1.0); C,a,h=sangue(d,(.30,.045,.040)); bo=S(.55,.75,ruido(3.2,21))*S(0,.1,d); C=C*(1-bo[...,None])+np.array([.55,.22,.20])*bo[...,None]; cel.append((C,a,h))
d=u(gotas(34,.02,.08,.70,14),el(.0,.05,.34,.24,-.4)+(ruido(15,31)-.5)*1.1); C,a,h=sangue(d,(.055,.012,.006)); ver=S(.60,.72,ruido(5,33))*S(0,.1,d); C=C*(1-ver[...,None])+np.array([.075,.080,.025])*ver[...,None]; cel.append((C,a,h))
d=el(0,0,.92,.74,.1)+(ruido(18,41)-.5)*.35; a=S(0,.25,d)*(.30+.45*ruido(3,42)); st=ruido(2,44); C=np.array([.17,.135,.07])*(.6+.9*st[...,None]); cel.append((C,a,-S(0,.6,d)*.8+st*.3))
r=np.random.default_rng(6); d=np.full((N,N),-1.)
for _ in range(34): a_=r.random()*6.28;q=.34*np.sqrt(r.random()); d=np.maximum(d,el(np.cos(a_)*q,np.sin(a_)*q,.055,.075,r.random()*3))
C=np.array([.040,.028,.014])*(.6+1.0*np.clip(d,0,1)[...,None]); cel.append((C,S(0,.12,d),np.sqrt(np.clip(d,0,1))*1.2))
d=el(0,0,.80,.62,.3)+(ruido(12,51)-.5)*.9; C=np.array([.10,.070,.045])*(.55+.9*ruido(4,52)[...,None]); cel.append((C,S(0,.3,d)*.85,-S(0,.5,d)*.8+ruido(4,53)*.9))
def bota(cx,cy,sg):
    a=el(cx,cy+.10,.125,.26,-.06*sg,2.4); b=el(cx-.01*sg,cy-.27,.10,.13,0,2.4); s=np.where(np.sin((Y-cy)*62)>.1,.0,.28); return u(a,b)-s*(u(a,b)>.12)
cel.append(marca(u(bota(-.22,.36,-1),bota(.22,-.32,1))))
cel.append(marca(np.minimum(1-np.abs(np.abs(X)-.55)/.24,.9)-np.where(np.sin((Y+np.abs(np.abs(X)-.55)*1.4)*np.pi*9)>.15,.0,.45)*(np.abs(np.abs(X)-.55)<.24),.8))
while len(cel)<16: cel.append((np.zeros((N,N,3)),np.zeros((N,N)),np.zeros((N,N))))
C=np.zeros((4*N,4*N,4)); M=np.zeros((4*N,4*N,3)); borda=S(1.0,.90,np.maximum(np.abs(X),np.abs(Y)))
for i,(c,a,h) in enumerate(cel):
    if i==12: borda_=S(1.0,.96,np.abs(X))
    else: borda_=borda
    r_,q=divmod(i,4); h=G(h,1.6); gx=(np.roll(h,-1,1)-np.roll(h,1,1))*9; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*9; n=np.stack([-gx,gy,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); sl=(r_*N,q*N); s_=lambda v:np.where(v<=.0031308,v*12.92,1.055*np.clip(v,1e-9,1)**(1/2.4)-.055)
    C[sl[0]:sl[0]+N,sl[1]:sl[1]+N]=np.dstack([s_(np.clip(c,0,1)),a*borda_]); M[sl[0]:sl[0]+N,sl[1]:sl[1]+N]=n*.5+.5
Image.fromarray((C*255+.5).clip(0,255).astype('u1')).resize((1024,1024),3).save(O+'rastros.png'); Image.fromarray((M*255+.5).clip(0,255).astype('u1')).resize((1024,1024),3).save(O+'rastros_n.png')
# sprites
n=256; y,x=np.mgrid[0:n,0:n]; X=(x+.5)/n*2-1; Y=(y+.5)/n*2-1; r=np.hypot(X,Y); th=np.arctan2(Y,X)
def rgba(c,a,f): Image.fromarray((np.dstack([np.broadcast_to(c,(n,n,3)) if np.ndim(c)<3 else c,a]).clip(0,1)*255+.5).astype('u1')).save(O+f)
rgba((1,1,1),np.clip(1-r,0,1)**2.2,'brilho.png')
ri=np.random.default_rng(3); ra=sum(ri.uniform(.3,1)*np.maximum(0,np.cos((th-ri.uniform(0,6.28))*.5))**ri.uniform(60,260) for _ in range(15)); f=np.clip(np.exp(-(r/.16)**2)*1.3+np.clip(1-r/(.30+.62*np.clip(ra,0,1)),0,1)**1.5*1.4,0,1); rgba(np.dstack([np.ones_like(r),.55+.45*f,.15+.85*f**2]),f,'clarao.png')
no=G(ri.normal(size=(n,n)),7); no/=np.abs(no).max(); a=S(.0,.45,1-r+no*.45)*S(1.,.8,r); rgba((1,1,1),a*(.7+.3*no),'nevoa.png')
d=np.zeros((n,n)); 
for _ in range(90): q=ri.random()**.6*.85;t=ri.random()*6.28;s=.014+.07*(1-q)*ri.random(); d=np.maximum(d,S(1.2,.7,np.hypot((X-np.cos(t)*q),(Y-np.sin(t)*q))/s))
rgba((1,1,1),d,'gotas.png')
rgba((1,1,1),S(1.,.82,r)*S(.70,.86,r)*.0+S(.06,.0,np.abs(r-.86)),'anel.png')
Image.fromarray((np.dstack([np.ones((n,n,3)),(S(.12,.0,np.abs(X))*S(1,.6,np.abs(Y)))])*255).astype('u1')).save(O+'risco.png')
print('ok')
