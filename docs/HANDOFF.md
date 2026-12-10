# Five Lundi — Passation

Pour reprendre le projet sans tout relire. État au **10 décembre 2026** (`main` à
`d96cc51`, PR #557). La référence complète reste `CLAUDE.md` ; les leçons condensées
sont dans `docs/LEARNINGS.md`.

---

## En une minute

Site d'un five du lundi soir (Urban, 21h30) : inscriptions, compo équilibrée
automatiquement, feuille de match, vote de l'homme du match, stats, articles façon
journal. Un seul `index.html` (~0,7 Mo, ~8 600 lignes, pas de build) servi par GitHub
Pages, Supabase pour les données vivantes, GitHub Actions pour figer la compo et
enregistrer le score.

## Où en est la saison

- Saison **26-27** en cours : 15 journées jouées (s18 → s32). Dernière : **s32, 7 décembre,
  11-7 pour le cinq blanc**, homme du match Samba. Article publié (8 décembre), plus un
  focus « Henri, le gardien qui marque ».
- Créneaux ouverts : **14, 21 et 28 décembre** (`ins_dec_14`, `ins_dec_21`, `ins_dec_28`).
  Aucun ne porte de contrainte `together`.
- `SEASON_RESUME` est à `null` (pas de trêve en cours).

## Ce qui tourne tout seul chaque lundi

| Heure (Paris) | Quoi | Comment |
|---|---|---|
| dès 10 inscrits | compo publiée et tenue à jour | `syncSharedTeams` → table `slot_sessions` |
| 21h30 | compo figée en entrée `SESSIONS` | `lock-session.yml` (crons + déclenchement par le site via `trigger-lock`) |
| 22h30 | formulaire de score, vote ouvert | front |
| saisie du score | score + stats recalculées, commit « Auto : » | `submit-score` → `set-score.yml` → `set_score.py` + `update_stats.py` |
| 22h30 le lendemain (ou 10 voix) | vote clos | front |
| débrief | article (+ focus éventuel) | **à la main**, par Claude, à la demande |

## Ce qui reste manuel

1. **L'article du match** dans `ARTICLES['sNN']` (avec `publishedAt`), une fois l'homme du
   match connu. Demander le film du match. Faire valider tout focus avant publication.
2. **Mettre à jour `CLAUDE.md`** : table « Sessions existantes » et bloc « Joueurs actifs »
   après chaque match.
3. **Notes de l'Invité** : à redemander pour chaque invité (nom générique partagé).
4. **Tournois** (4 équipes) : promotion manuelle, ni le lock ni les outils ne les gèrent.
5. **Si 21h30 passe sans session figée** : `workflow_dispatch` sur « Lock session du lundi
   21h30 ». Jamais de compo retapée de mémoire.

## Outils en service

| Outil | Usage |
|---|---|
| `republish_compo.py <slot> [--dry-run] [--blue <joueur>]` | forcer la régénération après un changement de règle, de notes ou de `together` (après merge, avant 21h30) |
| `flip_slot_colors.py <slot> [--dry-run]` | mêmes équipes, couleurs échangées |
| `cancel-slot.yml` (`cancel_slot.py`) | annuler un créneau (supprime inscriptions, présences, compo, retire le créneau) |
| `deploy-functions.yml` | redéployer les Edge Functions (tout ou rien) |
| `scripts/pre-push` | hook : vérifie la syntaxe JS d'`index.html` |

Tout ce qui est dans `archive/` est déjà appliqué : ne pas relancer.

## Comment livrer un changement

- Pas de push direct sur `main` (403) : branche → PR → merge squash → resynchroniser.
- Dans cette session, la CLI `gh` ne passe que par `gh api` (REST) ; les outils
  `mcp__github__*` cités dans `CLAUDE.md` n'y sont pas forcément.
- **Toujours partir de `origin/main` frais**, surtout un mardi (deux commits automatiques
  la veille).
- Après modification du calcul des stats : `_computeStats(null)` ≡ `PLAYER_STATS` /
  `PAIR_STATS`. Après modification de l'algo d'équilibrage : rejouer l'extraction node de
  `lock_session.py` (tout helper doit vivre dans le bloc `AUTO-TEAM BALANCING` ou être
  ajouté à la liste d'extraction).
- Vérifier dans Chromium avec les vraies polices, à 320 et 390 px.

## Secrets et accès

- `SB_URL` / `SB_KEY` (anon) sont en clair dans `index.html` : lecture des tables
  `registrations`, `presences`, `votes`, `slot_sessions`.
- `GITHUB_PAT` (fine-grained, Actions read/write, dépôt `five-lundi`) vit dans les secrets
  **Supabase**. Il expire : test de diagnostic dans `CLAUDE.md` (« Saisie du score »).

## Points ouverts / dettes connues

- **`CLAUDE.md` en retard** : le bloc s32 dit « Pas d'article à ce stade » alors que
  l'article et le focus Henri sont publiés depuis le 8 décembre. La branche de travail
  indiquée (`claude/setup-html-project-wSe4F`) n'est plus forcément celle des sessions.
- **`archive/README.md`** dit que les sources sont « en base64 dans `index.html` » : faux
  depuis le 9 décembre (`img/`).
- **Garde-fou des stats** : le dernier chiffre documenté (25 joueurs, 189 paires) date du
  8 novembre ; à recompter et noter.
- **Couleur annoncée après désistement** : tient ~90 % du temps (égalité de
  `_anchorColors` tranchée par `_halfHash`). La rendre stricte demande de toucher front
  **et** `lock_session.py` ensemble.
- **Vote sous le mauvais nom** : seul le libellé du bouton protège. Piste non faite :
  vote corrigeable tant que le scrutin est ouvert (vérifier d'abord les RLS de `votes`).
- **`Invité`** cumule la forme de tous les invités successifs. Vraie correction : un nom
  par invité (fait pour Samba).
- **Notifications push** : code complet, jamais branché. Prérequis : authentification
  d'abord, puis VAPID, migration, déploiement. Ne pas recocher le backlog sans elle.
- **Fausses pubs** : ~25 au maximum avant de passer la rangée de points en compteur à
  320 px.

## Projet parallèle

`mobile/` : application React Native « Locker Room » (vision dans `mobile/VISION.md`,
backlog dans `CLAUDE.md`). Prochaine étape annoncée : doc de vision ; l'authentification
débloque aussi les notifications push du site.
