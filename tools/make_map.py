"""Gera um mapa: relevo com erosão, água, trilhas, postos, chão, vegetação e zonas dos animais.
uso: make_map.py serra|pantanal|savana [previa]"""
import sys,os,json,math,time,heapq,numpy as np,numba as nb
from scipy.ndimage import gaussian_filter,distance_transform_edt,map_coordinates,zoom,label,binary_dilation
from PIL import Image,ImageDraw
W=4096;CELL=2.;N=2049;H0=-W/2; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/maps/')
S=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
@nb.njit(cache=True,fastmath=True)
def _h(i,j,s):
    n=(i*374761393+j*668265263+s*1274126177)&0xffffffff; n=((n^(n>>13))*1274126177)&0xffffffff; n=((n^(n>>16))*2246822519)&0xffffffff; return ((n^(n>>15))&0xffffff)/8388607.5-1.
@nb.njit(parallel=True,cache=True,fastmath=True)
def gn(X,Z,f,s):
    """ruído de gradiente, -1..1"""
    o=np.empty(X.shape,np.float64); Xr=X.ravel();Zr=Z.ravel();r=o.ravel()
    for k in nb.prange(len(Xr)):
        x=Xr[k]*f;z=Zr[k]*f;i=math.floor(x);j=math.floor(z);u=x-i;v=z-j;i=int(i);j=int(j);t=0.;wu=u*u*u*(u*(u*6-15)+10);wv=v*v*v*(v*(v*6-15)+10)
        q=np.empty(4)
        for a in range(2):
            for b in range(2):
                g=_h(i+a,j+b,s)*math.pi; q[a*2+b]=math.cos(g)*(u-a)+math.sin(g)*(v-b)
        r[k]=((q[0]*(1-wu)+q[2]*wu)*(1-wv)+(q[1]*(1-wu)+q[3]*wu)*wv)*1.45
    return o
def fbm(X,Z,f,o,s,g=.5): 
    r=0;a=1.;t=0
    for i in range(o): r=r+a*gn(X,Z,f*2.03**i,s+i*7); t+=a; a*=g
    return r/t
def ridge(X,Z,f,o,s,g=.5):
    r=0;a=1.;t=0;w=1.
    for i in range(o): n=1-np.abs(gn(X,Z,f*2.07**i,s+i*7)); n=n*n*w; w=np.clip(n*1.6,0,1); r=r+a*n; t+=a; a*=g
    return r/t
@nb.njit(cache=True,fastmath=True)
def erode(h,nd,seed,cap,ero,dep,lo):
    np.random.seed(seed); n=h.shape[0]
    for _ in range(nd):
        x=np.random.random()*(n-3)+1;y=np.random.random()*(n-3)+1;dx=0.;dy=0.;v=1.;w=1.;s=0.
        for it in range(70):
            i=int(x);j=int(y);u=x-i;q=y-j; a=h[j,i];b=h[j,i+1];c=h[j+1,i];d=h[j+1,i+1]
            gx=(b-a)*(1-q)+(d-c)*q;gy=(c-a)*(1-u)+(d-b)*u;hh=(a*(1-u)+b*u)*(1-q)+(c*(1-u)+d*u)*q
            if hh<lo: break
            dx=dx*.12-gx*.88;dy=dy*.12-gy*.88;l=math.hypot(dx,dy)
            if l<1e-6: break
            dx/=l;dy/=l;x2=x+dx;y2=y+dy
            if x2<1 or y2<1 or x2>=n-2 or y2>=n-2: break
            i2=int(x2);j2=int(y2);u2=x2-i2;q2=y2-j2;h2=(h[j2,i2]*(1-u2)+h[j2,i2+1]*u2)*(1-q2)+(h[j2+1,i2]*(1-u2)+h[j2+1,i2+1]*u2)*q2;dh=h2-hh
            cp=max(-dh,.02)*v*w*cap
            if s>cp or dh>0:
                e=min(dh,s) if dh>0 else (s-cp)*dep; s-=e; h[j,i]+=e*(1-u)*(1-q);h[j,i+1]+=e*u*(1-q);h[j+1,i]+=e*(1-u)*q;h[j+1,i+1]+=e*u*q
            else:
                e=min((cp-s)*ero,-dh); s+=e
                for jj in range(-2,3):
                    for ii in range(-2,3):
                        aa=j+jj;bb=i+ii
                        if 0<=aa<n and 0<=bb<n:
                            ww=max(0.,2.6-math.hypot(ii-u,jj-q)); h[aa,bb]-=e*ww/19.5
            v=math.sqrt(max(.05,v*v-dh*.5));w*=.985;x=x2;y=y2
    return h
def poly(P,n=40):
    """curva suave por pontos"""
    from scipy.interpolate import splprep,splev
    P=np.array(P,float); P=P[np.r_[True,np.hypot(*np.diff(P,axis=0).T)>.6]]; t,_=splprep(P.T,s=0,k=min(3,len(P)-1)); return np.array(splev(np.linspace(0,1,n*len(P)),t)).T
def dist_poly(P,X,Z,R=34.):
    """distância exata perto da curva; longe, interpolada da grade grossa"""
    from scipy.spatial import cKDTree
    T=cKDTree(P)
    if X.shape[0]<1500: d,i=T.query(np.stack([X.ravel(),Z.ravel()],1),workers=-1); return d.reshape(X.shape),i.reshape(X.shape)
    q=8; Xc,Zc=X[::q,::q],Z[::q,::q]; dc,_=T.query(np.stack([Xc.ravel(),Zc.ravel()],1),workers=-1); dc=dc.reshape(Xc.shape); u=np.arange(X.shape[0])/q; i0=np.minimum(u.astype(int),Xc.shape[0]-2); f=(u-i0)[None]; rw=dc[:,i0]*(1-f)+dc[:,i0+1]*f; d=rw[i0]*(1-f.T)+rw[i0+1]*f.T
    ix=np.zeros(X.shape,np.int32); m=d<R; dd,ii=T.query(np.stack([X[m],Z[m]],1),workers=-1); d[m]=dd; ix[m]=ii; return d,ix

def level_field(p,lv,X,Z,d,ii):
    """nível do rio espalhado sem degraus: exato junto ao rio, média ponderada longe"""
    q=8; Xc,Zc=X[::q,::q],Z[::q,::q]; a=np.zeros(Xc.shape);b=np.zeros(Xc.shape); st=max(1,len(p)//160)
    for (x,z),l in zip(p[::st],lv[::st]): w=1/((Xc-x)**2+(Zc-z)**2+400.)**2.2; a+=w*l;b+=w
    f=zoom(a/b,X.shape[0]/Xc.shape[0],order=1,grid_mode=False)[:X.shape[0],:X.shape[1]]; k=S(95,40,d); return f*(1-k)+lv[ii]*k
def base(name,X,Z):
    """altura sem rios nem erosão; vale também longe do mapa"""
    wx=X+140*fbm(X,Z,1/900,3,91);wz=Z+140*fbm(X,Z,1/900,3,97)
    if name=='serra':
        # bacia do lago a oeste, montanhas ao redor
        lx=(X+520+150*np.sin(Z/520))/520; lz=(Z-120)/1150; lake=np.sqrt(lx**2+np.maximum(np.abs(lz)-.15,0)**2*1.6)
        sh=lake+.36*fbm(wx*.8+wz*.6,wz*.8-wx*.6,1/430,4,8)*S(2.2,.9,lake)
        rise=S(.55,3.4,lake); R=ridge(wx,wz,1/1500,6,5); hills=fbm(wx,wz,1/420,5,17); r=np.hypot(X,Z)
        h=-14+16*S(.50,.95,sh)+rise*(18+R*rise*430+hills*42*(.4+rise)) + S(2300,5200,r)*(R*620+120)
        for x,z,q,k in((-640,420,120,19.),(-420,-250,70,16.5),(-700,-80,46,15.6)): d=np.hypot(X-x,Z-z)/q+.35*fbm(X,Z,1/60,3,int(q)); h=h+S(1.25,.15,d)*k
        return h+fbm(X,Z,1/60,4,31)*2.2*S(.8,1.6,lake)
    if name=='pantanal':
        a=fbm(wx*.8+wz*.6,wz*.8-wx*.6,1/620,4,3); b=fbm(wx*.6+wz*.8,wz*.6-wx*.8,1/150,4,13); h=.72+a*3.5+b*2.1
        h=np.where(h>1.,1.+(h-1.)*.75,h); h=np.maximum(h,-2.3+.4*b); r=np.hypot(X,Z)
        m=ridge(wx,wz,1/1300,6,23); d=np.hypot(X-1500,Z+1450); h=h+S(780,140,d)*(m*125+22)*1.0
        h=h+S(2600,6200,r)*S(-.1,.5,np.cos(np.arctan2(Z,X)-2.6))*(m*520+60)+S(3000,7000,r)*4
        return h+fbm(X,Z,1/36,3,31)*.22
    if name=='savana':
        co=1080+230*fbm(X,Z*0,1/1100,3,41)+60*gn(X,Z*0,1/260,44); d=co-Z       # distância até o mar (positivo em terra)
        pl=16+fbm(wx,wz,1/900,4,3)*20+fbm(wx,wz,1/240,4,9)*6; pl=np.maximum(pl,5+.35*pl); h=np.where(d>0,pl*S(20,520,d)+np.minimum(d,60)*.045+2.6*S(60,150,d),d*.045)
        h=np.maximum(h,-30-0*d); dn=np.exp(-((d-110)/45.)**2)*(2.5+3*fbm(X,Z,1/90,3,71)); h=h+dn*(d>20)
        cl=S(.15,.45,fbm(X,Z*0+7,1/800,2,58))*S(700,1500,X); h=h+cl*S(15,38,d)*15*(1-S(120,420,d))                    # falésias a leste
        ms=np.hypot((X+700)/620,(Z+1500)/360)+.20*fbm(X,Z,1/160,4,61); an=np.arctan2(Z+1500,X+700); rp=S(.55,.15,np.abs(np.angle(np.exp(1j*(an-1.15)))))   # mesa com uma rampa ao sul
        h=h+(S(1.05,.74,ms)*(1-rp)+S(1.75,.62,ms)*rp)*112+S(1.7,.9,ms)*38
        r=np.hypot(X,Z); f=S(2400,6500,r)*S(400,-1200,Z); h=h+f*(ridge(wx,wz,1/1700,5,23)*560+40)
        return h
# rios: do lago/mar para a nascente; g = subida máxima (m/m), top = nível máximo
CONF=dict(
 serra=dict(rivers=[dict(p=[(-520,-700),(-540,-1010),(-400,-1330),(-240,-1560),(-330,-1800),(-200,-2060)],w=10,g=.03,top=34),dict(p=[(-330,600),(150,700),(520,560),(900,760),(1300,640),(1640,860),(2060,800)],w=12,g=.035,top=72),dict(p=[(-330,-380),(60,-520),(420,-380),(820,-560),(1220,-470),(1600,-760),(2060,-700)],w=9,g=.045,top=88),dict(p=[(-640,960),(-700,1260),(-820,1550),(-640,1800),(-760,2060)],w=12,g=0,top=0,dir=1.)],
   lagoas=(5,34,62,60,230),sede=(330,130),posts=[(-1290,-520),(1180,-1330),(1330,1320),(-330,1660),(250,-1240)],towers=16,floor=1.4,vale=130),
 pantanal=dict(rivers=[dict(p=[(-2060,-900),(-1500,-1080),(-1150,-640),(-620,-820),(-300,-330),(260,-470),(520,60),(1080,-40),(1260,480),(1720,560),(2060,900)],w=34,g=0,top=0,dir=1.),dict(p=[(-300,-330),(-520,150),(-160,480),(-380,900),(40,1300),(-140,1700),(80,2060)],w=18,g=0,top=0,dir=1.)],
   evitar=[(-300,-330,230)],lagoas=None,sede=(-880,240),posts=[(700,-1080),(1150,-560),(980,1350),(-1350,1330),(-1500,-1500)],towers=15,floor=1.2,vale=26),
 savana=dict(rivers=[dict(p=[(340,1500),(300,1180),(420,800),(220,360),(600,-60),(420,-520),(760,-980),(480,-1500),(640,-2060)],w=13,g=.012,top=15)],
   lagoas=(9,17,36,6,60),sede=(-250,-260),posts=[(-1450,-640),(1330,-1240),(1300,240),(-1180,620),(-60,860)],towers=14,floor=2.4,vale=95))

@nb.njit(cache=True)
def _rota(g,cost,aj,ai,bj,bi,cel,gmax):
    """menor custo com rumo no estado: evita rampa forte e curva fechada; 16 rumos"""
    DJ=np.array([0,1,1,2,1,2,1,1,0,-1,-1,-2,-1,-2,-1,-1]); DI=np.array([1,2,1,1,0,-1,-1,-2,-1,-2,-1,-1,0,1,1,2])
    # ordena os rumos pelo ângulo
    an=np.arctan2(DJ.astype(np.float64),DI.astype(np.float64)); o=np.argsort(an); DJ=DJ[o]; DI=DI[o]; an=an[o]
    n,m=g.shape; D=np.full((n,m,16),1e18); P=np.full((n,m,16),-1,np.int64); pq=[(0.,0)]; pq.pop()
    for k in range(16): D[aj,ai,k]=0.; heapq.heappush(pq,(0.,(aj*m+ai)*16+k))
    fim=-1
    while len(pq):
        d,u=heapq.heappop(pq); k=u%16; c=u//16; j=c//m; i=c%m
        if d>D[j,i,k]: continue
        if j==bj and i==bi: fim=u; break
        for q in range(16):
            tr=abs(q-k); tr=min(tr,16-tr)
            if tr>4 and not (j==aj and i==ai): continue
            a=j+DJ[q]; b=i+DI[q]
            if a<0 or b<0 or a>=n or b>=m: continue
            L=math.hypot(DJ[q],DI[q]); gr=abs(g[a,b]-g[j,i])/(L*cel); ex=max(gr-gmax,0.)*70.; w=.5*(cost[a,b]+cost[j,i])+(gr*11)**2+ex*ex+tr*tr*.9/L
            e=d+L*w
            if e<D[a,b,q]: D[a,b,q]=e; P[a,b,q]=u; heapq.heappush(pq,(e,(a*m+b)*16+q))
    r=[]
    while fim>=0:
        c=fim//16; r.append((c//m,c%m)); fim=P[c//m,c%m,fim%16]
    return r
def rampa(p,y,g):
    """corte e aterro: nenhuma estrada sobe mais que g, sem mexer nas pontas"""
    from scipy.ndimage import gaussian_filter1d
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; D=np.abs(s[:,None]-s[None])*g; q=.5*((y[None]+D).min(1)+(y[None]-D).max(1)); q=np.clip(q,np.maximum(y[0]-g*s,y[-1]-g*(s[-1]-s)),np.minimum(y[0]+g*s,y[-1]+g*(s[-1]-s))); r=gaussian_filter1d(q,5,mode='nearest'); f=S(0,14,s)*S(0,14,s[-1]-s); return q*(1-f)+r*f
def folga(p):
    """curva fechada ganha largura dos dois lados, como em estrada de verdade: nada a partir de 38 m de raio, 2,2 m com 13 m"""
    from scipy.ndimage import gaussian_filter1d,maximum_filter1d
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; t=np.gradient(gaussian_filter1d(p,2,axis=0,mode='nearest'),axis=0); k=np.abs(np.gradient(np.unwrap(np.arctan2(t[:,1],t[:,0])),s+np.arange(len(s))*1e-6)); k=gaussian_filter1d(k,2,mode='nearest')
    return gaussian_filter1d(maximum_filter1d(np.clip((k-1/38)/(1/13-1/38),0,1)*2.2,9),4,mode='nearest')
def main(name,preview=False):
    t0=time.time(); C=CONF[name]; os.makedirs(OUT+name,exist_ok=True); rs=np.random.default_rng(12); from scipy.ndimage import gaussian_filter1d
    ax=H0+np.arange(N)*CELL; X,Z=np.meshgrid(ax,ax); h=base(name,X,Z).astype(np.float64)
    near=lambda A,p:map_coordinates(A,[(p[:,1]-H0)/CELL,(p[:,0]-H0)/CELL],order=1,mode='nearest')
    kop=[]
    if name=='savana':
        cand=rs.uniform(-1850,1850,(400,2))
        for x,z in cand:
            i,j=int((x-H0)/CELL),int((z-H0)/CELL)
            if h[j,i]<10 or z>620 or np.hypot((x+700)/1.5,z+1500)<640 or any(np.hypot(x-a,z-b)<470 for a,b,_ in kop) or any(np.hypot(x-a,z-b)<170 for a,b in C['posts']+[C['sede']]): continue
            kop.append((x,z,rs.uniform(38,75)))
            if len(kop)>=15: break
        for x,z,r in kop: d=np.hypot(X-x,Z-z)/r+.32*fbm(X,Z,1/26,4,int(x)&255); h+=S(1.05,.15,d)*r*.42*(1+.25*fbm(X,Z,1/14,2,3))
    curves=[]; dirs=[]
    for R in C['rivers']:
        p=poly(R['p'],60); k0=np.arange(len(p))*6.; w=R['w']; o=np.stack([gn(p[:,0]*0+k0,p[:,1]*0,1/90,77),gn(p[:,0]*0+k0,p[:,1]*0+50,1/90,78)],1)*w*1.3*S(0,14,np.arange(len(p)))[:,None]; p=p+o; L=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]
        T=near(gaussian_filter(h,12),np.clip(p,-2046,2046)); lv=np.minimum.accumulate((T-2.6)[::-1])[::-1]; lv=np.clip(lv,0,R['top']); lv[0]=0
        if R['g']>0:
            gm=R['g']*(.35+1.5*S(.1,.6,gn(L,L*0,1/170,5)+.25))
            for i in range(1,len(lv)): lv[i]=min(lv[i],lv[i-1]+gm[i]*(L[i]-L[i-1])) if L[i]>120 else 0
            lv=gaussian_filter1d(lv,3,mode='nearest'); lv[0]=0
        curves.append((p,lv,L,w)); dirs.append(R.get('dir',-1.))
    for p,lv,L,w in curves if name!='pantanal' else []:          # vale largo antes da erosão
        R_=430.; d,ii=dist_poly(p,X,Z,R_); q=np.maximum(d-w,0); t=level_field(p,lv,X,Z,d,ii)+3.4+(q/R_)**1.45*{'serra':150,'savana':40}[name]; k=S(R_,R_*.55,d); m=h>t; h=np.where(m,h*(1-k)+(t+(h-t)*.10)*k,h)
    if name!='pantanal':      # erosão em malha de 4 m, depois devolvida à malha fina
        c=h[::2,::2].copy(); e=erode(c.copy(),380000 if name=='serra' else 160000,4,5.,.28,.28,1.); dl=gaussian_filter(e-c,.7); h=h+zoom(dl,(N/dl.shape[0],)*2,order=1,grid_mode=False); print('erosão %.1fs'%(time.time()-t0),flush=True)
    # corpos de água: nível em cada ponto (wl), onde pode haver água (mask), correnteza
    num=np.zeros(h.shape); den=np.full(h.shape,1e-12); lk=h<0; mask=binary_dilation(lk,iterations=5); 
    dlk=distance_transform_edt(~lk)*CELL if lk.any() and name!='pantanal' else np.full(h.shape,1e4); lkf=S(0,26,dlk)
    if lk.any(): den+=1/(distance_transform_edt(~lk)*CELL+3)**3
    if name=='pantanal': mask[:]=True
    # lagoas em terreno alto / bebedouros
    ponds=[]; RP=[]; riv=np.full(h.shape,1e4); fx=np.zeros(h.shape);fz=np.zeros(h.shape);foam=np.zeros(h.shape)
    if C['lagoas']:
        n,r0,r1,y0,y1=C['lagoas']; g=gaussian_filter(h,14); gy,gx=np.gradient(g,CELL); sl=np.hypot(gx,gy); dr=np.full(h.shape,1e4)
        for p,_,_,w in curves: dr=np.minimum(dr,dist_poly(p,X,Z)[0]-w)
        sc=S(.22,.03,sl)*S(170,320,dr)*(g>y0)*(g<y1)*(np.abs(X)<1750)*(np.abs(Z)<(1750 if name=='serra' else 700)*1.)*(h>2)
        if name=='savana': sc*=(Z>-1750)*(np.hypot((X+700)/1.5,Z+1500)>560)
        for x,z in [C['sede']]+C['posts']: sc*=S(150,240,np.hypot(X-x,Z-z))
        for x,z,r in kop: sc*=S(r+40,r+90,np.hypot(X-x,Z-z))
        sc=sc*rs.uniform(.75,1,sc.shape)
        for _ in range(n):
            j,i=np.unravel_index(np.argmax(sc),sc.shape)
            if sc[j,i]<.12: break
            x,z=ax[i],ax[j]; r=rs.uniform(r0,r1); d=np.hypot(X-x,Z-z); q=d-r*(1+.42*fbm(X-x,Z-z,1/(r*1.4),3,int(j)&255)); y=float(np.percentile(h[d<r*1.5],22))-.35; ponds.append((round(float(x),1),round(float(z),1),round(y,2),round(r,1)))
            k=S(55,6,q); h=np.where(q>0,np.maximum(h*(1-k*.75)+(y+.5+.05*np.maximum(q,0))*k*.75,(y+.10+q*.09)*(q<26)+h*(q>=26)),y-np.minimum(-q*.16,1.9)-.04); mask|=q<7; w_=1/(np.maximum(q,0)+3)**3; num+=y*w_;den+=w_; sc*=S(430,620,np.hypot(X-x,Z-z))
        print('lagoas',ponds,flush=True)
    DD=[]
    for (p,lv,L,w),sg_ in zip(curves,dirs):          # 1) vale e margens
        d,ii=dist_poly(p,X,Z,210.); ww=w*(1+.30*fbm(X,Z,1/70,2,15)); q=d-ww; far_=d>=210; lvl=np.where(far_,0,level_field(p,lv,X,Z,d,ii)); w_=np.where(far_,0,1/(np.maximum(q,0)+3)**3*S(210,150,d)); num+=lvl*w_; den+=w_; riv=np.minimum(riv,q); mask|=q<9; DD.append((d,ii,q,lvl))
        vale=C['vale']; fl=lvl+.9+.5*fbm(X,Z,1/40,3,19)+S(0,vale,q)*{'serra':9,'pantanal':1.0,'savana':5}[name]; k=S(min(vale*1.6,188),0,q)*(d<208)*lkf; h=np.where(q>0,h*(1-k)+np.minimum(h,fl)*k,h)
        k2=S(75,10,q)*(d<208)*lkf; h=np.where(q>0,np.maximum(h,h*(1-k2)+np.maximum(h,lvl+.55)*k2),h)                                  # margem nunca abaixo do rio
    for (p,lv,L,w),sg_,(d,ii,q,lvl) in zip(curves,dirs,DD):          # 2) leito
        g_=np.gradient(lv,L); stp=S(.012,.034,g_)[ii]*(d<210); bed=lvl-(1.3+.055*w)*S(0,-min(w*.7,9),q)*(1-.62*stp)-.10; h=np.where(q<=0,np.minimum(h,bed+.35*fbm(X,Z,1/14,2,29)*S(0,-6,q)),h); h=np.where((q<=0)&~lk&(lvl>.3),np.maximum(h,lvl-4.2),h)
        ed=S(4.5,0,np.abs(q))*lkf; h=np.where(q>0,h*(1-ed)+np.minimum(h,lvl+.10+q*.24)*ed,h); tg=np.gradient(p,axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True)+1e-9; inn=q<8; fx=np.where(inn,tg[ii,0]*sg_,fx); fz=np.where(inn,tg[ii,1]*sg_,fz); foam=np.where(inn,np.maximum(foam,stp),foam); RP.append(np.c_[p,lv].round(2).tolist())
    wl=gaussian_filter(num/den,2.); wl=np.where(den>1e-9,wl,0)
    h=np.where(lk&(name=='serra'),np.maximum(h,-15.),h)
    H=lambda:h-wl
    # postos: terreno aplainado
    sites=[('sede',)+C['sede']]+[('posto%d'%(i+1),)+p for i,p in enumerate(C['posts'])]; info=[]; wet=lambda:mask&(h<wl)
    def flat(x,z,r,rb,mn):
        nonlocal h
        d=np.hypot(X-x,Z-z); m=d<r; j,i=int(round((z-H0)/CELL)),int(round((x-H0)/CELL)); y=max(np.median(h[m]),(wl[j,i] if mask[j,i] else -99)+mn); k=S(rb,r,d); h=h*(1-k)+y*k; return y
    def best(x,z,rad,mn):
        """perto do ponto pedido, o lugar mais plano e seco"""
        g=gaussian_filter(h-np.where(mask,wl,-50),5); gs=gaussian_filter(h,6); gy,gx=np.gradient(gs,CELL); sl=np.hypot(gx,gy); wdl=distance_transform_edt(~wet())*CELL
        for k in range(4):
            m=np.hypot(X-x,Z-z)<rad; c=np.where(m&(g>mn)&(riv>30)&(wdl>34)&(np.abs(X)<1900)&(np.abs(Z)<1900),sl+np.hypot(X-x,Z-z)/rad*.05,9); 
            if c.min()<9: break
            rad*=1.7
        j,i=np.unravel_index(np.argmin(c),c.shape); return ax[i],ax[j]
    for n_,x,z in sites:
        x,z=best(x,z,210,C['floor']); r=30 if n_=='sede' else 17; y=flat(x,z,r,r*2.4,C['floor']); info.append(dict(n=n_,x=round(float(x),1),z=round(float(z),1),y=round(float(y),2)))
    # trilhas entre postos (menor custo pela inclinação)
    q=8; g=gaussian_filter(h,4)[::q,::q]; nn=g.shape[0]; gy,gx=np.gradient(gaussian_filter(h,5),CELL); sl=np.hypot(gx,gy)[::q,::q]; wt=wet(); hw=h-wl; wat=gaussian_filter(wt.astype(float),2)[::q,::q]; big=label(wt&(riv>3))[0]; cnt=np.bincount(big.ravel()); cnt[0]=0; lake=gaussian_filter((cnt[big]>(9000 if name!='pantanal' else 6000)).astype(float),3)[::q,::q]>.25; edge_=(np.abs(X[::q,::q])>1960)|(np.abs(Z[::q,::q])>1960)
    cost=1+(sl*7)**2+wat*16+lake*400+edge_*60
    for x,z,r in C.get('evitar',[]): cost+=S(r,r*.6,np.hypot(X[::q,::q]-x,Z[::q,::q]-z))*40
    def path(a,b):
        c=lambda e:(int(round((e[1]-H0)/CELL/q)),int(round((e[0]-H0)/CELL/q))); o=_rota(g,cost,*c(a),*c(b),q*CELL,.16)
        for j,i in o: cost[max(0,j-1):j+2,max(0,i-1):i+2]*=.5                       # trilha nova aproveita trilha velha
        P=np.array([(ax[i*q],ax[j*q]) for j,i in o[::-1]],float); P[0]=a;P[-1]=b
        for _ in range(3): P[1:-1]=.5*P[1:-1]+.25*(P[2:]+P[:-2])
        return P
    dens=lambda p,n=12:(lambda c:c[np.r_[True,np.hypot(*np.diff(c,axis=0).T)>.2]])(poly(p,n))
    pts=[(s['x'],s['z']) for s in info]; E=[]; conn=[0]; left=list(range(1,len(pts)))
    while left:
        a,b=min(((i,j) for i in conn for j in left),key=lambda e:np.hypot(pts[e[0]][0]-pts[e[1]][0],pts[e[0]][1]-pts[e[1]][1])); E.append((a,b));conn.append(b);left.remove(b)
    extra=sorted(((np.hypot(pts[i][0]-pts[j][0],pts[i][1]-pts[j][1]),i,j) for i in range(len(pts)) for j in range(i) if (i,j) not in E and (j,i) not in E))[:3]; E+=[(i,j) for _,i,j in extra]
    roads=[]; larg=[]; road=np.full(h.shape,1e4); bridges=[]
    from scipy.spatial import cKDTree
    def pieces():
        for a,b in E:
            p=path(pts[a],pts[b]); L=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; k=max(4,int(L[-1]/22)); p=np.stack([np.interp(np.linspace(0,L[-1],k),L,p[:,i]) for i in(0,1)],1); p=dens(p)
            if not roads: yield p; continue
            old=np.vstack([np.array(r_) for r_ in roads]); dd,ii=cKDTree(old).query(p); nr=dd<24; i0=0
            while i0<len(p):
                if nr[i0]: i0+=1; continue
                i1=i0
                while i1+1<len(p) and not nr[i1+1]: i1+=1
                c=p[i0:i1+1]; 
                if i0>0: c=np.vstack([old[ii[max(i0-9,0)]],c[8:]]) if len(c)>30 else c[:0]
                if i1<len(p)-1 and len(c): c=np.vstack([c[:-8],old[ii[min(i1+9,len(p)-1)]]])
                if len(c)>24: yield dens(c[np.unique(np.r_[np.arange(0,len(c),8),len(c)-1])])
                i0=i1+1
    for p in pieces():
        # travessias: rio vira ponte reta, alagado vira aterro
        for _ in range(12):
            wp=(near(np.where(mask,wl,-99)-h,p)>.04)&(near(riv,p)<2); iv=np.flatnonzero(wp&~np.r_[False,wp[:-1]]); done=True
            for i0 in iv:
                i1=i0
                while i1+1<len(p) and wp[i1+1]: i1+=1
                A,B=p[max(i0-2,0)],p[min(i1+2,len(p)-1)]; u=B-A; ln=np.hypot(*u); u=u/max(ln,1e-6)
                if any(np.hypot(*(p[(i0+i1)//2]-(np.array(e['a'])+np.array(e['b']))/2))<9 and e.get('r')==len(roads) for e in bridges): continue
                old=[e for e in bridges if np.hypot(*(p[(i0+i1)//2]-(np.array(e['a'])+np.array(e['b']))/2))<60]
                if old: A,B=np.array(old[0]['a']),np.array(old[0]['b']); (A,B)=(B,A) if np.dot(B-A,u)<0 else (A,B); u=(B-A)/np.hypot(*(B-A)); old[0]['r']=len(roads)
                else:
                    # reta perpendicular à margem: alonga até terra firme nos dois lados
                    c=(A+B)/2; dv,iv_=min(((np.min(np.hypot(cc[0][:,0]-c[0],cc[0][:,1]-c[1])),k_) for k_,cc in enumerate(curves))); cc=curves[iv_][0]; ic=np.argmin(np.hypot(cc[:,0]-c[0],cc[:,1]-c[1])); tg=cc[min(ic+3,len(cc)-1)]-cc[max(ic-3,0)]; nrm=np.array([-tg[1],tg[0]])/np.hypot(*tg); nrm=nrm if nrm@u>0 else -nrm; u=nrm*.8+u*.2; u/=np.hypot(*u); c=cc[ic]
                    def ext(s_):
                        for m_ in np.arange(4,120,1.):
                            e_=c+u*s_*m_
                            if near(riv,e_[None])[0]>4.5 and near(h-np.where(mask,wl,-99),e_[None])[0]>.25: return e_
                        return c+u*s_*60
                    A,B=ext(-1),ext(1); bridges.append(dict(a=A.tolist(),b=B.tolist(),r=len(roads)))
                kp=lambda e_:np.hypot(p[:,0]-e_[0],p[:,1]-e_[1]); ia=i0; ib=i1
                while ia>0 and (np.hypot(*(p[ia]-A))<34 or (p[ia]-A)@u>-22): ia-=1
                while ib<len(p)-1 and (np.hypot(*(p[ib]-B))<34 or (p[ib]-B)@u<22): ib+=1
                mid=np.array([A-u*14,A-u*5,A]+[A+(B-A)*t_ for t_ in np.linspace(.12,.88,7)]+[B,B+u*5,B+u*14]); pre=p[:ia+1][::max(1,8)] if ia>8 else p[:1]; pos=p[ib:][::-1][::8][::-1] if len(p)-ib>8 else p[-1:]; p=dens(np.vstack([pre,mid,pos])); done=False; break
            if done: break
        # sem repetir por cima uma estrada que já existe: a nova começa e termina onde se separa dela
        if roads:
            nr=cKDTree(np.vstack([np.array(r_) for r_ in roads])).query(p)[0]<5; fora=np.flatnonzero(~nr)
            if len(fora)<16: continue
            p=p[max(fora[0]-12,0):min(fora[-1]+13,len(p))]
        roads.append(p.round(1).tolist()); d,i=dist_poly(p,X,Z); hs=near(gaussian_filter(h,3),p); wlp=near(wl,p); mk=near(mask.astype(float),p)>.5; hs=gaussian_filter1d(hs,14,mode='nearest'); hs=np.where(mk&(near(riv,p)>=2),np.maximum(hs,wlp+.55),hs); h0=hs; inb=np.zeros(len(p),bool)
        for e in bridges:
            A,B=np.array(e['a']),np.array(e['b']); ln=np.hypot(*(B-A)); u=(B-A)/ln; t=(p-A)@u; o=np.abs((p-A)@np.array([-u[1],u[0]])); on=(o<2.5)&(t>-1)&(t<ln+1)
            if on.sum()<3: continue
            if 'y' not in e: lvb=float(near(wl,(A+(B-A)*.5)[None])[0]); e['y']=[round(max(float(near(h,A[None])[0]),lvb+1.15),2),round(max(float(near(h,B[None])[0]),lvb+1.15),2)]
            inb|=on; 
            for E_,y_ in((A,e['y'][0]),(B,e['y'][1])): dd=np.hypot(p[:,0]-E_[0],p[:,1]-E_[1]); hs=np.where(~on,np.maximum(hs,y_-.02-.11*np.maximum(dd-1.5,0)),hs); hs=np.where(~on&(dd<26),np.minimum(hs,y_-.02+.13*np.maximum(dd-1.5,0)),hs)
        # rampa suave em cada trecho entre pontes; quem encosta na ponte sai na altura do tabuleiro
        fo=np.flatnonzero(~inb); pte=[(np.array(e[k_]),y_) for e in bridges for k_,y_ in(('a',e['y'][0]),('b',e['y'][1])) if 'y' in e]
        for r in np.split(fo,np.flatnonzero(np.diff(fo)>1)+1):
            if len(r)<6: continue
            y=hs[r].copy()
            for k_,viz in((0,r[0]-1),(-1,r[-1]+1)):
                if 0<=viz<len(p): y[k_]=min(pte,key=lambda q:np.hypot(*(q[0]-p[viz])))[1]-.02
            hs[r]=rampa(p[r],y,.23)
        hs=np.where(~inb&mk&(near(riv,p)>=2),np.maximum(hs,wlp+.55),hs); alc=np.minimum(9.5+2.*np.abs(gaussian_filter1d(np.where(inb,0,hs-h0),4,mode='nearest')),31.)
        dk=np.where(inb[i],0,1); hs=np.where(inb,0,hs); fg=np.where(inb,0,folga(p)); larg.append(fg); de=np.maximum(d-fg[i],0); m=(de<np.maximum(alc[i],16))&(dk>0); t=hs[i]; k=S(alc[i],2.6,de)*dk; h=np.where(m,h*(1-k)+t*k,h); de=np.where(d<1.8,d,np.maximum(de,1.8)); road=np.minimum(road,np.where(inb[i]&(d<16),np.maximum(d,6.),de))
    for e in bridges: e.pop('r',None); e['a']=[round(v,2) for v in e['a']]; e['b']=[round(v,2) for v in e['b']]
    print('trilhas %.1fs'%(time.time()-t0),[len(r_) for r_ in roads],'curvas alargadas %d m'%sum(int((f_>.5).sum()) for f_ in larg),'pontes',[(round(float(np.hypot(e['a'][0]-e['b'][0],e['a'][1]-e['b'][1]))),e.get('y')) for e in bridges],flush=True)
    # miúdos do relevo fora de trilhas e postos
    pad=np.minimum.reduce([np.hypot(X-s['x'],Z-s['z'])/(34 if s['n']=='sede' else 20) for s in info]); fr=S(3,9,road)*S(1.,1.6,pad); h+=fr*(.17*fbm(X,Z,1/9,3,83))*np.where(mask,S(-.2,.6,np.abs(h-wl)),1)
    WT=wet(); wd=distance_transform_edt(~WT)*CELL; hw=np.where(mask,h-wl,np.maximum(h-wl,.5+.05*wd)); hw=hw+S(40,140,wd)*10*(name!='pantanal')
    # torres de caça: boa vista, perto de clareira e água
    gy,gx=np.gradient(gaussian_filter(h,1.2),CELL); slope=np.hypot(gx,gy); big=gaussian_filter(h,40); prom=gaussian_filter(h,3)-big
    tw=[]; sc=S(.35,.05,gaussian_filter(slope,4))*(1+S(0,6,prom))*S(420,60,wd)*(hw>1.)*(wd>22)*(road>25)*(pad>5)*(np.abs(X)<1850)*(np.abs(Z)<1850); sc=sc*rs.uniform(.6,1,sc.shape)
    for _ in range(C['towers']):
        j,i=np.unravel_index(np.argmax(sc),sc.shape); 
        if sc[j,i]<=.02: break
        yaw=math.atan2(-gx[j,i],-gy[j,i]); y=flat(ax[i],ax[j],3.,7.,.6); tw.append(dict(x=float(ax[i]),z=float(ax[j]),y=round(float(y),2),a=round(yaw,2))); sc*=(np.hypot(X-ax[i],Z-ax[j])>430)
    h=h.astype(np.float32); gy,gx=np.gradient(h.astype(np.float64),CELL); ny=1/np.sqrt(1+gx**2+gy**2); nx=-gx*ny; nz=-gy*ny; slope=np.hypot(gx,gy)
    # oclusão do relevo em várias escalas
    ao=np.ones_like(h)
    for sg,k in((3,.5),(10,.32),(34,.16)): ao-=np.clip((gaussian_filter(h,sg)-h)/(sg*CELL)*k*1.6,-.10,.42)
    ao=np.clip(ao,.25,1.1)/1.1
    # chão e cobertura (hw = altura acima da água mais próxima)
    n1=fbm(X,Z,1/260,4,101); n2=fbm(X,Z,1/55,4,111); n3=fbm(X,Z,1/14,3,121); dep=np.where(WT,wl-h,0.); flatk=S(.75,.35,slope); clear=S(6,14,road)*S(1.15,1.9,pad)
    for t in tw: clear=clear*S(6.5,13,np.hypot(X-t['x'],Z-t['z']))
    if name=='serra':
        forest=S(-.20,.16,n1+.38*n2+.12*S(20,160,h)-.25*S(24,6,wd))*S(1.1,.7,slope)*S(330,250,h+18*n2)*S(1.0,2.2,hw); needle=S(20,120,h+45*n1); grass=(1-forest*.72)*flatk*S(350,260,h)*S(.4,1.2,hw); dirt=np.clip(S(.35,.7,n2+.2)*.35+S(7,1,wd)*.9,0,1); sand=S(1.8,.4,hw)*.9*S(50,20,wd); litter=forest*S(-.5,.1,n3+.45)
        rock=S(.72,1.0,slope+.12*n2)+S(300,380,h+22*n2)*.6; rock=np.maximum(rock,foam*.8*(riv<5)); snow=S(330,430,h+26*n2)*S(1.2,.7,slope)
    elif name=='pantanal':
        up=S(.6,2.0,h); forest=up*S(-.10,.24,n1*.8+.5*n2+.10)*S(1.4,.9,slope); forest=np.maximum(forest,S(34,12,riv)*S(1,5,riv)*S(.6,1.2,h)*S(-.25,.1,n2)); needle=forest*0; grass=(1-forest*.8)*S(-.35,.25,h)*flatk; dirt=np.clip(S(1.1,.15,h)*.8+S(.4,.7,n2)*.25,0,1); sand=S(.35,.6,n2)*S(9,2,np.abs(riv-3))*.9; litter=forest*S(-.5,.1,n3+.4); rock=S(.8,1.1,slope+.15*n2); snow=h*0
    else:
        sea=S(420,250,dist_poly(np.stack([ax,1080+230*fbm(ax[None],ax[None]*0,1/1100,3,41)[0]+60*gn(ax[None],ax[None]*0,1/260,44)[0]],1),X,Z)[0])*(h<16); sea=np.where(Z>1500,1.,sea); co=S(9,3,h)*sea; rv=S(95,24,np.minimum(riv,wd*1.4+4))*S(.7,1.5,hw)
        forest=np.maximum(rv*S(-.45,.02,n2),S(-.02,.34,n1*.75+.5*n2)*.62)*S(.9,.55,slope)*(1-co)*S(1.0,2.0,hw); needle=forest*0; dn=S(5.5,2.2,h)*sea; grass=S(.3,1.2,hw)*flatk*(1-dn*.92)*S(-.85,-.2,n2+n1*.4+.35); dirt=np.clip(S(.05,.5,n2+.15*n1)*.7+S(12,1,wd)*.9,0,1); sand=np.maximum(dn,S(1.6,.2,h)*sea); litter=rv*.5; rock=S(.62,.92,slope+.14*n2)
        for x,z,r in kop: rock=np.maximum(rock,S(1.0,.75,np.hypot(X-x,Z-z)/r+.15*n2)*.8); forest*=S(.7,1.05,np.hypot(X-x,Z-z)/r)
        snow=h*0
    forest*=clear; roadm=S(3.1,2.2,road); padm=S(.52,.20,pad+.15*n3+.10*n2); grass=grass*S(1.8,3.4,road)*(1-.93*padm)*(.62+.38*S(.6,1.3,pad))*(1-rock.clip(0,1)*.9); np.clip(rock,0,1,out=rock)
    ruts=roadm*(.45+.55*S(.55,.25,np.abs(road-1.05)))
    # imagem do mapa para jogar
    q2=2; g=lambda A:A[::q2,::q2][:1024,:1024]; sh=np.clip(.62+.9*(nx*-.55+nz*-.45)+.25*(ny-.8),.25,1.25); base_c={'serra':((.56,.60,.42),(.33,.45,.30)),'pantanal':((.62,.66,.44),(.34,.48,.29)),'savana':((.78,.70,.48),(.47,.53,.30))}[name]
    c=np.array(base_c[0])*(1-g(forest))[...,None]+np.array(base_c[1])*g(forest)[...,None]; c=c*(1-.5*g(rock))[...,None]+np.array((.60,.57,.53))*.5*g(rock)[...,None]; c=c*(1-g(sand)*.7)[...,None]+np.array((.86,.79,.60))*.7*g(sand)[...,None]; c=c*(1-g(snow))[...,None]+.95*g(snow)[...,None]; c*=g(sh)[...,None]
    st={'serra':20.,'pantanal':10.,'savana':10.}[name]; cv=h/st; ct=np.abs(cv-np.round(cv))/np.maximum(slope*CELL/st,1e-4); c*=1-.30*(S(1.1,.4,g(ct))*S(.5,1.5,g(np.round(cv))))[...,None]
    w_=g(np.where(mask,S(.05,-.05,h-wl),0)); wc=np.array((.36,.54,.62))*(1-.45*g(S(0,9,dep)))[...,None]; c=c*(1-w_)[...,None]+wc*w_[...,None]; r_=g(S(4.2,2.8,road)); c=c*(1-r_)[...,None]+np.array((.93,.86,.68))*r_[...,None]
    im=Image.fromarray((np.clip(c,0,1)*255).astype('u1')).resize((2048,2048),Image.LANCZOS); dr=ImageDraw.Draw(im); mp=lambda e:tuple((v-H0)/2 for v in e)
    for e in bridges: dr.line([mp(e['a']),mp(e['b'])],fill=(92,66,42),width=7); dr.line([mp(e['a']),mp(e['b'])],fill=(214,180,130),width=4)
    im.save(OUT+name+'/mapa.png')
    print('chão %.1fs'%(time.time()-t0),'altura %.1f %.1f'%(h.min(),h.max()),'nível %.1f %.1f'%(wl[WT].min(),wl[WT].max()),'mata %.2f'%forest.mean(),'água %.2f'%WT.mean(),'torres',len(tw),flush=True)
    if preview: return
    h.tofile(OUT+name+'/altura.bin'); px=lambda *a:np.stack([(np.clip(q[:2048,:2048],0,1)*255+.5).astype('u1') for q in a],-1)
    wl[::2,::2].astype('<f4').tofile(OUT+name+'/agua.bin'); m2=gaussian_filter(mask.astype(float),.6); Image.fromarray(np.stack([(np.clip(q[::2,::2],0,1)*255+.5).astype('u1') for q in(fx*.5+.5,fz*.5+.5,gaussian_filter(foam,2),m2)],-1),'RGBA').save(OUT+name+'/correnteza.png')
    Image.fromarray(px(nx*.5+.5,nz*.5+.5,ao,snow),'RGBA').save(OUT+name+'/normal.png'); Image.fromarray(px(litter,grass,dirt,sand),'RGBA').save(OUT+name+'/chao_a.png'); Image.fromarray(px(np.maximum(ruts,padm*.62),rock,forest,S(14,0,wd)),'RGBA').save(OUT+name+'/chao_b.png')
    # relevo distante: 16 km em malha de 16 m
    M=1025; af=-8192+np.arange(M)*16.; XF,ZF=np.meshgrid(af,af); hf=base(name,XF,ZF).astype(np.float64); ins=(np.abs(XF)<=2048)&(np.abs(ZF)<=2048); hs=gaussian_filter(h,1.5); smp=lambda A,x,z:map_coordinates(A,[(z-H0)/CELL,(x-H0)/CELL],order=1); ed=np.maximum(np.abs(XF),np.abs(ZF))-2048; bd=ed==0; hf[ins]=smp(hs,XF[ins],ZF[ins]); hf[bd]=smp(h,XF[bd],ZF[bd]); cx=np.clip(XF,-2048,2048);cz=np.clip(ZF,-2048,2048); he=smp(h,cx,cz); b0=base(name,cx,cz); k=S(700,0,ed); out=~ins; hf[out]=(hf+(he-b0)*k)[out]
    wf=np.where(hf<0,0.,-1000.); wf[ins]=np.where(smp(mask.astype(float),XF[ins],ZF[ins])>.5,smp(wl,XF[ins],ZF[ins]),-1000.)
    for p,lv,L,w in curves:
        for e,f_,le in((p[0],p[8],lv[0]),(p[-1],p[-9],lv[-1])):
            if max(abs(e[0]),abs(e[1]))>2000:
                dr=(e-f_)/np.linalg.norm(e-f_); Ls=np.arange(0,6500,20.); c_=e+np.outer(Ls,dr)+np.stack([np.sin(Ls/420.)*90,np.cos(Ls/520.)*70-70],1)*np.minimum(Ls/900,1)[:,None]**1.5; d,ii=dist_poly(c_,XF,ZF); lf=le+(Ls*.012 if lv[-1]>1 and le>1 else Ls*0)[ii]; q_=d-w; hf=np.where(out,np.where(q_<9,lf-3.2*S(9,-8,q_)+.4*S(-2,9,q_),np.minimum(hf,np.maximum(lf+.4,lf+.4+(hf-lf)*S(0,420,q_)))),hf); wf=np.where(out&(q_<34),lf,wf)
    hf.astype('<f4').tofile(OUT+name+'/longe.bin'); wf.astype('<f4').tofile(OUT+name+'/longe_agua.bin')
    nodes(name,h,(hf,(wf>-900)&(hf<wf+.6)),mask&(h<wl+.35),grass*S(-.05,.15,np.where(mask,h-wl,1.)))
    plants(name,X,Z,h,slope,forest,grass,rock,sand,wd,riv,road,pad,clear,n1,n2,n3,dep,kop,rs,snow,hw,wl); print('plantas %.1fs'%(time.time()-t0),flush=True)
    zones(name,X,Z,h,slope,forest,grass,wd,dep,road,pad,rock,info,rs,dict(sites=info,towers=tw,roads=[r[::2] for r in roads],rivers=[r[::4] for r in RP],lagoas=ponds,pontes=bridges,hmin=float(h.min()),hmax=float(h.max()),kopjes=[[round(float(v),1) for v in k] for k in kop]),hw,WT); print(name,'pronto %.1fs'%(time.time()-t0))

def scatter(D,step,rs,mx=10**7):
    """grade sorteada: D = densidade 0..1 por célula de lado step (m)"""
    k=int((W-8)/step); u=H0+4+(np.arange(k)+.5)*step; gx,gz=np.meshgrid(u,u); gx=gx+rs.uniform(-.48,.48,gx.shape)*step; gz=gz+rs.uniform(-.48,.48,gz.shape)*step; d=map_coordinates(D,[(gz-H0)/CELL,(gx-H0)/CELL],order=1); m=rs.random(d.shape)<d; return np.stack([gx[m],gz[m]],1)
ATLAS=dict(serra=['abeto_a','abeto_b','pinheiro_a','pinheiro_b','alamo_a','alamo_b','carvalho','seco'],pantanal=['mata1','mata2','mata3','acuri','caranda','ipe_rosa','ipe_amarelo','seco'],savana=['acacia_a','acacia_b','marula','baoba','coqueiro','espinheiro','seco'])
def nodes(name,h,hf,WTn,grass):
    """altura mínima/máxima e presença de água por nó da quadtree. Níveis 0-2 cobrem o mapa; 3-8 cobrem 16 km"""
    def pyr(a,b,k,f):      # blocos de k células com borda
        n=(a.shape[0]-1)//k; lo=np.full((n,n),1e9);hi=np.full((n,n),-1e9)
        c=a[:-1,:-1].reshape(n,k,n,k); lo=c.min((1,3));hi=c.max((1,3)); d=b[:-1,:-1].reshape(n,k,n,k).max((1,3)); p=lambda q,g:np.maximum.reduce([np.roll(q,(i,j),(0,1)) for i in(0,-1) for j in(0,-1)]) if g else np.minimum.reduce([np.roll(q,(i,j),(0,1)) for i in(0,-1) for j in(0,-1)]); return lo,hi,d
    L=[]; a=[pyr(h,WTn,32,0)]
    up=lambda t:tuple(f(q.reshape(q.shape[0]//2,2,q.shape[1]//2,2),(1,3)) for f,q in zip((np.min,np.max,np.max),t))
    a.append(up(a[0]));a.append(up(a[1])); f3=pyr(hf[0],hf[1],32,0); i3=up(a[2]); f3=[q.copy() for q in f3]
    for q,z in zip(f3,i3): q[12:20,12:20]=z
    a.append(tuple(f3))
    for _ in range(5): a.append(up(a[-1]))
    np.concatenate([np.stack([l-1.,m+1.,w.astype(float)],-1).ravel() for l,m,w in a]).astype('<f4').tofile(OUT+name+'/nos.bin'); print('   nós',[q[0].shape[0] for q in a],'com água',int(a[0][2].sum()))
    g=np.clip(grass[:2048,:2048],0,1).reshape(256,8,256,8).max((1,3)); (g*255).astype('u1').tofile(OUT+name+'/relva.bin')
def keep(name):
    """os mapas de dados vão no jogo como estão, sem o importador mexer"""
    for f in('normal','chao_a','chao_b','correnteza'): open(OUT+name+f'/{f}.png.import','w').write('[remap]\n\nimporter="keep"\n')
PLANTS={}
def plants(name,X,Z,h,slope,forest,grass,rock,sand,wd,riv,road,pad,clear,n1,n2,n3,dep,kop,rs,snow,hw,wl):
    at=lambda A,p:map_coordinates(A,[(p[:,1]-H0)/CELL,(p[:,0]-H0)/CELL],order=1); L={}
    def put(kind,p,h0,h1,sink=.0,tilt=.0,flat_=False,y=None):
        if len(p)==0: return
        n=len(p); s=rs.uniform(h0,h1,n)*rs.uniform(.92,1.08,n); a=rs.uniform(0,2*np.pi,n); yy=at(h,p)-sink*s if y is None else at(wl,p)+y; B=np.zeros((n,12),np.float32); ca,sa=np.cos(a)*s,np.sin(a)*s; tx=rs.normal(0,tilt+1e-9,n);tz=rs.normal(0,tilt+1e-9,n)
        if flat_:   # deitado sobre a encosta
            gx=(at(h,p+[1.5,0])-at(h,p-[1.5,0]))/3;gz=(at(h,p+[0,1.5])-at(h,p-[0,1.5]))/3; tx=tx-gx;tz=tz-gz
        # base = Ry(a) inclinada: coluna y = (tx,1,tz)
        B[:,0]=ca;B[:,1]=tx*s;B[:,2]=sa;B[:,3]=p[:,0]; B[:,4]=-(tx*ca-tz*sa);B[:,5]=s;B[:,6]=-(tx*sa+tz*ca);B[:,7]=yy; B[:,8]=-sa;B[:,9]=tz*s;B[:,10]=ca;B[:,11]=p[:,1]; L.setdefault(kind,[]).append(B)
    def split(p,kinds,w):
        """w: função (pontos)->pesos por espécie"""
        q=np.maximum(np.stack(w(p),1),0)+1e-6; q/=q.sum(1)[:,None]; c=np.cumsum(q,1); r=rs.random(len(p))[:,None]; i=(r>c).sum(1); return {k:p[i==j] for j,k in enumerate(kinds)}
    ok=(hw>.35)
    if name=='serra':
        p=scatter(forest*ok*.96,5.0,rs); alt=lambda p:at(h,p)
        q=split(p,['abeto_a','abeto_b','pinheiro_a','pinheiro_b','alamo_a','alamo_b','carvalho','seco'],lambda p:[S(30,150,alt(p))*1.2+.12,S(40,170,alt(p))*1.3+.12,S(5,60,alt(p))*S(260,120,alt(p))*.8,S(5,60,alt(p))*S(260,140,alt(p))*.8,S(-.05,.35,at(n2,p))*S(170,60,alt(p))*2.2,S(-.05,.35,at(n2,p))*S(150,50,alt(p))*1.7,S(.1,-.35,at(n2,p))*S(110,30,alt(p))*1.5,alt(p)*0+.045])
        for k,(a,b) in dict(abeto_a=(17,27),abeto_b=(9,18),pinheiro_a=(16,24),pinheiro_b=(12,19),alamo_a=(11,17),alamo_b=(8,13),carvalho=(9,14),seco=(7,13)).items(): put(k,q[k],a,b,.012)
        lone=scatter((1-forest)*grass*clear*ok*.05,14.,rs); q=split(lone,['alamo_b','carvalho','abeto_b'],lambda p:[alt(p)*0+1,alt(p)*0+1,alt(p)*0+.7]); put('alamo_b',q['alamo_b'],7,12,.012);put('carvalho',q['carvalho'],9,15,.012);put('abeto_b',q['abeto_b'],7,14,.012)
        und=scatter(clear*ok*(1-rock)*(forest*.42+.10*S(.1,.4,n2)),4.6,rs); q=split(und,['arbusto_a','arbusto_b','samambaia','muda'],lambda p:[alt(p)*0+.8,alt(p)*0+.8,S(.2,.7,at(forest,p))*2.6,S(.2,.7,at(forest,p))*.5]); put('arbusto_a',q['arbusto_a'],.9,2.1,.03);put('arbusto_b',q['arbusto_b'],.8,1.9,.03);put('samambaia',q['samambaia'],.55,1.05,.03);put('muda',q['muda'],1.4,4.5,.02)
        put('tronco',scatter(forest*clear*ok*.35*S(.6,.3,slope),26.,rs),.9,1.5,.0,.0,True); fl=scatter(grass*(1-forest)*clear*S(.0,.35,n3)*ok*.5,3.2,rs); put('flor_branca',fl[::2],.32,.55);put('flor_amarela',fl[1::2],.30,.5)
        rk=scatter(np.clip(rock*.30+S(6,1,wd)*.10+.012,0,1)*clear*(hw>-.8)*(1-snow*.7),7.,rs); tj=scatter(S(1.2,.2,hw)*S(-.9,-.2,hw)*S(-.1,.3,n2)*(slope<.4)*clear*.8,1.7,rs); put('taboa',tj,1.3,2.1,.0)
    elif name=='pantanal':
        p=scatter(forest*ok*.93,5.4,rs); zz=lambda p:at(h,p)*0+1.
        q=split(p,['mata1','mata2','mata3','acuri','caranda','ipe_rosa','ipe_amarelo','seco'],lambda p:[zz(p),zz(p),zz(p)*.9,zz(p)*1.1,zz(p)*.35,S(.0,.35,at(n1,p))*.45+.05,S(.0,-.35,at(n1,p))*.45+.05,zz(p)*.05])
        for k,(a,b) in dict(mata1=(10,17),mata2=(9,15),mata3=(11,18),acuri=(5,9),caranda=(7,12),ipe_rosa=(9,14),ipe_amarelo=(8,13),seco=(7,12)).items(): put(k,q[k],a,b,.012)
        op=scatter((1-forest)*clear*S(.9,1.8,h)*.13*S(-.4,.2,n1),13.,rs); q=split(op,['caranda','ipe_rosa','mata2','ipe_amarelo'],lambda p:[zz(p)*1.6,zz(p)*.18,zz(p)*.5,zz(p)*.2]); put('caranda',q['caranda'],7,12,.012);put('ipe_rosa',q['ipe_rosa'],8,12,.012);put('mata2',q['mata2'],8,12,.012);put('ipe_amarelo',q['ipe_amarelo'],8,12,.012)
        und=scatter(clear*ok*(1-rock)*(forest*.55+.08*S(.1,.4,n2)),4.0,rs); q=split(und,['arbusto_c','arbusto_d','pacova','samambaia'],lambda p:[zz(p),zz(p),S(.3,.7,at(forest,p))*1.3,S(.3,.7,at(forest,p))]); put('arbusto_c',q['arbusto_c'],1.,2.6,.03);put('arbusto_d',q['arbusto_d'],.9,2.2,.03);put('pacova',q['pacova'],1.4,2.7,.02);put('samambaia',q['samambaia'],.6,1.1,.03)
        put('taboa',scatter(S(.45,.0,h)*S(-.9,-.35,h)*S(.02,.38,n2+.5*n3)*clear*.85,1.6,rs),1.5,2.6); lil=scatter((riv>4)*S(-.25,-.5,h)*S(-2.2,-1.5,h)*S(.0,.3,n2+.4*n3)*.75,3.4,rs); put('vitoria',lil,.9,1.9,y=.03); put('aguape',scatter(S(-.15,-.4,h)*S(-2.4,-1.6,h)*S(.12,.4,-n2+.4*n3)*.9,1.15,rs),.35,.6,y=.0)
        put('tronco',scatter(forest*clear*ok*.35,24.,rs),.9,1.4,.0,.0,True); rk=scatter(np.clip(rock*.3+.002,0,1)*clear*ok,8.,rs)
    else:
        zz=lambda p:at(h,p)*0+1.; p=scatter(np.clip(forest*.80+.050*grass*S(-.3,.3,n1),0,1)*clear*S(1.,2.,hw)*(1-S(5.5,3.,h)*S(300,900,Z)),7.4,rs); rv=lambda p:S(110,40,np.minimum(at(riv,p),at(wd,p)*1.5))
        q=split(p,['acacia_a','acacia_b','marula','espinheiro_g','seco'],lambda p:[zz(p)*1.1,zz(p)*1.1,rv(p)*3.2+.12,zz(p)*.5,zz(p)*.10])
        for k,(a,b) in dict(acacia_a=(6,10.5),acacia_b=(4.5,8),marula=(8,13),espinheiro_g=(3,4.6),seco=(5,8)).items(): put(k if k!='espinheiro_g' else 'espinheiro',q[k],a,b,.012)
        bb=scatter(grass*(1-forest)*clear*S(3,6,hw)*(slope<.25)*.20,95.,rs); put('baoba',bb,10,15,.01); put('coqueiro',scatter(S(1.6,2.6,h)*S(6.5,4.,h)*S(500,900,Z)*S(-.1,.35,n2)*clear*.6,9.,rs),7,12,.012,.09)
        und=scatter(clear*ok*(1-rock)*S(.8,2.,hw)*(1-S(5.,3.,h)*S(300,900,Z)*.8)*(forest*.32+.055),5.2,rs); q=split(und,['espinheiro','arbusto_seco'],lambda p:[zz(p),zz(p)*1.3]); put('espinheiro',q['espinheiro'],1.2,2.6,.03);put('arbusto_seco',q['arbusto_seco'],.7,1.6,.03)
        put('cupinzeiro',scatter(grass*(1-forest)*clear*S(3,6,hw)*(slope<.3)*.30,42.,rs),1.2,2.9,.04); put('tronco',scatter(forest*clear*ok*.2,30.,rs),.9,1.3,.0,.0,True); put('taboa',scatter(S(.6,.1,hw)*S(-.6,-.1,hw)*(h>.4)*S(-.1,.3,n2)*.8,1.6,rs),1.3,2.2)
        rk=scatter(np.clip(rock*.34+.006,0,1)*clear*(hw>-1),6.5,rs)
    b=rs.random(len(rk)); sz=at(rock,rk); put('rocha_a',rk[b<.34],.5,2.2,.22,.25);put('rocha_b',rk[(b>=.34)&(b<.67)],.4,1.9,.22,.25);put('rocha_c',rk[b>=.67],.6,2.6,.25,.2)
    if name=='savana':
        for x,z,r in kop:
            a=rs.uniform(0,6.28,26);d=np.sqrt(rs.random(26))*r*.75; put('rocha_a',np.stack([x+np.cos(a)*d,z+np.sin(a)*d],1)[:13],2.6,7.5,.30,.25);put('rocha_c',np.stack([x+np.cos(a)*d,z+np.sin(a)*d],1)[13:],2.6,7.,.30,.25)
    else: cl=scatter(rock*S(.8,1.1,slope)*.10,17.,rs); put('rocha_c',cl,2.5,6.,.35,.25)
    # árvores vistas de longe: célula de 256 m, 16 números por árvore (matriz + espécie)
    A=ATLAS[name]; T=[]
    for i,k in enumerate(A):
        if k in L: B=np.vstack(L[k]); T.append(np.c_[B,np.full(len(B),i),np.zeros((len(B),3))].astype(np.float32))
    T=np.vstack(T); c=np.clip(((T[:,11]-H0)//256).astype(int),0,15)*16+np.clip(((T[:,3]-H0)//256).astype(int),0,15); o=np.argsort(c,kind='stable'); T[o].tofile(OUT+name+'/arvores.bin'); np.searchsorted(c[o],np.arange(257)).astype('<i4').tofile(OUT+name+'/arvores_cel.bin'); print('   árvores',len(T))
    # células de 64 m; ordem por célula
    f=open(OUT+name+'/plantas.bin','wb'); idx={}; off=0; CS=64; nc=W//CS
    for k,v in sorted(L.items()):
        B=np.vstack(v); c=np.clip(((B[:,11]-H0)//CS).astype(int),0,nc-1)*nc+np.clip(((B[:,3]-H0)//CS).astype(int),0,nc-1); o=np.argsort(c,kind='stable'); B=B[o];c=c[o]; st=np.searchsorted(c,np.arange(nc*nc+1)); f.write(B.tobytes()); idx[k]=dict(off=off,n=len(B)); st.astype('<i4').tofile(OUT+name+f'/cel_{k}.bin'); off+=B.nbytes
    json.dump(idx,open(OUT+name+'/plantas.json','w')); print('  ',{k:v['n'] for k,v in idx.items()})
# espécie: (rebanhos, tamanho min, max, peso mata, peso campo, perto d'água, relevo máx)
FAUNA=dict(serra=dict(cervo=(9,3,7),corca=(10,1,4),alce=(6,1,2),javali=(8,3,7),urso=(5,1,1),lobo=(4,3,5),raposa=(7,1,2),lebre=(10,1,3)),
 pantanal=dict(jacare=(13,1,4),onca=(5,1,1),capivara=(9,4,9),pantaneiro=(9,1,4),javali=(8,3,8),agua=(6,3,7),raposa=(5,1,2)),
 savana=dict(bufalo=(6,5,9),leao=(5,2,4),leopardo=(5,1,1),impala=(9,5,10),cudo=(7,2,5),facochero=(8,2,5),jacare=(6,1,3),lebre=(6,1,2)))
def zones(name,X,Z,h,slope,forest,grass,wd,dep,road,pad,rock,info,rs,meta,hw,WT):
    q=8; G=lambda A:gaussian_filter(np.asarray(A,float),4)[::q,::q]; F,g,wdq,sl,hq,rk=G(forest),G(grass),wd[::q,::q],G(slope),G(hw),G(rock); Xq,Zq=X[::q,::q],Z[::q,::q]; inb=(np.abs(Xq)<1880)&(np.abs(Zq)<1880)&(pad[::q,::q]>4.5); land=(hq>.5)&(sl<.5)&inb; shore=(wdq>1)&(wdq<14)&(sl<.35)&inb&(hq>.05)
    if name=='savana': shore&=(Zq<720)       # não bebem água do mar
    herds=[]
    lm,_=label(land); big=np.argmax(np.bincount(lm.ravel())[1:])+1; land&=(lm==big)
    def pick(w,near=None,r0=0,r1=1e9):
        p=w.astype(float).copy()
        if near is not None: d=np.hypot(Xq-near[0],Zq-near[1]); p=p*(d>r0)*(d<r1)
        s=p.sum()
        if s<=0: return None
        i=rs.choice(p.size,p=(p/s).ravel()); return (float(Xq.flat[i]+rs.uniform(-6,6)),float(Zq.flat[i]+rs.uniform(-6,6)))
    for sp,(n,a,b) in FAUNA[name].items():
        cs=[]
        for k in range(n):
            for tr in range(60):
                if sp=='jacare':
                    m=(hq<-.4)&(hq>-3.5)&inb&(wdq*0==0); m&=(distance_transform_edt(hq<0)*16<70); 
                    if name=='savana': m&=(Zq<700)
                    dr=pick(m); 
                    if dr is None: break
                    rst=pick(shore,dr,0,90) or dr; fd=dr
                else:
                    wf={'urso':.9,'lobo':.9,'onca':1.,'leopardo':.8,'alce':.8,'javali':.8,'corca':.7,'cervo':.6}.get(sp,.35); ct=pick(land*(.05+wf*F+(1-wf)*g))
                    if ct is None: break
                    if any(np.hypot(ct[0]-c[0],ct[1]-c[1])<(900 if tr<30 else 450) for c in cs): continue
                    dr=pick(shore,ct,0,700); rst=pick(land*(F>.45)*(sl<.35),ct,20,480) or pick(land,ct,20,480); fd=pick(land*g*(F<.45)*(sl<.3),ct,20,480) or ct
                    if dr is None: 
                        if tr<50: continue
                        dr=fd
                cs.append(dr if sp=='jacare' else ct); herds.append(dict(sp=sp,n=int(rs.integers(a,b+1)),rest=[round(v,1) for v in rst],drink=[round(v,1) for v in dr],feed=[round(v,1) for v in fd])); break
    meta['herds']=herds; from collections import Counter; print('  rebanhos',dict(Counter(q_['sp'] for q_ in herds)),'animais',sum(q_['n'] for q_ in herds)); json.dump(meta,open(OUT+name+'/mapa.json','w'),separators=(',',':'))
if __name__=='__main__': main(sys.argv[1],len(sys.argv)>2)
