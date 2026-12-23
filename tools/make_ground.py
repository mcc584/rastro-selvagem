"""Texturas do chão: _a = cor + altura, _n = normal xy + aspereza + oclusão. 1024 px, repetíveis."""
import numpy as np,os
from PIL import Image
from scipy.ndimage import gaussian_filter
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/tex/'); os.makedirs(O,exist_ok=True); T='/opt/tx/'; S=1024
L=lambda f,m='RGB',s=S:np.array(Image.open(T+f).convert(m).resize((s,s),Image.LANCZOS)).astype(np.float32)
def seam(a,b=96):
    """costura as bordas para repetir sem emenda"""
    for ax in(0,1):
        a=np.moveaxis(a,ax,0); n=len(a); w=np.linspace(0,1,b).reshape((-1,)+(1,)*(a.ndim-1)); w=w*w*(3-2*w); c=a[:n-b].copy(); c[:b]=a[:b]*w+a[n-b:]*(1-w); a=np.moveaxis(c,0,ax)
    return a
def save(n,a,h,nr,r,ao,sm=False,sat=1.,mul=(1,1,1)):
    l=a@np.array([.3,.55,.15]); a=(l[...,None]+(a-l[...,None])*sat)*np.array(mul); h=(h-h.min())/(np.ptp(h)+1e-6)*255; P=np.dstack([a,h]);Q=np.dstack([nr[...,0],nr[...,1],r,ao])
    if sm: P,Q=seam(P),seam(Q)
    for q,s in((P,'a'),(Q,'n')): Image.fromarray(np.clip(q,0,255).astype('u1')).resize((S,S),Image.LANCZOS).save(O+f'{n}_{s}.png')
    print(n,P.mean((0,1)).round(0))
aoh=lambda h,s=9:np.clip(255*(1-np.clip((gaussian_filter(h,s,mode='wrap')-h)/255*1.6,0,.7)),0,255)
def nrm_from(h,k): gx=(np.roll(h,-1,1)-np.roll(h,1,1))*k;gy=(np.roll(h,-1,0)-np.roll(h,1,0))*k; n=np.dstack([-gx,gy,np.full(h.shape,1.)]); return ((n/np.linalg.norm(n,axis=2,keepdims=True))*.5+.5)*255
d=L('z_leaves_depth.png','L'); save('folhico',L('z_leaves_albedo.png'),d,L('z_leaves_normal.png'),L('z_leaves_roughness.png','L'),aoh(d))
d=L('z_sand_depth.png','L'); save('areia',L('z_sand_albedo.png'),d,L('z_sand_normal.png'),L('z_sand_roughness.png','L'),aoh(d))
d=L('z_rocks_depth.jpg','L'); save('cascalho',L('z_rocks_albedo.png'),d,L('z_rocks_normal.jpg'),L('z_rocks_roughness.jpg','L'),aoh(d))
g=L('t_ground037_a.png','RGBA'); n=L('t_ground037_n.png','RGBA'); a=g[...,:3]; bad=a.sum(2)<30
def fix(a,h,n):
    """tampa os furos pretos das imagens com a vizinhança"""
    m=(a.sum(2)<36).astype(np.float32); m=np.clip(gaussian_filter(m,2)*6,0,1); s=np.roll(a,(211,307),(0,1)); return a*(1-m[...,None])+s*m[...,None],h*(1-m)+np.roll(h,(211,307),(0,1))*m,n*(1-m[...,None])+np.roll(n,(211,307),(0,1))*m[...,None]
a,h,nn=fix(a,g[...,3],n); save('relva',a,h,nn[...,:3],nn[...,3],aoh(h))
r=L('t_rock023_a.png','RGBA'); n=L('t_rock023_n.png','RGBA'); a,h,nn=fix(r[...,:3],r[...,3],n); save('rocha',a,h,nn[...,:3],nn[...,3],aoh(h))
# terra batida: grama rala + areia escura, com torrões
gr=L('z_grass_albedo.png'); hd=L('z_grass_depth.png','L'); sa=L('z_sand_albedo.png'); l=gr@np.array([.3,.55,.15]); e=sa*(.55+.75*(l/ l.mean())[...,None]*.6); save('terra',e,hd,L('z_grass_normal.png'),L('z_grass_roughness.png','L'),aoh(hd),True,.62,(1.02,.95,.86))
