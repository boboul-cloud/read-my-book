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

**Français**

```
Correction d'un problème d'enregistrement sur les grandes bibliothèques.

• Les nouvelles fiches s'enregistrent de nouveau correctement, quel que soit
  le nombre de livres.
• Les couvertures sont optimisées automatiquement : votre bibliothèque occupe
  jusqu'à 25 fois moins d'espace, sans perte visible de qualité.
• L'optimisation de votre bibliothèque existante se fait toute seule au premier
  lancement. Aucune fiche n'est modifiée.
• L'application vous prévient désormais si un enregistrement échoue.
• Interface plus fluide sur les bibliothèques de plusieurs centaines de livres.
```

**English**

```
Fixes a saving issue affecting large libraries.

• New book entries are saved reliably again, whatever the size of your library.
• Book covers are now optimised automatically: your library takes up to 25x
  less space, with no visible loss of quality.
• Existing libraries are optimised automatically on first launch. No entry is
  modified.
• The app now warns you if a save fails.
• Smoother browsing in libraries of several hundred books.
```
