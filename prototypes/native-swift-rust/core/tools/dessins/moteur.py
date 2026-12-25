# SPDX-License-Identifier: MIT
"""Le moteur des dessins réalistes de Color 1.5 : formes, découpes, plumes, poils,
ombres et trait d'encre, sur la grille de 100 unités des tampons. Les contours
d'animaux viennent de contours.json : des silhouettes libres (PhyloPic, CC0),
avec leur auteur et leur page. Demande opencv-python-headless, numpy, scipy,
pyclipper et cairocffi.

Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml)."""
import json,math,pathlib
import cairocffi as cairo,cv2,numpy as np,pyclipper
E_=1000.0
CONTOURS=json.loads((pathlib.Path(__file__).resolve().parent/'contours.json').read_text())
COULEUR,SOMBRE,CLAIRE='#d75e56','#96413c','#efbebb' # la couleur que l'enfant choisit, son ombre, sa teinte claire
def masque(nom):
    """L'image d'une silhouette libre de contours.json (PhyloPic, CC0)."""
    s=CONTOURS[nom];a=np.zeros((s['taille'][1],s['taille'][0]),np.uint8)
    cv2.fillPoly(a,[np.array(p,np.int32).reshape(-1,1,2) for p in s['contours']],255);return a
def silhouette(nom,flip=False,tol=.12,mini=.6,trous=True,lisse=1.2,marge=4):
    """Contours dans un carré de 100, le plus grand côté valant 100-2*marge."""
    a=masque(nom); a=a[:,::-1] if flip else a
    a=cv2.copyMakeBorder(a,20,20,20,20,cv2.BORDER_CONSTANT,value=0)
    a=cv2.GaussianBlur(a.astype(np.float32),(0,0),lisse*max(a.shape)/700)>127
    ys,xs=np.where(a);x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1;z=(100-2*marge)/max(x1-x0,y1-y0);ox=(100-(x1-x0)*z)/2;oy=(100-(y1-y0)*z)/2
    cs,h=cv2.findContours(a.astype(np.uint8),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE);r=[]
    for c,hh in zip(cs,h[0]):
        if hh[3]>=0 and not trous: continue
        p=[((x+.5-x0)*z+ox,(y+.5-y0)*z+oy) for x,y in c.reshape(-1,2)]
        if len(p)<3 or aire(p)<mini: continue
        p=rdp(p,tol)
        if len(p)>2: r.append(p)
    return r
def aire(p): return abs(sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p))))/2
def rdp(p,t): return [(float(x),float(y)) for x,y in cv2.approxPolyDP(np.array(p,dtype=np.float32).reshape(-1,1,2),t,True).reshape(-1,2)]
def I(ps): return [[(round(x*E_),round(y*E_)) for x,y in p] for p in ps]
def O(ps): return [[(x/E_,y/E_) for x,y in p] for p in ps]
def bool_(a,b,op):
    pc=pyclipper.Pyclipper();ok=False
    for p in I(a):
        try: pc.AddPath(p,pyclipper.PT_SUBJECT,True);ok=True
        except pyclipper.ClipperException: pass
    if not ok: return []
    for p in I(b):
        try: pc.AddPath(p,pyclipper.PT_CLIP,True)
        except pyclipper.ClipperException: pass
    return O(pc.Execute(op,pyclipper.PFT_NONZERO,pyclipper.PFT_NONZERO))
inter=lambda a,b:bool_(a,b,pyclipper.CT_INTERSECTION)
moins=lambda a,b:bool_(a,b,pyclipper.CT_DIFFERENCE)
plus=lambda a,b:bool_(a,b,pyclipper.CT_UNION)
def ell(x,y,rx,ry=None,rot=0,n=36):
    ry=ry or rx;c,s=math.cos(math.radians(rot)),math.sin(math.radians(rot));return [(x+rx*math.cos(t)*c-ry*math.sin(t)*s,y+rx*math.cos(t)*s+ry*math.sin(t)*c) for t in [2*math.pi*i/n for i in range(n)]]
def spline(pts,k=8,ferme=False):
    """Catmull-Rom par les points."""
    p=list(pts);n=len(p);r=[];rng=range(n if ferme else n-1)
    g=lambda i:p[i%n] if ferme else p[max(0,min(n-1,i))]
    for i in rng:
        a,b,c,d=g(i-1),g(i),g(i+1),g(i+2)
        for j in range(k):
            t=j/k;t2,t3=t*t,t*t*t
            r.append(tuple(.5*(2*b[q]+(c[q]-a[q])*t+(2*a[q]-5*b[q]+4*c[q]-d[q])*t2+(3*b[q]-a[q]-3*c[q]+d[q])*t3) for q in (0,1)))
    if not ferme: r.append(p[-1])
    return r
def forme(*pts): return spline(pts,8,True)
def ruban(pts,e0,e1=None,em=None):
    """Un trait effilé : épaisseurs au départ, au milieu, au bout."""
    q=spline(pts,8);n=len(q);e1=e0 if e1 is None else e1;em=max(e0,e1) if em is None else em;g,d=[],[]
    for i,(x,y) in enumerate(q):
        t=i/(n-1);e=(e0+(em-e0)*2*t if t<.5 else em+(e1-em)*(2*t-1))/2;a,b=q[max(0,i-1)],q[min(n-1,i+1)];u=(b[0]-a[0],b[1]-a[1]);h=math.hypot(*u) or 1
        g.append((x-u[1]/h*e,y+u[0]/h*e));d.append((x+u[1]/h*e,y-u[0]/h*e))
    return g+d[::-1]
class D:
    ENCRE='#293d4b'
    def __init__(s,sil=None,encre=2.2): s.sil=sil or [];s.f=[];s.encre=encre
    def fond(s,c): s.f.append((s.sil,c,None))
    def pose(s,ps,c,clip=True,tol=.1,mini=.25):
        ps=[ps] if ps and isinstance(ps[0],tuple) else ps
        if clip: ps=inter(ps,s.sil)
        ps=[rdp(p,tol) for p in ps];ps=[p for p in ps if len(p)>2 and aire(p)>mini]
        if ps: s.f.append((ps,c,None))
    def ombre(s,c,dx,dy,dans=None):
        o=moins(s.sil,[[(x+dx,y+dy) for x,y in p] for p in s.sil])
        if dans: o=inter(o,dans if not isinstance(dans[0],tuple) else [dans])
        s.pose(o,c,clip=False,tol=.18,mini=.8)
    def trait(s,pts,c=None,e=1.2,lisse=True,clip=False): s.f.append(([spline(pts,6) if lisse and len(pts)>2 else list(pts)],None,(c or s.ENCRE,e)))
    def contour(s,ps=None,e=None,c=None): s.f.append((ps or s.sil,None,(c or s.ENCRE,e or s.encre,1)))
    def oeil(s,x,y,r,iris=None,blanc=False,reflet=True):
        if blanc: s.f.append(([ell(x,y,r*1.55)],'#fffdf6',None))
        if iris: s.f.append(([ell(x,y,r*1.35)],iris,None))
        s.f.append(([ell(x,y,r)],'#1d252c',None))
        if reflet: s.f.append(([ell(x-r*.35,y-r*.38,r*.33,n=12)],'#ffffff',None))
def hx(c): return [int(c[i:i+2],16)/255 for i in(1,3,5)]
def peint(g,d):
    for ps,c,t in d.f:
        g.new_path()
        for p in ps:
            g.move_to(*p[0]);[g.line_to(*q) for q in p[1:]]
            if c or (t and len(t)>2): g.close_path()
        if c: g.set_source_rgb(*hx(c));g.fill_preserve() if t else g.fill()
        if t: g.set_source_rgb(*hx(t[0]));g.set_line_width(t[1]);g.set_line_cap(1);g.set_line_join(1);g.stroke()
def tourne(ps,a,cx=50,cy=50,z=1,dx=0,dy=0):
    c,s=math.cos(math.radians(a))*z,math.sin(math.radians(a))*z
    f=lambda p:[(cx+dx+(x-cx)*c-(y-cy)*s,cy+dy+(x-cx)*s+(y-cy)*c) for x,y in p]
    return f(ps) if isinstance(ps[0],tuple) else [f(p) for p in ps]
def cadrer(ps,marge=4):
    xs=[x for p in ps for x,y in p];ys=[y for p in ps for x,y in p];z=(100-2*marge)/max(max(xs)-min(xs),max(ys)-min(ys));ox=(100-(max(xs)-min(xs))*z)/2-min(xs)*z;oy=(100-(max(ys)-min(ys))*z)/2-min(ys)*z
    return z,ox,oy
def pose_cadre(p,c): z,ox,oy=c;return [(x*z+ox,y*z+oy) for x,y in p]
def decale(ps,e):
    co=pyclipper.PyclipperOffset(arc_tolerance=.02*E_);[co.AddPath(p,pyclipper.JT_ROUND,pyclipper.ET_CLOSEDPOLYGON) for p in I(ps if ps and not isinstance(ps[0],tuple) else [ps])]
    return O(co.Execute(e*E_))
def voronoi(graines,fente=.55,arrondi=.5):
    """Des plaques serrées, comme un pelage réticulé : les cellules des graines, séparées d'une fente."""
    from scipy.spatial import Voronoi
    import numpy as np
    g=list(graines)+[(-60,-60),(160,-60),(160,160),(-60,160),(50,-90),(50,190),(-90,50),(190,50)];v=Voronoi(np.array(g));r=[]
    for i in range(len(graines)):
        q=v.regions[v.point_region[i]]
        if -1 in q or not q: continue
        p=[tuple(v.vertices[k]) for k in q]
        r+=[x for x in decale(decale([p],-(fente/2+arrondi)),arrondi) if len(x)>2]
    return r
def _separe(s,zone,c,e=1.2,detail=None):
    """Les pattes fines à part : leur couleur, un trait plus mince, derrière le corps."""
    z=[zone] if isinstance(zone[0],tuple) else zone
    p=inter(s.sil,z);s.sil=moins(s.sil,z);s.f.append((p,c,None));s.f.append((p,None,(s.ENCRE,e,1)))
D.separe=_separe
def _ride(s,pts,c,e=1.0,bout=.5): s.pose([ruban(pts,e*bout,e*bout,e)],c,tol=.03,mini=.05)
D.ride=_ride
def crante(pts,n,h,pointu=True,graine=1,incl=0):
    """Un bord de piquants : le long de la courbe, des pointes de hauteur h."""
    import random;random.seed(graine);q=spline(pts,20);L=[0]
    for a,b in zip(q,q[1:]): L.append(L[-1]+math.hypot(b[0]-a[0],b[1]-a[1]))
    def at(t):
        t=max(0,min(.9999,t))*L[-1];i=next(k for k in range(len(L)-1) if L[k+1]>=t);u=(t-L[i])/((L[i+1]-L[i]) or 1);a,b=q[i],q[i+1];h_=math.hypot(b[0]-a[0],b[1]-a[1]) or 1
        return (a[0]+(b[0]-a[0])*u,a[1]+(b[1]-a[1])*u),((b[0]-a[0])/h_,(b[1]-a[1])/h_)
    r=[]
    for k in range(n):
        p,_=at(k/n);r.append(p);m,t=at((k+.5+incl)/n);hh=h*random.uniform(.75,1.15);r.append((m[0]+t[1]*hh,m[1]-t[0]*hh))
    r.append(at(1)[0]);return r
def oriente(ps): return [p if sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)))>0 else p[::-1] for p in ps]
def fusion(*ps): return plus(oriente(ps),oriente(ps[:1]))
def dans(p,ps):
    x,y=p;r=False
    for q in ps:
        for (a,b),(c,e) in zip(q,q[1:]+q[:1]):
            if (b>y)!=(e>y) and x<(c-a)*(y-b)/(e-b)+a: r=not r
    return r
def semis(ps,pas,graine=1,essais=6000,boite=(0,0,100,100)):
    """Des points au hasard, bien répartis, dans une forme."""
    import random;random.seed(graine);r=[]
    for _ in range(essais):
        p=(random.uniform(boite[0],boite[2]),random.uniform(boite[1],boite[3]))
        if all((p[0]-a)**2+(p[1]-b)**2>pas*pas for a,b in r) and dans(p,ps): r.append(p)
    return r
def _poils(s,zone,sens,pas,cs,L=5,e=.6,graine=2):
    """Des poils fins couchés dans un sens : sens(x, y) en degrés."""
    import random;random.seed(graine);z=[zone] if isinstance(zone[0],tuple) else zone
    for x,y in semis(inter(z,s.sil),pas,graine):
        r=math.radians(sens(x,y)+random.uniform(-7,7));l=L*random.uniform(.8,1.25);c=random.choice(cs);w=e*random.uniform(.85,1.2)
        s.ride([(x,y),(x+l*.5*math.cos(r),y+l*.5*math.sin(r)),(x+l*math.cos(r+.12),y+l*math.sin(r+.12))],c,w,.25)
D.poils=_poils

def meche(x,y,a,L,l,courbe=0):
    """Une mèche de poils : large à la base, pointue, un peu courbée."""
    r=math.radians(a);c,s=math.cos(r),math.sin(r);T=lambda u,v:(x+u*c-v*s,y+u*s+v*c)
    return spline([T(0,-l*.42),T(L*.35,-l*.5+courbe*.35),T(L*.72,-l*.22+courbe*.8),T(L,courbe*1.2),T(L*.7,l*.3+courbe*.75),T(L*.35,l*.5+courbe*.3),T(0,l*.42)],4,True)
def le_long(pts,n):
    """n points régulièrement espacés d'une courbe, avec leur direction."""
    q=spline(pts,24);L=[0]
    for a,b in zip(q,q[1:]): L.append(L[-1]+math.dist(a,b))
    r=[]
    for k in range(n):
        t=L[-1]*k/(n-1);i=max(0,min(len(L)-2,next((i for i in range(len(L)-1) if L[i+1]>=t),len(L)-2)));a,b=q[i],q[i+1];u=(t-L[i])/((L[i+1]-L[i]) or 1);h=math.dist(a,b) or 1;r.append((a[0]+(b[0]-a[0])*u,a[1]+(b[1]-a[1])*u,(b[0]-a[0])/h,(b[1]-a[1])/h,k/(n-1)))
    return r
def boite(p): xs=[x for x,y in p];ys=[y for x,y in p];return min(xs),min(ys),max(xs),max(ys)
def couches(d,tol=.06,mini=.04):
    """Les couches d'un dessin, allégées pour un catalogue : points inutiles et poussières ôtés, aplats de même
    couleur réunis quand rien ne les sépare. [(chemin, couleur ou None, couleur du trait ou None, épaisseur)]"""
    R=[]
    for ps,c,t in d.f:
        if t: P=[(p if len(p)<3 else rdp(p,tol*.8)) if len(t)>2 else simple_ligne(p,tol) for p in ps]
        else: P=[rdp(p,tol if max(boite(p)[2]-boite(p)[0],boite(p)[3]-boite(p)[1])>4 else tol*.5) for p in ps];P=[p for p in P if len(p)>2 and aire(p)>mini]
        if not P: continue
        b=[boite(p) for p in P];B=(min(x[0] for x in b),min(x[1] for x in b),max(x[2] for x in b),max(x[3] for x in b));trou=len(P)>1 and any((sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)))>0)!=(sum(P[0][i-1][0]*P[0][i][1]-P[0][i][0]*P[0][i-1][1] for i in range(len(P[0])))>0) for p in P)
        k=[P,c,t,B,trou]
        if t is None and not trou:
            P[:]=oriente(P);j=len(R)-1;n=0
            while j>=0 and n<60:
                r=R[j]
                if r[2] is None and r[1]==c and not r[4]: r[0]+=P;r[3]=(min(r[3][0],B[0]),min(r[3][1],B[1]),max(r[3][2],B[2]),max(r[3][3],B[3]));k=None;break
                e=(r[2][1]/2 if r[2] else 0)
                if any(x[0]-e<y[2] and y[0]<x[2]+e and x[1]-e<y[3] and y[1]<x[3]+e for x in map(boite,r[0]) for y in b): break
                j-=1;n+=1
        if k: R.append(k)
    def chemin(P,ferme):
        o=[]
        for p in P:
            b=boite(p);f=(lambda v:f'{v:.2f}'.rstrip('0').rstrip('.') or '0') if max(b[2]-b[0],b[3]-b[1])<7 else (lambda v:f'{v:.1f}'.rstrip('0').rstrip('.') or '0');q=[]
            for x,y in p:
                s=f(x+0.)+' '+f(y+0.);s=s.replace('-0 ','0 ')
                if not q or q[-1]!=s: q.append(s)
            if len(q)<2: continue
            o.append('M '+' L '.join(q)+(' Z' if ferme else ''))
        return ' '.join(o)
    out=[]
    for P,c,t,_,_ in R:
        s=chemin(P,t is None or len(t)>2)
        if s: out.append((s,c,t and t[0],t and t[1]))
    return out
def simple_ligne(p,t):
    if len(p)<3: return list(p)
    return [(float(x),float(y)) for x,y in cv2.approxPolyDP(np.array(p,dtype=np.float32).reshape(-1,1,2),t,False).reshape(-1,2)]
def dessine_couches(g,L):
    """Les couches dans un contexte cairo, pour les planches."""
    for s,c,t,e in L:
        g.new_path();a=s.split();i=0
        while i<len(a):
            if a[i]=='Z': g.close_path();i+=1
            else: (g.move_to if a[i]=='M' else g.line_to)(float(a[i+1]),float(a[i+2]));i+=3
        if c: g.set_source_rgb(*hx(c));g.fill_preserve() if t else g.fill()
        if t: g.set_source_rgb(*hx(t));g.set_line_width(e);g.set_line_cap(1);g.set_line_join(1);g.stroke()
        g.new_path()
