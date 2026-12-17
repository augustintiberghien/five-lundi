# Five Lundi — Passation

Pour reprendre le projet sans tout relire. État au **17 décembre 2026**. Règles actives : `CLAUDE.md` ; détail par
sujet : `docs/ref/` ; soirées : `docs/journal.md` ; leçons : `docs/LEARNINGS.md`.

## En une minute
Site d'un five du lundi soir (Urban, 21h30) : inscriptions, compo équilibrée automatiquement, feuille de match,
vote de l'homme du match, stats, articles. Un seul `index.html` (~0,9 Mo, pas de build) sur GitHub Pages, Supabase
pour le vivant, GitHub Actions pour figer la compo et enregistrer le score. Liens perso (un jeton par joueur) et
notifications push en place depuis décembre 2026.

## Où en est la saison
- 26-27 : 16 journées (s18 → s33). Dernière : **s33, 14 décembre, 10-7 blanc**, homme du match Ibrahima, article
  et trois focus publiés.
- Créneaux ouverts : `ins_dec_21`, `ins_dec_28`, sans contrainte `together`. `SEASON_RESUME` à `null`.

## Ce qui tourne tout seul
| Quand (Paris) | Quoi | Comment |
|---|---|---|
| dès 10 inscrits | compo publiée et tenue à jour | `syncSharedTeams` → `slot_sessions` |
| 21h30 | compo figée en entrée `SESSIONS` | `lock-session.yml` (crons + `trigger-lock` déclenché par le site) |
| 22h30 | saisie du score, vote ouvert | carte du joueur (lien perso) |
| score saisi | score + stats, commit « Auto : » | `submit-score` → `set-score.yml` |
| lendemain 22h30 ou 10 voix | vote clos | front |
| en continu | notifications | triggers Supabase, `push-send`, `push-watch` |
| dimanche 18h41 | répétition à blanc, issue si un maillon casse | `rehearsal.yml` |

## Ce qui reste manuel
1. L'article (`ARTICLES['sNN']` + `publishedAt`) et les focus, une fois l'homme du match connu (procédure :
   `docs/ref/presse-et-articles.md`).
2. Le journal (`docs/journal.md`) après chaque match.
3. Le niveau de chaque nouvel invité (`Invité` est un nom partagé).
4. Les tournois (promotion manuelle).
5. Si 21h30 passe sans session : `workflow_dispatch` de « Lock session du lundi 21h30 ».

## Outils
| Outil | Usage |
|---|---|
| `republish_compo.py <slot> [--dry-run] [--blue <joueur>]` | régénérer une compo publiée (après merge, avant 21h30) |
| `flip_slot_colors.py <slot> [--dry-run]` | mêmes équipes, couleurs échangées |
| `cancel-slot.yml` (`cancel_slot.py`) | annuler un créneau |
| `deploy-functions.yml` | redéployer les Edge Functions (tout ou rien) |
| `push-setup.yml` | appliquer une migration (`migration_file`), clés VAPID |
| `scripts/check_index.js` | contrôle d'`index.html` (hook `pre-push`, `check.yml`, répétition) |
| `rehearsal.yml` (`rehearsal.py`) | répétition du dimanche ; `REHEARSAL_DATE` pour un autre lundi |

`archive/` : déjà appliqué, ne pas relancer. Liens perso : générés dans l'éditeur SQL de Supabase uniquement.

## Points ouverts
- **Biais blanc** : 14 victoires blanches sur 16 depuis la reprise, non expliqué par les notes. Demander au groupe
  qui porte les chasubles, qui choisit le côté et qui engage, avant de toucher à l'algorithme.
- Couleur annoncée après désistement : tient ~90 % du temps (`_anchorColors`). La rendre stricte : front **et**
  `lock_session.py` ensemble.
- Vote corrigeable tant que le scrutin est ouvert : non fait (vérifier la RLS de `votes`).
- `slot_sessions` inscriptible en anon : une compo forgée peut déclencher un push.
- Fausses pubs : ~25 au maximum avant de passer la rangée de points en compteur.
- Données (`SESSIONS`, stats) dans `index.html` : migration vers Supabase envisagée pour la trêve de juillet.

## Projet parallèle
`mobile/` : application React Native (vision `mobile/VISION.md`, backlog `docs/ref/mobile.md`).
