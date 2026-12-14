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

- **Décision** : `video modele/` est ignoré par git, tout comme les captures recadrées de la vidéo (`Références/captures-privees/`, voir la décision « dépôt public » plus bas).
- **Raison** : binaire de 7,7 Mo et contenu tiers. Les captures suffisent comme référence de design.

## 2026-12-14 : s'inspirer de la structure, pas de l'identité

- **Décision** : on reprend l'organisation par onglets et l'ambiance (crème, cartes, pilule noire), mais l'app a son propre nom et sa propre identité.
- **Raison** : l'app de la vidéo est un produit tiers.

## 2026-12-14 : SwiftUI natif + synchro iCloud

- **Décision** : une seule app **SwiftUI** multiplateforme (macOS + iOS), données en **SwiftData**, synchro **iCloud (CloudKit)**.
- **Raison** : rendu natif sur les deux appareils, un seul code, synchro sans serveur à maintenir.
- **Conséquences** :
  - un compte Apple Developer payant est nécessaire pour activer iCloud et installer durablement sur l'iPhone ;
  - modèles compatibles CloudKit : propriétés optionnelles ou avec valeur par défaut, pas de contrainte d'unicité, relations optionnelles ;
  - tant que l'entitlement iCloud n'est pas configuré, les données restent locales (`cloudKitDatabase: .automatic`).
- Projet généré avec **XcodeGen** (`project.yml`) ; le `.xcodeproj` est régénéré et non versionné.

## 2026-12-14 : périmètre = 9 onglets + espace « Cerveau »

- **Décision** : les 9 onglets de la vidéo (Today, Work, Calendar, Groceries, Self-care, Fitness, Notebook, Money, Rules) **plus** un 10e espace de connaissances : capture rapide, notes liées par `[[liens]]`, tags, recherche globale.
- **Raison** : faire un vrai « second cerveau », pas seulement un planner.

## 2026-12-14 : esthétique de la vidéo + personnalisation

- **Décision** : style de la vidéo par défaut, plus un module **Personnalisation** :
  - thèmes modifiables (couleurs, arrondis, typographie) et thèmes créés par l'utilisateur ;
  - **plages horaires** : un thème s'applique automatiquement selon l'heure (et les jours choisis).
- **Raison** : demande explicite, pour adapter l'app à l'envie du moment ou au moment de la journée.

## 2026-12-14 : navigation iPhone en pilules

- **Décision** : sur iPhone comme sur Mac, une barre d'onglets en pilules en haut ; sur iPhone elle défile horizontalement.

## 2026-12-14 : interface en français

- **Décision** (par défaut, à confirmer) : libellés en français, textes centralisés dans un String Catalog pour ajouter l'anglais plus tard (le bouton `EN` de la vidéo).

## 2026-12-14 : projet en local uniquement (remplace « synchro iCloud »)

- **Décision** : pas de synchro iCloud pour l'instant. Données SwiftData stockées sur chaque appareil (`cloudKitDatabase: .none`).
- **Raison** : demande explicite, pour avancer sans compte Apple Developer payant.
- **Conséquences** : badge « Local / Synchro » retiré de la barre du haut. Les modèles restent compatibles CloudKit (propriétés optionnelles ou avec valeur par défaut), donc une synchro pourra être ajoutée plus tard sans migration.

## 2026-12-14 : onglet Règles = règles journalières personnelles

- **Décision** : l'onglet **Règles** définit des objectifs quotidiens sous forme de checklist. Une journée est **respectée** quand toutes ses règles sont cochées. La page Aujourd'hui affiche le suivi (série en cours, nombre total de jours respectés).
- Une règle ne compte qu'à partir du jour de sa création et jusqu'à son archivage, pour que l'historique ne change pas quand on ajoute ou retire une règle.

## 2026-12-14 : thèmes figés jusqu'à la gamification

- **Décision** : les thèmes restent tels quels. Ils seront revus avec la partie **gamification**, qui sera présentée plus tard.

## 2026-12-14 : nom confirmé

- **Décision** : « Second Cerveau » est conservé pour l'instant.

## 2026-12-14 : dépôt GitHub public, historique nettoyé

- **Décision** : le dépôt est **public**. Rien de tiers ni de personnel ne doit y être publié.
- **Actions** (historique local réécrit avec `git filter-repo` avant le premier envoi) :
  - les 9 captures de l'app de la vidéo sont retirées de tout l'historique et gardées en local dans `Références/captures-privees/` (ignoré par git) ;
  - le nom de l'app tierce, le compte de son autrice et les détails personnels tirés de son écran sont retirés des notes ;
  - les commits utilisent l'adresse **noreply de GitHub** au lieu de l'e-mail 42, et ce dépôt est configuré pour la garder ;
  - les commits nettoyés sont rattachés au commit initial de GitHub : l'envoi est un simple ajout, sans écrasement.
- Sauvegarde de l'historique d'avant nettoyage : bundle git local, hors du dépôt.

## 2026-12-14 : gamification v1

- **Décision** : XP, niveaux, titres, avatar **cerveau évolutif**, onglet **Focus** (avatar + Pomodoro), **thèmes bonus** débloqués par niveau. Détail : [[Gamification]].
- **Pas de temps d'écran** pour l'instant : l'API d'Apple ne marche que sur iPhone, exige un compte payant et une approbation d'Apple.
- L'XP ne se perd jamais ; ce qui va moins bien fait baisser l'**état** de l'avatar.
- L'XP est **calculée à partir des données** (pas de journal d'XP séparé) : cohérente quand on décoche, sans triche possible.

## 2026-12-14 : gamification v1, choix de mise en œuvre

- Le **cerveau en haut à gauche ouvre l'onglet Focus**. La personnalisation passe par le menu du thème (« Personnaliser… ») et `⌘,` sur Mac.
- **Vitalité de départ à 60** (au lieu de 50) : un profil neuf est « En forme ».
- Chaque passage de niveau n'est **fêté qu'une fois**.
- Les données de démo (`-inMemory`) **n'enregistrent ni niveau ni minuteur** : elles ne débloquent pas de thème bonus pour de vrai.
