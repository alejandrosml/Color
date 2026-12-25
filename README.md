# Color

![Le logo de Color : un enfant dans son fauteuil roulant électrique lève son crayon.](docs/icone-app-store-1024.png)

**Color** est un petit atelier de dessin vectoriel pour les enfants, inspiré de Tux Paint mais écrit entièrement de zéro. Il fonctionne sur Mac, iPhone et iPad (App Store) et sur Windows (Microsoft Store). La version Linux est expérimentale. Sans publicité, sans compte, sans Internet : Color ne collecte aucune donnée ([confidentialité](docs/confidentialite.html)).

Créé par **Alejandro San Martin Lamas** ([github.com/alejandrosml](https://github.com/alejandrosml)). Logiciel libre sous [licence MIT](LICENSE) : chacun peut l’utiliser, le copier, le modifier et le redistribuer, en gardant la mention de son auteur.

## Color pour Windows

**Dans le Microsoft Store**, signée par Microsoft : [Color Atelier de Dessin](https://apps.microsoft.com/detail/9NR2ST3K3N59). Elle s’installe d’un clic et se met à jour toute seule, sur Windows 10 et 11 (x64) et Windows 11 sur ARM.

Il existe aussi une version à dézipper, sans installation, sur [la page des versions](https://github.com/alejandrosml/Color/releases). **Celle-là n’est pas signée.** Au premier lancement, Windows peut afficher « Windows a protégé votre ordinateur », comme pour tout programme qu’il ne connaît pas encore : « Informations complémentaires », puis « Exécuter quand même ». Les empreintes SHA-256 des fichiers sont écrites sur la page de chaque version.

Les deux sont construites et essayées automatiquement sur de vrais Windows, les machines de GitHub. Pas encore essayé : le stylet et l’écran tactile, les sons, les affichages agrandis à 150 et 200 %, une vraie imprimante.

## Ce qu’il sait faire

- Le pinceau à cinq pointes (rond, feutre, plume, craie, aérographe), qui suit la pression du stylet ; la ligne ; les formes — rectangle, ovale, triangle, étoile, cœur, losange, hexagone, flèche — et l’aimant, qui redresse une forme dessinée à main levée.
- La magie : un arc-en-ciel, de l’herbe, des briques, des confettis, et un miroir qui dessine deux fois.
- Le pot de peinture, qui remplit aussi le papier entre les traits, d’une couleur ou d’un dégradé ; la gomme, qui efface là où elle passe tout ce qui y est peint, en trois tailles.
- Le texte, en cinq écritures ; 123 tampons, et ceux qu’on fait avec ses dessins ; tourner et retourner ce qu’on a posé.
- Un mélangeur qui mélange les couleurs comme de la peinture ; les couleurs choisies restent d’une fois à l’autre.
- Douze pages à colorier, et « Mon coloriage », fait de son propre dessin ; des papiers à carreaux, à lignes, de musique ; « Gribouille », dès 2 ans ; jusqu’à huit calques.
- « Mes dessins » et son diaporama, l’impression, et l’export en PNG ou en SVG.
- Le film du dessin, qui se refait tout seul, et qu’on peut emporter.
- Dessiner par-dessus une image.
- En treize langues, selon la langue de l’appareil ou celle des options : français, anglais, espagnol, allemand, italien, néerlandais, portugais (Brésil et Portugal), russe, japonais, coréen, chinois simplifié et traditionnel.

## Pensé pour les enfants

- De grandes cibles, faciles à toucher pour une petite main ; « Régler le toucher », le trait tranquille pour une main qui tremble, un pointeur au clavier ou à la manette, un clic en s’arrêtant, un ou deux contacteurs, et la voix de l’appareil qui lit les boutons.
- Trois niveaux d’interface, dont un niveau « tout-petits » à quatre outils.
- Des options réservées à l’adulte, qu’une petite multiplication peut protéger.
- La prise en charge des lecteurs d’écran et du grand texte.

## Comment il est fait

- L’interface en Dart, avec Flutter : `prototypes/flutter-rust/lib/`.
- Le cœur en Rust — le document vectoriel, son format de fichier, l’historique, les pages à colorier, les tampons, les sons : `prototypes/native-swift-rust/core/`. Ses seules bibliothèques, celles de la lecture SVG et de la compression des dessins, sont recopiées dans `vendor/` : rien n’est téléchargé pour le construire.
- Ce que seul chaque système sait faire : en Swift sur le Mac, l’iPhone et l’iPad (impression, sons, enregistrement) ; en Kotlin sur Android ; en C++ sur Linux (impression). Sur Windows, c’est le cœur Rust qui imprime et joue les sons.
- Plus de 1 470 tests Flutter et de 360 tests Rust ; certains éprouvent la lecture des projets sur des milliers de fichiers volontairement abîmés, et le lecteur de projets est passé au fuzzing.

## Construire

- Flutter 3.50.4 (`scripts/flutter-reference.json`) et la dernière version stable de Rust (1.100.1).
- Mac : `scripts/macos/construire-color.py`.
- iPhone et iPad : `scripts/macos/essayer-ios.py` installe ce qu’il faut, construit Color et l’essaie dans le simulateur.
- Windows : `scripts/windows-desktop/recette.py`, sur un Windows qui a Visual Studio, Rust et Flutter. Le flux « Windows » (`.github/workflows/windows.yml`) la joue sur les machines de GitHub, x64 et ARM64 : les tests, le lancement, un parcours de l’atelier dans sa fenêtre, une page imprimée en PDF, puis les paquets.
- Linux : version expérimentale ; ses scripts de construction ne sont pas encore publiés.
- Les tests : `cargo test` dans le dossier du cœur, `flutter test` dans celui de l’application.

Les sons, les polices et les bibliothèques gardent leurs propres licences, que résume le fichier `NOTICE` : `prototypes/native-swift-rust/core/sons/PROVENANCE.md`, `prototypes/native-swift-rust/core/third-party-notices.txt`, et les fichiers `LICENCE-*.txt` de `prototypes/flutter-rust/fonts/`.
