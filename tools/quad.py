"""Escultor de quadrúpedes: volumes anatômicos fundidos num campo de distância, malha, pele e esqueleto.
Referencial de modelagem: x direita, y cima, z = f (frente positivo). Unidade: altura da cernelha = 1."""
import numpy as np, numba as nb, math
from skimage.measure import marching_cubes
import fast_simplification as fs

BONES=['root','spine1','spine2','chest','neck1','neck2','head','jaw','earL','earR','tail1','tail2',
 'fL0','fL1','fL2','fL3','fL4','fR0','fR1','fR2','fR3','fR4','hL1','hL2','hL3','hL4','hR1','hR2','hR3','hR4']
PAR={'root':None,'spine1':'root','spine2':'spine1','chest':'spine2','neck1':'chest','neck2':'neck1','head':'neck2','jaw':'head','earL':'head','earR':'head','tail1':'root','tail2':'tail1'}
for s in 'LR':
    PAR.update({f'f{s}0':'chest',f'f{s}1':f'f{s}0',f'f{s}2':f'f{s}1',f'f{s}3':f'f{s}2',f'f{s}4':f'f{s}3',f'h{s}1':'root',f'h{s}2':f'h{s}1',f'h{s}3':f'h{s}2',f'h{s}4':f'h{s}3'})
BI={b:i for i,b in enumerate(BONES)}

@nb.njit(parallel=True,fastmath=True,cache=True)
def field(P,C,R,B,G,K,ng):
    """P pontos; C centros; R raios; B bases (3x3 linhas = eixos); G grupo; K raio de fusão por grupo."""
    n=len(P); m=len(C); out=np.empty(n,np.float32)
    for i in nb.prange(n):
        d=np.full(ng,1e3)
        x,y,z=P[i]
        for j in range(m):
            a=x-C[j,0];b=y-C[j,1];c=z-C[j,2]
            rm=max(R[j,0],R[j,1],R[j,2])
            if a*a+b*b+c*c>(rm+.35)**2: continue
            u=(a*B[j,0,0]+b*B[j,0,1]+c*B[j,0,2]);v=(a*B[j,1,0]+b*B[j,1,1]+c*B[j,1,2]);w=(a*B[j,2,0]+b*B[j,2,1]+c*B[j,2,2])
            p=u/R[j,0];q=v/R[j,1];r=w/R[j,2]
            k0=math.sqrt(p*p+q*q+r*r)
            p/=R[j,0];q/=R[j,1];r/=R[j,2]
            k1=math.sqrt(p*p+q*q+r*r)
            s=k0*(k0-1.)/k1 if k1>1e-9 else -min(R[j,0],R[j,1],R[j,2])
            g=G[j]
            if s<d[g]: d[g]=s
        t=d[0]
        for g in range(1,ng):
            k=K[g]; e=d[g]
            if k<0:                     # grupo que escava
                k=-k; h=max(k-abs(t+e),0.)/k; t=max(t,-e)+h*h*k*.25
            else:
                h=max(k-abs(t-e),0.)/k; t=min(t,e)-h*h*k*.25
        out[i]=t
    return out

@nb.njit(parallel=True,fastmath=True,cache=True)
def skinw(P,C,R,B,W,tau):
    n=len(P);m=len(C);nb_=W.shape[1];o=np.zeros((n,nb_))
    for i in nb.prange(n):
        s=np.empty(m);lo=1e9
        for j in range(m):
            a=P[i,0]-C[j,0];b=P[i,1]-C[j,1];c=P[i,2]-C[j,2]
            p=(a*B[j,0,0]+b*B[j,0,1]+c*B[j,0,2])/R[j,0];q=(a*B[j,1,0]+b*B[j,1,1]+c*B[j,1,2])/R[j,1];r=(a*B[j,2,0]+b*B[j,2,1]+c*B[j,2,2])/R[j,2]
            k0=math.sqrt(p*p+q*q+r*r); s[j]=(k0-1.)*min(R[j,0],R[j,1],R[j,2])
            if s[j]<lo: lo=s[j]
        for j in range(m):
            e=math.exp(-(s[j]-lo)/tau)
            if e>1e-4:
                for k in range(nb_): o[i,k]+=e*W[j,k]
        t=o[i].sum()
        o[i]/=t
    return o

class Sculpt:
    def __init__(s): s.C=[];s.R=[];s.B=[];s.G=[];s.K=[0.];s.W=[];s.ng=0;s.skin=[]
    def group(s,k): s.ng+=1; s.K.append(k) if s.ng>1 else None; return s.ng-1
    def add(s,g,c,r,basis,w,carve=False):
        s.C.append(c);s.R.append(r);s.B.append(basis);s.G.append(g);s.skin.append(not carve)
        v=np.zeros(len(BONES)); 
        for b,x in w.items(): v[BI[b]]+=x
        s.W.append(v)
    def tube(s,g,pts,rad,wfun,x=0.,n=6,mirror=False,twist=0.):
        """pts: (y,f) ou (x,y,f); rad: (lateral, no plano). wfun(t)->pesos, t em 0..1 ao longo do comprimento"""
        P=np.array([p if len(p)==3 else (x,p[0],p[1]) for p in pts],float); R=np.array(rad,float)
        L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; T=L[-1]
        from scipy.interpolate import PchipInterpolator as I
        N=max(2,(len(P)-1)*n+1); q=np.linspace(0,T,N); PP=I(L,P)(q); RR=I(L,R)(q); D=np.gradient(PP,axis=0); D/=np.linalg.norm(D,axis=1)[:,None]
        for i in range(N):
            t=D[i]; ux=np.array([1.,0,0]); ux=ux-t*ux@t
            if np.linalg.norm(ux)<.2: ux=np.array([0,0,1.])-t*t[2]
            ux/=np.linalg.norm(ux); v=np.cross(t,ux)
            rt=max(T/(N-1)*1.6,min(RR[i])*.75); rt=min(rt,max(RR[i])*1.1)
            for sd in ((1,-1) if mirror else (1,)):
                m=np.array([sd,1,1.]); s.add(g,PP[i]*m,(RR[i,0],RR[i,1],rt),np.array([ux*m,v*m,t*m]),wfun(q[i]/T,sd))
    def blob(s,g,c,r,w,rot=0.,roty=0.,mirror=False,carve=False):
        ca,sa=math.cos(rot),math.sin(rot); cb,sb=math.cos(roty),math.sin(roty)
        A=np.array([[1,0,0],[0,ca,sa],[0,-sa,ca]])@np.array([[cb,0,sb],[0,1,0],[-sb,0,cb]])
        for sd in ((1,-1) if mirror else (1,)):
            m=np.array([sd,1,1.]); s.add(g,np.array(c,float)*m,r,A*m[None],w if not callable(w) else w(sd),carve)
    def arrays(s): return [np.array(q,np.float64) for q in (s.C,s.R,s.B)]+[np.array(s.G,np.int64),np.array(s.K,np.float64)]
    def mesh(s,h,tris,head=None):
        C,R,B,G,K=s.arrays(); lo=(C-R.max(1)[:,None]).min(0)-.03; hi=(C+R.max(1)[:,None]).max(0)+.03; lo[0]=0-3*h
        nn=np.ceil((hi-lo)/h).astype(int)+1; ax=[lo[i]+np.arange(nn[i])*h for i in range(3)]
        q=4; cx=[a[::q] if (len(a)-1)%q==0 else np.r_[a[::q],a[::q][-1]+q*h] for a in ax]; Xc=np.stack(np.meshgrid(*cx,indexing='ij'),-1).reshape(-1,3); Fc=field(Xc,C,R,B,G,K,s.ng).reshape([len(a) for a in cx])
        from scipy.ndimage import zoom,map_coordinates,maximum_filter
        near=maximum_filter((np.abs(Fc)<q*h*2.6),3); big=np.repeat(np.repeat(np.repeat(near,q,0),q,1),q,2)[:nn[0],:nn[1],:nn[2]]; F=np.repeat(np.repeat(np.repeat(Fc,q,0),q,1),q,2)[:nn[0],:nn[1],:nn[2]].astype(np.float32); I=np.argwhere(big); X=lo+I*h; F[big]=field(X,C,R,B,G,K,s.ng)
        F[0]=1e-0*np.abs(F[0])+1e-3 if False else F[0]
        # metade direita espelhada: simetria exata
        i0=3; H=F[i0:]; full=np.concatenate([H[:0:-1],H],0); o=np.array([-(len(H)-1)*h,lo[1],lo[2]])
        v,f,_,_=marching_cubes(full,0.,spacing=(h,h,h)); v=v+o
        import trimesh
        t=trimesh.Trimesh(v,f,process=True); c=t.split(only_watertight=False); t=max(c,key=lambda q:len(q.faces))
        v,f=np.array(t.vertices),np.array(t.faces)
        out=[]
        for tr in tris:
            if head is not None:
                # mais triângulos na cabeça: simplifica as duas partes na mesma malha com peso, ampliando a cabeça
                vv=v.copy(); c0,rad,am=head; d=np.linalg.norm((vv-c0),axis=1); k=np.where(d<rad,am,1+(am-1)*rad/np.maximum(d,1e-6)); vv=c0+(vv-c0)*k[:,None]
                a,b=fs.simplify(vv.astype('f4'),f.astype('i4'),target_count=tr,agg=2)
                q=a-c0; dd=np.linalg.norm(q,axis=1); a=c0+q*(np.where(dd<rad*am,1/am,(dd-(am-1)*rad)/np.maximum(dd,1e-9)))[:,None]
            else: a,b=fs.simplify(v.astype('f4'),f.astype('i4'),target_count=tr,agg=2)
            ag=3
            while len(b)>tr*1.04 and ag<=9: a,b=fs.simplify(a.astype('f4'),b.astype('i4'),target_count=tr,agg=ag); ag+=2
            t=trimesh.Trimesh(a,b,process=True); t.fix_normals(); out.append((np.array(t.vertices),np.array(t.faces)))
        return out
    def normals(s,v,h=.004):
        C,R,B,G,K=s.arrays(); n=np.zeros_like(v)
        for i in range(3):
            e=np.zeros(3);e[i]=h; n[:,i]=field(v+e,C,R,B,G,K,s.ng)-field(v-e,C,R,B,G,K,s.ng)
        return n/np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
    def weights(s,v,f,tau=.012,it=3):
        C,R,B,_,_=s.arrays(); m=np.array(s.skin); W=skinw(v,C[m],R[m],B[m],np.array(s.W)[m],tau)
        import scipy.sparse as sp
        n=len(v); e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); A=sp.coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr(); A.data[:]=1; D=sp.diags(1/np.maximum(A.sum(1).A1 if hasattr(A.sum(1),'A1') else np.asarray(A.sum(1)).ravel(),1))
        for _ in range(it): W=.5*W+.5*(D@A@W)
        J=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,J,1); w/=w.sum(1)[:,None]; return J,w

def lerpw(keys):
    """keys: [(t,osso)...] -> função de pesos ao longo do tubo; '#' vira o lado"""
    def f(t,sd):
        S='L' if sd>0 else 'R'; k=[(a,b.replace('#',S)) for a,b in keys]
        if t<=k[0][0]: return {k[0][1]:1.}
        for (a,b),(c,d) in zip(k,k[1:]):
            if t<=c:
                u=(t-a)/(c-a); u=u*u*(3-2*u)
                return {b:1-u,d:u} if b!=d else {b:1.}
        return {k[-1][1]:1.}
    return f
