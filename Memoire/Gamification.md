---
tags: [gamification, conception]
statut: v1 (squelette)
---

# Gamification

Idée de départ : un aspect jeu vidéo. On gagne de l'**XP** en faisant ce qui sert nos objectifs (règles, bien-être, sport…), on monte de **niveau**, on gagne des **titres**, et un **avatar cerveau** évolue avec le niveau et réagit à notre état du moment. Un onglet **Focus** réunit l'avatar et un **Pomodoro**.

Décisions liées : [[Décisions]] (2026-12-14, gamification). Suite par onglet : [[Backlog des onglets]].

## Principes

1. **L'XP ne se perd jamais.** Monter de niveau doit rester motivant ; un mauvais jour ne retire rien.
2. **Ce qui va moins bien se voit sur l'avatar**, pas dans l'XP : son **état** (vitalité) baisse, puis remonte dès qu'on se reprend.
3. **L'XP est recalculée à partir des données.** Décocher une tâche retire son XP, et on ne peut pas « farmer » en cochant et décochant. Ajuster un barème recalcule tout l'historique.
4. Pas de temps d'écran pour l'instant (choix du 2026-12-14). L'API d'Apple ne marche que sur iPhone, exige un compte payant et une approbation d'Apple, et ne prévient qu'au passage d'un seuil.

## Gagner de l'XP

| Action | XP |
|---|---|
| Règle cochée | 10 |
| Journée de règles respectée (bonus) | 30 |
| Série de règles qui atteint 7 / 30 / 100 / 365 jours | 100 / 300 / 1 000 / 3 000 |
| Habitude cochée | 8 |
| Suivi coché | 4 |
| Bloc du programme coché | 4 |
| Tâche faite (priorité aucune / basse / moyenne / haute) | 5 / 8 / 12 / 15 |
| Objectif d'eau du jour atteint | 10 |
| Session Focus terminée | 1 par minute de concentration (25 min = 25 XP) |

À venir avec les onglets (voir [[Backlog des onglets]]) : séance de sport, routine de soins complète, repas planifiés, note capturée dans Cerveau, budget respecté…

## Niveaux

- Seuil cumulé du niveau *n* : **50 × n × (n − 1)** XP. Niveau 2 = 100 XP, 3 = 300, 5 = 1 000, 10 = 4 500, 20 = 19 000.
- Avec environ 150 XP par jour, on atteint le niveau 10 en un mois et le niveau 20 en quatre mois.

## Titres

| Niveau | Titre |
|---|---|
| 1 | Neurone curieux |
| 2 | Synapse en éveil |
| 4 | Esprit organisé |
| 6 | Apprenti stratège |
| 8 | Gardien des habitudes |
| 10 | Architecte du quotidien |
| 13 | Maître du focus |
| 16 | Sage serein |
| 20 | Cerveau lumineux |
| 25 | Esprit légendaire |
| 30 | Cerveau cosmique |

## Avatar : le cerveau

Dessiné en code (vectoriel), il s'adapte donc à chaque thème. Deux axes :

**Forme, selon le niveau**

| Stade | Niveaux | Apparence |
|---|---|---|
| Graine | 1–3 | Petit, rose pâle, peu de plis, grands yeux |
| Éveillé | 4–7 | Plus de plis, plus rosé |
| Lumineux | 8–12 | Halo lumineux et étincelles |
| Sage | 13–19 | Aura et neurones en orbite |
| Cosmique | 20+ | Couronne et aura étoilée |

**Humeur, selon l'état (vitalité de 0 à 100)**

| État | Vitalité | Expression |
|---|---|---|
| Rayonnant | 80+ | Grand sourire, étincelles |
| En forme | 60–79 | Sourire |
| Fatigué | 40–59 | Yeux mi-clos, bouche neutre |
| Épuisé | < 40 | Petit nuage au-dessus, triste, couleurs ternes |

**Calcul de la vitalité** (sur les derniers jours), partant de 60 (un profil neuf est « En forme ») :
- règles d'hier respectées : +15, hier manqué : −10 ;
- progression des règles aujourd'hui : jusqu'à +15 ;
- habitudes du jour : jusqu'à +15 ;
- minutes de Focus du jour : jusqu'à +15 (au maximum à 50 min) ;
- série de règles en cours : +1 par jour, jusqu'à +10 ;
- chaque jour de règles manqué parmi les 3 derniers (hors aujourd'hui) : −8.

## Onglet Focus

- **Avatar** en grand : niveau, titre, barre d'XP, état et message, XP du jour.
- **Pomodoro** : 25 min de focus, 5 min de pause courte, 15 min de pause longue toutes les 4 sessions. Démarrer / pause / passer / réinitialiser, intitulé facultatif (« sur quoi je me concentre »), notification à la fin. Le minuteur continue quand on change d'onglet ou qu'on ferme l'app.
- **Gains d'XP** : détail du jour par source, et les 7 derniers jours.
- **Titres** et **thèmes à débloquer**.
- Mini-minuteur dans la barre du haut quand une session tourne.

## Thèmes bonus

Les 6 thèmes actuels restent libres. Thèmes exclusifs débloqués par niveau :

| Niveau | Thème |
|---|---|
| 3 | Aurore |
| 6 | Forêt |
| 10 | Or |
| 15 | Cosmos |

## Idées pour plus tard

- Succès / badges ponctuels (première semaine parfaite, 100 sessions Focus…).
- Accessoires d'avatar à débloquer (lunettes, écharpe, chapeau).
- Défis de la semaine (ex. 5 sessions Focus) avec bonus d'XP.
- Temps d'écran réel via l'API Apple, si un compte payant est pris un jour.
