# SPDX-License-Identifier: MIT
"""Les plantes de Color 1.5, dessinées d'après des photos CC0 d'iNaturalist ; voir docs/DESSINS.md.

Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml)."""
import json,pathlib,random
from .moteur import *
def feuille(x,y,L,l,a,n=9,courbe=0):
    """Une feuille lancéolée, de sa base (x,y) vers l'angle a (degrés)."""
    c,s=math.cos(math.radians(a)),math.sin(math.radians(a));g=[];d=[]
    for i in range(n+1):
        t=i/n;w=l*math.sin(math.pi*t**.8)**.9/2 if 0<t<1 else 0;yy=courbe*math.sin(math.pi*t)
        g.append((t*L,yy-w));d.append((t*L,yy+w))
    return [(x+u*c-v*s,y+u*s+v*c) for u,v in g+d[::-1][1:-1]]
def bloc(d,p,c,e=1.2,encre=None):
    """Une forme posée devant : sa couleur et son trait ; elle devient la zone de travail."""
    d.sil=p if not isinstance(p[0],tuple) else [p];d.fond(c);d._e=e
def amanite():
    d=D([],1.6);pied=forme((40,38),(60,38),(58.6,46),(58,58),(59,70),(62,80),(61,89),(54,95),(46,95),(39,89),(38,80),(41,70),(42,58),(41.4,46))
    bloc(d,pied,'#f8f3e4');d.pose([forme((54,38),(62,38),(61,60),(64,82),(60,94),(50,96),(56,84),(55,60))],'#ddd3ba')
    # verrues du bulbe, en anneaux
    for y,w in ((79,10.5),(83.5,11),(88,9.5)):
        for k in range(7): x=50-w+2*w*k/6;d.pose([ell(x,y+1.4*math.sin(math.pi*k/6),1.7,1.05)],'#e9dfc4');d.ride([(x-1.4,y+1.2+1.4*math.sin(math.pi*k/6)),(x,y+2.1+1.4*math.sin(math.pi*k/6)),(x+1.4,y+1.2+1.4*math.sin(math.pi*k/6))],'#b9ab8a',.6)
    for p in [[(45,60),(44.6,70)],[(49,58),(49,72)],[(53,61),(53.4,71)]]: d.ride(p,'#cfc4a6',.6)
    d.contour()
    # anneau en jupe
    j=forme((41,43),(50,44.6),(59,43),(63,50),(65.6,57),(61,56),(57.6,59),(54,57),(50,59.6),(46,57),(42.4,59),(39,56),(34.4,57),(37,50));bloc(d,j,'#fdfaf0')
    for x,X in ((44,40),(47,44.6),(50,50),(53,55.4),(56,60)): d.ride([(x,46),(X,56)],'#d9cfb4',.7)
    d.contour(e=1.3)
    # chapeau : lames, cuticule, flocons blancs plus petits vers le bord
    b=forme((9,36),(20,32.4),(50,31),(80,32.4),(91,36),(82,41),(66,43.6),(50,44.4),(34,43.6),(18,41));bloc(d,b,'#f6efda')
    for k in range(31): x=14+72*k/30;d.ride([(50+(x-50)*.45,34),(x,34+8.5*math.sqrt(max(0,1-((x-50)/42)**2)))],'#cfc09c',.55,.8)
    d.contour(e=1.4)
    c=forme((7,33),(9.6,24),(17,14.6),(28,8),(42,4.4),(58,4.4),(72,8),(83,14.6),(90.4,24),(93,33),(90,37.4),(78,39.4),(62,40.4),(50,40.6),(38,40.4),(22,39.4),(10,37.4));bloc(d,c,'#d3281f')
    d.pose([forme((8,30),(20,36),(40,38),(62,38),(80,36),(93,28),(94,42),(6,42))],'#a81b17');d.pose([forme((18,20),(26,12),(38,7.6),(50,7),(40,13),(28,20),(20,28))],'#e8584a')
    random.seed(6);g=[]
    for _ in range(4000):
        x,y=random.uniform(9,91),random.uniform(6,38);u=(x-50)/43;v=(38-y)/35;k=math.sqrt(max(.03,1-u*u));r=2.6*(.5+.5*v)*k**.5+.5
        if dans((x,y),decale([c],-1.6)) and all((x-a)**2+((y-b)*1.35)**2>(r+q+2.1)**2 for a,b,q in g): g.append((x,y,r))
    for x,y,r in g:
        n=8;k=math.sqrt(max(.1,1-((x-50)/44)**2));p=[(x+r*k*random.uniform(.8,1.2)*math.cos(2*math.pi*i/n)+.0,y+r*.8*random.uniform(.8,1.2)*math.sin(2*math.pi*i/n)) for i in range(n)];d.pose([[(a+.35,b+.75) for a,b in p]],'#8a1512',tol=.05,mini=.1);d.pose([p],'#fdf8ea',tol=.05,mini=.1)
    d.contour(e=1.8);return d
def petale_coq(cx,cy,a,L,l,ec=1):
    """Un pétale froissé de coquelicot, plus large que long."""
    random.seed(int(a*7+cx));c,s=math.cos(math.radians(a)),math.sin(math.radians(a));p=[(0,-l*.10),(L*.35,-l*.36),(L*.68,-l*.5),(L*.9,-l*.40)]
    n=7
    for i in range(n): t=-.36+.72*i/(n-1);p.append((L*(1.04-.55*t*t+random.uniform(-.035,.035)),l*t))
    p+=[(L*.9,l*.40),(L*.68,l*.5),(L*.35,l*.36),(0,l*.10)]
    return forme(*[(cx+u*c-v*s,cy+(u*s+v*c)*ec) for u,v in p])
def coquelicot():
    d=D([],1.5);V='#5f8f3f'
    for t in ([(36,30),(37,52),(41,74),(43,97)],[(70,50),(66,66),(58,82),(53,97)],[(18,66),(20,59),(25,60),(31,74),(36,97)]):
        d.trait(t,d.ENCRE,3.2);d.trait(t,V,1.6);q=spline(t,9)
        for i in range(2,len(q)-1,2):
            x,y=q[i]
            for sg in (1,-1): d.trait([(x+sg*1.2,y),(x+sg*2.9,y-.7)],'#47702f',.4)
    for x,y,a,L in ((43,93,-160,30),(53,94,-24,32)):
        p=[(x,y)];c,s=math.cos(math.radians(a)),math.sin(math.radians(a));G=[];H=[]
        for i in range(1,5):
            t=i/5;w=L*.26*math.sin(math.pi*min(1,t*.8+.12))
            for S_,sg in ((G,-1),(H,1)): S_+= [(t*L-2.6,sg*w*.3),(t*L+.6,sg*w*.75),(t*L+2.4,sg*w*1.15),(t*L+1.2,sg*w*.55)]
        f=[(0,-.6)]+G+[(L*1.1,0)]+H[::-1]+[(0,.6)];f=spline([(x+u*c-v*s,y+u*s+v*c) for u,v in f],3,True);bloc(d,f,'#6fa04a');d.ride([(x,y),(x+L*.9*c,y+L*.9*s)],'#47702f',.8);d.contour(e=1)
    b=forme((13.6,66),(16,62.6),(20,62.6),(22.6,66.6),(21.6,72.6),(18,76),(14.6,73));bloc(d,b,'#7aa954');d.pose([forme((18,63),(20.4,64),(20,73),(18,75.6),(17,70))],'#d8352b');d.contour(e=1.1)
    for x,y in ((14,67),(15,71),(16,64),(21.6,69)): d.trait([(x,y),(x-1.5,y-.4)],'#47702f',.4)
    # la fleur ouverte
    cx,cy=36,26;R='#dc2b22'
    for a,L,l,c in ((-90,22,40,'#c22019'),(90,20.5,40,'#c22019'),(182,25,35,R),(-2,25,35,R)):
        p=petale_coq(cx,cy,a,L,l,.92);bloc(d,p,c);c_,s_=math.cos(math.radians(a)),math.sin(math.radians(a))
        for t in (-.32,-.16,0,.16,.32): d.ride([(cx+L*.35*c_-l*t*.4*s_,cy+(L*.35*s_+l*t*.4*c_)*.92),(cx+L*.92*c_-l*t*s_,cy+(L*.92*s_+l*t*c_)*.92)],'#a3160f' if c!=R else '#b81d16',.75,.4)
        d.pose([forme(*[(cx+u*c_-v*s_,cy+(u*s_+v*c_)*.92) for u,v in ((L*.86,-l*.3),(L*.98,-l*.1),(L*.98,l*.12),(L*.84,l*.0))])],'#ef5a47')
        d.pose([forme(*[(cx+u*c_-v*s_,cy+(u*s_+v*c_)*.92) for u,v in ((0,-3),(6,-4.4),(10,-2.6),(10.4,2.4),(6,4.4),(0,3))])],'#1c1a1d');d.contour(e=1.4)
    random.seed(4)
    for k in range(26): a=2*math.pi*k/26;r=random.uniform(6,8.4);d.trait([(cx+3*math.cos(a),cy+2.8*math.sin(a)),(cx+r*math.cos(a),cy+r*.92*math.sin(a))],'#2b2730',.4);d.f.append(([ell(cx+r*math.cos(a),cy+r*.92*math.sin(a),.8,.6,n=8)],'#3b3550' if k%3 else '#5a5470',None))
    d.f.append(([ell(cx,cy,3.5,3.2)],'#8fae5b',None));d.trait(ell(cx,cy,3.5,3.2),e=.8,lisse=False)
    for k in range(9): a=2*math.pi*k/9;d.trait([(cx,cy),(cx+2.8*math.cos(a),cy+2.6*math.sin(a))],'#4c3d2a',.45)
    # la seconde, de profil, comme une coupe
    p=forme((56,42),(54.6,34),(58,27.6),(63,29),(68,25.6),(74,28),(79,25.8),(85,30),(86.6,37),(83.6,44),(77,50),(70,52),(62,49));bloc(d,p,'#c22019')
    p2=forme((55,40),(60,36.4),(67,38.4),(73,36.6),(80,38),(86.4,36.6),(84,44),(77,50.6),(70,52.4),(62,50));bloc(d,[p],'#c22019');d.contour(e=1.4);bloc(d,p2,'#dc2b22')
    for q in [[(70,51),(61,43),(58.6,39)],[(70,51),(66,44),(65.6,39.4)],[(70,51),(73,44),(74,38.6)],[(70,51),(79,44),(82,39)]]: d.ride(q,'#b81d16',.75,.4)
    d.pose([forme((60,38),(66,39.6),(66,42),(60,41.4))],'#ef5a47');d.contour(e=1.4);return d
def marg(d,cx,cy,R,n,k=1,rot=0,graine=1):
    """Une marguerite vue de face (k=1) ou de trois quarts."""
    random.seed(graine);P=[]
    for i in range(n):
        a=360*i/n+rot+random.uniform(-3,3);L=R*random.uniform(.93,1.05);l=R*.235*random.uniform(.92,1.08);P.append((a,L,l))
    for tour in (0,1):
        for i,(a,L,l) in enumerate(P):
            if i%2!=tour: continue
            c,s=math.cos(math.radians(a)),math.sin(math.radians(a));T=lambda u,v:(cx+u*c-v*s,cy+(u*s+v*c)*k)
            p=spline([T(R*.2,-l*.3),T(L*.5,-l*.5),T(L*.86,-l*.46),T(L*.99,-l*.27),T(L*.965,0),T(L*.99,l*.27),T(L*.86,l*.46),T(L*.5,l*.5),T(R*.2,l*.3)],4,True);d.sil=[p];d.f.append(([rdp(p,.08)],'#ffffff' if tour else '#e9edf0',None))
            for v in (-.17,.17): d.ride([T(R*.34,l*v),T(L*.86,l*v)],'#c9d2d8',max(.4,R*.02),.4)
            d.f.append(([rdp(p,.08)],None,(d.ENCRE,max(.75,R*.036),1)))
    r=R*.33;b=ell(cx,cy-(1-k)*R*.12,r,r*(k*.75+.25));bloc(d,b,'#f2b51f');yy=cy-(1-k)*R*.12
    for i in range(1,60):
        t=r*.9*math.sqrt(i/60);a=i*2.39996;d.pose([ell(cx+t*math.cos(a),yy+t*math.sin(a)*(k*.75+.25),r*.062,n=7)],'#c97f0e' if t<r*.45 else '#dd9a14',mini=.02,tol=.03)
    d.contour(e=max(.9,R*.045))
def marguerite():
    d=D([],1.5)
    for t in ([(38,34),(40,56),(45,76),(46,97)],[(74,60),(68,74),(56,86),(49,97)]): d.trait(t,d.ENCRE,3);d.trait(t,'#6b9b45',1.5)
    for x,y,a,L in ((45,84,-152,22),(50,92,-24,24),(41.4,62,-35,13),(65,78,28,12)):
        c,s=math.cos(math.radians(a)),math.sin(math.radians(a));H=[];G=[]
        for i in range(5):
            t=(i+.6)/5.2;w=L*(.07+.13*t)
            for S_,sg in ((G,-1),(H,1)): S_+=[(t*L-1.2,sg*w*.45),(t*L+.4,sg*w*1.1),(t*L+1.6,sg*w*.95)]
        f=[(0,-.5)]+G+[(L*1.02,0)]+H[::-1]+[(0,.5)];bloc(d,spline([(x+u*c-v*s,y+u*s+v*c) for u,v in f],3,True),'#6fa04a');d.ride([(x,y),(x+L*.85*c,y+L*.85*s)],'#47702f',.7);d.contour(e=.9)
    marg(d,73,57,20,19,.62,8,3);marg(d,36,29,25.5,22,1,4,2);return d
def cloche(d,x,y,a,L,ouvert=1,c1='#6a72c9',c2='#8f97e2'):
    """Une clochette de jacinthe : un tube, six pointes retournées ; pend vers l'angle a."""
    c,s=math.cos(math.radians(a)),math.sin(math.radians(a));T=lambda u,v:(x+u*L*c-v*L*s,y+u*L*s+v*L*c)
    if ouvert:
        for v,V in ((-.10,-.30),(.12,.28)): p=[T(.8,v),T(1.05,V*.7),T(1.2,V*1.6),T(1.0,V*.8)];bloc(d,spline(p,4,True),'#4d54a8');d.contour(e=.8)
        p=[T(0,-.10),T(.14,-.21),T(.5,-.25),T(.82,-.25),T(1.0,-.36),T(1.02,-.56),T(.86,-.62),T(1.06,-.60),T(1.16,-.42),T(1.07,-.16),T(1.18,-.04),T(1.24,.02),T(1.16,.10),T(1.07,.18),T(1.16,.42),T(1.06,.60),T(.86,.62),T(1.02,.56),T(1.0,.36),T(.82,.25),T(.5,.25),T(.14,.21),T(0,.10)]
    else: p=[T(0,-.08),T(.2,-.2),T(.6,-.24),T(.95,-.1),T(1.02,0),T(.95,.1),T(.6,.24),T(.2,.2),T(0,.08)]
    p=spline(p,3,True);bloc(d,p,c1);d.pose([spline([T(.08,-.12),T(.4,-.2),T(.85,-.2),T(.85,-.06),T(.4,-.04)],4,True)],c2)
    for v in (.0,.14): d.ride([T(.1,v*.5),T(.6,v),T(1.02,v)],'#4d54a8',.6,.4)
    if ouvert: d.f.append(([ell(*T(1.1,.0),.05*L,n=8)],'#f6f0d8',None))
    d.contour(e=1.15)
def jacinthe():
    d=D([],1.5)
    for p,c in (([(44,97),(30,80),(18,62),(8,56)],'#5f9443'),([(48,97),(52,78),(62,62),(76,58)],'#6fa84e'),([(42,97),(26,90),(14,82),(4,82)],'#6fa84e'),([(50,97),(64,86),(78,80),(92,84)],'#5f9443')):
        r=ruban(p,1.2,.6,6.4);bloc(d,r,c);d.ride(p,'#437030',.8,.3);d.contour(e=1.3)
    t=[(47,97),(44,74),(43,50),(47,30),(56,16),(68,10),(78,12)];d.trait(t,d.ENCRE,3.6);d.trait(t,'#6a7a4a',2)
    q=spline(t,20);A=[(q[116],72,8,0),(q[104],76,11,1),(q[90],82,14.5,1),(q[76],88,16.5,1),(q[63],92,17.5,1),(q[51],96,18,1),(q[41],100,17,1)]
    S_=[(80,14.5,96,9,0),(71,12,86,13,0),(63,14,92,16.5,1),(55,20,100,17.5,1),(49,29,112,18,1),(69,11,58,14,1),(60,15,64,16.5,1),(52,24,66,17.5,1),(46,36,74,17.5,1),(44,46,112,18,1)]
    for x,y,a,L,o in S_:
        c,s=math.cos(math.radians(a)),math.sin(math.radians(a));b=(x+c*4.2,y+s*2.6+1);d.trait([(x,y),((x+b[0])/2+.6,y),b],d.ENCRE,2);d.trait([(x,y),((x+b[0])/2+.6,y),b],'#7a7fb8',.9);cloche(d,b[0],b[1],a,L,o)
    return d
def epicea():
    """L'épicéa commun : des étages de branches qui retombent, puis se relèvent au bout ; cônes pendants."""
    d=D([],1.6);tr=[(46.4,86),(53.6,86),(55,97),(45,97)];bloc(d,tr,'#7a5236');d.pose([[(50.8,86),(54,86),(55.4,97),(51.4,97)]],'#5d3c27');d.contour(e=1.5)
    random.seed(3);N=11;E=[]
    for k in range(N):
        t=k/(N-1);y=7+66*t;w=5+30*t**.95;h=7+8*t;G=[]
        for sg in (-1,1):
            W=w*random.uniform(.9,1.05);n=int(3+5*t);b=[]
            for i in range(n):
                u=1-(i+.2)/n;x=50+sg*W*u;b+=[(x-sg*W/n*.25,y+h*(.78+.72*u)+random.uniform(.8,1.8)),(x-sg*W/n*.62,y+h*(.55+.72*u))]
            G.append(spline([(50,y-h*.6),(50+sg*W*.3,y+h*.2),(50+sg*W*.72,y+h*.86),(50+sg*W*1.02,y+h*1.12)],6)+b+[(50,y+h*.8)])
        E.append((y,w,h,t,fusion(*G)))
    tout=fusion(*[p for e in E for p in e[4]]+[ruban([(50,2.6),(50,14)],1,3)]);d.sil=tout;d.fond('#2f6b4a')
    for y,w,h,t,p in E[::-1]:
        d.sil=p;ombre=[[(a,b+1.5+1.1*t) for a,b in q] for q in p];d.sil=tout;d.pose(ombre,'#1f4a35',tol=.12);d.pose(p,'#34754f',tol=.1)
        d.pose(inter([forme((50-w*.05,y-h*.4),(50-w*.4,y+h*.3),(50-w*.95,y+h*1.1),(50-w*.55,y+h*.95),(50-w*.15,y+h*.5)),forme((50+w*.1,y),(50+w*.45,y+h*.5),(50+w*.9,y+h*1.1),(50+w*.5,y+h*.85))],p),'#4f9468',clip=False)
        for sg in (-1,1):
            for i in range(1+int(4*t)): u=.22+.62*(i+.5)/(1+int(4*t));d.ride([(50+sg*w*(u-.10),y+h*(.30+.70*u)),(50+sg*w*(u+.02),y+h*(.62+.80*u))],'#1f4a35',.6+.35*t,.4)
    d.contour(tout,1.5)
    for x,y in ((38,45),(61,50),(45,63),(66,72),(33,76),(55,34)):
        c=forme((x-1.5,y),(x,y-1),(x+1.5,y),(x+1.7,y+4.6),(x,y+7.4),(x-1.7,y+4.6));bloc(d,c,'#a9703f')
        for v in (1.4,3.2,5): d.ride([(x-1.6,y+v),(x,y+v+.8),(x+1.6,y+v)],'#6d4424',.5)
        d.contour(e=.8)
    return d
def feuillage(d,zone,pas,L,l,couleurs,graine=1,a0=90,dis=70,boite=(0,0,100,100),seuil=None):
    """Des feuilles serrées, plus claires vers la lumière (en haut à gauche)."""
    P=semis(zone,pas,graine,9000,boite);random.seed(graine);G={c:[] for c in couleurs}
    xs=[x for x,y in P];ys=[y for x,y in P];m=(min(xs)+max(xs))/2,(min(ys)+max(ys))/2;w,h=max(1,max(xs)-min(xs)),max(1,max(ys)-min(ys))
    for x,y in P:
        k=(x-m[0])/w+(y-m[1])/h*1.2+random.uniform(-.28,.28);i=min(len(couleurs)-1,max(0,int((k+.9)/1.8*len(couleurs))));G[couleurs[i]].append(rdp(feuille(x,y,L*random.uniform(.8,1.15),l,a0+random.uniform(-dis,dis),6),.06))
    for c in couleurs:
        if G[c]: d.f.append((G[c],c,None))
def pommier():
    d=D([],1.5)
    t=fusion(ruban([(50,97),(49.4,84),(50,70),(51,56)],10,6.4,7),ruban([(50,76),(42,64),(30,54)],5.4,2.4),ruban([(50.6,74),(60,62),(72,52)],5,2.2),ruban([(50,66),(48,50),(44,36)],4.4,1.6),[(43,97),(46,92),(54,92),(57.6,97)]);bloc(d,t,'#8a6243');d.pose([ruban([(52.6,97),(52,84),(53,68)],3.4,2)],'#694730')
    for p in [[(47.6,94),(47.4,84),(48,76)],[(50.4,92),(50,82)]]: d.ride(p,'#694730',.8)
    d.contour(e=1.6);d.coupe=len(d.f)
    zone=fusion(ell(50,30,27,24),ell(29,38,20,17),ell(71,38,21,17),ell(36,22,18,14),ell(65,21,18,14),ell(50,46,24,12));bord=[]
    random.seed(9);B=[]
    for p in zone:
        q=[p[i] for i in range(0,len(p),3)]
        for i,(x,y) in enumerate(q): a=math.degrees(math.atan2(y-33,x-50));B.append(feuille(x-2.2*math.cos(math.radians(a)),y-2.2*math.sin(math.radians(a)),6.4,3.6,a+random.uniform(-38,38),6))
    z=fusion(*zone,*B);d.sil=z;d.fond('#3f7a36');d.contour(e=1.6);feuillage(d,decale(zone,-1.4),2.5,5.6,3,['#8dbb55','#6fa646','#558f3c','#44803a','#35692f'],5,a0=70,dis=120)
    for x,y in ((26,34),(38,20),(33,46),(48,34),(60,17),(63,43),(76,32),(82,44),(52,10),(18,43),(70,53),(44,52),(58,29),(35,32)):
        a=fusion(ell(x-1.3,y,2.5,3),ell(x+1.3,y,2.5,3));bloc(d,a,'#d5332c');d.pose([ell(x+1.6,y+1.4,2,2.4)],'#a71f1e');d.pose([ell(x-1.7,y-1,.8,1.1,20,n=10)],'#f49a86',mini=.05);d.contour(e=.95);d.trait([(x,y-2.4),(x+.6,y-4.4)],'#5d3c27',.8)
    return d
def edelweiss():
    d=D([],1.5);t=[(50,40),(50.6,62),(49,82),(50,97)];d.trait(t,d.ENCRE,4.4);d.trait(t,'#a9b88f',2.8)
    for x,y,a,L,l,c in ((50,92,-158,34,7,'#9db082'),(50,93,-24,36,7,'#8da375'),(50,82,-150,24,5.4,'#b3c29a'),(50,79,-30,24,5.4,'#9db082'),(50,95,-128,26,6,'#8da375'),(50,95,-58,28,6,'#b3c29a')):
        f=feuille(x,y,L,l,a,9,1.6);bloc(d,f,c);r=math.radians(a);d.ride([(x,y),(x+L*.9*math.cos(r),y+L*.9*math.sin(r))],'#7a9064',.8,.4);d.contour(e=1.2)
    cx,cy=50,33;random.seed(5)
    A=[(0,29),(43,25),(82,28),(120,24),(162,28),(200,26),(240,29),(278,27),(318,30)];B=[(20,19),(62,18),(102,19),(142,18),(182,19),(222,18),(260,18),(300,19),(340,18)]
    for R_,c,cl in ((A,'#e7ebe2','#fbfcf8'),(B,'#f3f5ee','#ffffff')):
        for a,L in R_:
            l=L*.30;f=feuille(cx,cy,L,l,a,10);bloc(d,f,c);r=math.radians(a);n=(-math.sin(r),math.cos(r));d.pose([ruban([(cx+3*math.cos(r)-n[0]*l*.16,cy+3*math.sin(r)-n[1]*l*.16),(cx+L*.55*math.cos(r)-n[0]*l*.2,cy+L*.55*math.sin(r)-n[1]*l*.2),(cx+L*.92*math.cos(r),cy+L*.92*math.sin(r))],1,.4,l*.34)],cl)
            d.ride([(cx+4*math.cos(r),cy+4*math.sin(r)),(cx+L*.8*math.cos(r),cy+L*.8*math.sin(r))],'#c3ccb8',.55,.4);d.contour(e=1.15)
            # le duvet du bord
            for i in ():
                for sg in (1,-1): u=L*i/10.5;w=l*.5*math.sin(math.pi*(i/10.5)**.8);x,y=cx+u*math.cos(r)+sg*n[0]*w,cy+u*math.sin(r)+sg*n[1]*w;d.trait([(x,y),(x+sg*n[0]*1.1+.7*math.cos(r),y+sg*n[1]*1.1+.7*math.sin(r))],'#c3ccb8',.45)
    for k,(x,y,r) in enumerate([(50,33,4.1)]+[(50+7.2*math.cos(math.radians(a)),33+6.8*math.sin(math.radians(a)),3.3) for a in (15,78,140,205,268,325)]):
        b=ell(x,y,r);bloc(d,b,'#e9e6c9');d.pose([ell(x,y,r*.72)],'#e8c944')
        for i in range(1,14): t=r*.62*math.sqrt(i/14);a=i*2.39996;d.pose([ell(x+t*math.cos(a),y+t*math.sin(a),.42,n=7)],'#b98a1c' if i%2 else '#fbeb9a',mini=.01,tol=.02)
        d.contour(e=.95)
    return d
def gentiane_fleur(d,cx,cy,R,rot=0,k=1):
    n=5;p=[]
    for i in range(n):
        a=rot+72*i
        for da,r in ((-36,.50),(-27,.63),(-16,.86),(-6,.99),(0,1.08),(6,.99),(16,.86),(27,.63)): t=math.radians(a+da);p.append((cx+R*r*math.cos(t),cy+R*r*k*math.sin(t)))
    p=spline(p,3,True);bloc(d,p,'#2f4fc4')
    for i in range(n):
        a=math.radians(rot+72*i);u=(math.cos(a),math.sin(a));d.pose([forme(*[(cx+R*(r*u[0]-v*u[1]),cy+R*k*(r*u[1]+v*u[0])) for r,v in ((.4,-.08),(.7,-.17),(.96,-.02),(.7,.0))])],'#5474e4');d.ride([(cx+R*.35*u[0],cy+R*.35*k*u[1]),(cx+R*.98*u[0],cy+R*.98*k*u[1])],'#1c2f86',.75,.4)
        b=math.radians(rot+72*i+36);q=(math.cos(b),math.sin(b));d.ride([(cx+R*.2*q[0],cy+R*.2*k*q[1]),(cx+R*.5*q[0],cy+R*.5*k*q[1])],'#1c2f86',.9,.5)
    d.contour(e=1.35);g=ell(cx,cy,R*.33,R*.33*k);bloc(d,g,'#1a2660')
    for i in range(10): a=math.radians(36*i+rot);d.pose([ell(cx+R*.24*math.cos(a),cy+R*.24*k*math.sin(a),R*.045,n=8)],'#7fae5a',mini=.02,tol=.03)
    d.pose([ell(cx,cy,R*.10,R*.10*k)],'#f4f0dc');d.pose([ell(cx,cy,R*.045,n=8)],'#c9b45a',mini=.02);d.contour(e=.9)
def gentiane():
    d=D([],1.5)
    for x,y,a,L,l,c in ((50,90,-177,44,11.5,'#5f9a45'),(50,90,-3,44,11.5,'#4d8439'),(49,91,-146,34,12,'#6fae52'),(51,91,-34,34,12,'#5f9a45'),(48,92.4,-168,30,9.6,'#4d8439'),(52,92.4,-12,30,9.6,'#6fae52')):
        f=feuille(x,y,L,l,a,10);bloc(d,f,c);r=math.radians(a);d.ride([(x,y),(x+L*.9*math.cos(r),y+L*.9*math.sin(r))],'#356028',.9,.4);d.contour(e=1.2)
    # une corolle de profil : la trompette, ses plis
    for T in (lambda x,y:(x,y),):
        tr=forme((44,88),(41,76),(34,60),(27,46),(38,40),(50,42),(55,54),(55,70),(53,86));bloc(d,tr,'#2843ad');d.pose([forme((44,84),(39,68),(31,50),(37,47),(45,66),(48,84))],'#4562d2')
        for p in [[(46,86),(41,66),(33,48)],[(49,87),(48,66),(44,46)],[(51.6,86),(53,68),(52,52)]]: d.ride(p,'#1c2f86',.9,.4)
        d.contour(e=1.5);c=forme((41,80),(43,74),(46,80),(48.6,73),(51,80),(54.6,75),(55,86),(52,93),(45,93),(41.4,87));bloc(d,c,'#4d8439');d.contour(e=1.1)
    gentiane_fleur(d,39,33,27,-90,.86);
    c=forme((66,90),(63,78),(60,66),(64,58),(78,58),(80,68),(75,80),(72,91));bloc(d,c,'#2843ad');d.ride([(69,89),(68,72),(67,62)],'#1c2f86',.8,.4);d.ride([(71,89),(73,74),(74,64)],'#1c2f86',.8,.4);d.contour(e=1.4);c=forme((64,84),(65.6,77),(68,83),(70.6,76.6),(73,83),(75.6,79),(74.6,89),(71,93),(66.6,92));bloc(d,c,'#5f9a45');d.contour(e=1.1)
    gentiane_fleur(d,72,55,21.5,-70,.8);return d
def rc(x,y,w,h): return [(x,y),(x+w,y),(x+w,y+h),(x,y+h)]
def arrondi(x,y,w,h,r):
    r=min(r,w/2,h/2);p=[]
    for cx,cy,a in ((x+w-r,y+r,-90),(x+w-r,y+h-r,0),(x+r,y+h-r,90),(x+r,y+r,180)): p+=[(cx+r*math.cos(math.radians(a+t)),cy+r*math.sin(math.radians(a+t))) for t in range(0,91,15)]
    return p
def piece(d,p,c,e=1.2,ombre=None,clair=None,encre=None):
    """Une pièce : son aplat, une ombre à droite et en bas, un clair en haut à gauche, son trait."""
    bloc(d,p,c);dx,dy=(ombre[1:] if ombre and len(ombre)>1 else (-2,-2))
    if ombre: o=moins(d.sil,[[(x+dx,y+dy) for x,y in q] for q in d.sil]);d.pose(o,ombre[0],clip=False,tol=.08,mini=.3)
    if clair: o=moins(d.sil,[[(x+1.4,y+1.4) for x,y in q] for q in d.sil]);d.pose(o,clair,clip=False,tol=.08,mini=.3)
    d.contour(e=e)
def cadre_final(d,m=3):
    p=[]
    for ps,c,t in d.f: p+=[q for q in ps]
    c=cadrer(p,m);d.f=[([pose_cadre(q,c) for q in ps],a,(t and ((t[0],t[1]*c[0])+tuple(t[2:])))) for ps,a,t in d.f]
    if hasattr(d,'reperes'): d.reperes={k:pose_cadre(v,c) for k,v in d.reperes.items()}
    return d
def baobab():
    """Baobab de Grandidier (Adansonia grandidieri) : un fût lisse, une couronne plate."""
    s=moins(silhouette('Adansonia-0',tol=.1,mini=.5,trous=False),[rc(0,84.5,100,20),rc(0,0,100,25)]);d=D([],1.6)
    t=fusion(forme((44,97),(43,80),(43.4,60),(44,44),(43,34),(39,27),(47,25),(61,25),(60,30),(56,38),(57,60),(59,80),(60,97)),ruban([(45,38),(37,30),(28,24),(19,20)],5.4,1.4),ruban([(48,34),(43,25),(37,17)],4.6,1.4),ruban([(51,34),(51,22),(49,12)],4.4,1.4),ruban([(54,34),(60,24),(67,15)],4.6,1.4),ruban([(55,38),(65,29),(75,23),(84,20)],5.2,1.4),ruban([(33,27),(27,18)],2.2,1),ruban([(69,26.4),(75,16)],2.2,1))
    bloc(d,t,'#b98a68');d.pose([forme((54,97),(53,70),(52,44),(56,30),(63,28),(62,98))],'#94694c');d.pose([ruban([(46.4,92),(46.2,66),(47,44)],1.2,1,2.2)],'#d6aa86')
    for y in (48,56,65,74,83): d.ride([(44,y),(50,y+1.2),(57,y+.2)],'#94694c',.7,.4)
    d.contour(e=1.7)
    random.seed(12)
    for x,y,rx,ry in ((20,18,12,4.6),(35,13,13,5),(50,8.6,14,5),(66,12,13,5),(81,18,12,4.6),(42,20,10,3.6),(60,19.6,10,3.6)):
        b=ell(x,y,rx,ry,n=26);q=[(a+random.uniform(-.5,.5),c+random.uniform(-.6,.6)-(1.2 if i%2 else 0)*(1 if c<y else -1)) for i,(a,c) in enumerate(b)]
        bloc(d,rdp(q,.02),'#5b8a3c');feuillage(d,[ell(x,y-.6,rx-1.4,ry-1.4)],1.55,3.4,1.7,['#9cc05e','#7fab4b','#6a9a42','#4c7733'],int(x),a0=0,dis=180);d.contour([q],1.25)
    return cadre_final(d)
def acacia():
    """Acacia parasol (Vachellia tortilis) : un parasol plat au bout de branches en éventail."""
    d=D([],1.6);B=[ruban([(48,97),(49,82),(47.6,70),(48,62)],7,4.6),ruban([(48,66),(40,54),(27,44),(16,38)],4,1),ruban([(47.6,65),(43,50),(38,38)],3.6,1),ruban([(48.4,66),(53,52),(55,38)],3.6,1),ruban([(49,68),(60,56),(73,46),(86,39)],4,1),ruban([(37,51.4),(29,47),(24,38)],2.2,.8),ruban([(62,54),(66,46),(70,38)],2.2,.8),ruban([(43,50),(48,42),(47,36)],2,.8)]
    t=fusion(*B,[(43.6,97),(45.6,92),(51.4,92),(54,97)]);bloc(d,t,'#7d5a3e');d.pose([ruban([(50.8,97),(51,82),(49.6,68)],3,1.6)],'#5d412c');d.contour(e=1.5)
    random.seed(8)
    for x,y,rx,ry in ((50,38,42,5),(27,35,20,5.4),(73,35.4,20,5.4),(50,31,30,6.4)):
        q=[]
        for i,(a,c) in enumerate(ell(x,y,rx,ry,n=44)): q.append((a+random.uniform(-.7,.7),c+random.uniform(-.5,.5)+(1.3 if i%2 else -.2)*(-1 if c<y else 1)))
        d.sil=[q];d.fond('#5f8c3e');feuillage(d,[ell(x,y-.5,rx-1.6,ry-1.5)],1.75,3,1.4,['#a9c763','#8bb450','#74a045','#567f36'],int(x+y),a0=0,dis=40);
        d.contour([q],1.3 if x!=50 or y>35 else 1.3)
    return cadre_final(d)
def monstera(d,x,y,a,L,c,k=1,sombre='#1f5a38'):
    """Une feuille de faux philodendron : cœur fendu entre les nervures, percé près de la nervure centrale."""
    r=math.radians(a);C,S_=math.cos(r),math.sin(r);T=lambda u,v:(x+u*L*C-v*L*S_*k,y+u*L*S_+v*L*C*k)
    f=spline([T(*p) for p in [(0,0),(-.13,.12),(-.16,.28),(-.05,.43),(.15,.50),(.40,.47),(.64,.36),(.85,.17),(1.02,0),(.85,-.17),(.64,-.36),(.40,-.47),(.15,-.50),(-.05,-.43),(-.16,-.28),(-.13,-.12)]],6,True)
    F=[]
    for sg in (1,-1):
        for u0,v0,u1,v1 in ((.10,.26,-.02,.60),(.24,.25,.24,.62),(.39,.22,.50,.60),(.54,.17,.74,.50),(.69,.11,.94,.34)): F.append([T(u0,sg*v0),T((u0+u1)/2-.022,sg*(v0+v1)/2),T(u1-.045,sg*v1),T(u1+.045,sg*v1),T((u0+u1)/2+.026,sg*(v0+v1)/2)])
        for u,v,an in ((.20,.12,60),(.35,.11,55),(.50,.085,50)): F.append([T(u+.05*math.cos(t)*math.cos(math.radians(an))-.018*math.sin(t)*math.sin(math.radians(an)),sg*(v+.05*math.cos(t)*math.sin(math.radians(an))+.018*math.sin(t)*math.cos(math.radians(an)))) for t in [2*math.pi*i/10 for i in range(10)]])
    g=moins([f],oriente(F));d.sil=g;d.fond(c[0]);d.pose([spline([T(*p) for p in [(0,0),(-.12,-.14),(-.13,-.28),(.0,-.42),(.3,-.47),(.6,-.36),(.98,-.0)]],5,True)],c[1])
    d.ride([T(0,0),T(.5,0),T(.98,0)],sombre,.028*L,.4)
    for sg in (1,-1):
        for u,U,V in ((.03,-.10,.36),(.13,.11,.42),(.27,.34,.42),(.42,.58,.32),(.57,.78,.2)): d.ride([T(u,0),T((u+U)/2-.02,sg*V/2),T(U,sg*V)],sombre,.016*L,.3)
    d.contour(e=1.15)
def plante():
    d=D([],1.5);P=[(50,66,20,18,-140,29),(50,66,79,17,-38,29),(50,66,50,8,-90,30),(50,66,14,46,-196,27),(50,66,85,46,12,27),(50,66,33,37,-125,27),(50,66,66,36,-52,27),(50,66,50,40,-86,26)]
    V=[('#2f7d4b','#3f9259')]*3+[('#38894f','#4c9f62')]*2+[('#3f9259','#58ad6c')]*3
    for x,y,X,Y,a,L in P: t=[(x,y),((x+X)/2+(X-x)*.05,(y+Y)/2-4),(X,Y)];d.trait(t,d.ENCRE,2.6);d.trait(t,'#6fa04a',1.3)
    for (x,y,X,Y,a,L),c in zip(P,V): monstera(d,X,Y,a,L*.92,c,.95)
    d.coupe=len(d.f)
    piece(d,[(31,70),(69,70),(64.4,95),(35.6,95)],'#c9744a',1.5,('#a85a35',-6,0));d.pose([[(35,72),(39,72),(41.6,94),(38.4,94)]],'#dc9068');piece(d,arrondi(28.4,63,43.2,9,1.6),'#d5845a',1.5,('#b3643c',-4,-2));piece(d,arrondi(30,94,40,3.4,1.4),'#b3643c',1.3);return cadre_final(d)
