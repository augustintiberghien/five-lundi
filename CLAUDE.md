# Five Lundi — Index

Site du five du lundi soir (Urban, 21h30) : un seul `index.html` (~0,9 Mo, pas de build) sur GitHub Pages,
Supabase pour le vivant, GitHub Actions pour le lock et le score. Ici, les règles actives seulement :
**le détail est dans `docs/`, lire la fiche du sujet avant d'y toucher** (récits complets d'avant le
17 décembre 2026 : `git show 8ec84cb^:CLAUDE.md`).

## Où lire quoi
| Sujet | Fiche |
|---|---|
| Dépôt, stack, photos, architecture d'`index.html`, conventions de session | `docs/ref/socle.md` |
| Compo, `_genBalancedTeams`, `together`, couleurs, lock 21h30, `republish_compo.py` | `docs/ref/compo-et-lock.md` |
| Score, vote MVP, Edge Functions, répétition du dimanche | `docs/ref/score-et-vote.md` |
| Saisons, Stats, Joueurs, atterrissage, compte à rebours, haut de page | `docs/ref/vues.md` |
| Presse, articles, focus, « À la une », fausses pubs | `docs/ref/presse-et-articles.md` |
| Liens perso, admin, carte du joueur, profils | `docs/ref/joueurs-connectes.md` |
| Notifications push | `docs/ref/push.md` |
| Sessions jouées, compos, récits des soirées | `docs/journal.md` |
| Leçons condensées · passation · surnoms et ton | `docs/LEARNINGS.md` · `docs/HANDOFF.md` · `docs/contexte_groupe.md` |
| App mobile (projet parallèle) | `docs/ref/mobile.md` |

## Livrer un changement
- Pas de push direct sur `main` (403) : commit → push sur la branche de la session → PR et merge squash par
  `gh api repos/augustintiberghien/five-lundi/pulls` → `git fetch origin main && git rebase origin/main`.
- **Rebaser avant d'écrire** : le lundi soir `main` reçoit deux commits automatiques (lock, score). Une branche
  de la veille effacerait la session et le score.
- `index.html` s'édite par scripts Python (lignes trop longues pour un Read). Avant de pousser :
  `node scripts/check_index.js index.html` (aussi en hook `pre-push` et sur chaque PR).
- Aucune image en base64 : photo réduite à ~240 px dans `img/joueurs/`, chemin dans `PLAYER_PHOTOS`.
- Dépôt **public** : surnoms seulement ; jamais de jeton, de lien perso, d'anecdote privée.

## Règles qui cassent le lundi soir si on les oublie
- **Compo figée à 21h30** : ne jamais modifier `players` d'une entrée `SESSIONS`, ni regénérer après le lock.
  Lock en retard → `workflow_dispatch` de « Lock session du lundi 21h30 », **jamais une compo tapée de mémoire**.
  Les places (gardien compris) ne sont jamais un sujet : seules comptent la répartition et les couleurs.
- **Changer une règle ou une note ne recalcule rien** : la compo `slot_sessions` est reprise tant que les dix
  titulaires sont les mêmes. Après merge et avant 21h30 : `republish_compo.py <slot> [--dry-run]`.
- **Dates** : toujours `_matchDayFromLabel()` (libellés décorés) ou `_bareSessionDay()` (dates de `SESSIONS`),
  jamais `split(' ')`. Heures : `_parisNow()` des deux côtés d'une comparaison, testé sous plusieurs `TZ`.
- **Une soirée déborde sur le lendemain** : la fin se mesure à la deadline du vote (22h30 le lendemain),
  jamais au changement de journée.
- **`lock_session.py` rejoue le bloc `/* ── AUTO-TEAM BALANCING ── */` dans node** : tout helper de l'algo
  doit y vivre ou être ajouté à sa liste d'extraction. Orientation des couleurs par `_halfHash`, jamais au hasard.
- **`_computeStats(null)` doit égaler `PLAYER_STATS` / `PAIR_STATS`** ; les tournois restent dans `update_stats.py`.
- **Edge Function** : ne jamais relayer le statut d'une API tierce dans `new Response` (204 → 500).
  `deploy-functions.yml` déploie tout d'un bloc : une fonction qui échoue bloque les autres.

## Après un score
Demander la compo exacte si elle n'a pas été confirmée. `SESSIONS` (`score`, `scoreWinner` `'A'`/`'B'`), puis
`update_stats.py`. Ne toucher ni `players` ni `PLAYER_NOTES`. Ajouter la ligne au tableau de `docs/journal.md`.
La saisie normale passe par le site (lien perso) → `submit-score` → `set-score.yml`. Ce workflow recalcule ensuite les
compos publiées des créneaux à venir (`republish_open_slots.py`) ; un score saisi à la main : lancer ce script.

## Articles
Relire `docs/contexte_groupe.md`, demander le film du match et les échanges d'avant-match, attendre l'homme du
match. Vocabulaire de sport (« le cinq blanc / bleu », jamais « la Blanche »), drôle sans être cruel. Renseigner
`ARTICLES[id].publishedAt`. Toute phrase prêtée à un vrai joueur (pubs, focus) est validée par l'utilisateur.
Exception : la tâche du mardi publie les focus sans relecture, sans citation inventée (`presse-et-articles.md`).

## Code et design
- Une seule définition par règle (pas de copie locale), jamais deux globales du même nom, jamais une locale `_me`.
- Largeur unique 480 px sur ordinateur ; vérifier à 320 et 390 px dans Chromium **avec les vraies polices**.
- Nouvelle vue plein écran : l'ajouter à `_visibleViewTab()` et aux masquages des autres `show*`.
- Tout `:hover` va dans `@media (hover:hover) and (pointer:fine)` (sur iPhone il reste collé après un toucher).
  Titre de section : le modèle « À la une » (capitales, or, filet), libellé utile ≥ 11 px, cartes sur le vert nuit.
  Détail des revues mobile, chargement et cohérence du 17 décembre 2026 : `docs/ref/vues.md`.
- `Invité` : nom générique, jamais de lien perso, note à revoir à chaque invité. Ne jamais ouvrir le lien perso
  d'un autre joueur : l'ouvrir, c'est l'activer.
