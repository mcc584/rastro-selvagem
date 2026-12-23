"""Materiais cozidos: aço, madeira, polímero, borracha, latão, couro, tecido, tinta."""
import os, numpy as np, coat
from PIL import Image, ImageDraw, ImageFont
S=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); V=lambda *a:np.array(a,float); mix=lambda a,b,t:np.asarray(a)*(1-np.asarray(t)[:,None])+np.asarray(b)*np.asarray(t)[:,None]; F=coat.fbm; full=lambda P,v:np.full(len(P),v,float); tri=lambda x:np.abs((x%1)*2-1)
def wear(ed,P,k=.6,s=170): return S(.80,.50,ed)*S(.36,.66,F(P,s,41,3))*k
def aco_azul(P,N,ao,ed,p):
    n=F(P,45,3,4); f=coat.noise(P*V(1,1,.03),2600,5); C=mix((.030,.033,.042),(.062,.064,.072),n); w=wear(ed,P,.75); C=mix(C,(.40,.39,.37),w); C*=(.55+.45*ao)[:,None]; return C,np.clip(.27+.16*n+.05*f-.05*w,.15,1),full(P,1.),f*2.0e-6
def inox(P,N,ao,ed,p):
    n=F(P,60,7,3); r=coat.noise(P*V(.05,.05,1),1700,9); C=mix((.44,.43,.42),(.56,.55,.53),n)*(.35+.65*ao)[:,None]; return C,np.clip(.25+.12*n+.08*r,.12,1),full(P,1.),r*2.5e-6
def preto(P,N,ao,ed,p):
    n=F(P,900,3,2); w=wear(ed,P,.45,240); C=mix((.020,.020,.021),(.030,.030,.031),n); C=mix(C,(.28,.28,.28),w); return C*(.6+.4*ao)[:,None],np.clip(.50+.12*n,0,1),full(P,.35)+w*.5,n*6e-6
def polimero(P,N,ao,ed,p):
    n=F(P,1100,3,2); m=F(P,40,8,3); C=mix((.018,.019,.018),(.030,.031,.029),m)*(.55+.45*ao)[:,None]; return C,np.clip(.62+.15*n,0,1),full(P,0.),n*4.5e-5
def verde(P,N,ao,ed,p):
    n=F(P,1100,3,2); m=F(P,40,8,3); C=mix((.040,.047,.026),(.060,.068,.040),m)*(.55+.45*ao)[:,None]; return C,np.clip(.64+.14*n,0,1),full(P,0.),n*4.5e-5
def borracha(P,N,ao,ed,p):
    n=F(P,700,3,3); return mix((.012,.012,.012),(.026,.025,.024),n)*(.6+.4*ao)[:,None],np.clip(.82+.1*n,0,1),full(P,0.),n*3e-5
def latao(P,N,ao,ed,p): n=F(P,90,3,3); return mix((.62,.42,.15),(.78,.56,.24),n)*(.5+.5*ao)[:,None],.22+.16*n,full(P,1.),n*0
def cobre(P,N,ao,ed,p): n=F(P,90,3,3); return mix((.55,.25,.13),(.68,.34,.19),n)*(.5+.5*ao)[:,None],.26+.12*n,full(P,1.),n*0
def ouro(P,N,ao,ed,p): n=F(P,90,3,3); return mix((.80,.55,.20),(.92,.68,.28),n)*(.5+.5*ao)[:,None],.20+.1*n,full(P,1.),n*0
def plastico(c,r=.5): return lambda P,N,ao,ed,p:(np.tile(V(*c),(len(P),1))*(.5+.5*ao)[:,None]*(.9+.2*F(P,120,4,3))[:,None],r+.1*F(P,300,2,2),full(P,0.),F(P,900,3,2)*1e-5)
def couro(P,N,ao,ed,p):
    n=F(P,650,3,4); m=F(P,50,8,3); C=mix((.060,.026,.011),(.150,.070,.030),m*.7+n*.3); C=mix(C,(.26,.14,.07),wear(ed,P,.6,90)); return C*(.5+.5*ao)[:,None],np.clip(.48+.22*n,0,1),full(P,0.),n*9e-5
def nylon(c): return lambda P,N,ao,ed,p:(np.tile(V(*c),(len(P),1))*(.55+.45*tri(P[:,2]*420)*tri(P[:,0]*700+.5*np.floor(P[:,2]*420)))[:,None]*(.5+.5*ao)[:,None],full(P,.85),full(P,0.),tri(P[:,2]*420)*9e-5)
def lixa(P,a,pitch,h):
    """recartilho em losango; a=(eixo u, eixo v)"""
    u,v=a; return np.maximum(tri(u/pitch+v/pitch*.62),tri(u/pitch-v/pitch*.62))*0+np.minimum(tri(u/pitch+v/pitch*.62),tri(u/pitch-v/pitch*.62))*h
def madeira(c0=(.050,.020,.008),c1=(.225,.105,.042),seed=3,verniz=.34,recartilho=(),ponta=None,anel=.0070):
    def f(P,N,ao,ed,p):
        w=F(P*V(1,1,.16),24,seed,4); w2=F(P*V(1,1,.10),9,seed+7,3); r=np.hypot(P[:,0]*.9+.045+(w-.5)*.030,P[:,1]+.105+(w2-.5)*.070+P[:,2]*.05); g=np.sin(r/anel*6.283+w*5)*.5+.5; g=g**1.6; po=coat.noise(P*V(1,1,.030),1500,seed+3); po2=coat.noise(P*V(1,1,.05),700,seed+4); fig=F(P*V(.6,.6,1),30,seed+11,3)
        t=np.clip(.62-.50*g+.35*(w2-.5)+.25*(fig-.5),0,1); C=mix(c0,c1,t); C*=(1-.42*S(.66,.86,po)-.16*S(.55,.8,po2))[:,None]; hh=-S(.68,.86,po)*2.2e-5; ro=verniz+.12*w+.10*S(.66,.86,po)
        for z0,z1,ymin,ymax,nx in recartilho:
            m=S(z0,z0+.0015,P[:,2])*S(z1,z1-.0015,P[:,2])*S(ymin,ymin+.0015,P[:,1])*S(ymax,ymax-.0015,P[:,1])*S(nx,nx+.06,np.abs(N[:,0])); l=lixa(P,(P[:,2],P[:,1]*1.25+np.abs(P[:,0])*.6),.00185,1.); hh=hh*(1-m)+m*l*3.6e-4; C=C*(1-m[:,None]*.45*(1-l[:,None]*1.5).clip(0,1)); ro=ro*(1-m)+m*.58; b=(m>.02)&(m<.98); C[b]*=.5
        if ponta is not None: k=S(ponta+.0006,ponta-.0006,P[:,2]); C=mix(C,mix((.010,.008,.007),(.022,.017,.013),w),k); ro=ro*(1-k)+.28*k
        w_=wear(ed,P,.35,120); C=mix(C,np.array(c1)*1.5,w_); return C*(.38+.62*ao)[:,None],np.clip(ro,.15,1),full(P,0.),hh
    return f
def estrias(base,eixo,pitch,h,zona=None):
    """acrescenta ranhuras ao material"""
    def f(P,N,ao,ed,p):
        C,R,M,H=base(P,N,ao,ed,p); u=P[:,eixo] if isinstance(eixo,int) else eixo(P); t=tri(u/pitch); m=np.ones(len(P)) if zona is None else zona(P,N); H=H+S(.25,.55,t)*h*m; C=C*(1-m*(1-S(.1,.6,t))*.45)[:,None]; return C,R,M,H
    return f
_ft=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/fonts/BarlowCondensed-SemiBold.ttf')
def texto(base,txt,z0,y0,alt,lado=-1,prof=1.2e-4,cor=None,vira=False):
    """grava um texto na lateral (lado -1 = esquerda, lido da frente para trás)"""
    fo=ImageFont.truetype(_ft,96); b=fo.getbbox(txt); im=Image.new('L',(b[2]-b[0]+8,b[3]-b[1]+8)); ImageDraw.Draw(im).text((4-b[0],4-b[1]),txt,255,font=fo); a=np.array(im)/255.; asp=a.shape[1]/a.shape[0]
    def f(P,N,ao,ed,p):
        C,R,M,H=base(P,N,ao,ed,p); u=(P[:,2]-z0)/(alt*asp)*(1 if lado<0 else -1); v=(y0+alt/2-P[:,1])/alt; k=(u>0)&(u<1)&(v>0)&(v<1)&(np.sign(P[:,0])==lado)&(np.abs(N[:,0])>.25); t=np.zeros(len(P)); t[k]=a[(v[k]*(a.shape[0]-1)).astype(int),(u[k]*(a.shape[1]-1)).astype(int)]; H=H-t*prof; C=mix(C,cor if cor is not None else np.array([.16,.155,.15]),t*.75); return C,R*(1-t*.2),M,H
    return f
