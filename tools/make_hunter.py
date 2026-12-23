"""Caçador: corpo do MakeHuman (CC0) + roupas próprias, esqueleto reduzido, textura única."""
import sys,json,struct
from hard import *
import mats as T, scipy.sparse as sp
from scipy.spatial import cKDTree
SRC='/opt/work/mh/'; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/hunter/'); os.makedirs(OUT,exist_ok=True)
def obj():
    v=[];F={};g=None
    for l in open(SRC+'base.obj'):
        if l.startswith('v '): v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('g '): g=l.split()[1]
        elif l.startswith('f '): F.setdefault(g,[]).append([int(x.split('/')[0])-1 for x in l.split()[1:]])
    return A(v),{k:A([(q if len(q)==4 else q+[q[2]]) for q in f]) for k,f in F.items()}
def alvo(v,n,k):
    for l in open(SRC+n):
        if l[0] not in '#\n': q=l.split(); v[int(q[0])]+=k*A([float(x) for x in q[1:4]])
V0,FC=obj(); alvo(V0,'caucasian-male-young.target',1); alvo(V0,'universal-male-young-averagemuscle-averageweight.target',.55); alvo(V0,'universal-male-young-maxmuscle-averageweight.target',.45); alvo(V0,'male-young-averagemuscle-averageweight-idealproportions.target',.5)
sk=json.load(open(SRC+'default.mhskel')); JT={k:V0[A(v)].mean(0) for k,v in sk['joints'].items()}
bd=np.unique(FC['body']); y0=V0[bd,1].min(); sc=1.80/(V0[bd,1].max()-y0); M=V(-sc,sc,-sc); off=V(0,-y0,0); V0=(V0+off)*M; JT={k:(v+off)*M for k,v in JT.items()}
hd=lambda b:JT[sk['bones'][b]['head']]; tl=lambda b:JT[sk['bones'][b]['tail']]
# nome, pai, início, ossos de origem
B=[('quadril',None,hd('root'),['root','pelvis.L','pelvis.R']),('col1','quadril',hd('spine05'),['spine05','spine04']),('col2','col1',hd('spine03'),['spine03','spine02','breast.L','breast.R']),('peito','col2',hd('spine01'),['spine01']),('pescoco','peito',hd('neck01'),['neck01','neck02','neck03']),('cabeca','pescoco',hd('head'),None)]
for s in 'LR':
    B+=[('clav'+s,'peito',hd('clavicle.'+s),['clavicle.'+s,'shoulder01.'+s]),('braco'+s,'clav'+s,hd('upperarm01.'+s),['upperarm01.'+s,'upperarm02.'+s]),('ante'+s,'braco'+s,hd('lowerarm01.'+s),['lowerarm01.'+s]),('torce'+s,'ante'+s,hd('lowerarm02.'+s),['lowerarm02.'+s]),('mao'+s,'ante'+s,hd('wrist.'+s),['wrist.'+s]+['metacarpal%d.%s'%(i,s) for i in(1,2,3,4)])]
    for d in range(1,6): B+=[('dedo%d%d%s'%(d,k,s),'mao'+s if k==1 else 'dedo%d%d%s'%(d,k-1,s),hd('finger%d-%d.%s'%(d,k,s)),['finger%d-%d.%s'%(d,k,s)]) for k in(1,2,3)]
    B+=[('coxa'+s,'quadril',hd('upperleg01.'+s),['upperleg01.'+s,'upperleg02.'+s]),('canela'+s,'coxa'+s,hd('lowerleg01.'+s),['lowerleg01.'+s,'lowerleg02.'+s]),('pe'+s,'canela'+s,hd('foot.'+s),['foot.'+s]),('dpe'+s,'pe'+s,A([hd('toe%d-1.%s'%(i,s)) for i in(1,2,3)]).mean(0),None)]
BN=[b[0] for b in B]; BI={n:i for i,n in enumerate(BN)}; REST=A([b[2] for b in B]); PA=[BI[b[1]] if b[1] else -1 for b in B]; own={}
for i,b in enumerate(B):
    for o in b[3] or []: own[o]=i
w=json.load(open(SRC+'default_weights.mhw'))['weights']; W0=np.zeros((len(V0),len(B)))
for b,l in w.items():
    i=own.get(b); i=i if i is not None else (BI['dpe'+b[-1]] if b.startswith('toe') else BI['cabeca']); l=A(l); np.add.at(W0[:,i],l[:,0].astype(int),l[:,1])
W0/=W0.sum(1)[:,None]
def compact(v,f,w): u,i=np.unique(f,return_inverse=True); return v[u],i.reshape(f.shape),w[u]
def cc(v,f,w):
    """subdivisão Catmull-Clark com borda"""
    n=len(v);m=len(f); e=np.stack([f,np.roll(f,-1,1)],2).reshape(-1,2); fi=np.repeat(np.arange(m),4); es=np.sort(e,1); ue,ei,ct=np.unique(es,axis=0,return_inverse=True,return_counts=True); ei=ei.ravel(); ne=len(ue)
    Fp=sp.csr_matrix((np.full(4*m,.25),(np.repeat(np.arange(m),4),f.ravel())),(m,n)); mid=sp.csr_matrix((np.full(2*ne,.5),(np.repeat(np.arange(ne),2),ue.ravel())),(ne,n)); ef=sp.csr_matrix((np.ones(4*m),(ei,fi)),(ne,m)); bnd=ct==1
    Ei=sp.diags(np.where(bnd,1.,.5))@mid+sp.diags(np.where(bnd,0.,.25))@(ef@Fp); val=np.bincount(f.ravel(),minlength=n); vf=sp.csr_matrix((np.ones(4*m),(f.ravel(),fi)),(n,m)); Q=sp.diags(1/np.maximum(val,1))@(vf@Fp); ve=sp.csr_matrix((np.ones(2*ne),(ue.ravel(),np.repeat(np.arange(ne),2))),(n,ne)); R=sp.diags(1/np.maximum(A(ve.sum(1)).ravel(),1))@(ve@mid); N=np.maximum(val,1)
    Vi=sp.diags(1/N)@Q+sp.diags(2/N)@R+sp.diags((N-3)/N); bv=np.zeros(n,bool); bv[ue[bnd].ravel()]=True; veb=sp.csr_matrix((np.ones(2*bnd.sum()),(ue[bnd].ravel(),np.repeat(np.nonzero(bnd)[0],2))),(n,ne)); nb_=np.maximum(A(veb.sum(1)).ravel(),1); Vb=sp.diags(.5/nb_)@(veb@mid)+sp.identity(n)*.5; Vv=sp.diags((~bv).astype(float))@Vi+sp.diags(bv.astype(float))@Vb
    Sx=sp.vstack([Vv,Ei,Fp]).tocsr(); E=ei.reshape(m,4); c=np.arange(m)+n+ne; F2=np.concatenate([np.stack([f[:,k],n+E[:,k],c,n+E[:,(k-1)%4]],1) for k in range(4)]); return Sx@v,F2,Sx@w
def nrm(v,f): n=np.zeros_like(v); q=np.cross(v[f[:,2]]-v[f[:,0]],v[f[:,3]]-v[f[:,1]]); [np.add.at(n,f[:,k],q) for k in range(4)]; return nz(n)
def lisa(v,f,it,k=.5,fix=None):
    n=len(v); e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,3]],f[:,[3,0]]]); e=e[e[:,0]!=e[:,1]]; L=sp.csr_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)); L=sp.diags(1/np.maximum(A(L.sum(1)).ravel(),1))@L
    for _ in range(it):
        q=v+(L@v-v)*k; v=q if fix is None else np.where(fix[:,None],v,q)
    return v
tris=lambda f:np.vstack([f[:,[0,1,2]],f[f[:,2]!=f[:,3]][:,[0,2,3]]])
def pc(v,f,w,mat,no,cr=.3): p=P(v,tris(f),mat,no,cr); p.w=w; k=(p.f[:,0]!=p.f[:,1])&(p.f[:,1]!=p.f[:,2])&(p.f[:,0]!=p.f[:,2]); p.f=p.f[k]; return p
def rig(p,bone=None,fn=None):
    if fn is not None: p.w=fn(p.v)
    elif isinstance(bone,str): p.w=np.zeros((len(p.v),len(B))); p.w[:,BI[bone]]=1
    else: _,i=KT.query(p.v,k=4); p.w=W0[TI[i]].mean(1)
    return p
TF=FC['helper-tights']; TI=np.unique(TF); KT=cKDTree(V0[TI]); seg=lambda w,*n:w[:,[BI[x] for x in n]].sum(1)
def dobras(p,w):
    """altura das dobras do tecido, em metros"""
    r=np.zeros(len(p))
    for n,fa,fr,am in [('braco',34,13,1.),('ante',38,14,1.),('torce',42,16,.8),('coxa',22,10,1.),('canela',26,11,1.15)]:
        for s in 'LR':
            i=BI[n+s]; nx={'braco':'ante','ante':'mao','torce':'mao','coxa':'canela','canela':'pe'}[n]+s; d=nz(REST[BI[nx]]-REST[i]); q=p-REST[i]; ax=(q@d); rad=q-ax[:,None]*d; Q=np.outer(ax*fa,d)+rad*fr; n1=coat.noise(Q+7*i,1.,11+i); n2=coat.noise(Q*1.9+3*i,1.,31+i); r+=w[:,i]*am*((1-np.abs(n1*2-1))**2*.0085+(1-np.abs(n2*2-1))**2*.0040-.006)
    tr=seg(w,'quadril','col1','col2','peito','clavL','clavR','pescoco'); Q=p*V(15,9,15); n1=coat.noise(Q,1.,3); n2=coat.noise(p*V(30,21,30),1.,4); return r+tr*((1-np.abs(n1*2-1))**2*.008+(1-np.abs(n2*2-1))**2*.003-.005)
def roupa():
    """jaqueta e calça a partir da malha auxiliar lisa"""
    v,f,w=compact(V0,TF,W0); v=lisa(v,f,3); v,f,w=cc(v,f,w); n=nrm(v,f); arm=seg(w,*[x+s for x in('braco','ante','torce') for s in 'LR']); leg=seg(w,*[x+s for x in('coxa','canela') for s in 'LR']); hipy=REST[BI['quadril'],1]
    base=v+n*(.016+.004*arm+.006*leg)[:,None]; fc=lambda x:x[f].mean(1); y=fc(v[:,1]); hand=fc(seg(w,*[b for b in BN if b.startswith('mao') or b.startswith('dedo')])); foot=fc(seg(w,'peL','peR','dpeL','dpeR')); neck=fc(seg(w,'pescoco','cabeca'))
    P_=[]; hem=hipy-.085
    # jaqueta: tronco e braços; barra solta abaixo do cinto
    j=(y>hem-.03)&(hand<.45)&(neck<.55)&(fc(leg)<.80); a=base+n*(.010+.007*arm)[:,None]; sai=S(hipy+.12,hem,v[:,1])*(1-arm); a[:,0]*=1+.045*sai; a[:,2]*=1+.09*sai; a+=n*dobras(v,w)[:,None]; vj,fj,wj=compact(a,f[j],w); k=(1-seg(wj,*[x+s for x in('braco','ante','torce','mao') for s in 'LR'])); m=k>.5; low=m&(vj[:,1]<hem+.015); vj[low,1]=np.maximum(vj[low,1],hem); P_.append(('jaqueta',vj,fj,wj))
    c=(y<hipy+.03)&(foot<.5)&(y>.13); a=base+n*dobras(v,w)[:,None]; b=S(.36,.24,v[:,1]); a=a*(1-b[:,None])+(v+n*.012)*b[:,None]; vc,fc_,wc=compact(a,f[c],w); P_.append(('calca',vc,fc_,wc)); return P_
def casca(v,f,w,esp,**k):
    """dá espessura à borda aberta (dobra para dentro)"""
    n=nrm(v,f); e=np.stack([f,np.roll(f,-1,1)],2).reshape(-1,2); s=np.sort(e,1); u,i,c=np.unique(s,axis=0,return_inverse=True,return_counts=True); b=e[c[i.ravel()]==1]; ids=np.unique(b); mp=np.full(len(v),-1); mp[ids]=np.arange(len(ids)); N0=len(v); cen=np.zeros((len(v),3))
    inn=v[ids]-n[ids]*esp; q=np.stack([b[:,1],b[:,0],N0+mp[b[:,0]],N0+mp[b[:,1]]],1); dv=np.zeros((len(ids),3)); return np.vstack([v,inn]),np.vstack([f,q]),np.vstack([w,w[ids]])
def fatia(v,y,h=.006): q=v[np.abs(v[:,1]-y)<h]; return q
def cabeca():
    f=FC['body']; w=W0; hw=(w[:,BI['cabeca']]+w[:,BI['pescoco']])[f].mean(1); y=V0[f,1].mean(1); neck=REST[BI['pescoco'],1]; k=(y>neck-.03)&(hw>.25); v,f2,w2=compact(V0,f[k],w); p=pc(v,f2,w2,'pele','corpo',.2); ol=[]
    for s in 'lr':
        fe=FC['helper-%s-eye'%s]; a,b,c=compact(V0,fe,W0); q=pc(a,b,c*0,'olho','corpo',.1); q.w[:,BI['cabeca']]=1; ol.append(q)
    return p,ol
HV=None
def anel(y,folga,K=48,ex=2.25):
    """contorno da cabeça na altura y"""
    q=fatia(HV,y); q=q[np.abs(q[:,0])<.0815]; hw=np.abs(q[:,0]).max()+folga; zf=q[:,2].min()-folga; zb=q[:,2].max()+folga; s=sup(hw,-zf,-zb,ex,K); return np.c_[s[:,0],np.full(K,y),-s[:,1]]
def chapeus(topo,testa):
    R=[]; ys=np.linspace(testa,topo-.012,9); lim=topo-.03
    def copa(alt,folga,nc=7,achata=1.):
        r=[anel(min(y,lim),folga) for y in ys if y<=lim]; b=r[-1]; c=b.mean(0); h=topo+alt-lim
        for t in np.linspace(0,np.pi/2,nc)[1:]: k=max(math.cos(t)**achata,.02); q=c+(b-c)*k; q[:,1]=lim+h*math.sin(t)**.9; r.append(q)
        return r
    out=[]
    r=copa(.018,.0075,8,.62); bo=loft(r,mat='bone',no='bone',crease=.3); f0=r[0]; zf=f0[:,2].min(); zc=f0[:,2].mean(); hw=np.abs(f0[:,0]).max(); sec=[]
    for u in np.linspace(-1,1,25):
        x=u*hw*.97; zi=zc-(zc-zf)*max(1-abs(u)**2.25,0)**(1/2.25)*.985+.004; cp=.078*max(1-abs(u)**2.6,0)**(1/2.); dy=-.030*abs(u)**2.2; q=[(x,testa+.007+dy*.55,zi),(x*1.0,testa+.0075+dy,zi-cp*.5),(x,testa-.0045+dy*1.25,zi-cp-.001),(x,testa-.0070+dy*1.25,zi-cp-.0005),(x,testa+.0045+dy,zi-cp*.5),(x,testa+.0040+dy*.55,zi)]; sec.append(A(q))
    out+=[bo,loft(sec,mat='bone',no='bone',crease=.35),lathe([(-.004,0),(-.004,.005),(-.001,.0072),(.002,.0045),(.0025,0)],12,'y',at=(0,topo+.0195,r[0][:,2].mean()),mat='bone',no='bone')]
    r=copa(.022,.0085,9,.85); out.append(loft([(lambda q:(q.__setitem__((slice(None),1),q[:,1]-.030),q)[1])(anel(testa,.011).copy()),(lambda q:(q.__setitem__((slice(None),1),q[:,1]-.030),q)[1])(anel(testa,.0145).copy()),anel(testa+.012,.0150),anel(testa+.013,.0105)]+r[2:],mat='gorro',no='gorro',crease=.3))
    r=copa(.045,.0085,7,.55)
    for q in r[-6:]: q[:,1]-=.018*np.exp(-(q[:,0]/.020)**2)*S(-.12,.02,-q[:,2]*0+.02)
    b0=r[0]; br=[]
    for t,dy,th in((0,.004,0),(.25,.001,0),(.55,-.004,0),(.85,-.006,0),(1.,-.004,0),(1.02,-.0055,0),(1.,-.0075,0),(.85,-.0092,0),(.55,-.0072,0),(.25,-.0022,0),(0,.001,0)):
        c=b0.mean(0); d=nz((b0-c)*V(1,0,1)); q=b0+d*.082*t; q[:,1]+=dy+.040*np.abs(d[:,0])**3*t**2-.006*np.abs(d[:,2])**2*t; br.append(q)
    out+=[loft(r,mat='feltro',no='chapeu',crease=.3),loft(br,mat='feltro',no='chapeu',crease=.3)]; fx=[anel(testa+.004+k,.0098) for k in(0,.018)]; out.append(loft([anel(testa+.0035,.0088),fx[0],fx[1],anel(testa+.0225,.0088)],mat='couro',no='chapeu',crease=.4)); return [rig(o,'cabeca') for o in out]
def fora(v,mn):
    b=np.unique(FC['body']); n=nrm(V0,FC['body']); k=cKDTree(V0[b]); 
    for _ in range(3): d,i=k.query(v,k=6); q=V0[b][i];m=n[b][i]; s_=np.einsum('ijk,ijk->ij',v[:,None]-q,m).min(1); mm=nz(m.mean(1)); v=v+mm*np.clip(mn-s_,0,.02)[:,None]
    return v
def lenco():
    f=FC['body']; a,b=REST[BI['pescoco'],1],HV[:,1].max(); nose=NOSE; hw=(W0[:,BI['cabeca']]+W0[:,BI['pescoco']]+W0[:,BI['peito']]*.6)[f].mean(1); c=V0[f].mean(1); lim=nose[1]-.004-.020*S(-.07,.06,c[:,2])*0; k=(c[:,1]>a-.055)&(c[:,1]<lim+.010-.045*S(nose[2]+.05,nose[2]+.13,c[:,2]))&(hw>.35)&(np.abs(c[:,0])<.105)
    v,f2,w=compact(V0,f[k],W0); used=np.zeros(len(v)); v=lisa(v,f2,30,.6); v=fora(v,.0065); bc=NOSE+V(0,-.036,.010); v=lisa(v,f2,3,.5); v=fora(v,.0055); v=v+V(0,0,-.0125)*np.exp(-(np.linalg.norm((v-bc)*V(1,1.35,.6),axis=1)/.030)**2)[:,None]; v=lisa(v,f2,2,.5); v,f2,w=cc(v,f2,w); n=nrm(v,f2); q=coat.noise(v*V(20,52,20),1.,77); v+=n*((1-np.abs(q*2-1))**2*.0045)[:,None]; v,f2,w=casca(v,f2,w,.006); return pc(v,f2,w,'lenco','lenco',.2)
def bota(s):
    """bota de cano médio: solado, gáspea, cano e cadarço (s=-1 esquerda)"""
    L='L' if s<0 else 'R'; fv=V0[bd]; w=W0[bd]; q=fv[(w[:,BI['pe'+L]]+w[:,BI['dpe'+L]]>.6)]; ank=REST[BI['pe'+L]]; toe=REST[BI['dpe'+L]]; d=nz((toe-ank)*V(1,0,1)); e=np.cross(V(0,1,0),d); l=(q-ank)@d; lat=(q-ank)@e; z0,z1=l.min()-.008,l.max()+.010; le=z1-z0; out=[]
    def at(t): z=z0+le*t; k=np.abs(l-np.clip(z,l.min()+.015,l.max()-.012))<.012; return z,lat[k].min(),lat[k].max(),q[k,1].max()
    R=[];So=[]
    for t in np.r_[.0,.02,.06,np.linspace(.12,.88,16),.94,.98,1.]:
        z,a,b,h=at(t); r=math.sqrt(max(1-((t-.13)/.13)**2,0)) if t<.13 else (math.sqrt(max(1-((t-.80)/.20)**2,0)) if t>.80 else 1.); r=max(r,.10); c=(a+b)/2; hw=((b-a)/2+.007)*r; top=np.interp(t,[0,.13,.30,.42,.55,.72,.86,1.],[.115,.135,.140,.118,.094,.078,.070,.050]); top=.030+(top-.030)*(r**.5); 
        def ring(hw,y0,y1,ex,K=30): u=sup(hw,y1,y0,ex,K,3.6); return ank*V(1,0,1)+d*z+np.outer(u[:,0]+c,e)+np.outer(u[:,1],V(0,1,0))
        R.append(ring(hw,.020,top,2.3)); sp_=.010*S(.70,1.,t); ar=.006*np.exp(-((t-.42)/.10)**2); So.append(ring(hw+.0055,sp_+ar,.026+sp_*.6,5.))
    up=loft(R,mat='bota',no='corpo',crease=.3); so=loft(So,mat='sola',no='corpo',crease=.5); shin=REST[BI['canela'+L]]; ax=nz(shin-ank); C=[]
    for y,hw,dp,dz in((.050,.036,.058,.010),(.080,.0415,.063,.009),(.110,.0425,.060,.005),(.145,.0435,.055,.002),(.19,.0475,.055,.002),(.24,.0535,.060,.006),(.275,.0570,.064,.009),(.288,.0580,.065,.009),(.290,.0545,.061,.009),(.270,.0535,.060,.009)):
        c=ank+ax*((y-ank[1])/ax[1]); u=sup(hw,dp,-dp,2.3,34); C.append(c-d*dz+np.outer(u[:,0],e)+np.outer(u[:,1],d)*1.+V(0,1,0)*(u[:,1:2]*.0)); C[-1][:,1]=y
    ca=loft(C,False,mat='bota',no='corpo',crease=.3); lin=loft([C[-1],C[-1]*1.0-V(0,.03,0)],mat='sola',no='corpo'); cd=[]
    for i in range(7):
        t=i/6; y=.098+.155*max(t-.35,0)/.65 if t>.35 else .098; fz=.112-.062*min(t/.35,1) if t<=.35 else .056+.012*(t-.35); yy=np.interp(fz,[.05,.075,.112],[.128,.112,.098]) if t<=.35 else y+.030
        for sg in(-1,1): c=ank*V(1,0,1)+ax*0; pth=[c+d*(fz+.004)+e*(-sg*.017)+V(0,yy-.002,0),c+d*(fz+.0085)+V(0,yy+.004,0),c+d*(fz+.004)+e*(sg*.017)+V(0,yy+.011,0)]; cd.append(tube(curve(pth,7),.0018,6,mat='cadarco',no='corpo'))
    def wf(p):
        W=np.zeros((len(p),len(B))); l=(p-ank)@d; tl_=(toe-ank)@d; k=S(tl_-.02,tl_+.03,l)*S(.14,.09,p[:,1]); h=S(ank[1]-.005,ank[1]+.055,p[:,1]); W[:,BI['canela'+L]]=h; W[:,BI['dpe'+L]]=k*(1-h); W[:,BI['pe'+L]]=(1-k)*(1-h); return W
    return [rig(o,fn=wf) for o in[up,so,ca]+cd]
def maos():
    f=FC['body']; out=[]
    for s in 'LR':
        ks=[b for b in BN if b.endswith(s) and (b.startswith('mao') or b.startswith('dedo'))]; hw=seg(W0,*ks)[f].mean(1); wr=REST[BI['mao'+s]]; d=nz(REST[BI['dedo31'+s]]-wr); c=V0[f].mean(1); k=((c-wr)@d>-.045)&(np.linalg.norm(c-wr,axis=1)<.30)&(c[:,0]*(-1 if s=='L' else 1)>.2); v,f2,w=compact(V0,f[k],W0); n=nrm(v,f2); 
        tip=np.zeros(len(v)); v=v+n*.0016; v,f2,w=cc(*cc(v,f2,w)); n=nrm(v,f2); q=coat.noise(v*V(150,150,150),1.,5); v+=n*((q-.5)*.0010)[:,None]; l=(v-wr)@d; cuff=S(-.020,-.034,l); v+=n*(cuff*.0040)[:,None]; out.append(pc(v,f2,w,'luva','bracos',.2))
    return out
def acessorios():
    z=lambda y,x=0.:(lambda q:q[np.argmin(q[:,2])])(JV[(np.abs(JV[:,1]-y)<.02)&(np.abs(JV[:,0]-x)<.025)]); o=[]
    for sx in(-1,1):       # bolsos do peito e da barra
        p=z(1.27,sx*.095); o.append(rig(rbox(p[0],1.27,p[2]-.001,.100,.120,.020,.006,3,mat='jaqueta',no='corpo').rot('y',-sx*17,tuple(p)),'peito')); o.append(rig(rbox(p[0],1.318,p[2]-.0085,.104,.040,.012,.004,3,mat='jaqueta',no='corpo').rot('y',-sx*17,tuple(p)),'peito')); q=z(.965,sx*.115); o.append(rig(rbox(q[0],.965,q[2]-.001,.125,.135,.022,.006,3,mat='jaqueta',no='corpo').rot('y',-sx*22,tuple(q)),'quadril')); o.append(rig(rbox(q[0],1.022,q[2]-.0095,.130,.042,.012,.004,3,mat='jaqueta',no='corpo').rot('y',-sx*22,tuple(q)),'quadril'))
    # zíper
    ys=np.linspace(.90,1.455,26); pz=[]
    for y in ys: q=JV[(np.abs(JV[:,1]-y)<.012)&(np.abs(JV[:,0])<.02)]; pz.append((0,y,(q[:,2].min() if len(q) else pz[-1][2])-.0020))
    pz=curve(pz,40); o.append(rig(tube(pz,.001,10,flat=(.017,.0050),up=(0,0,1),mat='ziper',no='corpo')))
    # gola
    a=REST[BI['pescoco']]; cen=V(0,a[1]+.035,a[2]-.012); g=[]
    for y,hw,dp,dz in((-.085,.125,.112,.022),(-.050,.108,.098,.014),(-.012,.086,.082,.004),(.030,.076,.075,-.004),(.050,.078,.077,-.006),(.053,.074,.073,-.006),(.045,.069,.068,-.006),(-.02,.066,.066,0)): u=sup(hw,dp,-dp,2.2,36); g.append(np.c_[u[:,0],np.full(36,cen[1]+y)+u[:,1]*.22,cen[2]+dz-u[:,1]])
    o.append(rig(loft(g,False,mat='jaqueta',no='corpo',crease=.3),fn=lambda p:(lambda W:(W.__setitem__((slice(None),BI['peito']),.62),W.__setitem__((slice(None),BI['pescoco']),.38),W)[2])(np.zeros((len(p),len(B))))))
    # cinto com bolsa de munição, faca
    y=1.045; q=JV[(np.abs(JV[:,1]-y)<.02)&(np.abs(JV[:,0])<.25)]; hw=np.abs(q[:,0]).max()+.004; zf=-q[:,2].min()+.004; zb=-q[:,2].max()-.004; bl=[]
    for k,dy in((0,-.021),(.0035,-.020),(.0035,.020),(0,.021)): u=sup(hw+k,zf+k,zb-k,2.5,44); bl.append(np.c_[u[:,0],np.full(44,y+dy),-u[:,1]])
    fq=lambda p:(lambda W:(W.__setitem__((slice(None),BI['quadril']),.55),W.__setitem__((slice(None),BI['col1']),.45),W)[2])(np.zeros((len(p),len(B)))); o.append(rig(loft(bl,False,mat='couro',no='corpo',crease=.4),fn=fq)); o.append(rig(rbox(0,y,-zf-.006,.046,.040,.006,.002,mat='latao',no='corpo'),fn=fq))
    for ax_,m_ in((38,'couro'),(-42,'couro')): u=math.radians(ax_); c=V(math.sin(u)*(hw+.012),y-.006,-(math.cos(u)*(zf-zb)/2+(zf+zb)/2)-.010); o.append(rig(rbox(0,0,0,.082,.070,.036,.007,3,mat=m_,no='corpo').rot('y',-ax_).move(*c),fn=fq)); o.append(rig(rbox(0,.020,-.0175,.085,.036,.008,.003,3,mat=m_,no='corpo').rot('y',-ax_).move(*c),fn=fq))
    fa=zloft([(-.115,.004,.010,-.010),(-.105,.010,.017,-.017),(0,.012,.020,-.020),(.012,.011,.019,-.019)],14,20,2.6,mat='couro',no='corpo').rot('x',90); ca=zloft([(.012,.009,.012,-.012),(.03,.010,.014,-.012),(.075,.011,.015,-.013),(.105,.011,.017,-.015),(.112,.008,.012,-.011)],16,20,2.3,mat='madeira',no='corpo').rot('x',90)
    for q in(fa,ca): q.v[:,1]*=-1; q.f=q.f[:,::-1]; q.v[:,1]=-q.v[:,1]; q=fixn(q); q.move(hw+.018,y-.055,.02); o.append(rig(q,fn=fq))
    # mochila
    q=JV[(np.abs(JV[:,1]-1.25)<.06)&(np.abs(JV[:,0])<.1)]; zb=q[:,2].max(); mk=dict(no='mochila'); body=rbox(0,1.225,zb+.080,.300,.430,.150,.045,5,mat='lona',**mk); body.v[:,2]+=.018*S(1.45,1.0,body.v[:,1]); o_=[body,rbox(0,1.445,zb+.080,.310,.070,.165,.030,4,mat='lona',**mk),rbox(0,1.12,zb+.172,.220,.190,.050,.020,4,mat='lona',**mk),rbox(0,1.205,zb+.194,.226,.050,.016,.006,3,mat='couro',**mk)]
    for sx in(-1,1): o_+=[rbox(sx*.163,1.12,zb+.085,.045,.200,.100,.018,4,mat='lona',**mk),tube(curve([(sx*.075,1.30,zb+.160),(sx*.075,1.42,zb+.172),(sx*.075,1.485,zb+.11),(sx*.075,1.47,zb+.02)],14),.001,8,flat=(.022,.003),up=(0,0,1),mat='couro',**mk)]
    ro=lathe([(-.19,0),(-.19,.050),(-.185,.056),(.185,.056),(.19,.050),(.19,0)],26,'x',at=(0,1.535,zb+.085),mat='manta',**mk); o_+=[ro]+[lathe([(-.010,.0565),(-.010,.0590),(.010,.0590),(.010,.0565)],26,'x',at=(sx*.11,1.535,zb+.085),mat='couro',**mk) for sx in(-1,1)]; o+=[rig(x,'peito') for x in o_]
    from scipy.ndimage import gaussian_filter1d
    for sx in(-1,1):       # alças coladas no casaco
        pt=[]; near=lambda x,k,c,w=.016:JV[(np.abs(JV[:,0]-x)<.018)&(np.abs(JV[:,k]-c)<w)]
        for y_ in np.linspace(1.10,1.40,16): x=sx*np.interp(y_,[1.10,1.18,1.28,1.40],[.165,.142,.115,.094]); q=near(x,1,y_); pt.append((x,y_,q[:,2].min()-.0075))
        zf_=pt[-1][2]; q=near(sx*.09,1,1.42); zb_=q[:,2].max()+.006
        for z_ in np.linspace(zf_+.02,zb_-.02,9): q=near(sx*.090,2,z_); pt.append((sx*.090,q[:,1].max()+.0075,z_))
        for y_ in np.linspace(1.44,1.30,6): q=near(sx*.086,1,y_); pt.append((sx*.086,y_,q[:,2].max()+.0065))
        p_=gaussian_filter1d(A(pt),1.2,axis=0,mode='nearest'); o.append(rig(tube(curve(p_[::2],44),.001,12,flat=(.052,.011),up=(0,0,1),mat='lona',no='mochila'),'peito'))
    return o
# ---------------------------------------------------------------- materiais
def camu(c1,c2,c3,c4):
    def f(P,N,ao,ed,p):
        a=T.F(P*V(1,.6,1),9,5,4);b=T.F(P*V(1,.6,1),13,15,4);c=T.F(P*V(1,.55,1),21,25,4);g=T.F(P*V(1,.3,1),34,35,3); C=T.mix(c1,c2,S(.485,.515,a)); C=T.mix(C,c3,S(.545,.565,b)); C=T.mix(C,c4,S(.60,.615,c)); C=T.mix(C,V(*c4)*.6,S(.655,.665,g)*.8); return C
    return f
def tecido(cor,trama=1500,h=6e-5,fr=0.):
    def f(P,N,ao,ed,p):
        C=cor(P,N,ao,ed,p) if callable(cor) else np.tile(V(*cor),(len(P),1)); _,i=cKDTree(p.v).query(P); w=p.w[i]; d=dobras(P,w)*(.55 if fr else 0.); u=P[:,0]+P[:,2]*.7; tr=T.tri(u*trama)*T.tri(P[:,1]*trama)+.5*coat.noise(P,2600,3); C=C*(.80+.30*tr)[:,None]*(.86+.28*T.F(P,14,61,3))[:,None]*(.42+.58*ao)[:,None]; C=C*(1+S(-.001,.0025,d)*.18-S(0,-.003,d)*.22)[:,None]; return C,np.clip(.86+.08*tr,0,1),T.full(P,0.),tr*h+d
    return f
def costura(base,linhas):
    def f(P,N,ao,ed,p):
        C,R,M,H=base(P,N,ao,ed,p)
        for g in linhas:
            d,s=g(P); k=np.exp(-(d/.0016)**2); H=H-k*.0011; C=C*(1-.45*k)[:,None]; e=(np.abs(np.abs(d)-.0042)<.0007)&(T.tri(s*160)>.35); H[e]+=.0003; C[e]*=1.5
        return C,R,M,H
    return f
def pele(P,N,ao,ed,p):
    n=T.F(P,900,3,3); m=T.F(P,45,9,3); C=np.tile(V(.42,.225,.145),(len(P),1)); f=S(-.02,-.07,P[:,2]); d=lambda q,r:np.exp(-((P-q)**2).sum(1)/r**2); C=T.mix(C,(.50,.215,.150),(d(NOSE,.020)+d(EY[0]+V(-.004,-.035,-.01),.026)+d(EY[1]+V(.004,-.035,-.01),.026))*.55); C=T.mix(C,(.20,.105,.075),(d(EY[0],.019)+d(EY[1],.019))*.45)
    for e in EY:
        q=P-(e+V(0,.0225,-.018)); sx=np.sign(e[0]); b=np.exp(-((q[:,1]+.10*np.abs(q[:,0]-sx*.002))/.0055)**2)*S(.026,.020,np.abs(q[:,0]))*S(.02,-.005,q[:,2]); s_=coat.noise(P*V(.35,1,.35),2400,8); C=T.mix(C,(.035,.020,.012),np.clip(b*(.35+1.1*s_),0,.92))
    C=C*(.80+.30*m+.10*n)[:,None]*(.40+.60*ao)[:,None]; po=coat.noise(P,1500,4); return C,np.clip(.50+.15*n-.08*d(NOSE,.03),0,1),T.full(P,0.),-S(.70,.95,po)*7e-5+n*3e-5
def olho(P,N,ao,ed,p):
    c=p.v.mean(0); d=nz(P-c); r=np.hypot(d[:,0],d[:,1])+np.where(d[:,2]>0,2,0); C=np.tile(V(.70,.66,.62),(len(P),1)); C=T.mix(C,(.17,.085,.035),S(.50,.46,r)); C=T.mix(C,(.05,.025,.012),S(.50,.46,r)*S(.40,.47,r)); C=T.mix(C,(.004,.004,.004),S(.21,.18,r)); return C,T.full(P,.06),T.full(P,0.),T.full(P,0.)
def luva(P,N,ao,ed,p):
    """luva de caça: malha verde no dorso, camurça escura na palma e nos dedos, protetor nos nós e punho elástico"""
    s='L' if P[:,0].mean()<0 else 'R'; wr=REST[BI['mao'+s]]; d=nz(REST[BI['dedo31'+s]]-wr); a=nz(REST[BI['dedo21'+s]]-REST[BI['dedo51'+s]]); up=nz(np.cross(d,a))*(1 if s=='L' else -1); up=up if up[1]>0 else -up; l=(P-wr)@d
    q=np.cross(p.v[p.f[:,1]]-p.v[p.f[:,0]],p.v[p.f[:,2]]-p.v[p.f[:,0]]); vn=np.zeros_like(p.v); [np.add.at(vn,p.f[:,k],q) for k in range(3)]; vn=nz(vn); t=cKDTree(p.v); q=t.query_ball_point(p.v,.0075); vs=nz(A([vn[k].mean(0) for k in q])); e,k=t.query(P,k=6); w=np.exp(-(e/.0022)**2)+1e-6; b=nz((vs[k]*w[:,:,None]).sum(1))@up      # normal amaciada: a costura sai lisa
    n=T.F(P,650,3,4); m=T.F(P,60,8,3); tr=T.tri((P@a)*1100)*T.tri((P@d)*1100); pal=S(.02,-.02,b+.10)
    C=np.tile(V(.050,.055,.038),(len(P),1))*(.75+.5*tr)[:,None]; H=tr*7e-5; R=T.full(P,.88); L_=T.mix((.022,.018,.014),(.048,.038,.028),m*.55+n*.45); C=T.mix(C,L_,pal); H=H*(1-pal)+pal*(n*1.3e-4); R=R*(1-pal)+pal*(.66+.14*n)
    ln=np.exp(-((b+.10)/.030)**2); H-=ln*2.6e-4; C*=(1-.45*ln)[:,None]; pt=np.exp(-((b+.045)/.012)**2)*S(.35,.65,T.tri((P@d)*330)); H+=pt*1.6e-4; C=T.mix(C,(.115,.110,.080),pt*.75)
    for k_ in range(2,6):
        q=REST[BI['dedo%d1%s'%(k_,s)]]; e=np.linalg.norm((P-q)-np.outer((P-q)@up,up),axis=1); kn=S(.0112,.0098,e)*S(.35,.6,b); H+=kn*.0011; C=T.mix(C,L_*1.25,kn); R=R*(1-kn)+kn*.62
        j_=REST[BI['dedo%d2%s'%(k_,s)]]; e=np.abs((P-j_)@d); fr=np.linalg.norm(P-j_,axis=1); C*=(1-.30*S(.0022,.0008,np.abs(e-.0030))*S(.013,.010,fr)*S(.2,.5,b))[:,None]; H-=S(.0022,.0008,np.abs(e-.0030))*S(.013,.010,fr)*S(.2,.5,b)*2.2e-4
    cf=S(-.018,-.0195,l); C=T.mix(C,(.018,.019,.016),cf*.92); H=H*(1-cf)+cf*(T.tri(l*260)*6e-4); return C*(.42+.58*ao)[:,None],np.clip(R,0,1),T.full(P,0.),H
def botam(P,N,ao,ed,p):
    n=T.F(P,520,3,4); m=T.F(P,26,8,4); C=T.mix((.048,.024,.012),(.125,.064,.031),m*.65+n*.35); C=C*(.4+.6*ao)[:,None]; C=T.mix(C,(.13,.095,.060),S(.075,.02,P[:,1])*.35*m); y=P[:,1]; H=n*1.6e-4
    for q in(.268,.262,.118): k=np.exp(-((y-q)/.0009)**2)*T.tri((np.arctan2(P[:,2]-.02,P[:,0]*8))*30); H+=k*2.5e-4
    return C,np.clip(.55+.2*n,0,1),T.full(P,0.),H
def main():
    global HV,NOSE,EY,JV
    HV=V0[np.unique(FC['body'])]; HV=HV[HV[:,1]>REST[BI['cabeca'],1]]; topo=HV[:,1].max(); EY=[V0[np.unique(FC['helper-%s-eye'%s])].mean(0) for s in 'lr']; fr=HV[(np.abs(HV[:,0])<.012)&(HV[:,1]<EY[0][1]-.01)&(HV[:,1]>EY[0][1]-.07)]; NOSE=fr[np.argmin(fr[:,2])]; print('altura',topo,'olhos',EY[0].round(3),'nariz',NOSE.round(3))
    R=roupa(); JV=R[0][1]; Pt=[]
    for n,v,f,w in R:
        if n=='jaqueta':
            am=seg(w,*[x+s for x in('braco','ante','torce') for s in 'LR'])[f].mean(1); x=np.abs(v[f,0].mean(1)); k=(am>.5)&(x>.235)
            for no,q in(('bracos',k),('corpo',~k)):
                a,b,c=compact(v,f[q],w)
                if no=='bracos': a,b,c=cc(a,b,c)
                a,b,c=casca(a,b,c,.010); Pt.append(pc(a,b,c,n,no,.2))
        else: a,b,c=casca(v,f,w,.006); Pt.append(pc(a,b,c,n,'corpo',.2))
    hd_,ol=cabeca(); Pt+=[hd_]+ol+maos()+chapeus(topo,EY[0][1]+.042)+[lenco()]+bota(-1)+bota(1)+acessorios(); print('peças',len(Pt),'tris',sum(len(p.f) for p in Pt),flush=True)
    c1=camu((.105,.095,.060),(.060,.062,.034),(.155,.130,.085),(.028,.026,.018)); ax=lambda n:REST[BI[n]]
    jq=costura(tecido(c1,1500,7e-5,1.),[lambda P:(np.where(np.abs(P[:,0])<.2,np.abs(P[:,0])-.155,9.),P[:,1]),lambda P:(np.where(np.abs(P[:,0])<.2,P[:,1]-1.375,9.),P[:,0])]); cl=costura(tecido((.085,.078,.052),1100,9e-5,1.),[lambda P:(np.where(P[:,1]<.9,P[:,2]-.012,9.),P[:,1])])
    mt=dict(jaqueta=jq,calca=cl,pele=pele,olho=olho,luva=luva,bone=tecido(c1,1300,9e-5),gorro=T.estrias(tecido((.060,.065,.045),500,2e-4),lambda P:np.arctan2(P[:,0],-P[:,2])*.09,.0042,8e-4),feltro=tecido((.125,.082,.048),2600,3e-5),couro=T.couro,lenco=tecido(camu((.060,.062,.040),(.095,.088,.058),(.035,.034,.022),(.13,.115,.08)),1700,5e-5),bota=botam,sola=T.borracha,cadarco=T.nylon((.10,.075,.045)),lona=tecido((.080,.072,.044),900,1.6e-4),manta=tecido((.150,.060,.035),420,3e-4),madeira=T.madeira((.050,.020,.008),(.240,.110,.045),5,.36),latao=T.latao,ziper=T.estrias(T.preto,1,.0034,5e-4,lambda P,N:S(.0045,.0035,np.abs(P[:,0]))))
    N=int(sys.argv[1]) if len(sys.argv)>1 else 4096; pr=[]
    for nome,nos,nn in(('bracos',['bracos'],N//2),('cacador',['corpo','bone','chapeu','gorro','lenco','mochila'],N)):
        Q=[p for p in Pt if p.no in nos]; Vv,Nn,uv,fi,pi=bake(Q,nome,OUT,nn,mt,ao_d=.12,ed_d=.008,rays_n=16,ret=True); Wv=np.zeros((len(Vv),len(B)))
        for i,p in enumerate(Q): u=np.unique(fi[pi==i]); _,j=cKDTree(p.v).query(Vv[u]); Wv[u]=p.w[j]
        J=np.argsort(-Wv,1)[:,:4]; W=np.take_along_axis(Wv,J,1); no_=A([p.no for p in Q])[pi]
        for n in nos: q=fi[no_==n]; u=np.unique(q); mp=np.zeros(len(Vv),int); mp[u]=np.arange(len(u)); pr.append((n,Vv[u],Nn[u],uv[u],J[u],W[u],mp[q]))
    grava(OUT+'cacador.glb',pr)
    cu={}
    for s in 'LR':
        a=nz(ax('dedo21'+s)-ax('dedo51'+s)); 
        for d in range(1,6):
            u=nz(ax('dedo%d2%s'%(d,s))-ax('dedo%d1%s'%(d,s))); v=nz(ax('dedo%d3%s'%(d,s))-ax('dedo%d2%s'%(d,s))); pm=np.cross(nz(ax('dedo31'+s)-ax('mao'+s)),a)*(-1 if s=='L' else 1); pm=pm if pm[1]<0 else -pm; e=nz(np.cross(u,pm)) if d>1 else nz(np.cross(u,a if False else (pm*.35-a*1.))); cu['dedo%d%s'%(d,s)]=e.round(4).tolist()
        cu['palma'+s]=pm.round(4).tolist(); cu['eixo'+s]=nz(ax('dedo31'+s)-ax('mao'+s)).round(4).tolist()
    json.dump(dict(ossos=[dict(n=n,p=PA[i],r=REST[i].round(5).tolist()) for i,n in enumerate(BN)],eixos=cu,olhos=A(EY).mean(0).round(4).tolist(),topo=topo,ponta={s:tl('finger3-3.'+s).round(4).tolist() for s in 'LR'}),open(OUT+'cacador.json','w'))
def grava(path,prims):
    buf=bytearray();views=[];acc=[]
    def add(X,ct,ty,target=None,mm=False):
        X=np.ascontiguousarray(X)
        while len(buf)%4: buf.append(0)
        views.append(dict(buffer=0,byteOffset=len(buf),byteLength=X.nbytes,**({'target':target} if target else {}))); buf.extend(X.tobytes()); a=dict(bufferView=len(views)-1,componentType=ct,count=len(X),type=ty)
        if mm: a['min']=X.min(0).tolist();a['max']=X.max(0).tolist()
        acc.append(a); return len(acc)-1
    nb=len(B); nodes=[]; ms=[]
    for i,b in enumerate(BN):
        nodes.append(dict(name=b,translation=(REST[i]-(REST[PA[i]] if PA[i]>=0 else 0)).astype(float).tolist())); ch=[k for k in range(nb) if PA[k]==i]
        if ch: nodes[-1]['children']=ch
    for n,v,no,uv,J,W,F in prims: ms.append(dict(name=n,primitives=[dict(attributes=dict(POSITION=add(v.astype('f4'),5126,'VEC3',34962,True),NORMAL=add(no.astype('f4'),5126,'VEC3',34962),TEXCOORD_0=add(uv.astype('f4'),5126,'VEC2',34962),JOINTS_0=add(J.astype('u1'),5121,'VEC4',34962),WEIGHTS_0=add((W/W.sum(1)[:,None]).astype('f4'),5126,'VEC4',34962)),indices=add(F.astype('u4').ravel(),5125,'SCALAR',34963),material=0)])); nodes.append(dict(name=n,mesh=len(ms)-1,skin=0))
    nodes.append(dict(name='cacador',children=[0]+list(range(nb,nb+len(ms))))); ib=np.tile(np.eye(4,dtype='f4'),(nb,1,1)); ib[:,3,:3]=-REST; sk=dict(joints=list(range(nb)),skeleton=0,inverseBindMatrices=add(ib.reshape(nb,16),5126,'MAT4'))
    g=dict(asset=dict(version='2.0',generator='RastroSelvagem'),scene=0,scenes=[dict(nodes=[len(nodes)-1])],nodes=nodes,meshes=ms,materials=[dict(name='Cacador',pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.8))],skins=[sk],bufferViews=views,accessors=acc,buffers=[dict(byteLength=len(buf))]); js=json.dumps(g,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4); buf+=b'\0'*((4-len(buf)%4)%4); open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(buf))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(buf),0x004E4942)+buf)
if __name__=='__main__': main()
