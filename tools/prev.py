import os,sys,time; os.makedirs('/tmp/rastro_fotos',exist_ok=True)
from species import *; from view import render
n=sys.argv[1]; sp=SPECIES[n]; t=time.time(); s=build(sp); (v,f),=s.mesh(.0065,[16000],head=((0,sp['eye'][1],sp['eye'][2]+.02),.24,1.9)); print(len(v),len(f),v.min(0),v.max(0),'malha',time.time()-t)
import trimesh
e=trimesh.creation.icosphere(2,sp['eye'][3]); x,y,z,r=sp['eye']; o=[(v,f,(.30,.18,.10),.75)]+[(e.vertices*1.02+np.array([sd*(x-r*.12),y-r*.03,z]),e.faces,(.01,.007,.005),.05) for sd in(1,-1)]
c=(0,sp['eye'][1]-.03,sp['eye'][2]+.03)
render(o,'/tmp/rastro_fotos/an',[(90,8,(0,.72,.1),3.5),(38,12,(0,.72,.1),3.5),(55,6,c,1.05),(180-25,14,(0,.7,0),3.5)],samples=12); print(time.time()-t)
