"""Ícone do jogo: pegada sobre curvas de nível. Lê /tmp/..._pata.png (SVG da pegada rasterizado) e grava icon.png e icon.ico."""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
S=1024; rng=np.random.default_rng(4); y,x=np.mgrid[0:S,0:S]/S
h=gaussian_filter(rng.normal(size=(S,S)),90); h=(h-h.min())/(h.max()-h.min()); h=h*.6+.4*(1-np.hypot(x-.5,y-.58)*1.1)
c=np.zeros((S,S,3)); a=np.array([40,48,32.]); b=np.array([12,14,10.]); t=np.clip(np.hypot(x-.5,y-.42)*1.25,0,1)[...,None]; c[:]=a*(1-t)+b*t
g=np.gradient(h); gm=np.hypot(*g)+1e-6; lv=h*13; d=np.abs(lv-np.round(lv))/(gm*13); ln=np.clip(2.6-d,0,1)[...,None]; c=c*(1-ln*.35)+np.array([120,128,92.])*ln*.35
im=Image.fromarray(c.clip(0,255).astype('u1')).convert('RGBA'); mk=Image.new('L',(S*2,S*2),0); ImageDraw.Draw(mk).rounded_rectangle((8,8,S*2-9,S*2-9),radius=400,fill=255); mk=mk.resize((S,S),Image.LANCZOS)
p=Image.open(sys.argv[1]).convert('RGBA').getchannel('A'); p=p.crop(p.getbbox()); k=610/max(p.size); p=p.resize((int(p.width*k),int(p.height*k)),Image.LANCZOS); lay=Image.new('L',(S,S),0); lay.paste(p,((S-p.width)//2,(S-p.height)//2-4))
sh=lay.filter(ImageFilter.GaussianBlur(22)); im.alpha_composite(Image.merge('RGBA',(Image.new('L',(S,S),0),)*3+(sh.point(lambda v:int(v*.65)),)),(0,14))
gr=np.zeros((S,S,4),'u1'); u=y[...,None]; gr[...,:3]=np.array([255,152,64.])*(1-u)+np.array([232,92,18.])*u; gr[...,3]=np.asarray(lay); im.alpha_composite(Image.fromarray(gr))
r=Image.new('L',(S*2,S*2),0); q=ImageDraw.Draw(r); C=S; R=int(S*.84); q.ellipse((C-R,C-R,C+R,C+R),outline=255,width=26)
for dx,dy in((1,0),(-1,0),(0,1),(0,-1)): q.line((C+dx*R*.90,C+dy*R*.90,C+dx*(R+66),C+dy*(R+66)),fill=255,width=30)
r=r.resize((S,S),Image.LANCZOS); im.alpha_composite(Image.merge('RGBA',(Image.new('L',(S,S),238),Image.new('L',(S,S),232),Image.new('L',(S,S),214),r.point(lambda v:int(v*.92)))))
im.putalpha(mk); o=__file__.rsplit('/',2)[0]+'/'; im.resize((512,512),Image.LANCZOS).save(o+'icon.png'); im.save(o+'icon.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
