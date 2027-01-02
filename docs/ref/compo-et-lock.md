# Compo, équilibrage, couleurs et lock de 21h30

## La règle des 21h30
La compo (`players`) est **figée à 21h30** le soir du match. Jamais regénérée ni modifiée après, même si les notes
ajustées bougent, et jamais après le score. Une compo qui semble fausse : demander à l'utilisateur. Avant de
saisir un score, demander la composition exacte si elle n'a pas été confirmée.

## Dates des créneaux
`INSCRIPTION_SLOTS[].label` peut être décoré (`'Lundi 31 août 2026 · Reprise 🔥'`, `'… (21h30)'`, `'1ᵉʳ juin'`).
- Libellé de créneau → `_matchDayFromLabel()` (regex jour + mois + année, décorations tolérées).
- Date nue de `SESSIONS` → `_bareSessionDay()`, volontairement stricte : elle refuse les libellés, et `mvpIsOpen`
  compte sur ce refus. Affichages : `_dayMonthLabel`, `_slotShortDate`. Dédoublonnage des onglets : `_dateKey`
  compare la journée (sinon un libellé décoré et sa session promue font deux onglets).
- `scripts/check_index.js` refuse tout `.split(' ')` / `.split(/\s+/)`. Un découpage qui ne lit pas une date
  se marque sur sa ligne : `/*split-ok: raison*/`. Le piège a cassé quatre fonctions entre août et septembre
  2026 (feuille de match masquée sur la reprise, onglet en double).

## Compo partagée (`slot_sessions`)
- Dès 10 inscrits, le front calcule la compo (`_genBalancedTeams`) et la publie (`syncSharedTeams`) : tout le
  monde voit la même. À chaque changement des dix titulaires (inscription, désinscription, **passage absent ou
  retour**, via `_resyncSharedCompo`), rééquilibrage complet et republication (pas d'échange minimal).
- Titulaires effectifs = `_effectiveRoster` : inscrits dans l'ordre, banc trié par `benchPriority`, absents
  retirés, dix premiers — exactement la règle de `lock_session.py`.
- **Sous 10 disponibles**, rien n'est publié : la dernière compo reste affichée, les absents portent leur ❌,
  et `renderRosterAlert` affiche au-dessus du terrain « ⚠️ Il manque 1 joueur · 9 disponibles sur 10 … » avec un
  raccourci vers Inscriptions. Les décomptes (bannière « en formation », onglet `Lun 14 (9/10)`) comptent les
  disponibles (`availCount`, posé par `_loadInscriptionSessions`, rafraîchi par `renderPresence`) ; le style
  de l'onglet suit les inscrits.
- **Feuille de match illisible = `undefined`, jamais `{}`** : `sbGetPresenceMap` lève et la publication est
  suspendue (`sbGetPresences` renvoie `[]` en cas d'erreur, ce qui avait republié un absent titulaire).
- Migration `supabase/migrations/20260610_slot_sessions.sql`.

## `_genBalancedTeams` : l'ordre des règles
Chaque niveau n'agit que dans ce que le précédent laisse :
1. **`together`** (par créneau, ex. `together:[['Invité','Landry'],['Michael','Samba']]`) : exclut les splits
   qui séparent un groupe ; ne porte que sur les présents.
2. **Pool à notes égales** (règle du groupe, 21 décembre 2026) : ΔNote ajustée = minimum ; si la compo retenue
   laisse ΔSM > 6, tolérance min + 1, **retenue seulement si elle ramène ΔSM à 4 ou moins**. Pas de palier 0,5 :
   la somme des notes étant fixe, ΔNote avance par pas de 1. Rejoué sur 26 soirées (notes d'aujourd'hui) :
   3 compos changent, chacune pour 1 point de note (23 novembre ΔSM 12 → 2, 19 octobre et 7 septembre 7 → 1) ;
   le 4 mai (8 → 6) garde ses notes égales.
   Note ajustée = `PLAYER_NOTES[n].note` + forme (`_getPlayerForm` : ±0,5, ±1 après 3 d'affilée, ±1,5 après 5).
3. **Les deux meilleurs joueurs séparés** (note ajustée, égalités par ordre alphabétique, jamais par ordre du
   roster) : filtre strict ; si rien ne les sépare dans le pool, tolérance min + 1, puis abandon du filtre.
4. **Tri** : `ΔSM × 10 + ΔMobilité × 10 + pen + duoPen × 0,01`.
   - `SM` = somme des 7 critères de `CRITERIA` (Tech, Fin, Vis, Phy, Vit, End, Gardien), calculée ;
     `PLAYER_NOTES[n].sm` n'est qu'un repli.
   - Mobilité = `_playerMob(n)` = Vit + End (12 si inconnu), totale par équipe.
   - `pen` : +50 si les deux meilleurs gardiens (`CRITERIA[n][6]`) jouent ensemble ; +2 par équipe sans
     joueur > 6 en Gardien.
5. **Gugu et Spy ensemble quand l'équilibre le permet** (règle du groupe, 2 janvier 2027, `SOFT_TOGETHER`) :
   préférence appliquée après les niveaux 1 à 4. La compo réunie remplace la normale si ΔNote ≤ minimum + 1,
   ΔSM ≤ max(4, ΔSM normal), ΔMob ≤ max(4, ΔMob normal) et les deux meilleurs restent séparés (s'ils
   l'étaient). Les deux meilleurs gardiens réunis : permis, pénalisé au tri. `together` du créneau prime.

Repères (300 tirages) : top-2 ensemble ~0, gardiens ensemble ~11 %, ΔNote 0,26–0,29, ΔSM ~3, ΔMob 3–4,7. Le
poids 10 de la mobilité est le meilleur compromis mesuré ; seuil individuel et filtre de mobilité écartés.

`Invité` : profil de l'invité du 21 décembre 2026 (ses auto-notes 6/7/7/6/6/8/4, note 15, SM 44). Nom générique : sa forme cumule
tous les invités ; demander le niveau à chaque nouvel invité. Un habitué reçoit son propre nom (cf. Samba).

## Couleurs
- **La couleur annoncée avant 21h30 fait foi.** `teamA=true` → Blanche ⚪.
- L'orientation se décide par `_halfHash` (FNV-1a des noms triés de chaque moitié, la plus petite prend le
  blanc). **Jamais au hasard** : navigateurs et lock doivent tomber sur la même compo. Avant septembre 2026, le
  premier inscrit était en blanc à chaque journée (tri stable sur deux orientations à score égal).
- Après un désistement, `_anchorColors` (front et `lock_session.py`) réancre sur la compo annoncée, à la
  majorité des rescapés. À égalité, c'est `_halfHash` qui tranche : la couleur annoncée tient ~90 % du temps
  sur 1 à 3 remplacements. La rendre stricte imposerait de changer les deux côtés ensemble.
- **Les places ne sont jamais un sujet**, gardien compris (« on s'en fout des gardiens vraiment »).
  `_anchorPositions` garde chacun à sa place par confort, sans règle métier.

## Outils sur une compo publiée
- **Changer une règle ou une note ne recalcule rien** : site et lock reprennent la ligne telle quelle tant que
  `roster_key` correspond (et le lock ne dit même pas « périmée »). `republish_compo.py <slot> [--dry-run]`
  recalcule comme le lock, réancre les couleurs, refuse de publier si `together` n'est pas tenu et relit la ligne.
  `--blue <joueur>` impose la couleur (prime sur `_anchorColors`, mais n'est mémorisée nulle part : relancer si
  le roster bouge). **Lancer après le merge d'`index.html` et avant 21h30** (les navigateurs régénèrent avec la
  version déployée).
- **Après chaque score**, `set-score.yml` lance `.github/scripts/republish_open_slots.py` : pour chaque créneau
  ouvert hors tournoi, **jour du match exclu**, `republish_compo.py <slot> --if-changed` (rien n'est écrit si la
  répartition ne bouge pas). Sans ça, une compo publiée avant le match précédent restait calculée sur les
  anciennes notes ajustées (21 décembre 2026 : publiée le 12, écart de 8 sur les critères au lieu de 0).
  Un score saisi le jour même du match ne touche donc pas la compo du soir.
- `flip_slot_colors.py <slot> [--dry-run]` : mêmes équipes, couleurs échangées (bascule `teamA` et `y`, échange
  les notes, laisse `roster_key` intact pour que le lock reprenne la ligne).
- Consigne de compo ambiguë : calculer les deux lectures et faire trancher sur l'écart d'équilibre.
- `CRITERIA`, `_MN`, `_seasonOfDate` et tout helper de l'algo doivent rester dans le bloc
  `/* ── AUTO-TEAM BALANCING ── */` ou dans la liste d'extraction de `lock_session.py` / `republish_compo.py`.

## Le lock (promotion du créneau en session)
- `lock-session.yml` (crons lundi 21h30 → 22h30 Paris, idempotent) → `.github/scripts/lock_session.py` :
  titulaires effectifs, compo `slot_sessions` reprise si elle correspond, sinon régénérée dans node avec
  réancrage des couleurs ; entrée `SESSIONS` en tête (`sN` suivant, `current:true`, banc = inscrits hors compo
  non absents), créneau `open:false`, commit « Auto : » sur `main`. Ensuite `syncSharedTeams` n'écrit plus
  (`_slotLocked`).
- Mode répétition : `LOCK_NOW=<ISO Paris> LOCK_DRY_RUN=1 LOCK_REPORT=<json>` (rien n'est écrit).
- **Déclencheur principal : Supabase** (22 décembre 2026) : pg_cron `lock-2130` → `_lock_kick()` → `trigger-lock`
  (`supabase/migrations/20261223_lock_cron.sql`, à coller dans l'éditeur SQL). Le 21 décembre, aucun cron GitHub
  n'était parti à 22h43 : la compo n'a été figée qu'à la première visite.
- **Page ouverte** : `_lockWatch()` relit `index.html` tant que le lock est attendu et recharge dès que la
  session du jour est en ligne (bandeau « La compo se fige… » à partir de dix inscrits).
- **Les crons GitHub sont best-effort** : de 3 min à près de 6 h de retard mesurés (31 août 2026).
  - Filet : au chargement, `_maybeTriggerLock()` appelle `trigger-lock`, qui dispatche le workflow (moins d'une
    seconde). `_slotAwaitingLock()` exige ≥ 21h30 Paris, pas de session du jour, un créneau ouvert non tournoi
    du jour ; la fonction revérifie côté serveur. Un déclenchement par navigateur et par 10 min,
    `concurrency: lock-session`, et le script sort si la session existe déjà.
  - Lock absent après 21h30 : **`workflow_dispatch` de « Lock session du lundi 21h30 »**, qui relit
    `registrations` + `presences`. **Jamais une compo tapée de mémoire** (6 juillet 2026 : un remplacement raté).
  - Ne pas conclure à un abandon le soir même : un run planifié peut arriver des heures plus tard.
  - Dernier recours : console → `exportSessionEntry()` → coller en tête de `SESSIONS`.
- Tournois (4 équipes) : ni le script ni le filet ne les gèrent → promotion manuelle.
