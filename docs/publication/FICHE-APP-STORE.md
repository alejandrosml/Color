# Color sur l'App Store — la fiche, prête à coller

Une seule fiche dans App Store Connect pour le Mac, l'iPhone et l'iPad : les trois portent l'identifiant `fr.aisml.color`. Les textes sont en français ; jusqu'à la 1.0.1, Color n'existe qu'en français. La 1.1 parle aussi anglais : sa fiche reçoit une localisation anglaise, prête plus bas.

## Où en est la fiche (26 décembre 2026)

**La 1.5.0 (47) est envoyée à la vérification d'Apple, pour le Mac et pour l'iPhone et l'iPad**, le 26 décembre, en publication automatique dès l'accord. L'accord du propriétaire : « Prépare la 1.5 et publie dans la foulée partout » (26 décembre, 0 h 02). Textes de « La version 1.5 », plus bas, et captures refaites, en `fr-FR`, `en-US` et `en-GB`. Au Microsoft Store, la soumission 6 est en certification ; sa description est la même, sauf que le film y est « une image animée », pas une vidéo.

**La 1.4.1 (46) est acceptée par Apple et publiée partout** : l'iPhone et l'iPad le 22 décembre, le Mac constaté le 24 au matin. L'accord du propriétaire était donné d'avance (21 décembre). Les builds 46 envoyés par « Envoyer Color vers l'App Store » (Mac à 0 h 17, iPhone et iPad à 0 h 20, « VALID »), les deux versions 1.4.1 créées et remplies par `app_store_connect.py preparer --fiche` (les textes de « La version 1.4.1 », plus bas), puis envoyées par `envoyer --accord-du-proprietaire`. Les captures de la 1.3 sont reprises.

**La 1.4.0 (45) est acceptée par Apple et publiée partout depuis le 12 décembre** (le Mac, l'iPhone et l'iPad ; vérifié le 21 décembre dans l'App Store). Son envoi : avec l'accord du propriétaire (« Oui, partout », 12 décembre vers 12 h 15). Les builds 45 envoyés par « Envoyer Color vers l'App Store » (Mac à 12 h 23, iPhone et iPad à 12 h 25, « VALID »), après la mise à jour de ses deux scripts sur le Mac (`construction-mac/envoyer-app-store.py` et `mobiles_communs.py`, ceux de la 1.3, qui compilent le cœur d'iOS pour iOS 16 comme l'app ; les anciens, restés à la 1.1, le compilaient pour iOS 18 : ils sont dans `construction-mac/anciens-1.4.0+45/`). Cargo a pourtant repris le cœur d'iOS que l'essai du simulateur venait de compiler avec les anciens réglages (« Finished » en 0,05 s) : l'éditeur de liens avertit d'un cœur « fait pour iOS 18 » dans une app pour iOS 16, comme pour la 1.3. Vérifié ensuite dans le nuage (mêmes sources, Rust 1.99) : compilé pour iOS 16 ou pour iOS 18, le cœur est le même au code près (un seul octet diffère, l'étiquette de la version minimale ; les mêmes 171 fonctions du système) ; il tourne donc de la même façon sous iOS 16. Le prochain cœur compilé portera la bonne étiquette ; les deux versions 1.4.0 créées et remplies par `app_store_connect.py preparer --fiche` (les textes de « La version 1.4 », plus bas), puis envoyées par `envoyer --accord-du-proprietaire` vers 12 h 30. Les captures de la 1.3 sont reprises par les nouvelles versions.

**La 1.3.0 (44) est acceptée par Apple et publiée partout** : pour l'iPhone et l'iPad (« prête pour la distribution », constaté le 10 décembre à 18 h 07), puis pour le Mac (vérifiée le 11 décembre, constatée publiée le 12 décembre à 10 h 07). Les deux ont été envoyées avec leurs captures, avec l'accord du propriétaire (« Oui, dans les deux boutiques »). Le 9 décembre : les builds 44 envoyés par « Envoyer Color vers l'App Store » (Mac à 23 h 05, iPhone et iPad à 23 h 09, « VALID ») ; les deux versions 1.3.0 créées et remplies par `app_store_connect.py preparer --fiche` (les textes de « La version 1.3 », plus bas, en `fr-FR`, `en-US` et `en-GB`) ; envoyées par `envoyer --accord-du-proprietaire` vers 23 h 15, d'abord avec les captures de la 1.2. Puis, à la demande du propriétaire (« mets à jour les 2 choses qui restent en 1.2 ») : les deux versions reprises de la vérification par `retirer --accord-du-proprietaire` avant qu'Apple ne la commence, **les 45 captures de la 1.3** chargées par `captures` (Mac : 5 par langue ; iPhone et iPad 13 pouces : 5 et 5 par langue ; voir « Les captures d'écran »), et les deux versions renvoyées par `envoyer --accord-du-proprietaire` à 23 h 32. La 1.2.0 (43) est remplacée partout.

**La 1.2.0 (43), 16 novembre : envoyée à la vérification d'Apple, pour le Mac et pour l'iPhone et l'iPad**, en publication automatique dès l'accord ; acceptée et publiée depuis. Le 16 novembre : les builds 43 envoyés par « Envoyer Color vers l'App Store » (Mac à 22 h 32, iPhone et iPad à 22 h 35, « VALID » aussitôt) ; les deux versions 1.2.0 créées et remplies par la clé d'API (`app_store_connect.py preparer --fiche`) — description, nouveautés, texte promotionnel, mots-clés et adresses en `fr-FR`, `en-US` et `en-GB`, notes pour la vérification, copyright —, les 45 captures chargées par `captures` (Mac : 5 par langue ; iPhone et iPad 13 pouces : 5 et 5 par langue) ; envoyées à la vérification par `envoyer --accord-du-proprietaire` à 22 h 46 et 22 h 47. **La 1.1.1 (42) reste publiée partout** jusqu'à l'accord.

Ce qui suit raconte les versions précédentes.

**La 1.1.1 (42), 11 novembre : publiée sur le Mac, en attente de vérification pour l'iPhone et l'iPad.** Le 10 novembre, à ta demande (« pousser la dernière version, puis toujours la dernière »), les builds 1.1.1 (42) sont partis chez Apple par « Envoyer Color vers l'App Store », et les deux versions 1.1.1 ont été préparées par la clé d'API puis envoyées à la vérification vers 23 h, en publication automatique. Le 11 novembre vers 16 h 15, App Store Connect dit la 1.1.1 du Mac « prête pour la distribution » : elle est publiée, dans la catégorie Enfants. Celle de l'iPhone et de l'iPad a suivi le 13 novembre. Le détail : `docs/JALON-1.1.1.md`.

- **La 1.0.0 (39) de l'iPhone et de l'iPad a été acceptée le 10 novembre** (courriel de 8 h 56). Leur 1.0.1 et leur 1.1.0 ne sont jamais parties à la vérification : l'iPhone passe de la 1.0.0 à la 1.1.1, le Mac de la 1.0.1 à la 1.1.1. Les builds 1.1.0 (41) restent chez Apple sans servir.
- **« Fait pour les enfants » est coché, tranche « 5 ans et moins »** (10 novembre). Apple l'a accepté sur le Mac : la case ne se décoche plus, et toutes les versions suivantes suivent les règles 1.3 et 5.1.4.
- **Le sous-titre** est redevenu « Atelier de dessin pour enfants » ; la description redit « pour les enfants ».
- **Les pages anglaises** (`en-US` et `en-GB`) existent : description, mots-clés, texte promotionnel, nouveautés, adresses, sous-titre « Drawing studio for children ». **Le nom « Color » était déjà pris en anglais : tu as choisi « Color: Drawing Studio »** ; le nom français reste « Color ».
- **Les nouveautés de la 1.1.1** sont celles de la 1.1, plus bas, avec une ligne de plus : « Les douze pages à colorier ont été redessinées : de nouveaux dessins, plus beaux. » (« The twelve colouring pages have been redrawn: new, nicer drawings. »)
- **Les captures** de la 1.1.1 sont encore celles de la 1.0, en français même sur les pages anglaises, et celle du coloriage montre l'ancien dinosaure : la 1.2 les remplace toutes, en français et en anglais (voir « Les captures d'écran »).
- Apple Vision Pro : rien à faire, App Store Connect dit de lui-même que la 1.1.1 n'y est pas disponible.

**macOS : la 1.0.0 acceptée le 4 novembre, la 1.0.1 acceptée le 6.** Apple a accepté Color 1.0.0 (39) pour le Mac le 4 novembre au soir (courriel de 20 h 17), et l'a publiée aussitôt, comme prévu. Le 5 novembre, à ta demande, les builds 1.0.1 (40) du Mac, de l'iPhone et de l'iPad sont partis chez Apple (« Envoyer Color vers l'App Store », vers 0 h 25), et la version 1.0.1 du Mac a été envoyée à la vérification à 0 h 38, avec ton accord :

- la description commence par « Color est un petit atelier de dessin. », comme sur l'iPhone ;
- les nouveautés sont celles de la fiche, plus bas, sans leur première ligne : le doigt, le stylet et la main posée sur l'écran ne concernent pas le Mac ;
- publication automatique dès l'accord d'Apple, à tous les utilisateurs d'un coup, en gardant la note existante.

Apple a accepté la 1.0.1 (40) du Mac dans la nuit du 5 au 6 novembre (courriel de 0 h 05) : publiée automatiquement, comme la 1.0.0.

**iOS : refusée le 3 novembre, renvoyée le 4, toujours « En attente de vérification ».** Le 3 novembre au soir, Apple a refusé la version iOS 1.0.0 (39), vérifiée sur un iPad Air 11 pouces (M3), selon la règle **2.3.8, « Accurate Metadata »**. Le sous-titre « Atelier de dessin pour enfants » présentait Color comme faite pour les enfants, alors que l'app n'était pas dans la catégorie Enfants. Apple laissait le choix : retirer du nom, du sous-titre, de l'icône et des captures ce qui dit « pour enfants », ou cocher « Fait pour les enfants ».

Le 4 novembre, à ta demande :

- le sous-titre est devenu **« Atelier de dessin »** ;
- la description commence par « Color est un petit atelier de dessin. », sans « pour les enfants » ;
- tu as approuvé la réponse envoyée à Apple depuis la page « Vérification de l'app », à 11 h 37 ;
- le même build 39 a été renvoyé à 11 h 38 : « En attente de vérification ».

Le build 1.0.1 (40) de l'iPhone et de l'iPad est déjà chez Apple : leur version 1.0.1 se prépare dès que la 1.0.0 est acceptée, avec les nouveautés entières, puis part avec ton accord.

**La catégorie Enfants viendra avec la 1.1** (décidé le 4 novembre ; voir `docs/JALON-1.1.md`). « Fait pour les enfants » ne se décoche plus une fois l'app acceptée.

Le sous-titre est commun aux deux plateformes. La description de la 1.0.0 du Mac, acceptée telle quelle, disait encore « pour les enfants » ; celle de sa 1.0.1 ne le dit plus.

Le 28 octobre, **Color 1.0.0 (39) était soumise à Apple** à 15 h 38 pour iOS et à 15 h 39 pour macOS.

Ce qui a été rempli dans App Store Connect :

- « Informations sur l'app » : nom, sous-titre, catégories, statut de non-professionnel ; droits sur le contenu (**oui**, avec les droits nécessaires) et classification par âge (**4+** dans 172 pays ou régions ; Brésil « AL », Corée du Sud « TOUS », Vietnam « 00+ »), faits par toi.
- Les versions 1.0.0 pour iOS et pour macOS : le build 39, les textes, les adresses, le copyright, le contact et les notes pour la vérification, et la **publication automatique dès l'accord d'Apple** (choisie par toi le 28 octobre, après la soumission).
- « Tarifs et disponibilité » : gratuite, dans les 175 pays.
- « Confidentialité de l'app » : l'adresse de la politique de confidentialité, et « **Données non collectées** », publiée à ta demande.
- Les 12 captures, sur les pages produit de l'iPhone, de l'iPad 13 pouces et du Mac.

Pour une prochaine version, les mêmes réponses : droits sur le contenu « Oui » ; âge « Non » ou « Aucun » partout, avec « Fait pour les enfants », tranche « 5 ans et moins », depuis la 1.1.1 ; confidentialité « Non, nous ne collectons aucune donnée via cette app ».

Ensuite :

1. Apple répond par courriel. D'après Apple, la moitié des soumissions sont vérifiées en moins de 24 heures, 90 % en moins de 48 heures. Une [vérification accélérée](https://developer.apple.com/help/app-review/after-submitting-for-review/request-expedited-review) se demande seulement pour une urgence réelle : un bogue grave, ou une sortie liée à un évènement daté.
2. Si Apple pose une question ou refuse, la réponse se fait dans « Vérification de l'app ».
3. La publication est automatique : dès qu'Apple accepte une version, elle paraît sur l'App Store, sans autre clic.

Facultatif : « Accessibilité de l'app » affiche sur la page produit les aides que Color prend en charge. À ne remplir que pour ce qui a été essayé sur un appareil, VoiceOver par exemple.

## Informations sur l'app

| Champ | À mettre |
|---|---|
| Nom | **Color** en français. En anglais, où « Color » était pris : **Color: Drawing Studio** (ton choix du 10 novembre) |
| Sous-titre (30 caractères au plus) | **Atelier de dessin pour enfants**, revenu le 10 novembre avec la catégorie Enfants (du 4 au 10 novembre : « Atelier de dessin », règle 2.3.8). En anglais : Drawing studio for children |
| Identifiant de lot (Bundle ID) | fr.aisml.color |
| SKU | color |
| Langue principale | Français |
| Catégorie principale | Éducation |
| Catégorie secondaire | Divertissement |
| Droits sur le contenu | « Oui, l'app contient du contenu de tiers, et j'ai les droits nécessaires » : des sons sous licence CC0 et la police DejaVu Sans, dont les licences sont dans « À propos » → « Licences » |
| Classification par âge | Répondre « Aucun » à chaque question : Color obtient **4+** |
| Fait pour les enfants (« Made for Kids ») | **Coché le 10 novembre, tranche « 5 ans et moins »**, et accepté par Apple sur le Mac avec la 1.1.1 : ni la case ni, sans doute, la tranche ne se changent plus. Non coché pour la 1.0 ; décidé le 4 novembre pour la 1.1. La catégorie Enfants demande un contrôle parental devant ce qui fait sortir de l'app et devant les achats ; Color n'a ni l'un ni l'autre, et ses panneaux de fichiers restent dans l'app : pas de contrôle de plus, sauf si Apple le demande. Une seule tranche d'âge (5 ans et moins, 6–8 ou 9–11 ; conseil : 5 ans et moins), sans doute impossible à changer ensuite, comme la case. Retirer alors la disponibilité sur Apple Vision Pro : les apps pour enfants n'y sont pas permises |
| Statut de professionnel (Union européenne) | **Je ne suis pas un professionnel** |

## Prix et disponibilité

- Prix : **gratuit** (0 €).
- Disponibilité : tous les pays.

## Confidentialité de l'app

- URL de la politique de confidentialité : `https://alejandrosml.github.io/Color/confidentialite.html`
- Collecte de données : **« Nous ne collectons pas de données de cette app »**.

## Pour chaque version (macOS, puis iOS)

| Champ | À mettre |
|---|---|
| Texte promotionnel (170) | Jusqu'à la 1.1.1 : Dessine, colorie, tamponne, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet. Pour la 1.2, la 1.3 et la 1.4 : voir « La version 1.2 », « La version 1.3 » et « La version 1.4 ». |
| Mots-clés (100 octets) | dessin,enfant,coloriage,peinture,pinceau,tampon,colorier,atelier,crayon,maternelle,art |
| URL d'assistance | `https://alejandrosml.github.io/Color/` |
| URL marketing | `https://alejandrosml.github.io/Color/` |
| Copyright | 2026 Alejandro San Martin Lamas |
| Version | 1.0.0, 1.0.1 (Mac seulement), 1.1.1, 1.2.0, 1.3.0, 1.4.0, 1.4.1, puis **1.5.0** ; la 1.1.0 n'a jamais été envoyée à la vérification |

### Description (jusqu'à la 1.1.1)

Celle de la 1.2 est plus bas, dans « La version 1.2 » : la pipette n'y est plus promise à tous.

> Color est un petit atelier de dessin. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> *(« pour les enfants » retiré le 4 novembre, puis remis le 10 novembre avec la catégorie Enfants : la description de la 1.1.1 commence par « Color est un petit atelier de dessin pour les enfants. »)*
>
> • Le pinceau, les lignes, les rectangles et les ovales, le texte, la gomme et le pot de peinture.
> • Des tampons à poser et à colorier.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue…
> • Une palette de couleurs, des épaisseurs, la pipette pour reprendre une couleur du dessin.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard.
> • Annuler et rétablir, autant de fois qu'il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques. On peut aussi couper les sons ou l'impression, dessiner sans tenir le bouton, écrire avec un clavier à l'écran, et protéger les options par un calcul.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d'achat, pas d'Internet : tout reste sur l'appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la version 1.0.1 (4 000 caractères au plus)

Le champ « Nouveautés de cette version », que demande toute mise à jour. À mettre sur la page de la version 1.0.1, iOS et macOS, une fois la 1.0.0 « Prête à la distribution ». Sur le Mac (envoyée le 5 novembre), sans la première ligne, qui ne le concerne pas :

> Color est plus rapide et plus légère :
> • le trait suit le doigt et le stylet sans trembler ; une main posée sur l'écran ne dessine plus et ne zoome plus pendant que le stylet dessine ;
> • les grands dessins restent fluides quand on dessine, qu'on zoome ou qu'on déplace la feuille, et dans le film du dessin ;
> • les dessins et les pages à colorier s'ouvrent plus vite, et une image placée derrière un dessin se charge plus vite ;
> • les grands dessins sont copiés moins souvent pendant qu'on dessine ;
> • un dessin enregistré résiste mieux à une coupure de courant ;
> • un son rejoué part sans attendre ;
> • l'application prend moins de place.

### Nouveautés de la version 1.1 (4 000 caractères au plus)

Pour la page de la version 1.1, une fois la 1.0.1 envoyée et acceptée. En français :

> Color 1.1 : de nouveaux outils, et l'anglais.
> • Le pot de peinture remplit aussi le papier entre tes traits, et ne déborde plus par un tout petit trou (sauf aux États-Unis, pour l'instant) ; avec une couleur, un dégradé ou un dégradé rond.
> • « Formes » : le triangle, l'étoile, le cœur, le losange, l'hexagone, la flèche, et l'aimant, qui rend bien droite une forme dessinée à main levée.
> • « Magie » : un arc-en-ciel, de l'herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Le pinceau a cinq pointes : rond, feutre, plume, craie, aérographe ; il suit la pression du stylet.
> • La gomme efface là où elle passe tout ce qui y est peint, en trois tailles.
> • Tourner un élément, le retourner comme dans un miroir ; tourner un tampon avant de le poser.
> • Un mélangeur qui mélange les couleurs comme de la peinture ; tes couleurs restent d'une fois à l'autre.
> • Quatre écritures de plus pour les textes, dont celle de l'école.
> • Le diaporama de « Mes dessins ».
> • Pour toucher plus facilement : le doigt atteint ce qui est tout près, « Régler le toucher », le trait tranquille pour une main qui tremble, un pointeur au clavier ou à la manette.
> • Color parle anglais : il suit la langue de l'appareil, ou celle choisie dans les options.
> • Un dessin abîmé s'ouvre quand même : Color sauve tout ce qui peut l'être.
> • Les dessins enregistrés prennent moins de place. Enregistrés avec la 1.1, ils ne s'ouvrent plus avec les versions précédentes.

En anglais (localisation « English (U.K.) » ou « English (U.S.) ») :

> Color 1.1: new tools, and English.
> • The paint pot also fills the paper between your lines, with one colour, a gradient or a round gradient.
> • “Shapes”: triangle, star, heart, diamond, hexagon, arrow, and the magnet, which makes a freehand shape neat and straight.
> • “Magic”: a rainbow, grass, bricks, confetti, and a mirror that draws twice.
> • The brush has five tips: round, felt pen, nib, chalk, airbrush; it follows the pressure of the stylus.
> • The eraser rubs out everything painted where it passes, in three sizes.
> • Turn an element, flip it as in a mirror; turn a stamp before you put it down.
> • A mixer that mixes colours like paint; your colours stay from one time to the next.
> • Four more fonts for texts, including school handwriting.
> • A slideshow of “My drawings”.
> • Easier to touch: a finger reaches what is very close, “Adjust touch”, a steady line for a shaky hand, a pointer with the keyboard or a gamepad.
> • Color speaks English: it follows the language of the device, or the one chosen in the options.
> • A damaged drawing still opens: Color saves all it can.
> • Saved drawings take less room. Saved with 1.1, they no longer open in earlier versions.

### La fiche en anglais (1.1)

Dans App Store Connect, « Informations sur l'app » → ajouter la langue anglaise ; les champs de la version aussi.

| Champ | En anglais |
|---|---|
| Nom | **Color: Drawing Studio** (« Color » seul était déjà pris en anglais) |
| Sous-titre (30) | Drawing studio for children (avec la catégorie Enfants ; sinon : Drawing studio) |
| Texte promotionnel (170) | Draw, colour, stamp, then watch your drawing make itself again. No ads, no account, no Internet. |
| Mots-clés (100 octets) | drawing,kids,colouring,coloring,paint,brush,stamp,art,crayon,preschool,sketch |

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text in five fonts, the eraser and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • Stamps to put down, turn and colour.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise…
> • A palette of colours, a mixer that mixes them like paint, thicknesses, the eyedropper to take a colour from the drawing.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, write with an on-screen keyboard, and guard the options with a sum. Color speaks French and English.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Notes pour la vérification (en anglais, pour le relecteur d'Apple)

> Color is a drawing app for children, in French only. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> To try it: choose a tool on the left (brush, shapes, stamps, text, eraser, paint bucket), pick a colour at the bottom and draw on the sheet. « Nouveau » (new) offers colouring pages: choose one, then colour its zones with the paint bucket (« Remplir »). « Revoir ton dessin » replays the drawing. « Enregistrer » saves it; « Mes dessins » lists saved drawings. « Imprimer » opens the system's print panel; « Exporter » (full interface) hands a PNG or SVG copy to the system's panel.
>
> The toothed wheel opens the adult's options (interface level, sounds, printing, accessibility). By default they open directly. When the option « Protéger les options par un calcul » is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> The privacy policy is also in the app: « À propos » → « Confidentialité ».

Pour la 1.1, remplacer la première phrase par : « Color is a drawing app for children, in French and English: it follows the language of the device, or the one chosen in the options (the globe at the top of the toothed wheel's window). » Les noms en français entre guillemets restent ceux de l'interface française ; en anglais : « New », « Fill », « Watch your drawing again », « Save », « My drawings », « Print », « Export », « Guard the options with a sum », « About » → « Privacy ».

Et, pour la 1.1 dans la catégorie Enfants, ajouter après le troisième paragraphe : « Color has no link out of the app and no purchase. « Ouvrir » (open), « Sur une image » (draw on a picture) and « Exporter » (export) use the system's file panels, which stay inside the app; saving keeps the drawing in the app's own folder, and printing uses the system's print panel. »

## La version 1.2 (prête à coller)

Version **1.2.0**, build **43**, pour le Mac et pour l'iPhone et l'iPad ; publication automatique dès l'accord d'Apple, comme les précédentes ; copyright « 2026 Alejandro San Martin Lamas ». Les pages `fr-FR`, `en-US` et `en-GB`. Chaque bloc ci-dessous se colle tel quel — `app_store_connect.py preparer --fiche` les lit par leur titre : ne pas changer les titres.

Ce que la 1.2 change dans la fiche : **la pipette, le dégradé et le mélange ne sont plus pour tous** — ils sont dans « Toutes les couleurs, pour les grands », un réglage des adultes, éteint au départ ; **les dessins déjà enregistrés montrent les nouveaux tampons** ; les dix univers, leurs décors et leurs fiches ; « Regarder ».

### Description de la 1.2 (fr-FR)

> Color est un petit atelier de dessin pour les enfants. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> • Le pinceau à cinq pointes, les lignes, les rectangles, les ovales et six autres formes, l’aimant qui redresse une forme dessinée à main levée, le texte, la gomme et le pot de peinture.
> • La magie : des arcs-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Des tampons à poser, à tourner et à colorier.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue…
> • Dix couleurs, et leurs nuances d’un appui long.
> • Dix univers pour habiller l’atelier : le bureau près de la fenêtre, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne, la savane… Le décor bouge doucement, et un double-clic sur une chose dit son nom.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard, et les montre en diaporama.
> • Annuler et rétablir, autant de fois qu’il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques ; l’univers et le mouvement du décor ; et « Toutes les couleurs, pour les grands » : le dégradé, la pipette et le mélange des couleurs. On peut aussi couper les sons ou l’impression, dessiner sans tenir le bouton, régler le toucher, calmer le trait d’une main qui tremble, déplacer un pointeur au clavier ou à la manette, écrire avec un clavier à l’écran, et protéger les options par un calcul. Color parle français et anglais.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d’achat, pas d’Internet : tout reste sur l’appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la 1.2 (fr-FR)

> Color 1.2 : un atelier tout neuf, et dix univers.
> • La feuille est trois fois plus grande. Les outils et les couleurs sont sur une ligne en bas ; « Mon dessin » et « Univers » en haut. Sur un téléphone, deux rails et un tiroir.
> • Dix couleurs sur la ligne, et leurs nuances d’un appui long. Le dégradé, la pipette et le mélange sont devenus un réglage des adultes : « Toutes les couleurs, pour les grands », dans les options.
> • Dix univers, à choisir par le bouton « Univers » : Classique, le bureau près de la fenêtre, Papier et crayons, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne et la savane. Chacun habille l’atelier de ses couleurs, d’un décor autour de la feuille sur un ordinateur, et souvent d’un chapeau pour le personnage.
> • Le décor bouge doucement ; un adulte choisit combien, ou l’arrête. Au bureau près de la fenêtre, la lumière suit l’heure, et la lampe s’allume le soir.
> • Clique deux fois sur une chose du décor, ou garde le doigt dessus : son nom s’affiche, avec une petite phrase. Cent neuf fiches, vérifiées, en français et en anglais.
> • « Regarder » : chaque décor sur tout l’écran, qui bouge ; touche une chose pour savoir son nom.
> • « La pointe » : une petite pointe de couleur montre où l’outil agit ; au doigt, le pot de peinture montre ce qu’il va remplir avant que tu lèves le doigt.
> • Les 24 tampons ont été redessinés ; les dessins déjà enregistrés montrent les nouveaux.
> • De petites récompenses : des confettis quand tu enregistres, une éclaboussure de peinture, des étincelles derrière la magie. Elles se taisent quand le mouvement est arrêté, ou quand l’appareil demande moins d’animations.
> • Toute l’interface est écrite en Atkinson Hyperlegible, une écriture faite pour être lue facilement ; l’aide est refaite pour le nouvel atelier.

### Texte promotionnel de la 1.2 (fr-FR)

> Dessine, colorie et tamponne dans dix univers, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet.

### Description de la 1.2 (en)

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text, the eraser and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • Stamps to put down, turn and colour.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise…
> • Ten colours, and their shades with a long press.
> • Ten worlds to dress the studio: the desk by the window, under the sea, space, the forest, the countryside, the city, the mountain, the savanna… The scenery moves gently, and a double click on a thing says its name.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers; the world and the movement of its scenery; and “Every colour, for older children”: the gradient, the eyedropper and the colour mixer. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, write with an on-screen keyboard, and guard the options with a sum. Color speaks French and English.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Nouveautés de la 1.2 (en)

> Color 1.2: a brand-new studio, and ten worlds.
> • The sheet is three times bigger. The tools and the colours are on a line at the bottom; “My drawing” and “Worlds” at the top. On a phone, two rails and a drawer.
> • Ten colours on the line, and their shades with a long press. The gradient, the eyedropper and the mixer are now a setting for adults: “Every colour, for older children”, in the options.
> • Ten worlds, chosen with the “Worlds” button: Classic, the desk by the window, paper and pencils, under the sea, space, the forest, the countryside, the city, the mountain and the savanna. Each one dresses the studio in its colours, with a scenery around the sheet on a computer, and often a hat for the companion.
> • The scenery moves gently; an adult chooses how much, or stops it. At the desk by the window, the light follows the time of day, and the lamp comes on in the evening.
> • Double-click a thing in the scenery, or keep your finger on it: its name appears, with a short sentence. A hundred and nine cards, checked, in French and English.
> • “Watch”: each scenery on the whole screen, moving; touch a thing to learn its name.
> • “The tip”: a small coloured tip shows where the tool acts; with a finger, the paint pot shows what it will fill before you lift your finger.
> • The 24 stamps have been redrawn; drawings already saved show the new ones.
> • Small rewards: confetti when you save, a splash of paint, sparkles behind the magic. They stay quiet when the movement is stopped, or when the device asks for fewer animations.
> • The whole interface is written in Atkinson Hyperlegible, a typeface made to be easy to read; the help is new, for the new studio.

### Texte promotionnel de la 1.2 (en)

> Draw, colour and stamp in ten worlds, then watch your drawing make itself again. No ads, no account, no Internet.

### Notes pour la vérification de la 1.2

En anglais, pour le relecteur d'Apple ; sur la page du Mac, « the device » devient « the Mac ».

> Color is a drawing app for children, in French and English: it follows the language of the device, or the one chosen in the options. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> Version 1.2 has a new interface. The tools and the colours are on a line at the bottom of the screen (on an iPhone, on two rails beside the sheet, the rest in a drawer). “My drawing”, at the top left, opens New, Open, My drawings, On a picture, Export, Print, Help, Options and About. “Worlds”, beside it, dresses the studio in one of ten worlds; on a computer, a scenery surrounds the sheet. On an iPhone or an iPad, a world is watched full screen with “Watch”, under each world in “Choose your world”; “← My drawing” brings the sheet back.
>
> To try it: choose a tool at the bottom (brush, shapes, stamps, text, eraser, paint pot), pick a colour and draw on the sheet. A long press on a colour opens its shades. A double click, or a long press, on a thing of the scenery shows a small card with its name and one or two lines; it has no link. “My drawing” → “New” offers colouring pages: choose one, then colour its zones with the paint pot (“Fill”). The film button at the top replays the drawing (“Watch your drawing again”). “Save” keeps it; “My drawings” lists saved drawings. “Print” opens the system’s print panel.
>
> The options (“My drawing” → “Options”) are for adults: interface level, world and movement of the scenery, sounds, printing, accessibility, and “Every colour, for older children” (the gradient, the eyedropper and the mixer). By default they open directly. When the option “Guard the options with a sum” is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> Color has no link out of the app and no purchase. “Open”, “On a picture” and “Export” use the system’s file panels, which stay inside the app; saving keeps the drawing in the app’s own folder, and printing uses the system’s print panel. The time of the device is read only to light the desk scenery; it is neither kept nor sent.
>
> The privacy policy is also in the app: “My drawing” → “About” → “Privacy”. Interface names above are the English ones; in French: « Mon dessin », « Univers », « Regarder », « Nouveau », « Remplir », « Enregistrer », « Mes dessins », « Imprimer », « Options », « À propos » → « Confidentialité ».

## La version 1.3 (prête à coller)

Version **1.3.0**, build **44**, pour le Mac et pour l'iPhone et l'iPad (iOS et iPadOS 16 au moins) ; publication automatique dès l'accord d'Apple, comme les précédentes ; copyright « 2026 Alejandro San Martin Lamas ». Les pages `fr-FR`, `en-US` et `en-GB`. Comme pour la 1.2, `app_store_connect.py preparer --fiche` lit chaque bloc par son titre : ne pas changer les titres.

Ce que la 1.3 change dans la fiche : **la gomme efface là où elle passe, en trois tailles** ; les outils, le bouton « Mon dessin » et le personnage sont redessinés ; **chaque outil a son vrai son**, qu'on entend tant que la main bouge ; un dessin gommé s'enregistre dans un format que les versions précédentes n'ouvrent pas.

### Description de la 1.3 (fr-FR)

> Color est un petit atelier de dessin pour les enfants. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> • Le pinceau à cinq pointes, les lignes, les rectangles, les ovales et six autres formes, l’aimant qui redresse une forme dessinée à main levée, le texte, la gomme en trois tailles et le pot de peinture.
> • La magie : des arcs-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Des tampons à poser, à tourner et à colorier.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue…
> • Dix couleurs, et leurs nuances d’un appui long.
> • Dix univers pour habiller l’atelier : le bureau près de la fenêtre, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne, la savane… Le décor bouge doucement, et un double-clic sur une chose dit son nom.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard, et les montre en diaporama.
> • Annuler et rétablir, autant de fois qu’il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques ; l’univers et le mouvement du décor ; et « Toutes les couleurs, pour les grands » : le dégradé, la pipette et le mélange des couleurs. On peut aussi couper les sons ou l’impression, dessiner sans tenir le bouton, régler le toucher, calmer le trait d’une main qui tremble, déplacer un pointeur au clavier ou à la manette, écrire avec un clavier à l’écran, et protéger les options par un calcul. Color parle français et anglais.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d’achat, pas d’Internet : tout reste sur l’appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la 1.3 (fr-FR)

> Color 1.3 : une nouvelle gomme, des outils redessinés et de vrais sons.
> • La gomme efface là où elle passe, comme une vraie gomme, en trois tailles : petite, moyenne et grande. Un seul « Annuler » reprend tout un coup de gomme.
> • De nouveaux sons, enregistrés pour de vrai : chaque outil a le sien — le pinceau frotte, le feutre colorie, la craie gratte, la bombe souffle, la gomme frotte — et on l’entend tant que la main bouge, plus fort quand elle va vite. Les briques s’emboîtent, les confettis éclatent, et la machine à écrire tape chaque lettre.
> • Les outils sont redessinés : chacun a sa couleur et son pointeur.
> • Le bouton « Mon dessin » est une carte au cadre doré, avec le personnage de Color.
> • Le personnage est redessiné : sur le logo, sa main tient la commande de son fauteuil avec de vrais doigts ; debout, son fauteuil est plus vrai, avec un appui-tête qui épouse sa tête.
> • Un dessin gommé s’enregistre dans un nouveau format : les versions précédentes de Color ne l’ouvrent pas. Un dessin jamais gommé s’ouvre toujours partout.

### Texte promotionnel de la 1.3 (fr-FR)

> Dessine, colorie et tamponne dans dix univers, gomme juste où tu veux, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet.

### Description de la 1.3 (en)

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text, the eraser in three sizes and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • Stamps to put down, turn and colour.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise…
> • Ten colours, and their shades with a long press.
> • Ten worlds to dress the studio: the desk by the window, under the sea, space, the forest, the countryside, the city, the mountain, the savanna… The scenery moves gently, and a double click on a thing says its name.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers; the world and the movement of its scenery; and “Every colour, for older children”: the gradient, the eyedropper and the colour mixer. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, write with an on-screen keyboard, and guard the options with a sum. Color speaks French and English.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Nouveautés de la 1.3 (en)

> Color 1.3: a new eraser, redrawn tools and real sounds.
> • The eraser rubs out where it passes, like a real eraser, in three sizes: small, medium and large. One “Undo” takes back a whole stroke of the eraser.
> • New sounds, really recorded: each tool has its own — the brush swishes, the felt-tip colours, the chalk scratches, the spray hisses, the eraser rubs — heard as long as the hand moves, louder when it goes fast. The bricks click together, the confetti pop, and the typewriter strikes every letter.
> • The tools have been redrawn: each one has its own colour and its own pointer.
> • The “My drawing” button is a card with a golden frame, showing Color’s companion.
> • The companion has been redrawn: on the logo, his hand holds the joystick of his wheelchair with real fingers; standing, his wheelchair looks more real, with a headrest shaped to his head.
> • A drawing that has been erased is saved in a new format: earlier versions of Color cannot open it. A drawing never erased still opens everywhere.

### Texte promotionnel de la 1.3 (en)

> Draw, colour and stamp in ten worlds, rub out just where you want, then watch your drawing make itself again. No ads, no account, no Internet.

### Notes pour la vérification de la 1.3

En anglais, pour le relecteur d'Apple ; sur la page du Mac, « the device » devient « the Mac ».

> Color is a drawing app for children, in French and English: it follows the language of the device, or the one chosen in the options. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> Version 1.3 brings a new eraser, which rubs out only where it passes, in three sizes (the size button beside the tools), redrawn tools, and new recorded sounds for every tool, heard while the hand moves (they can be turned off in the options). The tools and the colours are on a line at the bottom of the screen (on an iPhone, on two rails beside the sheet, the rest in a drawer). “My drawing”, the golden card at the top left, opens New, Open, My drawings, On a picture, Export, Print, Help, Options and About. “Worlds”, beside it, dresses the studio in one of ten worlds; on a computer, a scenery surrounds the sheet. On an iPhone or an iPad, a world is watched full screen with “Watch”, under each world in “Choose your world”; “← My drawing” brings the sheet back.
>
> To try it: choose a tool at the bottom (brush, shapes, stamps, text, eraser, paint pot), pick a colour and draw on the sheet. A long press on a colour opens its shades. A double click, or a long press, on a thing of the scenery shows a small card with its name and one or two lines; it has no link. “My drawing” → “New” offers colouring pages: choose one, then colour its zones with the paint pot (“Fill”). The film button at the top replays the drawing (“Watch your drawing again”). “Save” keeps it; “My drawings” lists saved drawings. “Print” opens the system’s print panel.
>
> The options (“My drawing” → “Options”) are for adults: interface level, world and movement of the scenery, sounds, printing, accessibility, and “Every colour, for older children” (the gradient, the eyedropper and the mixer). By default they open directly. When the option “Guard the options with a sum” is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> Color has no link out of the app and no purchase. “Open”, “On a picture” and “Export” use the system’s file panels, which stay inside the app; saving keeps the drawing in the app’s own folder, and printing uses the system’s print panel. The time of the device is read only to light the desk scenery; it is neither kept nor sent.
>
> The privacy policy is also in the app: “My drawing” → “About” → “Privacy”. Interface names above are the English ones; in French: « Mon dessin », « Univers », « Regarder », « Nouveau », « Remplir », « Enregistrer », « Mes dessins », « Imprimer », « Options », « À propos » → « Confidentialité ».

## La version 1.4 (prête à coller)

Version **1.4.0**, build **45**, pour le Mac et pour l'iPhone et l'iPad (iOS et iPadOS 16 au moins) ; publication automatique dès l'accord d'Apple, comme les précédentes ; copyright « 2026 Alejandro San Martin Lamas ». Les pages `fr-FR`, `en-US` et `en-GB`. `app_store_connect.py preparer --fiche` lit chaque bloc par son titre : ne pas changer les titres.

Ce que la 1.4 change dans la fiche : **les nouveautés seulement** — Color plus rapide, plus légère et plus douce pour la batterie (la revue des performances de décembre 2026). La description et le texte promotionnel sont ceux de la 1.3, toujours vrais ; les captures de la 1.3 restent (rien de ce qu'elles montrent n'a changé).

### Description de la 1.4 (fr-FR)

> Color est un petit atelier de dessin pour les enfants. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> • Le pinceau à cinq pointes, les lignes, les rectangles, les ovales et six autres formes, l’aimant qui redresse une forme dessinée à main levée, le texte, la gomme en trois tailles et le pot de peinture.
> • La magie : des arcs-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Des tampons à poser, à tourner et à colorier.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue…
> • Dix couleurs, et leurs nuances d’un appui long.
> • Dix univers pour habiller l’atelier : le bureau près de la fenêtre, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne, la savane… Le décor bouge doucement, et un double-clic sur une chose dit son nom.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard, et les montre en diaporama.
> • Annuler et rétablir, autant de fois qu’il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques ; l’univers et le mouvement du décor ; et « Toutes les couleurs, pour les grands » : le dégradé, la pipette et le mélange des couleurs. On peut aussi couper les sons ou l’impression, dessiner sans tenir le bouton, régler le toucher, calmer le trait d’une main qui tremble, déplacer un pointeur au clavier ou à la manette, écrire avec un clavier à l’écran, et protéger les options par un calcul. Color parle français et anglais.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d’achat, pas d’Internet : tout reste sur l’appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la 1.4 (fr-FR)

> Color 1.4 : plus rapide, plus légère, et plus douce pour la batterie.
> • Le pot de peinture remplit sa zone tout de suite, même sur un grand dessin, et l’atelier ne se fige plus pendant qu’il cherche.
> • La gomme, « Annuler » et les changements de couleur restent vifs : seule la partie du dessin qui change est redessinée.
> • La craie, la bombe et l’arc-en-ciel suivent la main sans ralentir, même pour un très long trait, et gardent la même allure pendant qu’on dessine et une fois le trait posé.
> • Le décor bouge toujours doucement, mais il n’est redessiné que quand il bouge vraiment. Sur un ordinateur, celui qui entoure la feuille s’arrête quand personne n’y touche pendant deux minutes, et repart au premier geste ; il s’arrête aussi quand l’appareil économise l’énergie, et « Regarder » ralentit alors. Moins de chaleur, moins de ventilateur, plus de batterie.
> • Color démarre un peu plus vite et prend environ un mégaoctet de moins : ses sons sont rangés en deux fois moins de place, sans rien perdre.

### Texte promotionnel de la 1.4 (fr-FR)

> Dessine, colorie et tamponne dans dix univers, gomme juste où tu veux, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet.

### Description de la 1.4 (en)

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text, the eraser in three sizes and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • Stamps to put down, turn and colour.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise…
> • Ten colours, and their shades with a long press.
> • Ten worlds to dress the studio: the desk by the window, under the sea, space, the forest, the countryside, the city, the mountain, the savanna… The scenery moves gently, and a double click on a thing says its name.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers; the world and the movement of its scenery; and “Every colour, for older children”: the gradient, the eyedropper and the colour mixer. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, write with an on-screen keyboard, and guard the options with a sum. Color speaks French and English.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Nouveautés de la 1.4 (en)

> Color 1.4: faster, lighter, and kinder to the battery.
> • The paint pot fills its area at once, even on a big drawing, and the studio no longer freezes while it looks.
> • The eraser, “Undo” and colour changes stay quick: only the part of the drawing that changes is drawn again.
> • The chalk, the spray and the rainbow keep up with the hand, even for a very long line, and look the same while drawing as once the line is down.
> • The scenery still moves gently, but it is drawn again only when it really moves. On a computer, the scenery around the sheet stops when nobody touches anything for two minutes, and goes on at the first gesture; it also stops while the device saves energy, and “Watch” then slows down. Less heat, less fan noise, more battery.
> • Color starts a little faster and takes about one megabyte less: its sounds are stored in half the space, without losing anything.

### Texte promotionnel de la 1.4 (en)

> Draw, colour and stamp in ten worlds, rub out just where you want, then watch your drawing make itself again. No ads, no account, no Internet.

### Notes pour la vérification de la 1.4

En anglais, pour le relecteur d'Apple ; sur la page du Mac, « nothing leaves the device » devient « nothing leaves the Mac ».

> Color is a drawing app for children, in French and English: it follows the language of the device, or the one chosen in the options. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> Version 1.4 makes Color faster and lighter, with nothing new to learn: the paint pot fills at once, the eraser and Undo draw again only what changes, long chalk and spray lines no longer slow down, and the scenery is drawn again only when it moves. On a computer, the scenery around the sheet stops after two minutes without a gesture and goes on at the next one; it also stops while the device saves energy (Low Power Mode), and “Watch” then slows down. The eraser rubs out only where it passes, in three sizes (the size button beside the tools), and every tool has a recorded sound, heard while the hand moves (sounds can be turned off in the options). The tools and the colours are on a line at the bottom of the screen (on an iPhone, on two rails beside the sheet, the rest in a drawer). “My drawing”, the golden card at the top left, opens New, Open, My drawings, On a picture, Export, Print, Help, Options and About. “Worlds”, beside it, dresses the studio in one of ten worlds; on a computer, a scenery surrounds the sheet. On an iPhone or an iPad, a world is watched full screen with “Watch”, under each world in “Choose your world”; “← My drawing” brings the sheet back.
>
> To try it: choose a tool at the bottom (brush, shapes, stamps, text, eraser, paint pot), pick a colour and draw on the sheet. A long press on a colour opens its shades. A double click, or a long press, on a thing of the scenery shows a small card with its name and one or two lines; it has no link. “My drawing” → “New” offers colouring pages: choose one, then colour its zones with the paint pot (“Fill”). The film button at the top replays the drawing (“Watch your drawing again”). “Save” keeps it; “My drawings” lists saved drawings. “Print” opens the system’s print panel.
>
> The options (“My drawing” → “Options”) are for adults: interface level, world and movement of the scenery, sounds, printing, accessibility, and “Every colour, for older children” (the gradient, the eyedropper and the mixer). By default they open directly. When the option “Guard the options with a sum” is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> Color has no link out of the app and no purchase. “Open”, “On a picture” and “Export” use the system’s file panels, which stay inside the app; saving keeps the drawing in the app’s own folder, and printing uses the system’s print panel. The time of the device is read only to light the desk scenery; it is neither kept nor sent.
>
> The privacy policy is also in the app: “My drawing” → “About” → “Privacy”. Interface names above are the English ones; in French: « Mon dessin », « Univers », « Regarder », « Nouveau », « Remplir », « Enregistrer », « Mes dessins », « Imprimer », « Options », « À propos » → « Confidentialité ».

## La version 1.4.1 (prête à coller)

Version **1.4.1**, build **46**, pour le Mac et pour l'iPhone et l'iPad (iOS et iPadOS 16 au moins) ; publication automatique dès l'accord d'Apple, comme les précédentes ; copyright « 2026 Alejandro San Martin Lamas ». Les pages `fr-FR`, `en-US` et `en-GB`. `app_store_connect.py preparer --fiche` lit chaque bloc par son titre : ne pas changer les titres.

Ce que la 1.4.1 change dans la fiche : **les nouveautés et les notes pour la vérification seulement**. La description et le texte promotionnel sont ceux de la 1.4 ; les captures de la 1.3 restent (rien de ce qu'elles montrent n'a changé).

### Description de la 1.4.1 (fr-FR)

> Color est un petit atelier de dessin pour les enfants. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> • Le pinceau à cinq pointes, les lignes, les rectangles, les ovales et six autres formes, l’aimant qui redresse une forme dessinée à main levée, le texte, la gomme en trois tailles et le pot de peinture.
> • La magie : des arcs-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Des tampons à poser, à tourner et à colorier.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue…
> • Dix couleurs, et leurs nuances d’un appui long.
> • Dix univers pour habiller l’atelier : le bureau près de la fenêtre, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne, la savane… Le décor bouge doucement, et un double-clic sur une chose dit son nom.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard, et les montre en diaporama.
> • Annuler et rétablir, autant de fois qu’il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques ; l’univers et le mouvement du décor ; et « Toutes les couleurs, pour les grands » : le dégradé, la pipette et le mélange des couleurs. On peut aussi couper les sons ou l’impression, dessiner sans tenir le bouton, régler le toucher, calmer le trait d’une main qui tremble, déplacer un pointeur au clavier ou à la manette, écrire avec un clavier à l’écran, et protéger les options par un calcul. Color parle français et anglais.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d’achat, pas d’Internet : tout reste sur l’appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la 1.4.1 (fr-FR)

> Color 1.4.1 : aucun dessin perdu.
> • Sur l’iPhone et l’iPad, « Mes dessins » montre maintenant tous les dessins enregistrés, et plus seulement les vingt-quatre derniers. Ceux qui n’y étaient plus y reviennent tout seuls.
> • Après une mise à jour de Color, un dessin repris dans « Mes dessins » s’enregistre à sa place, sans copie de plus.
> • Un dessin que l’on retire de la galerie n’est plus perdu : il attend dans « Dessins retirés », et revient d’un geste.
> • Les dessins de l’iPhone et de l’iPad se trouvent aussi dans l’app Fichiers, dans le dossier Color : un adulte peut les garder ailleurs, ou les passer sur un Mac.
> • Partout, si la copie de secours d’un dessin est abîmée, Color propose ce qui peut encore être lu, puis protège de nouveau les dessins suivants.

### Texte promotionnel de la 1.4.1 (fr-FR)

> Dessine, colorie et tamponne dans dix univers, gomme juste où tu veux, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet.

### Description de la 1.4.1 (en)

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text, the eraser in three sizes and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • Stamps to put down, turn and colour.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise…
> • Ten colours, and their shades with a long press.
> • Ten worlds to dress the studio: the desk by the window, under the sea, space, the forest, the countryside, the city, the mountain, the savanna… The scenery moves gently, and a double click on a thing says its name.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers; the world and the movement of its scenery; and “Every colour, for older children”: the gradient, the eyedropper and the colour mixer. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, write with an on-screen keyboard, and guard the options with a sum. Color speaks French and English.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Nouveautés de la 1.4.1 (en)

> Color 1.4.1: no drawing lost.
> • On iPhone and iPad, “My drawings” now shows every saved drawing, no longer only the last twenty-four. Those that had gone from it come back by themselves.
> • After an update of Color, a drawing taken up again from “My drawings” is saved in its place, without an extra copy.
> • A drawing removed from the gallery is no longer lost: it waits in “Removed drawings”, and comes back with one tap.
> • The drawings of the iPhone and iPad can also be found in the Files app, in the Color folder: a grown-up can keep them elsewhere, or move them to a Mac.
> • Everywhere, if the recovery copy of a drawing is damaged, Color offers what can still be read, then protects the next drawings again.

### Texte promotionnel de la 1.4.1 (en)

> Draw, colour and stamp in ten worlds, rub out just where you want, then watch your drawing make itself again. No ads, no account, no Internet.

### Notes pour la vérification de la 1.4.1

En anglais, pour le relecteur d'Apple ; sur la page du Mac, « nothing leaves the device » devient « nothing leaves the Mac ».

> Color is a drawing app for children, in French and English: it follows the language of the device, or the one chosen in the options. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> Version 1.4.1 makes sure that no saved drawing is lost, with nothing else new. On an iPhone or an iPad, “My drawings” now lists every drawing saved in the app (it kept the last twenty-four before), a drawing saved before an update of the app opens and saves in its place, and a drawing taken out with “Remove” waits in “Removed drawings”, from where it can be put back. The folder of the drawings is also shown in the system’s Files app (On My iPhone or iPad → Color → Dessins), so that a parent can copy a drawing elsewhere; the app itself has no link to it. On every device, a damaged recovery copy no longer stops the recovery of the next drawings. The eraser rubs out only where it passes, in three sizes (the size button beside the tools), and every tool has a recorded sound, heard while the hand moves (sounds can be turned off in the options). The tools and the colours are on a line at the bottom of the screen (on an iPhone, on two rails beside the sheet, the rest in a drawer). “My drawing”, the golden card at the top left, opens New, Open, My drawings, On a picture, Export, Print, Help, Options and About. “Worlds”, beside it, dresses the studio in one of ten worlds; on a computer, a scenery surrounds the sheet. On an iPhone or an iPad, a world is watched full screen with “Watch”, under each world in “Choose your world”; “← My drawing” brings the sheet back.
>
> To try it: choose a tool at the bottom (brush, shapes, stamps, text, eraser, paint pot), pick a colour and draw on the sheet. A long press on a colour opens its shades. A double click, or a long press, on a thing of the scenery shows a small card with its name and one or two lines; it has no link. “My drawing” → “New” offers colouring pages: choose one, then colour its zones with the paint pot (“Fill”). The film button at the top replays the drawing (“Watch your drawing again”). “Save” keeps it; “My drawings” lists saved drawings. “Print” opens the system’s print panel.
>
> The options (“My drawing” → “Options”) are for adults: interface level, world and movement of the scenery, sounds, printing, accessibility, and “Every colour, for older children” (the gradient, the eyedropper and the mixer). By default they open directly. When the option “Guard the options with a sum” is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> Color has no link out of the app and no purchase. “Open”, “On a picture” and “Export” use the system’s file panels, which stay inside the app; saving keeps the drawing in the app’s own folder, and printing uses the system’s print panel. The time of the device is read only to light the desk scenery; it is neither kept nor sent.
>
> The privacy policy is also in the app: “My drawing” → “About” → “Privacy”. Interface names above are the English ones; in French: « Mon dessin », « Univers », « Regarder », « Nouveau », « Remplir », « Enregistrer », « Mes dessins », « Imprimer », « Options », « À propos » → « Confidentialité ».

### Nouveautés de la 1.4.1 pour le Microsoft Store

Sur un ordinateur, l'enfant choisit où ranger ses dessins : ce qui touche l'iPhone et l'iPad n'y a pas de sens. En `fr-FR` :

> Color 1.4.1 : aucun dessin perdu.
> • Si la copie de secours d’un dessin est abîmée, Color propose ce qui peut encore être lu, puis protège de nouveau les dessins suivants.
> • Un dessin dont le fichier a été coupé s’ouvre quand même : Color rend les calques qu’il contient encore.

En `en-GB` :

> Color 1.4.1: no drawing lost.
> • If the recovery copy of a drawing is damaged, Color offers what can still be read, then protects the next drawings again.
> • A drawing whose file was cut short still opens: Color gives back the layers it still holds.

## La version 1.5 (prête à coller)

Version **1.5.0**, build **47**, pour le Mac et pour l'iPhone et l'iPad (iOS et iPadOS 16 au moins) ; publication automatique dès l'accord d'Apple, comme les précédentes ; copyright « 2026 Alejandro San Martin Lamas ». Les pages `fr-FR`, `en-US` et `en-GB`. `app_store_connect.py preparer --fiche` lit chaque bloc par son titre : ne pas changer les titres.

Ce que la 1.5.0 change dans la fiche : **la description, les nouveautés, les notes pour la vérification et les captures**. Le texte promotionnel reste celui de la 1.4.

### Description de la 1.5 (fr-FR)

> Color est un petit atelier de dessin pour les enfants. Tout y est grand, simple et bien rangé, pour dessiner sans avoir besoin de lire.
>
> • Le pinceau à cinq pointes, les lignes, les rectangles, les ovales et six autres formes, l’aimant qui redresse une forme dessinée à main levée, le texte, la gomme en trois tailles et le pot de peinture.
> • La magie : des arcs-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
> • Cent vingt-trois tampons à poser, à tourner et à colorier, et « Mes tampons », ceux que l’enfant fait avec ses dessins.
> • Douze pages à colorier, dessinées pour Color : le bateau, le chat, le dinosaure, la tortue… et « Mon coloriage », qui en fait une avec son propre dessin.
> • Des papiers à carreaux, à lignes, à points, de musique, kraft ou noir.
> • Dix couleurs, et leurs nuances d’un appui long.
> • Dix univers pour habiller l’atelier : le bureau près de la fenêtre, sous la mer, l’espace, la forêt, la campagne, la ville, la montagne, la savane… Le décor bouge doucement, et un double-clic sur une chose dit son nom.
> • « Revoir ton dessin » : le film de ton dessin qui se refait tout seul, trait après trait.
> • « Emporter le film » en fait une vidéo à garder.
> • « Gribouille », dès 2 ans : toute la surface dessine.
> • « Mes dessins » garde chaque dessin enregistré, pour le reprendre plus tard, et les montre en diaporama.
> • Annuler et rétablir, autant de fois qu’il faut.
> • Imprimer, et exporter ton dessin en image.
>
> Pour les adultes, les options règlent ce que Color montre : une interface très simplifiée pour les tout-petits, une interface moyenne, ou tout Color avec les calques ; l’univers et le mouvement du décor ; et « Toutes les couleurs, pour les grands » : le dégradé, la pipette et le mélange des couleurs. On peut aussi couper les sons ou l’impression, dessiner sans tenir le bouton, régler le toucher, calmer le trait d’une main qui tremble, déplacer un pointeur au clavier ou à la manette, cliquer en s’arrêtant, se servir d’un ou deux contacteurs, faire lire les boutons par la voix de l’appareil, écrire avec un clavier à l’écran, et protéger les options par un calcul. L’interface est en treize langues.
>
> Color ne collecte aucune donnée. Pas de publicité, pas de compte, pas d’achat, pas d’Internet : tout reste sur l’appareil.
>
> Color est un logiciel libre, sous licence MIT, créé par Alejandro San Martin Lamas.

### Nouveautés de la 1.5 (fr-FR)

> Color 1.5 : la plus grande mise à jour depuis le début.
> • Tous les dessins refaits d’après la réalité : les animaux, les planètes, les plantes, les monuments. 123 tampons au lieu de 24.
> • « Mes tampons » et « Mon coloriage » : ton dessin devient un tampon, ou une page à colorier.
> • « Emporter le film » : la vidéo de ton dessin qui se refait tout seul.
> • « Gribouille », dès 2 ans : toute la surface dessine.
> • Des papiers à carreaux, à lignes, de musique, kraft ou noir ; des motifs dans le pot ; la rosace et le tourbillon.
> • « Mes dessins » : un cœur, un nom, les mois, et tout exporter en une fois.
> • Pour toutes les mains : cliquer en s’arrêtant, un ou deux contacteurs. « Color parle » lit les boutons avec la voix de l’appareil.
> • Les photos HEIC s’ouvrent, et un dessin s’ouvre depuis le Finder ou l’app Fichiers.
> • Treize langues.
> • L’atelier est prêt plus vite, et la gomme va plus vite sur les grands dessins.

### Texte promotionnel de la 1.5 (fr-FR)

> Dessine, colorie et tamponne dans dix univers, gomme juste où tu veux, puis regarde ton dessin se refaire tout seul. Sans publicité, sans compte, sans Internet.

### Description de la 1.5 (en)

> Color is a little drawing studio for children. Everything in it is big, simple and tidy, so they can draw without needing to read.
>
> • The brush with five tips, lines, rectangles, ovals and six more shapes, the magnet that straightens a freehand shape, text, the eraser in three sizes and the paint pot.
> • Magic: rainbows, grass, bricks, confetti, and a mirror that draws twice.
> • One hundred and twenty-three stamps to put down, turn and colour, and “My stamps”, the ones children make from their drawings.
> • Twelve colouring pages, drawn for Color: the boat, the cat, the dinosaur, the tortoise… and “To colour in”, which makes one from their own drawing.
> • Squared, lined, dotted, music, kraft or black paper.
> • Ten colours, and their shades with a long press.
> • Ten worlds to dress the studio: the desk by the window, under the sea, space, the forest, the countryside, the city, the mountain, the savanna… The scenery moves gently, and a double click on a thing says its name.
> • “Watch your drawing again”: the film of your drawing making itself again, line after line.
> • “Take the film with you” turns it into a video to keep.
> • “Scribble”, from the age of 2: the whole surface draws.
> • “My drawings” keeps every saved drawing, to go on with it later, and shows them as a slideshow.
> • Undo and redo, as many times as needed.
> • Print, and export your drawing as a picture.
>
> For grown-ups, the options set what Color shows: a very simple interface for the youngest, a medium one, or all of Color with layers; the world and the movement of its scenery; and “Every colour, for older children”: the gradient, the eyedropper and the colour mixer. You can also turn off sounds or printing, draw without holding the button, adjust touch, steady a shaky hand, move a pointer with the keyboard or a gamepad, click by resting, use one or two switches, have the buttons read by the device’s voice, write with an on-screen keyboard, and guard the options with a sum. The interface comes in thirteen languages.
>
> Color collects no data. No ads, no account, no purchases, no Internet: everything stays on the device.
>
> Color is free software, under the MIT licence, created by Alejandro San Martin Lamas.

### Nouveautés de la 1.5 (en)

> Color 1.5: the biggest update since the beginning.
> • Every picture redrawn from real life: animals, planets, plants, monuments. 123 stamps instead of 24.
> • “My stamps” and “To colour in”: your drawing becomes a stamp, or a page to colour.
> • “Take the film with you”: the video of your drawing making itself again.
> • “Scribble”, from the age of 2: the whole surface draws.
> • Squared, lined, music, kraft or black paper; patterns in the paint pot; the rosette and the swirl.
> • “My drawings”: a heart, a name, the months, and exporting everything at once.
> • For every hand: click by resting, one or two switches. “Color speaks” reads the buttons with the device’s voice.
> • HEIC photos open, and a drawing opens from the Finder or the Files app.
> • Thirteen languages.
> • The studio is ready sooner, and the eraser is faster on large drawings.

### Texte promotionnel de la 1.5 (en)

> Draw, colour and stamp in ten worlds, rub out just where you want, then watch your drawing make itself again. No ads, no account, no Internet.

### Notes pour la vérification de la 1.5

En anglais, pour le relecteur d'Apple ; sur la page du Mac, « nothing leaves the device » devient « nothing leaves the Mac ».

> Color is a drawing app for children, in thirteen languages: it follows the language of the device, or the one chosen in the options. It has no account, no in-app purchase, no advertising, no analytics and no network access: nothing leaves the device.
>
> Version 1.5.0 adds: 123 redrawn stamps and “My stamps” (a drawing kept as a stamp), “To colour in”, new papers and fill patterns, “Scribble, from the age of 2” (in the options) for the youngest, where the whole screen draws until a finger is held on the padlock, “Take the film with you” (a video of the drawing, made on the device and handed to the system’s save panel), favourites, names and “Export all” in “My drawings”, thirteen languages, and for accessibility: click by resting, one or two switches, and “Color speaks”, which reads the buttons with the system’s voice, on the device. “On a picture” can also use the system’s photo picker: Color sees only the photo that is chosen, and asks for no permission. At the bottom of the options a grown-up can read, copy or erase a short list of unexpected errors; it stays on the device and is never sent. The eraser rubs out only where it passes, in three sizes (the size button beside the tools), and every tool has a recorded sound, heard while the hand moves (sounds can be turned off in the options). The tools and the colours are on a line at the bottom of the screen (on an iPhone, on two rails beside the sheet, the rest in a drawer). “My drawing”, the golden card at the top left, opens New, Open, My drawings, On a picture, Export, Print, Help, Options and About. “Worlds”, beside it, dresses the studio in one of ten worlds; on a computer, a scenery surrounds the sheet. On an iPhone or an iPad, a world is watched full screen with “Watch”, under each world in “Choose your world”; “← My drawing” brings the sheet back.
>
> To try it: choose a tool at the bottom (brush, shapes, stamps, text, eraser, paint pot), pick a colour and draw on the sheet. A long press on a colour opens its shades. A double click, or a long press, on a thing of the scenery shows a small card with its name and one or two lines; it has no link. “My drawing” → “New” offers colouring pages: choose one, then colour its zones with the paint pot (“Fill”). The film button at the top replays the drawing (“Watch your drawing again”). “Save” keeps it; “My drawings” lists saved drawings. “Print” opens the system’s print panel.
>
> The options (“My drawing” → “Options”) are for adults: interface level, world and movement of the scenery, sounds, printing, accessibility, and “Every colour, for older children” (the gradient, the eyedropper and the mixer). By default they open directly. When the option “Guard the options with a sum” is on, a multiplication of the tables from 6 to 9 is asked first: the answer is the product of the two numbers shown.
>
> Color has no link out of the app and no purchase. “Open”, “On a picture” and “Export” use the system’s file panels, which stay inside the app; saving keeps the drawing in the app’s own folder, and printing uses the system’s print panel. The time of the device is read only to light the desk scenery; it is neither kept nor sent.
>
> The privacy policy is also in the app: “My drawing” → “About” → “Privacy”. Interface names above are the English ones; in French: « Mon dessin », « Univers », « Regarder », « Nouveau », « Remplir », « Enregistrer », « Mes dessins », « Imprimer », « Options », « À propos » → « Confidentialité ».

### Nouveautés de la 1.5 pour le Microsoft Store

En `fr-FR` :

> Color 1.5 : la plus grande mise à jour depuis le début.
> • Tous les dessins refaits d’après la réalité : les animaux, les planètes, les plantes, les monuments. 123 tampons au lieu de 24.
> • « Mes tampons » et « Mon coloriage » : ton dessin devient un tampon, ou une page à colorier.
> • « Emporter le film » : ton dessin qui se refait tout seul, en image animée.
> • « Gribouille », dès 2 ans : toute la surface dessine.
> • Des papiers à carreaux, à lignes, de musique, kraft ou noir ; des motifs dans le pot ; la rosace et le tourbillon.
> • « Mes dessins » : un cœur, un nom, les mois, et tout exporter en une fois.
> • Pour toutes les mains : cliquer en s’arrêtant, un ou deux contacteurs. « Color parle » lit les boutons avec la voix de l’ordinateur.
> • Un double-clic sur un dessin l’ouvre dans Color.
> • Treize langues.
> • L’atelier s’ouvre plus vite, et la gomme va plus vite sur les grands dessins.

En `en-GB` :

> Color 1.5: the biggest update since the beginning.
> • Every picture redrawn from real life: animals, planets, plants, monuments. 123 stamps instead of 24.
> • “My stamps” and “To colour in”: your drawing becomes a stamp, or a page to colour.
> • “Take the film with you”: your drawing making itself again, as an animated picture.
> • “Scribble”, from the age of 2: the whole surface draws.
> • Squared, lined, music, kraft or black paper; patterns in the paint pot; the rosette and the swirl.
> • “My drawings”: a heart, a name, the months, and exporting everything at once.
> • For every hand: click by resting, one or two switches. “Color speaks” reads the buttons with the computer’s voice.
> • A double click on a drawing opens it in Color.
> • Thirteen languages.
> • The studio opens sooner, and the eraser is faster on large drawings.

## Les captures d'écran

**Celles de la 1.5** (26 décembre 2026 ; elles remplacent celles de la 1.3, du 9 décembre, avec tous les dessins refaits d'après la réalité), faites par Color elle-même, avec son cœur et ses polices, aux tailles qu'App Store Connect exige (`prototypes/flutter-rust/test/store_pictures_test.dart`), puis converties **sans canal alpha**. En français dans `docs/publication/captures/`, en anglais dans `docs/publication/captures/en/` ; en ligne sous [alejandrosml.github.io/Color/captures/](https://alejandrosml.github.io/Color/captures/iphone-01-dessin.png).

| Appareil | Taille | Captures |
|---|---|---|
| iPhone (Dynamic Island, taille moyenne) | 2556 × 1179 | `iphone-01-dessin` … `iphone-05-tout-petits` |
| iPad 13 pouces | 2752 × 2064 | `ipad-01-dessin` … `ipad-05-tout-petits` |
| Mac | 2880 × 1800 (16:10) | `mac-01-dessin` … `mac-05-tout-petits` |

Dans l'ordre : « Mon jardin », un dessin avec des tampons et un titre, dans l'atelier des galets (sur le Mac, le décor du bureau autour de la feuille) ; **la savane regardée en plein écran, la fiche de la girafe ouverte** (« Regarder ») ; le film du dessin, « Revoir ton dessin » ; une page à colorier, le dinosaure, coloriée au pot ; l'interface très simplifiée des tout-petits, avec un arc-en-ciel au pinceau. Sur l'iPhone, les rails ; sur l'iPad, la ligne des galets ; sur le Mac, la fenêtre.

**Pour les charger** : `scripts/macos/app_store_connect.py captures --plateforme IOS --version 1.3.0 --dossier docs/publication/captures --langue fr-FR` (puis `--dossier …/captures/en` pour `en-US` et `en-GB`, et `--plateforme MAC_OS` pour le Mac) ; `--essai` dit ce qui serait fait. Une version déjà envoyée à la vérification ne prend plus d'images : `retirer --plateforme … --version … --accord-du-proprietaire` la reprend tant qu'Apple ne l'a pas commencée, puis `envoyer` la renvoie. Si Apple refusait le chargement par la clé, la Bibliothèque de ressources d'App Store Connect reste le chemin de la 1.0 : sur la page de la version iOS, la section des captures est derrière le menu « En‑tête et résultats de recherche » → « **Aperçus d'app et captures d'écran** » → « **Parcourir les ressources** » ; les images y arrivent par `docs/captures/relais.html` (GitHub Pages).

Pour les refaire, dans `prototypes/flutter-rust` :

```
COLOR_STORE_DIR=/un/dossier flutter test test/store_pictures_test.dart
COLOR_STORE_DIR=/un/dossier/en COLOR_STORE_LANGUAGE=en flutter test test/store_pictures_test.dart
```

puis les convertir sans alpha (Pillow : les poser sur un fond blanc, en RGB).

## Sources

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Captures d'écran](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [Catégories](https://developer.apple.com/app-store/categories/)
- [Statut de professionnel (DSA)](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements)
