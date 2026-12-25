#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Draws the planets and the Moon of Color (Color 1.5) from what is known of
them: their real shapes, tilts, bands, seas and colours, in the flat style of
the other drawings. Writes tools/planets.json for the stamps
(make_theme_stamps.py) and, coarser, tools/planets-decor.json for the decor of
« L'espace » (place_planets.py):

    python3 tools/make_planets.py REFERENCES tools/planets.json 1
    python3 tools/make_planets.py REFERENCES tools/planets-decor.json 2.2

REFERENCES is a folder with the images named below, downloaded from
images-assets.nasa.gov and science.nasa.gov, and the npm package world-atlas
2.0.2; none of them is kept here, nor in Color.

Each planet is drawn on a disc of radius 100, y downwards, north up unless it
says otherwise; a shape is [path, fill].

What each one follows (see docs/PLANETES.md):
- Mercury: MESSENGER in natural colour, NASA/JHUAPL/CIW, PIA11364;
- Venus: Mariner 10 processed again in 2020, NASA/JPL-Caltech, PIA23791;
- Earth: coastlines of Natural Earth (public domain), seen as DSCOVR/EPIC
  sees Africa and Europe;
- Moon: the near side by LROC, NASA/GSFC/Arizona State University, PIA14011;
- Mars: the hemisphere of Valles Marineris, Viking, NASA/JPL/USGS, PIA00407;
  its colours are those the HRSC team of ESA gives as true, beige to brown;
- Jupiter: Hubble, OPAL, 5 January 2024, NASA/ESA/STScI, A. Simon;
- Saturn: Cassini and Hubble (August 2024); radii of the rings: NASA's fact
  sheet;
- Uranus, Neptune: the colours measured by P. Irwin et al., MNRAS 527 (2024).
"""
import json,math,sys
import numpy as np, cv2, pyclipper
REF=sys.argv[1]
SORTIE=sys.argv[2] if len(sys.argv)>2 else 'tools/planets.json'
# 1 : pour un tampon, qu'on pose en grand ; plus : pour un décor, où la planète est petite.
GROS=float(sys.argv[3]) if len(sys.argv)>3 else 1
E=1000.0
INK='#293d4b'
def poly_ellipse(rx,ry,cx=0,cy=0,rot=0,n=120):
    c,s=math.cos(rot),math.sin(rot);r=[]
    for i in range(n):
        t=2*math.pi*i/n;x,y=rx*math.cos(t),ry*math.sin(t);r.append((cx+x*c-y*s,cy+x*s+y*c))
    return r
def clip(polys,mask,op=pyclipper.CT_INTERSECTION):
    pc=pyclipper.Pyclipper();ok=False
    for p in polys:
        q=[(round(x*E),round(y*E)) for x,y in p]
        try: pc.AddPath(q,pyclipper.PT_SUBJECT,True);ok=True
        except pyclipper.ClipperException: pass
    if not ok: return []
    for p in mask: pc.AddPath([(round(x*E),round(y*E)) for x,y in p],pyclipper.PT_CLIP,True)
    return [[(x/E,y/E) for x,y in p] for p in pc.Execute(op,pyclipper.PFT_NONZERO,pyclipper.PFT_NONZERO)]
def rdp(p,tol):
    a=np.array(p,dtype=np.float32).reshape(-1,1,2);return [(float(x),float(y)) for x,y in cv2.approxPolyDP(a,tol,True).reshape(-1,2)]
def area(p): return abs(sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p))))/2
f=lambda v:(lambda s:'0' if s in('-0','') else s)(f'{v:.1f}'.rstrip('0').rstrip('.'))
def courbe(p):
    """Un contour adouci : chaque sommet arrondi (B-spline quadratique), sauf aux angles vifs du bord."""
    n=len(p);out=[]
    m=[((p[i][0]+p[(i+1)%n][0])/2,(p[i][1]+p[(i+1)%n][1])/2) for i in range(n)]
    out.append(f'M {f(m[-1][0])} {f(m[-1][1])}')
    for i in range(n): out.append(f'Q {f(p[i][0])} {f(p[i][1])} {f(m[i][0])} {f(m[i][1])}')
    return ' '.join(out)+' Z'
def droit(p): return 'M '+' L '.join(f'{f(x)} {f(y)}' for x,y in p)+' Z'
class Planete:
    def __init__(s,rx=100,ry=100): s.rx,s.ry=rx,ry;s.f=[];s.bord=poly_ellipse(rx,ry)
    def fond(s,c): s.f.append([ell(s.rx,s.ry),c])
    def pose(s,polys,c,tol=.35,mini=6,doux=False,masque=True):
        tol*=GROS;mini*=GROS*GROS
        ps=clip(polys,[s.bord]) if masque else polys
        ps=[rdp(p,tol) for p in ps]; ps=[p for p in ps if len(p)>2 and area(p)>=mini]
        if ps: s.f.append([' '.join((courbe if doux else droit)(p) for p in ps),c])
    def bande(s,y0,y1,c,a0=0,a1=0,k0=3,k1=3,ph=0,x0=-1.05,x1=1.05,**o):
        """Entre deux latitudes (fractions du demi-axe polaire), bords ondulés."""
        n=80;xs=[(x0+(x1-x0)*i/n)*s.rx for i in range(n+1)]
        h=[(x,s.ry*(y0+a0*(math.sin(k0*x/s.rx*2+ph)+.5*math.sin(k0*x/s.rx*4.7+ph*2)))) for x in xs]
        b=[(x,s.ry*(y1+a1*(math.sin(k1*x/s.rx*2+ph+1)+.5*math.sin(k1*x/s.rx*5.1+ph)))) for x in xs]
        s.pose([h+b[::-1]],c,**o)
    def ruban(s,pts,c,**o):
        """Une bande qui s'effile : (x, haut, bas) en fractions."""
        q=np.array(pts);xs=np.linspace(q[0,0],q[-1,0],70);h=np.interp(xs,q[:,0],q[:,1]);b=np.interp(xs,q[:,0],q[:,2])
        w=np.minimum(1,np.abs(h-b)/.06)
        h=h+.010*w*np.sin(xs*11)+.006*w*np.sin(xs*23+1);b=b+.010*w*np.sin(xs*9+2)+.006*w*np.sin(xs*21)
        s.pose([[(x*s.rx,y*s.ry) for x,y in zip(xs,h)]+[(x*s.rx,y*s.ry) for x,y in zip(xs[::-1],b[::-1])]],c,**o)
    def ovale(s,x,y,a,b,c,rot=0): s.pose([poly_ellipse(a*s.rx,b*s.ry,x*s.rx,y*s.ry,rot,40)],c,tol=.2,mini=1)
def ell(rx,ry,cx=0,cy=0):
    k=.5522847
    return (f'M {f(cx+rx)} {f(cy)} C {f(cx+rx)} {f(cy+k*ry)} {f(cx+k*rx)} {f(cy+ry)} {f(cx)} {f(cy+ry)} C {f(cx-k*rx)} {f(cy+ry)} {f(cx-rx)} {f(cy+k*ry)} {f(cx-rx)} {f(cy)} '
            f'C {f(cx-rx)} {f(cy-k*ry)} {f(cx-k*rx)} {f(cy-ry)} {f(cx)} {f(cy-ry)} C {f(cx+k*rx)} {f(cy-ry)} {f(cx+rx)} {f(cy-k*ry)} {f(cx+rx)} {f(cy)} Z')
def image(nom,cx,cy,r,n=800):
    """Le disque de l'image, ramené à un carré de n pixels où le rayon vaut n/2."""
    im=cv2.imread(f'{REF}/{nom}');M=np.float32([[n/2/r,0,n/2-cx*n/2/r],[0,n/2/r,n/2-cy*n/2/r]])
    return cv2.warpAffine(im,M,(n,n),flags=cv2.INTER_AREA)
def disque(g,seuil=18):
    m=(g>seuil).astype(np.uint8);ys,xs=np.where(m);return (xs.min()+xs.max())/2,(ys.min()+ys.max())/2,((xs.max()-xs.min())+(ys.max()-ys.min()))/4
def zones(m,mini,flou=0,n=800):
    """Les contours d'un masque, dans le repère du disque de rayon 100."""
    if flou: m=(cv2.GaussianBlur(m.astype(np.float32),(0,0),flou)>.5)
    cs,_=cv2.findContours(m.astype(np.uint8),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE)
    out=[]
    for c in cs:
        p=[((x+.5)/n*200-100,(y+.5)/n*200-100) for x,y in c.reshape(-1,2)]
        if len(p)>2 and area(p)>=mini: out.append(p if True else p)
    return out
def plat(g,n=800,s=90):
    """Sans l'ombre du bord : chaque point comparé à ce qui l'entoure à la même distance du centre."""
    y,x=np.mgrid[0:n,0:n];r=np.hypot(x-n/2,y-n/2)/(n/2);d=r<.985;g=g.astype(np.float32)
    k=np.clip((r*40).astype(int),0,39);moy=np.array([np.median(g[(k==i)&d]) if ((k==i)&d).any() else 1 for i in range(40)])
    return g/np.maximum(np.interp(r*40-.5,range(40),moy),8),d
def local(g,sig,n=800):
    """Sans l'éclairage : chaque point comparé à la moyenne large de ses voisins du disque."""
    y,x=np.mgrid[0:n,0:n];d=(np.hypot(x-n/2,y-n/2)<n/2*.985).astype(np.float32);g=g.astype(np.float32)
    return g/np.maximum(cv2.GaussianBlur(g*d,(0,0),sig)/np.maximum(cv2.GaussianBlur(d,(0,0),sig),1e-3),6),d>0
P={}
# --- Mercure --------------------------------------------------------------
g=cv2.imread(f'{REF}/merc3.jpg',0);h,w=g.shape
sub=g[h//2:,w//2:];ys,xs=np.where(sub>40);cy=(ys.min()+ys.max())/2+h//2;rr=(ys.max()-ys.min())/2;cx=xs.max()-rr+w//2
im=cv2.cvtColor(image('merc3.jpg',cx,cy,rr),cv2.COLOR_BGR2GRAY);t,d=local(cv2.GaussianBlur(im,(0,0),7),90)
px=lambda x,y:((x-400)/4,(y-400)/4)
def rayon(o,p,e,c):
    """Un rayon clair, de sa source vers son bout, effilé (en points de l'image)."""
    (x0,y0),(x1,y1)=px(*o),px(*p);u=(x1-x0,y1-y0);h_=math.hypot(*u);n_=(-u[1]/h_*e,u[0]/h_*e);m.pose([[(x0+n_[0],y0+n_[1]),(x1,y1),(x0-n_[0],y0-n_[1])]],c,tol=.05,mini=.5)
def rayonne(x,y,r,e=.8,n=9,ph=0,c='#cfc9c0'):
    for i in range(n):
        a_=2*math.pi*i/n+ph;l_=r*(1 if i%2 else .62);rayon((x,y),(x+l_*math.cos(a_),y+l_*math.sin(a_)),e,c)
m=Planete();m.fond('#a19a91')
m.pose(zones((t<.955)&d,60,9),'#928b82',tol=.8,mini=60,doux=True)
m.pose(zones((t>1.07)&d,50,7),'#b3aca3',tol=.8,mini=40,doux=True)
for p in [(345,185),(300,250),(455,400),(420,300),(628,330),(705,300),(760,200)]: rayon((590,50),p,1.1,'#c3bdb4')
rayonne(425,480,95,1.6,11,.2);rayonne(650,628,120,1.9,11,.5);rayonne(752,470,70,1.6,9,.1);rayonne(625,245,42,1,8,.3);rayonne(735,315,40,1.1,8)
for x,y,r in [(425,480,3.4),(650,628,3.8),(752,470,3.2),(625,245,1.8),(735,315,2.2),(590,50,2.6)]:
    a_,b_=px(x,y);m.ovale(a_/100,b_/100,r/100,r/100,'#f1ede6')
for x,y,r in [(165,215,5.4),(305,290,2.4),(360,345,3),(150,335,3.2),(235,425,3.4),(160,540,6),(270,560,2.8),(215,640,4),(330,700,3.2),(480,720,3.6),(540,560,2.6),(250,130,3.4),(420,90,2.6),(520,330,2.2),(110,430,3.6),(400,610,2.4)]:
    a_,b_=px(x,y);m.ovale(a_/100,b_/100,r/100,r/100,'#7f786f');m.ovale((a_+.5)/100,(b_+.7)/100,r*.74/100,r*.74/100,'#aaa39a')
P['mercure']=m
# --- Vénus ----------------------------------------------------------------
im=cv2.imread(f'{REF}/venus.jpg');H,W=im.shape[:2];r_=im[:,int(W*.53):];gg=cv2.cvtColor(r_,cv2.COLOR_BGR2GRAY);cx,cy,rr=disque(gg,30);
M=np.float32([[400/rr,0,400-cx*400/rr],[0,400/rr,400-cy*400/rr]]);v=cv2.warpAffine(r_,M,(800,800),flags=cv2.INTER_CUBIC);v=cv2.GaussianBlur(v,(0,0),7).astype(np.float32)
jaune=v[:,:,2]/np.maximum(v[:,:,0],1);t,d=local(cv2.cvtColor(v.astype(np.uint8),cv2.COLOR_BGR2GRAY),75);j,_=local(jaune*100,110)
m=Planete();m.fond('#f2e7cf')
m.pose(zones((t<.975)&d,20,4),'#ead9b6',tol=.6,mini=20,doux=True)
m.pose(zones((j>1.045)&d,20,4),'#e6d0a4',tol=.6,mini=20,doux=True)
m.pose(zones((t>1.03)&d,16,4),'#fbf6e9',tol=.6,mini=16,doux=True)
P['venus']=m
# --- La Lune --------------------------------------------------------------
g=cv2.imread(f'{REF}/PIA14011.jpg',0);cx,cy,rr=disque(cv2.GaussianBlur(g,(0,0),4),45);im=cv2.cvtColor(image('PIA14011.jpg',cx,cy,rr),cv2.COLOR_BGR2GRAY)
b=cv2.GaussianBlur(im,(0,0),7).astype(np.float32);y,x=np.mgrid[0:800,0:800];d=np.hypot(x-400,y-400)<392
m=Planete();m.fond('#d8d4cb');s=np.percentile(b[d],40);s2=np.percentile(b[d],17)
m.pose(zones((b<s)&d&(y<640),40,5),'#aca8a1',tol=.7,mini=40,doux=True)
m.pose(zones((b<s2)&d&(y<640),30,5),'#918e89',tol=.7,mini=30,doux=True)
def lune(lat,lon): a,o=math.radians(lat),math.radians(lon);return math.cos(a)*math.sin(o),-math.sin(a)
tx,ty=lune(-43.3,-11.2)
for ang,l in [(-62,.62),(-25,.5),(8,.36),(-100,.42),(-140,.3),(60,.28),(125,.3),(180,.34)]:
    a=math.radians(ang);ux,uy=math.cos(a),math.sin(a);p=[(100*(tx+ux*.05-uy*.014),100*(ty+uy*.05+ux*.014)),(100*(tx+ux*l),100*(ty+uy*l)),(100*(tx+ux*.05+uy*.014),100*(ty+uy*.05-ux*.014))]
    m.pose([p],'#e9e6de',tol=.1,mini=1)
m.ovale(tx,ty,.05,.042,'#f3f1ea');m.ovale(tx,ty,.022,.018,'#b9b5ad')
for lat,lon,r in [(9.6,-20.1,.036),(8.1,-38,.022),(23.7,-47.4,.024),(-8.9,61,.024),(16.1,46.8,.018)]:
    x_,y_=lune(lat,lon);m.ovale(x_,y_,r*max(.4,math.cos(math.radians(lon))),r,'#efece5')
for lat,lon,r in [(-58.4,-14.4,.07),(51.6,-9.4,.032),(-9.3,-1.9,.05),(-70,4,.05),(-29,-5,.03),(-46,25,.045),(-41.5,14,.036),(-30,30,.04)]:
    x_,y_=lune(lat,lon);k=max(.35,math.cos(math.radians(lon)));q=max(.4,math.cos(math.radians(lat)));m.ovale(x_,y_,r*k,r*q,'#beb9b0');m.ovale(x_+.006,y_+.008,r*k*.72,r*q*.72,'#cfcbc2')
P['lune']=m
# --- Mars -----------------------------------------------------------------
g=cv2.imread(f'{REF}/PIA00407.jpg',0);cx,cy,rr=disque(cv2.GaussianBlur(g,(0,0),3),30);im=image('PIA00407.jpg',cx,cy,rr);l=cv2.cvtColor(im,cv2.COLOR_BGR2GRAY)
b=cv2.GaussianBlur(l,(0,0),6);t,d=plat(b);y,x=np.mgrid[0:800,0:800];bleu=cv2.GaussianBlur(im[:,:,0],(0,0),2.5)
m=Planete();m.fond('#cf8f62')
m.pose(zones((t>1.06)&d,60,8),'#dda679',tol=.8,mini=60,doux=True)
m.pose(zones((t<.9)&d,30,5),'#b07251',tol=.7,mini=30,doux=True)
m.pose(zones((t<.77)&d,20,4),'#875845',tol=.7,mini=20,doux=True)
def fente(pts,c):
    g_,d_=[],[]
    for i,(x_,y_,e) in enumerate(pts):
        A,B_=pts[max(0,i-1)],pts[min(len(pts)-1,i+1)];u=(B_[0]-A[0],B_[1]-A[1]);h_=math.hypot(*u);n_=(-u[1]/h_*e/2,u[0]/h_*e/2);g_.append(((x_+n_[0]-400)/4,(y_+n_[1]-400)/4));d_.append(((x_-n_[0]-400)/4,(y_-n_[1]-400)/4))
    m.pose([g_+d_[::-1]],c,tol=.1,mini=1,doux=True)
# Valles Marineris : quatre mille kilomètres, du labyrinthe de la Nuit à l'est.
fente([(100,536,8),(140,544,16),(175,552,14),(215,568,13),(260,580,17),(305,592,24),(350,606,20),(400,622,18),(440,630,14),(480,614,22),(520,598,16),(550,590,6)],'#6b4034')
fente([(285,566,4),(320,574,11),(360,584,12),(385,594,4)],'#6b4034');fente([(155,580,3),(200,592,8),(250,604,4)],'#7d4d3b')
# Les grands volcans, à l'ouest.
for x,y,a_,b_ in [(38,312,2.6,6.4),(125,420,3.4,3.8),(82,478,2.8,3.8),(56,526,2.2,3.6)]:
    m.ovale((x-400)/400,(y-400)/400,a_/100,b_/100,'#b67c58');m.ovale((x-398)/400,(y-400)/400,a_*.42/100,b_*.42/100,'#8d5d47')
m.pose(zones((bleu>95)&d&(y<120),6,2),'#f8f3ec',tol=.5,mini=5,doux=True)
P['mars']=m
# --- La Terre -------------------------------------------------------------
tj=json.load(open(f'{REF}/package/land-110m.json'));sc,tr_=tj['transform']['scale'],tj['transform']['translate'];arcs=[]
for a in tj['arcs']:
    X=Y=0;q=[]
    for dx,dy in a: X+=dx;Y+=dy;q.append((X*sc[0]+tr_[0],Y*sc[1]+tr_[1]))
    arcs.append(q)
def anneau(ids):
    r=[]
    for i in ids: q=arcs[i] if i>=0 else arcs[~i][::-1];r+=q if not r else q[1:]
    return r
terres=[]
for ge in tj['objects']['land']['geometries']:
    for po in (ge['arcs'] if ge['type']=='MultiPolygon' else [ge['arcs']]): terres.append(anneau(po[0]))
L0,F0=math.radians(17),math.radians(14)
def proj(lon,lat):
    l_,p_=math.radians(lon)-L0,math.radians(lat);c=math.sin(F0)*math.sin(p_)+math.cos(F0)*math.cos(p_)*math.cos(l_)
    x_=math.cos(p_)*math.sin(l_);y_=math.cos(F0)*math.sin(p_)-math.sin(F0)*math.cos(p_)*math.cos(l_)
    if c<0: k=math.hypot(x_,y_) or 1;x_,y_=x_/k*1.02,y_/k*1.02
    return 100*x_,-100*y_,c>=0
def sphere(ring):
    d_=[]
    for i in range(len(ring)):
        (a,b_),(c_,e)=ring[i-1],ring[i]
        if abs(c_-a)>180: continue
        n=max(1,int(max(abs(c_-a),abs(e-b_))/4))
        for k in range(1,n+1): d_.append((a+(c_-a)*k/n,b_+(e-b_)*k/n))
    q=[proj(*z) for z in d_]
    return [z[:2] for z in q] if any(z[2] for z in q) else None
def monde(rings): return [q for q in (sphere(r) for r in rings) if q]
terre=monde(terres)
m=Planete();m.fond('#2f75b8')
m.pose(terre,'#7fa65a',tol=.5,mini=1.5)
def sur_terre(ring,c,**o):
    q=monde([ring]);m.pose(clip(q,terre),c,**o)
sur_terre([(-18,31),(-10,36),(0,34),(11,33),(20,31),(32,31),(35,33),(40,37),(48,37),(56,38),(63,40),(68,43),(76,42),(74,36),(68,31),(66,25),(60,22),(56,15),(45,10),(38,13),(34,15),(24,14),(10,14),(0,15),(-10,16),(-18,16)],'#dcbb7e',tol=.6,mini=4)
DX=dict(doux=True)
sur_terre([(-9,28),(0,29),(12,28),(24,29),(31,27),(30,20),(20,18),(8,19),(-6,20)],'#e8cd96',tol=1.2,mini=4,doux=True)
sur_terre([(42,29),(50,28),(55,22),(52,17),(45,17),(41,22)],'#e8cd96',tol=1.2,mini=4,doux=True)
sur_terre([(-16,10),(-8,8),(3,7),(9,6),(16,4),(27,4),(31,0),(29,-6),(20,-8),(12,-6),(8,3),(-4,4),(-14,7)],'#4a8347',tol=.5,mini=4)
sur_terre([(43,-13),(50,-13),(51,-20),(47,-26),(43,-24)],'#a9955c',tol=.5,mini=1)
sur_terre([(12,-15),(18,-18),(24,-19),(27,-25),(24,-30),(18,-33),(14,-27)],'#c9a669',tol=.5,mini=3)
sur_terre([(4,57),(10,63),(22,69),(45,69),(70,69),(100,70),(100,58),(80,56),(62,57),(45,58),(30,58),(18,56)],'#5f9153',tol=.5,mini=4)
glace=[r for r in terres if sum(p[1] for p in r)/len(r)<-62 or (sum(p[1] for p in r)/len(r)>68 and -75<sum(p[0] for p in r)/len(r)<-10)]
m.pose(monde(glace),'#f4f8fb',tol=.5,mini=2)
m.pose(monde([[(l_,-79) for l_ in range(-180,180,6)]]),'#f4f8fb',tol=.6)
def nuage(pts,e):
    """Un ruban de nuages le long de quelques points, plus fin aux bouts."""
    q=[]
    for i in range(len(pts)-1):
        for k in range(6):
            t_=k/6;q.append((pts[i][0]+(pts[i+1][0]-pts[i][0])*t_,pts[i][1]+(pts[i+1][1]-pts[i][1])*t_))
    q.append(pts[-1]);n=len(q);g_,d_=[],[]
    for i,(a,b_) in enumerate(q):
        l_=e*math.sin(math.pi*(i+.6)/(n+.2))**.6*(1+.28*math.sin(i*1.9));u=(q[min(n-1,i+1)][0]-q[max(0,i-1)][0],q[min(n-1,i+1)][1]-q[max(0,i-1)][1]);h_=math.hypot(*u) or 1
        g_.append((a-u[1]/h_*l_,b_+u[0]/h_*l_));d_.append((a+u[1]/h_*l_,b_-u[0]/h_*l_))
    return g_+d_[::-1]
for pts,e in [([(-62,38),(-48,47),(-34,55),(-20,58),(-12,52),(-18,46),(-26,47)],3.2),([(-60,50),(-45,58),(-28,64)],2.4),([(-38,6),(-24,4),(-12,3)],2.2),
              ([(-6,6),(6,9),(18,7),(28,9)],1.8),([(10,-2),(20,-1),(27,-5)],1.8),([(62,2),(74,5),(86,3)],2.6),([(58,-14),(70,-19),(82,-17)],2.2),
              ([(-45,-42),(-28,-36),(-12,-42),(-2,-50),(-8,-56),(-18,-53)],3.0),([(2,-60),(20,-55),(36,-46),(52,-42)],3.0),([(60,-60),(72,-52),(84,-44),(80,-38)],2.8),([(-40,-22),(-28,-18),(-16,-21)],1.8),([(38,-60),(52,-57),(66,-62)],2)]:
    m.pose([z for z in [sphere(nuage(pts,e))] if z],'#fbfdfe',tol=.5,mini=3,doux=True)
P['terre']=m
# --- Jupiter (aplatissement 0,935) ---------------------------------------
m=Planete(100,93.5);m.fond('#efe6d2')
m.bande(-1.1,-.8,'#a5937a');m.bande(-.8,-.6,'#b9a688',0,.012,k1=4)
m.bande(-.6,-.555,'#cdb898',.01,.008,4,5);m.bande(-.56,-.51,'#b88a63',.008,.01,5,4)
m.bande(-.51,-.43,'#dccfb6',.006,.004);m.bande(-.43,-.3,'#f6f2ea')
m.bande(-.31,-.235,'#e6cfae',.006,.014,4,4)
m.bande(-.25,-.085,'#c4824f',.016,.024,3,4);m.bande(-.205,-.15,'#ab6539',.018,.014,4,3,1.3,-.95,.96)
for x_ in (-.36,.12,.52): m.pose([poly_ellipse(9,2.6,x_*100,-14.5,.25,24)],'#f3e0c4',tol=.2,mini=1)
m.bande(-.075,-.05,'#b9c0bd',.012,.01,4,4,.5,-.62,.72)
m.bande(.115,.14,'#d8d5c4',.004,.004);m.bande(.185,.255,'#cfb390',.01,.01,4,5)
m.ruban([(-.36,.285,.29),(-.28,.255,.32),(-.16,.25,.385),(0,.25,.385),(.5,.25,.365),(1.05,.25,.36)],'#bd744c',doux=True,tol=.5)
m.ruban([(-.27,.295,.3),(-.12,.29,.345),(.3,.3,.345),(1.05,.285,.33)],'#a25a38',doux=True,tol=.5)
m.ruban([(-1.05,.25,.36),(-.8,.25,.4),(-.62,.26,.42),(-.52,.27,.34),(-.4,.262,.275)],'#d9bf9b',doux=True,tol=.5)
m.ruban([(-1.05,.3,.33),(-.75,.31,.36),(-.6,.32,.335)],'#c5a27b',doux=True,tol=.5)
m.bande(.5,.56,'#bd9f7c',.012,.012,4,4,.4,-1.05,.25);m.bande(.56,.66,'#d9ccb4',.006,.006)
m.bande(.66,.72,'#c6b496',.006,.008);m.bande(.74,.79,'#d3c5ab');m.bande(.79,1.1,'#a89176')
m.ovale(-.33,.41,.2,.125,'#f7f0e2');m.ovale(-.33,.415,.125,.08,'#d8793f');m.ovale(-.33,.415,.08,.048,'#c45f2c')
m.ovale(.335,.575,.062,.044,'#f5efdf');m.ovale(.335,.575,.04,.026,'#e2c98d')
for x_ in (-.5,.17,.61): m.ovale(x_,.675,.032,.022,'#fbf8f0')
P['jupiter']=m
# --- Saturne (aplatissement 0,902) ----------------------------------------
B=math.radians(20);sb=math.sin(B);pol=math.sqrt((.902*math.cos(B))**2+sb**2)
m=Planete(100,100*pol);m.fond('#efd9a4')
# Le pôle nord penche vers nous : les latitudes sont des arcs d'ellipse.
def parallele(lat,n=60):
    a=math.radians(lat);r=100*math.cos(a);z=90.2*math.sin(a);return [(r*math.cos(t),-(z*math.cos(B)-r*math.sin(t)*sb)) for t in [math.pi*i/n for i in range(n+1)]]
def bs(l0,l1,c):
    h=parallele(l1);b_=parallele(l0);m.pose([h+b_[::-1]],c,tol=.3)
def cap(l0,c): 
    a=math.radians(l0);r=100*math.cos(a);z=90.2*math.sin(a);m.pose([poly_ellipse(r,r*sb,0,-z*math.cos(B),0,60)],c,tol=.3)
bs(-60,-34,'#d9bd83');bs(-34,-22,'#e9cf97');bs(-10,8,'#f8e9bf');bs(8,16,'#e6c78c');bs(16,24,'#d8b275');bs(24,33,'#ead19a');bs(33,42,'#dcbf86');bs(42,52,'#e6cd97');cap(52,'#cdb27d');cap(64,'#c0a97c');cap(72,'#b0a183')
a=math.radians(78);hexa=[(100*math.cos(a)*math.cos(t),-(90.2*math.sin(a)*math.cos(B)-100*math.cos(a)*math.sin(t)*sb)) for t in [math.pi/3*i+.3 for i in range(6)]]
m.pose([hexa],'#8f8a78',tol=.05,mini=1)
globe=m.f;K=60268
def demi(a,s_,retour=False):
    """Une moitié d'ellipse d'anneau, en deux courbes, d'un bout à l'autre."""
    k=.5522847;b_=s_*a*sb;d_=-1 if retour else 1
    return f'C {f(d_*a)} {f(k*b_)} {f(d_*k*a)} {f(b_)} 0 {f(b_)} C {f(-d_*k*a)} {f(b_)} {f(-d_*a)} {f(k*b_)} {f(-d_*a)} 0'
def anneau_(r0,r1,c,moitie):
    a0,a1=100*r0/K,100*r1/K;s_=1 if moitie=='devant' else -1
    return [f'M {f(a1)} 0 {demi(a1,s_)} L {f(-a0)} 0 {demi(a0,s_,True)} Z',c]
ANN=[(74500,92000,'#8f8168'),(92000,99000,'#c2ac84'),(99000,104500,'#dcc79c'),(104500,117580,'#ecdcb6'),(117580,122170,'#3b4046'),(122170,133400,'#cdbb96'),(133400,134000,'#4b4d4e'),(134000,136775,'#bcab89')]
def anneau_entier(r0,r1,c):
    # Derrière le globe, l'anneau entier ; devant, sa moitié proche, par-dessus : aucune couture.
    a0,a1=100*r0/K,100*r1/K;return [f'M {f(a1)} 0 {demi(a1,1)} {demi(a1,-1,True)} Z M {f(a0)} 0 {demi(a0,-1)} {demi(a0,1,True)} Z',c]
arr=[anneau_entier(*z) for z in ANN];dev=[anneau_(*z,'devant') for z in ANN]
bo=100*136775/K;bi=100*74500/K
def arc(r,s_): return f'M {f(r)} 0 {demi(r,s_)}'
# L'ombre des anneaux sur le globe, un trait fin juste au-dessus d'eux.
omb=[(104*math.cos(t),104*sb*math.sin(t)-4.5) for t in [math.pi*i/40 for i in range(41)]];omb=omb+[(x,y+3) for x,y in omb[::-1]]
m.pose([omb],'#8c7650',tol=.3)
P['saturne']={'derriere':arr,'globe':globe,'devant':dev,'traits_derriere':[ell(bo,bo*sb),ell(bi,bi*sb)],'traits_devant':[arc(bo,1),arc(bi,1)],'r':[100,100*pol],'penche':-12}
# --- Uranus, couché sur son orbite : le pôle nord, voilé de brume, vers le Soleil
m=Planete(100,98);m.fond('#bde4e5')
for r,c,dx in [(82,'#cbeae8',22),(62,'#d8f0eb',34),(40,'#e4f5ef',44)]: m.pose([poly_ellipse(r*.86,r,dx,-6,.14)],c,tol=.3)
P['uranus']=m
# --- Neptune ---------------------------------------------------------------
m=Planete(100,98.3);m.fond('#a9d2de')
m.bande(-1.1,-.66,'#9cc6d5',0,.01);m.bande(-.3,-.12,'#b5dae4',.01,.012);m.bande(.42,.6,'#9fcad8',.008,.012);m.bande(.78,1.1,'#94bfcf',.01,0)
m.ovale(-.28,.24,.17,.075,'#86b2c6',.08)
for p_,e in [([(-52,33),(-36,36),(-18,34),(-8,30)],1.7),([(16,-32),(34,-35),(52,-32)],1.5),([(24,14),(40,11),(56,14)],1.2),([(-20,58),(-4,61),(14,59)],1.2)]: m.pose([nuage(p_,e)],'#f4fbfd',tol=.25,mini=1)
P['neptune']=m
out={}
for k,v in P.items():
    if isinstance(v,Planete): out[k]={'r':[v.rx,v.ry],'formes':v.f}
    else: out[k]=v
json.dump(out,open(SORTIE,'w'),ensure_ascii=False,separators=(',',':'))
for k,v in out.items(): print(k,len(json.dumps(v)))
