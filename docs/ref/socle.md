# Socle : dépôt, stack, photos, architecture d'index.html

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

## Repo & branches
- Repo : `augustintiberghien/five-lundi`
- Branche de travail : celle que fixe chaque session (`claude/…`) ; l'ancienne `claude/setup-html-project-wSe4F` n'est plus utilisée
- **Push direct vers `main` impossible** (403) → toujours passer par : commit → push sur la branche → PR via MCP → merge via MCP → rebase sync

## Commande type pour chaque changement
```bash
git add index.html
git commit -m "description"
git push -u origin <branche-de-la-session>
# puis PR + merge squash (outils MCP GitHub s'ils sont là, sinon gh api repos/augustintiberghien/five-lundi/pulls)
# puis git fetch origin main && git rebase origin/main && git push origin <branche-de-la-session> --force-with-lease
```

## Stack
- **App** : single-file HTML (`index.html`, ~1 Mo) — tout est dedans : CSS, JS, photos joueurs en base64
- **Backend votes MVP** : Supabase
- **Hébergement** : GitHub Pages via le repo
- **Racine du dépôt** (rangée le 30 septembre 2026) : seulement le site (`index.html`, `sw.js`, `logo.svg`, `manifest.json`, les icônes `icon-192.png` / `icon-512.png` / `apple-touch-icon.png`, et le dossier `img/` des photos et écussons) et les deux outils en service (`republish_compo.py`, `flip_slot_colors.py`). Les ~50 scripts de retouche ponctuelle et les images sources sont dans `archive/` (cf. son README) — ne pas les relancer.
- **Pas de build, pas de bundler** — édition directe du fichier HTML via scripts Python (le fichier reste trop long pour un Read en une fois : ~8 600 lignes, dont des lignes de plusieurs centaines de Ko)

### ⚠️ Toute photo ajoutée doit être réduite avant d'être collée (depuis septembre 2026)

Les photos de `PLAYER_PHOTOS` s'affichent en **56×58 px** sur le terrain et **60×64 px**
sur les fiches. Elles étaient stockées en pleine résolution : 1276×1298, 1428×1200… soit
**5,95 Mo de base64 pour 22 photos**, 94 % du fichier. Une seule pesait 2,1 Mo.

Réduites à ~240×260 (large même à 3× de densité), en JPEG q0.82 : **5,95 Mo → 0,28 Mo**,
et `index.html` passe de 6,5 Mo à 0,8 Mo. Comparaison faite à 1,5× la taille réelle du
téléphone, terrain et fiches sont **indiscernables** de l'avant.

**La règle, pour ne pas y revenir** : une nouvelle photo se réduit à ~240 px de large
**avant** d'être ajoutée.

**Depuis le 9 décembre 2026, plus aucune image n'est en base64 dans `index.html`** : les
photos sont dans `img/joueurs/<prénom-sans-accent>.jpg` et les écussons dans
`img/clubs/<clé>.png`. `PLAYER_PHOTOS` et `CLUB_LOGOS` portent le chemin (`src="img/joueurs/theo.jpg"`).
Le fichier est passé de 1,13 Mo à 0,71 Mo : c'est lui qu'on retélécharge à chaque commit du
lundi soir (lock, puis score), les images restent en cache. **Ajouter une photo = déposer le
fichier réduit dans `img/joueurs/` et mettre son chemin dans `PLAYER_PHOTOS`** — ne jamais
recoller de base64. Aucun script (`lock_session.py`, `update_stats.py`…) ne lit les images.

Pas de Pillow ni d'ImageMagick sur la machine : la réduction passe par Chromium + un
canvas (`playwright-core`, binaire dans `/opt/pw-browsers/`), comme les écussons de clubs.
Deux garde-fous à garder dans le script : ne **jamais agrandir** une image déjà plus petite
que la cible, et **ne pas ré-encoder** quand ça ne fait pas gagner d'octets — sept photos
sources (80×100) grossissaient en repassant par le canvas, elles ont été laissées intactes.

## Contexte du groupe (avant d'écrire un article)
`docs/contexte_groupe.md` : surnoms des joueurs, rôles d'organisation, ton et limites. **À relire avant
chaque article.** Le dépôt est public : n'y mettre que des surnoms (ni anecdotes, ni santé, ni famille,
ni lien, ni numéro) ; le détail du chat privé se redemande à l'utilisateur.

## Architecture du fichier index.html
- `SESSIONS` array (newest first : s11 → s1) — chaque session a `id`, `date`, `score`, `scoreWinner`, `current`, `bench`, `nameA`, `nameB`, `players`
- `PLAYER_STATS` — stats agrégées par joueur (played, wins)
- `PAIR_STATS` — stats par duo (p1, p2, together, wins)
- `ARTICLES` — articles L'Équipe par session id
- `RANK_METHODS` + `_rankMethod` — 4 méthodes de classement (Winrate / Régularité / Équilibre / Stabilité)
- `RECAP_*` + `renderRecap()` / `showRecap()` — section « Récap 25-26 » (bilan de saison, cf. plus bas)
- `renderPresseView()` / `showPresse()` — onglet « 📰 Presse » (tous les articles, cf. plus bas)

## Conventions sessions
- `current: true` → session affichée par défaut au chargement (une seule à la fois)
- `nameA` = Blanche ⚪ (team-a, GK y:8), `nameB` = Bleue 🔵 (team-b, GK y:92)
- Positions de référence (s8/s9) :
  - Blanche : GK(50,8), DL(12,24), DR(88,24), ML(35,38), MR(65,38)
  - Bleue   : GK(50,92), DL(12,76), DR(88,76), ML(35,62), MR(65,62)
- `bench` : ordre de remplacement, visible jusqu'à 21h30 Paris le soir du match
