# Second Cerveau

App personnelle d'organisation pour **Mac** et **iPhone**, écrite en SwiftUI : journée, tâches, calendrier, règles quotidiennes, Pomodoro, courses et repas, soins, sport, et bientôt notes et budget. Ce que tu coches rapporte de l'**XP** et fait évoluer ton avatar, un petit cerveau. Tout reste **en local** sur l'appareil.

![Écran Aujourd'hui](docs/images/aujourdhui.jpg)

| Focus et progression | Règles journalières | Thème « Nuit » | Sur iPhone |
|---|---|---|---|
| ![Focus](docs/images/focus.jpg) | ![Règles](docs/images/regles.jpg) | ![Thème Nuit](docs/images/theme-nuit.jpg) | ![iPhone](docs/images/iphone-focus.jpg) |

| Courses | Soins | Sport | Suivi sportif | Séance sur iPhone |
|---|---|---|---|---|
| ![Courses](docs/images/courses.jpg) | ![Soins](docs/images/soins.jpg) | ![Sport](docs/images/sport.jpg) | ![Suivi](docs/images/sport-suivi.jpg) | ![Séance](docs/images/iphone-seance.jpg) |

## Fonctionnalités

| Onglet | État | Contenu |
|---|---|---|
| **Aujourd'hui** | ✅ | Progression du jour (galets par catégorie), niveau et XP du jour, semaine, programme, suivis, eau / humeur / énergie, habitudes avec série, rappels, règles du jour, événements à venir |
| **Focus** | ✅ | Avatar cerveau (niveau, titre, état), Pomodoro, XP du jour et de la semaine, titres, évolution, thèmes bonus |
| **Travail** | ✅ | Tâches par jour ou par semaine, priorités, heure facultative, tâches en retard, 7 prochains jours |
| **Calendrier** | ✅ | Grille du mois, détail du jour, temps forts du mois |
| **Règles** | ✅ | Règles journalières personnelles en checklist, série de jours respectés, historique mensuel |
| **Courses** | ✅ | Repas de la semaine (recettes ou aliments à la main), quantités selon le nombre de personnes, liste générée, stock de la maison déduit, historique des courses |
| **Soins** | ✅ | Routines matin / soir / cheveux étape par étape (mode pas à pas), type de jour (exfoliation, rétinol…), produits avec niveau et badge « à racheter » |
| **Sport** | ✅ | Planning avec jours de repos, modèles de séance, séance chronométrée avec saisie des séries, séances non effectuées, historique, séances libres, statistiques, évolution des performances, pas |
| Carnet | 🔜 | Pages de notes, écriture manuscrite |
| Cerveau | 🔜 | Capture rapide, notes liées, tags, recherche |
| Budget | 🔜 | Revenus, factures, dépenses par catégorie |

**Personnalisation** (menu du thème en haut à droite > « Personnaliser… », ou `⌘,` sur Mac) : 6 thèmes intégrés, 4 thèmes bonus à débloquer, éditeur de thème (couleurs, arrondis, police, style des cartes) et changement automatique de thème selon des plages horaires.

<img src="docs/images/personnalisation.jpg" alt="Personnalisation" width="600">

### Gamification

- **XP** : chaque règle, habitude, suivi, bloc du programme, tâche, objectif d'eau, minute de Focus, séance de sport, objectif de pas ou routine de soins complète rapporte de l'XP. Une journée de règles respectée et les séries de 7, 30, 100 et 365 jours donnent des bonus. L'XP est calculée à partir de ce qui est coché : décocher la retire, mais un jour difficile ne fait jamais perdre l'XP déjà gagnée.
- **Niveaux et titres** : il faut 100 XP de plus à chaque niveau (niveau 2 = 100 XP, 5 = 1 000, 10 = 4 500). 11 titres, de « Neurone curieux » à « Cerveau cosmique ».
- **Avatar** : le cerveau change de forme avec le niveau (Graine, Éveillé, Lumineux, Sage, Cosmique). Son expression suit la régularité des derniers jours : rayonnant, en forme, fatigué ou épuisé.
- **Pomodoro** : 25 / 5 / 15 min par défaut, réglables. Le minuteur continue quand on change d'onglet ou qu'on ferme l'app, et une notification signale la fin. Un mini-minuteur reste visible dans la barre du haut.
- **Thèmes bonus** : Aurore (niveau 3), Forêt (6), Or (10) et Cosmos (15).

Le cerveau en haut à gauche, entouré de l'anneau de progression du niveau, ouvre l'onglet Focus.

Le temps d'écran n'est pas utilisé. L'API d'Apple est réservée à l'iPhone, demande un compte développeur payant et une autorisation d'Apple pour l'app.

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
| `-tab <onglet>` | Ouvre un onglet : `today`, `focus`, `work`, `calendar`, `rules`, `groceries`, `selfCare`, `fitness`, `notebook`, `brain`, `money` |
| `-settings` | Ouvre la personnalisation au lancement |
| `-pomodoro` | Démarre une session de Focus au lancement |
| `-levelup` | Affiche la célébration de passage de niveau, pour vérifier son rendu |
| `-section <nom>` | Ouvre une section : Courses `week`, `list`, `recipes`, `stock`, `history` ; Sport `planning`, `templates`, `history`, `stats` |
| `-sheet <nom>` | Ouvre une fiche : Soins `routine`, `cycle`, `guided` ; Sport `session`, `running`, `plan`, `steps`, `template` (avec `-section templates`) |

Avec `-inMemory`, le niveau et l'état du Pomodoro ne sont pas enregistrés non plus. Les données d'exemple ne débloquent donc pas de thème bonus dans tes vrais réglages.

Sans argument, un écran Aujourd'hui vide propose aussi un bouton **« Charger un exemple »**. Attention : sans `-inMemory`, ces exemples sont enregistrés dans tes données.

### Tests unitaires

```bash
make test
```

Les tests ([Swift Testing](https://developer.apple.com/xcode/swift-testing/)) couvrent la logique pure :
- les plages horaires des thèmes et le verrouillage des thèmes bonus ;
- le suivi des règles (séries, jours respectés, taux de réussite) ;
- la liste de courses (quantités par personne, conversions d'unités, stock déduit) ;
- le type de jour des soins et les étapes qui s'appliquent ;
- le sport (séances non effectuées, jours de repos, statistiques par semaine, meilleures performances, chrono) ;
- le calcul de l'XP, les niveaux, les titres et la vitalité de l'avatar ;
- le minuteur Pomodoro. Les lignes `com.apple.linkd.autoShortcut` qui peuvent s'afficher pendant les tests sont des messages système sans conséquence.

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

Les pas sont saisis à la main pour l'instant (pas de lecture de l'app Santé).

Le choix du thème, le dernier niveau atteint et l'état du Pomodoro sont propres à chaque appareil. Les thèmes créés, les plages horaires et les sessions de Focus sont stockés avec les autres données.

## Structure du projet

```
project.yml              Définition du projet Xcode (XcodeGen)
Makefile                 Commandes de développement
SecondCerveau/
  App/                   Point d'entrée, navigation, onglets
  DesignSystem/          Thèmes, plages horaires, composants, avatar cerveau
  Models/                Modèles SwiftData
  Features/              Un dossier par onglet (Today, Focus, Work, Calendar, Groceries, SelfCare, Fitness, Rules, Settings…)
  Support/               Logique pure : dates, règles, XP et niveaux, Pomodoro, courses, soins, sport ; données d'exemple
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
- [Gamification](Memoire/Gamification.md)
