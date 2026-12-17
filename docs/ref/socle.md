# Socle : dépôt, stack, photos, architecture d'index.html

## Dépôt
- `augustintiberghien/five-lundi`, branche de travail fixée par chaque session (`claude/…`).
- Push direct sur `main` refusé (403) :
  ```bash
  git push -u origin <branche>
  gh api repos/augustintiberghien/five-lundi/pulls -f title=… -f head=<branche> -f base=main   # PR
  gh api -X PUT repos/augustintiberghien/five-lundi/pulls/<n>/merge -f merge_method=squash
  git fetch origin main && git rebase origin/main && git push --force-with-lease
  ```
- Racine : le site (`index.html`, `sw.js`, `logo.svg`, `manifest.json`, `manifest-ios.json`, icônes, `img/`) et
  les deux outils en service (`republish_compo.py`, `flip_slot_colors.py`). Les ~50 scripts ponctuels et les
  images sources sont dans `archive/` : ne pas les relancer.

## Stack
- `index.html` (~0,9 Mo, ~12 500 lignes, 4 blocs `<script>`) : CSS + JS, **sans build**. Il s'édite par scripts
  Python (des lignes de plusieurs centaines de Ko empêchent un Read entier). `scripts/check_index.js` vérifie
  syntaxe, dates découpées et doublons de globales (hook `pre-push`, `check.yml`, répétition du dimanche).
- Supabase (données vivantes, Edge Functions) ; GitHub Pages ; GitHub Actions (lock, score, déploiement des
  fonctions, répétition).

## Images
- Plus aucune image en base64 dans `index.html` (depuis le 9 décembre 2026 : 1,13 → 0,71 Mo, le fichier étant
  retéléchargé à chaque commit du lundi soir). Photos : `img/joueurs/<prénom-sans-accent>.jpg`, écussons :
  `img/clubs/<clé>.png` ; `PLAYER_PHOTOS` et `CLUB_LOGOS` portent le chemin. Aucun script ne lit les images.
- **Une photo se réduit à ~240 × 260, JPEG q0,82, avant d'être ajoutée** (affichée en 56 × 58 sur le terrain,
  60 × 64 sur les fiches ; en pleine résolution elles faisaient 94 % du fichier).
- Ni Pillow ni ImageMagick : réduction par Chromium + canvas (`playwright-core`, `/opt/pw-browsers/`). Ne
  **jamais agrandir**, et **ne pas ré-encoder** si ça ne fait pas gagner d'octets (les sources 80 × 100 grossissaient).

## Architecture d'index.html
- `SESSIONS` (plus récente d'abord) : `id`, `date` (nue : « 14 décembre 2026 »), `score`, `scoreWinner`,
  `current`, `bench`, `nameA`, `nameB`, `players`.
- `INSCRIPTION_SLOTS` (créneaux ouverts, `label` décoré possible), `PLAYER_STATS`, `PAIR_STATS`,
  `PLAYER_NOTES`, `CRITERIA`, `PLAYER_ROLES`, `ARTICLES`, `FOCUS`, `RANK_METHODS`, `RECAP_*`.

## Conventions de session
- `current: true` : une seule session à la fois, créée par le lock.
- `nameA` = Blanche ⚪ (`team-a`, gardien en y 8), `nameB` = Bleue 🔵 (`team-b`, gardien en y 92).
- Positions de référence — Blanche : GK(50,8), DL(12,24), DR(88,24), ML(35,38), MR(65,38) ; Bleue : GK(50,92),
  DL(12,76), DR(88,76), ML(35,62), MR(65,62).
- `bench` : ordre de remplacement, visible jusqu'à 21h30 Paris le soir du match.
- Surnoms, ton et limites du groupe : `docs/contexte_groupe.md`.
