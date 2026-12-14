---
tags: [design, ui]
statut: brouillon
---

# Design system

Relevé fait sur la vidéo modèle ([[Analyse vidéo modèle]]). Valeurs approximatives, la vidéo filmant un écran. Elles seront fixées dans le code après validation (voir [[Décisions]]).

## Ambiance

Douce, calme, « bien-être organisé ». Fond crème chaud, cartes givrées très arrondies, contrastes portés par le **noir** (sélection, boutons principaux) plutôt que par une couleur vive. Accents pastel pour les catégories.

## Couleurs (relevé)

| Rôle | Aspect | Approx. |
|---|---|---|
| Fond | crème / gris chaud | `#ECE9E5` |
| Carte | blanc translucide givré | `#F6F4F1` à 80 % |
| Texte principal | quasi noir | `#1C1B1A` |
| Texte secondaire | gris chaud | `#9A958F` |
| Sélection / bouton principal | noir | `#1C1B1A` |
| Fait / succès | vert sauge | `#7FA77A` |
| Progression | orange doux | `#E8925A` |
| Self-care / priorité haute | rose / corail | `#E77B7B` |
| Priorité moyenne | jaune | `#E8C14F` |
| Raté / sauté | rouge clair (contour) | `#E58A8A` |
| Graphiques (Money) | vert, bleu, orange, violet | à définir |

## Typographie

Sans-serif géométrique arrondie (proche d'Outfit ou d'Urbanist). Titres gras et grands (« Saturday », « December 2026 »), libellés petits et gris.
Option native : **SF Pro Rounded**, sans police à embarquer.

## Composants repérés

- **Barre d'onglets en pilule** : onglet actif en pilule noire.
- **Carte** : rayon d'environ 22 pt, marge interne généreuse, ombre très légère, titre en haut à gauche, compteur `x/y` en haut à droite, `+` noir rond.
- **Bande semaine** : 7 cartes jour avec le numéro dans un anneau de progression ; jour actif = carte noire ; libellé du type de jour dessous.
- **Ligne cochable** : rond (vide / coche verte pleine / ✕ rouge), titre, sous-titre gris, menu `…` à droite.
- **Puces de choix** (priorité, humeur, catégories) : pilules claires, sélection noire.
- **Barre de progression** fine, orange.
- **Pastilles de série** (7 points) sous une habitude.
- **Carte sombre** (Training days) : variante noire pour mettre en valeur un calendrier.
- **Héros** : grand titre, chiffre clé géant (80 %, 0/5, $1,120), légende.
- **Illustration** : galets 3D empilés colorés par catégorie (signature visuelle de l'écran Today).

## Ajouts de l'app

- **Avatar cerveau** (`BrainAvatar`) : rose pastel aux stades Graine, Éveillé et Lumineux, lavande au stade Sage, violet-bleu au stade Cosmique. Couleurs fixes, pour garder son identité quel que soit le thème. Voir [[Gamification]].
- **Couleur de la progression de jeu** : le rôle `special` (violet dans Crème) pour l'XP, les niveaux et le Pomodoro en phase Focus.
- **Badge de niveau** : cerveau dans un anneau de progression, numéro du niveau en pastille.
- **Thèmes bonus** : Aurore (rose poudré), Forêt (vert sombre), Or (noir chaud et doré, serif), Cosmos (espace violet). Voile et cadenas tant qu'ils sont verrouillés.

## Adaptation iPhone

La barre de 9 onglets ne tient pas sur iPhone : voir [[Questions ouvertes]].
