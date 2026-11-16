# Notes de version

## 1.1.1 — Correction de l'enregistrement des grandes bibliothèques

### Le problème

Les couvertures de livres étaient enregistrées à la résolution d'origine de
l'appareil photo (12 Mpx, 2 à 4 Mo par photo), puis encodées en base64 à
l'intérieur du fichier de sauvegarde unique de l'application.

Le poids du fichier augmentait donc d'environ 3 Mo par livre illustré. Autour de
200 à 250 livres il atteignait plusieurs centaines de mégaoctets — mesuré à
**635 Mo pour 216 livres** — et son écriture finissait par échouer.

L'échec était silencieux : il n'était consigné que dans la console de
développement. La fiche restait affichée à l'écran, puisqu'elle existait bien en
mémoire, mais elle n'avait jamais été écrite sur le disque et disparaissait au
redémarrage suivant.

### Les corrections

- **Couvertures redimensionnées avant enregistrement** (1000 px de côté,
  qualité 0,65), soit environ 100 Ko au lieu de 2 à 4 Mo. Appliqué à toutes les
  sources : appareil photo, photothèque, couverture téléchargée par ISBN,
  reconnaissance de couverture.
- **Allègement automatique des bibliothèques existantes** au premier lancement
  après la mise à jour. Aucune fiche n'est modifiée, seul le poids des images
  change. Mesure sur une bibliothèque de test de 216 livres :
  **635 Mo → 23 Mo**.
- **Un échec d'enregistrement est désormais signalé à l'utilisateur** par une
  alerte, au lieu de passer inaperçu.
- **Enregistrement hors du thread principal**, pour ne plus figer l'interface
  sur les grandes bibliothèques.
- **Enregistrement forcé au passage en arrière-plan** : une fiche ajoutée juste
  avant de quitter l'application n'est plus perdue.
- **Chargement du fichier en mémoire virtuelle** (`mappedIfSafe`), qui réduit le
  pic de mémoire au lancement.
- Correction du cycle de vie du magasin de données, qui pouvait être recréé lors
  d'une réévaluation de la scène.

### Texte « Nouveautés » pour l'App Store

Champ « Nouveautés de cette version », 4000 caractères maximum.

**Français**

```
Merci à celles et ceux qui ont signalé ce problème : cette mise à jour le corrige.

ENREGISTREMENT DES GRANDES BIBLIOTHÈQUES
Au-delà de deux cents livres environ, les nouvelles fiches pouvaient rester affichées à l'écran sans être réellement enregistrées, puis disparaître au redémarrage de l'application. C'est corrigé. Vos fiches s'enregistrent de nouveau de façon fiable, quelle que soit la taille de votre bibliothèque.

OPTIMISATION AUTOMATIQUE DES COUVERTURES
Les couvertures sont désormais optimisées au moment de l'enregistrement : votre bibliothèque occupe jusqu'à 25 fois moins d'espace sur votre appareil, sans perte visible de qualité.

Si vous avez déjà constitué une grande bibliothèque, l'optimisation se fait automatiquement au premier lancement de cette version. Vos livres, vos couvertures, vos contacts, vos prêts et votre historique sont conservés à l'identique : seul le poids des images change.

ÉGALEMENT DANS CETTE VERSION
• L'application vous prévient désormais si un enregistrement échoue, au lieu de le faire silencieusement.
• Une fiche ajoutée juste avant de quitter l'application n'est plus perdue.
• Navigation plus fluide dans les bibliothèques de plusieurs centaines de livres.
```

**English**

```
Thank you to everyone who reported this issue — this update fixes it.

SAVING LARGE LIBRARIES
Past roughly two hundred books, new entries could stay on screen without actually being saved, then disappear when the app was restarted. This is now fixed. Your entries save reliably again, whatever the size of your library.

AUTOMATIC COVER OPTIMISATION
Book covers are now optimised as they are saved: your library takes up to 25x less space on your device, with no visible loss of quality.

If you already have a large library, the optimisation runs automatically the first time you open this version. Your books, covers, contacts, loans and history are kept exactly as they are — only the size of the images changes.

ALSO IN THIS VERSION
• The app now tells you if a save fails, instead of failing silently.
• An entry added just before leaving the app is no longer lost.
• Smoother browsing in libraries of several hundred books.
```

Le « jusqu'à 25 fois » est volontairement prudent : la mesure était de 27,5×
(635 Mo → 23 Mo pour 216 livres). Aucune durée n'est annoncée pour
l'optimisation au premier lancement, qui dépend de l'appareil et du nombre
de couvertures à traiter.
