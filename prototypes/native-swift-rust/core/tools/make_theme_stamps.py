#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Les tampons des univers (Color 1.5), de 24 à la fin : les dessins réalistes de
tools/dessins, les planètes de tools/planets.json (make_planets.py) et, pour les
autres, les décors tels que src/catalogues/univers.txt les décrit. Chacun devient un fichier de art/tampons/, sur la grille de
100 unités, chaque couleur pleine : une ombre transparente est mêlée à ce
qu'elle couvre, une découpe devient une surface.

Leur ordre donne leur numéro, que gardent les projets : une fois Color 1.5
publiée, n'ajouter qu'à la fin. Après : make_stamp_catalog.py, puis les
catalogues. Demande cairocffi, pyclipper, numpy et opencv-python-headless.

    python3 tools/make_theme_stamps.py [planche.png]
"""
import json, re, math, sys, glob, pathlib

ROOT=str(pathlib.Path(__file__).resolve().parent.parent)+'/'
def mul(a,b):
    return (a[0]*b[0]+a[2]*b[1],a[1]*b[0]+a[3]*b[1],a[0]*b[2]+a[2]*b[3],a[1]*b[2]+a[3]*b[3],a[0]*b[4]+a[2]*b[5]+a[4],a[1]*b[4]+a[3]*b[5]+a[5])
def app(m,x,y): return (m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5])
def parse_path(d):
    out=[];t=d.split();i=0
    n={'M':2,'L':2,'C':6,'Q':4,'Z':0}
    while i<len(t):
        c=t[i];i+=1;k=n[c];out.append((c,[float(v) for v in t[i:i+k]]));i+=k
    return out
def tr(p,m):
    r=[]
    for c,v in p:
        w=[]
        for j in range(0,len(v),2): w+=app(m,v[j],v[j+1])
        r.append((c,w))
    return r
def bbox(p):
    # exact enough: flatten curves
    xs=[];ys=[];cur=(0,0)
    for c,v in p:
        if c in'ML': cur=(v[0],v[1]);xs.append(v[0]);ys.append(v[1])
        elif c=='C':
            for s in range(1,9):
                t=s/8;u=1-t
                xs.append(u**3*cur[0]+3*u*u*t*v[0]+3*u*t*t*v[2]+t**3*v[4]); ys.append(u**3*cur[1]+3*u*u*t*v[1]+3*u*t*t*v[3]+t**3*v[5])
            cur=(v[4],v[5])
        elif c=='Q':
            for s in range(1,7):
                t=s/6;u=1-t
                xs.append(u*u*cur[0]+2*u*t*v[0]+t*t*v[2]); ys.append(u*u*cur[1]+2*u*t*v[1]+t*t*v[3])
            cur=(v[2],v[3])
    return (min(xs),min(ys),max(xs),max(ys)) if xs else (0,0,0,0)
def load():
    U={};cur=None
    for line in open(ROOT+'src/catalogues/univers.txt'):
        line=line.rstrip('\n')
        if line.startswith('U '): u=line[2:];U[u]={}
        elif line.startswith('P '):
            _,k,w,h=line.split(' ');cur=[];U[u][k]=(float(w),float(h),cur)
        elif line=='X': cur=None
        elif cur is not None: cur.append(line)
    return U
def colour(s):
    """'#rrggbbaa' ou dégradé -> (r,g,b,a) moyen"""
    if s in('-','n'): return None
    if s[0]=='#': return tuple(int(s[i:i+2],16) for i in(1,3,5))+(int(s[7:9],16)/255,)
    cols=re.findall(r'#([0-9a-f]{8})',s)
    cs=[tuple(int(c[i:i+2],16) for i in(0,2,4))+(int(c[6:8],16)/255,) for c in cols]
    if min(c[3] for c in cs)<.1 and max(c[3] for c in cs)<1: return None
    n=len(cs); return tuple(round(sum(c[i] for c in cs)/n) for i in range(3))+(sum(c[3] for c in cs)/n,)
def draws(lines):
    """[(path, fill, (stroke,width), op, clips, tag)] en repère de l'image"""
    out=[];stack=[((1,0,0,1,0,0),1.0,[])];i=0;kinds=[]
    clip_open=None
    k=0
    while k<len(lines):
        l=lines[k];k+=1
        f=l.split(' ')
        if f[0]=='G':
            m,o,cl=stack[-1]; op=float(f[1]); mt=f[2]
            nm=m if mt=='-' else mul(m,tuple(float(x) for x in mt.split(';')))
            stack.append((nm,o*op,list(cl)))
        elif f[0]=='C': pass
        elif f[0]=='K':
            m,o,cl=stack[-1]
            cl.append((f[1],tr(parse_path(' '.join(f[2:])),m)))
        elif f[0]=='E': stack.pop()
        elif f[0]=='D':
            m,o,cl=stack[-1]
            fill=f[2];st=f[3]
            fr='n'
            if ',' in fill and not fill.startswith(('L:','R:')): fill,fr=fill.rsplit(',',1)
            elif fill!='-': fill,fr=fill.rsplit(',',1)
            fo=1.0
            if f[1] not in('f',): pass
            s=None
            if st!='-':
                parts=st.rsplit(',',3)
                s=(colour(parts[0]),float(parts[1])*math.sqrt(abs(m[0]*m[3]-m[1]*m[2])))
            p=tr(parse_path(' '.join(f[4:])),m)
            out.append((p,None if fill=='-' else colour(fill),s,o,list(cl),fr))
        elif f[0]=='X':break
        else: print('?',l[:80])
    return out

import cairocffi as cairo
U=load()
def toplevel(lines):
    out=[];d=0;cur=[]
    for l in lines:
        cur.append(l)
        if l[0]=='G': d+=1
        if l[0]=='E' : d-=1
        if d==0 and l[0] in 'DE': out.append(cur);cur=[]
    return out
def items(u):
    j=json.load(open(ROOT+f'art/univers/{u}/univers.json'))['decor'];res=[]
    seen=set()
    for p in j['pieces']:
        pic=p.get('picture') or (p.get('pictures') or [None])[0]
        if not isinstance(pic,str) or pic not in U[u]: continue
        w,h,lines=U[u][pic]
        at=p.get('at'); m=(1,0,0,1,0,0)
        if at: m=(at[2]/w,0,0,at[3]/h,at[0],at[1])
        role=p.get('role')
        for tl in toplevel(lines):
            ds=[(tr(q,m),f,(s and (s[0],s[1]*abs(m[0]))),o,[(r,tr(c,m)) for r,c in cl],fr) for q,f,s,o,cl,fr in draws(tl)]
            if not ds: continue
            b=[bbox(q[0]) for q in ds]
            bb=(min(x[0] for x in b),min(x[1] for x in b),max(x[2] for x in b),max(x[3] for x in b))
            res.append((pic,role,bb,ds))
    return j,res
def pick(u,key,marge=0.12,seuil=.8,fond=False):
    j,its=items(u)
    n=next(n for n in j['names'] if n['key']==key)
    x,y,w,h=n['at'][:4]; mx,my=max(3,w*marge),max(3,h*marge)
    X0,Y0,X1,Y1=x-mx,y-my,x+w+mx,y+h+my
    sel=[]
    for pic,role,bb,ds in its:
        if role=='ground' and not fond: continue
        a=max(1e-6,(bb[2]-bb[0]+1)*(bb[3]-bb[1]+1))
        i=max(0,min(bb[2]+.5,X1)-max(bb[0]-.5,X0))*max(0,min(bb[3]+.5,Y1)-max(bb[1]-.5,Y0))
        if i/a>=seuil: sel.append(ds)
    return n,[d for ds in sel for d in ds]
def path(ctx,p):
    ctx.new_path();cur=(0,0)
    for c,v in p:
        if c=='M': ctx.move_to(*v);cur=v
        elif c=='L': ctx.line_to(*v);cur=v
        elif c=='C': ctx.curve_to(*v);cur=v[4:]
        elif c=='Q':
            a=cur;q=v[:2];e=v[2:]
            ctx.curve_to(a[0]+2/3*(q[0]-a[0]),a[1]+2/3*(q[1]-a[1]),e[0]+2/3*(q[0]-e[0]),e[1]+2/3*(q[1]-e[1]),*e);cur=e
        else: ctx.close_path()
def dessine(ctx,ds):
    for p,f,s,o,cl,fr in ds:
        ctx.save()
        for r,c in cl: path(ctx,c);ctx.clip()
        if f:
            path(ctx,p);ctx.set_fill_rule(cairo.FILL_RULE_EVEN_ODD if fr=='e' else cairo.FILL_RULE_WINDING);ctx.set_source_rgba(f[0]/255,f[1]/255,f[2]/255,f[3]*o);ctx.fill()
        if s and s[0]:
            path(ctx,p);c=s[0];ctx.set_source_rgba(c[0]/255,c[1]/255,c[2]/255,c[3]*o);ctx.set_line_width(s[1]);ctx.set_line_cap(1);ctx.set_line_join(1);ctx.stroke()
        ctx.restore()
def cadre(ds):
    b=[]
    for p,f,s,o,cl,fr in ds:
        x=bbox(p)
        for r,c in cl:
            y=bbox(c);x=(max(x[0],y[0]),max(x[1],y[1]),min(x[2],y[2]),min(x[3],y[3]))
        g=s[1]/2 if s else 0
        b.append((x[0]-g,x[1]-g,x[2]+g,x[3]+g))
    return min(x[0] for x in b),min(x[1] for x in b),max(x[2] for x in b),max(x[3] for x in b)

sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
from dessins import DESSINS
from dessins.moteur import couches,cadrer,pose_cadre
OUT=ROOT+'art/tampons/'
# (univers, clé du nom, clé du tampon, nom, article anglais, options)
L=[
# La mer
('mer','clown','clown','Poisson-clown','Clownfish',{}),
('mer','tortue','tortue','Tortue de mer','Sea turtle',{}),
('mer','dauphin','dauphins','Dauphins','Dolphins',{}),
('mer','pieuvre','pieuvre','Pieuvre','Octopus',{}),
('mer','crabe','crabe','Crabe','Crab',{}),
('mer','hippocampe','hippocampe','Hippocampe','Seahorse',{}),
('mer','meduse','meduse','Méduse','Jellyfish',{'un':1}),
('mer','etoile','etoiledemer','Étoile de mer','Starfish',{}),
('mer','papillon','poissonpapillon','Poisson-papillon','Butterflyfish',{}),
('mer','anemone','anemone','Anémone de mer','Sea anemone',{}),
('mer','ancre','ancre','Ancre','Anchor',{}),
('mer','coffre','tresor','Coffre au trésor','Treasure chest',{'hors':[(0,0,34,100),(0,0,100,33)]}),
# L'espace : les planètes dans l'ordre, du Soleil au plus loin
('espace','mercure','mercure','Mercure','Mercury',{'planete':1}),
('espace','venus','venus','Vénus','Venus',{'planete':1}),
('espace','terre','terre','La Terre','The Earth',{'planete':1}),
('espace','lune','pleinelune','La Lune','The Moon',{'planete':1}),
('espace','mars','mars','Mars','Mars',{'planete':1}),
('espace','jupiter','jupiter','Jupiter','Jupiter',{'planete':1}),
('espace','saturne','saturne','Saturne','Saturn',{'planete':1}),
('espace','uranus','uranus','Uranus','Uranus',{'planete':1}),
('espace','neptune','neptune','Neptune','Neptune',{'planete':1}),
('espace','soucoupe','soucoupe','Soucoupe volante','Flying saucer',{}),
('espace','astronaute','astronaute','Astronaute','Astronaut',{'sans':'corde'}),
('espace','satellite','satellite','Satellite','Satellite',{}),
('espace','comete','comete','Comète','Comet',{}),
# La forêt
('foret','ecureuil','ecureuil','Écureuil','Squirrel',{}),
('foret','herisson','herisson','Hérisson','Hedgehog',{}),
('foret','rougegorge','rougegorge','Rouge-gorge','Robin',{}),
('foret','papillon','monarque','Papillon orange','Orange butterfly',{}),
('foret','amanite','amanite','Amanite','Fly agaric',{'un':1}),
('foret','coquelicot','coquelicot','Coquelicots','Poppies',{'un':1,'hors':[(14,48,34,72)]}),
('foret','marguerite','marguerite','Marguerites','Daisies',{}),
('foret','jacinthe','jacinthe','Jacinthe des bois','Bluebell',{}),
('foret','epicea','epicea','Épicéa','Spruce',{'un':1}),
# La campagne
('campagne','vache','vache','Vache','Cow',{'un':1,'hors':[(93,20,101,60)]}),
('campagne','mouton','mouton','Mouton','Sheep',{'un':1}),
('campagne','coq','coq','Coq','Rooster',{}),
('campagne','poule','poule','Poule','Hen',{'un':1}),
('campagne','canard','canard','Canard','Duck',{}),
('campagne','hirondelle','hirondelle','Hirondelle','Swallow',{}),
('campagne','tracteur','tracteur','Tracteur','Tractor',{}),
('campagne','moulin','moulin','Moulin à vent','Windmill',{}),
('campagne','ferme','ferme','Ferme','Farmhouse',{}),
('campagne','pommier','pommier','Pommier','Apple tree',{}),
('campagne','epouvantail','epouvantail','Épouvantail','Scarecrow',{}),
('campagne','botte','botte','Botte de paille','Straw bale',{}),
# La montagne
('montagne','marmotte','marmotte','Marmotte','Marmot',{}),
('montagne','bouquetin','bouquetin','Bouquetin','Ibex',{'un':1,'hors':[(0,0,17.5,48)]}),
('montagne','aigle','aigle','Aigle','Eagle',{}),
('montagne','chalet','chalet','Chalet','Chalet',{'un':1}),
('montagne','telepherique','telepherique','Téléphérique','Cable car',{'garde':(0,0,38,55)}),
('montagne','edelweiss','edelweiss','Edelweiss','Edelweiss',{'un':1}),
('montagne','gentiane','gentiane','Gentiane','Gentian',{}),
# La savane
('savane','elephant','elephant','Éléphant','Elephant',{}),
('savane','girafe','girafe','Girafe','Giraffe',{}),
('savane','lion','lion','Lion','Lion',{}),
('savane','zebre','zebre','Zèbre','Zebra',{}),
('savane','suricate','suricate','Suricate','Meerkat',{}),
('savane','baobab','baobab','Baobab','Baobab',{}),
('savane','acacia','acacia','Acacia','Acacia',{}),
# La ville
('ville','eiffel','eiffel','Tour Eiffel','Eiffel Tower',{}),
('ville','arc','arcdetriomphe','Arc de triomphe','Arc de Triomphe',{}),
('ville','notredame','notredame','Notre-Dame','Notre-Dame',{}),
('ville','metro','metro','Bouche de métro','Metro entrance',{}),
('ville','morris','morris','Colonne Morris','Morris column',{}),
('ville','wallace','wallace','Fontaine Wallace','Wallace fountain',{}),
('ville','reverbere','reverbere','Réverbère','Street lamp',{}),
('ville','pigeon','pigeon','Pigeon','Pigeon',{}),
('ville','immeuble','immeuble','Immeuble','Apartment building',{}),
# L'atelier
('bureau','ours','ours','Ours en peluche','Teddy bear',{}),
('bureau','globe','globe','Globe terrestre','Globe',{}),
('bureau','cubes','cubes','Cubes','Building blocks',{}),
('bureau','livres2','livres','Livres','Books',{}),
('bureau','pinceaux','pinceaux','Pot à pinceaux','Pot of brushes',{}),
('papier','crayon','crayon','Crayon','Pencil',{}),
('papier','cire','cire','Crayons de cire','Wax crayons',{}),
('bureau','horloge','horloge','Horloge','Clock',{'aiguilles':1}),
('bureau','plante','plante','Plante verte','Potted plant',{}),
('bureau','lampe','lampe','Lampe','Lamp',{}),
('bureau','chat','chatendormi','Chat endormi','Sleeping cat',{}),
('papier','gommette','gommette','Gommette','Sticker',{}),
# De la couleur de l'enfant (tools/dessins/couleurs.py)
('',None,'chatassis','Chat assis','Sitting cat',{}),
('',None,'chiendebout','Grand chien','Big dog',{}),
('',None,'lapin','Lapin','Rabbit',{}),
('',None,'cheval','Cheval','Horse',{}),
('',None,'mesange','Mésange','Blue tit',{}),
('',None,'carpe','Carpe','Carp',{}),
('',None,'machaon','Machaon','Swallowtail',{}),
('',None,'rose','Rose','Rose',{}),
('',None,'chene','Chêne','Oak tree',{}),
('',None,'cepe','Cèpe','Penny bun',{}),
('',None,'pommemure','Grosse pomme','Big apple',{}),
('',None,'voiturette','Petite voiture','Little car',{}),
('',None,'voilier','Voilier','Sailing boat',{}),
('',None,'fuseespatiale','Fusée spatiale','Space rocket',{}),
('',None,'maisonnette','Maison fleurie','House with flowers',{}),
('',None,'montgolfiere','Montgolfière','Hot-air balloon',{}),
('',None,'tyrannosaure','Tyrannosaure','Tyrannosaurus',{}),
('',None,'triceratops','Tricératops','Triceratops',{}),
]
def groupes(ds):
    """Dessins qui se touchent."""
    b=[cadre([d]) for d in ds];n=len(ds);par=list(range(n))
    def r(i):
        while par[i]!=i: i=par[i]
        return i
    for i in range(n):
        for j in range(i):
            a,c=b[i],b[j]
            if a[0]<=c[2] and c[0]<=a[2] and a[1]<=c[3] and c[1]<=a[3]: par[r(i)]=r(j)
    g={}
    for i in range(n): g.setdefault(r(i),[]).append(i)
    return [[ds[i] for i in v] for v in g.values()]
def aire(ds): b=cadre(ds);return (b[2]-b[0])*(b[3]-b[1])
import pyclipper
def aplats(p,pas=14):
    ps=[];cur=(0,0);c0=[]
    for c,v in p:
        if c=='M':
            if len(c0)>2: ps.append(c0)
            c0=[(v[0],v[1])];cur=c0[0]
        elif c=='L': c0.append((v[0],v[1]));cur=c0[-1]
        elif c=='C':
            for s in range(1,pas+1):
                t=s/pas;w=1-t;c0.append((w**3*cur[0]+3*w*w*t*v[0]+3*w*t*t*v[2]+t**3*v[4],w**3*cur[1]+3*w*w*t*v[1]+3*w*t*t*v[3]+t**3*v[5]))
            cur=(v[4],v[5])
        elif c=='Q':
            for s in range(1,pas+1):
                t=s/pas;w=1-t;c0.append((w*w*cur[0]+2*w*t*v[0]+t*t*v[2],w*w*cur[1]+2*w*t*v[1]+t*t*v[3]))
            cur=(v[2],v[3])
    if len(c0)>2: ps.append(c0)
    return ps
E=1e5
ent=lambda ps:[[(round(x*E),round(y*E)) for x,y in q] for q in ps]
EO,NZ=pyclipper.PFT_EVENODD,pyclipper.PFT_NONZERO
def simple(ps,tol):
    r=[]
    for q in ps:
        q=pyclipper.CleanPolygon(q,tol*E)
        if len(q)>2 and abs(pyclipper.Area(q))/E/E>tol*tol*4: r.append(q)
    return r
def decoupe(d,tol):
    '''Remplissage et trait découpés comme le décor les découpe : des surfaces, sans découpe.'''
    p,f,s,o,cl,fr=d
    if not cl and fr!='e': return [d]
    out=[]
    clips=[(aplats(c),r) for r,c in cl]
    def coupe(ps,regle):
        for c,r in clips:
            pc=pyclipper.Pyclipper()
            pc.AddPaths(ps,pyclipper.PT_SUBJECT,True) if ps else None
            if not ps: return []
            pc.AddPaths(ent(c),pyclipper.PT_CLIP,True)
            ps=pc.Execute(pyclipper.CT_INTERSECTION,regle,EO if r=='e' else NZ);regle=NZ
        return simple(ps,tol)
    def chemin(ps): return [x for q in ps for x in [('M',[q[0][0]/E,q[0][1]/E])]+[('L',[a/E,b/E]) for a,b in q[1:]]+[('Z',[])]]
    if f:
        ps=ent(aplats(p))
        if fr=='e':
            pc=pyclipper.Pyclipper();pc.AddPaths(ps,pyclipper.PT_SUBJECT,True);ps=pc.Execute(pyclipper.CT_UNION,EO,EO)
        ps=coupe(ps,NZ)
        if ps: out.append((chemin(ps),f,None,o,[],'n'))
    if s and s[0]:
        if not cl: out.append((p,None,s,o,[],'n'))
        else:
            co=pyclipper.PyclipperOffset(arc_tolerance=.02*E)
            ferme=any(c=='Z' for c,v in p)
            for q in ent(aplats(p)) or []:
                co.AddPath(q,pyclipper.JT_ROUND,pyclipper.ET_CLOSEDLINE if ferme else pyclipper.ET_OPENROUND)
            seg=[q for q in ent([[tuple(v) for c,v in p]])] if not aplats(p) else []
            for q in seg: co.AddPath(q,pyclipper.JT_ROUND,pyclipper.ET_OPENROUND)
            ps=coupe(co.Execute(s[1]/2*E),NZ)
            if ps: out.append((chemin(ps),s[0],None,o,[],'n'))
    return out
def zone(ds,o):
    if not('hors' in o or 'garde' in o): return ds
    b=cadre(ds);z=94/max(b[2]-b[0],b[3]-b[1]);ox=3+(94-(b[2]-b[0])*z)/2;oy=3+(94-(b[3]-b[1])*z)/2
    r=[]
    for d in ds:
        c=cadre([d]);x=((c[0]+c[2])/2-b[0])*z+ox;y=((c[1]+c[3])/2-b[1])*z+oy
        i=lambda q:q[0]<=x<=q[2] and q[1]<=y<=q[3]
        if any(i(q) for q in o.get('hors',[])): continue
        if 'garde' in o and not i(o['garde']): continue
        r.append(d)
    return r
def planete(k):
    '''Une planète de tools/planets.json, en dessins comme ceux d'un décor.'''
    v=json.load(open(ROOT+'tools/planets.json'))[k];a=math.radians(v.get('penche',0));m=(math.cos(a),math.sin(a),-math.sin(a),math.cos(a),0,0)
    enc=(41,61,75,1.0);co=lambda c:tuple(int(c[i:i+2],16) for i in(1,3,5))+(1.0,)
    plein=lambda f:(tr(parse_path(f[0]),m),co(f[1]),None,1.0,[],'n');rx,ry=v['r']
    q=.5522847;bord=parse_path(f'M {rx} 0 C {rx} {q*ry} {q*rx} {ry} 0 {ry} C {-q*rx} {ry} {-rx} {q*ry} {-rx} 0 C {-rx} {-q*ry} {-q*rx} {-ry} 0 {-ry} C {q*rx} {-ry} {rx} {-q*ry} {rx} 0 Z')
    trait=lambda p,w:(tr(p,m),None,(enc,w),1.0,[],'n')
    if 'globe' not in v: return [plein(f) for f in v['formes']]+[trait(bord,5)]
    return ([plein(f) for f in v['derriere']]+[trait(parse_path(d),5.5) for d in v['traits_derriere']]+[plein(f) for f in v['globe']]
            +[trait(bord,5.5)]+[plein(f) for f in v['devant']]+[trait(parse_path(d),5.5) for d in v['traits_devant']])
def choisir(u,k,o):
    if o.get('planete'): return None,planete(k)
    n,ds=pick(u,k)
    if o.get('un'):
        gs=groupes(ds)
        if o.get('choix')=='cabine': gs.sort(key=lambda g:cadre(g)[1]); ds=gs[0]
        else: ds=max(gs,key=aire)
    ds=zone(ds,o)
    b=cadre(ds);tol=max(b[2]-b[0],b[3]-b[1])/94*.04
    ds=[e for d in ds for e in decoupe(d,tol)]
    if o.get('aiguilles'):
        x,y=(b[0]+b[2])/2,(b[1]+b[3])/2;R=(b[2]-b[0])/2;e=(41,61,75,1.0)
        def aig(a,l,w): t=math.radians(a-90); ds.append(([('M',[x,y]),('L',[x+l*R*math.cos(t),y+l*R*math.sin(t)])],None,(e,w*R),1.0,[],'n'))
        aig(305,.42,.09);aig(55,.6,.06)
        r=.07*R;k_=.5523*r
        ds.append(([('M',[x+r,y]),('C',[x+r,y+k_,x+k_,y+r,x,y+r]),('C',[x-k_,y+r,x-r,y+k_,x-r,y]),('C',[x-r,y-k_,x-k_,y-r,x,y-r]),('C',[x+k_,y-r,x+r,y-k_,x+r,y]),('Z',[])],(215,94,86,1.0),None,1.0,[],'n'))
    return n,ds
def dedans(p,f,ctxm):
    pass
def aplatir(ds,b,z):
    """Chaque dessin d'une couleur pleine, celle qu'on voit ; mesurée sur une image."""
    N=400;sf=cairo.ImageSurface(cairo.FORMAT_ARGB32,N,N);g=cairo.Context(sf)
    g.set_source_rgb(1,1,1);g.paint();g.scale(N/100,N/100)
    out=[]
    for p,f,s,o,cl,fr in ds:
        q=[(c,[ (v-b[0])*z+OX if i%2==0 else (v-b[1])*z+OY for i,v in enumerate(vs)]) for c,vs in p]
        sw=s and (s[0],s[1]*z)
        def vu(col,stroke):
            a=col[3]*o
            if a>=.995: return col[:3]
            m=cairo.ImageSurface(cairo.FORMAT_A8,N,N);h=cairo.Context(m);h.scale(N/100,N/100);path(h,q)
            if stroke: h.set_line_width(max(sw[1],.4));h.set_line_cap(1);h.stroke()
            else: h.set_fill_rule(cairo.FILL_RULE_EVEN_ODD if fr=='e' else cairo.FILL_RULE_WINDING);h.fill()
            sf.flush();m.flush();M=m.get_data();D=sf.get_data();st=m.get_stride();S4=sf.get_stride();t=[0,0,0];k=0
            for y in range(0,N,2):
                for x in range(0,N,2):
                    if M[y*st+x][0]>128 if isinstance(M[y*st+x],bytes) else M[y*st+x]>128:
                        i=y*S4+4*x
                        px=[D[i+2],D[i+1],D[i]]
                        px=[v[0] if isinstance(v,bytes) else v for v in px]
                        for c in range(3): t[c]+=px[c]
                        k+=1
            if not k: return None
            return tuple(round(t[c]/k*(1-a)+col[c]*a) for c in range(3))
        fc=vu(f,False) if f and f[3]*o>.02 else None
        sc=vu(sw[0],True) if sw and sw[0] and sw[0][3]*o>.02 else None
        if fc is None and sc is None: continue
        out.append((q,fc,(sc,sw[1]) if sc is not None else None,fr,bool(cl)))
        path(g,q)
        if fc is not None: g.set_fill_rule(cairo.FILL_RULE_EVEN_ODD if fr=='e' else cairo.FILL_RULE_WINDING);g.set_source_rgb(*[v/255 for v in fc]);g.fill()
        path(g,q)
        if sc is not None: g.set_source_rgb(*[v/255 for v in sc]);g.set_line_width(sw[1]);g.set_line_cap(1);g.set_line_join(1);g.stroke()
    return out
def num(v):
    s=f'{v:.1f}'.rstrip('0').rstrip('.')
    return '0' if s in('-0','') else s
def data(q):
    # chiffres au dixième ; un chemin de tools/dessins est déjà écrit, ses petits détails au centième
    return q if isinstance(q,str) else ' '.join(c+(' ' if v else '')+' '.join(num(x) for x in v) for c,v in q)
ROLES={'#d75e56':'couleur','#96413c':'sombre','#efbebb':'claire'}
def recadre(d):
    '''Le dessin, trait compris, ramené dans la grille avec trois unités de marge.'''
    b=[]
    for ps,c,t in d.f:
        e=t[1]/2 if t else 0;b+=[[(min(x for x,y in p)-e,min(y for x,y in p)-e),(max(x for x,y in p)+e,max(y for x,y in p)+e)] for p in ps]
    k=cadrer(b,3);d.f=[([pose_cadre(p,k) for p in ps],c,t and ((t[0],t[1]*k[0])+tuple(t[2:]))) for ps,c,t in d.f];return couches(d)
def ecrit(n,u,key,nom,a):
    # Un tampon d'un univers garde ses couleurs, même quand l'une d'elles est celle d'un rôle.
    role=lambda a,c:f' data-{a}="{ROLES[c]}"' if not u and c in ROLES else ''
    lignes=['<?xml version="1.0" encoding="UTF-8"?>',f'<!-- Color : le tampon « {nom} », n° {n} (Color 1.5), '+(f'pour l’univers « {u} »' if u else 'de la couleur choisie')+' : un dessin original'+(' (tools/dessins, docs/DESSINS.md)' if key in DESSINS else ' tiré du décor')+',',
     '     sur la grille de 100 unités, chaque couleur pleine. '+('Il garde ses couleurs.' if u else 'data-fill dit où va la couleur.')+' Son numéro est celui que gardent les',
     '     projets : un tampon s’ajoute à la fin, sans jamais changer de place.','     Créé par Alejandro San Martin Lamas (https://github.com/alejandrosml). -->',
     '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">',f'  <title>{nom}</title>']
    h=lambda c:'#%02x%02x%02x'%c
    for q,fc,s,fr,cl in a:
        l=f'  <path d="{data(q)}" fill="{h(fc) if fc is not None else "none"}"'+role('fill',fc and h(fc))
        if s: l+=f' stroke="{h(s[0])}" stroke-width="{max(0.1,round(s[1],2)):g}" stroke-linecap="round" stroke-linejoin="round"'+role('stroke',h(s[0]))
        lignes.append(l+'/>')
    lignes.append('</svg>')
    open(OUT+f'{n}-{key}.svg','w').write('\n'.join(lignes)+'\n')
def main(ecrire):
    global OX,OY
    tailles=[];n0=24;res=[]
    for i,(u,k,key,nom,en,o) in enumerate(L):
        if key in DESSINS:
            hx=lambda c:tuple(int(c[j:j+2],16) for j in(1,3,5))
            a=[(q,f and hx(f),t and (hx(t),e),'n',False) for q,f,t,e in recadre(DESSINS[key]())]
            t=sum(len(data(x[0])) for x in a);tailles.append((t,key,len(a)));res.append((i+n0,u,key,nom,en,a))
            if ecrire: ecrit(i+n0,u,key,nom,a)
            continue
        n,ds=choisir(u,k,o)
        if key=='horloge':
            pass
        if o.get('sans')=='corde':
            ds=[d for d in ds if not(d[1] is None and cadre([d])[3]-cadre([d])[1]>cadre(ds)[3]*0 and d is ds[0])]
        b=cadre(ds);z=94/max(b[2]-b[0],b[3]-b[1])
        OX=3+(94-(b[2]-b[0])*z)/2;OY=3+(94-(b[3]-b[1])*z)/2
        a=aplatir(ds,b,z)
        if any(x[3]=='e' for x in a): print('pair-impair',key)
        if any(x[4] for x in a): print('découpe',key)
        t=sum(len(data(x[0])) for x in a);tailles.append((t,key,len(a)))
        res.append((i+n0,u,key,nom,en,a))
        if ecrire:
            ecrit(i+n0,u,key,nom,a)
    tailles.sort(reverse=True);print(sum(t[0] for t in tailles),tailles[:12],len(L))
    C=11;S=130;R=(len(res)+C-1)//C
    sf=cairo.ImageSurface(cairo.FORMAT_RGB24,C*S,R*(S+16));g=cairo.Context(sf);g.set_source_rgb(1,1,1);g.paint()
    for k,(i,u,key,nom,en,a) in enumerate(res):
        x=(k%C)*S;y=(k//C)*(S+16);g.set_source_rgb(0,0,0);g.set_font_size(11);g.move_to(x+4,y+S+10);g.show_text(f'{i} {nom}')
        g.save();g.translate(x+3,y+3);g.scale(1.24,1.24)
        for q,fc,s,fr,cl in a:
            q=parse_path(data(q));path(g,q)
            if fc is not None: g.set_source_rgb(*[v/255 for v in fc]);g.fill()
            path(g,q)
            if s: g.set_source_rgb(*[v/255 for v in s[0]]);g.set_line_width(s[1]);g.set_line_cap(1);g.set_line_join(1);g.stroke()
        g.restore()
    sf.write_to_png(sys.argv[1] if len(sys.argv)>1 else 'tampons.png')
    return res
if __name__=='__main__':
    for vieux in sorted(glob.glob(OUT+'*.svg'))[24:]:
        if int(pathlib.Path(vieux).name.split('-')[0])>=24: pathlib.Path(vieux).unlink()
    main(True)
