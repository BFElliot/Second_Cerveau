---
tags: [référence, analyse, ui]
source: "video modele/Exemple_1.mov"
date: 2026-12-14
---

# Analyse de la vidéo modèle

Source : `video modele/Exemple_1.mov`, vidéo verticale de 12 s (720×1280, 30 fps), un MacBook filmé.
L'app montrée est un **produit tiers**, présenté dans une vidéo publiée sur les réseaux sociaux. On s'inspire de sa **structure** et de son **ambiance**, sans reprendre son nom, son identité ni ses contenus. Voir [[Design system]] et [[Décisions]].

Captures : dossier local `Références/captures-privees/`, **non versionné** (contenu tiers, jamais publié sur GitHub). Les images ci-dessous ne s'affichent donc que dans le coffre local.

## Structure globale

- Fenêtre macOS unique, barre du haut :
  - **gauche** : avatar rond (illustration de galets empilés) ;
  - **centre** : barre d'onglets en pilule : `Today · Work · Calendar · Groceries · Self-care · Fitness · Notebook · Money · Rules`. L'onglet actif est une **pilule noire, texte blanc gras** ;
  - **droite** : `EN` (langue), `Light` (thème), `Synced` (état de la synchro).
- Le contenu est fait de **cartes arrondies givrées** sur un fond crème clair.
- Bouton `+` noir rond en haut à droite des vues pour ajouter.
- Texte d'aide discret en bas : *« Tap a circle to tick. The dots button edits, moves, copies or deletes anything. »* Chaque ligne a donc un rond à cocher et un menu `…`.

## 1. Today (tableau de bord du jour)

![[01-today-haut.jpg]]
![[02-today-bas.jpg]]

- **Carte héros** : grand nom du jour (« Saturday »), sous-titre « Dec 5 · Home day » (type de journée), **illustration de galets 3D empilés** dont les couleurs représentent la progression par catégorie, **grand pourcentage (80 %)** et légende par catégorie : Trackers 9/11, Work 2/4, Wellness 15/21, Schedule 15/15.
- **Navigation semaine** : `‹ Nov 30 – Dec 6 ›` + bouton `Today`.
- **Bande de 7 jours** : cartes Mon…Sun avec le numéro dans un **anneau de progression** ; jour actif = carte noire.
- **Rangée résumé** (3 colonnes, chacune avec % et barre) :
  - Work 50 % : « 2 of 4 done », liste des tâches (barrées quand faites), `Open →` ;
  - Fitness 100 % : Yoga 6:20 am · 30 min, Gym 8:30 am · 60 min ;
  - Self-care 68 % : Morning skin, Night skin, Hair avec compteurs.
- **Bas de page** (3 colonnes) :
  - **Schedule du jour** (15/15) : timeline heure + activité + note (« Wake: lamp on, wash face », « Pranayama + yoga », « Skincare », « Gym », « Chores », « Breakfast », « Work »…), coches vertes ;
  - **Trackers** (5/5) : compléments et habitudes cochables (Magnesium, Vitamin D, B12, Read a book), **Eau** (« 2 of 8 glasses », icônes gouttes), **Humeur** (Heavy / Low / Okay / Good / Bright), **Énergie** (1 à 5) ;
  - **Coming up** (7 prochains jours, lien vers Calendar), **Reminders** (« restent chaque jour jusqu'à ce que tu les coches »), **Habits** (Up at 6:00, Lamp or daylight 20 min, Skincare, Phone away by 9 pm, In bed by 10 pm), avec **7 pastilles** pour la série de la semaine.

## 2. Work (tâches)

![[03-work.jpg]]

- Bascule `Day / Week`, navigation `‹ Monday, Dec 7 ›`.
- **Today's agenda** (0/1 done) : champ « Add a task », heure (9:00) + AM/PM, **priorité** en puces `High` (rouge) / `Medium` (jaune) / `Low` / `None`, gros bouton noir `Add task`.
- Sections par créneau : « Anytime » → tâche avec pastille de priorité et statut `To do`.
- Colonne droite :
  - **Carried over** : tâches non faites des jours précédents, bouton `Move all to today` et `Today` par ligne ;
  - **Next 7 days**.

## 3. Calendar

![[04-calendar.jpg]]

- `‹ December 2026 ›` + `This month`, bouton `+`.
- Grille mensuelle lundi→dimanche, cases arrondies, événements en étiquettes (« Office day », « team meeting at 10a… »), aujourd'hui = rond noir.
- Section **« This month's highlights »** sous la grille.

## 4. Groceries (courses + repas)

![[05-groceries.jpg]]

- **Lists** (gauche) : listes datées (« Thu, Dec 3 – Grocery trip with Art », 0/2), `+`.
- **Détail de la liste** : « Add item » + `Qty` + `Add`, articles cochables avec quantité.
- **Meals this week** : navigation semaine, 7 colonnes jour, créneaux repas (First meal / Lunch / Dinner, « Tap to plan »), `+ Meal`, bouton **`Copy last week`**.

## 5. Self-care (routines beauté)

![[06-self-care.jpg]]

- Segment `Routine / Products (40)` : un inventaire de produits existe.
- « Saturday, Dec 5 · *Recovery · wash day* » + `Rename day` : **chaque jour a un type** (Exfoliate night, Needle night, Retinol night, Recovery…), affiché sous chaque carte de la bande semaine.
- 3 colonnes de routines : **Morning skin** 4/6, **Night skin** 3/4, **Hair** 6/9.
  - Étape = produit + note (« Rinse off », « Damp lengths », « 1-2 pumps »), badge orange **`to buy`**, bouton **⇄** (remplacer le produit), état fait / sauté (✕ rouge).
  - `+ Add step`.

## 6. Fitness

![[07-fitness.jpg]]

- Navigation semaine `‹ Dec 7 – Dec 13 ›`.
- Héros : **Workouts this week 0/5**, « Goal: 5 a week », « Planned 0/7 done » ; stats : Total time, Week streak, Active days, Steps.
- **Workout log** : tableau Jour / Activité (+ « Planned ») / Heure / Durée / Notes / ✓ / `+` ; `Edit types`.
- **Today's workouts**.
- **Carte sombre « Training days »** : calendrier du mois, ronds verts pleins = fait, légende Done / Planned / Missed, « 5 workouts · 2h30m · +5 vs last month ».

## 7. Notebook

![[08-notebook.jpg]]

- **Pages** (gauche) : liste datée avec aperçu, `+`.
- Éditeur avec **modes `Type / Pencil / Marker / Eraser`** : texte **et écriture manuscrite**.
- Barre : H1, H2, Aa, B, I, U, S, listes, séparateur, couleur, surligneur, effacer le format, image, pièce jointe, `…`, annuler / rétablir.
- Page blanche type papier.

## 8. Money (budget)

![[09-money.jpg]]

- `Month / Week`, `‹ December 2026 ›`.
- Héros : **« Left this month $1,120 »**, « Income $6,700 – spent $5,580 » ; tuiles par personne (revenus) + Bills + Spending ; **barre empilée par catégorie** (Groceries, Rent, Gas, Bills & subscriptions, Left).
- **Spending** : montant, « What for (optional) », date, catégories en puces (Groceries, Rent, Gas, Bills & subscriptions, Loans & credit cards, Fun & entertainment, Clothes, Other), `Add expense`.
- **Monthly bills** : factures avec échéance et case « payé ».
- **Income** : salaires par personne avec date.
- **Where it went** : répartition par catégorie.
- Budget de couple : les revenus sont attribués à deux personnes.

## 9. Rules

Jamais ouvert dans la vidéo. Hypothèse : liste de règles ou principes personnels. **À définir** (voir [[Questions ouvertes]]).
