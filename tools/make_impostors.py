"""Junta as vistas das árvores distantes num atlas por bioma (8 colunas de vista × espécies)."""
import numpy as np,json,os,sys
from PIL import Image
from scipy.ndimage import distance_transform_edt
from make_map import ATLAS
I='/opt/work/imp/'; O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/plants/'); S=512
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,1e-9,1)**(1/2.4)-.055); L=lambda n:np.array(Image.open(I+n+'.png')).astype(np.float32)/255
half=lambda a:a.reshape(S,2,S,2,-1).mean((1,3))
def cell(k,c):
    a=L(f'{k}_{c}_0');b=L(f'{k}_{c}_1');m=L(f'{k}_{c}_2'); al=a[...,3:]; A=half(al); W=np.maximum(A,1e-4); C=half(lin(a[...,:3])*al)/W; N=half((lin(b[...,:3])*2-1)*al)/W; N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-4); F=half(lin(m[...,:2])*al)/W
    i=distance_transform_edt(A[...,0]<.25,return_distances=False,return_indices=True); C=C[i[0],i[1]];N=N[i[0],i[1]];F=F[i[0],i[1]]; w=np.clip(F[...,1],.004,.99)*.5+.5*(F[...,0]>.5); return np.dstack([srgb(C),A]),np.dstack([N*.5+.5,w])
for b in sys.argv[1:] or ATLAS:
    K=ATLAS[b]; R=len(K); X=np.zeros((R*S,8*S,4),np.float32);Y=X.copy()
    for r,k in enumerate(K):
        for c in range(8): x,y=cell(k,c); X[r*S:r*S+S,c*S:c*S+S]=x;Y[r*S:r*S+S,c*S:c*S+S]=y
    for q,n in((X,'cor'),(Y,'nor')): Image.fromarray((np.clip(q,0,1)*255+.5).astype('u1')).save(O+f'imp_{b}_{n}.png')
    json.dump(dict(kinds=K,w=[float(open(I+k+'.json').read()) for k in K]),open(O+f'imp_{b}.json','w')); print(b,R,'cobertura %.2f'%X[...,3].mean())
