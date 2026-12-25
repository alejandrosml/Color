#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Les pages à colorier de Color 1.5, dessinées sur les mêmes silhouettes libres et
d'après les mêmes photos que les tampons (tools/dessins, docs/DESSINS.md), avec
de grandes zones faites pour de petites mains : au plus soixante éléments, rien
sous 60 unités, rien près du bord (src/pages/tests.rs le vérifie).

    python3 tools/make_pages.py [planche.png]

Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml)."""
import math,pathlib,random,sys
ICI=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(ICI))
from dessins.moteur import *
from dessins.plantes import feuille,rc,arrondi
SORTIE=ICI.parent/'art/coloriages'
ENCRE='#2f3d4a'
class Page:
    def __init__(s,titre,dit): s.titre,s.dit,s.e=titre,dit,[];s.a(0,0,1)
    def a(s,x,y,z,miroir=False):
        """Où va la suite : le coin de la grille de 100, et la taille d'une de ses unités."""
        s.t=lambda p:((x+(100-p[0] if miroir else p[0])*z),y+p[1]*z);s.z=z;return s
    def note(s,texte): s.e.append(('note',texte))
    def zone(s,ps,dans_=None,mini=1500):
        """Une ou des zones à remplir ; dans_ les découpe par une forme."""
        ps=[ps] if ps and isinstance(ps[0],tuple) else ps
        if dans_ is not None: ps=inter(ps,[dans_] if isinstance(dans_[0],tuple) else dans_)
        for p in ps:
            q=[s.t(v) for v in p];q=rdp(q,1.1);b=boite(q)
            if len(q)<3 or aire(q)<mini: continue
            s.e.append(('zone' if b[2]-b[0]>=61 and b[3]-b[1]>=61 else 'contour',q))
    def contour(s,p): s.e.append(('contour',rdp([s.t(v) for v in p],1)))
    def trait(s,p,l=5,lisse=True):
        q=[s.t(v) for v in (spline(p,8) if lisse and len(p)>2 else p)];s.e.append(('trait',[tuple(v) for v in simple_(q)],l))
    def point(s,x,y,l=12): X,Y=s.t((x,y));s.e.append(('trait',[(X-.5,Y),(X+.5,Y)],l))
    def oeil(s,x,y,r,regard=(0,0)):
        """Un œil : un rond (une zone s'il est assez grand) et sa pupille."""
        s.zone(ell(x,y,r,n=28),mini=0);s.point(x+regard[0],y+regard[1],max(10,r*s.z*.9))
    def ecrit(s,cle):
        o=['<?xml version="1.0" encoding="UTF-8"?>',f'<!-- Color : page à colorier « {s.titre} ». Dessin original (tools/make_pages.py, docs/DESSINS.md), feuille de 1200 × 800. -->','<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 800" width="1200" height="800" stroke-linecap="round" stroke-linejoin="round">',f'  <title>{s.titre}</title>',f'  <desc>{s.dit}</desc>'];n=0
        f=lambda v:f'{v:.1f}'.rstrip('0').rstrip('.')
        for e in s.e:
            if e[0]=='note': o.append(f'  <!-- {e[1]} -->');note=e[1];continue
            n+=1;d=courbe(e[1],e[0]!='trait',f)
            b=boite(e[1]);dehors=[round(v) for v in (33.5-b[0],33.5-b[1],b[2]-1166.5,b[3]-766.5)]
            if max(dehors)>0: DEHORS.append((cle,note,e[0],dehors))
            if e[0]=='trait': o.append(f'  <path d="{d}" fill="none" stroke="{ENCRE}" stroke-width="{f(e[2])}"/>')
            else: o.append(f'  <{vraie(e[1],f) or f"path d={chr(34)}{d} Z{chr(34)}"} fill="{"#ffffff" if e[0]=="zone" else "none"}" stroke="{ENCRE}" stroke-width="{6 if e[0]=="zone" else 5}"/>')
        if n>60: DEHORS.append((cle,'trop d’éléments',n))
        (SORTIE/f'{cle}.svg').write_text('\n'.join(o+['</svg>'])+'\n');return n,sum(e[0]=='zone' for e in s.e)
def courbe(q,ferme,f):
    """Le chemin qui passe par les points : des courbes là où la ligne tourne doucement, un angle là où elle casse."""
    n=len(q);T=[]
    for i in range(n):
        if not ferme and i in (0,n-1): T.append(None);continue
        a,b,c=q[i-1],q[i],q[(i+1)%n];u,v=(b[0]-a[0],b[1]-a[1]),(c[0]-b[0],c[1]-b[1]);lu,lv=math.hypot(*u) or 1,math.hypot(*v) or 1;co=(u[0]*v[0]+u[1]*v[1])/lu/lv
        if co<.62: T.append(None);continue
        t=(u[0]/lu+v[0]/lv,u[1]/lu+v[1]/lv);h=math.hypot(*t) or 1;T.append((t[0]/h,t[1]/h))
    o=[f'M{f(q[0][0])} {f(q[0][1])}']
    for i in range(n if ferme else n-1):
        a,b=q[i],q[(i+1)%n];L=math.dist(a,b)/3;ta,tb=T[i],T[(i+1)%n]
        if ta is None and tb is None: o.append(f'L{f(b[0])} {f(b[1])}');continue
        c=(a[0]+ta[0]*L,a[1]+ta[1]*L) if ta else (a[0]+(b[0]-a[0])/3,a[1]+(b[1]-a[1])/3);e=(b[0]-tb[0]*L,b[1]-tb[1]*L) if tb else (b[0]-(b[0]-a[0])/3,b[1]-(b[1]-a[1])/3)
        o.append(f'C{f(c[0])} {f(c[1])} {f(e[0])} {f(e[1])} {f(b[0])} {f(b[1])}')
    return ' '.join(o)
def vraie(q,f):
    """Un vrai rectangle ou un vrai rond, quand la forme en est un ; sinon rien."""
    b=boite(q)
    if len(q)==4 and all(min(abs(x-b[0]),abs(x-b[2]))<.01 and min(abs(y-b[1]),abs(y-b[3]))<.01 for x,y in q): return f'rect x="{f(b[0])}" y="{f(b[1])}" width="{f(b[2]-b[0])}" height="{f(b[3]-b[1])}"'
    if len(q)>=8:
        (x,y),r_=cv2.minEnclosingCircle(np.array(q,dtype=np.float32));m=[math.dist(q[i-1],q[i]) for i in range(len(q))]
        if max(m)<r_*.9 and all(abs(math.dist((x,y),v)-r_)<max(.6,r_*.012) for v in q): return f'circle cx="{f(x)}" cy="{f(y)}" r="{f(r_)}"'
def corne(q,e): return fusion(ruban(q,e,.9,e*.92),ell(*q[0],e/2,n=16))
def simple_(q): return [(float(x),float(y)) for x,y in cv2.approxPolyDP(np.array(q,dtype=np.float32).reshape(-1,1,2),.8,False).reshape(-1,2)] if len(q)>2 else q
def sil(nom,flip=False,tol=.22,lisse=2.6,mini=8): return silhouette(nom,flip,tol,mini,False,lisse)
def soleil(p,x,y,r=46):
    p.a(0,0,1);p.note('Le soleil');q=[]
    for i in range(20): a=math.radians(18*i);R=r*(1.75 if i%2==0 else 1.18);q.append((x+R*math.cos(a),y+R*math.sin(a)))
    p.zone(q);p.zone(ell(x,y,r,n=40))
def nuage(p,x,y,k=1): p.a(x,y,k);p.zone(forme((0,40),(6,22),(26,18),(40,2),(66,0),(84,14),(104,12),(122,26),(126,42),(110,54),(60,56),(14,54)))
def herbe(p,L):
    p.a(0,0,1)
    for x,y in L: p.trait([(x-14,y-20),(x-4,y),(x,y-30),(x+6,y),(x+16,y-22)],5,False)
def etoile(p,x,y,r=34,a0=-90): p.a(0,0,1);p.zone([(x+(r if i%2==0 else r*.45)*math.cos(math.radians(a0+36*i)),y+(r if i%2==0 else r*.45)*math.sin(math.radians(a0+36*i))) for i in range(10)],mini=0)
def sol(p,y=640,bosse=0,note='Le sol'): p.a(0,0,1);p.note(note);p.zone([(40,760)]+spline([(40,y+bosse),(330,y-bosse),(640,y+bosse*.6),(900,y-bosse),(1160,y)],6)+[(1160,760)])
def fleurette(p,x,y,k=1,n=6):
    p.a(x,y,k);p.trait([(0,18),(3,60),(0,110)],5);p.zone(forme((2,86),(24,62),(52,60),(34,84)),mini=600)
    q=[]
    for i in range(n*8): a=2*math.pi*i/(n*8);R=30+14*abs(math.cos(a*n/2))**.7;q.append((R*math.cos(a),R*math.sin(a)-14))
    p.zone(q);p.contour(ell(0,-14,13,n=24))
PAGES={}
DEHORS=[]
def page(cle,titre,dit):
    def d(f): PAGES[cle]=(titre,dit,f);return f
    return d

@page('chat','Le chat','Un chat tigré assis sur son tapis, près de sa pelote de laine, devant une fenêtre où brille la lune.')
def _(p):
    sol(p,596);p.note('La fenêtre et la lune');p.zone(rc(70,60,330,330));p.zone(rc(100,90,128,128));p.zone(rc(242,90,128,128));p.zone(rc(100,232,128,128));p.zone(rc(242,232,128,128));p.zone(forme((322,102),(276,110),(262,152),(284,192),(328,198),(298,176),(290,146),(302,118)));etoile(p,164,300,32)
    p.note('Le tapis');p.zone(ell(690,690,420,62));p.zone(ell(690,690,350,42))
    p.note('Le chat');p.a(330,40,7.6);s=moins(sil('Felis_catus-1',lisse=3.5),[[(73,5),(100,5),(100,30),(90,31),(75,28)]]);p.zone(s)
    for q in ([(46,40),(58,45),(66,46),(64,52),(56,51),(44,47)],[(40,54),(54,58),(62,58),(60,64),(52,64),(40,62)],[(54,31),(66,36),(76,38),(74,43),(64,42),(52,37)]): p.zone(forme(*q),decale(s,-.1))
    for x in (12,24,36): p.zone([(x,76),(x+5,76),(x+4,90),(x-1,90)],s,mini=200)
    p.zone(forme((58,60),(67,56),(74,62),(76,72),(74,80),(62,83.6),(55,76),(54,66)));p.zone(forme((78,40),(88,40),(90.4,47),(86,56),(82.6,63),(79,57),(77,48)));p.trait([(68,81.6),(68.6,84)]);p.trait([(72,81),(72.8,83.6)]);p.trait([(87.4,83.6),(88.4,86)])
    for q,i in ((forme((73.6,26),(73.6,11),(76.6,9.4),(85,18),(86,25)),forme((76.6,22),(77,14.6),(82,19),(82,23))),(forme((87,25),(90,17),(96.8,9.4),(99.6,11),(99,27)),forme((90.8,22.6),(92.4,18),(96.6,14.4),(96.4,22.6)))): p.zone(q);p.contour(i)
    p.zone(forme((71.6,30),(74.4,21.6),(81.4,18),(90.6,18),(97.6,21.6),(100.4,30),(97.6,38.6),(91.4,43),(86,43.8),(80.6,43),(74.4,38.6)));p.zone(forme((78,37.4),(81.6,33.6),(86,34.4),(90.4,33.6),(94,37.4),(91.6,42.4),(86,43.8),(80.4,42.4)))
    for x in (79.8,92.2): p.oeil(x,28.4,3.5,(0,.2))
    p.contour(forme((84.2,35),(86,34.4),(87.8,35),(86.4,36.8),(85.6,36.8)));p.trait([(82.8,39.6),(84.6,40.2),(86,38.2),(87.4,40.2),(89.2,39.6)])
    for q in ([(81,37.6),(72,36)],[(81,39),(72.6,41)],[(91,37.6),(100,36)],[(91,39),(99.4,41)]): p.trait(q,4,False)
    p.note('La pelote');p.a(0,0,1);p.trait([(262,700),(300,716),(330,694),(372,712),(410,700)]);p.zone(ell(190,650,84,n=44));p.trait([(130,592),(190,640),(212,730)]);p.trait([(112,634),(170,674),(190,732)]);p.trait([(170,570),(226,618),(262,690)])
@page('maison','La maison','Une maison à étage au toit de tuiles, ses volets, son porche, sa cheminée qui fume, un pommier et un chemin.')
def _(p):
    soleil(p,130,130);nuage(p,900,70,1.5);sol(p,610,8);p.note('La fumée');p.a(0,0,1);p.zone(ell(724,62+34,33,n=28));p.zone(ell(684,140,31,n=28))
    p.note('La maison');p.zone(rc(646,170,66,130))
    p.zone([(310,300),(530,130),(750,300),(750,650),(310,650)]);p.zone([(530,86),(806,296),(784,350),(530,158)]);p.zone([(530,86),(254,296),(276,350),(530,158)])
    for k in range(1,5): u=k/5;p.trait([(530+276*u,86+210*u),(530+254*u,158+192*u)],5,False);p.trait([(530-276*u,86+210*u),(530-254*u,158+192*u)],5,False)
    p.zone(ell(530,256,38,n=32));p.trait([(530,218),(530,294)],5,False);p.trait([(492,256),(568,256)],5,False)
    for x in (384,642):
        p.zone(rc(x-34,392,102,104));p.trait([(x+17,392),(x+17,496)],5,False);p.trait([(x-34,444),(x+68,444)],5,False)
    p.zone([(482,650),(482,480),(494,452),(530,438),(566,452),(578,480),(578,650)]);p.zone(arrondi(498,476,64,64,14));p.point(562,584,14);p.zone(rc(456,646,148,62)[:2]+[(612,708),(448,708)])
    p.note('Les buissons');p.zone(forme((206,668),(204,622),(236,588),(270,600),(304,584),(340,612),(346,668),(280,684)));p.zone(forme((716,668),(720,616),(756,588),(790,602),(826,592),(848,628),(844,668),(780,684)))
    p.note('Le pommier');p.zone([(962,688),(978,560),(966,470),(1010,470),(1012,560),(1036,688)]);p.zone(forme((870,360),(880,300),(930,262),(980,262),(1030,254),(1090,290),(1118,350),(1100,420),(1050,470),(980,484),(910,470),(874,424)))
    for x,y in ((930,350),(1012,320),(1060,392),(972,420)): p.zone(ell(x,y,31,n=26));p.trait([(x,y-30),(x+8,y-44)])
@page('voiture','La voiture','Une petite voiture qui roule sur la route, devant des collines et des sapins.')
def _(p):
    soleil(p,1050,130);nuage(p,110,80,1.5);p.a(0,0,1);p.note('Les collines, les sapins');p.zone([(40,520)]+spline([(40,430),(200,340),(380,400),(560,330),(760,400),(960,340),(1160,420)],6)+[(1160,520)])
    for x in (120,1090): p.zone([(x,250),(x+44,330),(x+24,330),(x+62,410),(x-62,410),(x-24,330),(x-44,330)]);p.contour(rc(x-12,410,24,44))
    p.note('La route');p.zone(rc(40,520,1120,240));[p.trait([(x,718),(x+80,718)],12,False) for x in (60,205,495,640,930,1060)]
    # Vue de côté, l'avant à droite : le hayon droit derrière, le long capot devant, UNE portière entière au milieu.
    p.note('La voiture');p.a(170,84,8.6)
    c=[(4.8,70),(2.8,66),(3,58)]+spline([(3,58),(3.6,48),(7,39),(12,31.4),(19,27.6),(33,26),(47,27),(56,31.4),(63.4,39),(69,45.6)],7)+spline([(69,45.6),(80,47),(90,50.4),(95.6,55),(97.4,61)],7)+[(97.4,66),(95.2,70)];p.zone(c);p.zone([(82,62.4),(100,62.4),(100,71),(82,71)],c);p.zone([(0,62.4),(20,62.4),(20,71),(0,71)],c)
    p.zone([(10.6,43.6)]+spline([(10.6,43.6),(13.4,36.6),(17.4,32.4),(23,30.6),(31.4,29.9)],5)+[(31.4,43.6)]);p.zone([(37,43.6),(37,29.8)]+spline([(37,29.8),(46,30.6),(53,34.2),(58.6,39.6),(62,43.6)],5))
    p.trait([(34.2,28),(34.2,56),(36.6,62),(40,65.4)],5,False);p.trait([(40,65.4),(61.4,65.4),(64.6,60),(65,45.6)],5,False);p.trait([(38.4,50),(44.4,50)],10,False)
    p.zone(arrondi(63.6,41.8,8.4,7.2,2.6),mini=0)
    p.zone(forme((85.6,50.4),(92,52.4),(96.4,57),(91.6,58.4),(86.6,55.4)),mini=0);p.contour([(3.2,52),(7,52),(7,60.4),(2.8,60.4)])
    for x in (22.6,75.4):
        p.zone(ell(x,68.6,11.4,n=48),c);p.zone(ell(x,68.6,9,n=44));p.zone(ell(x,68.6,5.4,n=32));p.contour(ell(x,68.6,1.7,n=18))
        for k in range(5): a=math.radians(72*k-90);p.trait([(x+2.2*math.cos(a),68.6+2.2*math.sin(a)),(x+5*math.cos(a),68.6+5*math.sin(a))],5,False)
@page('fleur','La fleur','Une grande rose ouverte dans son pot, une coccinelle sur sa feuille et un papillon qui arrive.')
def _(p):
    p.a(0,0,1);p.note('La tige, le pot');p.zone([(590,360),(582,460),(586,566),(620,566),(616,460),(622,360)])
    for g in (1,-1):
        X=lambda x:602+g*x;p.zone(forme((X(8),500),(X(70),430),(X(170),420),(X(236),452),(X(170),510),(X(80),528)));p.trait([(X(10),502),(X(110),470),(X(206),454)]);[p.trait([(X(a),b),(X(a+34),b+s*34)],5,False) for a,b,s in ((80,480,-1),(80,480,1),(136,464,-1),(136,464,1))]
    p.zone([(456,566),(748,566),(740,626),(464,626)]);p.zone([(482,626),(722,626),(690,760),(514,760)])
    p.note('La rose');cx,cy=602,232
    for a,l,w in ((200,176,210),(340,176,210),(270,172,224),(150,168,214),(30,168,214),(90,160,230),(230,122,170),(310,122,170),(180,104,160),(0,104,160),(90,104,180)):
        r=math.radians(a);u=(math.cos(r),math.sin(r));Q=lambda k,v:(cx+u[0]*l*k-u[1]*w*v,cy+(u[1]*l*k+u[0]*w*v)*.94);p.zone(spline([Q(0,-.12),Q(.4,-.42),Q(.78,-.5),Q(1.0,-.3),Q(.97,-.04),Q(1.03,.2),Q(.8,.5),Q(.4,.42),Q(0,.12)],5,True))
    p.zone(ell(cx,cy,60,54,n=44));p.trait([(cx+(46-2.6*i)*math.cos(i*.62),cy+(42-2.4*i)*math.sin(i*.62)) for i in range(15)])
    p.note('Le papillon');p.a(850,60,2.9)
    for g in (1,-1):
        m=lambda *P:[(50+g*x,y) for x,y in P];p.zone(forme(*m((3,46),(12,26),(30,10),(46,8),(48,24),(40,42),(26,50),(4,50))));p.zone(forme(*m((3,52),(24,52),(36,60),(34,76),(22,88),(10,78),(4,62))));p.contour(ell(50+g*32,26,8,n=20));p.contour(ell(50+g*20,68,6,n=18));p.trait(m((1,32),(6,18),(14,8)))
    p.zone(forme((50,28),(56,36),(55,56),(50,92),(45,56),(44,36)),mini=0)
    p.note('La coccinelle');p.a(0,0,1);p.zone(ell(212,300,46,34,n=30));p.zone(ell(212,372,82,76,n=44));p.trait([(212,298),(212,448)],6,False);[p.point(x,y,26) for x,y in ((176,344),(248,344),(172,396),(252,396),(192,424),(232,424))];[p.trait([(212+g*24,272),(212+g*40,240),(212+g*58,232)]) for g in (1,-1)];[p.trait([(212+g*a,b),(212+g*(a+34),b+c)],5,False) for g in (1,-1) for a,b,c in ((74,336,-18),(82,378,4),(70,416,26))]
@page('poisson','Le poisson','Un gros poisson aux grandes écailles, qui nage entre les algues, au-dessus des galets.')
def _(p):
    sol(p,660,10,'Le sable');p.note('Les algues')
    for x,h,g in ((120,330,1),(200,220,-1),(1090,360,-1),(1010,230,1)):
        p.a(0,0,1);X=lambda v:x+g*v;p.zone(spline([(X(-26),686),(X(-40),686-h*.35),(X(-12),686-h*.7),(X(-24),686-h)],6)+spline([(X(-24),686-h),(X(32),686-h*.7),(X(10),686-h*.35),(X(26),686)],6))
    p.note('Le poisson');p.a(196,-30,8.1);s=fusion(*[q for q in moins(sil('Cyprinus_carpio-3',lisse=4),[rc(61,20,45,60),rc(27,20,40,23)])]);p.zone(forme((34,46),(45,34.6),(55,29.4),(66,30.4),(75,38),(70,46)));p.zone(s)
    b=forme((24,51),(34,42),(50,36.6),(66,36.6),(82,40),(92,46),(97,53),(92.6,59),(80,63.4),(60,65.6),(42,63),(30,57));p.zone(b)
    t=forme((78,36),(75.6,44),(75,52),(77,60),(80,70),(100,70),(100,36));p.zone(t,b)
    for x,c in ((66,0),(57,0),(48,0),(39,0)):
        for k in ((-1,0,1) if x!=39 else (0,)): y=50.8+k*9.4*(1-.012*(66-x));p.zone(spline([(x+4.6,y-4.7),(x-1.4,y-4.4),(x-4.4,y),(x-1.4,y+4.4),(x+4.6,y+4.7)],6),mini=0)
    p.oeil(86,48,4.2,(1,0));p.trait([(88.6,57.4),(92.6,57)],6);p.zone(forme((68,55),(62,53),(56,57),(58,64),(66,63)))
    for q in ([(10,42),(19,47)],[(9,50.4),(19,50.4)],[(10,58),(19,54)],[(53,31.6),(55,35.6)],[(61,31.4),(62,35)],[(68,33),(68,36)]): p.trait(q,5,False)
    p.a(0,0,1);p.note('Les bulles, les galets');[p.zone(ell(x,y,r,n=28)) for x,y,r in ((1070,240,34),(1120,150,31),(1060,80,36))];p.zone(forme((300,730),(320,692),(380,680),(440,696),(456,734),(380,748)));p.zone(forme((700,736),(716,700),(770,684),(830,700),(850,738),(776,750)))
@page('dinosaure','Le dinosaure','Un tricératops, avec sa collerette et ses trois cornes, entre une fougère et un volcan.')
def _(p):
    soleil(p,120,120,42);p.a(0,0,1);p.note('Le volcan');p.zone([(800,560),(934,200),(1010,200),(1160,560)]);p.zone([(934,200),(1010,200),(1046,290),(1010,262),(980,320),(950,268),(904,284)]);p.zone(ell(962,132,48,n=32));p.zone(ell(1034,86,40,n=30))
    sol(p,556,10);p.note('La fougère');p.a(0,0,1)
    for a,L in ((-140,130),(-112,190),(-84,220),(-54,170)): p.zone(feuille(160,664,L,60,a,9,10))
    p.note('Le tricératops');p.a(220,0,9.0);s=sil('Triceratops-4',lisse=3.2,tol=.2);s=[q for q in moins(s,[[(0,30),(20,30),(20,62),(0,62)]])];p.zone(s)
    for x0,x1 in ((40,7),(51,8),(62,7.4)): p.zone(forme((x0-4,29),(x0+6,29),(x0+5,40),(x0+1,45),(x0-3,40)),decale(s,-.1))
    p.zone(forme((30,57),(42,54),(56,57),(64,54.6),(60,66),(42,66)),decale(s,-.1))
    [p.trait([(x,68.2),(x+.2,69.6)],5,False) for x in (35.4,43.6,55.6,69.4)]
    p.zone(forme((20.6,48),(19.6,38),(22,30),(25,26),(30,28.6),(32.4,36),(31.6,46),(27.6,52)));p.zone(forme((23.6,43),(23,36),(25,31.4),(28.4,33),(29.4,39),(27.6,45)));f=forme((10.6,53),(14,45.4),(19,41.4),(26,43),(28.6,49),(24.6,55),(19,59.6),(14.6,61),(11.6,58));p.zone(f)
    for q in ([(23,42.6),(14,39),(3.6,39.6)],[(20.4,46.6),(11,44.6),(2.6,45)]): p.zone(corne(q,5))
    p.zone(corne([(13.8,54.4),(10.6,53),(8.4,49.4)],4),mini=0);p.oeil(21.6,51,1.9,(-.2,0));p.trait([(13.6,58.4),(18,58.2),(23,55.4)]);p.point(13.6,55.8,8)
    p.note('Les cailloux, les herbes');p.a(0,0,1);p.zone(forme((800,730),(812,692),(860,676),(908,690),(924,732),(860,748)));p.zone(forme((986,712),(1000,664),(1056,650),(1110,670),(1124,716),(1050,734)));herbe(p,((330,736),(560,730),(720,738)))
@page('fusee','La fusée','Une grande fusée à deux propulseurs qui décolle vers Saturne et la Lune.')
def _(p):
    p.a(0,0,1);p.note('Saturne, la Lune, les étoiles');p.zone(ell(210,200,92,n=44))
    p.zone(tourne(ell(210,200,160,34,0,44),-16,210,200))
    p.zone(spline([(120,214),(122,170),(150,130),(200,110),(250,118),(288,150),(300,182),(250,204),(180,222)],6,True));p.trait([(140,176),(210,164),(284,146)])
    p.zone(ell(1010,170,88,n=44));p.zone(ell(980,150,31,n=24));p.zone(ell(1046,200,31,n=24));p.contour(ell(1030,120,16,n=18));p.contour(ell(976,216,14,n=18));[etoile(p,x,y,34) for x,y in ((390,110),(860,330),(330,420),(1080,400))]
    p.note('La fumée');p.a(0,0,1);p.zone(forme((210,756),(200,700),(260,650),(330,670),(390,630),(460,660),(600,640),(740,660),(810,630),(870,670),(940,650),(1000,700),(990,756),(600,762)))
    p.note('Les flammes')
    for x,h,w in ((478,140,34),(722,140,34),(600,170,42)): p.zone(forme((x-w*.7,556),(x+w*.7,556),(x+w,606),(x+w*.3,540+h),(x,560+h),(x-w*.3,540+h),(x-w,606)))
    p.note('La fusée')
    for g in (1,-1): X=lambda x:600+g*x;p.zone([(X(70),540),(X(70),400),(X(222),540),(X(222),598),(X(150),560)])
    for x in (478,722): p.zone([(x-44,556),(x-44,270)]+spline([(x-44,270),(x-36,220),(x-16,180),(x,168),(x+16,180),(x+36,220),(x+44,270)],5)+[(x+44,556)]);p.zone([(x-44,270)]+spline([(x-44,270),(x-36,220),(x-16,180),(x,168),(x+16,180),(x+36,220),(x+44,270)],5));p.zone(rc(x-44,470,88,62))
    p.zone([(524,570),(524,210)]+spline([(524,210),(536,140),(566,74),(600,44),(634,74),(664,140),(676,210)],6)+[(676,570)]);p.zone([(524,210)]+spline([(524,210),(536,140),(566,74),(600,44),(634,74),(664,140),(676,210)],6));p.zone(ell(600,276,46,n=36));p.zone(ell(600,276,31,n=30));p.zone(rc(524,352,152,64));p.zone(rc(524,500,152,70))
@page('bateau','Le bateau','Un voilier sur les vagues, un phare rayé sur son îlot et deux dauphins qui sautent.')
def _(p):
    soleil(p,1050,120,44);nuage(p,800,60,1.1);p.a(0,-30,1);p.note('Le phare');p.zone(forme((60,520),(100,462),(180,440),(270,450),(330,520),(200,540)))
    p.zone([(148,450),(160,210),(248,210),(262,450)]);p.zone([(154,330),(157,270),(251,270),(255,330)]);p.zone([(150,410),(152,368),(257,368),(260,430),(149,430)]);p.zone(rc(140,150,128,62));p.zone([(146,150),(204,84),(262,150)]);p.trait([(204,150),(204,212)],5,False)
    p.a(0,0,1);p.zone([(40,478)]+spline([(40,478),(330,472),(640,478),(900,472),(1160,478)],6)+[(1160,760),(40,760)])
    p.note('Le voilier');p.a(276,44,6.8);p.zone([(52.6,7)]+spline([(52.6,7),(66,25),(78,45),(84,66)],6)+[(52.6,66)]);p.zone([(52.6,36),(73,36),(79,48),(52.6,48)]);p.zone([(47,11)]+spline([(47,11),(40,32),(28,52),(13,66)],6)+[(47,66)]);p.trait([(44.6,30),(38,37)],5,False);p.trait([(45,48),(28,56)],5,False);p.trait([(49.8,5),(49.8,73)],11,False)
    p.zone([(34,80),(37.4,68.6),(58,68.6),(63,80)],mini=0);h=[(5,72)]+spline([(5,72),(30,75),(60,75),(94,72)],4)+spline([(94,72),(89,83),(80,92)],4)+[(24,92)]+spline([(24,92),(13,83),(5,72)],4);p.zone(h);p.zone(rc(0,82,100,14),h);p.zone(ell(77,79,4.6))
    p.note('Les dauphins')
    for x,y,z,m in ((936,330,2.2,True),(40,520,2.1,True)):
        p.a(x,y,z,m);s=sil('Tursiops-5',lisse=3);p.zone(s);p.zone(forme((3,43),(10,40),(24,38),(40,42),(56,46),(72,52),(80,64),(66,56),(46,52),(24,44)),decale(s,-.1),mini=0);p.point(17,34.4,10);p.trait([(5,41.6),(12,39)],4,False)
    p.note('Les vagues');p.a(0,0,1)
    for y,d in ((648,0),(700,40)):
        q=[(40,760)]+spline([(40,y)]+[(40+56*k,y+(16 if k%2 else -14)) for k in range(1,20)]+[(1160,y)],5)+[(1160,760)];p.zone(q)
@page('chenille','La chenille','Une chenille du machaon, avec ses anneaux et ses petites pattes, qui grignote une grande feuille.')
def _(p):
    soleil(p,120,120,44);nuage(p,960,70,1.4);p.a(0,0,1);p.note('La feuille');f=forme((50,640),(150,540),(330,476),(560,456),(800,470),(1000,520),(1156,620),(1000,690),(800,740),(560,756),(320,742),(150,706));p.zone(f);p.trait([(56,640),(400,620),(760,620),(1140,620)],7)
    for x in (250,430,610,790,950): p.trait([(x,622),(x+70,540 if x<900 else 562)]);p.trait([(x,624),(x+64,704 if x<900 else 676)])
    p.note('La chenille')
    S=[(214,410,62,60),(306,376,70,74),(408,342,76,86),(516,322,80,94),(628,318,80,96),(738,334,76,90)]
    for x,y,a,b in S: p.zone(forme((x-24,y+b-30),(x+18,y+b-30),(x+22,y+b+22),(x-2,y+b+34),(x-26,y+b+22)),mini=0)
    for x,y,a,b in S: p.zone(ell(x,y,a,b,n=44));p.zone([(x-17,y-b+3),(x+17,y-b+3),(x+24,y),(x+17,y+b-3),(x-17,y+b-3),(x-10,y)]);p.point(x+44,y-10,22)
    for x in (812,866): p.zone(forme((x-8,404),(x+22,404),(x+24,458),(x+8,476),(x-6,458)),mini=0)
    p.trait([(872,226),(890,170),(930,140)],6);p.trait([(924,240),(962,196),(1004,190)],6);p.point(934,138,26);p.point(1008,190,26);p.zone(ell(872,318,98,102,n=48));p.oeil(842,294,31,(6,4));p.oeil(918,294,31,(6,4));p.trait([(846,364),(880,384),(918,362)],6)
@page('tortue','La tortue','Une tortue de mer vue de dessus, avec les écailles de sa carapace, un corail et une étoile de mer.')
def _(p):
    p.note('Le corail');p.a(0,0,1);t=lambda *q,e=44:ruban(list(q),e,e*.8);p.zone(fusion(t((180,766),(176,640),(150,560),(96,500)),t((178,680),(210,600),(204,520)),t((150,590),(150,520),(130,440)),t((204,620),(262,570),(286,500)),ell(96,500,20),ell(204,520,20),ell(130,440,20),ell(286,500,20)) and inter(fusion(t((180,790),(176,640),(150,560),(96,500)),t((178,680),(210,600),(204,520)),t((150,590),(150,520),(130,440)),t((204,620),(262,570),(286,500)),ell(96,500,20),ell(204,520,20),ell(130,440,20),ell(286,500,20)),[rc(36,36,1128,724)]))
    p.note('La tortue');R=lambda q:tourne(q,190);s=sil('Chelonia_mydas-0',lisse=3);z=cadrer(R(s));V=lambda q:pose_cadre(R(q),z);p.a(250,16,7.6);p.zone([V(q) for q in s])
    a=math.radians(37);c,n=math.cos(a),math.sin(a);S=lambda u,v:V([(50+u*35.4*c-v*22.4*(1-.16*u)*n,40.5+u*35.4*n+v*22.4*(1-.16*u)*c)])[0];rond=lambda k:[S(k*math.cos(t),k*math.sin(t)) for t in [2*math.pi*i/60 for i in range(60)]]
    p.zone(rond(1.0));p.zone(rond(.8));b=[-.74,-.38,.0,.38,.74];h=[.2,.36,.38,.36,.18]
    for i in range(4): m=(b[i]+b[i+1])/2;p.zone([S(b[i],-h[i]*.6),S(m,-h[min(i+1,3)] *1.0),S(b[i+1],-h[i+1]*.6),S(b[i+1],h[i+1]*.6),S(m,h[min(i+1,3)]*1.0),S(b[i],h[i]*.6)])
    for sg in (1,-1):
        for u,v,U,W in ((-.38,.22,-.58,.54),(.0,.24,.0,.79),(.38,.22,.58,.54)): p.trait([S(u,sg*v),S(U,sg*W)],6,False)
        for u in (-.19,.19,-.56,.56): e=.8*math.sqrt(1-(u/.8)**2);p.trait([S(u,sg*.38 if abs(u)<.3 else sg*.3),S(u*1.02,sg*e)],6,False) if abs(u)<.3 else None
    for k in range(16): t=2*math.pi*(k+.5)/16;p.trait([S(.8*math.cos(t),.8*math.sin(t)),S(1.0*math.cos(t),1.0*math.sin(t))],5,False)
    x,y=V([(84.6,79.6)])[0];p.oeil(x,y,2.6)
    p.note('Les bulles, l’étoile de mer');p.a(0,0,1);[p.zone(ell(x,y,r,n=28)) for x,y,r in ((130,130,40),(210,230,32),(1080,300,36),(1120,200,31))];cx,cy=1040,650;q=[(cx+(108 if i%2==0 else 40)*math.cos(math.radians(-90+36*i)),cy+(100 if i%2==0 else 38)*math.sin(math.radians(-90+36*i))) for i in range(10)];p.zone(decale(decale([q],-12),18));[p.point(cx+r*math.cos(math.radians(-90+72*i)),cy+r*math.sin(math.radians(-90+72*i)),12) for i in range(5) for r in (34,62)]
@page('lion','Le lion','Un lion à la grande crinière, debout dans la savane, sous un acacia.')
def _(p):
    soleil(p,130,130);sol(p,610,8);p.note('L’acacia');p.a(0,0,1);p.zone([(1010,640),(1016,470),(960,380),(984,370),(1030,430),(1076,366),(1100,378),(1050,470),(1056,640)]);p.zone(forme((860,372),(880,310),(960,268),(1040,258),(1110,282),(1156,330),(1150,376),(1060,392),(950,394)))
    p.note('Le lion');p.a(180,34,8.0);s=sil('Panthera_leo-4',True,lisse=3);s=moins(s,[[(0,0),(30,0),(38,27),(36,50),(27,62),(22,66),(0,66)]]);s=fusion(*s,forme((15,46),(26,40),(38,44),(38,58),(35,68),(29,72),(22.4,70),(18,60)));p.zone(s);p.zone(forme((85,69),(91,64.6),(98,66),(99,70),(93,73),(87,73)),mini=0);p.trait([(72,38),(68,48),(61,56)],6);[p.trait([(x,81),(x,83)],5,False) for x in (23.6,27,62,65.6,76)]
    cx,cy=21,32
    def crin(k,n,d): return spline([(cx+k*(1 if i%2 else d)*(18+10*max(0,math.sin(a))**1.4)*math.cos(a),cy+k*(1 if i%2 else d)*(18+12*max(0,math.sin(a))**1.4)*math.sin(a)) for i in range(2*n) for a in [2*math.pi*i/(2*n)]],3,True)
    p.zone(crin(1.0,13,1.16));p.zone(crin(.74,11,1.16))
    for g in (-1,1): p.zone(ell(cx+g*8.6,cy-10.4,4.4,4.2),mini=0)
    T=lambda P:[(cx+x*.92,cy+y*.92) for x,y in P];p.zone(T(forme((0,-13),(5,-12.6),(8.8,-9),(10.4,-3),(9.6,3.4),(7.6,8.4),(5.6,13),(2.6,16),(-2.6,16),(-5.6,13),(-7.6,8.4),(-9.6,3.4),(-10.4,-3),(-8.8,-9),(-5,-12.6))));p.contour(T(forme((-3.6,4),(0,3.2),(3.6,4),(2.4,6.6),(0,8),(-2.4,6.6))));p.trait(T([(0,8),(0,10.4)]),5,False);p.trait(T([(-6.6,8),(-6,11.4),(-3,12.4),(0,10.4),(3,12.4),(6,11.4),(6.6,8)]));[p.point(cx+x*.92,cy+y*.92,7) for x,y in ((-4.6,8.6),(-3.4,10.2),(4.6,8.6),(3.4,10.2))]
    for g in (-1,1): p.oeil(cx+g*4.4,cy-2.4,2.2,(0,.2));p.trait(T([(g*2.2,-1),(g*2.4,3)]),5,False)
    p.trait(T([(-2,14),(0,14.6),(2,14)]));herbe(p,((120,730),(400,742),(760,736),(1040,730)))
@page('elephant','L’éléphant','Un éléphant d’Afrique qui marche, près d’un baobab.')
def _(p):
    soleil(p,1060,120,44);sol(p,620,8);p.note('Le baobab');p.a(0,0,1);p.zone([(72,660),(92,520),(84,380),(60,310),(110,330),(140,290),(168,330),(220,300),(196,380),(188,520),(212,660)]);p.zone(forme((40,300),(48,236),(100,190),(150,176),(210,192),(256,240),(256,302),(200,328),(140,320),(84,328)))
    p.note('L’éléphant');p.a(244,20,8.8);s=sil('Loxodonta_africana-1',lisse=3.4,tol=.2);p.zone(s);p.zone(forme((30,22),(39,19.6),(48,23),(52,32),(50,42.6),(44,51.6),(38,55.4),(34,48),(31,40),(27.6,31)));p.trait([(37,27),(40.6,35),(40.6,46)]);p.trait([(43.4,28),(45,35),(43.4,43)])
    p.zone(corne([(22.4,45),(17,51.6),(10.6,56),(4,57)],5.6));p.oeil(23,35.4,2.3);[p.trait([(x0,y),((x0+x1)/2,y+1.2),(x1,y)],5) for y,x0,x1 in ((46,13.6,19.4),(60,12.6,17),(66,10,15))]
    p.trait([(56,28),(59,41),(55,53)],6);p.trait([(72,28),(78,40),(79,53)],6);[p.trait([(x,76),(x+1.6,75),(x+3.2,76)],5) for x in (34.4,38.4,60,63.6,86.6,90)];herbe(p,((330,736),(620,742),(900,734),(1080,742)))
@page('cheval','Le cheval','Un cheval au trot dans son pré, crinière et queue au vent.')
def _(p):
    soleil(p,120,110,40);nuage(p,300,60,1.4);p.a(0,0,1);p.note('Les collines, la barrière');p.zone([(40,640)]+spline([(40,470),(260,400),(480,450),(760,390),(960,440),(1160,400)],6)+[(1160,640)]);p.zone([(40,500),(1160,500),(1160,562),(40,562)]);[p.zone([(x,640),(x,470),(x+32,440),(x+64,470),(x+64,640)]) for x in (70,1050)]
    sol(p,632,6);p.note('Le cheval');p.a(236,0,7.9);s=sil('Equus_ferus_caballus-4',lisse=3,tol=.2);p.zone(s);p.zone(forme((3.4,56),(5,40),(12,32),(20,34),(17,43),(18,58),(12,68),(3.6,77)));p.trait([(15,37),(10,47),(9,62)]);p.zone(rc(12,79,14,18),s,mini=0);p.zone(rc(40,76,12,17),s,mini=0);p.zone(rc(62,78,14,19),s,mini=0);p.zone(rc(74,66,12,17),s,mini=0)
    M=[meche(x,y,a,l,7,c) for x,y,a,l,c in ((88,11,176,15,2),(80,11,156,17,2),(73.6,16.6,148,17,2),(67.6,24.6,146,14,2))];p.zone(fusion(*M,ruban([(90,12.6),(82,10),(74,15),(67,24),(61,31.6)],4,3.4,6.4)));p.zone([(88.7,16.6),(89.4,11),(93.4,4.4),(96.8,11),(96,17.4),(92,19)],mini=0);p.zone([(84,30.4),(92,28.4),(99,28.4),(99,40),(84,40)],s,mini=0);p.oeil(90,23,1.9);p.trait([(90.6,34.8),(93.4,34)],5,False);p.trait([(28,36),(33,46),(29,56)],6);p.trait([(70,36),(75,44),(71,55)],6);p.zone(forme((42,27.6),(58,29),(62,38),(58,47),(44,46),(40,36)))
    herbe(p,((130,732),(560,742),(860,736),(1060,742)))
@page('papillon','Le papillon','Un grand papillon, le machaon, avec ses queues et ses taches.')
def _(p):
    p.a(190,12,8.1);p.note('Les ailes')
    for g in (1,-1):
        m=lambda P:[(50+g*x,y) for x,y in P];AR=m(forme((3,54),(14,51),(28,50),(36,56),(34.6,66),(35.6,74),(33.6,82),(37.6,91),(34.6,92.6),(28,86),(20,86),(14,80),(11,68),(5,62)));AV=m(forme((3,46),(12,33),(24,18),(36,10),(45,8),(48.4,14),(47,28),(43.6,40),(37,49.6),(24,51.4),(10,51.4),(3,51)))
        p.zone(AR);p.zone(m(forme((5,55),(16,53),(26,55),(27,66),(24,76),(16,74),(12,64))));p.trait(m([(5,56),(16,62),(27,63)]));p.trait(m([(6,58),(14,68),(22,76)]))
        for x,y in ((31,62),(30.4,71),(26.6,80)): p.contour(m(ell(x,y,2.9,3.4,n=20)))
        p.zone(AV);i=m(forme((5,46),(14,34),(25,21.6),(34,15),(39,17),(38.6,28),(36,38),(31,45),(20,47.4),(8,48)));p.zone(i);p.trait(m([(5,47),(20,34),(38,20)]));p.trait(m([(8,47),(22,40),(37,31)]));p.trait(m([(10,48),(22,45),(33,42)]))
        for x,y in ((43,15),(43,23),(42,31),(39.4,39)): p.contour(m(ell(x,y,1.9,2.6,n=18)))
        p.trait(m([(1.6,40),(6,29),(13,20)]),6);p.point(50+g*13.4,19.6,24)
    p.note('Le corps');p.zone(forme((50,40),(54.6,44),(55,52),(53.8,62),(50,76),(46.2,62),(45,52),(45.4,44)));p.trait([(46,50),(50,51.6),(54,50)]);p.trait([(46.6,58),(50,59.6),(53.4,58)]);p.trait([(47.6,66),(50,67.4),(52.4,66)]);fleurette(p,150,650,1);fleurette(p,1050,650,1)
@page('tyrannosaure','Le tyrannosaure','Un tyrannosaure en marche, la gueule ouverte, entre les fougères.')
def _(p):
    soleil(p,1050,120,44);p.a(0,0,1);p.note('Les collines');p.zone([(40,560)]+spline([(40,430),(220,330),(420,400),(640,320),(860,390),(1160,330)],6)+[(1160,560)]);sol(p,548,8);p.note('Le tyrannosaure');p.a(56,-140,11.2);s=sil('Tyrannosaurus_rex-1',lisse=3,tol=.16);p.zone(s)
    for x,w,l in ((26,5,9),(37,6,10),(48,6,9),(59,5.4,7)): p.zone(forme((x,32),(x+w,32),(x+w-.6,38+l*.4),(x+w*.5,38+l*.75),(x+.8,38+l*.4)),decale(s,-.05),mini=700)
    p.zone(forme((22,52),(34,51.4),(46,52.4),(44,58),(32,57),(23,55.4)),decale(s,-.05),mini=700);p.oeil(12.6,38,1.5);p.point(5.2,39.4,9);[p.contour([(x-.7,43.2),(x+.7,43.2),(x,45.6)]) for x in (5.4,7.6,9.8)];p.zone(fusion(ell(24.2,49.4,1.9),ruban([(24.2,49.4),(25,53.4),(22.2,56.2)],3.4,2.4),ell(22.2,56.2,1.3)),mini=0);p.trait([(46,43),(50,48),(48,53)],6)
    p.note('Les fougères');p.a(0,0,1)
    for x,y,k in ((168,732,.92),(1032,732,.92)):
        for a,L in ((-146,110),(-108,180),(-70,180),(-34,110)): p.zone(feuille(x,y,L*k,62,a,8,8),mini=0)
    herbe(p,((420,738),(640,744),(840,738)))
@page('dauphins','Les dauphins','Deux dauphins qui sautent au-dessus des vagues, au coucher du soleil.')
def _(p):
    p.a(0,0,1);p.note('Le soleil');q=[]
    for i in range(13): a=math.radians(180+15*i);R=250 if i%2 else 200;q.append((600+R*math.cos(a),520+R*math.sin(a)))
    p.zone(q);p.zone([(600+150*math.cos(math.radians(t)),520+150*math.sin(math.radians(t))) for t in range(180,361,8)]);nuage(p,150,60,1.5);p.a(0,0,1);p.note('La mer');p.zone([(40,520),(1160,520),(1160,760),(40,760)])
    p.note('Les dauphins')
    for x,y,z,m in ((690,40,4.6,False),(40,170,5.4,True)):
        p.a(x,y,z,m);s=sil('Tursiops-5',lisse=3);p.zone(s);p.zone(forme((3,44),(10,40),(24,38),(40,42),(56,46),(72,52),(82,66),(66,57),(46,53),(24,45)),decale(s,-.1),mini=0);p.zone(forme((30,38),(42,42),(54,50),(50,54),(40,51)),mini=0);p.point(17,34.2,16);p.trait([(5,41.8),(9,39.6),(14,38.6)],5)
    p.note('Les vagues');p.a(0,0,1)
    for y in (606,660,712): p.zone([(40,760)]+spline([(40,y)]+[(40+70*k,y+(18 if k%2 else -16)) for k in range(1,16)]+[(1160,y)],5)+[(1160,760)])
@page('ecureuil','L’écureuil','Un écureuil qui tient un gland, avec sa grande queue en panache, sur une branche de chêne.')
def _(p):
    p.note('La branche');p.a(0,0,1);p.zone([(40,650)]+spline([(40,650),(300,634),(620,648),(900,638),(1160,660)],6)+spline([(1160,744),(880,730),(600,744),(300,726),(40,742)],6));p.trait([(120,694),(260,684),(380,690)]);p.trait([(760,696),(900,684),(1060,700)])
    p.note('L’écureuil');p.a(222,16,6.9)
    ame=[(54,86),(64,87),(73,79),(75,65),(69.4,50),(63.4,38),(64.6,25),(74,17.6),(85,22),(89,33),(86,44)]
    bosses=[ell(x,y,w) for x,y,w in ((79.6,67,7),(75.6,55,7),(59.6,44,7),(57,33,7),(60.6,21,7.4),(70,12.6,7.4),(81.4,14.6,7.6),(90,22.6,7.6),(93.4,34,7.4))]
    p.zone(fusion(ruban(ame,12,13,20),ell(86.4,43.6,6.6),*bosses));p.zone(fusion(ruban(ame[1:],5,5,9),ell(86,43,2.6)));p.zone(forme((24,36),(33,38.6),(44,40.4),(54,45),(61,54),(65,66),(65,78),(60,87),(50,91),(42,89),(34,83),(29,74),(25,66),(18,60),(10,57.6),(4,55),(3.4,50),(5.4,44),(10,38.4),(17,35.4)))
    p.zone(forme((11,57.4),(20,55.6),(30,58),(37,66),(39,76),(37,86),(32,79),(28,68),(20,60.6)));p.zone(forme((44,63),(52,57.6),(60,62.6),(63,74),(58,84),(47,87),(41.6,78)))
    for x,y,k in ((13.4,37,.95),(22.4,37.6,1.1)): Q=lambda q:[(x+a*k,y+b*k) for a,b in q];p.zone(Q(forme((-4.8,3),(-4.8,-5),(-3,-12),(-1.4,-22),(.6,-15),(2.6,-21),(3.6,-11),(4.8,-4),(5,3.4))));p.contour(Q(forme((-1.8,0),(-2,-5),(0,-9.6),(2,-5),(2,0))))
    p.oeil(12.6,45.4,3,(.2,.2));p.point(4.4,49.8,20);p.trait([(5.4,53),(8,54.4),(11,53.6)]);[p.trait(q,4,False) for q in ([(10,51),(1,49.6)],[(10,52.4),(1.4,54.6)])]
    p.zone(forme((4,60),(4.4,56.4),(9.4,54.4),(14.6,56.4),(15.4,60.4),(9.6,62.4)),mini=0);p.zone(forme((4.6,61),(9.6,62.4),(14.6,61),(14.2,67),(11.4,71.6),(9.4,73.6),(7.4,71.6),(5,67)),mini=0);p.zone(forme((36,56),(39.6,62),(36.6,69),(29,73.4),(21,72),(14,69),(10,67),(10.4,63.6),(14,62.4),(18.6,63.6),(23.6,64.6),(27,62),(30,57)));p.zone(forme((29,90.6),(31,86.4),(37,84.6),(44,83),(52,83),(54,88),(51,92.4),(41,92.6)),mini=0)
    p.note('Les feuilles de chêne, un gland')
    def lobee(x,y,LL,l,a):
        r=math.radians(a);c,s=math.cos(r),math.sin(r);q=[(0,.04),(.16,.2),(.26,.4),(.36,.24),(.48,.52),(.6,.28),(.74,.46),(.86,.2),(1,.1)];q=q+[(u,-v) for u,v in q[::-1]];return spline([(x+u*LL*c-v*l*s,y+u*LL*s+v*l*c) for u,v in q],4,True)
    p.a(0,0,1)
    for x,y,L,a in ((90,634,250,-62),(170,640,200,-20),(1120,650,250,-116),(1060,650,190,-168)): p.zone(lobee(x,y,L,L*.72,a));r=math.radians(a);p.trait([(x,y),(x+L*.9*math.cos(r),y+L*.9*math.sin(r))])
if __name__=='__main__':
    for cle,(t,dit,f) in PAGES.items():
        p=Page(t,dit);f(p);print(cle,*p.ecrit(cle))
    if DEHORS: print('À REPRENDRE (dépassement à gauche, en haut, à droite, en bas) :',*DEHORS,sep='\n  ')
    if len(sys.argv)>1:
        import cairosvg,io
        K=sorted(q.stem for q in SORTIE.glob('*.svg'));L,H=620,413;N=(len(K)+2)//3;sf=cairo.ImageSurface(cairo.FORMAT_RGB24,L*3,H*N);g=cairo.Context(sf);g.set_source_rgb(1,1,1);g.paint()
        for i,k in enumerate(K): g.set_source_surface(cairo.ImageSurface.create_from_png(io.BytesIO(cairosvg.svg2png(url=str(SORTIE/f'{k}.svg'),output_width=L-6,output_height=H-6))),(i%3)*L+3,(i//3)*H+3);g.paint()
        sf.write_to_png(sys.argv[1])
