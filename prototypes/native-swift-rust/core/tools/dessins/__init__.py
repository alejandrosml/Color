# SPDX-License-Identifier: MIT
"""Les dessins réalistes de Color 1.5 : DESSINS[clé]() rend un dessin sur la grille de 100."""
from . import animaux,couleurs,objets,plantes
_CLES={animaux:'elephant girafe lion zebre suricate ecureuil herisson rougegorge monarque marmotte bouquetin aigle vache mouton coq poule canard hirondelle pigeon tortue dauphins pieuvre clown hippocampe poissonpapillon crabe etoiledemer meduse anemone',
plantes:'amanite coquelicot marguerite jacinthe epicea pommier edelweiss gentiane baobab acacia plante',
objets:'chatendormi comete astronaute satellite soucoupe botte ferme epouvantail telepherique ancre tresor arcdetriomphe wallace morris ours globe cubes livres pinceaux lampe',
couleurs:'chatassis chiendebout lapin cheval mesange carpe machaon rose chene cepe pommemure voiturette voilier fuseespatiale maisonnette montgolfiere tyrannosaure triceratops'}
DESSINS={k:getattr(m,k) for m,c in _CLES.items() for k in c.split()}
