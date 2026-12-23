"""Tábuas de pinho que se repetem sem emenda (parede e assoalho das cabanas): cor, normal e ORM. Um ladrilho = 2,4 m."""
import numpy as np, math, os
from PIL import Image
from scipy.ndimage import gaussian_filter
import coat
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/tex/'); L=2.4; S_=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); mix=lambda a,b,t:np.asarray(a)*(1-t[...,None])+np.asarray(b)*t[...,None]
def fbm(P,f,s,o): return coat.fbm(P.reshape(-1,3),f,s,o).reshape(P.shape[:-1])
def tabuas(nome,n,c0,c1,no_c,larg_n,seed,gasto=0.,prego=True,junta=.0016,fosco=.60):
    """u atravessa as tábuas (x), v corre no veio (y); n pontos por lado"""
    r=np.random.default_rng(seed); u=(np.arange(n)+.5)/n*L; v=(np.arange(n)+.5)/n*L; U,Vv=np.meshgrid(u,v); w=L/larg_n; b=np.floor(U/w).astype(int)%larg_n; fu=U-b*w; R=L/(2*math.pi); a=Vv/R
    # cada tábua tem corte próprio: deslocamento do veio, centro da tora e tom
    dz=r.random(larg_n)*40; cx=r.uniform(-.09,.09,larg_n)+w/2; pr=r.uniform(.012,.075,larg_n); tom=r.normal(0,1,larg_n); emen=r.random(larg_n)*L
    T=lambda k,e:np.stack([np.cos(a)*R*k,np.sin(a)*R*k,U*e+dz[b]],-1); o1=fbm(T(.55,2.2),5.,seed,4)-.5; o2=fbm(T(1.,9.),9.,seed+3,3)-.5
    x=fu-cx[b]+o1*.055; prof=np.sqrt(x*x+pr[b]**2)      # anéis cortados pela serra: arcos no meio, linhas nas beiras
    H=np.zeros_like(U); K=np.zeros_like(U); A=np.zeros_like(U)
    for t in range(larg_n):
        for q in range(r.integers(1,4)):
            ku=t*w+r.uniform(.2,.8)*w; kv=r.random()*L; rr=r.uniform(.006,.017); du=U-ku; dv=(Vv-kv+L/2)%L-L/2; m=(np.abs(du)<w)&(np.abs(dv)<.30)&(b==t); d=np.sqrt(du[m]**2+(dv[m]*.62)**2); K[m]=np.maximum(K[m],S_(rr*1.05,rr*.80,d)); A[m]=np.maximum(A[m],S_(rr*2.3,rr*1.0,d)); prof[m]+=.030*np.exp(-(d/(rr*2.6))**2)*np.sign(du[m]+1e-9)*.55
            z=S_(rr,rr*.2,d); H[m]-=K[m]*.0
    an=prof/.0052+o2*.5; g=(np.sin(an*2*math.pi)*.5+.5)**2.2; fino=fbm(T(.35,90.),14.,seed+8,3); poro=S_(.62,.80,fbm(T(.22,190.),17.,seed+9,2)); mancha=fbm(T(.8,1.4),2.2,seed+12,3)
    t=np.clip(.50-.42*g+.42*(fino-.5)+.55*(mancha-.5)+.13*tom[b],0,1); C=mix(c0,c1,t); C*=(1-.20*poro)[...,None]; C=mix(C,np.asarray(no_c)*1.7,A*.45); kr=S_(.2,.8,K); C=mix(C,np.asarray(no_c)*(.8+.5*fino)[...,None],kr); 
    j=np.minimum(fu,w-fu); topo=np.abs((Vv-emen[b]+L/2)%L-L/2); fr=np.maximum(S_(junta,junta*.35,j),S_(.0012,.0004,topo)); chan=np.maximum(S_(.0060,.0012,j),S_(.0050,.0010,topo)*.8)
    H+=-.0016*fr-.00055*chan-.00016*g-.00010*poro+.00012*(fino-.5)+.00020*A*.6; C*=(1-.80*fr-.22*chan*(1-fr))[...,None]; ro=fosco+.10*(fino-.5)+.10*g-.08*A
    if prego:
        for t_ in range(larg_n):
            for e in(-.045,.045,1.2-.02,1.2+.02):
                for s in(.22,.78): du=U-(t_+s)*w; dv=(Vv-emen[t_]-e+L/2)%L-L/2; d=np.sqrt(du**2+dv**2); k=S_(.0036,.0026,d); C=mix(C,(.045,.042,.040),k*.85); H-=k*.0004; C*=(1-.25*S_(.012,.003,d)*(1-k))[...,None]
    if gasto>0:
        P=np.stack([np.cos(a)*R,np.sin(a)*R,np.cos(U/R)*R+9],-1); q=np.stack([np.cos(U/R)*R,np.sin(U/R)*R,np.sin(a)*R+3],-1); s=fbm(P,2.4,seed+20,4)*.5+fbm(q,2.4,seed+21,4)*.5; s=S_(.42,.62,s); C=mix(C,C*.58+np.array((.030,.022,.015)),s*gasto); ro+=.10*s*gasto-.06*(1-s)*gasto
    ao=np.clip(1-.75*fr-.20*chan,0,1); k=n/L; gx=(np.roll(H,-1,1)-np.roll(H,1,1))*k/2; gy=(np.roll(H,-1,0)-np.roll(H,1,0))*k/2; N=np.dstack([-gx,gy,np.ones_like(gx)])*np.array([1.,1.,1.]); N/=np.linalg.norm(N,axis=2,keepdims=True)
    sr=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-9,1)**(1/2.4)-.055); en=lambda q:Image.fromarray(np.clip(q*255+.5,0,255).astype('u1')); en(sr(np.clip(C,0,1))).save(O+nome+'_c.png'); en(N*.5+.5).save(O+nome+'_n.png'); en(np.dstack([ao,np.clip(ro,0,1),np.zeros_like(ro)])).save(O+nome+'_o.png'); print(nome,C.reshape(-1,3).mean(0).round(3),flush=True)
TIPOS=dict(pinho=lambda n:tabuas('pinho',n,(.200,.105,.045),(.470,.300,.155),(.085,.036,.014),20,11),assoalho=lambda n:tabuas('assoalho',n,(.105,.056,.026),(.300,.180,.092),(.050,.022,.010),14,29,gasto=.75,fosco=.50))
if __name__=='__main__':
    import sys; n=int(sys.argv[1]) if len(sys.argv)>1 else 2048
    for k in sys.argv[2:] or TIPOS: TIPOS[k](n)
