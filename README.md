# Second Cerveau

App personnelle d'organisation pour **Mac** et **iPhone**, écrite en SwiftUI : journée, tâches, calendrier, règles quotidiennes, et bientôt notes, courses, soins, sport et budget. Tout reste **en local** sur l'appareil.

![Écran Aujourd'hui](docs/images/aujourdhui.jpg)

| Règles journalières | Thème « Nuit » | Sur iPhone |
|---|---|---|
| ![Règles](docs/images/regles.jpg) | ![Thème Nuit](docs/images/theme-nuit.jpg) | ![iPhone](docs/images/iphone-regles.jpg) |

## Fonctionnalités

| Onglet | État | Contenu |
|---|---|---|
| **Aujourd'hui** | ✅ | Progression du jour (galets par catégorie), semaine, programme, suivis, eau / humeur / énergie, habitudes avec série, rappels, règles du jour, événements à venir |
| **Travail** | ✅ | Tâches par jour ou par semaine, priorités, heure facultative, tâches en retard, 7 prochains jours |
| **Calendrier** | ✅ | Grille du mois, détail du jour, temps forts du mois |
| **Règles** | ✅ | Règles journalières personnelles en checklist, série de jours respectés, historique mensuel |
| Courses | 🔜 | Listes de courses, repas de la semaine |
| Soins | 🔜 | Routines matin / soir / cheveux, produits |
| Sport | 🔜 | Objectif hebdomadaire, journal d'entraînement |
| Carnet | 🔜 | Pages de notes, écriture manuscrite |
| Cerveau | 🔜 | Capture rapide, notes liées, tags, recherche |
| Budget | 🔜 | Revenus, factures, dépenses par catégorie |

**Personnalisation** (avatar en haut à gauche, ou `⌘,` sur Mac) : 6 thèmes intégrés, éditeur de thème (couleurs, arrondis, police, style des cartes) et changement automatique de thème selon des plages horaires.

<img src="docs/images/personnalisation.jpg" alt="Personnalisation" width="600">

## Prérequis

- macOS 15 ou plus récent
- [Xcode](https://apps.apple.com/app/xcode/id497799835) 16 ou plus récent (le projet est développé avec Xcode 27.2)
- [Homebrew](https://brew.sh), pour installer [XcodeGen](https://github.com/yonaskolb/XcodeGen)

Le fichier `SecondCerveau.xcodeproj` n'est **pas versionné** : XcodeGen le génère à partir de [`project.yml`](project.yml). Pour changer un réglage du projet (cible, version, signature…), modifie `project.yml` puis régénère le projet. Les changements faits directement dans Xcode sont perdus à la génération suivante.

## Démarrage rapide

```bash
git clone <url-du-dépôt> SecondCerveau
cd SecondCerveau
make setup          # installe XcodeGen si besoin
make mac-demo       # lance l'app Mac avec des données d'exemple
```

`make` sans argument affiche toutes les commandes.

## Tester en local

### Avec Xcode

```bash
make project                 # génère SecondCerveau.xcodeproj
open SecondCerveau.xcodeproj
```

Dans Xcode, choisis la destination en haut de la fenêtre (**My Mac** ou un simulateur iPhone), puis `⌘R` pour lancer et `⌘U` pour les tests.

Pour démarrer avec des données d'exemple : **Product > Scheme > Edit Scheme… > Run > Arguments**, puis ajoute `-inMemory` et `-demo` (voir [Arguments de lancement](#arguments-de-lancement)).

### En ligne de commande

| Commande | Effet |
|---|---|
| `make mac` | Compile et lance l'app Mac avec **tes vraies données** |
| `make mac-demo` | App Mac avec des données d'exemple en mémoire (rien n'est enregistré) |
| `make iphone` | Compile et lance l'app dans le simulateur iPhone |
| `make iphone-demo` | Simulateur iPhone avec des données d'exemple en mémoire |
| `make test` | Lance les tests unitaires sur Mac |
| `make clean` | Supprime la compilation et le projet généré |

Choisir un autre simulateur ou passer des arguments :

```bash
xcrun simctl list devices available        # simulateurs installés
make iphone-demo SIM="iPhone 16" ARGS="-tab rules"
```

### Arguments de lancement

| Argument | Effet |
|---|---|
| `-inMemory` | Base de données en mémoire : rien n'est lu ni écrit sur le disque |
| `-demo` | Charge des données d'exemple si la base est vide |
| `-tab <onglet>` | Ouvre un onglet : `today`, `work`, `calendar`, `rules`, `groceries`, `selfCare`, `fitness`, `notebook`, `brain`, `money` |
| `-settings` | Ouvre la personnalisation au lancement |

Sans argument, un écran Aujourd'hui vide propose aussi un bouton **« Charger un exemple »**. Attention : sans `-inMemory`, ces exemples sont enregistrés dans tes données.

### Tests unitaires

```bash
make test
```

Les tests ([Swift Testing](https://developer.apple.com/xcode/swift-testing/)) couvrent la logique pure : plages horaires des thèmes et suivi des règles (séries, jours respectés, taux de réussite). Les lignes `com.apple.linkd.autoShortcut` qui peuvent s'afficher pendant les tests sont des messages système sans conséquence.

### Installer l'app sur ton iPhone

Un compte Apple gratuit suffit.

1. Dans Xcode, ouvre **Xcode > Settings… > Accounts** et ajoute ton identifiant Apple.
2. Ouvre le projet, sélectionne la cible **SecondCerveau > Signing & Capabilities**, puis choisis ton équipe (« Ton nom (Personal Team) »).
3. Pour que ce réglage survive à la régénération du projet, recopie l'identifiant d'équipe (Build Settings > `DEVELOPMENT_TEAM`) dans `project.yml` :
   ```yaml
   DEVELOPMENT_TEAM: "ABCDE12345"
   ```
   Si Xcode signale que l'identifiant d'app est déjà pris, change aussi `com.ebourdet` dans `project.yml`.
4. Sur l'iPhone, active **Réglages > Confidentialité et sécurité > Mode développeur**, puis branche-le au Mac.
5. Choisis l'iPhone comme destination dans Xcode et lance avec `⌘R`.
6. Au premier lancement, autorise le développeur dans **Réglages > Général > VPN et gestion de l'appareil**.

Avec un compte gratuit, l'app doit être réinstallée depuis Xcode tous les 7 jours.

## Données

Les données sont enregistrées **uniquement sur l'appareil**, avec SwiftData. Il n'y a pas de synchro entre le Mac et l'iPhone pour l'instant.

- **Mac** : `~/Library/Containers/com.ebourdet.SecondCerveau/Data/Library/Application Support/`. Pour repartir de zéro, quitte l'app et supprime ce dossier.
- **iPhone / simulateur** : supprimer l'app efface ses données.

Le choix du thème est propre à chaque appareil. Les thèmes créés et les plages horaires sont stockés avec les autres données.

## Structure du projet

```
project.yml              Définition du projet Xcode (XcodeGen)
Makefile                 Commandes de développement
SecondCerveau/
  App/                   Point d'entrée, navigation, onglets
  DesignSystem/          Thèmes, plages horaires, composants (cartes, pilules, galets…)
  Models/                Modèles SwiftData
  Features/              Un dossier par onglet (Today, Work, Calendar, Rules, Settings…)
  Support/               Dates, données d'exemple, logique de suivi des règles
  Resources/             Icône et couleurs
SecondCerveauTests/      Tests unitaires
Memoire/                 Coffre Obsidian : mémoire du projet
docs/images/             Captures du README
```

## Mémoire du projet

Le dossier [`Memoire/`](Memoire/Accueil.md) est un coffre [Obsidian](https://obsidian.md). Il contient les décisions, la feuille de route, les questions ouvertes et un journal de chaque étape. Pour l'ouvrir : Obsidian > **Ouvrir un dossier comme coffre** > `Memoire`.

- [Feuille de route](Memoire/Roadmap.md)
- [Décisions](Memoire/D%C3%A9cisions.md)
- [Design system](Memoire/Design%20system.md)
