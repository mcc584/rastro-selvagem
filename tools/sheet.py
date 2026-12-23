
import os,sys,time,trimesh; os.makedirs('/tmp/rastro_fotos',exist_ok=True)
from species import *; from view import render
from PIL import Image
L=sys.argv[2:]; SP='/tmp/rastro_fotos/'; ims=[]
for n in L:
    sp=SPECIES[n]; s=build(sp); U=sp.get('u',1.); (v,f),=s.mesh(.0065*U,[16000],head=((0,sp['eye'][1],sp['eye'][2]+.02),.24*U,1.9))
    e=trimesh.creation.icosphere(2,sp['eye'][3]); x,y,z,r=sp['eye']; o=[(v,f,(.30,.18,.10),.75)]+[(e.vertices*1.02+np.array([sd*(x-r*.12),y-r*.03,z]),e.faces,(.01,.007,.005),.05) for sd in(1,-1)]
    m=(v.max(0)+v.min(0))/2; render(o,SP+'q_'+n,[(75,7,m,3.6*U*(.85 if U>1 else 1)),(50,8,(0,y-.05*U,z-.02+(.4 if U>1 else 0)),1.15*U)],res=(440,330),samples=8); im=Image.open(SP+'q_'+n+'.jpg'); ims.append(im)
c=2; W=Image.new('RGB',(880*c,330*((len(ims)+c-1)//c)))
for i,m in enumerate(ims): W.paste(m,(i%c*880,i//c*330))
W.save(SP+sys.argv[1]+'.jpg',quality=86)
