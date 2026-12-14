---
tags: [décisions]
---

# Décisions

Format : date, décision, raison. Les plus récentes en bas.

## 2026-12-14 : mémoire du projet dans un coffre Obsidian versionné

- **Décision** : le coffre `Memoire/` vit dans le dépôt git, à côté du code.
- **Raison** : chaque commit embarque à la fois le code et la mémoire correspondante ; l'historique reste cohérent.
- Les fichiers d'état d'Obsidian (`workspace*.json`, cache) sont ignorés par git.

## 2026-12-14 : vidéo modèle hors du dépôt

- **Décision** : `video modele/` est ignoré par git ; seules les captures recadrées (`Références/captures/`) sont versionnées.
- **Raison** : binaire de 7,7 Mo et contenu tiers. Les captures suffisent comme référence de design.

## 2026-12-14 : s'inspirer de la structure, pas de l'identité

- **Décision** : on reprend l'organisation par onglets et l'ambiance (crème, cartes, pilule noire), mais l'app a son propre nom et sa propre identité.
- **Raison** : une app tierce est un produit tiers.
