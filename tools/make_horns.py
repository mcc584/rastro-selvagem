"""Galhadas, chifres e presas em cinco tamanhos, no referencial da cabeça."""
import os,sys,math,numpy as np,trimesh
from quad import *; from species import SPECIES; import anim, coat
import multiprocessing as mp
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/animals/')
def tb(s,g,P,R,n=10): s.tube(g,P,R,lambda t,sd:{'head':1.},n=n,mirror=True)
def along(P,t):
    P=np.array(P,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; from scipy.interpolate import PchipInterpolator as I
    f=I(d,P); q=t*d[-1]; e=1e-3*d[-1]; a=f(q); v=f(min(q+e,d[-1]))-f(max(q-e,0)); return a,v/np.linalg.norm(v)
def tine(s,g,p,d,up,L,r,curve=.35):
    d=np.array(d,float);d/=np.linalg.norm(d);up=np.array(up,float); q=[p,p+d*L*.45+up*L*curve*.22,p+d*L*.80+up*L*curve*.62,p+d*L*.95+up*L*curve]; tb(s,g,[tuple(a) for a in q],[(r,r),(r*.82,r*.82),(r*.5,r*.5),(r*.12,r*.12)],7)
def build_h(n,k):
    rs=np.random.default_rng(k*7+3); s=Sculpt(); g=s.group(0); dark,tip=(.20,.13,.085),(.78,.70,.56); h=.0045; ring=None
    if n=='cervo':
        S_=[.42,.62,.80,.95,1.12][k]; b=np.array([.034,1.302,.830]); B=np.array([[0,0,0],[.045,.075,-.035],[.15,.235,-.125],[.245,.42,-.165],[.275,.60,-.125],[.245,.74,-.06]]); B=b+B*np.array([S_**.7,S_,S_]); r=.0135+.0085*S_
        tb(s,g,B,[(r*1.05,r*1.05),(r,r),(r*.92,r*.92),(r*.85,r*.85),(r*.72,r*.72),(r*.16,r*.16)]); s.blob(g,(b[0]+.006,b[1]+.012,b[2]-.004),(r*1.45,r*.5,r*1.45),{'head':1.},mirror=True)
        T=[(.045,(.25,.10,1.),.27),(.15,(.45,.20,.9),.20 if k>2 else 0),(.47,(.35,.1,1.),.23 if k>0 else 0),(.80,(-.1,.25,1.),.17 if k>1 else 0),(.86,(.9,.6,-.2),.16 if k>1 else 0),(.80,(.6,.3,-.9),.15 if k>2 else 0),(.92,(.2,.7,.8),.12 if k>3 else 0)]
        for t,d,L in T:
            if L: p,_=along(B,t); tine(s,g,p,d,(0,1,0),L*S_**.8*rs.uniform(.9,1.1),r*.66,.55)
    elif n=='corca':
        S_=[.45,.65,.82,.96,1.12][k]; b=np.array([.026,1.312,.832]); B=b+np.array([[0,0,0],[.018,.09,-.012],[.032,.19,-.012],[.030,.31,-.035]])*S_; r=.010+.007*S_; tb(s,g,B,[(r,r),(r*.95,r*.95),(r*.7,r*.7),(r*.15,r*.15)]); s.blob(g,(b[0],b[1]+.008,b[2]),(r*1.6,r*.7,r*1.6),{'head':1.},mirror=True)
        if k>0: p,_=along(B,.48); tine(s,g,p,(.1,.55,1),(0,1,0),.11*S_,r*.62,.5)
        if k>1: p,_=along(B,.70); tine(s,g,p,(.05,.7,-1),(0,1,0),.085*S_,r*.55,.4)
        for i in range(26 if k>1 else 10): t=rs.uniform(.0,.45); p,d=along(B,t); a=rs.uniform(0,6.3); s.blob(g,tuple(p+r*.95*np.array([math.cos(a),0,math.sin(a)])),(.0042,)*3,{'head':1.},mirror=True)
    elif n=='alce':
        S_=[.45,.65,.82,1.,1.16][k]; b=np.array([.045,1.098,.800]); r=.017+.007*S_
        B=b+np.array([[0,0,0],[.09,.02,-.01],[.19,.055,-.02],[.27,.12,-.05]])*S_; tb(s,g,B,[(r,r),(r,r),(r*1.05,r*1.1),(r*1.1,r*1.5)])
        if k>0:
            # pá: discos achatados
            nrm=np.array([.55,-.80,.28]);nrm/=np.linalg.norm(nrm); u=np.array([.25,.35,-.9]);u-=nrm*(u@nrm);u/=np.linalg.norm(u); v=np.cross(nrm,u); c0=B[-1]+u*.06*S_; g2=s.group(.03)
            v=v if v[1]>0 else -v; V=v
            for t,w in((-.20,.055),(-.10,.075),(0,.095),(.10,.105),(.20,.10),(.29,.075)):
                p=c0+u*t*S_+V*(.05+.08*w)*S_
                for sd in(1,-1): m=np.array([sd,1,1.]); s.add(g2,p*m,(.075*S_,w*1.15*S_,.014),np.array([u*m,V*m,nrm*m]),{'head':1.})
            nt=[0,5,7,9,11][k]
            for i in range(nt):
                a=-1.5+3.35*i/(nt-1); p=c0+(u*(.04+.23*math.sin(a))+V*(.06+.13*math.cos(a)))*S_; d=u*math.sin(a)*1.0+V*(math.cos(a)*.9+.35)-nrm*.35; tine(s,g,p,d,-nrm*.5+np.array([0,.6,0]),(.13+.05*math.cos(a*2))*S_*rs.uniform(.85,1.15),.0125*S_**.5,.4)
            p=B[2]; tine(s,g,p,(.35,.25,1),(0,1,0),.17*S_,r*.7,.5); 
            if k>2: tine(s,g,B[2]+np.array([.03,.01,0]),(.8,.2,.9),(0,1,0),.14*S_,r*.6,.5)
        else: tine(s,g,B[-1],(.8,.7,.2),(0,1,0),.14,r*.8,.3); tine(s,g,B[2],(.3,.5,1),(0,1,0),.11,r*.7,.3)
        tip=(.70,.61,.47)
    elif n=='pantaneiro':
        S_=[.42,.62,.80,.95,1.12][k]; b=np.array([.034,1.304,.830]); B=b+np.array([[0,0,0],[.05,.085,-.045],[.105,.18,-.075]])*S_; r=.0125+.0085*S_; tb(s,g,B,[(r*1.05,r*1.05),(r,r),(r*.95,r*.95)]); e=B[-1]
        def fork(p,d,L,r,lv):
            d=np.array(d,float);d/=np.linalg.norm(d); q=p+d*L; tb(s,g,[tuple(p),tuple(p+d*L*.5+np.array([.012,0,0])*S_),tuple(q)],[(r,r),(r*.9,r*.9),(r*.78,r*.78)],7); 
            if lv<=0: tine(s,g,q,d+np.array([-.1,.35,.1]),(0,1,0),L*.9,r*.76,.3); return
            fork(q,d+np.array([.05,.35,.55]),L*.62,r*.74,lv-1); fork(q,d+np.array([.12,.30,-.50]),L*.62,r*.74,lv-1)
        if k==0: tine(s,g,e,(.3,1,.1),(0,1,0),.22,r*.9,.2)
        else:
            fork(e,(.30,.75,.85),.17*S_,r*.80,0 if k<2 else 1); fork(e,(.40,1.,-.40),.21*S_,r*.85,0 if k<3 else 1)
        dark,tip=(.30,.20,.12),(.80,.71,.55)
    elif n in('impala','cudo'):
        S_=[.45,.65,.82,.96,1.10][k]; N=46; P=[];R=[]
        for i in range(N+1):
            t=i/N
            if n=='impala': b=np.array([.030,1.318,.838]); p=b+np.array([.030*t+.155*math.sin(min(1,t*1.15)*math.pi*.80)*1.0, .74*t-.03*math.sin(t*6.28), -.27*math.sin(t*math.pi*.72)+.05*t**3])*np.array([S_**.8,S_,S_]); r=(.0175+.006*S_)*(1-t)**.62+.0016; rr=1+.13*(1 if (t*24)%1<.45 else -.35)*(t<.76)
            else: b=np.array([.032,1.316,.838]); a=2*math.pi*2.05*t-.6; rad=.098*min(1,t*2.4)*(1-.18*t); p=b+np.array([.30*t+rad*math.cos(a)*1.0,.76*t+0*a,-.26*t+rad*math.sin(a)])*np.array([S_**.7,S_,S_]); p-=np.array([rad*.0,0,0]); r=(.021+.007*S_)*(1-t)**.60+.0018; rr=1
            P.append(p);R.append((r*rr,r*rr*1.0))
        P=np.array(P); P=P-P[0]+b; tb(s,g,P,R,3); dark,tip=((.085,.07,.06),(.17,.14,.12)) if n=='impala' else ((.16,.12,.09),(.62,.54,.42)); h=.0036
    elif n in('bufalo','agua'):
        S_=[.55,.72,.86,.98,1.10][k]
        if n=='bufalo': B=np.array([[.014,.905,.700],[.080,.900,.700],[.165,.845,.690],[.245,.795,.680],[.310,.830,.675],[.322,.915,.675],[.275,.985,.675],[.235,1.005,.680]]); R=[(.050,.036),(.056,.040),(.048,.036),(.037,.032),(.028,.026),(.019,.018),(.010,.010),(.002,.002)]; dark,tip=(.115,.10,.09),(.07,.06,.055)
        else: B=np.array([[.050,.880,.705],[.110,.905,.660],[.200,.930,.560],[.290,.975,.440],[.330,1.045,.330],[.310,1.110,.265],[.270,1.150,.235]]); R=[(.036,.026),(.036,.025),(.033,.022),(.028,.019),(.020,.015),(.011,.010),(.002,.002)]; dark,tip=(.125,.115,.105),(.22,.20,.18)
        c=B[0].copy(); B=c+(B-c)*np.array([S_,S_,S_]); m=.75+.25*S_; tb(s,g,B,[(a*m,q*m) for a,q in R],14)
    elif n in('javali','facochero'):
        S_=[.5,.7,.85,1.,1.18][k]
        if n=='javali': b=np.array([.030,.468,1.015]); B=b+np.array([[0,0,0],[.022,.018,.014],[.034,.052,.016],[.030,.088,-.004],[.022,.106,-.022]])*S_; tb(s,g,B,[(.0085,.0085),(.0082,.0082),(.0068,.0068),(.004,.004),(.0012,.0012)]); b=np.array([.032,.520,.990]); tb(s,g,b+np.array([[0,0,0],[.018,.004,.006],[.026,.022,.004]])*S_,[(.0075,.0075),(.007,.007),(.003,.003)])
        else: b=np.array([.046,.525,1.018]); B=b+np.array([[0,0,0],[.055,.002,.018],[.100,.050,.022],[.098,.125,.010],[.062,.175,-.004]])*S_; tb(s,g,B,[(.0135,.0135),(.013,.013),(.011,.011),(.0075,.0075),(.0015,.0015)]); b=np.array([.040,.489,1.002]); tb(s,g,b+np.array([[0,0,0],[.036,.010,.006],[.050,.045,.006]])*S_,[(.008,.008),(.0075,.0075),(.001,.001)])
        dark,tip=(.74,.67,.53),(.86,.81,.70); h=.0021
    elif n=='jacare':
        h=.011; dark,tip=(.74,.70,.58),(.88,.85,.76); H=SPECIES['jacare']['head']; zs=np.arange(2.45,3.86,.115)
        for i,z in enumerate(zs):
            a=np.interp(z,[q[1] for q in H],[q[2] for q in H]);yy=np.interp(z,[q[1] for q in H],[q[0] for q in H]);bb=np.interp(z,[q[1] for q in H],[q[3] for q in H]); L=.085+.05*(i%3==1); y=yy-bb*.55; x=a*.86*(1 if z<3.7 else .8); tb(s,g,[(x,y+.02,z),(x+.012,y-L*.5,z),(x+.008,y-L,z+.008)],[(.020,.020),(.016,.016),(.003,.003)],5)
        for i,z in enumerate(zs[:-1]+.058):
            H2=SPECIES['jacare']['jaw']; a=np.interp(z,[q[1] for q in H2],[q[2] for q in H2]); yy=np.interp(z,[q[1] for q in H2],[q[0] for q in H2]); tb(s,g,[(a*.93,yy+.03,z),(a*.96,yy+.10,z),(a*.95,yy+.145+.03*(i%4==2),z)],[(.017,.017),(.013,.013),(.003,.003)],5)
    return s,h,dark,tip
def one(a):
    n,k=a; s,h,dark,tip=build_h(n,k); C,R,B,G,K=s.arrays(); rest=anim.rest(SPECIES[n])[BI['head']]
    from skimage.measure import marching_cubes
    # um lado só, e espelha: chifres não se tocam (o do búfalo encosta no meio)
    lo=(C-R.max(1)[:,None]).min(0)-.02;hi=(C+R.max(1)[:,None]).max(0)+.02; lo[0]=0; mr=R.min(1).min()
    nn=np.ceil((hi-lo)/h).astype(int)+1; ok=C[:,0]>0; ax=[lo[i]+np.arange(nn[i])*h for i in range(3)]
    from scipy.ndimage import binary_dilation
    q=6; cx=[np.r_[a[::q],a[::q][-1]+q*h] for a in ax]; Xc=np.stack(np.meshgrid(*cx,indexing='ij'),-1).reshape(-1,3); Fc=field(Xc,C,R,B,G,K,s.ng).reshape([len(a) for a in cx]); near=binary_dilation(np.abs(Fc)<q*h*1.5,iterations=1); up=lambda A:np.repeat(np.repeat(np.repeat(A,q,0),q,1),q,2)[:nn[0],:nn[1],:nn[2]]; big=up(near); F=np.where(up(Fc)>0,1.,-1.).astype(np.float32)*h*3; I=np.argwhere(big); F[big]=field(lo+I*h,C,R,B,G,K,s.ng)
    full=np.concatenate([F[:0:-1],F],0); v,f,_,_=marching_cubes(full,0.,spacing=(h,)*3); v+=np.array([-(nn[0]-1)*h,lo[1],lo[2]])
    v,f=fs.simplify(v.astype('f4'),f.astype('i4'),target_count=min(int(len(f)*.95),[5000,7000,8000,10000,12000][k]) if n not in('javali','facochero','jacare') else min(int(len(f)*.95),2600),agg=3); t=trimesh.Trimesh(v,f,process=True); t.fix_normals(); v=np.array(t.vertices);nr=s.normals(v,h=h*.7); 
    if np.einsum('ij,ij->i',np.array(t.vertex_normals),nr).mean()<0: t.invert()
    from scipy.spatial import cKDTree
    d,i=cKDTree(C).query(v,k=6); th=np.min(R[i].min(2),1); th=R.min(1)[i[:,0]]; tt=np.clip(1-th/np.quantile(R.min(1),.9),0,1)**1.5; nz=coat.fbm(v,60,4); L=np.linalg.norm(v-C[0],axis=1); L=L/L.max()
    if n in('bufalo','agua','impala','cudo'): tt=np.clip(L,0,1)**2
    col=np.array(dark)*(1-tt[:,None])+np.array(tip)*tt[:,None]; col=col*(.72+.56*nz[:,None]); m=trimesh.Trimesh(v-rest,np.array(t.faces),vertex_normals=nr,process=False); m.visual=trimesh.visual.ColorVisuals(m,vertex_colors=np.c_[np.clip(col,0,1)*255,np.full(len(v),255)].astype('u1')); m.export(OUT+f'chifre_{n}_{k}.glb'); return n,k,len(v),np.round(np.ptp(v,axis=0),2).tolist()
if __name__=='__main__':
    L=[(n,k) for n in('cervo','corca','alce','pantaneiro','impala','cudo','bufalo','agua','javali','facochero') for k in range(5)]+[('jacare',0)]
    if len(sys.argv)>1: L=[q for q in L if q[0] in sys.argv[1:]]
    for r in mp.get_context('spawn').Pool(4).imap_unordered(one,L): print(*r,flush=True)
