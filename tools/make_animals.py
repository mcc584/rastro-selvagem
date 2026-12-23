import sys,time,json,os,numpy as np,math,struct
os.environ.setdefault('NUMBA_NUM_THREADS','4')
import numba as nb, trimesh
from PIL import Image
from species import *; import coat, anim
from scipy.ndimage import distance_transform_edt
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/animals/')
@nb.njit(cache=True)
def raster(uv,f,n):
    t=np.full((n,n),-1,np.int32); b=np.zeros((n,n,2),np.float32)
    for i in range(len(f)):
        a=uv[f[i,0]]*n-.5;c=uv[f[i,1]]*n-.5;d=uv[f[i,2]]*n-.5
        den=(c[0]-a[0])*(d[1]-a[1])-(d[0]-a[0])*(c[1]-a[1])
        if abs(den)<1e-12: continue
        x0=max(0,int(math.floor(min(a[0],c[0],d[0]))));x1=min(n-1,int(math.ceil(max(a[0],c[0],d[0]))));y0=max(0,int(math.floor(min(a[1],c[1],d[1]))));y1=min(n-1,int(math.ceil(max(a[1],c[1],d[1]))))
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                u=((x-a[0])*(d[1]-a[1])-(d[0]-a[0])*(y-a[1]))/den; v=((c[0]-a[0])*(y-a[1])-(x-a[0])*(c[1]-a[1]))/den; e=-.002
                if u>=e and v>=e and u+v<=1-e: t[y,x]=i;b[y,x,0]=u;b[y,x,1]=v
    return t,b
def srgb(x): return np.clip(x*255+.5,0,255).astype(np.uint8)
def main(name,N=2048,tris=14000):
    t0=time.time(); sp=SPECIES[name]; U=sp.get('u',1.); s=build(sp); C_,R_,B_,G_,K_=s.arrays(); fld=lambda p:field(p,C_,R_,B_,G_,K_,s.ng)
    h=.0042*U; (v,f),=s.mesh(h,[tris],head=((0,sp['eye'][1],sp['eye'][2]+.02*U),.24*U,1.8))
    for _ in range(2):                       # encosta os vértices na superfície exata
        n=s.normals(v,h=.003*U); v=v-n*np.clip(fld(v),-.01*U,.01*U)[:,None]*.9
    n=s.normals(v,h=.006*U); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); 
    if (np.einsum('ij,ij->i',fn,n[f[:,0]])>0).mean()<.5: f=f[:,::-1]
    J,w=s.weights(v,f,tau=.011*U)
    import xatlas
    at=xatlas.Atlas(); at.add_mesh(v.astype('f4'),f.astype('u4'),n.astype('f4')); po=xatlas.PackOptions(); po.resolution=N; po.padding=5; po.bilinear=True; co=xatlas.ChartOptions(); co.max_iterations=2; at.generate(co,po); vm,fi,uv=at[0]; V=v[vm];Nn=n[vm];Jv=J[vm];Wv=w[vm]
    if at.width!=N or at.height!=N: pass
    print(name,'malha',len(V),len(fi),'atlas',at.width,at.height,'uso %.2f'%at.utilization,'%.1fs'%(time.time()-t0),flush=True)
    # tangentes
    T=np.zeros_like(V);Bt=np.zeros_like(V); p0,p1,p2=(V[fi[:,i]] for i in range(3)); q0,q1,q2=(uv[fi[:,i]] for i in range(3)); e1=p1-p0;e2=p2-p0;d1=q1-q0;d2=q2-q0; r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=1/np.where(np.abs(r)<1e-14,1e-14,r); tt=(e1*d2[:,1:2]-e2*d1[:,1:2])*r[:,None]; bb=(e2*d1[:,0:1]-e1*d2[:,0:1])*r[:,None]; ar=np.linalg.norm(np.cross(e1,e2),axis=1)[:,None]; nz=lambda q:q/np.maximum(np.linalg.norm(q,axis=1),1e-12)[:,None]
    for i in range(3): np.add.at(T,fi[:,i],nz(tt)*ar); np.add.at(Bt,fi[:,i],nz(bb)*ar)
    T=nz(T-Nn*np.einsum('ij,ij->i',T,Nn)[:,None]); hs=np.where(np.einsum('ij,ij->i',np.cross(Nn,T),Bt)<0,-1.,1.)
    tri,ba=raster(uv.astype('f8'),fi.astype('i8'),N); m=tri>=0; ti=tri[m]; u_=ba[m][:,0:1];v_=ba[m][:,1:2]; ip=lambda A:A[fi[ti,0]]*(1-u_-v_)+A[fi[ti,1]]*u_+A[fi[ti,2]]*v_
    P=ip(V).astype('f8'); Ng=nz(ip(Nn)); Tg=ip(T); Tg=nz(Tg-Ng*np.einsum('ij,ij->i',Tg,Ng)[:,None]); hg=hs[fi[ti,0]]; Bg=np.cross(Ng,Tg)*hg[:,None]
    for _ in range(2): P=P-Ng*np.clip(fld(P),-.012*U,.012*U)[:,None]*.8
    Nd=s.normals(P,h=.0025*U); bad=np.einsum('ij,ij->i',Nd,Ng)<.35; Nd[bad]=Ng[bad]
    ao=np.zeros(len(P))
    for d,k in((.025,.35),(.06,.35),(.13,.3)): ao+=k*np.clip((d*U-fld(P+Ng*d*U))/(d*U),0,1)
    ao=np.clip(1-ao*1.1,.12,1)
    Wf=np.zeros((len(P),len(BONES)),np.float32); dense=np.zeros((len(V),len(BONES)),np.float32); np.put_along_axis(dense,Jv,Wv.astype('f4'),1); Wf=ip(dense).astype('f4')
    rest=anim.rest(sp); D=coat.combs(sp,rest); c=Wf@D; c=nz(c-Nd*np.einsum('ij,ij->i',c,Nd)[:,None])
    print('  relevo %.1fs'%(time.time()-t0),flush=True)
    col,ro,fur,amp,bump=coat.paint(name,sp,P,Nd,Wf,v,f)
    Hm=sp['H'] if 'H' in sp else 1.; mm=.001/Hm if U==1 else .004
    st=coat.strand(P,c,2.6*mm,15*mm,6,5); st=(st-st.mean())/(st.std()*2.2); tf=coat.strand(P,c,8*mm,30*mm,5,9); tf=(tf-tf.mean())/(tf.std()*2.2)
    tone=np.clip(1+amp*(st*.62+tf*.38),.25,1.9); lum=col.mean(1,keepdims=True); hair=col*tone[:,None]; hair+= (np.clip(st,0,2)*amp*.10)[:,None]*np.array([1,.86,.66])*(1-lum)*(U==1); hair=hair*(.86+.28*coat.fbm(P/U,14,71))[:,None]*(.72+.28*ao)[:,None]
    # imagens
    hgt=np.zeros((N,N),np.float32); hv=(st*.75+tf*.6)*np.where(U==1,1.,0.)*(.35+.65*np.clip(fur,0,1))*np.where(fur>.02,1,0)+bump*1.4; hgt[m]=hv
    idx=distance_transform_edt(~m,return_distances=False,return_indices=True); fill=lambda A:A[tuple(idx)]
    hg_=fill(hgt); gx=(np.roll(hg_,-1,1)-np.roll(hg_,1,1))*.5; gy=(np.roll(hg_,-1,0)-np.roll(hg_,1,0))*.5; ks=.42*(N/2048)
    base=np.stack([np.einsum('ij,ij->i',Nd,Tg),np.einsum('ij,ij->i',Nd,Bg),np.einsum('ij,ij->i',Nd,Ng)],1)
    nx=base[:,0]-gx[m]*ks;ny=base[:,1]-gy[m]*ks;nn=nz(np.stack([nx,ny,np.maximum(base[:,2],.15)],1))
    im=lambda A,k,fv:(lambda I:(I.__setitem__(m,A),fill(I))[1])(np.full((N,N,k) if k>1 else (N,N),fv,np.float32))
    alb=im(hair.astype('f4'),3,0); fh=im(np.clip(.5+.5*coat.strand(P,c,2.2*mm,4*mm,3,5)*0+.0+ (lambda q:(q-q.min())/(q.max()-q.min()))(st)*.5,0,1).astype('f4'),1,.5)
    rk=np.argsort(np.argsort(st)).astype('f4')/len(st); fh=im(rk,1,.5)          # altura do fio com distribuição uniforme
    Image.fromarray(np.dstack([srgb(alb),srgb(fh)]),'RGBA').save(OUT+name+'_cor.png',compress_level=1)
    nm=im(nn.astype('f4'),3,0); Image.fromarray(srgb(np.dstack([nm[...,0]*.5+.5,.5+nm[...,1]*.5,nm[...,2]*.5+.5]))).save(OUT+name+'_nor.png',compress_level=1)
    orm=im(np.stack([ao,np.clip(ro-.06*st,.2,1),np.clip(fur/2.,0,1)],1).astype('f4'),3,1); Image.fromarray(srgb(orm)).save(OUT+name+'_orm.png',compress_level=1)
    print('  texturas %.1fs'%(time.time()-t0),flush=True)
    # direção do pelo no referencial tangente, por vértice
    cv=dense@D; cv=nz(cv-Nn*np.einsum('ij,ij->i',cv,Nn)[:,None]); ct=np.einsum('ij,ij->i',cv,T); cb=np.einsum('ij,ij->i',cv,np.cross(Nn,T)*hs[:,None]); colr=np.stack([ct*.5+.5,cb*.5+.5,np.ones(len(V)),np.ones(len(V))],1)
    # olhos
    ex,ey,ez,er=sp['eye']; g=sp.get('gait'); front={'hoof':(.93,.10,.34),'suid':(.88,.12,.45),'cat':(.52,.08,.85),'dog':(.55,.10,.82),'bear':(.62,.10,.78),'hop':(.96,.10,.22),'croc':(.90,.35,.25)}[g]
    ico=trimesh.creation.icosphere(3,1.); EV=[];EN=[];EU=[];EF=[];EJ=[]
    for sd in(1,-1):
        dr=np.array(front)*np.array([sd,1,1]);dr/=np.linalg.norm(dr);rt=np.cross([0,1,0],dr);rt/=np.linalg.norm(rt);upv=np.cross(dr,rt); q=ico.vertices; EF.append(ico.faces+sum(len(a) for a in EV)); EU.append(np.stack([.5+.5*(q@rt)*np.where(q@dr>0,1,3),.5-.5*(q@upv)*np.where(q@dr>0,1,3)],1)); EV.append(q*er*1.0+np.array([sd*(ex-er*.20),ey,ez])); EN.append(q)
    EV=np.vstack(EV);EN=np.vstack(EN);EU=np.vstack(EU);EF=np.vstack(EF)
    rg,CL,err=anim.clips(sp)
    write_glb(OUT+name+'.glb',[('pelo',V,Nn,np.c_[T,hs],uv,colr,Jv,Wv,fi),('olho',EV,EN,None,EU,None,np.tile([[BI['head'],0,0,0]],(len(EV),1)),np.tile([[1.,0,0,0]],(len(EV),1)),EF)],rest,CL)
    # anatomia para o cálculo do tiro
    bones={}; A=np.array(s.W); sk=np.array(s.skin); dom=A.argmax(1)
    for b in range(len(BONES)):
        q=np.where((dom==b)&sk)[0]
        if len(q)==0: continue
        q=q[np.linspace(0,len(q)-1,min(len(q),14)).astype(int)] if len(q)>14 else q; bones[BONES[b]]=[[*np.round(C_[i]-rest[b],4).tolist(),*np.round(R_[i],4).tolist(),*np.round(B_[i].ravel(),3).tolist()] for i in q]
    J_=sp['joints']; Tk=sp['trunk']; at_=lambda z:[float(np.interp(z,[q[1] for q in Tk],[q[k] for q in Tk])) for k in(0,2,3)]
    zc=J_['f']['el'][1]; L=J_['f']['wi'][1]-J_['h']['hp'][1]
    def org(b,p,r): return dict(b=b,c=np.round(np.array(p)-rest[BI[b]],4).tolist(),r=np.round(r,4).tolist())
    y0,a0,b0=at_(zc+.02*U); y1,a1,b1=at_(zc-.13*L); y2,a2,b2=at_(zc-.34*L); y3,a3,b3=at_(zc-.62*L); hc=np.array(sp['head'][1][:2]); hr=sp['head'][1]
    org_=[dict(n='coracao',**org('chest',(0,y0-b0*.42,zc+.0*L),(a0*.42,b0*.27,L*.075))),
      dict(n='pulmao',**org('chest',(a1*.40,y1+b1*.08,zc-.10*L),(a1*.40,b1*.52,L*.17))),dict(n='pulmao',**org('chest',(-a1*.40,y1+b1*.08,zc-.10*L),(a1*.40,b1*.52,L*.17))),
      dict(n='figado',**org('spine2',(0,y2-b2*.12,zc-.33*L),(a2*.62,b2*.42,L*.065))),dict(n='estomago',**org('spine1',(0,y3-b3*.22,zc-.56*L),(a3*.72,b3*.55,L*.17))),
      dict(n='cerebro',**org('head',(0,hc[0]+hr[3]*.22,hc[1]-.0*U),(hr[2]*.52,hr[3]*.50,hr[3]*.62)))]
    for b,z0,z1 in(('chest',zc+.10*L,zc-.12*L),('spine2',zc-.12*L,zc-.40*L),('spine1',zc-.40*L,zc-.68*L),('root',zc-.68*L,zc-.95*L)):
        zm=(z0+z1)/2;yy,aa,bb_=at_(zm); org_.append(dict(n='coluna',**org(b,(0,yy+bb_*.66,zm),(.030*U,.036*U,abs(z0-z1)*.56))))
    Np=sp['neck']; org_.append(dict(n='pescoco',**org('neck1',(0,(Np[1][0]+Np[3][0])/2+.01*U,(Np[1][1]+Np[3][1])/2),(.030*U,.05*U,.05*U)))) 
    ho={'f':J_['f']['ho'],'h':J_['h']['ho']}
    meta=dict(bones=bones,organs=org_,speeds={k:round(c['speed'],4) for k,c in CL.items()},lens={k:round(c['len'],3) for k,c in CL.items()},feet=[[-sp['xf'][2],ho['f'][1]],[sp['xf'][2],ho['f'][1]],[-sp['xh'][2],ho['h'][1]],[sp['xh'][2],ho['h'][1]]],head=np.round(rest[BI['head']],4).tolist(),eye=[ex,ey,ez],bbox=[np.round(V.min(0),3).tolist(),np.round(V.max(0),3).tolist()],lat=max(q[2] for q in Tk))
    json.dump(meta,open(OUT+name+'.json','w'),separators=(',',':')); print(name,'pronto %.1fs'%(time.time()-t0),'erro pés',{k:v for k,v in err.items() if k in('walk','trot','idle')},flush=True)

def write_glb(path,prims,rest,CL):
    buf=bytearray();views=[];acc=[]
    def add(A,ct,ty,target=None,mm=False):
        A=np.ascontiguousarray(A)
        while len(buf)%4: buf.append(0)
        views.append(dict(buffer=0,byteOffset=len(buf),byteLength=A.nbytes,**({'target':target} if target else {}))); buf.extend(A.tobytes()); a=dict(bufferView=len(views)-1,componentType=ct,count=len(A),type=ty)
        if mm: a['min']=np.atleast_1d(A.min(0)).tolist();a['max']=np.atleast_1d(A.max(0)).tolist()
        acc.append(a); return len(acc)-1
    P=[];mats=[]
    for i,(nm,V,Nn,T,uv,col,J,W,F) in enumerate(prims):
        at=dict(POSITION=add(V.astype('f4'),5126,'VEC3',34962,True),NORMAL=add(Nn.astype('f4'),5126,'VEC3',34962),TEXCOORD_0=add(uv.astype('f4'),5126,'VEC2',34962),JOINTS_0=add(J.astype('u1'),5121,'VEC4',34962),WEIGHTS_0=add((W/W.sum(1)[:,None]).astype('f4'),5126,'VEC4',34962))
        if T is not None: at['TANGENT']=add(T.astype('f4'),5126,'VEC4',34962)
        if col is not None: at['COLOR_0']=add(col.astype('f4'),5126,'VEC4',34962)
        P.append(dict(attributes=at,indices=add(F.astype('u4').ravel(),5125,'SCALAR',34963),material=i)); mats.append(dict(name=nm,pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,1],metallicFactor=0,roughnessFactor=.8)))
    nb_=len(BONES); nodes=[]
    for i,b in enumerate(BONES):
        pa=anim.PI[i]; nodes.append(dict(name=b,translation=(rest[i]-(rest[pa] if pa>=0 else 0)).astype(float).tolist(),rotation=[0,0,0,1]))
        ch=[k for k in range(nb_) if anim.PI[k]==i]
        if ch: nodes[-1]['children']=ch
    nodes.append(dict(name='corpo',mesh=0,skin=0)); nodes.append(dict(name='animal',children=[0,nb_]))
    ib=np.tile(np.eye(4,dtype='f4'),(nb_,1,1)); ib[:,3,:3]=-rest      # colunas em sequência
    sk=dict(joints=list(range(nb_)),skeleton=0,inverseBindMatrices=add(ib.reshape(nb_,16),5126,'MAT4'))
    an=[]
    for k,c in CL.items():
        fr=c['p']; q=np.array([p['q'] for p in fr],'f8'); t=np.array([p['t'] for p in fr],'f4')
        if c['loop']: q=np.concatenate([q,q[:1]]);t=np.concatenate([t,t[:1]])
        n=len(q); tm=np.linspace(0,c['len'],n).astype('f4'); it=add(tm,5126,'SCALAR',None,True); ch=[];sa=[]
        for j in range(1,n): q[j]*=np.where((q[j]*q[j-1]).sum(1)<0,-1,1)[:,None]
        for b in range(nb_):
            if np.abs(q[:,b]-np.array([0,0,0,1])).max()<1e-5: Q=np.array([[0,0,0,1.]]*2); 
            else: Q=q[:,b]/np.linalg.norm(q[:,b],axis=1)[:,None]
            if len(Q)==2:
                if 'i2' not in c: c['i2']=add(np.array([0,c['len']],'f4'),5126,'SCALAR',None,True)
                i_=c['i2']
            else: i_=it
            sa.append(dict(input=i_,output=add(Q.astype('f4'),5126,'VEC4'),interpolation='LINEAR')); ch.append(dict(sampler=len(sa)-1,target=dict(node=b,path='rotation')))
        sa.append(dict(input=it,output=add(t,5126,'VEC3'),interpolation='LINEAR')); ch.append(dict(sampler=len(sa)-1,target=dict(node=0,path='translation'))); an.append(dict(name=k,channels=ch,samplers=sa))
    g=dict(asset=dict(version='2.0',generator='RastroSelvagem'),scene=0,scenes=[dict(nodes=[nb_+1])],nodes=nodes,meshes=[dict(name='corpo',primitives=P)],materials=mats,skins=[sk],animations=an,bufferViews=views,accessors=acc,buffers=[dict(byteLength=len(buf))])
    js=json.dumps(g,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4); buf+=b'\0'*((4-len(buf)%4)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(buf))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(buf),0x004E4942)+buf)
if __name__=='__main__':
    for n in sys.argv[1:]: main(n)
