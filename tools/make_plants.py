"""Plantas e pedras: malha detalhada (Tree) e simplificada (Low). Altura 1 = altura da instância.
COLOR: r balanço, g oclusão, b tom."""
import json,os,sys,math,numpy as np
from glb import GLB,crease_normals,weld
import coat
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/plants/'); rng=np.random.default_rng(5); V=lambda *a:np.array(a,float); nz=lambda v:v/max(np.linalg.norm(v),1e-9)
class M:
    def __init__(s): s.p=[];s.n=[];s.u=[];s.i=[];s.c=[];s.o=0
    def add(s,p,n,u,i,c): s.p.append(np.asarray(p,float));s.n.append(np.asarray(n,float));s.u.append(np.asarray(u,float));s.c.append(np.asarray(c,float));s.i.append(np.asarray(i)+s.o);s.o+=len(p)
    def get(s): return [np.vstack(s.p),np.vstack(s.n),np.vstack(s.u),np.vstack(s.i),np.vstack(s.c)] if s.p else [np.zeros((0,3)),np.zeros((0,3)),np.zeros((0,2)),np.zeros((0,3),int),np.zeros((0,4))]
    def tube(s,pts,rad,k=6,vs=3.,us=2.,ao=(1,1),sw=None,cap=False,lump=None):
        pts=np.array(pts,float);rad=np.broadcast_to(np.array(rad,float),len(pts)); t=np.gradient(pts,axis=0);t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-9; a=np.linspace(0,2*np.pi,k+1); P=[];N=[];U=[];C=[]; e=nz(np.cross(t[0],[.13,.2,1.])); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
        for j,(c,d) in enumerate(zip(pts,t)):
            e=nz(e-d*(e@d)); f=np.cross(d,e); n=np.outer(np.cos(a),e)+np.outer(np.sin(a),f); r=rad[j]*(1 if lump is None else lump(j/(len(pts)-1),a))
            P.append(c+n*np.reshape(r,(-1,1)) if np.ndim(r) else c+n*r);N.append(n);U.append(np.c_[a/6.2832*us,np.full(k+1,L[j]*vs)]);f_=j/(len(pts)-1); hz=math.hypot(c[0],c[2]); C.append(np.tile([min(1.,hz*1.2+c[1]*.15)*.6 if sw is None else sw,ao[0]+(ao[1]-ao[0])*f_,0,1],(k+1,1)))
        q=[[j*(k+1)+m,(j+1)*(k+1)+m,j*(k+1)+m+1] for j in range(len(pts)-1) for m in range(k)]+[[j*(k+1)+m+1,(j+1)*(k+1)+m,(j+1)*(k+1)+m+1] for j in range(len(pts)-1) for m in range(k)]
        s.add(np.vstack(P),np.vstack(N),np.vstack(U),q,np.vstack(C))
        if cap:
            for j,sg in((0,-1),(len(pts)-1,1)): b=np.array(P[j]); s.add(np.vstack([pts[j],b]),np.tile(t[j]*sg,(k+2,1)),np.vstack([[.5,.5],np.c_[.5+.1*np.cos(a),.5+.1*np.sin(a)]]),[[0,m+1,m+2][::sg] for m in range(k)],np.tile([0,.8,1.,1],(k+2,1)))
    def strip(s,pts,w,side,uv=(0,1,1,0),ao=(.6,1.),sw=(0.,.6),tone=None,nrm=None):
        """fita ao longo de pts; uv=(u0,u1,v base,v ponta)"""
        pts=np.array(pts,float); k=len(pts); w=np.broadcast_to(np.array(w,float),k)[:,None]; side=np.array(side,float); side=side if side.ndim==2 else np.tile(nz(side),(k,1)); t=np.gradient(pts,axis=0); n=np.cross(side,t); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; n=n if nrm is None else np.tile(nz(nrm),(k,1)); f=np.linspace(0,1,k); tone=rng.random() if tone is None else tone
        c=np.c_[sw[0]+(sw[1]-sw[0])*f,ao[0]+(ao[1]-ao[0])*f,np.full(k,tone),np.ones(k)]; v=uv[2]+(uv[3]-uv[2])*f
        s.add(np.vstack([pts-side*w/2,pts+side*w/2]),np.vstack([n,n]),np.vstack([np.c_[np.full(k,uv[0]),v],np.c_[np.full(k,uv[1]),v]]),[[j,k+j,j+1] for j in range(k-1)]+[[j+1,k+j,k+j+1] for j in range(k-1)],np.vstack([c,c]))
def crown(m,cy,ext,a=.7,up=.45,keep=.25):
    """normais arredondadas pela copa"""
    P=np.vstack(m.p); n=(P-V(0,cy,0))/np.array(ext); n=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-6)*a+V(0,up,0); N=np.vstack(m.n); N=np.where(np.sum(N*n,1,keepdims=True)<0,-N,N); n=n+N*keep; n/=np.linalg.norm(n,axis=1,keepdims=True); o=0
    for i,q in enumerate(m.p): m.n[i]=n[o:o+len(q)]; o+=len(q)
def write(name,bark,leaf,lo,hi):
    g=GLB(); s=''
    for node,(b,l) in(('Tree',hi),('Low',lo)):
        pr=[]
        for q,mt in((b,'Bark_'+bark if bark else None),(l,'Leaf_'+leaf if leaf else None)):
            if q is not None and mt and q.p: p,n,u,i,c=q.get(); pr.append((mt,p,n,u,i,c)); s+=f' {node}:{mt}={len(i)}'
        g.node(node,pr)
    g.save(OUT+name+'.glb'); P=np.vstack([np.vstack(q.p) for q in hi if q is not None and q.p]); print(name,s,'larg %.2f alt %.2f'%(np.abs(P[:,[0,2]]).max()*2,P[:,1].max()),flush=True)
# ---------- coníferas
def abeto(name,seed,R0,h0,lv,nb,droop):
    global rng; rng=np.random.default_rng(seed); out=[]
    for lod in(0,1):
        rng=np.random.default_rng(seed); b,l=M(),M(); hs=np.linspace(-.02,.985,8 if not lod else 4); b.tube(np.c_[np.sin(hs*4)*.004,hs,np.cos(hs*3)*.004],.0125*(1-hs.clip(0)*.93)+.0008,7 if not lod else 4,14,2,(.55,.8)); L_=lv if not lod else int(lv*.62)
        for i in range(L_):
            t=(i+rng.uniform(-.2,.2))/L_; h=h0+(.975-h0)*np.clip(t,0,1)**.94; R=R0*(1-(h-h0)/(1.02-h0))**.82+.012; R*=np.interp((h-h0)/(1-h0),[0,.10,.25,1],[.72,.95,1,1]); n=max(3,int(round(nb*(.6+.4*R/R0)*(1 if not lod else .62)))); a0=rng.uniform(0,6.28)
            for q in range(n):
                a=a0+q/n*6.283+rng.normal(0,.16); L=R*rng.uniform(.80,1.14); el=np.interp(t,[0,.45,.85,1],[-.42,-.18,.30,1.0])*droop+rng.normal(0,.07); d=V(math.cos(a),0,math.sin(a)); k=4 if not lod else 3; s=np.linspace(0,1,k); y=el*s*L*.9-.20*L*np.sin(s*np.pi*.6)+.13*L*s**3; P=V(0,h,0)+np.outer(s*L,d)+np.outer(y,[0,1,0]); sd=np.cross(d,[0,1,0]); w=L*(.72 if not lod else .95); ao=(.30,1.0-.12*(1-t)); tn=rng.random(); r=rng.normal(0,.28); rl=sd*math.cos(r)+V(0,1,0)*math.sin(r); l.strip(P,w,rl,ao=ao,sw=(.0,.55),tone=tn)
                if not lod:
                    r2=r+rng.choice([-1,1])*1.05; l.strip(P+V(0,-.004,0),w*.82,sd*math.cos(r2)+V(0,1,0)*math.sin(r2),ao=(ao[0]*.9,ao[1]*.9),sw=(0,.55),tone=tn)
        for q in range(3 if not lod else 2): a=q*1.047*(1 if not lod else 1.5); l.strip([V(0,.915,0),V(0,.96,0),V(0,1.,0)],.052,V(math.cos(a),0,math.sin(a)),ao=(.7,1),sw=(.2,.4))
        P=np.vstack(l.p); n=np.c_[P[:,0],np.zeros(len(P)),P[:,2]]; rr=np.linalg.norm(n,axis=1,keepdims=True); n=n/np.maximum(rr,1e-4)*.62+V(0,.52,0); N=np.vstack(l.n); N=np.where(N[:,1:2]<0,-N,N); n=n+N*.35; n/=np.linalg.norm(n,axis=1,keepdims=True); o=0
        for i,q in enumerate(l.p): l.n[i]=n[o:o+len(q)]; o+=len(q)
        out.append((b,l))
    write(name,'abeto','abeto',out[1],out[0])
def pinheiro(name,seed,h0,nb,R0):
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(seed); b,l=M(),M(); hs=np.linspace(-.02,.96,10 if not lod else 5); bx,bz=rng.uniform(-.03,.03,2); c=lambda h:V(bx*math.sin(h*3.2),h,bz*math.sin(h*2.6)); b.tube([c(h) for h in hs],.0150*(1-hs.clip(0)*.78),8 if not lod else 5,12,2,(1.,.7))
        for q in range(9 if not lod else 0): h=rng.uniform(.18,h0); a=rng.uniform(0,6.28); b.tube([c(h),c(h)+V(math.cos(a)*.03,-.004,math.sin(a)*.03),c(h)+V(math.cos(a)*rng.uniform(.04,.07),-.014,math.sin(a)*.05)],[.0028,.002,.0008],3,8,1,(.8,.8))
        for i in range(nb):
            t=(i+.5)/nb; h=h0+(.965-h0)*t; a=i*2.4+rng.normal(0,.35); R=R0*np.interp(t,[0,.22,.6,1],[.62,1.,.80,.22])*rng.uniform(.75,1.18); d=V(math.cos(a),0,math.sin(a)); s=np.linspace(0,1,5); up=np.interp(t,[0,1],[.05,.75]); P=c(h)+np.outer(s*R,d)+np.outer(R*(up*s-.12*np.sin(s*3.1)+.14*s**3),[0,1,0])+np.outer(np.sin(s*2.5+i)*R*.08,np.cross(d,[0,1,0])); b.tube(P if not lod else P[::2],np.linspace(.0052,.0014,5 if not lod else 3)*(.55+R/R0*.6),4 if not lod else 3,8,1,(.75,.75))
            m=max(3,int(8*R/R0+1)) if not lod else max(2,int(3.4*R/R0+1))
            for q in range(m):
                f=1-(q/m)**1.25*.72; j=min(int(f*4),3); u=f*4-j; p=P[j]*(1-u)+P[j+1]*u; sc=rng.uniform(.062,.088)*(1 if not lod else 1.65); side=np.cross(d,[0,1,0])*rng.choice([-1,1])*(0 if q==0 else rng.uniform(.3,1.)); e=nz(d*rng.uniform(.4,.9)+side+V(0,rng.uniform(.35,.95),0)); r=nz(np.cross(e,rng.normal(0,1,3))); g=np.cross(e,r); tn=rng.random(); ao=.55+.45*f; l.strip([p-e*sc*.12,p+e*sc*.88],sc*1.05,r,ao=(ao*.6,ao),sw=(.35,.7),tone=tn); l.strip([p-e*sc*.12,p+e*sc*.88],sc*1.05,g,ao=(ao*.6,ao),sw=(.35,.7),tone=tn)
        for q in range(5): e=nz(V(rng.normal(0,.5),1,rng.normal(0,.5))); l.strip([c(.94),c(.94)+e*.07],.07,nz(np.cross(e,rng.normal(0,1,3))),ao=(.7,1),sw=(.4,.7))
        crown(l,h0+.12,(R0,.42,R0),.62,.5,.2); out.append((b,l))
    write(name,'pinheiro','pinheiro',out[1],out[0])
# ---------- folhosas geradas pelo ez-tree
def prune(b,l,hi,lo):
    """tira o tufo solto da ponta e os galhos baixos demais"""
    if len(l[0])==0: return
    y=l[0].reshape(-1,4,3).mean(1)[:,1]; t=np.quantile(y,hi); keep=(y<=t+.02*t)&(y>=lo*y.max()); q=np.flatnonzero(keep); kv=(q[:,None]*4+np.arange(4)).ravel(); f=l[3].reshape(-1,2,3)-(np.arange(len(y))*4)[:,None,None]; l[0],l[1],l[2]=l[0][kv],l[1][kv],l[2][kv]; l[3]=(f[q]+(np.arange(len(q))*4)[:,None,None]).reshape(-1,3)
    top=l[0][:,1].max()*.97; b[3]=b[3][(b[0][b[3]][:,:,1]<top).all(1)]
def clump(b,l,n,frac,sink,tilt):
    """arbusto: vários caules saindo do mesmo pé"""
    H=max(b[0][:,1].max(),l[0][:,1].max() if len(l[0]) else 0); B=[[],[],[],[]];L=[[],[],[],[]]; ob=ol=0; Q=len(l[0])//4
    for j in range(n):
        a=j*2.4+.5; e=tilt*(.75+.5*rng.random()); R=np.array([[math.cos(j*1.9),0,math.sin(j*1.9)],[0,1,0],[-math.sin(j*1.9),0,math.cos(j*1.9)]]); u=V(math.cos(a),0,math.sin(a)); k=np.cross([0,1,0],u); K=np.array([[0,-k[2],k[1]],[k[2],0,-k[0]],[-k[1],k[0],0]]); T=np.eye(3)+math.sin(e)*K+(1-math.cos(e))*K@K; T=(T@R).T; sc=(1.,.84,.92,.78,.88)[j]; of=u*H*.05-V(0,sink*H,0)
        B[0].append(b[0]@T*sc+of);B[1].append(b[1]@T);B[2].append(b[2]);B[3].append(b[3]+ob);ob+=len(b[0])
        if Q: q=np.sort(rng.permutation(Q)[:int(Q*frac)]); kv=(q[:,None]*4+np.arange(4)).ravel(); f=(l[3].reshape(-1,2,3)-(np.arange(Q)*4)[:,None,None])[q]+(np.arange(len(q))*4)[:,None,None]+ol; L[0].append(l[0][kv]@T*sc+of);L[1].append(l[1][kv]@T);L[2].append(l[2][kv]);L[3].append(f.reshape(-1,3));ol+=len(kv)
    o=np.argsort(np.concatenate([np.arange(len(q))/len(q) for q in B[3]]),kind='stable')
    for i in range(4): b[i]=np.vstack(B[i]); 
    b[3]=b[3][o][:int(len(o)*.42)]; b[0]=b[0]*V(.8,1,.8)
    if Q:
        for i in range(4): l[i]=np.vstack(L[i])
        l[0]=l[0]*V(.8,1,.8)
def ez(name,bark,leaf,flat=None,lk=.36,ls=1.55,leafs=1.,sway=1.,cut=None,cl_=None):
    global rng; rng=np.random.default_rng(len(name)*7+ord(name[-1])); d=json.load(open(f'/opt/work/p_{name}.json')); r=[]
    for k in('branch','leaf'): q=d[k]; r.append([np.array(q['p']).reshape(-1,3),np.array(q['n']).reshape(-1,3),np.array(q['u']).reshape(-1,2),np.array(q['i']).reshape(-1,3)])
    b,l=r; 
    if flat:         # copa achatada em guarda-sol
        top=max(b[0][:,1].max(),l[0][:,1].max()); y0=flat[0]*top; f=lambda p:np.where(p[:,1]>y0,y0+(p[:,1]-y0)*flat[1],p[:,1])
        q=l[0].reshape(-1,4,3); cc=q.mean(1); n_=f(cc); q=q+np.stack([cc[:,0]*0,n_-cc[:,1],cc[:,2]*0],1)[:,None]; ce=q.mean(1,keepdims=True); q=ce+(q-ce)*V(1,flat[2],1); l[0]=q.reshape(-1,3); bp=b[0].copy(); bp[:,1]=f(bp); b[0]=bp
    if cut: prune(b,l,*cut)
    if cl_: clump(b,l,*cl_)
    if leafs!=1.: q=l[0].reshape(-1,4,3); ce=q.mean(1,keepdims=True); l[0]=(ce+(q-ce)*leafs).reshape(-1,3)
    has=leaf is not None; top=max(b[0][:,1].max(),l[0][:,1].max() if has else 0)
    for q in(b,l): q[0]=q[0]/top
    lp=l[0]; hi=M();lo=M();HB=M();LB=M(); bp=b[0]; cb=np.c_[np.clip(np.hypot(bp[:,0],bp[:,2])*1.2+bp[:,1]*.15,0,1)*.6,np.clip(1.-.5*np.clip(bp[:,1]*1.5-.4,0,1),.4,1) if has else np.ones(len(bp)),np.zeros(len(bp)),np.ones(len(bp))]
    b[2]=b[2]*V(1,1); HB.add(bp,b[1],b[2],b[3],cb); nb=max(int(len(b[3])*.30),min(300,len(b[3]))); LB.add(bp,b[1],b[2],b[3][:nb],cb)
    if has:
        c=V(lp[:,0].mean(),max(lp[:,1].min(),0.)*.55+lp[:,1].max()*.45,lp[:,2].mean()); ext=np.maximum((lp.max(0)-lp.min(0))/2,1e-3); v=(lp-c)/ext; rad=np.linalg.norm(v,axis=1); n=v/np.maximum(rad,1e-3)[:,None]+V(0,.35,0); n/=np.linalg.norm(n,axis=1,keepdims=True); q=len(lp)//4; quad=np.repeat(rng.random(q//2+1),8)[:len(lp)]
        cl=np.c_[np.clip(lp[:,1]*.6+np.hypot(lp[:,0],lp[:,2]),0,1)*sway,np.clip(.24+.74*rad**1.5*.9+v[:,1]*.18,.16,1),quad,np.ones(len(lp))]; hi.add(lp,n,l[2],l[3],cl); ks=np.flatnonzero(rng.random(q)<(lk if q>400 else .7)); kv=(ks[:,None]*4+np.arange(4)).ravel(); lq=lp[kv].reshape(-1,4,3); cc=lq.mean(1,keepdims=True); lq=(cc+(lq-cc)*(ls if q>400 else 1.15)).reshape(-1,3); fi=l[3].reshape(q,2,3)-(np.arange(q)*4)[:,None,None]; lo.add(lq,n[kv],l[2][kv],(fi[ks]+(np.arange(len(ks))*4)[:,None,None]).reshape(-1,3),cl[kv])
    write(name,bark,leaf,(LB,lo),(HB,hi))
# ---------- palmeiras
def frond(l,p,a,el,L,w,lod,fold=.5,drop=.9,ao=.4):
    d=V(math.cos(a),0,math.sin(a)); k=7 if not lod else 4; s=np.linspace(0,1,k); e=el-drop*s**1.6; st=L/(k-1); P=[p]
    for q in range(1,k): m=(e[q]+e[q-1])/2; P.append(P[-1]+(d*math.cos(m)+V(0,math.sin(m),0))*st)
    P=np.array(P); sd=np.cross(d,[0,1,0]); tn=rng.random(); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); up=np.cross(np.tile(sd,(k,1)),T); up=np.where(up[:,1:2]<0,-up,up)
    if lod: l.strip(P,w,sd,ao=(ao,1),sw=(.05,.8),tone=tn); return
    for sg in(-1,1): o=sd*sg*math.cos(fold)+0*up; o=np.tile(sd*sg,(k,1))*math.cos(fold)-up*math.sin(fold); l.strip(P+o*w/4,w/2,o,uv=(.5,1.,1,0),ao=(ao,1),sw=(.05,.8),tone=tn)
def acuri():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(8); b,l=M(),M(); hs=np.linspace(-.02,.36,9 if not lod else 4); b.tube(np.c_[hs*.05,hs,hs*0],np.interp(hs,[0,.1,.36],[.046,.040,.046]),10 if not lod else 5,10,3,(.6,.8),lump=(lambda f,a:1+.14*np.sin(a*5+f*36)) if not lod else None); n=26 if not lod else 13
        for q in range(n): t=q/n; a=q*2.4; el=np.interp(t,[0,.3,1],[-.25,.45,1.42]); L=np.interp(t,[0,.3,1],[.44,.66,.62])*rng.uniform(.9,1.1); frond(l,V(.018,.35+.02*t,0),a,el,L,.17*(1 if not lod else 1.5),lod,.45,1.25,.35)
        crown(l,.36,(.6,.5,.6),.5,.55,.45); out.append((b,l))
    write('acuri','palma','palma',out[1],out[0])
def coqueiro():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(3); b,l=M(),M(); hs=np.linspace(-.02,.78,10 if not lod else 5); b.tube(np.c_[hs**2*.20,hs,hs*0],np.interp(hs,[0,.06,.78],[.026,.017,.011]),8 if not lod else 5,16,2,(1,.7)); top=V(.78**2*.20,.78,0); n=24 if not lod else 12
        for q in range(n): t=q/n; frond(l,top+V(0,.012*t,0),q*2.4,np.interp(t,[0,.4,1],[-.75,.15,1.25])+rng.normal(0,.08),.31*rng.uniform(.88,1.1),.105*(1 if not lod else 1.5),lod,.5,1.0,.4)
        if not lod:
            for q in range(7): a=q*.9; c=top+V(math.cos(a)*.020,-.018-.008*(q%2),math.sin(a)*.020); b.tube([c+V(0,.012,0),c+V(0,.006,0),c-V(0,.006,0),c-V(0,.012,0)],[.002,.0105,.0105,.002],6,4,1,(.5,.5))
        crown(l,.76,(.3,.25,.3),.5,.55,.45); out.append((b,l))
    write('coqueiro','palma','palma',out[1],out[0])
def caranda():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(12); b,l=M(),M(); hs=np.linspace(-.02,.86,8 if not lod else 4); b.tube(np.c_[np.sin(hs*2)*.012,hs,hs*0],np.interp(hs,[0,.05,.86],[.019,.0135,.0125]),8 if not lod else 5,16,2,(1,.65)); top=V(math.sin(1.72)*.012,.86,0); n=40 if not lod else 18
        for q in range(n):
            t=q/n; a=q*2.4+rng.normal(0,.1); el=np.interp(t,[0,.35,1],[-1.15,.05,1.35]); d=nz(V(math.cos(a)*math.cos(el),math.sin(el),math.sin(a)*math.cos(el))); m=top+d*rng.uniform(.080,.108); 
            if not lod: b.tube([top,m],[.0018,.0012],3,4,1,(.5,.7),.3)
            w=.150*rng.uniform(.88,1.1)*(1 if not lod else 1.4); sd=nz(np.cross(d,[0,1,0]) if abs(d[1])<.98 else V(1,0,0)); up=np.cross(sd,d); dd=nz(d-up*.0+V(0,-.22,0)); tn=rng.random(); ao=np.interp(t,[0,1],[.45,1.])
            for sg in(-1,1): o=sd*sg*.93-up*.36*1; o=nz(o); l.strip([m-dd*w*.44+o*w*.25,m+dd*w*.56+o*w*.25],w/2,o,uv=(.5,1.,1,0),ao=(ao*.6,ao),sw=(.3,.7),tone=tn)
        crown(l,.86,(.15,.15,.15),.75,.35,.35); out.append((b,l))
    write('caranda','palma','leque',out[1],out[0])
def baoba():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(21); b,l=M(),M(); hs=np.linspace(-.03,.56,15 if not lod else 6); rd=np.interp(hs,[-.03,0,.06,.22,.42,.56],[.165,.150,.128,.122,.098,.070]); b.tube(np.c_[np.sin(hs*3)*.012,hs,np.cos(hs*4)*.010],rd,22 if not lod else 9,5,5,(.85,.9),lump=(lambda f,a:1+.055*np.sin(a*4+f*3)+.04*np.sin(a*9-f*5)+.10*max(0,.12-f)*8*np.sin(a*5)))
        def br(p,d,L,r,lv):
            k=5 if not lod else 3; s=np.linspace(0,1,k); bd=rng.normal(0,.35,3); P=p+np.outer(s*L,d)+np.outer(s**2*L*.35,bd)+np.outer(s**2*L*.18,[0,1,0]); b.tube(P,r*(1-s*.52),(9,6,4)[2-lv] if not lod else 4,5,2,(.9,.85)); e=nz(P[-1]-P[-2])
            if lv==0 or (lod and lv==1):
                for q in range(5 if not lod else 4): dd=nz(e+rng.normal(0,.75,3)); w=.060*(1 if not lod else 1.9); pp=P[-1]-(e*L*rng.uniform(0,.45)); r_=nz(np.cross(dd,rng.normal(0,1,3))); l.strip([pp,pp+dd*w],w,r_,ao=(.55,1),sw=(.3,.7))
                return
            for q in range(4): f=rng.uniform(.5,1.); pp=p+d*f*L+bd*f*f*L*.35+V(0,1,0)*f*f*L*.18; dd=nz(e*.8+rng.normal(0,.62,3)*V(1,.45,1)+V(0,.18,0)); br(pp,dd,L*rng.uniform(.5,.68),r*.46,lv-1)
        for q in range(8): a=q/8*6.283+rng.normal(0,.2); el=rng.uniform(.35,1.05); br(V(math.cos(a)*.035,.50+rng.uniform(-.03,.05),math.sin(a)*.035),V(math.cos(a)*math.cos(el),math.sin(el),math.sin(a)*math.cos(el)),rng.uniform(.22,.31),.040,2)
        crown(l,.72,(.45,.28,.45),.7,.45,.2); out.append((b,l))
    write('baoba','salgueiro','freixo',out[1],out[0])
# ---------- rasteiras
def rosette(name,leaf,n,L,w,el,drop,seg,low,both=False,ao=(.35,1.),bark=None,jit=.1):
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(len(name)+n); l=M(); m=n if not lod else low
        for q in range(m):
            t=(q+.5)/m; a=q*2.4+rng.normal(0,.15); e0=np.interp(t,[0,1],el)+rng.normal(0,jit); LL=L*rng.uniform(.8,1.1); k=seg if not lod else max(2,seg//2+1); s=np.linspace(0,1,k); e=e0-drop*s**1.5; P=[V(math.cos(a)*.03,0,math.sin(a)*.03)]; d=V(math.cos(a),0,math.sin(a))
            for i in range(1,k): c=(e[i]+e[i-1])/2; P.append(P[-1]+(d*math.cos(c)+V(0,math.sin(c),0))*LL/(k-1))
            l.strip(P,w*(1 if not lod else 1.35),np.cross(d,[0,1,0]),ao=ao,sw=(0,.8))
        crown(l,.0,(.9,.9,.9),.35,.8,.5); out.append((None,l))
    write(name,None,leaf,out[1],out[0])
def cards(name,leaf,n,w,uv=(0,1,1,0),low=2,lean=.0,esp=0.):
    out=[]; r_=np.random.default_rng(6); of=[r_.uniform(-esp,esp,2) for _ in range(9)]
    for lod in(0,1):
        l=M(); m=n if not lod else low
        for q in range(m): a=q*np.pi/m+.2; d=V(math.cos(a),0,math.sin(a)); o=np.cross(d,[0,1,0])*lean*(q-(m-1)/2); c_=V(of[q][0],0,of[q][1]); l.strip([c_+o*.2,c_+o*.2+V(0,.5,0)+o*.1,c_*1.2+o*.2+V(0,1,0)+o*.4],w,d,uv=uv,ao=(.35,1),sw=(0,.8),tone=.2+.6*q/max(m-1,1))
        crown(l,.1,(.7,1.2,.7),.35,.8,.15); out.append((None,l))
    write(name,None,leaf,out[1],out[0])
def aguape():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(4); l=M()
        for q in range(11 if not lod else 5):
            a=q*2.4; r=.12+.085*q**.5*1.3; d=V(math.cos(a),0,math.sin(a)); h=rng.uniform(.35,.62); p=d*r*.55; l.strip([p,p+V(0,h*.55,0)+d*.08,p+V(0,h*.90,0)+d*.26,p+V(0,h,0)+d*.46],.46*(1 if not lod else 1.3),np.cross(d,[0,1,0]),uv=(.02,.48,1.,.02),ao=(.35,1),sw=(0,.3))
        for q in range(2): a=q*1.57+.4; l.strip([V(.05,.05,0),V(.05,1.,0)],.55,V(math.cos(a),0,math.sin(a)),uv=(.60,.90,1,.02),ao=(.4,1.),sw=(0,.4))
        crown(l,-.4,(1,1,1),.3,.9,.3); out.append((None,l))
    write('aguape',None,'aguape',out[1],out[0])
def vitoria():
    out=[]
    for k in(30,12):
        l=M(); a=np.linspace(0,2*np.pi,k+1); P=[V(0,.004,0)[None]];U=[V(.5,.5)[None]]; R=[(.25,.004),(.455,.010),(.490,.055)]
        for r,y in R: P.append(np.c_[np.cos(a)*r,np.full(k+1,y)+.004*np.sin(a*5)*(r>.4),np.sin(a)*r]); rr=min(.488,r) if y<.05 else .497; U.append(np.c_[.5+np.cos(a)*rr,.5+np.sin(a)*rr])
        P=np.vstack(P);U=np.vstack(U); I=[[0,1+m+1,1+m] for m in range(k)]
        for j in range(2): o=1+j*(k+1); I+=[[o+m,o+m+1,o+m+k+1] for m in range(k)]+[[o+m+1,o+m+k+2,o+m+k+1] for m in range(k)]
        l.add(P,np.tile([0,1.,0],(len(P),1)),U,I,np.tile([0,1.,.5,1],(len(P),1))); out.append((None,l))
    write('vitoria',None,'vitoria',out[1],out[0])
def tronco():
    global rng; out=[]
    for lod in(0,1):
        rng=np.random.default_rng(9); b=M(); x=np.linspace(-3.2,3.2,12 if not lod else 5); b.tube(np.c_[x,.17+.03*np.sin(x*1.2),.12*np.sin(x*.7)],np.interp(x,[-3.2,-2.6,3.2],[.30,.235,.15]),14 if not lod else 7,.5,2,(.8,.8),0.,cap=True,lump=lambda f,a:1+.05*np.sin(a*3+f*9))
        for q in range(6 if not lod else 2): t=rng.uniform(-2,2.8); a=rng.uniform(-.3,3.4); d=V(rng.uniform(-.2,.5),math.sin(a),math.cos(a)); b.tube([V(t,.18,0),V(t,.18,0)+d*.35,V(t,.18,0)+d*rng.uniform(.45,.9)+V(.1,0,0)],[.050,.036,.012],8 if not lod else 5,1.,1,(.8,.9),0.,cap=not lod)
        out.append((b,None))
    write('tronco','carvalho',None,out[1],out[0])
# ---------- pedras
def rock(name,seed,sc,cuts,rough,sub=(4,2),mat='rocha',cone=False):
    import trimesh; out=[]
    for sd in sub:
        r=np.random.default_rng(seed); s=trimesh.creation.icosphere(subdivisions=sd); v=s.vertices.copy()
        if cone: 
            y=(v[:,1]+1)/2; w=np.interp(y,[0,.15,.5,.85,1],[1.0,.86,.52,.30,.0])/np.maximum(np.sqrt(np.maximum(1-v[:,1]**2,1e-4)),.05); v=np.c_[v[:,0]*w*.36,y,v[:,2]*w*.36]; n=coat.fbm(v*V(1,.35,1),7,seed,4)-.5; n2=coat.fbm(v,16,seed+3,3)-.5; h=np.c_[v[:,0],0*y,v[:,2]]; v=v+h*(n*1.25+n2*.6)[:,None]; v[:,1]=v[:,1]*(1+.10*n)-.04
        else:
            for _ in range(cuts): d=r.normal(size=3);d/=np.linalg.norm(d);o=r.uniform(.52,.88);q=v@d;v-=np.outer(np.maximum(0,q-o)*.94,d)
            n=coat.fbm(v,1.7,seed,4)-.5; n2=coat.fbm(v,5.5,seed+5,4)-.5; n3=coat.fbm(v,15,seed+9,3)-.5; v=v*(1+n*.55+n2*rough+n3*rough*.35)[:,None]; v=v*np.array(sc); v[:,1]-=v[:,1].min()*.45
        f=s.faces; n=crease_normals(v,f,.75 if not cone else 1.2); p=v[f.ravel()]; cv=np.zeros(len(v)); t=trimesh.Trimesh(v,f,process=False); vn=np.array(t.vertex_normals); nb=t.vertex_neighbors; cv=np.array([np.mean([(v[k]-v[i])@vn[i] for k in nb[i]]) for i in range(len(v))])*2**sd; ao=np.clip(.86-cv*1.6,.42,1.15); c=np.c_[np.zeros(len(v)),np.clip(ao,0,1),np.zeros(len(v)),np.ones(len(v))][f.ravel()]; P,NN,U,F,CC=weld(p,n,p[:,[0,2]],c); m=M(); m.add(P,NN,U,F,CC); out.append(m)
    g=GLB(); 
    for nd,m in zip(('Tree','Low'),out): p,n,u,i,c=m.get(); g.node(nd,[('Rock_'+mat,p,n,u,i,c)])
    g.save(OUT+name+'.glb'); print(name,[len(m.get()[3]) for m in out],np.ptp(out[0].get()[0],axis=0).round(2))
ALL=dict(abeto_a=lambda:abeto('abeto_a',2,.150,.07,44,7,1.),abeto_b=lambda:abeto('abeto_b',5,.215,.035,34,7,.85),muda=lambda:abeto('muda',9,.29,.04,15,6,.5),pinheiro_a=lambda:pinheiro('pinheiro_a',4,.46,46,.20),pinheiro_b=lambda:pinheiro('pinheiro_b',17,.36,42,.235),
 alamo_a=lambda:ez('alamo_a','alamo','alamo',cut=(.965,0.)),alamo_b=lambda:ez('alamo_b','alamo','alamo',cut=(.985,0.)),carvalho=lambda:ez('carvalho','carvalho','carvalho',cut=(.985,0.)),seco=lambda:ez('seco','salgueiro',None),mata1=lambda:ez('mata1','mata','mata'),mata2=lambda:ez('mata2','salgueiro','freixo'),mata3=lambda:ez('mata3','mata','mata'),ipe_rosa=lambda:ez('ipe_rosa','salgueiro','ipe_rosa',leafs=1.15),ipe_amarelo=lambda:ez('ipe_amarelo','salgueiro','ipe_amarelo',leafs=1.15),
 acacia_a=lambda:ez('acacia_a','carvalho','acacia',(.62,.42,.55),leafs=1.05,cut=(.999,.62)),acacia_b=lambda:ez('acacia_b','carvalho','acacia',(.55,.50,.6),leafs=1.05,cut=(.999,.58)),marula=lambda:ez('marula','mata','freixo'),
 arbusto_a=lambda:ez('arbusto_a','salgueiro','freixo',cut=(.93,0.),cl_=(4,.55,.20,.62)),arbusto_b=lambda:ez('arbusto_b','salgueiro','carvalho',cut=(.93,0.),cl_=(4,.55,.20,.62)),arbusto_c=lambda:ez('arbusto_c','mata','mata',cut=(.93,0.),cl_=(4,.55,.20,.62)),arbusto_d=lambda:ez('arbusto_d','salgueiro','freixo',cut=(.93,0.),cl_=(4,.55,.20,.62)),espinheiro=lambda:ez('espinheiro','salgueiro','acacia',cut=(.95,0.),cl_=(3,.7,.10,.42)),arbusto_seco=lambda:ez('arbusto_seco','salgueiro','alamo',cut=(.93,0.),cl_=(4,.55,.20,.62)),
 acuri=acuri,coqueiro=coqueiro,caranda=caranda,baoba=baoba,samambaia=lambda:rosette('samambaia','samambaia',17,1.30,.33,(.35,1.25),1.15,6,6),pacova=lambda:rosette('pacova','pacova',11,1.02,.30,(.75,1.5),.75,6,6,jit=.06),
 taboa=lambda:cards('taboa','taboa',5,.50,low=3,lean=.10,esp=.22),flor_branca=lambda:cards('flor_branca','flor_branca',3,1.),flor_amarela=lambda:cards('flor_amarela','flor_amarela',3,1.),aguape=aguape,vitoria=vitoria,tronco=tronco,
 rocha_a=lambda:rock('rocha_a',4,(1.,.72,.86),12,.30),rocha_b=lambda:rock('rocha_b',11,(1.05,.55,.95),16,.22),rocha_c=lambda:rock('rocha_c',23,(.85,1.0,.80),13,.26),cupinzeiro=lambda:rock('cupinzeiro',31,None,0,0,(4,2),'cupim',True))
if __name__=='__main__':
    for k in sys.argv[1:] or ALL: ALL[k]()
