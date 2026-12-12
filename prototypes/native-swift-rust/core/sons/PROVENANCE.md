# Provenance des sons enregistrés

Écrit par [`scripts/sons/preparer-les-sons.py`](../../../../scripts/sons/preparer-les-sons.py) : ne pas modifier à la main. Les tests du cœur relisent ce fichier.

Tous les sons du catalogue de `src/sound.rs` sont des enregistrements. Chacun est un court extrait d’un fichier publié sous **CC0** ou versé au **domaine public** par son auteur : aucune attribution n’est exigée, Color cite tout de même ses sources, ici et dans « À propos » → « Licences ». Aucun ne vient de Tux Paint ni d’EduPaint. Les originaux ne sont pas gardés dans le dépôt : chacun se retélécharge à l’adresse donnée et se reconnaît à son empreinte SHA-256. Pour un son de Freesound, le fichier utilisé est l’aperçu en Ogg Vorbis que le site publie pour tous : il ne donne l’original qu’à un compte connecté.

Un outil qu’on promène sur la feuille — le pinceau, le feutre, la plume, la craie, l’aérographe, le crayon des formes, la gomme, l’arc-en-ciel, l’herbe — a cinq sons tirés du même enregistrement : le contact, quand il se pose, puis quatre « grains » qui se suivent tant que la main bouge, deux légers et deux appuyés, joués selon la vitesse de la main ou l’appui du stylet. Les briques et les confettis en ont quatre ou cinq, qu’on entend un par un. Ces grains sont mis au même niveau : la valeur efficace donnée (la racine de la moyenne des carrés des échantillons), celle des grains légers étant les trois quarts de celle des grains appuyés.

Traitement commun, dans cet ordre : décodage par FFmpeg ; une seule voie, moyenne des voies de l’original ; passage à 44 100 Hz s’il le faut (sinus cardinal fenêtré par Blackman, 32 lobes de part et d’autre) ; retrait de la composante continue ; passe-haut de Butterworth d’ordre 2 à 60 Hz, appliqué dans les deux sens ; pour certains, un passe-bas du même ordre, appliqué de même, nommé plus bas ; extrait ; montée et descente en courbe « smoothstep », qui partent de zéro et y reviennent exactement ; pour certains, les rares pointes arrondies, nommé plus bas ; retrait, le long d’une arche nulle aux deux bouts, de ce qui pousserait le haut-parleur d’un côté (la somme des échantillons devient nulle) ; mise à l’échelle, à la crête ou à la valeur efficace donnée ; arrondi au plus proche sur 16 bits. Fichier : WAV PCM, mono, 16 bits, 44 100 Hz, en-tête de 44 octets. Pour refaire les fichiers : placer les originaux dans un dossier, puis `python3 -I scripts/sons/preparer-les-sons.py DOSSIER` (`--check` vérifie sans rien écrire).

## Pinceau rond, et Miroir de la Magie

Ce qu’on entend : un pinceau souple qui se pose sur une feuille, puis qu’on passe tout doucement, en longs traits. Pris dans un enregistrement où l’on peint doucement sur du papier avec un pinceau souple, de près, sans bruit de fond ni réverbération : le début d’un trait de plus de quatre secondes, puis quatre moments pris au milieu de longs traits, deux légers et deux appuyés, pour que le son reste continu. Choisi le 9 décembre 2026, après deux écoutes de pinceaux, à la place du parchemin peint du même auteur. Adouci au-dessus de 6 000 Hz.

- Enregistrement : « Paintbrush Hairbrush - Soft brush », enregistré par Vrymaa (Freesound, son n° 753283), publié le 5 septembre 2024
- Page : <https://freesound.org/people/Vrymaa/sounds/753283/>
- Fichier original : <https://freesound.org/people/Vrymaa/sounds/753283/> — WAV, 48 kHz, 16 bits, mono, 52,4 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/753/753283_13973196-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `92884d60d9c3c12e21e417f614d22d594d590516767deb14aed2793c9653306e`
- Adouci : passe-bas de Butterworth d’ordre 2 à 6 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « trait » — le pinceau se pose

- Extrait : de 21,680 s à 21,960 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 700, crête 3878 (−18,5 dBFS)
- Fichier du cœur : `sons/trait.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `b3208978f08df90c043d4b54f33bc60d3d72bfb7fcc14034c412886fb589c85f`

### « pinceau1 » — il glisse, léger

- Extrait : de 22,120 s à 22,400 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 2013 (−24,2 dBFS)
- Fichier du cœur : `sons/pinceau1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `46f415674c31b74abd9d14ab99f19f4f1f4a0a6a3fb4f66821442d48fb646210`

### « pinceau2 » — il glisse, léger

- Extrait : de 23,710 s à 23,990 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 2054 (−24,1 dBFS)
- Fichier du cœur : `sons/pinceau2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `1a26f63f37c8bc416dbee80a21b8d426d3c859b6745d890bdff19a1072215bf1`

### « pinceau3 » — il glisse, appuyé

- Extrait : de 24,450 s à 24,730 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 2623 (−21,9 dBFS)
- Fichier du cœur : `sons/pinceau3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `bb90451422e7fc242718817c0a555e402f5673534f5507ef2856c10327fe4912`

### « pinceau4 » — il glisse, appuyé

- Extrait : de 2,750 s à 3,030 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 2903 (−21,1 dBFS)
- Fichier du cœur : `sons/pinceau4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `03c7d30fa4f1f2204fa9b607530c883fd72ee2ed84228a856563394ffff1f939`

## Feutre

Ce qu’on entend : un feutre qui se pose, puis qui colorie une feuille en allers-retours rapides. Une feuille qu’on colorie au feutre, enregistrée de près : le feutre qui repart après une pause, puis quatre moments du coloriage, deux légers et deux appuyés. Adouci au-dessus de 8 000 Hz, où la pointe crissait.

- Enregistrement : « Coloriage au feutre », enregistré par Joseph SARDIN (LaSonothèque, son n° 1426)
- Page : <https://lasonotheque.org/coloriage-au-feutre-s1426.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/1426.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `e00b0e176204571fdf57b849396881b45b1c930c8bf76b28a4a3f1701669f3b9`
- Adouci : passe-bas de Butterworth d’ordre 2 à 8 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « feutre » — le feutre se pose

- Extrait : de 12,300 s à 12,580 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 760, crête 4176 (−17,9 dBFS)
- Fichier du cœur : `sons/feutre.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `b2aca09109a544b4cb6582c4bcf660fd589a5d6307eca93068300c4f005f06a6`

### « feutre1 » — il colorie, léger

- Extrait : de 3,460 s à 3,740 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 570, crête 3029 (−20,7 dBFS)
- Fichier du cœur : `sons/feutre1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `46d534038c441d31d94a5abe7151277f4b81fceba448c398746916ef763fbb18`

### « feutre2 » — il colorie, léger

- Extrait : de 3,740 s à 4,020 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 570, crête 2925 (−21,0 dBFS)
- Fichier du cœur : `sons/feutre2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `b7834e9e204db10bce5b69b8ff9cfd1824513f2ce46d452c58f0d39b0ff8606a`

### « feutre3 » — il colorie, appuyé

- Extrait : de 17,100 s à 17,380 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 760, crête 4350 (−17,5 dBFS)
- Fichier du cœur : `sons/feutre3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `56612beba577c1251476836f31be95c58c10c68c5af45046eb9ffc70e719507c`

### « feutre4 » — il colorie, appuyé

- Extrait : de 17,380 s à 17,660 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 760, crête 4196 (−17,9 dBFS)
- Fichier du cœur : `sons/feutre4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `ae39e82fb4a443ed67e57ffc3e66573c569fb088f2a2fa8f9d8c10f159ead909`

## Plume

Ce qu’on entend : une plume qui se pose, puis qui gratte le papier en écrivant. Une plume à réservoir qui écrit, enregistrée de près : le premier trait d’un mot, puis quatre moments de l’écriture, deux légers et deux appuyés.

- Enregistrement : « Fountainpen_Write_1_Texture », enregistré par hanasmusic (Freesound, son n° 841413), publié le 9 janvier 2026
- Page : <https://freesound.org/people/hanasmusic/sounds/841413/>
- Fichier original : <https://freesound.org/people/hanasmusic/sounds/841413/> — WAV, 48 kHz, 24 bits, stéréo, 4,5 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/841/841413_10563897-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `f671b033a8249e113d163df83f5d39bef1650de98a3378d25dd4f6599b942784`
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « plume » — la plume se pose

- Extrait : de 3,055 s à 3,335 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 650, crête 3534 (−19,3 dBFS)
- Fichier du cœur : `sons/plume.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `03031501e61f0eb90d6ec47595ebb7ee64d6af309a4cf8cec18c4aa481995cb7`

### « plume1 » — elle écrit, légère

- Extrait : de 0,620 s à 0,900 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 488, crête 2866 (−21,2 dBFS)
- Fichier du cœur : `sons/plume1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `d4b132595e20aac3e147a5f5b77763b35054de424e372cbb78a61397138e9221`

### « plume2 » — elle écrit, légère

- Extrait : de 0,900 s à 1,180 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 488, crête 2616 (−22,0 dBFS)
- Fichier du cœur : `sons/plume2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `47453fba186e4d2fa9f6405fa132b1d2f903866bf3c0ff62659b74cc40ea9617`

### « plume3 » — elle écrit, appuyée

- Extrait : de 3,400 s à 3,680 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 650, crête 3747 (−18,8 dBFS)
- Fichier du cœur : `sons/plume3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `34a40e1ea62b2e9e820695575d21ee318ca9965ad6a5477e3cb26164d15995da`

### « plume4 » — elle écrit, appuyée

- Extrait : de 3,700 s à 3,980 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 650, crête 3817 (−18,7 dBFS)
- Fichier du cœur : `sons/plume4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `856a6ae170b9e649479122949b9cd6fab7a89d4e5c1fba9b9815ce95f316e319`

## Craie

Ce qu’on entend : une craie qui tape puis gratte, trait après trait. Des traits de craie sur un tableau noir : chaque extrait commence par le petit coup de la craie et finit dans son grattement, si bien qu’on l’entend tracer trait après trait tant qu’elle avance. Adouci au-dessus de 8 000 Hz ; les coups les plus secs sont arrondis.

- Enregistrement : « Craie sur tableau noir », enregistré par Joseph SARDIN (LaSonothèque, son n° 541)
- Page : <https://lasonotheque.org/craie-sur-tableau-noir-s0541.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0541.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `dfd6bc07453f546a327ddf74831f4afdcd62d6d0e182e11d878045cdfe8f9dce`
- Adouci : passe-bas de Butterworth d’ordre 2 à 8 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 6,75 fois la valeur efficace, elles se courbent vers 9 fois

### « craie » — la craie se pose

- Extrait : de 5,530 s à 5,810 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 560, crête 4693 (−16,9 dBFS)
- Fichier du cœur : `sons/craie.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `f244f08653235e89fe9b4532d488834b2b3db6b501486c65b4420ad8c6f571c1`

### « craie1 » — un trait léger

- Extrait : de 7,110 s à 7,390 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 420, crête 3360 (−19,8 dBFS)
- Fichier du cœur : `sons/craie1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `4afe7bce644973bd55ff76f7135b3713a0f85b12118bae11bc42643dec8c72a5`

### « craie2 » — un trait léger

- Extrait : de 13,400 s à 13,680 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 420, crête 3394 (−19,7 dBFS)
- Fichier du cœur : `sons/craie2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `e02703a24ea185ae811d5e5852e298349d7c4792f51eea001648b5ea4bffae2d`

### « craie3 » — un trait appuyé

- Extrait : de 7,800 s à 8,080 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 4967 (−16,4 dBFS)
- Fichier du cœur : `sons/craie3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `e250ffa10dd459533b20028d49de416a75a25245b6a308c46270c8f1bfbc0e0a`

### « craie4 » — un trait appuyé

- Extrait : de 12,250 s à 12,530 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 5061 (−16,2 dBFS)
- Fichier du cœur : `sons/craie4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `30e8e58e4c5958b20cdfd2597e608fe742529327a9d50c9fc890241235624372`

## Aérographe

Ce qu’on entend : une bombe de peinture qui souffle tant qu’on appuie. Une bombe de peinture enregistrée de près : le départ d’un jet, puis quatre moments du souffle, tous au même niveau : on l’entend tant qu’on appuie, que la main bouge ou non. Adouci au-dessus de 7 000 Hz : un souffle fin plutôt qu’une bombe.

- Enregistrement : « spray can », enregistré par richwise (Freesound, son n° 476839), publié le 15 juillet 2019
- Page : <https://freesound.org/people/richwise/sounds/476839/>
- Fichier original : <https://freesound.org/people/richwise/sounds/476839/> — WAV, 48 kHz, 32 bits, stéréo, 14,0 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/476/476839_1481531-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `5cf483ebeab75033053b866aa7a12fb7438ab328a17cdd11b3bb3a0b946ad350`
- Adouci : passe-bas de Butterworth d’ordre 2 à 7 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « aerographe » — le jet part

- Extrait : de 7,895 s à 8,175 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 560, crête 3150 (−20,3 dBFS)
- Fichier du cœur : `sons/aerographe.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `e0abbd7a731f8468dde028af6a2efbbba5d3f434d9e515ffc867e7592b823557`

### « aerographe1 » — le souffle

- Extrait : de 8,400 s à 8,680 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 2546 (−22,2 dBFS)
- Fichier du cœur : `sons/aerographe1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `523c5ce40372bc740f829d9e9ccea8adf5205536cc6c3962731bb56d1e6a0687`

### « aerographe2 » — le souffle

- Extrait : de 8,680 s à 8,960 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 3234 (−20,1 dBFS)
- Fichier du cœur : `sons/aerographe2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `b6b338629e3f8454948d86ee2d264196876ad0f1462b98f68d4a1930988b5af4`

### « aerographe3 » — le souffle

- Extrait : de 8,960 s à 9,240 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 2518 (−22,3 dBFS)
- Fichier du cœur : `sons/aerographe3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `7959477052dd75a9149b8bbb3ccea8ddb3cfd2cdae810d532ec9b5601168dcdc`

### « aerographe4 » — le souffle

- Extrait : de 9,240 s à 9,520 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 560, crête 3074 (−20,6 dBFS)
- Fichier du cœur : `sons/aerographe4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `d8ddf16e89760bf58d80d91950bf719332de1fefd0ba44ccc7bf3cb2e5e23418`

## Ligne, Rectangle, Ovale, Formes et Aimant

Ce qu’on entend : un crayon de papier qui se pose, puis qui trace des traits rapides. Des traits rapides au crayon de papier, enregistrés de près : le premier trait d’une série, puis quatre moments d’un griffonnage, deux légers et deux appuyés. Adouci au-dessus de 8 000 Hz.

- Enregistrement : « drawing fast lines with pencil on paper.wav », enregistré par 123jorre456 (Freesound, son n° 46624), publié le 10 janvier 2008
- Page : <https://freesound.org/people/123jorre456/sounds/46624/>
- Fichier original : <https://freesound.org/people/123jorre456/sounds/46624/> — WAV, 48 kHz, 16 bits, stéréo, 21,7 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/46/46624_326544-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `d23a003ad8580a0d992e0c9aeb0caa60743ffde15ad5846da8f672c2e1a5dc40`
- Adouci : passe-bas de Butterworth d’ordre 2 à 8 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « forme » — le crayon se pose

- Extrait : de 1,955 s à 2,235 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 700, crête 4435 (−17,4 dBFS)
- Fichier du cœur : `sons/forme.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `30662de758026da2077bd42866ff53bb2d5b982efd7ff6e8ad6e34032de3d59c`

### « crayon1 » — il trace, léger

- Extrait : de 9,200 s à 9,480 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 2865 (−21,2 dBFS)
- Fichier du cœur : `sons/crayon1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `82993abd2d9673129bd370bfd368b0825a6332887b97471e07c429a8518e6a63`

### « crayon2 » — il trace, léger

- Extrait : de 9,480 s à 9,760 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 3158 (−20,3 dBFS)
- Fichier du cœur : `sons/crayon2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `f6ba7e7e7e0d13e5e9ff735f7cc436f8762e66926fe8b04a0cc7a4adc03cce7b`

### « crayon3 » — il trace, appuyé

- Extrait : de 8,580 s à 8,860 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 3977 (−18,3 dBFS)
- Fichier du cœur : `sons/crayon3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `352d8b281fe6313249fe0bbfb742b8f8ac783188a049df594578a5ec721fe276`

### « crayon4 » — il trace, appuyé

- Extrait : de 8,860 s à 9,140 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 4269 (−17,7 dBFS)
- Fichier du cœur : `sons/crayon4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `0bff62e2234a8b03cbe35191126d7884ad7b436129c6ad6cf6296d444bfd3864`

## Gomme

Ce qu’on entend : une gomme qui se pose sur une feuille, puis qui la frotte en allers-retours. Une gomme qui efface du papier, enregistrée de près et sans réverbération par l’auteur du pinceau : le départ d’un frottement, puis quatre moments d’un long gommage, deux légers et deux appuyés. Adouci au-dessus de 9 000 Hz.

- Enregistrement : « Paper - Eraser », enregistré par Vrymaa (Freesound, son n° 753279), publié le 5 septembre 2024
- Page : <https://freesound.org/people/Vrymaa/sounds/753279/>
- Fichier original : <https://freesound.org/people/Vrymaa/sounds/753279/> — WAV, 48 kHz, 16 bits, mono, 20,4 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/753/753279_13973196-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `f877563739a0a451a1f70869e04e7bd4a2585a82e69b470dad795fdc82b820c9`
- Adouci : passe-bas de Butterworth d’ordre 2 à 9 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « gomme » — la gomme se pose

- Extrait : de 6,005 s à 6,285 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 780, crête 4885 (−16,5 dBFS)
- Fichier du cœur : `sons/gomme.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `1645148bb9082320af472e0172e8c721db21de7a3e47f6a8ad19926d5208c397`

### « gomme1 » — elle frotte, légère

- Extrait : de 1,500 s à 1,780 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 585, crête 3451 (−19,6 dBFS)
- Fichier du cœur : `sons/gomme1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `f046f8060dab3c1f325acf7fbef0f7b74971929aa70514cf7ccd7d5935220817`

### « gomme2 » — elle frotte, légère

- Extrait : de 1,780 s à 2,060 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 585, crête 2986 (−20,8 dBFS)
- Fichier du cœur : `sons/gomme2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `97a4c4999fc0d7186d20b2193e7588fd1247e79b68c099d1a59016c91043ed01`

### « gomme3 » — elle frotte, appuyée

- Extrait : de 3,300 s à 3,580 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 780, crête 4740 (−16,8 dBFS)
- Fichier du cœur : `sons/gomme3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `d521f1f49b50b4632c31e83ca0cdd90e8f012792e147a6a423d2faff91f0be59`

### « gomme4 » — elle frotte, appuyée

- Extrait : de 3,580 s à 3,860 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 780, crête 4872 (−16,6 dBFS)
- Fichier du cœur : `sons/gomme4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `4f44a368a73202d688700f6f85c544e2644f7bc39154e64d8e890b8a966b73e7`

## Magie : arc-en-ciel

Ce qu’on entend : de petites clochettes qui tintent tant que l’arc-en-ciel avance. Un petit carillon décoratif : une clochette seule quand la magie se pose, puis quatre moments où toutes tintent ensemble, deux plus doux et deux plus vifs. Adouci au-dessus de 10 000 Hz.

- Enregistrement : « Chimes "papillon" #4 », enregistré par Joseph SARDIN (LaSonothèque, son n° 2090)
- Page : <https://lasonotheque.org/chimes-papillon-4-s2090.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2090.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `3cb74c0d1659b464e50b7ead0723e975007ec8a3635d8201671bbf4d8a46213e`
- Adouci : passe-bas de Butterworth d’ordre 2 à 10 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « arcenciel » — une clochette tinte

- Extrait : de 4,585 s à 4,885 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 650, crête 2474 (−22,4 dBFS)
- Fichier du cœur : `sons/arcenciel.wav`, 26504 octets, 13230 échantillons (0,300 s)
- SHA-256 du fichier du cœur : `f125f6965891661da86db9b66a6ddfd6d6e7ec1db298d08368b0a63bc58c2849`

### « arcenciel1 » — elles tintent, doucement

- Extrait : de 1,700 s à 2,000 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 488, crête 2266 (−23,2 dBFS)
- Fichier du cœur : `sons/arcenciel1.wav`, 26504 octets, 13230 échantillons (0,300 s)
- SHA-256 du fichier du cœur : `5d8b3a7c947dfa12b1498102be7d4144314a073cb81f6f44abb9504b213a65c0`

### « arcenciel2 » — elles tintent, doucement

- Extrait : de 2,100 s à 2,400 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 488, crête 2569 (−22,1 dBFS)
- Fichier du cœur : `sons/arcenciel2.wav`, 26504 octets, 13230 échantillons (0,300 s)
- SHA-256 du fichier du cœur : `e4580683fd00a8d4eed7081d4aed67d18a0eaa2dbb734aa821fb0a9d65fed198`

### « arcenciel3 » — elles tintent, vivement

- Extrait : de 0,800 s à 1,100 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 650, crête 2795 (−21,4 dBFS)
- Fichier du cœur : `sons/arcenciel3.wav`, 26504 octets, 13230 échantillons (0,300 s)
- SHA-256 du fichier du cœur : `dca83eec63df1f54d6fddc6c774a1e4d14aabedee8afa31bc6f1c05427ecadf6`

### « arcenciel4 » — elles tintent, vivement

- Extrait : de 1,100 s à 1,400 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 650, crête 3184 (−20,2 dBFS)
- Fichier du cœur : `sons/arcenciel4.wav`, 26504 octets, 13230 échantillons (0,300 s)
- SHA-256 du fichier du cœur : `b3d6073bf9d70f34c0911872ad71500c67d15412f0e88e94da7d77a2b6fb121b`

## Magie : herbe

Ce qu’on entend : des feuilles de roseau qui bruissent tant que l’herbe pousse. Les feuilles d’un roseau de Chine (une eulalie) qu’on agite : le bruissement qui commence, puis quatre moments où il se poursuit, deux plus doux et deux plus forts. Adouci au-dessus de 7 000 Hz.

- Enregistrement : « Roseau de chine #5 », enregistré par Joseph SARDIN (LaSonothèque, son n° 1815)
- Page : <https://lasonotheque.org/roseau-de-chine-5-s1815.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/1815.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `2b5274eb82a52f75e88eac828242ec2ee97c13f7697e5abb471d1396c4f62a9c`
- Adouci : passe-bas de Butterworth d’ordre 2 à 7 000 Hz, appliqué dans les deux sens
- Pointes arrondies : au-delà de 4,875 fois la valeur efficace, elles se courbent vers 6,5 fois

### « herbe » — le bruissement commence

- Extrait : de 0,200 s à 0,480 s du fichier
- Montée 3 ms, descente 30 ms ; valeur efficace 700, crête 4296 (−17,6 dBFS)
- Fichier du cœur : `sons/herbe.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `8a9d903e2b769dbc748a758799cc267f4e000ba81cebab917540fe5bdee7854f`

### « herbe1 » — elles bruissent, doucement

- Extrait : de 1,100 s à 1,380 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 2256 (−23,2 dBFS)
- Fichier du cœur : `sons/herbe1.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `4b968b23067aedd12697ed46bdddaf57eeb2a8d6e3cedab3ea4cb9de914dccec`

### « herbe2 » — elles bruissent, doucement

- Extrait : de 1,400 s à 1,680 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 525, crête 3258 (−20,0 dBFS)
- Fichier du cœur : `sons/herbe2.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `112b6619963947c5bb448faf8b6112384c7887b66917e581248be2a081f24dae`

### « herbe3 » — elles bruissent, fort

- Extrait : de 3,400 s à 3,680 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 3807 (−18,7 dBFS)
- Fichier du cœur : `sons/herbe3.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `a335d7b857e1e064e8440008e16f28bc75acd4f5ff2750d78d202c14d88f8f54`

### « herbe4 » — elles bruissent, fort

- Extrait : de 3,680 s à 3,960 s du fichier
- Montée 6 ms, descente 30 ms ; valeur efficace 700, crête 3879 (−18,5 dBFS)
- Fichier du cœur : `sons/herbe4.wav`, 24740 octets, 12348 échantillons (0,280 s)
- SHA-256 du fichier du cœur : `78d4a98f7d89ace3ba213fb9f4b2c389279ad067dfadb5583b289e92eb3c8990`

## Magie : briques

Ce qu’on entend : des briques en plastique qu’on pose et qui s’emboîtent, une à une. Dix bruits de briques en plastique d’un jeu de construction ; les quatre premiers servent : le premier quand la magie se pose, les autres tour à tour tant que le mur avance. Le troisième ne dure que 23 millièmes de seconde : du silence le prolonge. Adouci au-dessus de 8 000 Hz.

- Enregistrement : « Lego Bricks », enregistré par zq et publié sur OpenGameArt le 2 mai 2016
- Page : <https://opengameart.org/content/lego-bricks>
- Fichier original : <https://opengameart.org/sites/default/files/bricks_3.zip> — une archive
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `f6718cadba01ae98b980b2120df2b0e3af25a9cf07dfbdbed1ad221a97cef53d`
- Adouci : passe-bas de Butterworth d’ordre 2 à 8 000 Hz, appliqué dans les deux sens

### « briques » — la première brique

- Membre de l’archive : `bricks/Brick 01.wav`, SHA-256 `05fb186528ce88c42425c96089908f11968fc39e09ca68fbaf6bb484b318b0de`
- Extrait : de 0,000 s à 0,260 s du fichier
- Montée 3 ms, descente 60 ms, crête 4500 (−17,2 dBFS)
- Fichier du cœur : `sons/briques.wav`, 22976 octets, 11466 échantillons (0,260 s)
- SHA-256 du fichier du cœur : `90b21f3ebfa976d9474a7b0be2101b873f40de8cdde95f5529adf76cdab3626e`

### « briques1 » — une brique de plus

- Membre de l’archive : `bricks/Brick 02.wav`, SHA-256 `8546ec81c5f93afaad1a04814ebce15908da13466baa67f00b8d8fcfa0d155d3`
- Extrait : de 0,000 s à 0,260 s du fichier
- Montée 3 ms, descente 60 ms, crête 4500 (−17,2 dBFS)
- Fichier du cœur : `sons/briques1.wav`, 22976 octets, 11466 échantillons (0,260 s)
- SHA-256 du fichier du cœur : `99a419a059fc22edb3556958674534521ba3e5d7fcb1e62db565ae639a363e8b`

### « briques2 » — une brique de plus

- Membre de l’archive : `bricks/Brick 03.wav`, SHA-256 `040f2ba59824d49c1aa20811ff079791040761c9c923d4b132a714d6b2377450`
- Extrait : de 0,000 s à 0,035 s du fichier
- Montée 3 ms, descente 15 ms, crête 4500 (−17,2 dBFS)
- Fichier du cœur : `sons/briques2.wav`, 3132 octets, 1544 échantillons (0,035 s)
- SHA-256 du fichier du cœur : `16c66cef41285fc5752914fb5b4e8d0cdd73a372fbdd483bf11a64067ef45077`

### « briques3 » — une brique de plus

- Membre de l’archive : `bricks/Brick 04.wav`, SHA-256 `10de8c027fe7d8930ec3d5068e181954ebd00fefe49916b5669a632bc732ddd3`
- Extrait : de 0,000 s à 0,232 s du fichier
- Montée 3 ms, descente 60 ms, crête 4500 (−17,2 dBFS)
- Fichier du cœur : `sons/briques3.wav`, 20488 octets, 10222 échantillons (0,232 s)
- SHA-256 du fichier du cœur : `a7ff945dc08e8cba9f691ee2ca9a024f44fc985b158921c4aa8bc07746a46bc0`

## Magie : confettis

Ce qu’on entend : des bulles d’emballage qui éclatent une à une, comme de petits pétards de fête. De grosses bulles de papier bulle qu’on fait éclater : un éclatement quand la magie se pose, puis les autres tour à tour tant que les confettis volent.

- Enregistrement : « Papier bulle : éclatements », enregistré par Joseph SARDIN (LaSonothèque, son n° 462)
- Page : <https://lasonotheque.org/papier-bulle-eclatements-s0462.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0462.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `d93ea47b22c927b489b78f0abd4a9dd0fdf4f0b7f2978201d8835b7edf0353e7`

### « confettis » — la première bulle

- Extrait : de 0,381 s à 0,509 s du fichier
- Montée 3 ms, descente 30 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/confettis.wav`, 11334 octets, 5645 échantillons (0,128 s)
- SHA-256 du fichier du cœur : `e8f23ccc87ecda6ab22db7dadd9846838531d3ecabfb45b676447327c84513a4`

### « confettis1 » — une bulle de plus

- Extrait : de 1,578 s à 1,677 s du fichier
- Montée 3 ms, descente 30 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/confettis1.wav`, 8776 octets, 4366 échantillons (0,099 s)
- SHA-256 du fichier du cœur : `ebaa7486f370e65e770a6df925e9e2b2ec9ae9485144894e345388a6bd09f595`

### « confettis2 » — une bulle de plus

- Extrait : de 2,682 s à 2,782 s du fichier
- Montée 3 ms, descente 30 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/confettis2.wav`, 8864 octets, 4410 échantillons (0,100 s)
- SHA-256 du fichier du cœur : `1024b1860d101d8c899344e64f7b7fa281e2dc7b6ab8f9a34f425aef7a07a160`

### « confettis3 » — une bulle de plus

- Extrait : de 3,792 s à 3,917 s du fichier
- Montée 3 ms, descente 30 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/confettis3.wav`, 11070 octets, 5513 échantillons (0,125 s)
- SHA-256 du fichier du cœur : `8fd1baad8554d630437af93362e1a0fb680c315117ae04761b400ecf1a7b54e2`

### « confettis4 » — une bulle de plus

- Extrait : de 5,734 s à 5,879 s du fichier
- Montée 3 ms, descente 30 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/confettis4.wav`, 12834 octets, 6395 échantillons (0,145 s)
- SHA-256 du fichier du cœur : `ed6ebe367541f6db08f21675050f0a4c4964bbc315618e81e91e25c35e08019c`

## Choix d’un outil ou d’un bouton

Ce qu’on entend : le bouchon d’un stylo qu’on ouvre. Le petit clic d’un bouchon de stylo, enregistré de près : on prend un outil. Adouci au-dessus de 8 000 Hz.

- Enregistrement : « Bouchon de stylo », enregistré par Joseph SARDIN (LaSonothèque, son n° 54)
- Page : <https://lasonotheque.org/bouchon-de-stylo-s0054.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0054.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `382a84a575d4ca1817ac0eb679f127734ddbe4810140cec3671a8da0e78e0a28`
- Adouci : passe-bas de Butterworth d’ordre 2 à 8 000 Hz, appliqué dans les deux sens

### « outil » — le bouchon s’ouvre

- Extrait : de 0,170 s à 0,420 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/outil.wav`, 22094 octets, 11025 échantillons (0,250 s)
- SHA-256 du fichier du cœur : `3333e04353c5babcaeda045114d0b408044ad4b06e5f430b248d4ed559a63777`

## Choix d’une couleur

Ce qu’on entend : une goutte d’eau qui tombe. Une seule goutte d’eau, enregistrée de près : une goutte de peinture.

- Enregistrement : « Single Water Drop », enregistré par paespedro (Freesound, son n° 174718), publié le 18 janvier 2013
- Page : <https://freesound.org/people/paespedro/sounds/174718/>
- Fichier original : <https://freesound.org/people/paespedro/sounds/174718/> — WAV, 44,1 kHz, 32 bits, stéréo, 0,47 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/174/174718_1850811-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `236ce9ac3b8375b97aca1564caa7f54f6329f20aa789e17b9ed3bc2cfbeac8fa`

### « couleur » — la goutte

- Extrait : de 0,028 s à 0,278 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/couleur.wav`, 22094 octets, 11025 échantillons (0,250 s)
- SHA-256 du fichier du cœur : `0d6c27d52911192f2d62f0f7efb265cdd3bb554d31e432367af31a5b34055daa`

## Annuler

Ce qu’on entend : une page de livre qu’on tourne. Une page qu’on tourne : on revient d’un pas en arrière.

- Enregistrement : « Page qui tourne », enregistré par DavidGreck (LaSonothèque, son n° 164)
- Page : <https://lasonotheque.org/page-qui-tourne-s0164.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0164.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `a449aafe22f7b9fbef01ef2e6c6209a3b4ca864ca82b7da8d38c341f0ce72f6e`

### « annuler » — la page tourne

- Extrait : de 0,000 s à 0,440 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/annuler.wav`, 38852 octets, 19404 échantillons (0,440 s)
- SHA-256 du fichier du cœur : `7a362aa1dc67b831e7d900f2ff2fba72d683bbcc8121ca0227aa75e0d8185038`

## Rétablir

Ce qu’on entend : une autre page de livre qu’on tourne. Une page qu’on tourne, prise parmi dix pages de livre tournées : on refait le pas. Son auteur aime qu’on le cite, avec un lien vers sa page (https://opengameart.org/users/starninjas).

- Enregistrement : « book_flip.5 », de « 10 Book Page Flips », enregistré par StarNinjas et publié sur OpenGameArt le 8 mars 2021
- Page : <https://opengameart.org/content/10-book-page-flips>
- Fichier original : <https://opengameart.org/sites/default/files/book_flips_-_starninjas.zip> — une archive
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `0ff49c3677ea0e64544aeda3a0aa2ce71ee5d42b266da9e54421252a5ca5f20f`

### « retablir » — la page tourne

- Membre de l’archive : `book_flip.5.ogg`, SHA-256 `3fd510b29e52ea6f47a87472707d1e159b09dfeada5ae9e25a3525071ecc2a6a`
- Extrait : de 0,000 s à 0,700 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/retablir.wav`, 61784 octets, 30870 échantillons (0,700 s)
- SHA-256 du fichier du cœur : `5d0422556a3bc36ffadfca317ff8a618fb6d81b0e3e47dc6fdff72c5fb19ed2e`

## Nouvelle feuille

Ce qu’on entend : une feuille de papier qu’on prend et qu’on pose. Une petite feuille de papier qu’on manipule, enregistrée de près. Adouci au-dessus de 10 000 Hz.

- Enregistrement : « Manipulation de papier », enregistré par Joseph SARDIN (LaSonothèque, son n° 785)
- Page : <https://lasonotheque.org/manipulation-de-papier-s0785.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0785.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `edc24b53cddf34fb53ce23763bd91631d908cabc0645867b97cdf5425195ec7d`
- Adouci : passe-bas de Butterworth d’ordre 2 à 10 000 Hz, appliqué dans les deux sens

### « feuille » — la feuille

- Extrait : de 0,130 s à 0,910 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/feuille.wav`, 68840 octets, 34398 échantillons (0,780 s)
- SHA-256 du fichier du cœur : `910490fdd0290f534728ee93fe341154333ee1d8108fc81e90dfbad47e1ffffd`

## Enregistrer

Ce qu’on entend : la note sol d’un métallophone, qui sonne longtemps. Le bruit d’une idée dans les dessins animés : la note sol d’un métallophone, celle d’une bonne réponse dans un jeu télévisé. Son tintement s’éteint en quatre dixièmes de seconde, pour tenir dans une seconde. Adouci au-dessus de 10 000 Hz.

- Enregistrement : « Idée #2 », enregistré par Joseph SARDIN (LaSonothèque, son n° 1399)
- Page : <https://lasonotheque.org/idee-2-s1399.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/1399.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `fe40a8703100e28c0831f7c07ad5075e8ed94f0eba9d9f35a7eeea9d5f63418e`
- Adouci : passe-bas de Butterworth d’ordre 2 à 10 000 Hz, appliqué dans les deux sens

### « enregistre » — la note

- Extrait : de 0,030 s à 1,030 s du fichier
- Montée 4 ms, descente 400 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/enregistre.wav`, 88244 octets, 44100 échantillons (1,000 s)
- SHA-256 du fichier du cœur : `904ba7218114dbe1c1c81d0598ddcd80c28e772d436b85f130b23a4ecb21b65a`

## Remarque : « ce n’est pas possible ici »

Ce qu’on entend : une guimbarde qui fait « boing ». Une guimbarde qui imite un rebond de dessin animé : une remarque amusante, jamais une alarme.

- Enregistrement : « Boing cartoon #1 », enregistré par Joseph SARDIN (LaSonothèque, son n° 2277)
- Page : <https://lasonotheque.org/boing-cartoon-1-s2277.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2277.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `9085dfe58a86fb460ba02639ef419287022b5eba690d8754a90489b90848452b`

### « oups » — le rebond

- Extrait : de 0,120 s à 1,020 s du fichier
- Montée 4 ms, descente 200 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/oups.wav`, 79424 octets, 39690 échantillons (0,900 s)
- SHA-256 du fichier du cœur : `184fd4f6cdbf1941c513c5fdd04e215326f1fbdc667da0b80d52167c8d60e424`

## Film du dessin, quand il commence

Ce qu’on entend : le cliquetis d’un projecteur de films 8 mm. Un projecteur de films 8 mm qui tourne, enregistré de près : on entend le film défiler. Il monte doucement et s’éteint en trois dixièmes de seconde. Adouci au-dessus de 7 000 Hz.

- Enregistrement : « Projecteur 8mm, #1 », enregistré par Joseph SARDIN (LaSonothèque, son n° 2823)
- Page : <https://lasonotheque.org/projecteur-8mm-1-s2823.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2823.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `7424752d9c48fd435b83b7a84d2837af1d48aaeaa2ef5f7b7f4d3572e8fd71d4`
- Adouci : passe-bas de Butterworth d’ordre 2 à 7 000 Hz, appliqué dans les deux sens

### « film » — le projecteur tourne

- Extrait : de 0,000 s à 1,000 s du fichier
- Montée 30 ms, descente 300 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/film.wav`, 88244 octets, 44100 échantillons (1,000 s)
- SHA-256 du fichier du cœur : `28e2d75a8310dce8eef0576079e30814404b20321a0452f6e128bc7dfe082830`

## Film du dessin, quand il finit

Ce qu’on entend : des applaudissements. Vingt-cinq à cinquante personnes qui applaudissent après un petit spectacle en plein air ; leurs applaudissements s’éteignent en trois dixièmes et demi de seconde.

- Enregistrement : « Applaudissements 25-50 pers. #2 », enregistré par Joseph SARDIN (LaSonothèque, son n° 813)
- Page : <https://lasonotheque.org/applaudissements-25-50-pers-2-s0813.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0813.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `c4abae66561d19780727b84a45c9fb41cc624c0c8b06d3484f32ce5015ae328c`

### « bravo » — on applaudit

- Extrait : de 0,030 s à 1,030 s du fichier
- Montée 4 ms, descente 350 ms, crête 5100 (−16,2 dBFS)
- Fichier du cœur : `sons/bravo.wav`, 88244 octets, 44100 échantillons (1,000 s)
- SHA-256 du fichier du cœur : `fa440913a708bf35e9298b5e90af6e4dfb2754583ce4990d170f4d7feb41b1e7`

## Premier clic d’un geste en deux clics

Ce qu’on entend : un tout petit clic. Un clic pris en entier dans les sons d’interface de Kenney ; il dure douze millièmes de seconde, et commence avec le fichier : trois millièmes de silence le précèdent, et du silence le suit.

- Enregistrement : « click_002 », de « Interface Sounds », de Kenney, publié sur OpenGameArt le 26 février 2020
- Page : <https://opengameart.org/content/interface-sounds>
- Fichier original : <https://opengameart.org/sites/default/files/kenney_interfaceSounds.zip> — une archive
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `f2193d072726d6758a5f7871b2dcc54dcce0d5c35c6f0a62f92549b327c81232`

### « clic » — le clic

- Membre de l’archive : `Audio/click_002.ogg`, SHA-256 `adcd1f4adc35f1b41bc1b5bbefeff7aa44f2f3f0d96d3199b544140c7c1e761c`
- Extrait : de −0,003 s à 0,020 s du fichier, qui commence à 0 : du silence le précède
- Montée 3 ms, descente 10 ms, crête 4100 (−18,1 dBFS)
- Fichier du cœur : `sons/clic.wav`, 2072 octets, 1014 échantillons (0,023 s)
- SHA-256 du fichier du cœur : `d59eeca750769a6f6d14a4d661d8f0d3c9972eb60ddef55218e5c4ba259153b7`

## Choisir

Ce qu’on entend : un petit clic, bref et sourd. Un clic pris en entier dans le jeu de sons d’interface de Kenney.

- Enregistrement : « click2 », du « UI SFX Set » (UI Audio) de Kenney Vleugels, Kenney.nl
- Page : <https://kenney.nl/assets/ui-audio>
- Fichier original : <https://kenney.nl/media/pages/assets/ui-audio/490d233f68-1677590494/kenney_ui-audio.zip> — une archive
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `946fc23a63d535d693eb31b2eabb80c8c28d6351e2186b344ceb71b2cb1d5eb6`

### « choisir » — le clic

- Membre de l’archive : `Audio/click2.ogg`, SHA-256 `c394b46bc6737f7f7edfbfa3031ce621b7a43d498d456d6198364eee9cd3e306`
- Extrait : de 0,000 s à 0,051 s du fichier
- Montée 3 ms, descente 10 ms, crête 3800 (−18,7 dBFS)
- Fichier du cœur : `sons/choisir.wav`, 4542 octets, 2249 échantillons (0,051 s)
- Gardé tel qu’il a été préparé le 8 octobre 2026 : le site de Kenney ne donne plus son archive qu’à un navigateur ; le script le refait quand elle est dans le dossier
- SHA-256 du fichier du cœur : `23fcb18607b921a779571e660b74bdd9f070c1e1c8d7945663987236c8e3b562`

## Imprimer

Ce qu’on entend : une imprimante à jet d’encre qui imprime. Une imprimante à jet d’encre qui imprime une page : le chariot qui file et le papier qui avance. Adouci au-dessus de 9 000 Hz.

- Enregistrement : « Imprimante jet d’encre », enregistré par Joseph SARDIN (LaSonothèque, son n° 169)
- Page : <https://lasonotheque.org/imprimante-jet-d-encre-s0169.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/ogg/0169.ogg>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `21d2d84ef0ed7475010f57f52598b115894d703668e9ae78419ecb8d5985f8a1`
- Adouci : passe-bas de Butterworth d’ordre 2 à 9 000 Hz, appliqué dans les deux sens

### « imprime » — elle imprime

- Extrait : de 2,000 s à 3,000 s du fichier
- Montée 4 ms, descente 250 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/imprime.wav`, 88244 octets, 44100 échantillons (1,000 s)
- SHA-256 du fichier du cœur : `f5e479bf8873d6505218e128fdf64ce23d331e0830b8d87548182ea045e9005c`

## Texte, à chaque lettre

Ce qu’on entend : une touche de machine à écrire. Une seule touche d’une machine à écrire « Hermes Precisa 305 », enregistrée de près : on l’entend à chaque lettre tapée. Adoucie au-dessus de 9 000 Hz.

- Enregistrement : « Machine à écrire, touche », enregistré par Joseph SARDIN (LaSonothèque, son n° 2842)
- Page : <https://lasonotheque.org/machine-a-ecrire-touche-s2842.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2842.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `eef2c09a89af32f3415cbab19608426c34534b1e4eba837cdc66af72fbadb809`
- Adouci : passe-bas de Butterworth d’ordre 2 à 9 000 Hz, appliqué dans les deux sens

### « texte » — une touche

- Extrait : de 0,090 s à 0,290 s du fichier
- Montée 4 ms, descente 60 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/texte.wav`, 17684 octets, 8820 échantillons (0,200 s)
- SHA-256 du fichier du cœur : `a11dbe6dfcbe4405d0267822574a19bbf8641765f00ea0da93fdf648d53a5013`

## Texte, à chaque espace

Ce qu’on entend : la barre d’espace de la même machine à écrire. La barre d’espace de la même « Hermes Precisa 305 », plus sourde qu’une lettre.

- Enregistrement : « Machine à écrire, espace », enregistré par Joseph SARDIN (LaSonothèque, son n° 2843)
- Page : <https://lasonotheque.org/machine-a-ecrire-espace-s2843.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2843.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `ccc16e0382b934b20c8d92a5d4ea2a505b0073b0b30e20b23e5522439f1fa772`

### « espace » — la barre d’espace

- Extrait : de 0,050 s à 0,410 s du fichier
- Montée 4 ms, descente 60 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/espace.wav`, 31796 octets, 15876 échantillons (0,360 s)
- SHA-256 du fichier du cœur : `ea4c3bacb9f9cb9abaf93b684651761f1cd07cb884ca7aeab8ce3b296001f1ab`

## Texte, quand il est posé

Ce qu’on entend : la sonnette de la même machine à écrire, en fin de ligne. La sonnette de la même « Hermes Precisa 305 » : le texte est posé. Elle s’éteint en quatre dixièmes de seconde, pour tenir dans une seconde. Adoucie au-dessus de 9 000 Hz.

- Enregistrement : « Machine à écrire, cloche #1 », enregistré par Joseph SARDIN (LaSonothèque, son n° 2844)
- Page : <https://lasonotheque.org/machine-ecrire-cloche-s2844.html>
- Fichier original : <https://lasonotheque.org/UPLOAD/flac/2844.flac>
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 de l’original : `cec6fa5211458146506969b5c83de045f20be66fc07dd62c7b80796f1f2b192d`
- Adouci : passe-bas de Butterworth d’ordre 2 à 9 000 Hz, appliqué dans les deux sens

### « sonnette » — la sonnette

- Extrait : de 0,000 s à 1,000 s du fichier
- Montée 4 ms, descente 400 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/sonnette.wav`, 88244 octets, 44100 échantillons (1,000 s)
- SHA-256 du fichier du cœur : `b4748e77271a10528767db281ab9a11ea4e9239c3b7f9da909ebdd0ac0a1453f`

## Tampon

Ce qu’on entend : un tampon encreur qu’on appuie sur le papier. Un tampon traditionnel qu’on appuie d’un coup, enregistré de près : le coup, puis le tampon qui se relève.

- Enregistrement : « traditional stamp.wav », enregistré par I.fekry (Freesound, son n° 470710), publié le 18 mai 2019
- Page : <https://freesound.org/people/I.fekry/sounds/470710/>
- Fichier original : <https://freesound.org/people/I.fekry/sounds/470710/> — WAV, 44,1 kHz, 16 bits, stéréo, 1,6 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/470/470710_9906084-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `d1a936c382b330cafbba94dc9e6886c9bdbc0343dbff7ad97be68938aafdc11a`

### « tampon » — le coup

- Extrait : de 0,452 s à 0,902 s du fichier
- Montée 4 ms, descente 80 ms, crête 4800 (−16,7 dBFS)
- Fichier du cœur : `sons/tampon.wav`, 39734 octets, 19845 échantillons (0,450 s)
- SHA-256 du fichier du cœur : `599aefe87656beba5097965cf3e49befa0c4fe85c3de523159091b7460ad1162`

## Remplir

Ce qu’on entend : un seau d’eau qu’on vide, l’eau qui coule puis tombe à flots. Le seau penche, un filet coule, puis le seau bascule et l’eau tombe à flots ; l’extrait s’éteint pendant qu’elle coule encore. Adouci au-dessus de 6 000 Hz : les éclaboussures y sifflaient.

- Enregistrement : « pouring bucket », enregistré par 13F_Panska_Koprivikova_Klara (Freesound, son n° 378317), publié le 29 janvier 2017
- Page : <https://freesound.org/people/13F_Panska_Koprivikova_Klara/sounds/378317/>
- Fichier original : <https://freesound.org/people/13F_Panska_Koprivikova_Klara/sounds/378317/> — WAV, 48 kHz, 16 bits, stéréo, 4,2 s ; Freesound ne le donne qu’à un compte connecté
- Fichier utilisé : <https://cdn.freesound.org/previews/378/378317_7020096-hq.ogg> — l’aperçu en Ogg Vorbis que Freesound publie pour tous
- Licence : CC0 1.0 universel (transfert dans le domaine public) — <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>
- SHA-256 du fichier utilisé : `3d43aaa1d3fe669443b7952e9654b413350620c5a697d9406c30d19076980c3d`
- Adouci : passe-bas de Butterworth d’ordre 2 à 6 000 Hz, appliqué dans les deux sens

### « pot » — le seau se vide

- Extrait : de 0,700 s à 1,600 s du fichier
- Montée 8 ms, descente 200 ms, crête 5000 (−16,3 dBFS)
- Fichier du cœur : `sons/pot.wav`, 79424 octets, 39690 échantillons (0,900 s)
- SHA-256 du fichier du cœur : `431d166156b9b77b2d09f52bfc92357b8cb33e07c262db9a07a9660a2243669a`
