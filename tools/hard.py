"""Modelagem de peças rígidas (armas, veículos, objetos) e cozimento de cor, normal e brilho.
Metros; x direita, y cima, frente = -z."""
import numpy as np, math, json, os
import coat
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.interpolate import PchipInterpolator
nz=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12); A=np.asarray; V=lambda *a:np.array(a,float); S=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
class P:
    """peça: vértices, faces, material, nó"""
    def __init__(s,v,f,mat='azul',no='corpo',crease=.62,tag=''): s.v=A(v,float).reshape(-1,3);s.f=A(f,int).reshape(-1,3);s.mat=mat;s.no=no;s.cr=crease;s.tag=tag
    def c(s): return P(s.v.copy(),s.f.copy(),s.mat,s.no,s.cr,s.tag)
    def move(s,x=0,y=0,z=0): s.v=s.v+V(x,y,z); return s
    def scale(s,*k): s.v=s.v*(V(*k) if len(k)==3 else k[0]); return s
    def rot(s,ax,deg,o=(0,0,0)):
        a=math.radians(deg);c,q=math.cos(a),math.sin(a); R={'x':[[1,0,0],[0,c,-q],[0,q,c]],'y':[[c,0,q],[0,1,0],[-q,0,c]],'z':[[c,-q,0],[q,c,0],[0,0,1]]}[ax]; s.v=(s.v-V(*o))@A(R).T+V(*o); return s
    def mirror(s): v=s.v*V(-1,1,1); return P(v,s.f[:,::-1],s.mat,s.no,s.cr,s.tag)
    def set(s,**k):
        for a,b in k.items(): setattr(s,a,b)
        return s
def loft(rings,closed_caps=True,**k):
    """rings: lista de anéis (K,3) no mesmo sentido"""
    K=len(rings[0]); v=np.vstack(rings); f=[]
    for j in range(len(rings)-1):
        for i in range(K): a=j*K+i;b=j*K+(i+1)%K;c=a+K;d=b+K; f+=[[a,c,b],[b,c,d]]
    if closed_caps:
        for j,sg in((0,1),(len(rings)-1,-1)): m=len(v); v=np.vstack([v,rings[j].mean(0)]); f+=[[m,j*K+i,j*K+(i+1)%K][::sg] for i in range(K)]
    p=P(v,f,**k); return fixn(p)
def vol(p): t=p.v[p.f]; return np.einsum('ij,ij->i',t[:,0],np.cross(t[:,1],t[:,2])).sum()/6
def fixn(p):
    if vol(p)<0: p.f=p.f[:,::-1].copy()
    return p
def lathe(prof,K=28,ax='z',at=(0,0,0),**k):
    """perfil (posição no eixo, raio)"""
    a=np.linspace(0,2*np.pi,K,endpoint=False); R=[]
    for z,r in prof:
        r=max(r,1e-5); q=np.c_[np.cos(a)*r,np.sin(a)*r,np.full(K,z)]; R.append(q if ax=='z' else (np.c_[np.full(K,z),q[:,0],q[:,1]] if ax=='x' else np.c_[q[:,1],np.full(K,z),q[:,0]]))
    return loft(R,**k).move(*at)
def sup(hw,top,bot,ex=2.6,K=28,ex2=None,cx=0,hw2=None):
    """seção superelíptica: meia largura, topo, base (hw2 = lado esquerdo)"""
    a=np.linspace(0,2*np.pi,K,endpoint=False)+np.pi/K; c,s=np.cos(a),np.sin(a); ex2=ex2 or ex; e=np.where(s>0,ex,ex2); x=np.sign(c)*np.abs(c)**(2/e)*np.where(c<0,hw2 or hw,hw)+cx; m=(top+bot)/2; y=m+np.sign(s)*np.abs(s)**(2/e)*(top-bot)/2; return np.c_[x,y]
def zloft(st,n=48,K=28,ex=2.6,**k):
    """estações (z, meia largura, topo, base[, expoente]) interpoladas suavemente"""
    st=A([list(q)+[ex]*(5-len(q)) for q in st],float); f=[PchipInterpolator(st[:,0],st[:,i]) for i in range(1,5)]; zs=np.unique(np.r_[np.linspace(st[0,0],st[-1,0],n),st[:,0]]); return loft([np.c_[sup(f[0](z),f[1](z),f[2](z),f[3](z),K),np.full(K,z)] for z in zs],**k)
def rbox(cx,cy,cz,sx,sy,sz,b=.0012,seg=2,**k):
    """caixa com cantos arredondados; o eixo do loft é z"""
    b=min(b,sx/2*.95,sy/2*.95,sz/2*.95); t=np.linspace(0,np.pi/2,seg+1); R=[]
    def ring(off,z):
        hx,hy=sx/2-off,sy/2-off; r=max(b-off,1e-5) if off<b else 1e-5; q=[]
        for i,(ux,uy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            for u in t: a=u+i*np.pi/2; q.append([ux*(hx-r)+math.cos(a)*r,uy*(hy-r)+math.sin(a)*r,z])
        return A(q)
    for u in t: R.append(ring(b*(1-math.sin(u)),-sz/2+b*(1-math.cos(u))))
    for u in t[::-1]: R.append(ring(b*(1-math.sin(u)),sz/2-b*(1-math.cos(u))))
    return loft(R,**k).move(cx,cy,cz)
def tube(path,r,K=10,flat=None,up=(0,1,0),**k):
    """tubo por um caminho; flat=(largura,espessura) faz fita"""
    p=A(path,float); r=np.broadcast_to(A(r,float),len(p)); t=nz(np.gradient(p,axis=0)); e=nz(np.cross(t[0],A(up,float)+1e-6)); R=[]; a=np.linspace(0,2*np.pi,K,endpoint=False)
    for i in range(len(p)):
        e=nz(e-t[i]*(e@t[i])); g=np.cross(t[i],e)
        if flat: q=sup(flat[0]/2,flat[1]/2,-flat[1]/2,5,K); R.append(p[i]+np.outer(q[:,0],e)+np.outer(q[:,1],g))
        else: R.append(p[i]+np.outer(np.cos(a)*r[i],e)+np.outer(np.sin(a)*r[i],g))
    return loft(R,**k)
def curve(pts,n=24):
    from scipy.interpolate import CubicSpline
    p=A(pts,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1)**.5)]; return CubicSpline(d,p)(np.linspace(0,d[-1],n))
def extrude(poly,x0,x1,b=.001,**k):
    """contorno (z,y) extrudado em x com chanfro"""
    p=A(poly,float); 
    if (p[:,0]*np.roll(p[:,1],-1)-np.roll(p[:,0],-1)*p[:,1]).sum()<0: p=p[::-1]
    a=nz(np.roll(p,-1,0)-p); n=np.c_[a[:,1],-a[:,0]]; m=nz(n+np.roll(n,1,0)); m=m/np.maximum(np.sum(m*n,1,keepdims=True),.5); q=p-m*b; K=len(p); R=[np.c_[np.full(K,x),w[:,1],w[:,0]] for x,w in((x0,q),(x0+b,p),(x1-b,p),(x1,q))]; o=loft(R,False,**k); v=o.v;f=list(o.f)
    from mapbox_earcut import triangulate_float64 as ear
    t=ear(q,A([K],np.uint32)).reshape(-1,3)
    for j,sg in((0,1),(3,-1)): f+=[[j*K+c for c in tt][::sg] for tt in t]
    o.f=A(f); return fixn(o)
def boolean(a,b,op='-'):
    import manifold3d as m3
    def M(p):
        k=np.round(p.v*1e6).astype(np.int64); _,i,j=np.unique(k,axis=0,return_index=True,return_inverse=True); f=j.ravel()[p.f]; f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]; return m3.Manifold(m3.Mesh64(p.v[i],f.astype(np.uint64)) if hasattr(m3,'Mesh64') else m3.Mesh(p.v[i].astype('f4'),f.astype('u4')))
    x,y=M(a),M(b)
    if x.is_empty() or y.is_empty(): raise ValueError(f'malha aberta {a.tag} {b.tag} {x.status()} {y.status()}')
    r=x-y if op=='-' else (x+y if op=='+' else x^y); g=r.to_mesh(); o=a.c(); o.v=A(g.vert_properties)[:,:3].astype(float); o.f=A(g.tri_verts).astype(int); return o
def join(ps,**k): v=[p.v for p in ps]; f=[p.f+sum(len(q.v) for q in ps[:i]) for i,p in enumerate(ps)]; return P(np.vstack(v),np.vstack(f),ps[0].mat,ps[0].no,ps[0].cr,ps[0].tag).set(**k)
# ---------------------------------------------------------------- cozimento
def rays(v,f,Po,N,n,dist,seed=0,flip=False,bias=1e-4):
    import trimesh; from trimesh.ray.ray_pyembree import RayMeshIntersector as R
    m=trimesh.Trimesh(v,f,process=False); R=R(m); r=np.random.default_rng(seed); acc=np.zeros(len(Po),np.float32); t=nz(np.cross(N,np.where(np.abs(N[:,1:2])<.9,[[0,1,0]],[[1,0,0]]))); b=np.cross(N,t)
    for i in range(n):
        u=(i+r.random(len(Po)))/n; a=r.random(len(Po))*6.2831853; s=np.sqrt(u); d=t*(s*np.cos(a))[:,None]+b*(s*np.sin(a))[:,None]+N*np.sqrt(1-u)[:,None]
        if flip: d=-d
        o=Po+(N if not flip else -N)*bias; h=R.intersects_first(o,d); k=h>=0
        if k.any():
            tr=v[f[h[k]]]; nn=np.cross(tr[:,1]-tr[:,0],tr[:,2]-tr[:,0]); de=np.einsum('ij,ij->i',nn,d[k]); dd=np.einsum('ij,ij->i',nn,tr[:,0]-o[k])/np.where(np.abs(de)<1e-15,1e-15,de); acc[k]+=np.clip(1-dd/dist,0,1)
    return acc/n
def bake(parts,name,out,N=2048,mats=None,ao_d=.05,ed_d=.004,rays_n=20,ks=1.,info=None,extra=(),ret=False,occ=(),lisos=()):
    import xatlas,time; from make_animals import raster; from glb import GLB,crease_normals
    t0=time.time(); vs=[];ns=[];fs=[];mi=[];pi=[]; o=0; names=[]
    for i,p in enumerate(parts):
        n=crease_normals(p.v,p.f,p.cr); v=p.v[p.f.ravel()]; k=np.hstack([np.round(v,6),np.round(n,3)]); _,a,b=np.unique(k,axis=0,return_index=True,return_inverse=True); vs.append(v[a]);ns.append(n[a]);q=b.ravel().reshape(-1,3); q=q[(q[:,0]!=q[:,1])&(q[:,1]!=q[:,2])&(q[:,0]!=q[:,2])]; fs.append(q+o); o+=len(a); names.append(p.mat); pi+= [i]*len(q)
    v=np.vstack(vs);n=np.vstack(ns);f=np.vstack(fs);pi=A(pi); at=xatlas.Atlas(); at.add_mesh(v.astype('f4'),f.astype('u4'),n.astype('f4')); po=xatlas.PackOptions();po.resolution=N;po.padding=3;po.bilinear=True; co=xatlas.ChartOptions();co.max_iterations=2; at.generate(co,po); vm,fi,uv=at[0]; Vv=v[vm];Nn=n[vm]
    T=np.zeros_like(Vv);B=np.zeros_like(Vv); p0,p1,p2=(Vv[fi[:,i]] for i in range(3)); q0,q1,q2=(uv[fi[:,i]] for i in range(3)); e1=p1-p0;e2=p2-p0;d1=q1-q0;d2=q2-q0; r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=1/np.where(np.abs(r)<1e-16,1e-16,r); tt=(e1*d2[:,1:2]-e2*d1[:,1:2])*r[:,None]; bb=(e2*d1[:,0:1]-e1*d2[:,0:1])*r[:,None]
    for i in range(3): np.add.at(T,fi[:,i],nz(tt)); np.add.at(B,fi[:,i],nz(bb))
    T=nz(T-Nn*np.einsum('ij,ij->i',T,Nn)[:,None]); hs=np.where(np.einsum('ij,ij->i',np.cross(Nn,T),B)<0,-1.,1.); tri,ba=raster(uv.astype('f8'),fi.astype('i8'),N); m=tri>=0; ti=tri[m]; u_=ba[m][:,0:1];v_=ba[m][:,1:2]; ip=lambda X:X[fi[ti,0]]*(1-u_-v_)+X[fi[ti,1]]*u_+X[fi[ti,2]]*v_
    Pw=ip(Vv);Ng=nz(ip(Nn));Tg=ip(T);Tg=nz(Tg-Ng*np.einsum('ij,ij->i',Tg,Ng)[:,None]);Bg=np.cross(Ng,Tg)*hs[fi[ti,0]][:,None]
    sombra=list(parts)+list(extra)+list(occ); ini=np.r_[0,np.cumsum([len(q.v) for q in sombra])]; ob=np.vstack([p.v for p in sombra]); of=np.vstack([p.f+ini[i] for i,p in enumerate(sombra)]); sub=np.zeros(m.shape,bool); sub[::2,::2]=True; k2=sub[m]; oc=rays(ob,of,Pw[k2],Ng[k2],rays_n,ao_d); ed=rays(ob,of,Pw[k2],Ng[k2],12,ed_d,3,True,2e-5)
    def up(x): I=np.full(m.shape,np.nan,np.float32); I[np.nonzero(m)[0][k2],np.nonzero(m)[1][k2]]=x; J=I[::2,::2]; w=np.isfinite(J); idx=distance_transform_edt(~w,return_distances=False,return_indices=True); J=J[tuple(idx)]; J=gaussian_filter(J,1.0); return np.repeat(np.repeat(J,2,0),2,1)[:N,:N][m]
    ao=np.clip(1-up(oc)*1.15,.08,1); edge=np.clip(1-up(ed)*1.0,0,1)
    C=np.zeros((len(Pw),3));R=np.full(len(Pw),.5);M=np.zeros(len(Pw));Hh=np.zeros(len(Pw)); tp=pi[ti]
    ordem=np.argsort(tp,kind='stable'); lim=np.searchsorted(tp[ordem],np.arange(len(parts)+1))
    for i,p in enumerate(parts):
        k=ordem[lim[i]:lim[i+1]]
        if not len(k): continue
        c,ro,me,hh=mats[p.mat](Pw[k],Ng[k],ao[k],edge[k],p); C[k]=c;R[k]=ro;M[k]=me;Hh[k]=hh
    idx=distance_transform_edt(~m,return_distances=False,return_indices=True); fill=lambda X:X[tuple(idx)]; im=lambda X:(lambda I:(I.__setitem__(m,X),fill(I))[1])(np.zeros((N,N)+X.shape[1:],np.float32)); H=im(Hh.astype('f4')); tx=np.sqrt(np.linalg.norm(np.cross(e1,e2),axis=1).sum()/max(np.abs(d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]).sum(),1e-9))/N   # metros por texel
    gx=(np.roll(H,-1,1)-np.roll(H,1,1))/(2*tx)*ks;gy=(np.roll(H,-1,0)-np.roll(H,1,0))/(2*tx)*ks; NN=nz(np.stack([-gx[m],-gy[m],np.ones(len(Pw))],1)); enc=lambda x:np.clip(x*255+.5,0,255).astype('u1'); s_=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-9,1)**(1/2.4)-.055)
    Image.fromarray(enc(s_(np.clip(im(C.astype('f4')),0,1)))).save(out+name+'_cor.png'); Image.fromarray(enc(im((NN*V(1,-1,1)*.5+.5).astype('f4')))).save(out+name+'_nor.png'); Image.fromarray(enc(im(np.stack([ao,R,M],1).astype('f4')))).save(out+name+'_orm.png')
    if ret: print(name,'tris',len(f),'texel %.2f mm'%(tx*1000),'uso %.2f'%at.utilization,'%.1fs'%(time.time()-t0),flush=True); return Vv,Nn,uv,fi,pi
    g=GLB(); nos=[]
    for p in parts:
        if p.no not in nos: nos.append(p.no)
    pf=pi    # xatlas mantém a ordem das faces
    piv=(info or {}).get('pivo',{})
    for no in nos:
        k=A([parts[i].no==no for i in pf]); q=fi[k]; u=np.unique(q); mp=np.full(len(Vv),-1); mp[u]=np.arange(len(u)); off=V(*piv.get(no,(0,0,0))); g.node(no,[('Arma',(Vv[u]-off),Nn[u],uv[u],mp[q])],off.tolist())
    for p in extra: nn=crease_normals(p.v,p.f,p.cr); off=V(*piv.get(p.no,(0,0,0))); g.node(p.no+'_'+p.mat,[(p.mat,p.v[p.f.ravel()]-off,nn,np.zeros((len(nn),2)),np.arange(len(nn)).reshape(-1,3))],off.tolist())
    for no,q in lisos: g.node(no,[(no,)+tuple(q)])      # superfícies de textura repetida, com sombra de canto na cor do vértice
    g.save(out+name+'.glb'); print(name,'tris',len(f),'texel %.2f mm'%(tx*1000),'uso %.2f'%at.utilization,'%.1fs'%(time.time()-t0),flush=True)
