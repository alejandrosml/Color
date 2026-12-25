# SPDX-License-Identifier: MIT
"""Les objets et les monuments de Color 1.5 ; l'espace d'après la NASA ; voir docs/DESSINS.md.

Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml)."""
import json,pathlib,random
from .moteur import *
from .plantes import bloc,feuillage,rc,arrondi,piece,cadre_final
RACINE=pathlib.Path(__file__).resolve().parents[2]
P1,P2,P3,P4='#efe4cb','#dccfb0','#c3b38f','#a4946f'
def chatendormi():
    """Un chat roux tigré roulé en boule sur son coussin."""
    d=D([],1.6);c=forme((4,76),(10,66),(28,62),(50,61),(74,62),(91,67),(97,77),(90,88),(70,92),(48,93),(24,92),(9,87));piece(d,c,'#8f7cc4',1.6,('#6f5da6',0,-6));d.pose([forme((10,72),(28,65),(50,64),(72,65),(88,71),(70,70),(48,69),(26,70))],'#ab9ada')
    for x,y in ((14,80),(26,86),(40,88.6),(56,89),(72,87),(86,81)): d.pose([ell(x,y,1.5,1.1)],'#cfc4ec')
    c_='#d98a45';s_='#b2632a'
    # la queue fait le tour : elle part de sous la croupe et revient contre les pattes, si bien que rien n'y paraît coupé
    q=[(80,62),(87.6,67),(86,75.6),(76.4,81.8),(62,84.8),(46,85.2),(35,83)];t=fusion(ruban(q,7,7,9),ell(35,83,3.5));bloc(d,t,c_);d.pose([ruban([(x+.4,y+3) for x,y in q],3,2.4,3.6)],'#bd7233')
    for x,y,u,v,_ in le_long(q,17)[5:15:2]: d.ride([(x-v*-4.6,y-u*4.6),(x-u*1.1,y-v*1.1),(x+v*-4.6,y+u*4.6)],s_,2,.5)
    d.contour(e=1.5)
    b=forme((14,66),(15,54),(24,42),(39,33),(56,30),(73,34),(85,45),(89,59),(85,71),(72,78),(50,81),(30,80),(18,75));bloc(d,b,c_)
    d.pose([forme((20,72),(36,77),(56,77),(76,72),(88,58),(90,74),(66,84),(30,84),(16,78))],'#bd7233');d.pose([forme((30,42),(42,35),(56,33),(68,35),(56,38),(42,41),(32,48))],'#eaa865')
    for p in [[(45,32),(47,40),(44,48)],[(54,30.4),(57,39),(55,49)],[(63,31.4),(67,40),(66,50)],[(72,34),(76,42),(76,52)],[(80,40),(83.6,48),(83,57)],[(86.6,50),(87,58),(84,65)]]: d.ride(p,s_,2.6,.25)
    q=forme((58,58),(68,52),(79,55),(84,64),(81,73),(70,77),(60,74),(55,66));d.pose([q],'#e09651');d.ride([(58,60),(66,53.4),(76,54.4)],s_,1.1,.4)
    for p in [[(68,54),(71,60),(69,66)],[(75,55),(78,61),(76,67)]]: d.ride(p,s_,1.9,.25)
    d.poils(forme((22,48),(40,38),(58,34),(74,40),(84,52),(80,54),(60,50),(44,54),(40,70),(48,78),(30,76)),lambda x,y:-10+(x-30)*1.4,3.1,['#c06f30','#f3bd85','#c06f30'],4.8,.6)
    d.contour(e=1.7)
    # la patte sous le menton
    p=forme((16,72),(22,70),(32,72),(40,75),(41,79),(35,81.4),(24,80.6),(16,78));bloc(d,p,'#fbefdc');d.contour(e=1.4)
    for x in (36.6,38.8): d.trait([(x,77.2),(x+1.6,79.4)],e=.7)
    # la tête : oreilles, M du front, yeux clos
    for q,i in ((forme((12,53),(9.4,41),(11.4,38.6),(20,44),(23,50)),forme((13,49.6),(11.6,42.4),(17,46.4),(18,49.4))),(forme((28,48.4),(34,38.6),(36.6,38.4),(39.4,48),(38,56)),forme((31,48),(34.8,42),(36.8,49),(35.4,52.6)))):
        bloc(d,q,'#cf7f3b');d.pose([i],'#efb3a0');d.contour(e=1.4)
    f=forme((9.6,60),(11.6,52),(18,46.6),(26,45.4),(34,48),(39.6,54.6),(40.4,63),(36.6,71),(28,75.4),(19,74.4),(12,69));bloc(d,f,'#e09651');d.pose([forme((16.6,66),(20.6,62),(25,62.4),(29.4,62.4),(33,67),(30.6,73),(25,75.6),(19.4,73.4))],'#fbefdc');d.pose([forme((33,52),(41,56),(41,66),(35,73),(37,63))],'#c97a37')
    for p,e in (([(25,46),(25.2,50),(25,54)],1.5),([(20,47),(21,51),(22.4,54)],1.4),([(30,46.8),(29.4,51),(28,54.4)],1.4),([(10,58.6),(13.6,59.4),(16,61)],1.3),([(10.4,63.4),(13.6,63.4),(15.6,64)],1.2),([(39.8,59.6),(36.6,60.6),(34.4,62)],1.3),([(39.6,65),(36.4,65),(34.6,65.6)],1.2)): d.ride(p,s_,e,.3)
    d.contour(e=1.6)
    for p in ([(15.6,59.6),(18.4,61.8),(21.6,60.6)],[(28.6,60.6),(32,61.6),(34.6,59)]): d.trait(p,e=1.1)
    d.pose([forme((23.2,64),(25,63.4),(26.8,64),(25.6,65.8),(24.4,65.8))],'#d9766a',clip=False);d.trait([(25,65.8),(25,67.6)],e=.7);d.trait([(22,68.2),(23.6,68.8),(25,67.6),(26.4,68.8),(28,68)],e=.7)
    for p in [[(20,66.6),(13,65.6),(6.6,66.6)],[(20,68),(13.4,69),(7.6,71.4)],[(30,66.4),(37,65),(43,65.4)],[(30,67.8),(37,68.6),(42.4,70.6)]]: d.trait(p,'#8a6a4c',.42)
    return cadre_final(d)
def comete():
    """Une comète : le noyau dans sa chevelure verdâtre, la queue de poussière courbe et large, la queue de gaz bleue et droite, à l'opposé du Soleil."""
    d=D([],1.2);n=(76,24)
    B=lambda a,L,l,cb,c:d.f.append(([rdp(meche(n[0],n[1],a,L,l,cb),.08)],c,None))
    for a,L,l,cb in ((127,86,17,-7),(134,96,18,-8),(141,99,17,-8),(120,70,14,-6)): B(a,L,l,cb,'#fbe7b4')
    for a,L,l,cb in ((124,66,9,-6),(130,84,10,-7),(137,90,10,-8),(143,82,8,-7)): B(a,L,l,cb,'#f9d582')
    for a,L,l,cb in ((127,58,5,-5),(133,72,5.4,-6),(139,74,5,-7)): B(a,L,l,cb,'#fff3d2')
    for a,L,l,cb,c in ((148,101,8,0,'#8fcaf5'),(151,84,6,0,'#a9d8fa'),(145.6,78,5,0,'#a9d8fa'),(148,88,3.4,0,'#dcf1fe')): B(a,L,l,cb,c)
    for r,co in ((16,'#dff5e6'),(12,'#b9e8cd'),(8,'#eafcf1')): d.f.append(([ell(*n,r)],co,None))
    d.f.append(([ell(*n,16)],None,('#7ec9a4',.9,1)));q=forme((71.6,24.6),(72.6,20.6),(76,19.4),(79.6,20.4),(81,23.6),(79.4,27.4),(76,28.6),(72.8,27.6));piece(d,q,'#8d8f96',1.3,('#6b6d75',-1.4,-1.4));d.pose([ell(74.6,23,1.1),ell(78,25,.9),ell(76.4,21.4,.6)],'#6b6d75',mini=.05)
    return cadre_final(d)
def astronaute():
    """Un astronaute en sortie dans l'espace, avec le scaphandre des sorties de la NASA (photos NASA, domaine public) :
    casque à visière dorée, lampes, sac dorsal, module de commande sur la poitrine, bandes rouges, gants gris."""
    d=D([],1.5);B='#f6f5f0';O='#cfd3d6'
    piece(d,arrondi(27,22,48,40,7),'#e4e5e3',1.6,('#c3c8cc',-4,-3));d.pose([rc(27,40,48,2.6)],'#d24a3a')
    def membre(pts,w,cl=B,anneaux=(),rouge=None):
        r=ruban(pts,w[0],w[1],w[2]);piece(d,r,cl,1.6,(O,-2.2,-1.4));q=le_long(pts,41)
        for t in anneaux:
            x,y,u,v,_=q[int(t*40)];h=w[0]*.62;d.ride([(x-v*h,y+u*h),(x+u*1.2,y+v*1.2),(x+v*h,y-u*h)],'#b4babf',.9,.6)
        if rouge is not None:
            x,y,u,v,_=q[int(rouge*40)];h=w[0];d.pose([ruban([(x-v*h,y+u*h),(x+v*h,y-u*h)],2.2)],'#d24a3a')
    # jambes : genoux pliés, bottes
    membre([(44,62),(40,72),(43,84)],(13,11,13.4),B,(.25,.5,.72),.40);membre([(58,62),(65,71),(63,84)],(13,11,13.4),B,(.25,.5,.72),.40)
    for q in (forme((36.6,83),(48,82),(50,88),(48.6,92.6),(39,94),(31.6,93.4),(31.4,90),(36,87.6)),forme((57,82.6),(68.4,83),(69,88),(74.4,90.4),(74,93.6),(66,94),(57.6,92.6),(56,88))): piece(d,q,'#e4e5e3',1.5,('#b4babf',0,-3))
    # bras gauche levé qui salue, bras droit
    membre([(66,38),(77,37),(83,26),(85,17)],(12,9.4,11.6),B,(.3,.5,.75),.62);membre([(35,38),(25,44),(20,54),(23,63)],(12,9.4,11.6),B,(.3,.5,.75),.6)
    G='#8a9299'
    for f in ([(82.4,12),(79.6,6)],[(84.6,11),(83.6,3.4)],[(87.4,11),(88,3.6)],[(89.6,12.4),(92.4,6)],[(81.4,15),(76.6,12)]): r=fusion(ruban(f,3.6,3.2),ell(*f[-1],1.7));piece(d,r,G,1.1)
    piece(d,forme((80.4,18),(80,12.4),(84,9.6),(89,10.4),(91,14.6),(89.4,19)),G,1.3,('#69727a',-1.4,-1.4));piece(d,[(79.6,16.8),(91,18.6),(90.4,21.6),(79,19.8)],'#d9dcdd',1.1)
    piece(d,forme((19.4,64),(27.4,62.4),(29.6,68),(27,74),(22.4,75.4),(18.6,71)),G,1.3,('#69727a',-1.4,-1.4));d.trait([(23.4,75),(23.6,70.6)],e=.8);d.trait([(26,74.2),(25.8,70)],e=.8);piece(d,[(17.4,62.6),(28,60.4),(28.6,63.6),(18.2,65.8)],'#d9dcdd',1.1)
    # torse, module de commande, ceinture
    t=forme((36,34),(50,31),(65,34),(68.6,46),(66.6,60),(58,66.4),(44,66.4),(35.4,60),(33,46));piece(d,t,B,1.6,(O,-4,-2.4));d.pose([rc(30,61.4,42,2.2)],'#b4babf')
    piece(d,arrondi(40.6,42.6,21,14.4,2),'#e4e5e3',1.3,('#c3c8cc',-1.6,-1.6));piece(d,arrondi(43,45,8,4.4,.8),'#2f3f52',.8);d.pose([rc(44,46.4,4.4,.8)],'#7fd3f0');d.pose([rc(44,48,2.8,.7)],'#7fd3f0')
    for x,y,c,r in ((54.4,46.8,'#d24a3a',1.3),(58.4,46.8,'#e2b53a',1.3),(44.8,53.2,'#8a9299',1.4),(49.4,53.2,'#8a9299',1.4),(54,53.2,'#8a9299',1.4),(58.4,53.2,'#3f8f5f',1.2)): piece(d,ell(x,y,r),c,.7)
    d.trait([(39.4,48),(35.6,44),(37,37.6)],'#8a9299',1.4);d.trait([(62.6,50),(66.4,45),(64,38)],'#8a9299',1.4)
    # casque, visière dorée, lampes
    for x in (29,68.4): piece(d,arrondi(x,12.4,4.6,10,1.4),'#5b6670',1.2);d.pose([ell(x+2.3,15.4,1.5,1.5)],'#fdf0b4')
    piece(d,ell(51,20.6,17.8,17),B,1.7,(O,-3,-2.4));piece(d,forme((36.6,33.4),(51,36.6),(65.4,33.4),(64,38),(51,40.6),(38,38)),'#d9dcdd',1.3)
    v=forme((37.4,21),(39.4,12.4),(46,8.4),(56,8.4),(62.6,12.4),(64.6,21),(61,28.8),(51,32),(41,28.8));piece(d,v,'#d99a2b',1.6);d.pose([forme((37,22),(44,25),(54,24.6),(65,20),(62,30),(51,33),(40,30))],'#a96e1c');d.pose([forme((41,17),(44,11.6),(50,10),(47,13.6),(44,19.6),(42,21.6))],'#f9dc95');d.pose([ell(58.6,14,1.8,2.6,-35)],'#f9dc95')
    return cadre_final(d)
def satellite():
    """Un satellite d'observation : corps habillé de feuille dorée, panneaux solaires, antenne parabolique, instrument (d'après les vues de Sentinel-6, NASA/JPL)."""
    d=D([],1.5);f=lambda x,y:(50+(x-50)*.94+(y-50)*.34,50+(x-50)*.34*-1+(y-50)*.94);Q=lambda p:[f(*q) for q in p]
    for sg in (-1,1):
        X=lambda x:50+sg*x;piece(d,Q([(X(12),47.6),(X(18),47.6),(X(18),52.4),(X(12),52.4)]),'#9aa4ad',1.3)
        P=[(X(18),36),(X(50),36),(X(50),64),(X(18),64)];piece(d,Q(P),'#2c4a94',1.7);
        for i in range(4):
            for j in range(4): a,b=19.3+i*7.8,37.4+j*6.75;d.pose([Q([(X(a),b),(X(a+6.6),b),(X(a+6.6),b+5.4),(X(a),b+5.4)])],'#3a63bd' if (i+j)%2 else '#3357ab',mini=.1);d.pose([Q([(X(a),b),(X(a+3.2),b),(X(a),b+3)])],'#5e86d8',mini=.05)
        d.trait(Q([(X(34),36),(X(34),64)]),'#c9ced3',1.2)
    c=Q([(38,32),(62,32),(62,68),(38,68)]);piece(d,c,'#e0a92e',1.8);cote=Q([(56,32),(62,32),(62,68),(56,68)]);d.pose([cote],'#b27d18')
    random.seed(4)
    for x,y in semis([c],5,3): a,b=random.uniform(-2.4,2.4),random.uniform(-2,2);d.pose([[(x-2,y-1),(x+1.6+a*.3,y-2+b*.3),(x+a,y+2)]],random.choice(['#f6cf62','#c98f1f','#f9e08f']),mini=.05)
    d.contour(e=1.8)
    piece(d,Q(arrondi(43,39,14,11,1.4)),'#dfe3e6',1.3,('#b9c0c6',-1.4,-1.4));piece(d,Q(ell(50,44.5,3.8)),'#2f3f52',1.1);d.pose([Q(ell(49,43.4,1.3))],'#7fb8e8')
    for x in (43.6,48.4,53.2): piece(d,Q(rc(x,55,3.4,6)),'#dfe3e6',.9)
    piece(d,Q([(49,32),(51,32),(51,22),(49,22)]),'#9aa4ad',1.2);piece(d,Q(forme((34,12),(42,20),(50,23.4),(58,20),(66,12),(50,14.6))),'#f1f3f4',1.6,('#c3c8cc',-3,-3));p=Q(ell(50,12,16,3.4));piece(d,p,'#dfe3e6',1.5);d.pose([Q(ell(50,12.6,11,2))],'#b9c0c6');d.trait(Q([(42,12.4),(50,5),(58,12.4)]),e=1.1);piece(d,Q(ell(50,5,1.9)),'#d24a3a',1)
    piece(d,Q(forme((43,68),(57,68),(54,75),(46,75))),'#9aa4ad',1.4,('#7d8891',-2,0));d.trait(Q([(60,68),(66,79)]),e=1.2);piece(d,Q(ell(66.6,80,1.3)),'#e2b53a',.9)
    return cadre_final(d)
def botte():
    """Une grosse balle ronde de paille, enroulée, dans son filet."""
    d=D([],1.6);c=fusion(ell(38,52,30,31),[(38,21),(68,22),(68,83),(38,83)],ell(68,52.5,20,30.5));bloc(d,c,'#e2b851');d.pose([forme((40,66),(66,70),(90,58),(90,88),(40,88))],'#c1923a');d.pose([forme((40,20),(66,21),(82,32),(66,29),(44,27))],'#f3d680')
    random.seed(5)
    for k in range(120):
        y=random.uniform(24,81);x=random.uniform(46,80);w=random.uniform(4,9);k2=6*math.sqrt(max(0,1-((y-52)/31)**2));d.ride([(x,y),(x+w*.5,y+random.uniform(-.8,.8)),(x+w,y+random.uniform(-1,1))],random.choice(['#a87a2a','#f7e29d','#c99a3e','#8f661f']),random.uniform(.6,1),.4)
    for x in (52,60,68,76): d.ride([(x+1-0,21.6+max(0,(x-68)*.5)),(x+11*math.sqrt(1)*.9,52),(x+1,83-max(0,(x-68)*.5))],'#f6ecca',.6,.8)
    d.contour(e=1.8);f=ell(38,52,30,31,n=60);bloc(d,f,'#efca6b');d.pose([forme((8,56),(20,76),(40,82),(66,64),(66,86),(8,86))],'#d9ac49')
    # la spirale de l'enroulement, en brins
    for k in range(520):
        t=(k+random.random())/520;a=t*2*math.pi*6.2;r=1.5+27.4*t;L=random.uniform(5,11)/max(6,r);w=random.uniform(-1.3,1.3);P=[(38+(r+w+(random.uniform(-.7,.7)))*math.cos(a+u*L),52+(r+w)*1.03*math.sin(a+u*L)) for u in (0,.5,1)];d.ride(P,random.choice(['#b98a30','#f9e6a6','#d0a040','#96691f','#f9e6a6','#c99a3e']),random.uniform(.5,1.05),.35)
    sp=[(38+(2+4.7*a/(2*math.pi))*math.cos(a),52+(2+4.7*a/(2*math.pi))*1.03*math.sin(a)) for a in [i*.3 for i in range(118)]];d.ride(sp[1:],'#8f661f',.95,.8);d.contour(e=1.8)
    for p in ([(24,82),(15,86)],[(20,82.6),(27,86.4)],[(48,83),(57,86.6)],[(62,83.4),(55,86.4)],[(72,82),(83,85.6)]): d.trait(p,d.ENCRE,2.1);d.trait(p,'#efca6b',1.0)
    return cadre_final(d)
def arcdetriomphe():
    """L'Arc de triomphe de l'Étoile (1836) : attique à boucliers, frise, bas-reliefs, Renommées aux écoinçons, quatre groupes sculptés, voûte à caissons."""
    d=D([],1.5)
    piece(d,rc(5,92,90,4.5),P2,1.4);piece(d,rc(9,33,82,59),P1,1.6,(P2,-3,0))
    # la voûte vue de face : l'intérieur, les caissons, le ciel au bout
    R=15.2;Y=55
    arc=[(50+R*math.cos(math.radians(t)),Y+R*math.sin(math.radians(t))) for t in range(180,361,9)];o=[(50-R,92)]+arc+[(50+R,92)]
    r=9.4;arc2=[(51.6+r*math.cos(math.radians(t)),59+r*math.sin(math.radians(t))) for t in range(180,361,12)];o2=[(51.6-r,92)]+arc2+[(51.6+r,92)]
    piece(d,[(50-R-2.2,92)]+[(50+(R+2.2)*math.cos(math.radians(t)),Y+(R+2.2)*math.sin(math.radians(t))) for t in range(180,361,9)]+[(50+R+2.2,92)],P2,1.1)
    bloc(d,o,P3);
    for k in range(9):
        a=math.radians(180+20*(k+.5));
        for q in (.70,.87):
            x,y=50+1.0*(1-q)+R*q*math.cos(a),Y+2*(1-q)+R*q*math.sin(a);d.pose([ell(x,y,1.35,1.2)],P4,mini=.05)
    d.contour(e=1.4);bloc(d,o2,'#bfe3f4');d.pose([ell(47,66,5,1.8),ell(55,72,5,1.6)],'#ffffff');d.contour(e=1.1);d.pose([forme((49.4,92),(50,88),(51.6,85.4),(53.2,88),(53.8,92))],'#f0b13a',clip=False)
    # corniches, frise de personnages, attique
    piece(d,rc(5.5,29,89,4.4),P2,1.4);piece(d,rc(8.4,21,83.2,8),P1,1.3)
    for k in range(27): x=11+2.95*k;d.pose([ell(x,23.6,.75),forme((x-1.1,28.6),(x-.9,25.4),(x,24.6),(x+.9,25.4),(x+1.1,28.6))],P4,clip=False,mini=.05)
    piece(d,rc(4.5,17.4,91,3.8),P2,1.4);piece(d,rc(9,6.6,82,10.8),P1,1.5,(P2,-2,0));piece(d,rc(7,3.6,86,3.2),P2,1.3)
    for k in range(9): x=14.5+8.875*k;piece(d,ell(x,12,2.5),P2,.9);d.pose([ell(x,12,1.3)],P4);d.trait([(x+4.4,7.6),(x+4.4,16.8)],P3,.8) if k<8 else None
    for sg in (-1,1):
        X=lambda x:50+sg*x;Q=lambda x0,y,x1,h:[(X(x0),y),(X(x1),y),(X(x1),y+h),(X(x0),y+h)]
        # bas-relief, Renommée, groupe sculpté sur son socle
        piece(d,Q(22,37,38,9.4),P2,1.1);d.pose([forme((X(23.6+3.4*k),46),(X(24+3.4*k),41.4),(X(25+3.4*k),39.4),(X(26+3.4*k),41.4),(X(26.6+3.4*k),46)) for k in range(4)],P4);d.contour(e=1.1)
        w=forme((X(4),37),(X(9),35.4),(X(15),37.4),(X(17.6,),43),(X(18.4),50),(X(16),47.4),(X(13),42),(X(8),39.4));piece(d,w,P2,.8);d.ride([(X(6),36.8),(X(12),38.2),(X(16.6),45)],P4,.9)
        piece(d,Q(21,49.6,39,1.8),P2,.9);piece(d,Q(22,82,38,10),P2,1.2);d.pose([Q(24,84.6,36,4.6)],P3)
        def fig(x,y0,y1,l,c):
            b=forme((X(x-l),y1),(X(x-l*.8),(y0+y1)/2+1),(X(x-l*.9),y0+3.4),(X(x),y0+1.8),(X(x+l*.9),y0+3.4),(X(x+l*.8),(y0+y1)/2+1),(X(x+l),y1));piece(d,b,c,.8);d.ride([(X(x-l*.3),y0+5),(X(x-l*.4),y1-.6)],P4,.6);d.ride([(X(x+l*.4),y0+5),(X(x+l*.3),y1-.6)],P4,.6);piece(d,ell(X(x),y0,1.55,1.8),c,.75)
        piece(d,forme((X(30),60),(X(25),52.6),(X(22.4),53.4),(X(23.6),58.6),(X(28),64)),P2,.8);piece(d,forme((X(30),60),(X(35),52.6),(X(37.6),53.4),(X(36.4),58.6),(X(32),64)),P2,.8)
        fig(30,57,82,3.4,P2);fig(25.6,66,82,2.7,P1);fig(34.4,66,82,2.7,P1);fig(30,70.4,82,2.7,P2)
    return cadre_final(d)
def wallace():
    """Une fontaine Wallace (1872) : socle, bassin, quatre cariatides qui portent le dôme à écailles et dauphins, le filet d'eau au milieu."""
    d=D([],1.5);V,F,C='#2f6b4a','#1f4f36','#4f9068'
    piece(d,arrondi(27,92,46,5,1),V,1.5,(F,0,-2));piece(d,[(32,86),(68,86),(70,92),(30,92)],V,1.4,(F,-3,0))
    s=[(36,64),(64,64),(62.6,70),(62.6,80),(66,86),(34,86),(37.4,80),(37.4,70)];piece(d,s,V,1.5,(F,-4,0))
    for x0,x1 in ((39.6,45.6),(47,53),(54.4,60.4)): piece(d,rc(x0,69,x1-x0,12),F,.9);d.pose([forme(((x0+x1)/2-1.4,79),((x0+x1)/2-1.9,75),((x0+x1)/2,71),((x0+x1)/2+1.9,75),((x0+x1)/2+1.4,79))],C)
    for sg in (-1,1): X=lambda x:50+sg*x;piece(d,forme((X(12),84),(X(16),78),(X(15),72),(X(18),68),(X(16.6),76),(X(18.6),84)),V,1.1)
    piece(d,forme((31,60),(69,60),(68,63.4),(62,66.4),(38,66.4),(32,63.4)),V,1.5,(F,0,-2));d.pose([ell(50,60.6,17,1.2)],'#8fd0ea',clip=False)
    piece(d,rc(33,27,34,33),F,1.2);d.pose([ruban([(50,30),(50,59)],1.1,1.6)],'#9bd8f0');d.pose([ell(50,59,3,1)],'#d5f0fa',clip=False)
    def cariatide(x,k,fond):
        q=fusion(forme((x-3*k,59.6),(x-3.3*k,50),(x-2.6*k,43),(x-3*k,37),(x-2*k,33.6),(x+2*k,33.6),(x+3*k,37),(x+2.6*k,43),(x+3.3*k,50),(x+3*k,59.6)),ell(x,31,1.9,2.3));piece(d,q,fond,1.15)
        for dx in (-1.6,-.2,1.3): d.ride([(x+dx*k*.8,43),(x+dx*k*1.2,51),(x+dx*k*1.3,59)],F,.6)
        d.ride([(x-2.6*k,42.6),(x,44),(x+2.6*k,42.6)],F,.8);d.pose([ell(x-.6,30.4,.5,n=8),ell(x+.8,30.4,.5,n=8)],F,mini=.02);d.pose([ruban([(x-2.2*k,36),(x-2.6*k,46),(x-2.6*k,57)],.5,.4,.8)],'#79b28e')
    cariatide(36.4,1,V);cariatide(63.6,1,V);cariatide(44.6,.92,C);cariatide(55.4,.92,C)
    piece(d,arrondi(29.6,24.6,40.8,4.4,1),V,1.4,(F,0,-1.6))
    o=forme((31,24.6),(33,17.6),(40,12.4),(50,10.4),(60,12.4),(67,17.6),(69,24.6));piece(d,[(31,24.6)]+[p for p in o if p[1]<24.6 and p[0]>31 and p[0]<69]+[(69,24.6)] if 0 else [(31,24.6)]+spline([(31,24.6),(33,17.6),(40,12.4),(50,10.4),(60,12.4),(67,17.6),(69,24.6)],6),V,1.5,(F,-4,0))
    for j in range(4):
        for i in range(12): x=33+3.1*i+(j%2)*1.5;y=22.4-2.8*j;d.ride([(x-1.5,y),(x,y+1.4),(x+1.5,y)],F if x>48 else '#17402b',.6,.5)
    for sg in (-1,1): X=lambda x:50+sg*x;piece(d,forme((X(17),21),(X(20),16.6),(X(19.6),12.4),(X(22.6),11.4),(X(23),17),(X(20.4),22)),V,1.1);d.pose([ell(X(20.6),16.4,.5,n=8)],F,mini=.02)
    piece(d,forme((46.6,10.6),(47.6,7.4),(49,6),(49.4,3),(50,1),(50.6,3),(51,6),(52.4,7.4),(53.4,10.6)),V,1.3);piece(d,ell(50,7.4,1.6),C,.8);return cadre_final(d)
def morris():
    """Une colonne Morris : dôme à feuilles, tête de lion et corniche, affiches de spectacles inventés."""
    d=D([],1.5);V,F,C='#2f6b4a','#1f4f36','#4f9068'
    piece(d,arrondi(25,92.4,50,4.6,1),V,1.5,(F,0,-2));piece(d,rc(27.6,86,44.8,6.6),V,1.4,(F,-4,0));piece(d,rc(29,31,42,55),'#efe7d3',1.6,('#d6cbb0',-4,0))
    def affiche(x,y,w,h,c,motif):
        bloc(d,rc(x,y,w,h),c);motif();d.contour(e=.9)
    def m1(): d.pose([ell(38.6,45,6,6)],'#f3c948');d.pose([rc(31,52,15,3.6)],'#7c2f2a');[d.pose([rc(33,57+2*k,11-2*k,.9)],'#f6e6c6',mini=.05) for k in range(3)];d.pose([forme((35,49),(36,43),(38.6,40),(41.4,43),(42.2,49))],'#7c2f2a')
    def m2(): d.pose([forme((49.6,52),(53,45),(57,49),(60.6,42),(64.4,52))],'#2c4a7c');d.pose([ell(62,38,2,2)],'#fdf0b4');[d.pose([rc(50,54+2*k,12-3*k,.9)],'#f1f3f4',mini=.05) for k in range(2)]
    def m3(): d.pose([forme((33,80),(36,70),(40,67),(44,72),(46,80))],'#4f8f5c');d.pose([rc(33,64.6,11,1.4)],'#2f4f36')
    def m4():
        for k in range(3): d.pose([ell(52.4+4.4*k,68,1.9)],['#f3c948','#e2574c','#6fb3e0'][k])
        d.pose([rc(50.6,73,14,2.2)],'#5a3d78');[d.pose([rc(50.6,77+2*k,10+2*k,.9)],'#5a3d78',mini=.05) for k in range(3)]
    affiche(30.4,34,15.6,28,'#d9574c',m1);affiche(48.6,34,16.8,24,'#7fb6de',m2);affiche(31.4,63.4,14.6,19,'#cfe6b8',m3);affiche(48.6,60.4,16.8,23.4,'#e6d8f2',m4)
    d.pose([rc(66.6,32,4.4,54)],'#c9bd9f',clip=False);d.trait([(71,31),(71,86)],e=1.6)
    piece(d,rc(27,26,46,5.6),V,1.4,(F,-4,0));[d.pose([ell(31+4.75*k,28.8,1.1,1.5)],C) for k in range(9)];piece(d,arrondi(23.4,21.6,53.2,4.6,1),V,1.5,(F,0,-2))
    for k in range(6): x=28+8.8*k;piece(d,forme((x-2,21.6),(x-1.6,18.4),(x,16.4),(x+1.6,18.4),(x+2,21.6)),C,1)
    o=[(28,21.4)]+spline([(28,21.4),(30.6,13.6),(38,7.4),(50,5),(62,7.4),(69.4,13.6),(72,21.4)],6);piece(d,o,V,1.5,(F,-5,0))
    for sx in (-15,-8.4,0,8.4,15): d.ride([(50+sx*.24,5.4),(50+sx*.86,11),(50+sx*1.18,21.4)],F,1.1,.6);
    d.pose([ruban([(36,18),(39,11),(45,7.4)],.8,.8,1.8)],'#79b28e');piece(d,forme((47,5.6),(48.4,3.6),(50,.6),(51.6,3.6),(53,5.6)),V,1.2);return cadre_final(d)
def ferme():
    """Une ferme : murs de pierre enduits, tuiles, volets, glycine, cheminée qui fume."""
    d=D([],1.5);random.seed(3)
    piece(d,rc(69,13,9.6,18),'#c9a98a',1.4,('#a98767',-2,0));piece(d,rc(67.4,10.4,12.8,3.4),'#a5573a',1.2);[piece(d,rc(69.4+4.4*k,6,3.4,4.6),'#b8623f',1) for k in range(2)]
    m=rc(8,46,84,44);piece(d,m,'#f1e4c6',1.7,('#dccba4',-3,0))
    # pierres apparentes : chaînes d'angle, soubassement
    for x0,sg in ((8,1),(92,-1)):
        for k in range(8): w=7 if k%2 else 4.6;piece(d,rc(x0 if sg>0 else x0-w,46.8+5.4*k,w,5),['#d8c7a2','#c9b68c','#e0d2b2'][k%3],.7)
    for k in range(17): x=13+4.4*k;piece(d,arrondi(x,84.6+(k%2)*.4,4.2,5.2,1),['#cdbb94','#bda97f','#d8c7a2'][k%3],.6)
    for x,y,w in ((38,51,5),(62,79,5),(26,79,4),(54,50,4),(86,60,4),(35,72,4)): d.pose([arrondi(x,y,w,1.8,.8)],'#d8c7a2',clip=False)
    # toit de tuiles canal
    t=[(3,47.6),(15,20.6),(85,20.6),(97,47.6)];bloc(d,t,'#b5532f')
    for j in range(7):
        y=21.4+3.8*j;a=15-12*(y-20.6)/27;n=22
        for i in range(n+1): x=a+(100-2*a)*(i+(j%2)*.5)/n;w=(100-2*a)/n;d.pose([[(x-w*.44,y),(x-w*.44,y+2.6),(x-w*.2,y+3.7),(x+w*.2,y+3.7),(x+w*.44,y+2.6),(x+w*.44,y)]],random.choice(['#cf6d42','#c4613a','#d9804f','#ba5933']),mini=.1);d.ride([(x-w*.44,y+2.6),(x,y+4.1),(x+w*.44,y+2.6)],'#7f341c',.55,.6)
    d.contour(e=1.7);piece(d,arrondi(13.6,18.4,72.8,3.6,1.6),'#cf6d42',1.3)
    def fen(x,y,w=11,h=13):
        for q in (x-6.4,x+w+.8): piece(d,rc(q,y-.4,5.6,h+.8),'#6f94b3',1,('#54799a',-1,0));[d.trait([(q+.8,y+1.6+2.2*k),(q+4.8,y+1.6+2.2*k)],'#54799a',.5) for k in range(5)]
        piece(d,rc(x,y,w,h),'#f7f3e8',1.1);
        for i in range(2):
            for j in range(3): d.pose([rc(x+.9+i*(w-1)/2,y+.9+j*(h-1)/3,(w-1)/2-.8,(h-1)/3-.8)],'#a9d6ee',mini=.05);d.pose([[(x+.9+i*(w-1)/2,y+.9+j*(h-1)/3),(x+3.4+i*(w-1)/2,y+.9+j*(h-1)/3),(x+.9+i*(w-1)/2,y+3+j*(h-1)/3)]],'#dcf1fb',mini=.05)
        piece(d,rc(x-1.4,y+h,w+2.8,2),'#cdbb94',.9)
        for k in range(6): a,b=x-.2+k*2.3,y+h-.6+(k%2)*.8;d.pose([ell(a,b+1.2,1.6,1.1)],'#4f8f45',clip=False);d.pose([ell(a,b,1.25)],'#e2453b' if k%2 else '#f08aa0',clip=False)
    fen(22,56);fen(69,56)
    p=[(43.6,90),(43.6,62),(45,58),(50,55.6),(55,58),(56.4,62),(56.4,90)];piece(d,[(41.4,90),(41.4,61),(43.4,56),(50,53),(56.6,56),(58.6,61),(58.6,90)],'#d8c7a2',1.1);piece(d,p,'#3f7f5c',1.3,('#2f6246',-2,0));[d.trait([(x,58.4),(x,89)],'#2f6246',.6) for x in (47.4,50.6,53.6)];d.trait([(43.8,70),(56.2,70)],'#2f6246',.7);d.f.append(([ell(54,75,.9)],'#f0c04a',None))
    # glycine au coin, pas de porte
    g=[(12,90),(11.4,76),(12.4,64),(18,53),(30,50),(41,51)];d.trait(g,'#6d4a30',1.5);feuillage(d,[ruban(g[1:],6,4,8)],1.5,3.2,1.7,['#9cc05e','#7fab4b','#5f9440','#4c7d36'],3,a0=70,dis=140)
    for x,y in ((14,63),(19,56),(27,53.6),(35,53),(10,74)): d.f.append(([ell(x+.6*(k%2),y+1.7*k,1.7-.32*k,1.1) for k in range(4)],'#a27fd0',None))
    piece(d,arrondi(39,89.6,22,3,1),'#bda97f',1.1);return cadre_final(d)
def epouvantail():
    """Un épouvantail : perches croisées, chapeau de paille, chemise à carreaux rapiécée, salopette, paille aux manches, un oiseau pas farouche."""
    d=D([],1.5);random.seed(7);J=['#efca6b','#d9ac49','#f7e29d','#c1923a']
    piece(d,rc(47.6,70,4.8,27),'#8a6243',1.4,('#694730',-1.6,0));piece(d,rc(4,40.4,92,4),'#8a6243',1.4,('#694730',0,-1.4))
    def paille(x,y,a,n,L,ouv):
        for k in range(n): p=meche(x,y+random.uniform(-3,3)*(1 if abs(math.cos(math.radians(a)))>.5 else 0),a+random.uniform(-ouv,ouv),L*random.uniform(.8,1.15),2.2);d.sil=[p];d.fond(random.choice(J));d.contour(e=.75)
    paille(11,42.6,180,9,10,34);paille(89,42.6,0,9,10,34);paille(43,80,96,8,10,24);paille(57,80,84,8,10,24)
    # chemise à carreaux
    m=[(10,37),(30,34),(40,31),(60,31),(70,34),(90,37),(91,48),(70,49),(67,62),(67,72),(33,72),(33,62),(30,49),(9,48)];bloc(d,m,'#cf4338')
    for x in range(12,92,8): d.pose([rc(x,28,2.6,50)],'#9e2f2a')
    for y in range(33,74,8): d.pose([rc(4,y,92,2.6)],'#9e2f2a')
    for x in range(12,92,8):
        for y in range(33,74,8): d.pose([rc(x,y,2.6,2.6)],'#6f1f20',mini=.05)
        d.pose([rc(x+4.6,28,.7,50)],'#f0b7a4',mini=.05)
    d.contour(e=1.7);d.trait([(30,49),(32,40)],e=1);d.trait([(70,49),(68,40)],e=1)
    # salopette
    s_=[(38,48),(62,48),(63,60),(69,62),(70,82),(53,83),(50,74),(47,83),(30,82),(31,62),(37,60)];piece(d,s_,'#4a78a8',1.6,('#39618c',-3,0))
    for x0,x1 in ((40,38),(60,62)): r=ruban([(x0,49),(x1,31.6)],3.4);piece(d,r,'#4a78a8',1.1);d.f.append(([ell(x0,50.4,1.3)],'#f0c04a',None))
    piece(d,arrondi(43,53,14,9,1),'#5d8cbc',1.1);piece(d,[(56,66),(66,65),(66.6,75),(57,76)],'#e0a92e',1);[d.trait(q,'#fdf0b4',.6) for q in ([(57,67.4),(65,66.6)],[(65.4,67),(65.8,74)],[(58,75),(65,74.4)],[(57,68),(57.8,74.6)])]
    for k in range(3): d.trait([(36+3*k,74),(38+3*k,76)],'#e8eef4',.5)
    # tête en toile de jute, couture, chapeau
    t=forme((37.4,19),(41,12),(50,9.6),(59,12),(62.6,19),(60.4,27.6),(54,32.4),(46,32.4),(39.6,27.6));piece(d,t,'#e2c492',1.6,('#c9a76f',-2.6,-1.4))
    paille(41,14,150,5,8,24);paille(59,14,30,5,8,24)
    for x in (44.4,55.6): piece(d,ell(x,19.4,2.1),'#3b3a39',.8);d.pose([ell(x-.6,18.8,.6,n=8)],'#ffffff',mini=.02)
    d.sil=[t];d.pose([[(50,20.6),(48,24.4),(52.2,24.2)]],'#d9793a');d.trait([(43,26),(47,28.6),(53,28.6),(57,26)],e=.9)
    d.pose([ell(41.6,25,2,1.3),ell(58.4,25,2,1.3)],'#e39a7a')
    c=forme((28,12.4),(36,9),(64,9),(72,12.4),(64,15.4),(50,16.4),(36,15.4));piece(d,c,'#e2b851',1.5,('#c1923a',0,-2.4));h=[(39,11.6),(41,2.6),(46,.6),(54,1.4),(59.4,3),(61,11.6),(50,13)];piece(d,spline(h,4,True),'#efca6b',1.5,('#d9ac49',-2.6,0));d.pose([[(39,8.4),(61,8.4),(61.4,11.6),(50,12.8),(38.6,11.6)]],'#b5432a')
    for x in (43,47,51,55): d.ride([(x,2.6),(x-.3,8)],'#c1923a',.6)
    for x in (33,38,62,67): d.ride([(x,10.6),(x+(1 if x>50 else -1)*1.6,14)],'#c1923a',.6)
    # la mésange
    b=forme((78,39),(76.6,33.4),(79.4,29.4),(84,29.6),(86,33),(91,37.4),(84,39.6));piece(d,b,'#f2cf4a',1.2);d.pose([forme((82,32),(90,37.4),(84,37.6),(80.6,35))],'#5b86b0');d.pose([forme((77,31.6),(79.4,29),(84,29.4),(85,32),(80,32.4))],'#33506e');d.pose([ell(80.6,32,1.2,.8)],'#ffffff');d.contour(e=1.2);d.oeil(79.8,31,.5);piece(d,[(77.4,31.4),(75,32.2),(77.4,33)],'#3b3a39',.5)
    return cadre_final(d)
def telepherique(cable=True):
    """Une cabine de téléphérique : chariot à galets sur le câble, suspente, grandes vitres, un skieur et une montagne qui se reflète."""
    d=D([],1.5)
    if cable: d.trait([(2,12),(98,4)],d.ENCRE,3);d.trait([(2,12),(98,4)],'#9aa4ad',1.3)
    piece(d,[(30,6.6),(70,3.2),(70.6,9.6),(30.6,13)],'#5b6670',1.4);
    for x,y in ((35,7.2),(44,6.4),(56,5.4),(65,4.6)): piece(d,ell(x,y,3.6),'#c3c8cc',1.3);d.pose([ell(x,y,1.2)],'#5b6670')
    piece(d,[(48,9),(53,8.6),(52.4,22),(55,36),(47,36),(49,22)],'#d9dcdd',1.4,('#aab2b8',-1.6,0));piece(d,rc(33,33.6,34,4.4),'#5b6670',1.3)
    c=forme((14,42),(20,37.6),(50,36.4),(80,37.6),(86,42),(88,56),(88,76),(85,91),(78,95.4),(50,96.4),(22,95.4),(15,91),(12,76),(12,56));piece(d,c,'#d5342c',1.9,('#a92521',-4,-4));d.pose([forme((14,48),(16,42),(24,39.4),(50,38.4),(76,39.4),(60,41.4),(26,43),(18,50))],'#e96a5c')
    F=[[(18,48),(33,46.6),(33,70),(17,70)],[(36,46.4),(64,46.4),(64,70),(36,70)],[(67,46.6),(82,48),(83,70),(67,70)]]
    for k,f in enumerate(F):
        bloc(d,f,'#bfe3f4');d.pose([[(10,72),(24,56),(34,64),(48,52),(62,66),(74,57),(92,72)]],'#8fb8d3');d.pose([[(24,56),(19.6,61),(24,60),(27.6,60)],[(48,52),(42,57),(48,56.4),(53.4,57.6)],[(74,57),(69,61),(74,60),(79,61)]],'#ffffff')
        if k==1:
            piece(d,forme((44,70),(44.6,63),(50,60.6),(55.4,63),(56,70)),'#3f7fb8',1.1);d.sil=[f];piece(d,ell(50,57,3.6,3.9),'#f0c9a0',1.1);piece(d,forme((46,56),(46.4,52.4),(50,50.6),(53.6,52.4),(54,56),(50,54.8)),'#f0b13a',1);piece(d,ell(50,50.4,1.2),'#ffffff',.7);d.oeil(48.8,57,.45);d.oeil(51.4,57,.45);d.trait([(48.8,59),(50,59.7),(51.2,59)],e=.5);d.sil=[f]
        d.pose([[(f[0][0]+2,47),(f[0][0]+6,47),(f[0][0]+1,58),(f[0][0]-1,58)]],'#e6f6fd');d.contour(e=1.5)
    d.sil=[c];d.pose([rc(8,74,84,5)],'#fdf8ea');d.pose([rc(8,80.4,84,1.4)],'#fdf8ea');d.trait([(35,72),(35,95)],'#7d1c1a',1);d.trait([(65,72),(65,95)],'#7d1c1a',1);d.trait([(50,72),(50,95)],'#7d1c1a',.8);d.contour(e=1.9)
    for x in (47,53): d.trait([(x,84),(x,88)],'#fdf8ea',1.1)
    for x in (24,76): piece(d,ell(x,87.4,2.6),'#fdf0b4',1.1)
    piece(d,arrondi(20,95,60,3,1.2),'#5b6670',1.2);return cadre_final(d)
def ancre():
    """Une ancre de marine à jas : organeau, jas, verge, bras, pattes, et sa chaîne."""
    d=D([],1.6);C,F,L='#5f7284','#435466','#8a9dae';T=lambda p:tourne(p,14,50,50)
    v=T(ruban([(50,12),(50,88)],6.4,8.6));piece(d,v,C,1.7,(F,-2.4,0));d.pose([T(ruban([(48.6,16),(48,84)],1.2,1.4))],L)
    b=T(fusion(ruban([(16,62),(21,76),(34,87),(50,91),(66,87),(79,76),(84,62)],4,4,10.6)));piece(d,b,C,1.7,(F,-1.4,-3));d.pose([T(ruban([(22,74),(34,84),(50,87.4),(62,85)],.8,.8,1.8))],L)
    for sg in (-1,1): X=lambda x:50+sg*x;piece(d,T([(X(35),52),(X(45),66),(X(37.4),68.6),(X(31),76),(X(26),66)]),C,1.6,(F,-1.6,-1.6))
    j=T(fusion(ruban([(24,27),(76,27)],5.4,5.4,7)));piece(d,j,C,1.6,(F,0,-2.2));piece(d,T(ell(22.6,27,4.6)),C,1.5,(F,-1.4,-1.4));piece(d,T(ell(77.4,27,4.6)),C,1.5,(F,-1.4,-1.4));piece(d,T(arrondi(45,22.6,10,9,1.6)),L,1.3)
    a=T(ell(50,8,7.6));t=T(ell(50,8,3.9));r=moins([a],[t]);d.f.append((r,C,None));d.f.append((r,None,(d.ENCRE,1.6,1)))
    # la chaîne qui s'enroule
    q=le_long([T([(54,4)])[0],(66,8),(74,20),(66,34),(52,42),(40,52),(44,66),(60,72),(74,84),(80,97)],17)
    for k,(x,y,u,v_,t_) in enumerate(q):
        g=math.degrees(math.atan2(v_,u))
        if k%2: piece(d,ell(x,y,4.6,1.5,g),'#a9b6c1',.9)
        else: r=moins([ell(x,y,4.8,3.1,g)],[ell(x,y,2.7,1.2,g)]);d.f.append((r,'#a9b6c1',None));d.f.append((r,None,(d.ENCRE,.9,1)))
    for x,y in ((47,52),(52,70),(30,80)): d.pose([ell(x,y,1.1,.8)],'#b06a45',clip=False)
    return cadre_final(d)
def tresor():
    """Un coffre au trésor ouvert : planches, ferrures, pièces d'or, perles, rubis et couronne."""
    d=D([],1.5);random.seed(2);O1,O2,O3='#f2c33c','#c98f1f','#fbe58e'
    k=[(12,40),(16,18),(24,8),(76,8),(84,18),(88,40)];piece(d,spline([(12,42),(13,24),(20,11),(30,7),(70,7),(80,11),(87,24),(88,42)],5),'#6d4426',1.7);piece(d,spline([(18,42),(19,27),(25,16),(33,13),(67,13),(75,16),(81,27),(82,42)],5),'#4a2c19',1.3)
    for x in (24,72): piece(d,rc(x-2.4,8.4,5,34),'#b98327',1.1)
    # le tas d'or
    piece(d,forme((14,52),(18,42),(30,36),(42,31),(52,32),(64,30),(74,37),(83,43),(86,52)),O2,1.4)
    def piece_or(x,y,r,k_=.72): piece(d,ell(x,y,r,r*k_),O1,.85);d.pose([ell(x-r*.1,y-r*.08,r*.64,r*.64*k_)],O2);d.pose([ell(x-r*.02,y,r*.56,r*.56*k_)],O1);d.pose([ell(x-r*.35,y-r*.3*k_,r*.24,r*.16)],O3,mini=.02)
    for x,y in sorted(semis([forme((17,52),(20,43),(31,38),(43,34),(53,35),(64,33),(73,39),(81,45),(84,52))],4.4,4),key=lambda p:p[1]): piece_or(x,y,3.7,random.uniform(.5,.9))
    cr=[(36,34),(33,20),(39.6,26),(44,15.6),(49.4,25),(56,16.6),(57.6,33)];piece(d,cr,O1,1.3,(O2,-2,-2));[piece(d,ell(x,y,1.6),c,.7) for x,y,c in ((33,19.6,'#e2453b'),(44,15.4,'#4f9fe0'),(56,16.2,'#4fae6a'))];piece(d,[(36,34),(57.6,33),(57.8,37),(36.4,38)],O2,1)
    def gemme(x,y,r,c,cl): p=[(x+r*math.cos(math.radians(60*i)),y+r*.86*math.sin(math.radians(60*i))) for i in range(6)];piece(d,p,c,1);d.pose([[p[3],p[4],(x,y)]],cl,mini=.05);d.pose([[p[4],p[5],(x,y)]],'#ffffff' if 0 else cl,mini=.05)
    gemme(68,34.6,4.6,'#d5342c','#f0796c');gemme(27,42,4,'#2f7fc4','#7fb8e8');gemme(76.6,43,3.6,'#2f9e5f','#7fd09a')
    for t in range(15): x=59+1.0*t*1.3;y=42+5.4*math.sin(t*.42);piece(d,ell(x,y,1.35),'#fdf8ea',.55)
    # la caisse
    c=[(9,50),(91,50),(88,92),(12,92)];bloc(d,c,'#8a5a35');
    for y,co in ((50,'#96643c'),(60.6,'#865632'),(71,'#96643c'),(81.4,'#7c4f2d')): d.pose([rc(5,y,92,10.2)],co);d.pose([rc(5,y-.4,92,.8)],'#5d3a20') if y>50 else None
    for x,y,L in ((18,55,12),(40,57,14),(66,54,10),(30,65.6,16),(60,66,14),(20,76,12),(48,77,12),(70,75.6,14),(36,87,14),(64,86.6,12)): d.ride([(x,y),(x+L/2,y+.8),(x+L,y-.2)],'#6d4426',.7,.3)
    d.contour(e=1.8)
    for x in (20,80): piece(d,[(x-4,50),(x+4,50),(x+4-(.8 if x>50 else -.8),92),(x-4-(.8 if x>50 else -.8),92)],'#d9a53a',1.3,('#b98327',-1.6,0));[d.f.append(([ell(x,y,1.05)],'#7d5a18',None)) for y in (54,64.6,76,87)]
    piece(d,[(7.6,47.4),(92.4,47.4),(91.6,53),(8.4,53)],'#d9a53a',1.4,('#b98327',0,-1.8));piece(d,arrondi(42,45.4,16,17,2.4),'#e9b94c',1.5,('#b98327',-2,-2));piece(d,forme((50,50),(52,51.6),(51.4,53.8),(52.4,58),(47.6,58),(48.6,53.8),(48,51.6)),'#3b2a18',.7)
    for x,y,r in ((8,93,4.4),(94,92.6,4),(16,95,3.8)): piece_or(x,y,r,.5)
    return cadre_final(d)
def soucoupe():
    """Une soucoupe volante, imaginaire : coque de métal brossé, hublots, coupole de verre et son pilote."""
    d=D([],1.5)
    b=[(28,42)]+spline([(28,42),(31,27),(41,18),(50,16.4),(59,18),(69,27),(72,42)],6);bloc(d,b,'#c9f0ec');d.pose([forme((28,44),(36,40),(50,38.6),(64,40),(72,44))],'#8fd3cf')
    # le pilote
    piece(d,forme((40,44),(41.6,38.6),(46,36.6),(54,36.6),(58.4,38.6),(60,44)),'#7a5fb0',1.1);t=forme((41.6,27.6),(44.6,23),(50,21.6),(55.4,23),(58.4,27.6),(55.4,33.6),(50,37.4),(44.6,33.6));piece(d,t,'#8fd05c',1.3,('#6cae3f',-2,-1));d.oeil(46.2,28.6,1.9);d.oeil(53.8,28.6,1.9);d.trait([(47.8,33.4),(50,34.4),(52.2,33.4)],e=.7)
    for sg in (-1,1): X=lambda x:50+sg*x;d.trait([(X(3),22),(X(5),17.6)],'#6cae3f',.9);d.f.append(([ell(X(5.2),17.2,1.1)],'#f2c33c',None))
    d.sil=[b];d.pose([forme((33,36),(35.6,27),(42,20.6),(46,19.6),(40,26),(36.6,36))],'#f3fdfb');d.contour(e=1.6)
    piece(d,forme((26,60),(38,70),(50,73),(62,70),(74,60)),'#7f8b97',1.5,('#5f6b77',-4,0));d.f.append(([ell(50,66,14,3.4)],'#fbe58e',None));d.f.append(([ell(50,66.4,9,2)],'#fffbe0',None))
    c=forme((3.6,52),(12,45),(28,40),(50,38.6),(72,40),(88,45),(96.4,52),(88,59),(72,64),(50,65.6),(28,64),(12,59));bloc(d,c,'#c3ccd4');d.pose([forme((3,53),(20,57),(50,59),(80,57),(97,53),(90,62),(50,67),(10,62))],'#98a4af');d.pose([forme((10,48),(28,42.6),(50,41),(72,42.6),(80,45),(50,43.6),(24,46),(12,50))],'#edf2f5')
    for a in (-62,-40,-20,0,20,40,62): x=50+math.sin(math.radians(a))*41;d.ride([(50+(x-50)*.52,41.6),(50+(x-50)*.86,48),(x,54)],'#8894a0',.7,.6)
    for x in (24,37,50,63,76):
        for y in (): pass
    d.contour(e=1.7)
    for k,x in enumerate((13,25,37.4,50,62.6,75,87)): y=54.6+4.6*math.sqrt(max(0,1-((x-50)/46)**2));piece(d,ell(x,y,2.7,2.3),['#f2c33c','#e2574c','#4fb7d9'][k%3],1.1);d.pose([ell(x-.8,y-.7,.8,.6,n=8)],'#ffffff',mini=.02)
    for q in ([(30,70),(24,82)],[(50,74),(50,86)],[(70,70),(76,82)]): piece(d,ruban(q,2,2.4),'#98a4af',1);piece(d,ell(q[1][0],q[1][1]+1,3.6,1.7),'#7f8b97',1)
    return cadre_final(d)
def ours():
    """Un ours en peluche assis : velours doré, coutures, museau brodé, coussinets, ruban."""
    d=D([],1.6);C,F,L='#c78a4c','#a56c34','#e0ab70';random.seed(3)
    def velours(p,n=3.4,e=1.6,cl=C,om=F,lu=L):
        piece(d,p,cl,e);d.pose(moins(d.sil,[[(x-3,y-3) for x,y in q] for q in d.sil]),om,clip=False,tol=.08,mini=.4);d.pose(moins(d.sil,[[(x+2,y+2) for x,y in q] for q in d.sil]),lu,clip=False,tol=.08,mini=.4)
        for x,y in semis(decale(d.sil,-1.4),n,2): a=random.uniform(50,130);r=math.radians(a);d.ride([(x,y),(x+1.1*math.cos(r)+.3,y+1.1*math.sin(r)),(x+2*math.cos(r)+.9,y+2*math.sin(r))],random.choice([om,lu,om]),.5,.3)
        d.contour(e=e)
    for sg in (-1,1): X=lambda x:50+sg*x;velours(ell(X(17.4),12.6,8.4));piece(d,ell(X(16.8),13.4,4.8),'#eacb9c',1.1)
    for sg in (-1,1): X=lambda x:50+sg*x;velours(forme((X(16),46),(X(23),44),(X(30),51),(X(34),62),(X(33),70),(X(27),71.4),(X(21),65),(X(16),57)))
    velours(forme((50,42),(62,44),(70,54),(73,68),(70,82),(61,90),(50,92),(39,90),(30,82),(27,68),(30,54),(38,44)))
    v=forme((50,55),(59,58),(63,68),(60,80),(50,85),(40,80),(37,68),(41,58));d.pose([v],'#eacb9c',clip=False);d.trait(v+[v[0]],'#a56c34',.7,lisse=False);d.trait([(50,56),(50.4,70),(50,84)],'#a56c34',.7)
    for y in (60,65,70,75,80): d.trait([(48.8,y),(51.2,y)],'#a56c34',.6)
    for sg in (-1,1):
        X=lambda x:50+sg*x;velours(forme((X(12),80),(X(22),72),(X(34),73),(X(40),82),(X(36),92),(X(26),96),(X(16),94),(X(10),88)));piece(d,ell(X(28.6),84.4,7.4,8,sg*12),'#eacb9c',1.1);d.pose([ell(X(28.8),87,3.3,3)],'#b5794a');[d.pose([ell(X(28.8+4.6*math.cos(math.radians(a))),86-6*math.sin(math.radians(a)),1.25)],'#b5794a') for a in (32,70,110,148)]
    velours(forme((50,8),(62,10),(70.6,18),(73,28),(69,38),(60,45),(50,47),(40,45),(31,38),(27,28),(29.4,18),(38,10)),3.2)
    piece(d,ell(50,33.4,11.6,9),'#eacb9c',1.2,('#d5b07b',-1.6,-1.6));n=forme((44.6,27.4),(50,25.8),(55.4,27.4),(53.4,31),(50,32.8),(46.6,31));piece(d,n,'#4a2f22',1);d.pose([ell(48,28,1.6,.8,-8)],'#8a6a5a');d.trait([(50,32.8),(50,36.4)],'#4a2f22',1);d.trait([(43.6,36),(46.4,38.8),(50,36.4),(53.6,38.8),(56.4,36)],'#4a2f22',1)
    for x in (39.6,60.4): d.f.append(([ell(x,23,2.9)],'#7a4a26',None));d.oeil(x,23,2.3)
    d.trait([(50,8.4),(49.7,16),(50,25)],'#a56c34',.6)
    for sg in (-1,1): X=lambda x:50+sg*x;piece(d,forme((X(2),48),(X(8),42.6),(X(16),41.4),(X(17),47.6),(X(16),54),(X(8),52.6)),'#d5342c',1.4,('#a92521',-1.4,-1.8));d.trait([(X(4),48),(X(12),46)],'#8a1c1a',.7);d.trait([(X(4),49),(X(11),50.6)],'#8a1c1a',.7);piece(d,[(X(1),50),(X(6),49.6),(X(10),60),(X(5.6),58.8),(X(3.6),62)],'#d5342c',1.2)
    piece(d,arrondi(46.6,44.6,6.8,7,2),'#e2453b',1.3);return cadre_final(d)
def globe():
    """Un globe terrestre : la Terre des planètes (NASA), son méridien gradué de laiton, son pied tourné."""
    d=D([],1.5);v=json.loads((RACINE/'tools/planets.json').read_text())['terre'];rx=v['r'][0];cx,cy,R=46,40,30
    piece(d,forme((24,94),(28,89),(40,86.6),(52,86.6),(64,89),(68,94),(66,97),(26,97)),'#8a5a35',1.6,('#6d4426',-3,-2));d.pose([forme((32,90),(42,88),(52,88),(44,90))],'#b07a4c')
    for y,w in ((85.4,7),(81.8,4.6),(77.6,6.4)): piece(d,ell(46,y,w,2.4),'#d9a53a',1.2,('#b98327',-1.4,-1))
    # le méridien, incliné comme l'axe de la Terre
    ax=23.4;arc=[(cx+(R+5)*math.cos(math.radians(t)),cy+(R+5)*math.sin(math.radians(t))) for t in range(-90+int(ax),91+int(ax),4)];r=ruban(arc[::2],5,5,5);piece(d,r,'#d9a53a',1.4)
    for t in range(-90+int(ax),91+int(ax),9): a=math.radians(t);d.trait([(cx+(R+3.6)*math.cos(a),cy+(R+3.6)*math.sin(a)),(cx+(R+5.6)*math.cos(a),cy+(R+5.6)*math.sin(a))],'#7d5a18',.5)
    import re
    def chemin(p):
        t=p.split();i=0;out=[];c=(0,0);cur=[]
        while i<len(t):
            k=t[i];i+=1;n={'M':2,'L':2,'C':6,'Q':4,'Z':0}[k];w=[float(z) for z in t[i:i+n]];i+=n
            if k=='M':
                if len(cur)>2: out.append(cur)
                cur=[(w[0],w[1])];c=cur[0]
            elif k=='L': cur.append((w[0],w[1]));c=cur[-1]
            elif k=='C':
                for s in (.25,.5,.75,1): u=1-s;cur.append((u**3*c[0]+3*u*u*s*w[0]+3*u*s*s*w[2]+s**3*w[4],u**3*c[1]+3*u*u*s*w[1]+3*u*s*s*w[3]+s**3*w[5]))
                c=(w[4],w[5])
            elif k=='Q':
                for s in (.33,.67,1): u=1-s;cur.append((u*u*c[0]+2*u*s*w[0]+s*s*w[2],u*u*c[1]+2*u*s*w[1]+s*s*w[3]))
                c=(w[2],w[3])
        if len(cur)>2: out.append(cur)
        return out
    g=ell(cx,cy,R,n=60);d.sil=[g];a0=math.radians(v.get('penche',0))
    for p,c in v['formes']:
        Q=[[(cx+x*R/rx,cy+y*R/rx) for x,y in q] for q in chemin(p)];Q=[rdp(q,.06) for q in Q];d.f.append((Q,c,None))
    for k in (-60,-30,0,30,60):
        q=[(cx+R*math.cos(math.radians(k))*math.sin(math.radians(l)),cy-R*math.sin(math.radians(k))+.0*l) for l in range(-90,91,15)];q=tourne(q,ax,cx,cy);d.trait(q,'#bfe3f4',.45)
    for l in (-60,-30,0,30,60): q=tourne([(cx+R*math.sin(math.radians(l))*math.cos(math.radians(k)),cy-R*math.sin(math.radians(k))) for k in range(-90,91,15)],ax,cx,cy);d.trait(q,'#bfe3f4',.45)
    d.contour([g],1.7);d.pose([forme((22,30),(27,20),(36,14),(42,13),(34,19),(28,27),(25,35))],'#ffffff') if 0 else None
    for t in (-90+ax,90+ax): a=math.radians(t);x,y=cx+(R+4)*math.cos(a),cy+(R+4)*math.sin(a);piece(d,ell(x,y,3),'#b98327',1.2)
    piece(d,rc(43.4,73.4,5.2,3.4),'#d9a53a',1);return cadre_final(d)
def cubes():
    """Trois cubes de bois en perspective : lettres peintes, arêtes usées, veines du bois."""
    d=D([],1.5)
    def cube(x,y,s,c,som,cote,motif,ang=0):
        k=.34*s;f=[(x,y),(x+s,y),(x+s,y+s),(x,y+s)];h=[(x,y),(x+k,y-k*.62),(x+s+k,y-k*.62),(x+s,y)];r=[(x+s,y),(x+s+k,y-k*.62),(x+s+k,y+s-k*.62),(x+s,y+s)]
        piece(d,h,'#f0d3a0',1.4);[d.ride([(x+s*t,y-.6),(x+s*t+k*.8,y-k*.52)],'#d9b275',.7,.4) for t in (.2,.42,.63,.84)];d.contour(e=1.4);piece(d,r,'#c79a5e',1.4);[d.ride([(x+s+k*.12,y+s*t),(x+s+k*.9,y+s*t-k*.5)],'#a97c43',.7,.4) for t in (.2,.45,.7,.9)];d.contour(e=1.4)
        piece(d,f,'#e6c088',1.6);m=s*.11;piece(d,arrondi(x+m,y+m,s-2*m,s-2*m,s*.09),c,1,(cote,-1,-1));d.pose([arrondi(x+m*1.9,y+m*1.9,s-3.8*m,s-3.8*m,s*.06)],som);motif(x+s/2,y+s/2,s*.27)
    def A_(x,y,r): d.f.append(([[(x-r*.95,y+r),(x-r*.28,y-r),(x+r*.28,y-r),(x+r*.95,y+r),(x+r*.48,y+r),(x+r*.3,y+r*.48),(x-r*.3,y+r*.48),(x-r*.48,y+r)],[(x-r*.18,y+r*.12),(x,y-r*.46),(x+r*.18,y+r*.12)]],'#ffffff',None))
    def B_(x,y,r):
        d.f.append(([forme((x-r*.7,y-r),(x+r*.1,y-r),(x+r*.66,y-r*.7),(x+r*.62,y-r*.22),(x+r*.3,y-r*.02),(x+r*.76,y+r*.3),(x+r*.7,y+r*.82),(x+r*.1,y+r),(x-r*.7,y+r))],'#ffffff',None));d.f.append(([arrondi(x-r*.26,y-r*.62,r*.5,r*.42,r*.18),arrondi(x-r*.26,y+r*.2,r*.56,r*.44,r*.18)],'#d5665c',None))
    def C_(x,y,r): d.f.append(([ruban([(x+r*math.cos(math.radians(a))*.86,y+r*math.sin(math.radians(a))*.94) for a in range(-48,-313,-20)],r*.5,r*.5)],'#ffffff',None))
    def col(c): 
        return c
    cube(8,56,38,'#cf4f45','#d5665c','#a83a32',B_);cube(52,56,38,'#3f7fb8','#5a94c6','#2f6596',C_);cube(27,16,38,'#4f9f5f','#66b174','#3b8149',lambda x,y,r:None)
    x,y,r=46,35,38*.27;A_(x,y,r);d.f.append(([[(x-r*.18,y+r*.12),(x,y-r*.46),(x+r*.18,y+r*.12)]],'#66b174',None))
    return cadre_final(d)
def livres():
    """Des livres anciens et neufs rangés debout, l'un penché, reliures à nerfs et tranchefiles."""
    d=D([],1.4);x=5
    for k,(w,h,c,o,cl) in enumerate(((13,66,'#b8433a','#8f2f29','#d9705f'),(10,54,'#d9a53a','#b07f22','#f0cc74'),(15,74,'#2f7f6d','#1f5f50','#4fa38f'),(11,60,'#7a5fb0','#5a4488','#9f86cf'),(12.4,69,'#3f6fa8','#2c5485','#6c98cc'))):
        y=92-h;q=[(x,92),(x,y+1.6)]+spline([(x,y+1.6),(x+w*.2,y-.4),(x+w*.5,y-1),(x+w*.8,y-.4),(x+w,y+1.6)],3)+[(x+w,92)];bloc(d,q,c);d.pose([rc(x+w*.72,y-3,w*.3,h+6)],o);d.pose([rc(x+w*.14,y-3,w*.13,h+6)],cl)
        for t in (.12,.2,.74,.82): d.pose([rc(x-1,y+h*t,w+2,1.3)],'#f0d489')
        if k in (0,2,4): piece(d,rc(x+w*.12,y+h*.3,w*.76,h*.2),'#f3e6c8' if k!=2 else '#c9553f',.8);d.sil=[q];[d.pose([rc(x+w*.26,y+h*(.34+.05*j),w*.48,1)],'#8a6a4c' if k!=2 else '#f0d489',mini=.05) for j in range(3)]
        else: d.pose([forme((x+w*.5,y+h*.34),(x+w*.74,y+h*.42),(x+w*.5,y+h*.5),(x+w*.26,y+h*.42))],'#f0d489')
        d.contour(e=1.5);x+=w+.5
    T=lambda p:tourne(p,-17,82,92);q=T([(72,92),(72,30),(84,30),(84,92)]);q=[(a+3.4,b-.2) for a,b in q];S_=lambda p:[(a+3.4,b-.2) for a,b in T(p)]
    bloc(d,q,'#d9793a');d.pose([S_(rc(80.8,28,4,66))],'#b05a24');d.pose([S_(rc(73.4,28,1.6,66))],'#f0a873')
    for y in (36,40,80,84): d.pose([S_(rc(70,y,16,1.3))],'#f3e6c8')
    d.pose([S_(forme((78,50),(80.6,57),(78,64),(75.4,57)))],'#f3e6c8');d.contour(e=1.5)
    return cadre_final(d)
def pinceaux():
    """Un pot de grès, des pinceaux qui ont servi, un crayon et une règle."""
    d=D([],1.5)
    def pinceau(x,y,X,Y,manche,poil,forme_,l=3):
        a=math.degrees(math.atan2(Y-y,X-x));L=math.dist((x,y),(X,Y));r=math.radians(a);T=lambda u,v:(x+u*math.cos(r)-v*math.sin(r),y+u*math.sin(r)+v*math.cos(r));Q=lambda p:[T(*z) for z in p]
        piece(d,Q([(0,-l*.42),(L*.62,-l*.62),(L*.68,-l*.5),(L*.68,l*.5),(L*.62,l*.62),(0,l*.42)]),manche[0],1.2,(manche[1],-.8,-.8));d.pose([Q(ruban([(4,-l*.16),(L*.6,-l*.22)],.5,.7))],'#ffffff',clip=False)
        piece(d,Q([(L*.67,-l*.56),(L*.82,-l*.72),(L*.82,l*.72),(L*.67,l*.56)]),'#c9d0d6',1.1,('#98a4af',-1,-1));[d.trait(Q([(L*t,-l*.62),(L*t,l*.62)]),'#7f8b97',.6) for t in (.71,.77)]
        p=Q(spline([(0,-l*.7),(L*.04,-l*1.0),(L*.13,-l*.9),(L*.2,-.2) if forme_=='p' else (L*.17,-l*.86),(L*.2,.2) if forme_=='p' else (L*.17,l*.86),(L*.13,l*.9),(L*.04,l*1.0),(0,l*.7)] if forme_=='p' else [(0,-l*.72),(L*.08,-l*1.0),(L*.16,-l*1.02),(L*.175,-l*.4),(L*.165,0),(L*.175,l*.4),(L*.16,l*1.02),(L*.08,l*1.0),(0,l*.72)],3,True));p=[(a_+math.cos(r)*L*.81,b_+math.sin(r)*L*.81) for a_,b_ in p]
        piece(d,p,'#c98f5a',1.2);d.pose([ [(a_+math.cos(r)*L*.05,b_+math.sin(r)*L*.05) for a_,b_ in p]],poil);[d.ride([T(L*.83,l*v),T(L*.93,l*v*1.1),T(L*.975,l*v*.7)],'#00000000'[:0] or '#5b4030',.5,.3) for v in (-.45,0,.45)];d.contour(e=1.2)
    # règle et crayon derrière
    q=[(60,66),(70,7),(77,8.2),(68,67)];piece(d,q,'#f0d08a',1.2,('#d9b05c',-1,0));[d.trait([(60+10*t+.4,66-59*t),(60+10*t+(3.4 if k%5==0 else 2),66-59*t+.3)],'#7d5a18',.5) for k,t in enumerate([.3+.035*i for i in range(20)])]
    c=lambda p:[(x,y) for x,y in p];piece(d,[(52,66),(56,24),(62,24.6),(58,66)],'#3f8f5f',1.2,('#2f7049',-1.6,0));piece(d,[(56,24),(59.6,14),(62,24.6)],'#f0d3a0',1.1);d.pose([[(58,18.4),(59.6,14),(60.8,19)]],'#2f7049')
    pinceau(44,68,20,14,('#b8433a','#8f2f29'),'#3f7fb8','p',3.2);pinceau(47,68,41,3,('#d9a53a','#b07f22'),'#d5342c','r',3.8);pinceau(55,68,88,20,('#3f6fa8','#2c5485'),'#f0b13a','p',2.8)
    g=[(26,56),(74,56),(71,92),(68,96),(32,96),(29,92)];bloc(d,g,'#d9cdb8');d.pose([rc(60,50,20,50)],'#b8a88d');d.pose([rc(30,50,5,50)],'#f1e9da');d.pose([rc(20,63,60,9)],'#5b86b0');d.pose([rc(60,63,20,9)],'#44698f')
    for k in range(9): d.pose([[(27+5.6*k,71),(29.8+5.6*k,64.4),(32.6+5.6*k,71)]],'#f1e9da')
    d.contour(e=1.7);piece(d,ell(50,56,24.4,4),'#8f7f66',1.5) if 0 else piece(d,arrondi(24,53.6,52,5,2.2),'#e6dcc9',1.5,('#b8a88d',0,-1.4))
    for x,y,co in ((38,84,'#d5342c'),(47,88,'#f0b13a'),(57,81,'#3f7fb8')): d.f.append(([forme((x-2.4,y),(x,y-2),(x+2.6,y-.4),(x+1.4,y+2),(x-1.6,y+1.8))],co,None))
    return cadre_final(d)
def lampe(lumiere=True):
    """Une lampe d'architecte : bras à ressorts, abat-jour émaillé, ampoule allumée, socle rond."""
    d=D([],1.5);R,F,L='#cf4338','#9e2f2a','#ec8a7b'
    if lumiere: d.f.append(([[(66,38),(92,30),(99,78),(52,82)]],'#fdf3c4',None))
    piece(d,ell(26,92,22,4.8),R,1.6,(F,0,-2.4));piece(d,ell(26,88.6,8,2.6),R,1.2);d.pose([ell(18,90.6,8,1.2)],L,clip=False)
    def bras(a,b):
        h=math.dist(a,b);n=(-(b[1]-a[1])/h,(b[0]-a[0])/h)
        for sg in (-1.9,1.9): p=[(a[0]+n[0]*sg,a[1]+n[1]*sg),(b[0]+n[0]*sg,b[1]+n[1]*sg)];d.trait(p,d.ENCRE,2.9);d.trait(p,'#c9d0d6',1.5)
        q=[];
        for i in range(17): t=.18+.36*i/16;s=.95*(-1)**i;q.append((a[0]+(b[0]-a[0])*t+n[0]*s,a[1]+(b[1]-a[1])*t+n[1]*s))
        d.trait(q,'#5b6670',.8,lisse=False)
    bras((26,86),(14,50));bras((14,50),(54,20))
    for x,y in ((26,86),(14,50),(54,20)): piece(d,ell(x,y,4.2),R,1.4,(F,-1.4,-1.4));d.pose([ell(x,y,1.4)],'#f3e6c8')
    d.f.append(([ell(77.4,39,7)],'#fff8d8',None));piece(d,ell(77.6,38.6,5.6),'#fbe58e',1.2);d.pose([ell(76,37.4,2)],'#ffffff')
    a=forme((57,17),(64,8.6),(74,6.6),(83,11),(90.6,20),(95.4,31.6),(78,36.4),(60,41),(58,29));piece(d,a,R,1.7);d.pose([forme((57,24),(62,32),(78,30),(95,26),(97,34),(60,43))],F);d.pose([forme((63,15),(69,10.4),(76,10.6),(72,13.4),(67,18.4),(64,22))],L);d.contour(e=1.7)
    # ce que la lumière du soir doit savoir : l'ampoule, le bord de l'abat-jour, son contour
    d.reperes={'ampoule':[(77.6,38.6),(83.2,38.6)],'bord':[(60.4,42.6),(96.4,32.6)],'abatjour':rdp(a,.25)}
    piece(d,[(59,38.8),(95,29),(96.4,32.6),(60.4,42.6)],'#e6dcc9',1.3);piece(d,[(54,16.6),(60,11.6),(64,16.6),(58,22)],F,1.3);return cadre_final(d)
