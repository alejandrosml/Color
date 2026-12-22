#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Met les dessins réalistes de tools/dessins à leur place dans les décors des
univers (Color 1.5), à la place de ceux d'avant, et règle dans univers.json le
cadre où chacun répond quand on le touche.

Chaque dessin est allégé pour sa taille dans le décor : ce qu'on ne verrait pas
n'y entre pas. On peut relancer : ce qu'il place porte un nom, « dessin-… », et
se remplace. Demande en plus cairosvg, pour mesurer ce qui était là.

    python3 tools/place_drawings.py [univers…]

Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml)."""
import io,json,math,pathlib,sys
import xml.etree.ElementTree as T
import cairosvg,numpy as np
from PIL import Image

ICI=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(ICI))
from dessins import DESSINS
from dessins.moteur import couches,boite
DECORS=ICI.parent/'art/univers'
NS='http://www.w3.org/2000/svg'
T.register_namespace('',NS)
E=lambda nom,**a:T.Element(f'{{{NS}}}{nom}',{k.replace('_','-'):v for k,v in a.items()})

# univers : [(dessin, nom dans univers.json, image, cadre visé dans l'image, options)]
# options : miroir ; bas (posé au bas du cadre, sinon au milieu) ; part (0 avant la coupe, 1 après, 2 tout) ;
#   avant (cadres, en plus de celui du nom, dont on retire les dessins d'avant) ; seul (l'image entière est ce dessin) ;
#   nom False (le cadre du nom ne change pas) ; args (options du dessin) ; large (resserré en largeur) ;
#   at, origine, vue (la place, le centre du mouvement et la vue de l'image, changés dans univers.json) ;
#   fois (la énième fois que l'image est posée)
PLACES={
'savane':[('baobab','baobab','gauche',(12,214,104,124),{}),('girafe','girafe','gauche',(140,246,74,101),{'miroir':1}),('suricate','suricate','gauche',(180,361,34,27),{}),
    ('acacia','acacia','droite',(803,274,92,64),{}),('elephant','elephant','droite',(898,286,90,62),{}),('zebre','zebre','droite',(990,305,66,50),{}),('lion','lion','droite',(806,316,96,66),{})],
'mer':[('meduse','meduse','meduse',(6,2,88,96),{'seul':1}),('clown','clown','poisson-clown',(2,16,96,68),{'seul':1}),('poissonpapillon','papillon','poisson-papillon',(2,4,96,92),{'seul':1,'miroir':1}),('tortue','tortue','tortue',(2,2,96,96),{'seul':1}),
    ('hippocampe','hippocampe','hippocampe',(158,258,44,72),{'seul':1}),('crabe','crabe','gauche',(104,368,50,36),{}),('anemone','anemone','gauche',(144,348,46,46),{}),('etoiledemer','etoile','gauche',(180,347,34,34),{}),('ancre','ancre','gauche',(212,322,48,56),{}),
    ('dauphins','dauphin','droite',(916,26,122,76),{'miroir':1}),('pieuvre','pieuvre','droite',(977,300,72,68),{}),('tresor','coffre','droite',(800,342,76,60),{})],
'campagne':[('ferme','ferme','gauche',(24,208,118,86),{}),('vache','vache','gauche',(34,306,112,80),{}),('coq','coq','gauche',(150,366,34,35),{'miroir':1}),('canard','canard','gauche',(14,374,40,26),{'miroir':1,'args':{'eau':False}}),
    ('pommier','pommier','gauche',(148,190,98,140),{'part':0}),('pommier','pommier','pommier',(148,190,98,140),{'part':1,'seul':1,'bas':1}),('poule','poule','poule',(1,1,98,98),{'seul':1,'miroir':1,'bas':1,'nom':False,'at':(183,373.4,27,27),'origine':(196.5,400)}),
    ('hirondelle','hirondelle','hirondelle-gauche',(1,1,98,98),{'seul':1,'at':(49,69,26,26)}),('hirondelle',None,'hirondelle-droite',(1,1,98,98),{'seul':1,'miroir':1,'at':(957,39,22,22)}),
    ('mouton','mouton','droite',(947,303,42,34),{'miroir':1}),('mouton',None,'droite',(990,293,22,18),{'avant':[(990,305,20,18)]}),('epouvantail','epouvantail','droite',(1009,288,44,50),{}),('botte','botte','droite',(955,336,50,41),{})],
'foret':[('ecureuil','ecureuil','gauche',(122,374,34,31),{'miroir':1}),('herisson','herisson','gauche',(88,384,34,21),{}),('marguerite','marguerite','gauche',(154,360,38,45),{}),('coquelicot','coquelicot','gauche',(224,360,38,45),{}),('epicea','epicea','gauche',(190,196,72,156),{'large':.56}),
    ('monarque','papillon','papillon',(1,1,98,98),{'seul':1,'at':(184,264,16,16)}),('rougegorge','rougegorge','rougegorge',(1,1,98,98),{'seul':1,'bas':1,'at':(889,359.6,17,17)}),('epicea',None,'droite',(904,170,74,180),{'large':.56,'avant':[(905,168,72,184)]}),('jacinthe','jacinthe','droite',(804,373,26,31),{}),
    ('amanite','amanite','gauche',(203,371,17,20),{})],
'montagne':[('aigle','aigle','aigle',(1,1,98,98),{'seul':1,'at':(74,54,38,38)}),('telepherique','telepherique','cabine',(8,.6,84,98),{'seul':1,'haut':1,'nom':False,'args':{'cable':False}}),('marmotte','marmotte','gauche',(220,352,38,36),{'miroir':1,'avant':[(229,358,23,33)]}),
    ('edelweiss','edelweiss','gauche',(166,386,14,19),{}),('gentiane','gentiane','gauche',(197,388,20,17),{}),('bouquetin','bouquetin','droite',(828,258,76,80),{'avant':[(850,262,48,77)]})],
'ville':[('pigeon','pigeon','pigeon',(0,0,20,17),{'seul':1,'miroir':1,'bas':1,'vue':(20,17),'at':(28.4,383,20,17)}),('pigeon',None,'pigeon',(0,0,20,17),{'seul':1,'miroir':1,'bas':1,'vue':(20,17),'at':(187.2,380.2,18,15.3),'fois':1}),('arcdetriomphe','arc','droite',(947,294,46,48),{}),('morris','morris','droite',(990,277,44,92),{}),('wallace','wallace','droite',(1032,300,28,69),{})],
'bureau':[('pinceaux','pinceaux','gauche',(104,250,60,96),{}),('plante','plante','gauche',(156,236,104,111),{'part':1,'avant':[(192,304,48,46)]}),('plante','plante','plante',(156,236,104,111),{'part':0,'seul':1,'bas':1}),
    ('livres','livres2','droite',(820,116,74,62),{}),('ours','ours','droite',(897,114,50,64),{}),('globe','globe','droite',(952,108,52,70),{}),('cubes','cubes','droite',(1005,130,48,48),{}),('lampe','lampe','droite',(797,214,96,133),{'args':{'lumiere':False}}),('chatendormi','chat','chat',(0,0,114,76),{'seul':1,'bas':1,'vue':(114,76),'at':(934,274,114,76)})],
'espace':[('satellite','satellite','satellite',(1,1,98,98),{'seul':1,'at':(132,12,50,50)}),('astronaute','astronaute','astronaute',(812,258,58,98),{'seul':1}),('soucoupe','soucoupe','soucoupe',(0,10,100,84),{'seul':1}),('comete','comete','droite',(812,176,110,76),{})],
}
PORTRAIT=1061,407
FEUILLE=266,792
DETAIL='--detail' in sys.argv

def mesure(e,vb,defs=()):
    """Le cadre d'un élément, trait compris, dans le repère de son image."""
    r=E('svg',viewBox=' '.join(map(str,vb)),width=str(vb[2]),height=str(vb[3]))
    for d in defs: r.append(d)
    r.append(e);k=2 if vb[2]>200 else 6
    a=np.asarray(Image.open(io.BytesIO(cairosvg.svg2png(bytestring=T.tostring(r),output_width=round(vb[2]*k),output_height=round(vb[3]*k)))))[:,:,3]>40
    y,x=np.where(a)
    return None if not len(x) else (vb[0]+x.min()/k,vb[1]+y.min()/k,(x.max()-x.min()+1)/k,(y.max()-y.min()+1)/k)

def groupe(cle,cadre,o,echelle=1,nom=None):
    """Le dessin dans son cadre : un groupe SVG et le cadre qu'il remplit vraiment. echelle : unités du décor par unité d'image."""
    d=DESSINS[cle](**o.get('args',{}))
    if o.get('large'): d.f=[([[(50+(x-50)*o['large'],y) for x,y in p] for p in ps],c,t) for ps,c,t in d.f]
    if o.get('miroir'): d.f=[([[(100-x,y) for x,y in p] for p in ps],c,t) for ps,c,t in d.f]
    b=[boite(p) for ps,_,_ in d.f for p in ps];x0,y0,x1,y1=min(v[0] for v in b)-1,min(v[1] for v in b)-1,max(v[2] for v in b)+1,max(v[3] for v in b)+1
    x,y,w,h=cadre;z=min(w/(x1-x0),h/(y1-y0));X=x+(w-(x1-x0)*z)/2;Y=y+h-(y1-y0)*z if (o.get('bas') or not o.get('seul')) else y if o.get('haut') else y+(h-(y1-y0)*z)/2
    if 'part' in o and o['part']<2: d.f=d.f[:d.coupe] if o['part']==0 else d.f[d.coupe:]
    Z=z*echelle;gras=min(1.7,max(1,.95/(1.6*Z)))
    g=E('g',id=nom or 'dessin-'+cle,transform=f'translate({X-x0*z:.4g} {Y-y0*z:.4g}) scale({z:.4g})')
    n=0
    for s,c,t,e in couches(d,min(.6,max(.08,.1/Z)),min(1.6,max(.06,.1/Z/Z))):
        if t and e*Z<.16: continue
        a={'d':s,'fill':c or 'none'}
        if t: a.update({'stroke':t,'stroke-width':f'{e*gras:.3g}','stroke-linecap':'round','stroke-linejoin':'round'})
        g.append(E('path',**a));n+=len(s)
    if hasattr(d,'reperes'): o['reperes']={k:[(x_*z+X-x0*z,y_*z+Y-y0*z) for x_,y_ in v] for k,v in d.reperes.items()}
    return g,(X,Y,(x1-x0)*z,(y1-y0)*z),n

def lumiere(l,r):
    """La lumière de la lampe de « L'atelier » part de la nouvelle ampoule, entre les deux bouts de l'abat-jour."""
    (ax,ay),(bx,by)=r['bord'];L=math.hypot(bx-ax,by-ay);n=(-(by-ay)/L,(bx-ax)/L);c=((ax+bx)/2,(ay+by)/2);rim=16;a=lambda v:round(v,1)
    l.update(pivot=[a(c[0]-n[0]*rim),a(c[1]-n[1]*rim)],angle=round(math.degrees(math.atan2(n[1],n[0])),1),half=22,rim=rim,rimHalf=a(L/2),
        bulb=[a(v) for v in r['ampoule'][0]],bulbRadius=a(r['ampoule'][1][0]-r['ampoule'][0][0]+1),hood=[a(v) for p in r['abatjour'] for v in p])

def place(u):
    f=DECORS/u/'univers.json';j=json.loads(f.read_text());D=j['decor'];images={};noms={n['key']:n for n in D['names']};total=0
    def image(i):
        if i not in images: images[i]=T.parse(DECORS/u/f'{i}.svg').getroot()
        return images[i]
    for k,(cle,nom,i,cadre,o) in enumerate(PLACES[u]):
        r=image(i)
        if 'vue' in o: r.set('viewBox','0 0 %g %g'%o['vue']);r.set('width','%g'%o['vue'][0]);r.set('height','%g'%o['vue'][1])
        vb=[float(v) for v in r.get('viewBox').split()];ident=f'dessin-{cle}'+(f'-{k}' if nom is None else '');vieux=[c for c in r if c.get('id')==ident]
        if 'at' in o:
            # une image plus grande qu'avant ; ce qui la fait bouger tourne autour du même point qu'avant, sauf dit
            q=[p for p in D['pieces'] if p.get('picture')==i][o.get('fois',0)];q['at']=list(o['at'])
            if 'origine' in o: q['move']['origin']=list(o['origine'])
        if o.get('fois'): continue
        at=next((p['at'] for p in D['pieces'] if p.get('picture')==i and p.get('at')),None);ech=at[2]/vb[2] if at else 1
        place_=len(r);retire=[]
        if o.get('seul'): retire=list(r)
        elif vieux: retire=vieux
        else:
            defs=[c for c in r if c.tag.endswith('defs')]
            zones=o.get('avant') or [noms[nom]['at'][:4]]
            for c in r:
                if c.tag.endswith('defs') or (c.get('id') or '').startswith('dessin-'): continue
                m=mesure(c,vb,defs)
                if not m: continue
                for x,y,w,h in zones:
                    mx,my=max(3,w*.12),max(3,h*.12);aire=(m[2]+1)*(m[3]+1)
                    s=max(0,min(m[0]+m[2]+.5,x+w+mx)-max(m[0]-.5,x-mx))*max(0,min(m[1]+m[3]+.5,y+h+my)-max(m[1]-.5,y-my))
                    if s/aire>=.8: retire.append(c);DETAIL and print('    ',[round(v) for v in m],c.tag[-7:]);break
        if retire: place_=list(r).index(retire[0])
        print(f'  {u}/{i} {cle} : {len(retire)} retiré(s)',end='')
        for c in retire: r.remove(c)
        g,b,n=groupe(cle,cadre,o,ech,ident);total+=n
        assert b[0]>=vb[0]-.6 and b[1]>=vb[1]-.6 and b[0]+b[2]<=vb[0]+vb[2]+.6 and b[1]+b[3]<=vb[1]+vb[3]+.6,f'{u}/{i} {cle} : dessin coupé par le bord de son image'
        if cle=='lampe': lumiere(D['light']['lamp'],o['reperes'])
        X=(at[0]+(b[0]-vb[0])*ech,at[0]+(b[0]+b[2]-vb[0])*ech) if at else (b[0],b[0]+b[2])
        assert X[1]<=FEUILLE[0] or X[0]>=FEUILLE[1],f'{u}/{i} {cle} : sous la feuille {X}'
        r.insert(place_,g);print(f', {n} signes')
        if nom and o.get('nom',True) and not (o.get('part')==0 and i!='plante' and i!='gauche'):
            if at: b=(at[0]+(b[0]-vb[0])*ech,at[1]+(b[1]-vb[1])*ech,b[2]*ech,b[3]*ech)
            noms[nom]['at']=[round(max(0,b[0]),1),round(max(0,b[1]),1),round(min(b[2],PORTRAIT[0]-b[0]),1),round(min(b[3],PORTRAIT[1]-b[1]),1)]
    for i,r in images.items(): (DECORS/u/f'{i}.svg').write_text(T.tostring(r,encoding='unicode')+'\n')
    f.write_text(json.dumps(j,ensure_ascii=False,indent=json_indent(f))+'\n');print(u,total,'signes')

def json_indent(f):
    l=f.read_text().split('\n');return len(l[1])-len(l[1].lstrip()) if len(l)>1 and l[1].strip() else None

if __name__=='__main__':
    for u in [a for a in sys.argv[1:] if a[0]!='-'] or PLACES: place(u)
