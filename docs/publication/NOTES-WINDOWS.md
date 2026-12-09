**Color pour Windows** : le même atelier de dessin pour les enfants que sur l'App Store, pour Windows 10 et 11 (x64) et Windows 11 sur ARM.

**Le plus simple : le Microsoft Store.** Color y est, signée par Microsoft, sous le nom « Color Atelier de Dessin » : https://apps.microsoft.com/detail/9NR2ST3K3N59 — elle s'installe d'un clic et se met à jour toute seule.

## La version à dézipper

1. Télécharge `Color-…-windows-x64.zip` (la plupart des PC) ou `Color-…-windows-arm64.zip` (PC « Copilot+ » à processeur Snapdragon).
2. Dézippe-le où tu veux, puis double-clique `color.exe`. Rien ne s'installe ; pour l'enlever, supprime le dossier.

## Windows affichera un avertissement

**Cette version à dézipper n'est pas signée.** Au premier lancement, Windows peut afficher « Windows a protégé votre ordinateur », comme pour tout programme qu'il ne connaît pas encore : « Informations complémentaires », puis « Exécuter quand même ». Les empreintes SHA-256 des fichiers sont écrites plus bas.

Les fichiers `.msix` sont les paquets envoyés au Microsoft Store : ici, ils ne sont pas signés et ne s'installent pas par un double clic. Pour installer Color comme un programme du Store, passe par le lien plus haut.

## Ce qui a été essayé

Ces fichiers sont construits et essayés automatiquement sur de vrais Windows, les machines de GitHub ([le flux « Windows »](../../actions/workflows/windows.yml)) : les tests du cœur et de l'interface, le lancement, un parcours complet de l'atelier dans sa fenêtre (dessiner, gommer, enregistrer, rouvrir, exporter, les options, le film du dessin), la fenêtre d'impression de Windows et des pages imprimées dans des fichiers PDF.

Pas encore essayé : le stylet et l'écran tactile, les sons (ces machines n'ont pas de haut-parleur), les affichages agrandis à 150 et 200 %, une vraie imprimante. Un problème ? [Dis-le ici](../../issues).

Color ne collecte aucune donnée : ni publicité, ni compte, ni Internet. Logiciel libre sous licence MIT, créé par Alejandro San Martin Lamas — https://github.com/alejandrosml
