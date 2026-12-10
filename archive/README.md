# Archive

Fichiers rangés le 30 septembre 2026 : plus rien ne les utilise (ni le site, ni les
workflows, ni la doc). Ils restent là pour mémoire ; l'historique git garde aussi tout.

- `scripts/` — retouches ponctuelles d'`index.html` faites au printemps et à l'été 2026
  (`fix_*`, `add_*`, `inject_*`…). Elles ont déjà été appliquées : **ne pas les relancer**,
  le fichier a beaucoup changé depuis. Elles supposent d'être lancées depuis la racine.
  `update_tournament_stats.py` est remplacé par `.github/scripts/update_stats.py`, qui
  recalcule championnat **et** tournois.
- `scripts/add_sondage_juillet.py` et `scripts/inject_score_form.py` — rangés le 9 décembre
  2026 depuis `.github/scripts/` : injections ponctuelles déjà appliquées, aucun workflow ne
  les appelle. Le sondage de juillet 2026 a été retiré d'`index.html` le même jour.
- `scripts/switch_session.py` — rangé le 9 décembre 2026 avec la suppression du workflow
  `switch-session.yml`, devenu sans objet depuis le lock automatique.
- `sources/` — photos de joueurs et écussons de clubs d'origine, avant réduction. Les
  versions utilisées sont dans `img/joueurs/` et `img/clubs/` depuis le 9 décembre 2026
  (`PLAYER_PHOTOS` et `CLUB_LOGOS` portent le chemin ; plus aucune image en base64 dans `index.html`).

Restent à la racine : le site (`index.html`, `sw.js`, `logo.svg`, `manifest.json`, icônes, `img/`), et les deux outils
encore en service, `republish_compo.py` et `flip_slot_colors.py` (cf. CLAUDE.md).
