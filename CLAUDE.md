# Five Lundi — Contexte projet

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

## Règle : composition figée à 21h30

La composition (tableau `players`) est **figée définitivement à 21h30** le soir du match, quand tous les joueurs ont confirmé. Elle ne doit **jamais** être recalculée ou modifiée après cette heure, même si les notes ajustées évoluent.

**⚠️ INTERDIT** : regénérer `_genBalancedTeams` après 21h30, ou modifier `players` après que le score est connu. Si une composition semble incorrecte, demander confirmation à l'utilisateur avant tout changement.

### ⚠️ Libellés de créneau : jamais de date lue au découpage par espaces

`INSCRIPTION_SLOTS[].label` peut porter un préfixe et un suffixe
(`'Lundi 31 août 2026 · Reprise 🔥'`, `'Lundi 22 juin 2026 (21h30)'`,
`'Lundi 1ᵉʳ juin 2026'`). Toute lecture de date doit passer par
`_matchDayFromLabel()` (regex `jour + mois + année`, exposants et décorations
tolérés), jamais par un `split(' ')` attendant exactement 3 mots. Une **date nue d'entrée
`SESSIONS`** (« 14 décembre 2026 ») se lit par `_bareSessionDay()`, volontairement stricte :
elle refuse les libellés de créneau, et `mvpIsOpen` compte sur ce refus.

**Vérifié automatiquement depuis le 17 décembre 2026** : `scripts/check_index.js` (hook
`pre-push`, workflow `check.yml` sur chaque PR, répétition du dimanche) refuse tout
`.split(' ')` / `.split(/\s+/)` dans `index.html`. Un découpage qui ne lit pas une date se
marque sur sa ligne : `/*split-ok: raison*/`. Le même script refuse aussi deux déclarations
globales du même nom (la seconde gagne en silence) et toute erreur de syntaxe JS. Les dix
derniers découpages ont été remplacés ce jour-là (`_bareSessionDay`, `_dayMonthLabel`,
`_slotShortDate`) ou marqués ; comparaison ancien/nouveau sur les 33 dates et 26 libellés,
sous quatre fuseaux : identiques, sauf un mois en majuscule (« Décembre »), que
`_matchDateParis` refusait et que `mvpDeadline` acceptait — les deux lisent désormais pareil.

Constaté le 24 août 2026 : `isPresenceVisible` / `isPresenceLocked` découpaient
par espaces, donc `ins_aug_31` passait pour illisible → **feuille de match
masquée et créneau considéré comme verrouillé** alors que la compo était publiée.
Personne ne pouvait confirmer sa présence sur la reprise. `isBenchVisible` et
`exportSessionEntry` avaient le même défaut.

Reconstaté le 31 août 2026 sur `_dateKey` (dans `buildTabs`), qui était passée à
travers la correction du 24 août. Elle dédupliquait `SESSIONS` et les créneaux par
**normalisation de chaîne** (minuscules, `lundi` retiré, parenthèses ôtées) — ce qui
ne retire pas un suffixe : la clé du créneau valait `31 août 2026 · reprise 🔥`
quand celle de la session promue valait `31 août 2026`. Les deux entrées
survivaient à la déduplication et **le 31 août apparaissait deux fois dans la barre
d'onglets**. Le défaut ne pouvait se voir que ce jour-là : il faut à la fois un
libellé décoré et une session promue le même jour. `_dateKey` passe désormais par
`_matchDayFromLabel` et retourne la journée comme clé, avec repli sur l'ancienne
normalisation si la date est illisible (sinon tous les libellés non parsés
fusionneraient entre eux).

### Compo partagée (table Supabase `slot_sessions`) — depuis juin 2026

Dès **10 inscrits** sur un créneau, le front génère la compo (`_genBalancedTeams`) et la **publie dans la table Supabase `slot_sessions`** (`syncSharedTeams` dans index.html) : tous les visiteurs voient la même compo. À **chaque changement des 10 titulaires** (désistement via `doUnregister`, nouvel inscrit), le front **ré-équilibre entièrement** et republie pour tout le monde (option B : meilleur mix à chaque mouvement, pas d'échange minimal). Migration : `supabase/migrations/20260610_slot_sessions.sql`. Les anciens caches locaux `ins_teams_v2_*` sont supprimés (purgés au boot).

### Effectif sous les 10 : la compo reste affichée (depuis septembre 2026)

Le 8 septembre 2026, le créneau du 14 comptait **18 inscrits et 9 désistements** : neuf
joueurs disponibles, un de moins qu'il n'en faut. Le site affichait alors
`18/10 joueurs inscrits` et une liste de dix-huit noms — **ni terrain, ni compo, ni
feuille de match**. Autrement dit un décompte qui annonce un effectif au complet le jour
précis où il manque quelqu'un, et plus aucun moyen de voir qui s'est désisté.

La cause : `syncSharedTeams` rendait `false` dès que `_effectiveRoster` tombait sous dix
(l'algo d'équilibrage travaille sur exactement dix noms), et `renderSession` renvoie toute
session `fromInscription` de moins de dix joueurs à `renderInFormation`, qui masque le
terrain **et** la feuille de match.

Trois corrections, par ordre d'importance :

1. **La dernière compo publiée reste affichée.** Sous dix disponibles, `syncSharedTeams`
   reprend la ligne `slot_sessions` telle quelle — et ne publie rien, puisqu'on ne peut
   plus rééquilibrer. C'est la compo annoncée au groupe, les absents y portent déjà leur
   ❌ (`updatePitchPresence`) et **le trou se voit à la place qu'il laisse**. Ne pas
   remplacer ça par une compo générée à neuf : `_genBalancedTeams` énumère C(10,5), et
   c'est le bloc que `lock_session.py` extrait pour rejouer l'algo dans node.
2. **`renderRosterAlert`**, une bannière au-dessus du terrain : « ⚠️ Il manque 1 joueur ·
   9 disponibles sur 10 · 9 désistements sur 18 inscrits · Personne au banc pour remplacer
   Jack », avec un raccourci vers Inscriptions. Le chiffre n'est pas nouveau —
   `renderPresence` calculait déjà les postes que le banc ne couvre plus — il était
   imprimé en italique **tout en bas de la feuille de match**, sous la liste des absents,
   alors que c'est la seule chose à faire ce jour-là : trouver quelqu'un. La bannière vit
   dans `#view-pitch` : chaque onglet plein écran masque ce conteneur entier, il n'y a donc
   pas un septième endroit où penser à la cacher (Stats, Joueurs, Presse, Inscriptions et
   Récap listent déjà chacun les sections à masquer, et ces listes divergeraient).
3. **Les décomptes comptent les disponibles, pas les inscrits** : la bannière « en
   formation » (`9/10 joueurs disponibles`, désistements listés à part et barrés, rang
   d'inscription conservé) et l'onglet du lundi (`Lun 14 (9/10)`).
   `_loadInscriptionSessions` lit la feuille de match des créneaux **ouverts** en même
   temps que les inscriptions et pose `availCount` ; la requête n'est pas nouvelle, elle
   est seulement remontée d'un cran (`syncSharedTeams` la faisait pour son compte).
   `renderPresence` rafraîchit `availCount` à chaque clic, pour que l'onglet suive sans
   rechargement.

⚠️ **`undefined`, jamais `{}`, quand la feuille de match ne se lit pas.** `sbGetPresences`
renvoie `[]` sur une lecture ratée comme sur une feuille vide — c'est ce qui avait republié
Tim titulaire le 27 juillet. La nouvelle `sbGetPresenceMap` **lève**, et chaque appelant
décide : la publication reste suspendue et le site retombe sur son comportement d'avant,
plutôt que d'annoncer « il manque un joueur » sur une requête en erreur.

Le **style** de l'onglet suit toujours les inscrits (`tab-ins-session` dès 10 inscrits), pas
les disponibles : une compo existe, l'onglet ne doit pas repasser au gris « en formation ».

⚠️ **Mesurer les débordements avec les vraies polices.** Un premier test donnait la feuille
de match débordante à 320 px : c'était la police de repli du harnais, Google Fonts étant
injoignable depuis le conteneur. Avec Saira Condensed rapatriée en local et servie par le
routeur Playwright, aucun débordement, ni avant ni après. Une police de repli est toujours
plus large — conclure sur elle, c'est « corriger » une mise en page qui va bien.

Vérifié dans Chromium sur la vraie base : désistement en direct (la compo ne bouge pas, la
bannière apparaît, l'onglet passe à `(9/10)`), retour du joueur (tout redisparaît), et
non-régression quand le banc peut encore remplacer — testé sur le 21 septembre, Cyril entre,
la compo est republiée dans `slot_sessions`, aucune bannière. `_computeStats(null)` reproduit
toujours `PLAYER_STATS` et `PAIR_STATS` à l'identique (24 joueurs, 161 paires), et
l'extraction node de `lock_session.py` rejoue l'algo sans erreur, avec la même compo et les
mêmes notes.

### Contrainte exceptionnelle `together` (par créneau)

Un créneau peut porter `together:['Samy','Gugu','Quentin']` dans `INSCRIPTION_SLOTS` : l'algo (`_genBalancedTeams`) ne considère alors que les splits où ces joueurs sont **dans la même équipe** et choisit le meilleur ratio parmi eux. La contrainte suit tous les recalculs (absences, désistements, banc) ; si un membre du groupe manque au roster, elle ne porte que sur les présents. **Retirée d'`ins_jul_06` après le match ; elle ne subsiste que sur l'ancien `ins_jun_15`, fermé, donc sans effet. Aucun créneau ouvert n'en porte aujourd'hui.**

### Hiérarchie des règles de `_genBalancedTeams` (revue du 22 novembre 2026, avec Spy)

Dans l'ordre, chaque niveau n'agit que dans ce que le précédent laisse :

1. **`together`** (par créneau) : exclut les splits qui séparent le groupe.
2. **Pool à notes égales** : ΔNote ajustée ≤ minimum + 0,5. Les notes passent avant tout.
3. **Les deux meilleurs joueurs séparés** (note ajustée, égalités par ordre alphabétique — jamais par ordre du roster) : **filtre strict** sur le pool, abandonné s'il ne laisse rien. Ce n'est plus une pénalité (+10 négligeable face à ΔSM × 10).
   **Depuis le 11 décembre 2026** : si aucune compo du pool (min + 0,5) ne les sépare, la tolérance passe à **min + 1** avant d'abandonner le filtre (règle de l'utilisateur : « si les deux plus forts sont ensemble, je tolère 0,5 puis 1 »). Cas d'origine, le 14 décembre (Henri à la place de Jack) : une seule compo sur 126 tombait à 0 d'écart, elle réunissait Johann et Spy avec 14 points d'écart de mobilité, et les autres règles n'avaient plus rien à départager. Mesuré sur 300 tirages (24 joueurs) : top-2 ensemble 2 → 0, ΔNote moyen 0,28 → 0,29, ΔSM 3,32 → 3,30, ΔMob 3,17 → 3,13 — la règle ne se déclenche que rarement et ne coûte rien ailleurs.
4. **Tri final** : `ΔSM × 10 + ΔMobilité × 10 + pen + duoPen × 0,01`.
   - `SM` = somme des **7** critères de `CRITERIA` (Tech, Fin, Vis, Phy, Vit, End, **Gardien** — il a remplacé Mental, label `Gar`). Calculé, jamais saisi ; `PLAYER_NOTES[n].sm` n'est qu'un repli sans critères.
   - Mobilité = `_playerMob(n)` = Vit + End (12 si inconnu), **totale par équipe** (pas de seuil individuel, écarté par l'utilisateur).
   - `pen` : **+50 si les deux meilleurs gardiens** (`CRITERIA[n][6]`, égalités par note ajustée puis ordre alphabétique) **jouent ensemble** — c'est une *pénalité*, plus un filtre : le filtre passait avant SM et mobilité et réduisait le pool de 6 à 2 compos le 23 novembre (décision du 22 novembre : « fais ce qui est le plus juste pour des matchs équilibrés »). Mesuré (300 tirages) : gardiens ensemble 11 % (filtre 2 %), ΔSM 2,9 (filtre 3,5), ΔMob 4,7. +2 par équipe sans joueur **> 6** en Gardien (lu sur le critère, plus sur `PLAYER_ROLES`). La règle Michael/Ibrahima a été supprimée.

Mesuré sur 300 tirages (22 joueurs) : top-2 joueurs ensemble 2/300, top-2 gardiens ensemble ~11 %, ΔNote moyen 0,26, ΔSM 2,9, ΔMobilité 4,7. Poids de mobilité **10** (testé le 22 novembre sur 400 tirages, 22 joueurs) : écart de mobilité 7,1 (poids 0) → 5,0 (poids 6) → **4,4** (poids 10) → 4,0 (15) → 3,7 (25), pour un écart de SM de 3,0 → 3,3 → 3,55 → 3,9 → 4,4. Le 10 est le meilleur compromis ; au-delà, on perd en SM pour peu de mobilité. Un seuil individuel (« un joueur ≥ 14 par équipe ») n'apporte rien : une équipe sans joueur ≥ 14 en Vit+End n'arrive que dans ~1 % des compos, même sans règle. Un filtre sur la mobilité est moins bon que la pénalité (SM 4,5).

Notes remplacées le 22 novembre (22 joueurs, 7 critères). **Guilhem** : Gardien à 5, confirmé. **Invité** : profil = **moyenne des 22 joueurs** (décision du 23 novembre) — critères 7/7/6/7/7/7/6, note 15, SM 47 ; à refaire si on veut mettre à jour le profil de l'invité du soir. **Henri** : Vit 2 / End 2 / Gardien 2, confirmé (« si c'est si choquant »). `Invité` reste un nom générique partagé (cf. plus bas).

`CRITERIA` est dans l'extraction de `lock_session.py` et `republish_compo.py` (sinon `_playerMob` / `_playerSM` plantent dans node).

Merger une règle ne change **pas** la compo déjà publiée (`roster_key` identique) : il faut `republish_compo.py <slot>`. Le 22 novembre, la compo du `ins_nov_23` (Blanche Edouard/Johann/Khalid/Landry/Michael, Bleue Dylan/Flo/Gugu/Hugo/Spy, 75,5 – 75,5) est la même avant et après cette revue.

### Promotion du créneau en session (le geste du lock) — automatisée

Concrètement, « figer à 21h30 » = **promouvoir le créneau d'inscription en entrée `SESSIONS`** avec des `players` explicites. C'est ce qui rend la compo **immunisée contre les notes ajustées** (une entrée `SESSIONS` n'est jamais recalculée). Le `_dateKey` de `buildTabs()` fait alors primer la session sur le créneau → 1 seul onglet par date.

**Automatique depuis juin 2026** : le workflow `lock-session.yml` (cron lundi 21h30→22h30 Paris toutes les 5-10 min, script `.github/scripts/lock_session.py`) calcule les **titulaires effectifs** (inscrits − absents de la feuille de match + banc), prend la compo `slot_sessions` si elle correspond, sinon **régénère avec l'algo du site** (fonctions extraites de index.html, exécutées via node, contrainte `together` comprise), insère l'entrée `SESSIONS` en tête (id `sN` suivant, `current:true`, banc = inscrits hors compo non absents), passe le créneau en `open:false` et push sur main (commit préfixé « Auto : »). Après le lock, `syncSharedTeams` **refuse toute écriture** (`_slotLocked`). Penser à mettre à jour la table Sessions ci-dessous après coup.

**⚠️ Audit du 7 juillet 2026** : le trigger `schedule` de GitHub Actions a montré un retard systématique d'environ 1h30-1h40 (exécution réelle vers 23h10-23h12 Paris au lieu de ~21h35 visé, les 29 juin et 6 juillet). Le 6 juillet, ce retard a mené à un fallback manuel (compo tapée de mémoire dans le chat) qui a raté un remplacement de dernière minute, 2 minutes avant que le run automatique (correct, lui) ne se déclenche enfin. Mitigation appliquée : le cron a été multiplié (21h30→22h30 Paris, ~5-10 min d'écart, idempotent) pour réduire la fenêtre de retard. **Si malgré ça 21h30 passe sans session verrouillée : ne jamais retaper la compo de mémoire** — déclencher le workflow "Lock session du lundi 21h30" manuellement (`workflow_dispatch`, déjà activé) pour qu'il recroise en direct `registrations`+`presences`, seule source fiable des remplacements.

Secours manuel en dernier recours (le workflow_dispatch lui-même échoue) : console → `exportSessionEntry()` → coller l'entrée en tête de `SESSIONS`. Cas tournoi (4 équipes, ex. 22 juin) non géré par le workflow ni l'outil → promotion manuelle.

### Filet de sécurité : le site déclenche le lock lui-même (depuis septembre 2026)

**On ne peut pas rendre les crons ponctuels.** Le trigger `schedule` de GitHub Actions
est best-effort : documenté comme retardable en période de charge, et parfois abandonné.
Mesuré sur `lock-session.yml`, en prenant le premier run utile (celui qui tombe après
19h30 UTC, les précédents sortant à vide) :

| lundi | 1er run utile | = Paris | retard |
|---|---|---|---|
| 17 août | 19h32 UTC | 21h32 | 3 min |
| 24 août | 19h33 UTC | 21h33 | 4 min |
| 31 août | 21h21 UTC | 23h21 | **111 min** |

Le `workflow_dispatch`, lui, part en **moins d'une seconde** (les deux dispatches de test
du 4 septembre ont créé leur run dans la même seconde). C'est le seul levier : ne pas
attendre le scheduler de GitHub, faire déclencher le dispatch par une horloge fiable.

L'horloge retenue est **le site lui-même** : au chargement, `_maybeTriggerLock()` appelle
l'Edge Function `trigger-lock`, qui dispatche `lock-session.yml`. Le lundi soir tout le
monde ouvre la page — le premier visiteur après 21h30 réveille le lock.

`_slotAwaitingLock()` ne rend un créneau que si **tout** est réuni : il est 21h30 ou plus
à Paris, aucune entrée `SESSIONS` n'est datée d'aujourd'hui, et un créneau ouvert non-
tournoi porte la date du jour. `trigger-lock` revérifie côté serveur (lundi, ≥ 21h30
Paris) pour ne pas dépenser de minutes Actions sur un appel inutile.

Rien ne peut partir en double : `localStorage` limite à un déclenchement par navigateur
et par tranche de 10 min, `concurrency: lock-session` sérialise les runs, et
`lock_session.py` sort sans rien faire si la session du jour existe déjà.

⚠️ Le filet **ne couvre pas les tournois** (le script non plus) ni le cas où personne
n'ouvre le site. Le `workflow_dispatch` manuel reste le dernier recours, et il marche
même quand aucun cron n'est arrivé — vérifié le 31 août.

⚠️ La page qui déclenche le lock ne le voit pas : il faut **recharger** une fois le run
terminé (~1 min, plus le déploiement Pages). Pas de rechargement automatique, volontairement.

**Règle position : les places ne sont pas un sujet, gardien compris.** Au five tout le monde tourne, y compris dans les buts (confirmé par l'utilisateur le 27 juillet 2026 : « on s'en fout des gardiens vraiment »). **Ne jamais alerter ni « corriger » un changement de position**, qu'il s'agisse de défenseurs qui permutent ou du gardien qui change. Ce qui doit rester stable, et cela seul : la **répartition des deux équipes** et leurs **couleurs**.

Pour mémoire technique : aucun joueur actif n'a le rôle `Gardien` (seul Rémi l'a dans `PLAYER_ROLES`), donc `_assignPositions` retombe sur « premier Défenseur/Récupérateur, sinon premier de la liste » et le gardien dépend de l'ordre du roster. `_anchorPositions` (front, `index.html`) et son équivalent dans `lock_session.py` restituent à chaque joueur la place qu'il occupait dans la compo annoncée, les nouveaux venus prenant les emplacements libres. C'est du confort — éviter que l'affichage bouge sans raison — pas une règle métier : quand un gardien est absent, son remplacement dans les buts est normal et ne se signale pas.

**Règle couleur : la couleur annoncée avant 21h30 fait foi.** `teamA=true` → Blanche ⚪, `teamA=false` → Bleue 🔵. La régénération du lock peut **inverser la couleur** d'une équipe par rapport à ce qui était affiché avant le lock. Depuis juin 2026, `lock_session.py` **réancre les couleurs** sur la compo `slot_sessions` annoncée (échange des moitiés si l'orientation est inversée). Le lock ne doit jamais inverser une couleur déjà annoncée.

### ⚠️ L'orientation des couleurs ne doit jamais dépendre de l'ordre du roster (corrigé le 7 septembre 2026)

`_genBalancedTeams` ne choisissait pas l'orientation : elle la subissait. Chaque split est
énuméré **deux fois** dans `allCombos` (une moitié, puis son complément), les deux
orientations ont un score de tri **strictement identique** (`dSM` et `dN` sont des valeurs
absolues, `pen` teste A *et* B, `duoPen` est un `max`), et `Array.sort` est stable : la
gagnante était donc toujours la **première énumérée**, c'est-à-dire celle contenant
`names10[0]`. Autrement dit **le premier inscrit était en Blanche à chaque journée**.

Mesuré : 400/400 tirages aléatoires, part en Blanche de 100 % pour la place 1 contre 42-49 %
pour toutes les autres ; et **10 compos publiées sur 10** avec Gugu en ⚪, lui qui ouvre la
feuille d'inscription toutes les semaines. « Blanche » ne voulait donc pas dire une couleur,
mais « l'équipe du premier inscrit ». Les deux exceptions apparentes (s13, s14) confirment le
mécanisme : les compos publiées avaient bien Gugu en ⚪, c'est la régénération du lock, avant
que le réancrage n'existe, qui a retourné les couleurs.

L'orientation se décide désormais sur `_halfHash` — une empreinte FNV-1a des noms triés de
chaque moitié, la plus petite prend le blanc. **Ne jamais la remplacer par un tirage au
sort** : plusieurs navigateurs calculent la compo en parallèle avant qu'elle soit publiée
dans `slot_sessions`, et le lock la recalcule encore ; le déterminisme est ce qui les fait
tomber d'accord. Un hash convient parce qu'aucun joueur n'y est ancré : la composition d'une
moitié change à chaque journée. Après correctif, sur 400 tirages : place 1 à 48,5 %, toutes
les places entre 47 et 53 %, et « même roster, même ordre → même compo » 100 fois sur 100.

`_halfHash` doit rester **dans le bloc `/* ── AUTO-TEAM BALANCING ── */`** : c'est la tranche
que `lock_session.py` extrait pour rejouer l'algo dans node. Un helper posé ailleurs ferait
planter le lock.

### Inverser les couleurs d'un créneau à la demande (septembre 2026)

Le groupe peut vouloir **les mêmes deux équipes, couleurs échangées**. Rien à changer dans
`index.html` : la ligne `slot_sessions` est la référence, il suffit de la retourner
(`flip_slot_colors.py <slot_id>`, `--dry-run` pour voir sans écrire). Le script bascule
`teamA` **et** `y` (sinon une équipe bleue se retrouverait peinte en haut du terrain),
échange `note_a`/`note_b`, et **laisse `roster_key` intact** — le modifier ferait croire au
lock que la compo est périmée, et il regénérerait tout.

Le retournement se propage tout seul : le site affiche la ligne telle quelle tant que
`roster_key` correspond, et `lock_session.py` la reprend telle quelle à 21h30.

⚠️ **Ce qui n'est pas garanti : la tenue du retournement après un désistement.** Le front
régénère alors la compo et réancre les couleurs sur la référence via `_anchorColors`, qui
tranche à la **majorité des rescapés** — et cette majorité peut être **à égalité**
(`flip <= keep` → pas d'échange), auquel cas l'orientation retombe sur `_halfHash` et peut
repasser à l'endroit. Mesuré sur le créneau du 21 septembre (banc Henri, Dylan, Thibault,
énumération exhaustive des remplacements) : **100 % sans remplacement, ~90 % sur 1 à 3
remplacements**.

Ce n'est **pas un défaut introduit par le retournement** : c'est exactement le taux auquel
la couleur *annoncée* peut déjà se retourner aujourd'hui quand quelqu'un se désiste. La
règle « la couleur annoncée fait foi » est donc appliquée au mieux, pas absolument. Si on
voulait la rendre stricte, ce serait en départageant les égalités de `_anchorColors`
(aujourd'hui silencieusement résolues par `_halfHash`) — et il faudrait le faire des deux
côtés à la fois, front **et** `lock_session.py`, sous peine de les faire diverger.

⚠️ **Ne pas « corriger » un retournement en éditant `players` dans `SESSIONS` après le
lock** : c'est la compo figée, et la règle des 21h30 interdit d'y toucher.

### ⚠️ Changer une règle ne recalcule rien : il faut republier (21 septembre 2026)

`syncSharedTeams` **et** `lock_session.py` reprennent la ligne `slot_sessions` **telle
quelle** dès que `roster_key` correspond aux dix titulaires effectifs. Ils ne regardent
alors ni les notes, ni la contrainte `together` : plus personne ne recalcule.

Conséquence contre-intuitive : **un changement qui ne touche pas le roster n'a aucun
effet.** Le 21 septembre, ajouter `together:['Quentin','Invité']` au créneau et corriger
la note de l'Invité n'a rien changé du tout — le dry-run du lock rendait la compo
d'avant, Quentin et l'Invité toujours séparés. Le message « compo publiée absente ou
périmée » **n'apparaît pas** dans ce cas : de son point de vue la compo est parfaitement
à jour.

`republish_compo.py <slot_id>` force la régénération et republie (`--dry-run` pour voir
sans écrire). Il recalcule le roster exactement comme le lock, rejoue l'algo dans node
depuis `index.html`, réancre les couleurs sur la compo annoncée, **refuse de publier si
la contrainte `together` n'est pas respectée**, et relit la ligne après écriture.

`--blue <joueur>` impose en plus la couleur : l'équipe de ce joueur portera le bleu. La
consigne est appliquée **après** `_anchorColors`, qu'elle prime — c'est une décision du
groupe, pas une orientation calculée — et le script refuse de publier si elle n'est pas
tenue. ⚠️ **Une couleur imposée n'est exprimable nulle part dans l'algo** :
`_genBalancedTeams` ne connaît que `together`. Si le roster bouge après coup, la couleur
ne tient plus que par `_anchorColors` (majorité des rescapés, ~90 %, cf. plus haut) —
relancer le script si elle a sauté.

**Fait le 21 septembre 2026** : compo republiée avec `together:['Quentin','Invité']` et
`--blue Spy`, après arbitrage de l'utilisateur entre deux lectures de sa consigne. Les
deux avaient été calculées : « les trois en bleu » donnait 68,5 – 69,5 et 13 d'écart de
critères, « contraintes séparées » 69 – 69 et 3 — c'est celle-ci qui a été retenue, et
Quentin et l'Invité se retrouvent donc en **blanc**. Quand une consigne de compo peut se
lire de deux façons, **calculer les deux et faire trancher** : l'écart d'équilibre était
le seul argument utile, et il n'était pas devinable.

**À lancer avant 21h30**, et **après** que le changement d'`index.html` est mergé dans
`main` : le script lit le fichier local, mais les navigateurs, eux, régénèrent à partir
de la version déployée — republier avant le merge laisserait un visiteur avec l'ancien
fichier réécrire la compo sans la contrainte.

⚠️ **`Invité` est un nom générique partagé.** `PLAYER_NOTES['Invité']` valait `{note:17,
sm:46}` — une copie exacte de la ligne de Raphaël, posée pour un invité précédent, pas
pour celui du soir. `CRITERIA['Invité']` est **toujours** cette copie (radar d'un joueur
à 17 sur une fiche à 14) : le corriger demanderait d'inventer sept notes sur quelqu'un
qu'on n'a pas vu jouer. Plus gênant : `_getPlayerForm('Invité')` **accumule la forme de
tous les invités successifs** (au 21 septembre, −0,5 hérité de la défaite du 14, jouée
par Samba). Demander le niveau à l'utilisateur et remettre la note à jour **à chaque
invité** ; la vraie correction serait un nom par invité, comme `Samba`.
**Samba a désormais un vrai profil** (s32, 7 décembre 2026 : `name:"Samba"`, note 17 / sm 54, stats propres) — ses titres et ses votes s'inscrivent sous son nom, plus sous « Invité ». Les mentions « Invité (Samba) » des sessions s20 et s26 ci-dessous restent historiques.

**Appliqué le 19 septembre 2026 sur `ins_sep_21`**, à la demande du groupe : la Blanche
passe d'Alex/Ibrahima/Landry/Quentin/Spy à Edouard/Gugu/Johann/Khalid/Rémi (équilibrage
67,5 – 67). Le lock du 21 a été simulé dans la foulée (copie du dépôt, `now` forcé au lundi
21h35, écriture neutralisée) : ni « compo publiée absente ou périmée » ni « couleurs
inversées » — il reprend bien la ligne retournée telle quelle, banc Henri, Dylan, Thibault.

Avant de mettre à jour un score, **toujours demander** : "Quelle est la composition exacte des deux équipes ?" si elle n'a pas été confirmée explicitement dans la conversation.

## Règle : mise à jour automatique après un score

Quand l'utilisateur donne le score d'un match (ex : "s9 : 12-5 Blanche"), effectuer **dans cet ordre** :

1. **SESSIONS** — mettre à jour `score` et `scoreWinner` de la session concernée (`'A'` si Blanche gagne, `'B'` si Bleue gagne)
2. **PLAYER_STATS** — incrémenter `played` (+1) et `wins` (+1 si gagné) pour chaque joueur présent dans `s.players`, **en lisant la composition depuis le screenshot ou la confirmation explicite de l'utilisateur**, pas depuis le HTML (qui peut être désynchronisé)
3. **PAIR_STATS** — pour chaque paire de la même équipe dans `s.players`, incrémenter `together` (+1) et `wins` (+1 si gagné)

**NE PAS TOUCHER** :
- Le tableau `players` (compositions d'équipes) de la session — il est déjà validé
- `PLAYER_NOTES` (notes de base et sm) — jamais modifié sur un score
- Les notes ajustées et statuts (Maudit / En galère / En feu / Invincible / En forme) sont **calculés dynamiquement** depuis `SESSIONS` via `_getPlayerForm()`, ils se mettent à jour automatiquement une fois `scoreWinner` renseigné

Mettre à jour la table Sessions dans CLAUDE.md après chaque score.

### Saisie du score depuis le site (sans code) — opérationnelle depuis juillet 2026

Le formulaire s'affiche sous le terrain à partir de 22h30 Paris le soir du match, uniquement sur une entrée `SESSIONS` sans score (donc après le lock). Chaîne complète :

`formulaire` → Edge Function `submit-score` → **`GITHUB_PAT`** → `workflow_dispatch` sur `set-score.yml` → `set_score.py` + `update_stats.py` → commit « Auto : score … » poussé sur `main`.

**Réservée aux liens perso depuis le 12 décembre 2026** (choix de l'utilisateur : « joueurs avec un lien
activé, plus l'admin »). Le premier score envoyé l'emporte (`set_score.py` n'écrase jamais) : on ne le
laisse plus à n'importe qui. `submit-score` exige l'en-tête `x-player-token` et le vérifie par
`player_whoami()` (403 « Réservé aux joueurs avec leur lien perso » sinon) ; sans lien, le site affiche
« 🔒 Le score se saisit avec ton lien perso » à la place du formulaire. **Trace** : le prénom part dans
l'entrée `by` de `set-score.yml`, et le commit devient `Auto : score s33 → 8-6 (A) · saisi par Khalid`.
Le même jour, les entrées du workflow sont passées par l'environnement (elles étaient interpolées par
`${{ }}` dans le script shell du commit : injection possible depuis un formulaire public).
Le test à blanc ci-dessous demande donc maintenant un jeton : `-H "x-player-token: <jeton admin>"`.

⚠️ **`GITHUB_PAT` est un token GitHub stocké dans les secrets Supabase** (Project Settings → Edge Functions → Secrets), pas dans les secrets GitHub. Il doit être *fine-grained*, limité au dépôt `five-lundi`, avec la permission **Actions : Read and write**. Il expire — et son expiration est passée inaperçue de mai à juillet 2026, période pendant laquelle la saisie sur le site n'a jamais fonctionné et où tous les scores ont été rentrés à la main.

Diagnostic en une commande (payload volontairement invalide, rejeté avant tout appel à GitHub) :
```bash
curl -s -X POST "$SB_URL/functions/v1/submit-score" -H "Authorization: Bearer $SB_KEY" \
  -H 'Content-Type: application/json' -d '{}'
```
- `Champs manquants` → la fonction répond, le PAT n'est pas en cause
- `Bad credentials` (401) → **PAT expiré ou absent** → le régénérer et le redéposer
- `Resource not accessible by personal access token` (403) → PAT valide mais **permission Actions manquante**

⚠️ **`curl` ne teste pas le chemin du navigateur.** Il n'effectue pas de préflight CORS : une chaîne validée en `curl` peut échouer depuis le site. C'est arrivé le 27 juillet 2026 — le formulaire affichait « Erreur réseau » (le `catch` de `_submitScore`, donc un `fetch` qui échoue, à ne pas confondre avec « Erreur : … » qui vient d'une réponse de la fonction) parce que la réponse au préflight n'autorisait que `Content-Type` alors que le POST envoie aussi `Authorization`. Vérifier le préflight explicitement :
```bash
curl -s -i -X OPTIONS "$SB_URL/functions/v1/submit-score" \
  -H "Origin: https://augustintiberghien.github.io" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: authorization,content-type"
```
`access-control-allow-headers` doit mentionner `authorization`.

⚠️ **`deploy-functions.yml` déploie toutes les fonctions d'un bloc** : si une seule échoue au bundling, aucune n'est déployée. Le 27 juillet, `send-push` n'a pas pu résoudre `https://esm.sh/@supabase/supabase-js@2` (522, panne CDN) et a bloqué le déploiement de `submit-score`, qui n'a pourtant aucune dépendance externe. Symptôme : `failed to create the graph`. Remède : relancer le workflow une fois le CDN rétabli.

**Les autres téléphones suivent seuls (15 décembre 2026).** Avant, seul le téléphone qui avait envoyé le score
guettait sa publication : les autres gardaient le formulaire vide jusqu'à un rechargement manuel — et l'appli de
l'écran d'accueil ne se recharge pas quand on la rouvre. `_scoreWatch()` : tant qu'une session commencée depuis
moins de 2 jours n'a pas de score, chaque page ouverte relit `index.html` sur le serveur (`_scorePublished`, cache
contourné) toutes les 30 s, au retour au premier plan (`visibilitychange`, `pageshow`) et recharge dès que le score
y est — jamais pendant une saisie (`_reloadSafe`). Délai réel : ~1 min après l'envoi (workflow + Pages).

**Test à blanc sans rien casser** : renvoyer le score **déjà enregistré** d'une session passée (ex. `{"session_id":"s16","score_a":14,"score_b":8}`). `set_score.py` refuse de modifier une session qui a déjà un `scoreWinner` et sort en succès, donc toute la chaîne est exercée sans écrire de score. Repli si Supabase est en cause : déclencher `set-score.yml` directement en `workflow_dispatch`.

**`update_stats.py` recalcule tout depuis zéro** — `SESSIONS` **et** les tournois de `INSCRIPTION_SLOTS`. Ne jamais retirer la prise en compte des tournois : sans elle, le recalcul efface les 60 apparitions du 22 juin. Les joueurs vus uniquement en tournoi, ainsi que le nom générique `Invité`, sont volontairement écartés des stats, mais leurs matchs restent comptés pour leurs coéquipiers.

## Vote MVP
- Ouverture : 22h30 Paris le soir du match
- Clôture : 10 votes atteints OU 22h30 le lendemain
- Timezone : toujours via `toLocaleString('en-US', {timeZone:'Europe/Paris'})`
- **Résumé MVP** : le code d'appel direct à l'API Anthropic a été supprimé (juin 2026 — il partait sans clé et ne marchait pas). Le résumé/article est rédigé par Claude **au débrief après chaque match** et poussé manuellement dans le HTML (`ARTICLES`). À la clôture du vote, le site affiche les commentaires bruts des votants.

### Résultat du vote : direction « À la une » (15 décembre 2026)

Une fois le vote clos, `_renderMvpInner` pose `.mvp-done` (et `.has-hero`) sur `#mvp-section` (classes retirées
par `renderMvpSection` à chaque rendu). Le dernier match à gagnant unique s'affiche en **carte « À la une »** :
fond vert nuit, portrait en duotone vert/or (mêmes règles `.uc-ph`, `lo` posé au chargement pour les petites
photos), pastille or « Homme du match », ligne « Cinq blanc · victoire 10-7 · 14 décembre » (segments insécables),
prénom en capitales, « 5 voix sur 10 ». **Depuis le 16 décembre 2026, tous les matchs ont cette carte**
(avant : seulement le dernier, les anciens gardaient l'ancien bloc 🏅 + photo ronde) : l'animation et les confettis
restent au dernier (`big`), une égalité devient « Égalité · hommes du match » / « SPY ET JOHANN » / « 3 voix chacun »
sans portrait (`.mvp-hero-tie`, `.no-ph`), et le score de la ligne se lit du côté du joueur (« victoire 12-4 »).
`.mvp-section` est en `box-sizing:border-box` et n'a plus la règle mobile `100vw - 1rem` : elle débordait de 16 px
à droite de l'en-tête sur téléphone. Puis « Le décompte » (barres plates, gagnant en dégradé or, `.is-win`) et
« Ce qu'ils en disent » (citations à guillemet typographique, sans les guillemets droits). Le rappel perso (lien perso) vient **en pied de carte** : « 2 voix reçues · ton vote : Ibrahima » et les commentaires reçus ; **« Aucune voix » n'est jamais écrit** (0 voix → « Ton vote : Alex » seul, rien si pas voté). Égalités et anciens
matchs : même carte, sans portrait ; ⭐ et 👑 retirés. L'animation de première visite est gardée (portrait qui
glisse, confettis). Demande de l'utilisateur : l'ancien bloc « faisait vieux » à côté de la nouvelle DA.

### Alignement sur la direction « À la une » (15 décembre 2026)

Revue design demandée par l'utilisateur (« ce qui fait outdated depuis les liens perso ») :
- **Onglet Inscriptions** : en-tête de rubrique `.une-h`, une carte `.fm` par créneau (même famille que
  « la compo se monte ») : titre d’état (« Complet · 2 sur le banc » / « La compo se monte »), décompte, jauge,
  dix médaillons (toucher = se désinscrire, `insConfirm`), cases « Libre » (`_insFree` : inscription directe
  pour un lien perso, sinon focus sur le choix du prénom), banc numéroté par ordre d'entrée (`.ins-rk`),
  📺 sur le médaillon d'un inscrit au match TV. Menu + bouton au gabarit `.mc-btn` (« Sur le banc » en doré
  quand c'est complet). Les identifiants `ins-input-` / `ins-list-` / `ins-count-` sont gardés (doRegister).
- **Feuille de match** : look gardé (choix de l'utilisateur), deux retouches seulement — jauge « confirmés
  sur 10 » sous les compteurs (`.ps-meter`), boutons de relance WhatsApp au gabarit commun `.wa-btn`
  (feuille de match et vote).
- **Presse** : cartes des comptes rendus façon « À la une » — pastille « Compte rendu », `N°33 · date`, titre
  en capitales, chapô sur 3 lignes, pastille du score à la couleur du vainqueur, portrait duotone de l'homme
  du match (`_prLoadMotm` lit les votes une fois et pose les portraits sans reconstruire la liste ; égalité =
  plusieurs portraits).
- **En-tête du match** : tableau d'affichage (carte vert nuit, même largeur que le terrain et la carte du vote — 480 px —, chiffres sans cases, perdant en gris neutre — plus en couleur transparente, le bleu à 40 % virait au bleu-vert sur le fond, 16 décembre 2026 — ; les cases sombres ont été refusées). Toujours
  sans pastille de couleur (refusée). Sous 380 px, les noms d'équipe passent sur deux lignes.
- Stats / Joueurs : laissés tels quels (choix de l'utilisateur).
- **Inscriptions en vert nuit (16 décembre 2026)** : cartes `.fm` (créneaux, et la bannière « la compo se monte » du terrain) et encart « Matchs en intérieur » (`.ins-indoor`) sur le dégradé vert nuit commun. Dans tout le site, **« sur le banc »** remplace « au banc » (titre « Complet · 2 sur le banc », bouton « Sur le banc », messages WhatsApp, fenêtre de désistement) : demande de l'utilisateur, plus clair. Restent « au banc » : les textes des notifications push, écrits dans les migrations SQL (une nouvelle migration serait nécessaire).

### Relancer les votants (15 décembre 2026)

Bouton WhatsApp vert « 📲 Relancer les 4 qui n'ont pas voté » (« Relancer Samba » / « Relancer Flo et Samba »)
tant que le vote est ouvert et qu'il manque des votants (`_voteNudgeBtn`, `nudgeVoters`). Message pré-rempli :
« 🏅 Homme du match de lundi 14 décembre : il manque 4 votes (Flo, Samba…). Votez sur le site 👇 <lien #s33>
Résultat dès 10 votes, sinon mardi à 22h30. » Où : dans la carte du joueur connecté une fois son vote fait,
et en tête de la section du vote pour les autres visiteurs. Sous le bouton, les prénoms concernés et, s'il y en a,
« 🔔 X a aussi le rappel automatique par notification » (`_PUSH.reach.vote_rappel`, le `vote_rappel` de midi).
Même principe que la relance de la feuille de match : aucun envoi automatique, la personne choisit le groupe.

### Le nom du votant est dans le bouton (septembre 2026)

Le bouton d'envoi affiche **« Voter en tant que Khalid 🏅 »** dès qu'un nom est choisi,
et retombe sur « Voter 🏅 » si le select est vidé. Un seul helper, `_mvpBtnLabel(voter)`,
sert les **six** points de passage : rendu initial, `mvpRefreshCards`, `catch` de
`submitMvpVote`, et les trois équivalents du vote de tournoi (`tmotmRefreshCards`,
`submitTmotmVote`). Ne pas en refaire une copie locale — c'est le piège habituel.

**Pourquoi.** Le select « Je suis » ne se pré-remplit pas : le votant choisit son nom à la
main, en haut du formulaire. Sur téléphone il est sorti de l'écran depuis plusieurs scrolls
au moment où on appuie sur « Voter ». Le 14 septembre, un vote est parti sous le mauvais
nom et son auteur ne l'a vu qu'après coup, sur l'écran de confirmation (« merci Khalid ! »)
— trop tard, `mvp_voted_<id>` ayant déjà verrouillé le navigateur. Une **deuxième ligne
fausse** a alors été ajoutée pour rétablir les comptes. Le bouton met l'identité sous les
yeux à l'instant de l'engagement.

⚠️ **Garder « en tant que ».** Sans ces mots, « Voter · Khalid » se lit tout aussi bien
comme « Khalid est mon homme du match » — le bouton deviendrait ambigu sur le sujet même
qu'il doit lever.

**Largeur mesurée** dans Chromium avec la vraie Saira Condensed (récupérée chez Google
Fonts, joignable depuis le conteneur — la police de repli est plus large et fausserait la
conclusion) : `.mvp-section` n'offre que **262 px** de contenu à 320 px de viewport et
302 px à 360 px. Le libellé le plus long tient sur **une ligne dès 360 px** (272 px), passe
sur **deux lignes à 320 px** sans jamais déborder — y compris avec un prénom inventé très
long. **Le CSS de `.mvp-btn` n'a donc pas eu besoin de bouger**, et un `max-width:100%` de
précaution s'est révélé sans effet à la mesure.

⚠️ Ça ne traite que **l'erreur de bonne foi**. Rien n'empêche quelqu'un de voter sciemment
sous un autre nom : seule l'authentification le ferait, et elle reste bloquée (cf.
« Notifications push »). Deux idées étudiées et **non retenues pour l'instant** : comparer
le nom choisi à `presence_name` (déjà en `localStorage`) pour afficher un avertissement, et
surtout **rendre le vote corrigeable** tant que le scrutin est ouvert — c'est la seule qui
aurait évité la deuxième ligne fausse du 14, mais elle demande un `update`/`delete` sur
`votes`, donc de vérifier d'abord les règles RLS avec la clé anon.

### ⚠️ L'ouverture du vote ne doit jamais dépendre du score (corrigé le 4 septembre 2026)

`mvpIsOpen` testait « on est le soir du match après 22h30 » (`mvpMatchNight`) **OU**
« le score est rentré ». Le premier terme retombe à faux **à minuit** : sans score saisi,
le vote disparaissait de 00h00 jusqu'à la saisie — alors que c'est justement la clameur
du vote qui fait rentrer le score. Le défaut n'a jamais mordu parce que le score a
toujours été saisi le soir même (le 31 août, à 23h03, une heure avant le piège).

Le vote court désormais de 22h30 le soir du match à la deadline du lendemain, score ou
pas. `mvpMatchNight` a été retirée avec : elle n'avait que cet appelant, et la laisser
invitait à réutiliser la logique fautive. Le garde-fou `if (!dl) return false;` reste en
tête — c'est lui qui écarte les libellés de créneau (4 mots) et protège `_matchDateParis`.

### ⚠️ Une Edge Function ne doit jamais relayer le statut 204 de GitHub

`trigger-switch` (10ᵉ vote → `switch-session.yml`) faisait
`new Response(msg, {status: gh.status})`. GitHub répond **204 No Content** à un
`workflow_dispatch` réussi, et 204 interdit un corps : `new Response` lève
`TypeError: Invalid response status code 204`, non attrapée → **500**. Le dispatch, lui,
était bien parti. Le webhook DB voyait donc un échec et **rejouait**, chaque rejeu
relançant un run `switch-session` qui dort 3 h. Corrigé le 4 septembre 2026 : succès →
200, erreur → 502.

Règle générale : ne jamais repasser tel quel le statut d'une API tierce dans
`new Response`. Les « null body status » (101, 103, 204, 205, 304) font lever le
constructeur dès qu'un corps est fourni.

### Répétition générale : automatique chaque dimanche (depuis le 17 décembre 2026)

Workflow **« Répétition du dimanche »** (`rehearsal.yml`, dimanche 17h41 UTC, et
`workflow_dispatch` avec une date au choix) → `.github/scripts/rehearsal.py`. Il rejoue
à blanc tout ce qui suit, **n'écrit rien**, et classe chaque maillon ✅ / ⚠️ / ❌ dans le
résumé du run. Au moindre ❌, il ouvre (ou complète) l'issue **« ⚠️ Répétition du
dimanche… »**, notifiée par GitHub ; la répétition suivante qui passe la referme.

| Maillon | Ce qui est vérifié |
|---|---|
| index.html | `scripts/check_index.js` (syntaxe, dates découpées, noms en double) |
| Site en ligne | Pages sert le même `index.html` que `main` (attend jusqu'à 6 min un déploiement) |
| Supabase, préflights | lecture anon ; `OPTIONS` de `submit-score`, `trigger-lock`, `profile-save`, `push-send` avec les en-têtes que le site envoie |
| Saisie du score | `submit-score` avec `{}` → « Champs manquants » |
| Jeton GitHub | `trigger-lock` avec `{"check":"pat"}` : lit le workflow `set-score.yml` avec `GITHUB_PAT`, sans rien déclencher (sonde testée **avant** la fenêtre du lundi soir) |
| Push, déploiement | clé VAPID servie ; `SUPABASE_ACCESS_TOKEN` valide et toutes les fonctions déployées |
| Lock du lundi | `lock_session.py` avec `LOCK_NOW=<lundi>T21:35 LOCK_DRY_RUN=1 LOCK_REPORT=…` : compo publiée à jour (sinon ❌, avec la commande `republish_compo.py`), algo **rejoué dans node même si la compo est à jour** (extraction vérifiée), effectif complet (sinon ⚠️) |
| Score, stats | score déjà enregistré de la dernière session renvoyé à `set_score.py` + `update_stats.py` sur une copie → aucun changement ; `_computeStats(null)` ≡ `PLAYER_STATS` / `PAIR_STATS` |
| Horloges | `_matchDateParis` / `mvpDeadline` du lundi : 22h30 → lendemain 22h30 Paris, sous `Europe/Paris`, `UTC`, `America/New_York`, `Asia/Tokyo` |

« Algo rejoué : répartition différente de la compo publiée » n'est **pas** une alerte : la
forme bouge après chaque match, et le lock reprend la compo annoncée tant que les dix
titulaires n'ont pas changé (cf. « Changer une règle ne recalcule rien »).

Lancer à la main : `python3 .github/scripts/rehearsal.py` (`REHEARSAL_DATE=2026-12-28`
pour un autre lundi, `REHEARSAL_PAGES_WAIT=0` pour ne pas attendre Pages ; une branche non
mergée diffère forcément du site en ligne).

Procédure manuelle d'origine (4 septembre 2026), dont le workflow est la version
automatique :

- **Lock** : copier `index.html` dans un dossier de travail et lancer `lock_session.py`
  avec `LOCK_NOW` / `LOCK_DRY_RUN=1` (avant décembre 2026 : en éditant une copie du script),
  puis lire l'entrée `SESSIONS` produite. Vérifier que le
  message « compo publiée absente ou périmée » **n'apparaît pas** (sinon la compo
  `slot_sessions` est désynchronisée et le lock reshufflera tout).
- **Score** : renvoyer le score **déjà enregistré** d'une session passée à
  `submit-score` (cf. plus haut). `set_score.py` refuse d'écraser et sort en succès.
- **Horloges** : extraire `_matchDateParis` / `mvpDeadline` / `mvpIsOpen` et les exécuter
  dans node avec un `Date` truqué, **sous plusieurs `TZ`** (`Europe/Paris`, `UTC`,
  `America/New_York`) — c'est ce qui prouve que l'heure de Paris ne dépend pas du fuseau
  du visiteur.
- **Garde-fou stats** : après lock + score + `update_stats.py`, revérifier que
  `_computeStats(null)` reproduit `PLAYER_STATS` et `PAIR_STATS` à l'identique.

**`switch-session` est retiré (9 décembre 2026).** Depuis que le lock crée chaque lundi la
session `current:true`, le workflow ne trouvait jamais rien à faire, mais chaque 10ᵉ vote
lançait un run qui dormait 3 h avant de le constater. Workflow supprimé, script dans
`archive/`. Le webhook `webhookvotesclaude` (table `votes`, INSERT) a été supprimé dans
Supabase le 10 décembre, puis le dossier `supabase/functions/trigger-switch`. Le passage au
lundi suivant ne dépend que de l'atterrissage (`_landingSession`) et du lock.

## Section « Récap 25-26 » (bilan de saison) — depuis juillet 2026

Onglet `🏁 Récap 25-26` (vert, à droite d'Inscriptions) ajouté pour le message de fin de saison envoyé au groupe WhatsApp. Contenu **figé, écrit à la main** : chiffres clés, palmarès, top 10 des winrates, section chambrage, sept soirées marquantes, best-of des commentaires de vote, plan d'entraînement estival, annonce de la reprise.

Tout tient dans des tableaux `RECAP_TILES` / `RECAP_PALMARES` / `RECAP_WINRATE` / `RECAP_CAROTIDE` / `RECAP_MOMENTS` / `RECAP_QUOTES` / `RECAP_PLAN`, rendus par `renderRecap()`. Aucune donnée n'est recalculée au chargement, rien n'est lu depuis Supabase : pour modifier un chiffre, il faut éditer le tableau concerné.

**⚠️ Piège des winrates.** Le tableau `RECAP_WINRATE` doit reprendre `PLAYER_STATS`, qui compte **championnat + tournoi du 22 juin**. Une première version filtrait sur le seul nombre de sessions de championnat (`≥ 5 sessions`), ce qui écartait Henri, Quentin et Samy (4, 4 et 3 sessions) alors que `PLAYER_STATS` les compte à 7, 7 et 6 matchs — et qu'ils occupent en réalité les trois premières places. Un onglet Récap qui contredit l'onglet Stats se repère immédiatement : **toujours partir de `PLAYER_STATS`**.

Les stats non stockées dans le HTML (rangs et horodatages d'inscription, nombre de votes donnés/reçus, longueur des commentaires, désistements) proviennent des tables Supabase `registrations`, `presences` et `votes`, interrogeables en lecture avec `SB_URL` + `SB_KEY` (clé anon, en clair dans `index.html`).

Pour une nouvelle saison : dupliquer la section plutôt que l'écraser — le récap 25-26 est une archive.
Depuis le modèle de saison, son onglet n'est affiché qu'en `25-26` (ou tant que la saison
courante n'a joué aucun match).

## Modèle de saison (depuis août 2026)

Une saison court **d'août à juillet** : les 17 journées de mars→juillet 2026 sont la
saison `25-26`, la reprise du 31 août 2026 ouvre `26-27`. La bascule se fait sur le
mois (`_MN[7] = août`) dans `_seasonOfDate(dateStr)`, qui accepte aussi bien
`'27 juillet 2026'` (une entrée `SESSIONS`) que `'Lundi 31 août 2026 · Reprise 🔥'`
(un label d'`INSCRIPTION_SLOTS`, exposants et emoji compris).

**Rien n'est stocké par saison.** `_computeStats(season)` recalcule tout depuis
`SESSIONS` + les tournois d'`INSCRIPTION_SLOTS`, avec exactement les mêmes règles que
`update_stats.py` — y compris l'exclusion des joueurs vus uniquement en tournoi et du
nom générique `Invité`. `season` à `null` = depuis toujours.

⚠️ **Le garde-fou à ne pas perdre** : `_computeStats(null)` doit reproduire
`PLAYER_STATS` et `PAIR_STATS` **à l'identique** (26 joueurs, 200 paires au 10 décembre
2026, après s32 ; recompté dans Chromium, aucune différence). C'est ce qui garantit qu'un onglet ne contredit pas l'autre. Toute modification
du calcul doit être revérifiée contre les tables figées, qui restent la référence et
continuent d'être maintenues par `update_stats.py`.

### Ce que ça change dans l'interface
- **Barre d'onglets** : une ligne de saisons (`.season-row`) au-dessus des onglets de
  dates, pilotée par `_tabSeason`. Elle n'apparaît qu'à partir de la deuxième saison.
  Par défaut on ouvre sur la **plus récente** — c'est là que se joue l'actualité.
- **Vue Stats** : sélecteur `Saison 25-26 / Saison 26-27 / Depuis toujours`, piloté par
  `_statsSeason` (`undefined` = non choisi, `null` = depuis toujours). Par défaut on
  ouvre sur la saison en cours **si elle a des matchs**, sinon sur « Depuis toujours » —
  sinon le classement serait vide entre la fin d'une saison et la reprise.
  Le classement, la section duos « Avec qui je gagne » **et** le palmarès « 🏅 Hommes du match »
  suivent le périmètre choisi.
- **Palmarès « Hommes du match »** (depuis septembre 2026) : filtré par le sélecteur
  comme le reste de l'onglet, et en « Depuis toujours » **découpé par saison** (un filet
  `Saison 26-27 · N titres` avant chaque bloc de médaillons) — un mur continu ne disait
  plus de quelle année venait un titre. Le bandeau « vote en cours » suit la même règle.
- **Vue Joueurs** : les mêmes pastilles, sur la **même variable `_statsSeason`** que
  l'onglet Stats — les deux vues montrent les mêmes chiffres, elles ne doivent pas
  pouvoir être réglées sur deux saisons différentes. La Presse garde son
  `_presseSeason` : lire les articles d'une saison ne doit pas déplacer le classement.
  Les trois vues ont la même barre collante (`.st-bar` / `.st-seg`), cf. « Barre de l'onglet Stats ».
- **Titres d'homme du match : toujours sur le périmètre affiché.**
  `_computeMotmTitles(allVotes, season)` prend la saison en 2ᵉ argument ; le 🏆 de la
  fiche Joueurs et la médaille du palmarès (🥇 ≥3 / 🏅 1) s'en servent tous les deux.
  ⚠️ Le trophée était resté un total de carrière : sur la pastille `26-27`, une fiche
  annonçait « 1 match » et « 🏆 2 ». Un compteur ne doit jamais couvrir une autre période
  que les matchs affichés à côté de lui.
- **Onglet Récap 25-26** : visible en `25-26`, et aussi tant que la saison choisie n'a
  joué aucun match (sinon il disparaîtrait pendant toute la trêve).
- Les **courbes de duos sur le terrain** restent en all-time (`getPairWinRate`,
  inchangé) : elles décrivent l'historique d'une paire, pas une saison.

### Classement : seuil adaptatif (décembre 2026)

Un joueur est classé à partir de **`max(3, ⌈journées de la période / 3⌉)`** matchs (journées = `SESSIONS` avec score
sur le périmètre choisi ; tournois non comptés). Au 10 décembre : 5 en 26-27 (15 journées), 6 en 25-26, 11 en
« Toujours ». Avant, le seuil fixe de 3 mettait Henri et Théo (3 V / 4 M) devant Michael (10 V / 14 M) en Winrate.
La règle s'affiche sous la méthode (« Classé à partir de 5 matchs (un tiers des 15 journées) »). Les non-classés
ne sont plus des lignes grisées mais un seul encadré « Pas encore classés · moins de N matchs : Henri 3V/4M · … »
(classement : 1 153 → 891 px à 390 px de large).
Bouton **« Classer tout le monde »** (dans l'encadré) : vue complète sans seuil (`_rankAll`, non mémorisé), les joueurs
sous le seuil restent grisés ; « Remettre le seuil » sous la méthode. Demande de l'utilisateur : pouvoir se situer quand même.

### Duos : « Avec qui je gagne » (remplace la matrice, décembre 2026)

La matrice 24 × 24 était illisible sur téléphone (≈ 10 colonnes visibles, prénoms coupés,
chaque duo en double) et **son « min. 2 sessions » n'était pas appliqué** : 75 des 145 duos
de la saison n'avaient joué qu'une fois, d'où un mur de 100 % / 0 % sans valeur.

À la place, dans l'onglet Stats : une rangée de pastilles photo (une par joueur, ordre
alphabétique) ; sans sélection, **5 meilleurs duos + 5 duos en difficulté** ; en touchant un
joueur, **ses partenaires classés** (barre, %, `V/M`), puis « Une seule fois ensemble » et
« Jamais ensemble » en gris. Seuil `_DUO_MIN = 2`. Toucher une ligne bascule sur ce
partenaire. Ouvre directement sur le joueur du téléphone (`presence_name`). Le clic ne
repeint que `#duo-list` (`_duoPick`), pour garder la position de défilement des pastilles.
Lignes de 40 px minimum pour le doigt ; vérifié à 320 et 390 px, sans débordement.

**Lien depuis la vue Joueurs** : chaque fiche (liste et dos de la carte) porte un bouton vert
« 🤝 Ses duos › », à côté de « 📰 N articles › ». `_duoOpenFor(nom)` ouvre Stats, présélectionne
le joueur et fait défiler jusqu'à `#duo-sec`. Pas de paramètre de saison à passer : Joueurs et
Stats partagent déjà `_statsSeason`. Bouton masqué pour un joueur sans match sur le périmètre.

### Haut de page en trois blocs : « 2B » (16 décembre 2026)

Demande de l'utilisateur (« cet enchaînement de couleurs, designs, rectangles me chagrine ») : cinq cadres
empilés (calendrier, sections, carte perso, en-tête, terrain) ramenés à trois, tous dans la direction vert nuit.
- **Calendrier + sections dans un seul bloc** (`.cal-block`, fond vert nuit, liseré doré léger) : `buildTabs`
  ajoute la `.nav-row` dans `cal`, sous un filet, sans cadre propre ; le filet `.nav-sep` y est masqué.
- **Inscriptions en crème** (l'accent unique du site) : texte crème, fond et liseré crème légers, plein une fois
  actif. Le vert « go » a été retiré : il faisait une quatrième couleur.
- **La carte perso d'une ligne devient le pied de l'en-tête du match**, en CSS seulement
  (`#session-header:not([style*="none"]) + #me-card > .mc.slim`, `:has()` pour l'en-tête) : « ✓ TU JOUES ·
  4 sur 5 confirmés · Modifier ». La version courte (`.mc-hd`, 7ᵉ et 8ᵉ arguments de `_meSlim`) retire la date
  et la date, que l'en-tête affiche déjà ; l'équipe est dite dans la ligne, **« TU JOUES EN BLEU »** / « CE SOIR
  EN BLANC », le mot à la couleur de l'équipe (`_meTeamWord`). Le soulignement de l'équipe dans l'en-tête et le
  retour de la pastille ont été écartés (« pas super clair », trop de formes colorées). Stats, Joueurs et Presse
  sont en blanc presque plein, sans cadre : Inscriptions reste le seul entouré, mais les autres donnent envie. Les cartes à boutons (« Tu joues lundi 28 ? »), le créneau en formation (en-tête
  masqué), le score et le vote gardent leur carte à part.

### Revue complète du 16 décembre 2026
- **Un seul vert d'action : `#4ade80`** (bouton de la carte perso) — « ✓ Joue » (un ✓ texte, plus l'emoji ✅ dont le vert
  dépend du téléphone), compteur « 8 ✓ jouent », check du terrain, « Ce soir ! », boutons WhatsApp (`.wa-btn`, `.cf-ok-wa`,
  qui étaient au vert officiel #25D366). Gardés au choix de l'utilisateur : « S'inscrire » vert, la pub au milieu de
  l'article, les lignes du classement, l'en-tête « Équipe blanche VS Équipe bleue », le pied « by Claudio » (c'est Claude).
- **Barres Stats / Joueurs / Presse** : même ligne de titre (`_barHead`) — « 📊 Les stats · 16 journées », « 👤 Les joueurs ·
  24 joueurs », « 📰 La presse · 16 articles », puis la période. Les étiquettes `.st-scope` des sections sont **invisibles
  au repos** et n'apparaissent (1,8 s) qu'au changement de période ; le compteur `.pr-count` ne s'affiche qu'avec un
  filtre par prénom. Sur téléphone, `#view-stats` n'est plus en `100vw - 1rem` (sa barre débordait du calendrier).
- **Flèche de forme** sur les fiches Joueurs et la carte FUT (`_wrDelta` / `_wrDeltaHtml`) : ▲ 3 / ▼ 4 = points de
  winrate gagnés ou perdus au dernier match joué sur le périmètre. Pas la note interne, qui reste invisible.
- Accords : « 1 match », « 0 victoire » sur les fiches.

### Barre des sections : Inscriptions mise à part (décembre 2026)

Inscriptions est la seule action du site, les trois autres onglets se lisent. Elle passe donc **en tête**,
en vert « go » mais **discret** (`.nav-row .tab-ins` : fond transparent, liseré vert fin, texte vert adouci —
le fond plein a été jugé trop flashy ; seul l'état actif est plein), séparée par un filet (`.nav-sep`) de `📊 Stats · 👤 Joueurs · 📰 Presse`.
Les emojis restent sur tous les onglets (demande de l'utilisateur).

⚠️ **Pas de décompte sur ce bouton.** Une première version y affichait « 10/10 » (disponibles du prochain
lundi) : refusée — le bouton général mène à **tous** les créneaux, il ne doit pas se lier à une seule
session. Le décompte d'un lundi vit sur l'onglet de sa date.

Mesuré : une seule ligne à 320, 360 et 390 px (padding des onglets passé à `.36rem` pour gagner les 5 px
qui manquaient à 320 px).

### Barre de l'onglet Stats (décembre 2026)

En haut de Stats, une **barre collante** (`#st-bar`, `_stBarHtml`) : la **période**
(`26-27 / 25-26 / Toujours`, sans libellé : les étiquettes de section suffisent) et trois **raccourcis**
(Classement `#st-rank`, Duos `#duo-sec`, MVP `#motm-hof-wrap`). Le raccourci de la section
visible s'allume au défilement (`_stSpy`). Chaque en-tête de section porte une étiquette
`Saison 26-27` / `Depuis toujours` (`_stScopeTag`) qui **clignote** quand on change de
période : c'est ce qui montre que le filtre vaut pour les trois sections.

Changer de période ou de méthode de classement passe par `_stRerender()`, qui garde à
l'écran la section qu'on lisait (sinon on remonterait en haut à chaque clic). Les sections
portent `.st-sec` (`scroll-margin-top` = hauteur de la barre, posée par `_stAfterRender`),
ce qui évite que la barre recouvre un titre après un saut, y compris depuis « Ses duos ».
Joueurs a reçu la même barre (`#jr-bar`, période seule, sans raccourcis) : les trois vues ont désormais le même
sélecteur `26-27 / 25-26 / Toujours`. `_seasonPills` / `_seasonPill`, devenues inutiles, ont été supprimées.

### Forme (notes ajustées) : remise à plat à chaque saison — depuis août 2026

`_getPlayerForm` ne regarde plus que les sessions **de la saison en cours**
(`_currentSeason()`, même bascule d'août que `_seasonOfDate`). À la reprise, tout le
monde repart sur sa note de base : la dynamique de juillet ne traverse pas la trêve.
En début de saison, avec moins de 3 matchs joués, seul le dernier résultat compte
(±0,5) ; le ±1 (trois V ou trois D d'affilée) ne peut apparaître qu'à partir de la
3ᵉ journée.

Les badges 🛡 Invincible / 🔥 En feu / 💀 Maudit suivent la même règle : `getPlayerForm`
(sans underscore, sessions **+ tournois**) prend un 2ᵉ argument `season` — non renseigné
= saison en cours, ce que veulent les badges du terrain ; `null` = depuis toujours. La
vue Stats lui passe le périmètre choisi (`_statsScope()`), pour que la colonne
« 5 derniers » colle aux M/V affichés sur la même ligne. Personne ne porte donc de badge
tant que la nouvelle saison n'a pas 3 matchs (5 pour Invincible).

⚠️ **Trois notions de saison, à ne pas confondre** :
- `_seasonOfDate(str)` — la saison d'une date donnée.
- `_currentSeason()` — la saison la plus récente **présente dans les données** (sessions
  + créneaux ouverts). Pilote les onglets (`buildTabs`) et le périmètre par défaut des
  stats (`_statsScope`).
- `_seasonNow()` — la saison **réelle à la date du jour** (Paris, bascule d'août). Pilote
  la forme et les badges. Pendant une trêve sans créneau ouvert, `_currentSeason()`
  renvoie encore la saison écoulée alors que `_seasonNow()` a déjà basculé : c'est
  voulu, la forme doit être à plat même si aucun créneau n'est encore ouvert.
  Ne pas redéfinir l'une en croyant écrire l'autre — la seconde déclaration écrase
  silencieusement la première.

`lock_session.py` rejoue ces fonctions dans node : sa liste d'extraction inclut
désormais `_MN` et `_seasonOfDate`, sans quoi `_getPlayerForm` planterait au lock.
Toute nouvelle dépendance de l'algo d'équilibrage doit être ajoutée à cette liste.

Pour la saison suivante, il n'y a **rien à faire** : la première session de `27-28`
créera la saison toute seule.

## Section Joueurs (depuis août 2026)

Onglet `👤 Joueurs` : une fiche par joueur — photo, poste, équipe de cœur, matchs,
victoires, winrate, trophées d'homme du match et forme récente. Les stats viennent de
`_computeStats(_statsScope())`, donc la fiche suit **le même périmètre de saison que
l'onglet Stats**.

⚠️ **Les trophées MVP passent par `_computeMotmTitles(allVotes)`**, désormais partagée
avec `buildStatsView`. Ne jamais recalculer les titres ailleurs : c'est exactement le
piège du Récap (deux onglets qui annoncent des chiffres différents).

### Équipe de cœur
`PLAYER_CLUBS` (nom → clé de club) est **vide par défaut** : une fiche sans club
s'affiche normalement, sans écusson. `CLUBS` porte le nom, le code court et les deux
couleurs de chaque club ; `_crestSVG(clé, taille)` en dessine un blason bicolore.

`CLUB_LOGOS` porte les **vrais écussons** en base64, réduits à 96 px : **130 Ko pour les
dix**, contre plus d'un Mo de fichiers source. `_clubBadge(clé, taille)` sert le vrai logo
quand il existe et retombe sur `_crestSVG` sinon — plus aucun club n'est dans ce cas
aujourd'hui, mais le repli reste la porte d'entrée d'un nouveau club.

**Écusson sombre : le champ `fond`.** Un logo foncé sur fond transparent disparaît sur le
fond nuit du site. `CLUBS[clé].fond` (une couleur) demande alors à `_clubBadge` une
pastille ronde de cette couleur derrière le logo, réduit à 78 % pour laisser voir l'anneau.
Seul `tot` l'utilise : le coq de Tottenham est bleu marine et son fichier est transparent à
83 %, contre 49 % pour le suivant. **Mesurer avant de décider** — sur un canvas, part de
pixels transparents et luminance moyenne des pixels opaques : le coq semblait blanc, il est
marine. Clermont est aussi sombre (luminance 71) mais opaque à 62 % : son bouclier rouge et
son lettrage blanc suffisent, pas de pastille.

⚠️ **Un test a démenti l'intuition de départ.** On avait supposé qu'un vrai écusson serait
illisible à 14 px et qu'il fallait des blasons générés. Comparaison faite à la taille
réelle, c'est l'inverse : à 14 px l'identification tient au couple couleur + silhouette,
et les blasons bicolores générés deviennent interchangeables entre clubs de palette
voisine (PSG marine/rouge, LOSC rouge/marine, Toulouse violet/rouge). **Toujours préférer
le vrai logo.**

Wikimedia refuse le téléchargement automatisé de ses médias (`429`, robot policy) : les
logos doivent être déposés à la main dans le dépôt, puis réduits (via Chromium et un
canvas, faute de Pillow ou d'ImageMagick sur la machine).

### Atterrissage : sur quelle session le site s'ouvre (depuis septembre 2026)

`_landingSession()` est **la seule définition** de la session d'arrivée. Elle sert à la
fois à `_loadInscriptionSessions` (qui la rend sur le terrain) et à `buildTabs` (qui
déplie son mois) : deux calculs séparés finiraient par diverger et l'onglet actif se
retrouverait dans un groupe replié.

La règle tient en une comparaison de dates, avec `_matchDayFromLabel` :
- session `current` datée d'aujourd'hui ou plus tard → **on reste dessus**. C'est le
  lundi soir après le lock : le créneau encore ouvert est celui de la semaine suivante,
  y basculer serait une erreur.
- sinon → **le premier créneau ouvert dont la date n'est pas passée**. Pendant la
  semaine on vient voir le match à venir, pas le résultat de lundi dernier.
- une ancre dans l'URL (`#s14`) reste prioritaire sur tout.

Cas limite couvert au passage : si le lock échoue un lundi soir (pas d'entrée
`SESSIONS`, créneau resté ouvert), la session du jour est quand même celle qui
s'affiche — c'est ce qui manquait le 31 août.

⚠️ **« Aujourd'hui ou plus tard » retombait à faux à minuit** (corrigé le
8 septembre 2026). Le mardi à 00h00, la session du match de la veille n'était plus
« datée d'aujourd'hui ou plus tard » : le site quittait le match — score rentré à
peine une heure plus tôt, **vote en cours**, article pas encore écrit — pour le
créneau de la semaine suivante. Constaté à 00h34 le 8 septembre, avec s19 verrouillée
et son vote ouvert jusqu'au mardi 22h30. C'est **exactement le piège de `mvpIsOpen`**
corrigé le 4 septembre, sur une autre fonction : une soirée de five déborde sur le
lendemain, et une comparaison de **journées** ne peut pas le voir.

La règle passe désormais par `_sessionStillLanding(s)`, seule définition du test, et
c'est la **deadline du vote** (22h30 le lendemain) qui dit quand la soirée est finie.
La clôture anticipée à 10 votes ne déplace **volontairement pas** l'atterrissage :
la page ne doit pas sauter pendant que le groupe commente encore le match.

### L'article publié libère l'atterrissage, 4 h plus tard (8 septembre 2026)

Quatre tests, **dans cet ordre, et l'ordre fait tout** :

1. **Le soir du match, on ne quitte jamais la session.** Quoi qu'il arrive par ailleurs —
   c'est ce qui interdit à un article publié à 23h de faire sauter la page pendant que le
   groupe est encore dessus.
2. **Passé la deadline du vote, on est parti.** Ce plafond est testé *avant* l'article, et
   c'est lui qui rend la règle **monotone** : une fois la session quittée on n'y revient
   jamais, même si l'article est déposé le lendemain. Sans ce test placé là, un article
   écrit le mercredi ramènerait tout le monde sur le match du lundi.
3. **Un article publié raccourcit l'attente, mais laisse `_ARTICLE_READ_MS` (4 h) pour le
   lire** avant de basculer sur le prochain créneau.
4. **Sans article — ou sans `publishedAt` —, la deadline du vote comme avant.**

Le raisonnement : l'article s'écrit au débrief, une fois l'homme du match connu (règle
posée par l'utilisateur : « ne publions pas avant de savoir qui est l'homme du match et
les commentaires de chacun »). Sa présence veut dire « c'est raconté ». Les 4 h sont là
pour que ceux qui ouvrent le site dans la foulée tombent sur l'article plutôt que sur la
feuille du match suivant. C'est aussi **un levier volontaire** : publier l'article
programme le passage au match d'après, ce qui compte quand la compo bouge — le
8 septembre, cinq absents étaient déjà déclarés pour le 14.

**`ARTICLES[id].publishedAt`** porte l'horodatage (ISO, `…Z`). Les 18 articles antérieurs
n'en ont pas : ils ne raccourcissent rien, on retombe sur la deadline, donc rien du passé
ne bouge. **À renseigner à chaque nouvel article**, sinon le levier ne sert pas.

Le champ marque **le début de la fenêtre de lecture, pas l'heure du commit** : on peut le
reculer volontairement pour ouvrir tout de suite sur le match suivant. C'est ce qui a été
fait pour s19 le 8 septembre (article en ligne à 10h36, horodatage posé à 08h00) parce que
cinq absents étaient déjà déclarés pour le 14 et que la feuille de match primait sur le
résultat de la veille. Quand on recule, **dire pourquoi dans le commentaire juste à côté** —
sinon la valeur se lit plus tard comme une heure de publication, et elle est fausse.

⚠️ Le test se fait sur `ARTICLES[s.id]`, donc **synchrone** : `_curIsLanding`, qui
s'exécute avant la réponse de Supabase, donne la même réponse que l'atterrissage.

Vérifié sur huit horloges truquées, dont les trois qui comptent : le cas d'origine
(mardi 00h34, vote ouvert, pas d'article → session gardée), un article publié 34 min plus
tôt à minuit (→ session gardée, les 4 h courent), et un article déposé le mercredi matin
(→ **on ne revient pas** sur le match du lundi).

Le premier rendu (`_curIsLanding`, avant la réponse de Supabase) appelle la même
fonction. Il en avait sa propre copie, et deux copies d'une règle de date finissent
toujours par diverger : le terrain aurait peint une session que l'atterrissage
remplace aussitôt.

⚠️ `_monthKey` passe elle aussi par `_matchDayFromLabel` : elle lisait l'année au
dernier mot du libellé, ce qui faisait retomber `'Lundi 31 août 2026 · Reprise 🔥'` sur
2026 en dur. Invisible cette saison, faux dès 2027.

## Compte à rebours : corrigé le 14 septembre 2026

Le matin du match, le compteur affichait **« PROCHAIN MATCH · 7 J 14 H »** — juste au-dessus
de l'onglet « Lun 14 » en surbrillance et de la compo du soir. Deux défauts, indépendants,
dans `getNextMatchDate()`.

**1. Les créneaux ouverts n'étaient pas consultés.** La fonction ne regardait que la session
`current` de `SESSIONS` (le dernier match **joué**, donc passé tant que le lock de 21h30 n'a
pas tourné), puis retombait sur un « lundi prochain » calculé dans le vide. Or c'est
`INSCRIPTION_SLOTS` qui porte le match à venir. Le compteur se trompait donc **tous les
lundis, de minuit à 21h30** — toute la journée du match, celle où on le regarde.

Aggravant : le repli `(1 - getDay() + 7) % 7 || 7` **sautait le lundi courant**. Le `|| 7`
transforme 0 en 7 : un lundi, « le prochain lundi » était celui d'après, même à 8h du matin.

La règle est maintenant « le plus proche 21h30 encore devant nous », pris sur la session
`current` **et** sur tous les créneaux ouverts, la plus petite échéance l'emportant.

**2. Tout se calculait dans le fuseau du visiteur.** `new Date()` pour l'instant courant,
`new Date(y, m, d, 21, 30)` pour la cible (donc 21h30 **locales**), `d.getDay()` local pour
le lundi. Le même instant donnait quatre réponses différentes selon le fuseau — mesuré, le
dimanche 20 à 23h Paris : `22h30` depuis Paris, `1j 00h30` depuis UTC, **`7j 15h30` depuis
Tokyo**, où `getDay()` disait déjà lundi et où le repli sautait donc une semaine entière.

`getNextMatchDate` et `updateCountdown` passent désormais par **`_parisNow()`** des deux
côtés. La convention à tenir est celle de `_slotLocked` : `_parisNow()` rend une Date dont
les champs *locaux* portent l'heure murale de Paris, et toute échéance comparée à elle doit
être construite dans le même repère — **ne jamais mélanger un `_parisNow()` avec un
`new Date()`**, la différence de deux Dates du même repère est juste où que soit le visiteur.

**Effet de bord voulu : « ⚽ Ce soir ! » existe enfin.** La branche `diff <= 0` n'était
jamais atteinte, la cible sautant à la semaine suivante dès 21h30. Une échéance **du jour**
est désormais retenue même passée, donc de 21h30 à minuit le compteur affiche « Ce soir ! »
au lieu de repartir sur lundi prochain pendant que le match se joue.

⚠️ `isResume` (le libellé « Reprise » au lieu de « Prochain match ») comparait
`target.getTime() === SEASON_RESUME.getTime()`. Depuis que les créneaux ouverts sont pris en
compte, la cible peut venir du **créneau de reprise** plutôt que de `SEASON_RESUME` : même
date, même sens, mais plus le même objet, et l'égalité à la milliseconde ne tenait que par
coïncidence. Le test porte maintenant sur la **journée**. `SEASON_RESUME` est à `null` hors
trêve, donc ce chemin ne se reteste pas tout seul : il l'a été sur deux copies truquées
(reprise avec créneau ouvert, reprise sans aucun créneau).

Vérifié sur **sept horloges × quatre fuseaux** (`Europe/Paris`, `UTC`, `America/New_York`,
`Asia/Tokyo`), `Date` truquée dans Chromium : les quatre fuseaux donnent maintenant la
**même** réponse partout, là où l'ancienne version en donnait quatre. Les sept cas :
lundi 9h (`12h30`), 21h29 (`00h01`), 21h31 et 23h50 (`Ce soir !`), mardi 00h10 (`6j21h20`,
on est bien reparti), mercredi, et dimanche 23h (`22h30`).

## Section Presse (depuis septembre 2026)

Onglet `📰 Presse` : tous les articles d'`ARTICLES`, du plus récent au plus ancien, cartes
repliées qu'on déplie sur place. Avant, un article n'était lisible que depuis la session qui
le portait — un seul à la fois, celui du match affiché.

**Rien de nouveau n'est stocké** : la liste est déduite d'`ARTICLES` + `SESSIONS`
(date, score, vainqueur, composition). Écrire un article, c'est toujours ajouter une entrée
à `ARTICLES` au débrief ; elle apparaît dans l'onglet toute seule.

- **Périmètre de saison** : mêmes pastilles et même règle par défaut que l'onglet Stats
  (`_presseScope`, calqué sur `_statsScope`) — la saison en cours si elle a des articles,
  sinon « Depuis le début ». La saison d'un article vient de `_seasonOfDate(s.date)`.
- **Carte Récap** : en `25-26` et en « Depuis le début », une carte verte en fin de liste
  ouvre l'onglet Récap. Le récap est un article comme un autre pour le lecteur, même s'il
  vit dans sa propre vue. Masquée dès qu'un filtre est actif.
- **Filtre par prénom** : pastilles de prénoms sous le champ (`#pr-sug`, `_prSug`), visibles tant
  qu'il a le focus, filtrées par début de prénom, limitées aux prénoms cités sur la période ; le
  joueur connecté (lien perso) en tête, en or. ⚠️ Plus de `datalist` (12 décembre 2026) : sur
  iPhone la liste native ne s'affichait pas. ⚠️ **Champs de saisie à 16 px sur iPhone** (règle `@supports (-webkit-touch-callout:none)` près de `.pr-search`) :
  sous 16 px Safari zoome au toucher et la page reste zoomée. Tout nouveau champ en hérite, ne pas l'annuler. Chaque carte affiche le nombre de mentions **et la couleur portée ce soir-là**
  (`_prWore`), les occurrences sont surlignées dans l'article déplié.

**Mise en page (décembre 2026)** : même barre collante que Stats (`#pr-bar`, classes `.st-bar` / `.st-seg` /
`.st-jump`) avec la période et trois raccourcis comptés — `📰 Matchs N · 🔎 Focus N · 🗄 Archives N` — qui suivent
la période et le prénom filtré (`_prJumpCounts`). Trois sections : comptes rendus (`#pr-matches`), focus en cours
(`#pr-focus-sec`), archives focus (`#pr-arch-sec`). Allumage et re-rendu sur place partagés avec Stats
(`_BAR_VIEWS`, `_barActive`, `_barKeep`, `_barFlash`) : une nouvelle vue à barre s'ajoute à `_BAR_VIEWS`.

⚠️ **Le champ de recherche ne doit jamais provoquer un rendu complet de la vue.**
`_prSearch` ne repeint que `#pr-list` : reconstruire `#view-presse` ferait perdre le focus de
l'input, donc replierait le clavier à chaque lettre tapée sur téléphone.

⚠️ **Frontières de mot obligatoires dans `_prRegex`.** La recherche est insensible à la casse
et aux accents (« remi » trouve « Rémi »), ce qui est indispensable sur mobile — mais sans
`\b`, « remi » comptait **9 mentions** dans l'article du 31 août en surlignant « **remi**se en
route » et « p**remi**ères ». La vraie réponse est 2. Les bornes ne sont posées que si la
requête commence et finit par un caractère ASCII : `\b` ne voit pas les lettres accentuées
comme des lettres, donc un prénom commençant par un accent (aucun aujourd'hui) ne serait pas
trouvé. Recherche et surlignage partagent la même regex — c'est ce qui garantit que le compte
affiché et ce qu'on voit surligné disent la même chose.

⚠️ `renderPresseView` ≠ `renderPresence` (feuille de match). Les deux noms sont voisins dans
un fichier de 20 Mo : toujours vérifier lequel on grep.

### ⚠️ Un rendu tardif ne doit jamais repeindre par-dessus l'onglet ouvert

Défaut **préexistant**, trouvé en testant la section Presse dans Chromium et corrigé au
passage : en cliquant sur un onglet **pendant le chargement**, l'en-tête de session et
« Homme du match » se rempilaient au-dessus de la vue ouverte, et la surbrillance repassait
sur l'onglet de session. Reproduit à l'identique sur Stats, Joueurs, Inscriptions **et**
Presse — ce n'est pas la nouvelle vue qui est fautive, elle héritait du défaut.

Trois appelants tardifs révèlent les sections du terrain sans savoir ce qui est à l'écran :
l'atterrissage (après un `await`), la bannière de créneau qui se rafraîchit, et le timeout de
secours à 6 s quand Supabase ne répond pas. Le point de passage commun est `renderSession`,
qui reprend en plus la surbrillance (`setActiveTab(s.id)`).

Deux garde-fous, tous deux nécessaires :
- **`renderSession`** remasque les sections du terrain et rend son onglet à la vue ouverte
  quand `_visibleViewTab()` renvoie une vue. Le contenu a bien été calculé : il est là au
  retour sur le terrain.
- **L'atterrissage** ne s'exécute plus si une vue est ouverte — il appelle `showPitch()`,
  qui masque les vues, donc le garde-fou de `renderSession` ne peut pas le rattraper.

`_visibleViewTab()` lit l'état **dans le DOM** (quelle vue est en `display:block`) plutôt que
dans une variable parallèle qui finirait par diverger. Toute nouvelle vue plein écran doit
être ajoutée à sa table — et masquée dans les `show*` des autres onglets, comme les
précédentes.

## Fausses pubs (depuis septembre 2026)

Tout vit dans le dernier `<script>` d'`index.html` (« Fausses pubs : carrousel… »), sans
aucun appel réseau ni donnée envoyée. Pour ajouter ou retoucher une pub, **il n'y a que
des tableaux à éditer** :

- `ADS` — une ligne par pub : `[marque, emoji logo, dégradé, emoji visuel, titre visuel,
  texte, site, bouton, badge]`. 20 pubs au 30 septembre 2026.
- `LIKERS` (marque → joueurs qui « aiment »), `ORDERS` (marque → `[libellé, joueur]`,
  la ligne « 🛒 Déjà commandé par… » des pubs ciblées), `COMMENTS` (marque →
  `[joueur, phrase]`). Les photos viennent de `_getPhotoSrc`, initiale en repli.
- `NOTIFS` — les 30 notifications éphémères, `[joueur, texte]`, `*gras*` entre étoiles.

Affichages : un **carrousel** en bas de page (une carte à la fois, 6 s, glisser sur
mobile, flèches sur ordinateur, hauteur qui suit la carte), une **carte fixe au milieu de
chaque article** (`_fakeAdInline`, choisie par l'id de session — même pub à chaque
lecture), l'encart discret **Vestiaire Premium** et les **notifications** (5 par visite,
tirées sans remise ; `localStorage` `fa_notif_seen` retient celles déjà vues).

⚠️ **Mesurer à 320 px après chaque ajout de pub** : la rangée de points grandit avec
`ADS`. À 20 pubs, points + flèches faisaient 326 px et créaient un défilement horizontal
sur **toutes** les pages ; ils tiennent aujourd'hui en ~282 px. Au-delà d'environ
25 pubs, il faudra réduire encore l'écart ou passer à un compteur « 3 / 20 ».

### Spots « À la une » (décembre 2026)

Un bloc éditorial `#une` **au-dessus** des fausses pubs (séparées par un filet « Publicités »), sans
rotation automatique : une **grande carte** (dernier article, sinon homme du match) + un **rail** horizontal de
cartes stats. Direction « sport » : fond vert nuit, titres Saira Condensed en capitales, pastille de rubrique colorée
(`data-k` : press rouge, motm or, duo vert, solo bleu, team orange), portrait **en duotone vert/or + grain** qui se
fond dans la carte (uniformise des photos de définitions inégales ; les 80×100 sont affichées à ~1,9× max, fondues
vers le haut). Chaque carte a des **onglets de période** (chaque saison + « Toujours ») qui la recalculent, est
cliquable en entier (clavier compris) et ouvre la vue concernée au bon périmètre. Le carrousel de pubs, lui, se met
en pause au survol/focus et passe en compteur « n / N » au-delà de 20 cartes.

Tout est dans le tableau `SPOTS` (dernier `<script>`), un générateur `gen(saison)` par spot — renvoie
`{kick, names, big|panel, head, dek, cta}` ou `null` s'il n'a rien à dire (le spot, ou l'onglet, disparaît) :
solo (série de victoires/défaites, meilleur taux, assidu), duos (gagnant, invaincus, zone rouge, **sortis /
tombés en zone rouge** — saison rejouée match par match, seuil 50 %, 4 derniers matchs —, inséparables),
équipes (Blancs/Bleus, matchs serrés), hommes du match (`motmLast`, `motmKing`, via `sbGetAllVotes`) et
`PRESS` (dernier article, photo = homme du match du soir). Tirage de la visite : un duo, un solo, deux autres.
**Rien n'est écrit à la main**, tout suit `SESSIONS`/`ARTICLES` ; les votes sont relus toutes les 2 min et au retour
sur l'onglet. Les séries « en cours » ne s'affichent que sur la saison courante / Toujours (`live(sc)`).
Pour une nouvelle stat : ajouter un objet à `SPOTS`.

⚠️ Les commentaires et « déjà commandé » sont des **propos fictifs prêtés à de vrais
joueurs** : toujours les faire valider par l'utilisateur avant publication.

### Focus : mini-articles individuels hebdomadaires (décembre 2026)

Tableau `FOCUS` (dernier `<script>`, avant la vue Presse) : `{id, session, who:[noms], kind, kicker, headline, sub, body:[{type:'p'|'h3'|'footer',text}], quote?, publishedAt, draft?}`. Écrit au débrief **à la demande de l'utilisateur**, jamais automatiquement ; `draft:true` = invisible. **Toujours faire valider le texte avant de publier** (vrais joueurs, dépôt public).
- Le texte est figé, mais le **bandeau de stats** (V/D, bilan, %, série) est recalculé à chaque ouverture (`_focusRows`) : il ne peut pas contredire le site.
- Affichage : carte violette dans le rail « À la une » tant que `session` fait partie des 3 derniers matchs ; sections « Focus » (en cours) et « Archives Focus » (série terminée, `_focusLive` faux) de l'onglet Presse ; lecture dans la modale `#focus-modal` (`openFocus`). Depuis décembre 2026, les focus **suivent la période** (saison du match `session`, `_focusSeason`) **et le filtre par prénom** de la Presse, comme les comptes rendus.
- **Péremption automatique :** `cond:{run:'D'|'V',min:N}` (`_focusLive`) — le focus ne reste dans le rail que tant que la série en cours du joueur est du même sens et ≥ N (Alex gagne → son focus sur les défaites sort ; une absence ne casse rien). Il passe alors en « archive » dans la liste Presse, avec la mention « série terminée » dans la modale. Toujours renseigner `cond` pour un focus de série.
- **Tirage (décembre 2026) :** uniforme sur toutes les cartes (focus, fiches joueur, records, duos, presse, votes), aucune famille favorisée. Seul le dernier article est boosté : 4 chances sur 10 d'être la grande carte, sinon une place assurée en tête du rail ; jamais la même grande carte deux fois de suite (`localStorage` `une_hero`). Mesuré sur 40 ouvertures : un focus ≈ 5 % du rail, les fiches joueur ≈ 50 % (25 cartes sur ~50).
- **Stock élargi (décembre 2026) :** une fiche par joueur (`pl-<nom>`, `playerFacts`) tire un fait parmi ~14 possibles selon ses données (bilan, meilleure/pire série, couleur fétiche, porte-bonheur, bête noire, buts, carton, suspense, presse, voix reçues, vote réciproque, commentaire reçu) — les 25 joueurs en ont au moins 2, y compris en « Depuis toujours ». S'y ajoutent records (`recBlowout`, `recGoals`, `recTight`, `oneGoal`, `sideRun`), duos (`duoRun`, `faceLop`, `faceEven`), presse (`pressKing`) et votes (`voteFav`). Les votes ne comptent que pour les soirs **clos**.
- **Étiquettes de famille :** la pastille de chaque carte dit ce que c'est — `Focus` (article écrit), `Fiche joueur` (fait calculé sur un joueur, jamais un article), `Joueur`, `Duo`, `Équipe`, `Record`, `Face-à-face` (table `FAM`) ; la période se lit dans les onglets, pas dans la pastille. Les fiches ne tirent un verdict qu'à partir de 3 matchs (« Premiers pas » avant) et les soirées difficiles ne sont citées qu'à partir de 7 buts d'écart.
- **Piège corrigé :** une fonction nommée `list` était écrasée par la variable `list` du carrousel (hoisting dans la même IIFE) — d'où `lst`. Après tout ajout de spot, **rejouer `gen()` sur chaque spot et chaque période** : une exception est avalée silencieusement et la carte disparaît.
- **Tirage figé par visite :** `buildPlan` compose une fois la une + un rail de 8 cartes et ne le refait qu'à l'arrivée des votes ; les relectures toutes les 2 min ne changent donc jamais les cartes affichées.
- Règles : faits tirés des données uniquement (pas de buts ni de passes inventés sans le film du match), ton taquin jamais cruel, vocabulaire « le cinq blanc / bleu ».
- **Focus d'équipe** (15 décembre 2026) : `team:'A'|'B'` avec `who:[]` — le bandeau suit la couleur quels que soient les cinq, `cond` porte sur la série de la couleur, le nom affiché vient de `_focusName` (« Le cinq blanc »). Premier : `blancs-s33`.
- Un focus de série **se met à jour** plutôt que de s'empiler : `alex-s31` est devenu `alex-s33` (nouveaux chiffres, nouveau `session`, `cond.min` relevé).
- Idées d'angles : série de défaites/victoires, montagnes russes, duo sorti de la zone rouge.

### Fiche du match (décembre 2026)
`_jrFiche(s)` / `_jrFacts(s)` ajoutent en tête de chaque article les deux cinq, le score et 2-3 « chiffres du soir » calculés sur `SESSIONS` jusqu'à ce match inclus (stables dans le temps). Rien à écrire à la main.

## Articles : le « long format » (depuis le 16 décembre 2026)

Avant : une page de journal sur papier crème (septembre → décembre 2026), jugée trop
éblouissante sur le fond sombre. Désormais, page de session **et** onglet Presse :

- **Ouverture `_jrHero(s)`** : un SVG calculé — le terrain vu de côté, le cinq blanc à gauche,
  la compo du soir (positions `x`/`y` de `s.players`), et **chaque moitié porte son score en
  chiffres géants, pleins et atténués** (choix de l'utilisateur, préféré aux chiffres
  détourés). Gagnants cerclés d'or, ✓ doré sous le cinq vainqueur. Pas de photo : celle de
  l'homme du match est déjà dans la carte du vote (répétition refusée).
- Puis « Compte rendu » en or, titre Playfair en blanc, chapô, « Par Claude », et le corps
  **posé sur le fond** (Source Serif 4, crème doux, lettrine et intertitres dorés, citation à
  grand guillemet doré, ■ de fin). **La fiche du match passe en pied.**
- **Plus de bilan par couleur** dans la fiche (`_jrFacts`) : les cinq changent chaque semaine,
  « 14 victoires pour le cinq blanc » ne décrit aucune équipe (remarque de l'utilisateur).
  Restent écart record, match le plus prolifique / fermé, décidé à un but.
- Le bandeau « VESTIAIRE · L'hebdo » ne reste que dans la modale des **focus**, qui garde une
  carte vert nuit (`.fm-in .jr-paper`). `_jrMast` et `_jrScore` ont été supprimées.

**Rien de nouveau à écrire chaque semaine** : tout est déduit d'`ARTICLES` (titre,
chapô, blocs `p` / `h3` / `footer`) et de `SESSIONS`. Un seul champ **optionnel** :
`quote: { text, by, ctx }` — une citation mise en exergue avec la photo de `by`, placée
avant le 2ᵉ intertitre. À ne mettre que s'il y a une vraie bonne phrase.

Le corps est construit par `_jrBody` (partagé par `renderArticle` et la Presse — ne pas
en refaire une copie), la typographie par `_frTypo` : espaces insécables dans les
guillemets et avant `: ; ? !`, trait d'union insécable dans les scores (`9‑10`). Ne
**pas** taper d'espaces insécables à la main dans les textes : `_frTypo` s'en charge.
Le champ `kicker` d'`ARTICLES` n'est pas affiché mais reste lu par la recherche de la
Presse : le garder.

Vérifié dans Chromium à 320, 390 et 1280 px : les 33 articles ont leur visuel (10 joueurs
chacun), page de session, Presse et focus, sans erreur ni débordement.

### ⚠️ Langage des articles : le vocabulaire du sport, jamais « la Blanche / la Bleue » (octobre 2026)

Dans le **texte des articles** (`ARTICLES`, débriefs, chapôs, citations d'ambiance), on parle
comme un journal de sport : **l'équipe blanche**, **l'équipe bleue**, **les hommes en blanc**,
**les Bleus**, **les Blancs**, « le onze blanc », « les Bleus s'imposent ». Pas de
« la Blanche l'emporte » ni « la Bleue égalise », qui sonnent comme un jargon d'initiés
(demande de l'utilisateur, 8 octobre 2026).

- **« Le cinq blanc »** / **« le cinq bleu »** : formule préférée de l'utilisateur (8 octobre 2026),
  à employer largement — c'est l'équipe, vue comme un cinq de départ.
- Le vocabulaire du foot passe aussi pour les scores : **« la manita »** désigne un 5-0 (cinq
  buts à zéro, du jargon espagnol). Ne l'utiliser **que si le score est réellement 5-0** — aucun
  match de la saison n'y a encore ressemblé — et ne jamais l'appliquer à un autre écart.
- Varier les formules d'un paragraphe à l'autre plutôt que de répéter « l'équipe blanche ».
- **Boîte à mots, carte blanche à la plume** (« éclate-toi », 8 octobre 2026) — puiser dedans, sans
  recopier la liste, et en inventer d'autres :
  - *les équipes* : le cinq blanc, le cinq bleu, les hommes en blanc, les Bleus, les Blancs, le onze
    (même à cinq), la tunique blanche, les ciel-et-blanc, la bande à X, la défense bleue ;
  - *les victoires* : s'impose, l'emporte, tient bon, fait la différence, plie l'affaire, s'offre le
    match, signe le succès, repart avec les trois points, **la manita** (5-0 exactement), la
    correction (écart ≥ 5), la remontada, le hold-up (victoire contre le cours du jeu) ;
  - *les scores serrés* : un petit but d'écart, au courage, à l'arraché, dans les arrêts de jeu,
    sur le fil, au bout du suspense, tout se joue sur un poteau ;
  - *les moments* : l'ouverture du score, la parenthèse enchantée, le trou d'air, la séquence
    décisive, le coup de collier, la mi-temps du match, le money time, le chrono qui s'affole ;
  - *les joueurs* : le métronome, le renard des surfaces, le dernier rempart, l'homme du match,
    le facteur X, le coup de patte, la patte gauche, le poumon, le sociétaire de la défense.
  Rester **drôle sans être cruel** : le chambrage vise le jeu, jamais la personne, et toute
  formule imagée sur un joueur réel se relit comme les pubs (cf. « Fausses pubs »).
- Ne concerne **pas** les données ni l'interface (`nameA` / `nameB`, libellés des onglets) :
  seul le texte rédigé change. Les notes de ce fichier gardent leur forme abrégée.
- Les 27 articles déjà publiés n'ont pas été réécrits ; ne les retoucher que sur demande.

## Écran de chargement : la vraie limite est la largeur, pas le nombre

`LOADING_PHRASES` (dans `index.html`) porte les phrases affichées sous le ballon pendant
le chargement. Elles sortent **deux par deux**, l'ordre des paires est tiré au hasard à
chaque ouverture, et `_syncLoadingPhrases()` recalcule seul le rythme (2 s par paire) :
**ajouter ou retirer une ligne suffit**, il n'y a rien d'autre à régler dans le JS.

Passé de 8 à **20 phrases (10 paires) le 8 septembre 2026**.

**Il n'y a pas de plafond dans le code.** Ce qui se paie, c'est la visibilité : l'écran
ne vit qu'environ une seconde (`_LOADING_MIN_MS`) et une paire tient 2 s, donc **on ne
voit qu'une paire par chargement**. Chaque paire a exactement `1/nb_paires` chance de
sortir — 25 % à 4 paires, 10 % à 10. En ajouter donne de la variété d'une visite à
l'autre ; ça ne fait jamais lire plus de deux phrases d'un coup.

**La contrainte réelle, mesurée : la longueur.** Le corps de page est un flex
`align-items:center`, donc `#view-pitch` se rétracte sur son contenu : pendant le
chargement la bannière ne faisait que **210 px de large**, et *six des huit phrases
d'origine passaient à la ligne au milieu d'un mot*. `.loading-banner` porte désormais
`width:min(340px,92vw)`, ce qui donne **308 px de texte utile** dès 360 px de viewport.

À la règle : une phrase tient sur une ligne jusqu'à **~290 px** en Saira Condensed
0,8 rem, graisse 600, `letter-spacing:.18em`, en majuscules — soit **28 à 30 caractères**.
Au-delà elle passe sur deux lignes (pas cassé, mais moins net), et sur un écran de 320 px
la limite tombe à ~24 caractères. Se mesurer avec un `<span>` sonde plutôt qu'au jugé :
les majuscules et l'interlettrage coûtent bien plus large qu'on ne le croit.

Liste réécrite par l'utilisateur le 8 septembre 2026, et **les vingt tiennent maintenant
sur une ligne à toutes les largeurs testées** (320, 360, 390, 430 px) : la plus longue,
« Marc n'est toujours pas revenu… », fait 243 px pour 262 px disponibles à 320 px. Les
deux anciennes qui débordaient partout — « Jack s'échauffe pour vous pulvériser… » et
« Spy vise le trophée d'homme du match… », 383 et 378 px — ont été raccourcies de moitié.
C'est l'état à préserver : **mesurer une nouvelle phrase avant de l'ajouter**, la marge
n'est plus que d'une vingtaine de pixels sur petit écran.

⚠️ **Le même texte est en dur dans le `<div id="forming-banner">` du corps de page** :
c'est le tout premier affichage, celui d'avant l'exécution du JS, il ne peut pas être
généré. Le CSS statique (`animation:phraseCycle Ns`, les `nth-child` et les pourcentages
de `@keyframes`) est réglé sur le nombre de paires du moment. `_syncLoadingPhrases()`
remplace les deux au démarrage, donc une divergence ne se voit que quelques dizaines de
millisecondes — mais **ne pas la laisser s'installer** : c'est ce bloc statique qui
s'affiche sur une connexion lente, exactement quand l'écran de chargement sert vraiment.

## Liens perso : savoir qui est qui (décembre 2026)

Chaque joueur peut recevoir un **lien perso** `https://augustintiberghien.github.io/five-lundi/?j=<jeton>`.
Ouvert une fois, le téléphone le retient (`localStorage` `player_token` / `player_linked`), l'envoie dans
l'en-tête `x-player-token` de chaque requête Supabase, et le prénom devient **protégé** : la base refuse
vote, inscription, désinscription et présence sous ce prénom sans le bon jeton.

- **Rien d'obligatoire.** L'adresse du site ne change pas. Un prénom n'est protégé qu'après ouverture de
  son lien (`activated_at`) : ceux qui ne veulent pas de lien continuent avec le menu « Je suis ».
  **`Invité` n'a jamais de lien** (nom partagé) ; un joueur connecté peut toujours inscrire « Invité ».
- **C'est la base qui contrôle**, par des triggers (`guard_player_name` sur `votes`, `presences`,
  `registrations`, migration `supabase/migrations/20261212_player_links.sql`) : la clé anon est publique,
  un contrôle côté site ne protégerait rien. Le site (`_PROTECTED`, `_guardName`, `_lockedOut`) ne fait que
  prévenir avant d'écrire : 🔒 dans les menus, menu du vote figé sur le joueur connecté, badge `🔒 Prénom`
  dans l'en-tête, message d'accueil à l'ouverture du lien.
- **Jetons jamais en clair** : `player_tokens` ne garde que le SHA-256, illisible avec la clé anon. Les liens
  se génèrent avec `supabase/player_links_generate.sql`, **dans l'éditeur SQL du tableau de bord
  uniquement** (les journaux des workflows d'un dépôt public sont publics) ; ne jamais les committer.
  Relançable : un prénom déjà pourvu est ignoré ; la liste `a_refaire` remplace un lien perdu ou transféré
  (l'ancien cesse de marcher, la protection reste). Nouveau joueur : l'ajouter à la liste `joueurs`.
- **Admin** (`player_tokens.is_admin`, migration `20261212b_player_admin.sql`, appliquée le 12 décembre 2026 —
  Gugu est admin) : ce lien agit sous **tous** les prénoms, protégés compris (absence signalée sur WhatsApp,
  vote reçu en privé, inscription pour quelqu'un). Le pouvoir suit le lien, pas un prénom choisi. Côté site,
  `player_whoami()` renvoie `{name, admin}` : `_IS_ADMIN` lève les 🔒, garde le menu du vote ouvert, saute la
  règle « un nom par navigateur et par créneau », et **ne remplace jamais `presence_name`** quand l'admin agit
  pour un autre (le téléphone reste le sien). Nommer un autre admin : `update player_tokens set is_admin = true
  where name = '…'` dans l'éditeur SQL — impossible depuis le site. `player_whoami` sert aussi à oublier un
  lien révoqué (jeton inconnu → `player_token` effacé).
- **Échec d'écriture d'une présence qui n'est pas une protection** (13 décembre 2026) : `sbUpsertPresence` / `sbDeletePresence` lèvent `HTTP <code> <réponse>` et `setPresence` affiche « ⚠️ Réponse non enregistrée » avec ce détail. Avant, le bouton s'allumait puis s'éteignait sans un mot (signalé par Gugu : « je clique sur Je joue, ça bouge pas » ; aucune ligne en base). Demander le texte du message pour diagnostiquer.
- **Refus de la base sans avertissement préalable** (liste `_PROTECTED` pas encore chargée, page ouverte avant
  l'activation) : `sbRegister`, `sbUnregister`, `sbUpsertPresence` et `sbDeletePresence` lèvent `protected`, et
  `_protectedRefused` affiche le même message 🔒 que `_guardName`. Une inscription refusée ne laisse ni
  `ins_reg_<créneau>` ni `presence_name` sous ce prénom (avant le 12 décembre : échec silencieux, et le navigateur
  se croyait inscrit sous le prénom d'un autre).
- Premier lien activé : **Gugu**, le 12 décembre 2026. ⚠️ Ne jamais ouvrir le lien d'un autre pour « tester » :
  l'ouvrir, c'est l'activer, et le téléphone devient ce joueur.
- **Téléphone perdu** : le même lien marche sur le nouveau (il n'est pas à usage unique). Volé : `a_refaire`.
- Le jeton est **retiré de l'adresse** dès l'ouverture (`history.replaceState`) pour ne pas finir dans une
  capture ou un lien recopié.
- **Admin** : le SQL direct et la clé `service_role` passent outre les triggers. `cancel_slot.py` utilise
  `SUPABASE_SERVICE_ROLE_KEY` (secret GitHub) s'il existe ; sans lui, il échoue avec un message clair dès
  qu'un inscrit du créneau est protégé. Les scripts qui ne font que lire (`lock_session.py`…) ne changent pas.
- Les Edge Functions s'appellent avec `sbHeaders(true)` (sans jeton) : leur préflight CORS n'autorise pas
  `x-player-token`. Toute nouvelle Edge Function appelée avec `sbHeaders()` doit l'autoriser.
- Testé sur un Postgres 16 local qui imite Supabase (rôles anon/service_role, `request.headers`,
  `request.jwt.claims`) : 17 scénarios, dont vote sous un prénom protégé sans lien (refusé), avec le lien
  d'un autre (refusé), avec le sien (accepté), PATCH/DELETE de présence et désinscription (refusés), lecture
  de `player_tokens` (refusée). Puis dans Chromium, écritures interceptées.

⚠️ **Erreur de raisonnement à ne pas refaire.** De septembre à décembre 2026, les notifications push sont
restées bloquées sur « authentification d'abord », pensée comme l'authentification de l'app mobile (comptes,
Google, e-mail). Personne n'a cherché plus léger. Un lien perso suffit à savoir à qui on parle : quand un
verrou est jugé « hors de portée », chercher la version la plus simple qui lève le même risque.

## Carte du joueur connecté (décembre 2026)

Pour un téléphone relié à un **lien perso** (`_myLinked()`), une carte **sous l'en-tête du match** (`#me-card`, juste après `#session-header` depuis le 16 décembre 2026 ; avant : entre `#tabs` et l'en-tête, et au-dessus du calendrier jusqu'au 13 décembre)
montre la seule chose que ce joueur a à faire, en grand. Sans lien perso : rien. Pas de titre générique
(« Ton lundi » refusé par l'utilisateur) : la carte s'ouvre sur la photo et « Gugu · lundi 14 décembre »,
le titre est la question elle-même.

- **Largeur** : `#me-card` et `.mc` suivent le gabarit de `.tabs` (`width:100%; max-width:480px`).
- ⚠️ **Une seule largeur sur ordinateur : 480 px** (15 décembre 2026, « les largeurs ça me tend ») — calendrier `.tabs`, carte `.mc`, feuille `.fm` / `#forming-banner`, en-tête du match, terrain, vote, vues Stats / Joueurs / Presse / Inscriptions, « À la une ». Seul l'article façon journal garde sa largeur (papier). Tout nouveau bloc : `width:min(calc(100vw - 2rem),480px)` ou `max-width:480px`, jamais 560.
- **Où** : sur **tout créneau ouvert** qu'on affiche (on clique sur « Lun 21 » → « Tu joues lundi 21 ? »,
  « Tu joues en bleu », « Remplaçant n°4 »…), et l'atterrissage (`_landingSession`) ouvre déjà sur le prochain
  lundi. Un **match joué** ne la porte que s'il est la session d'arrivée (score, puis vote) : rien sur les
  anciens matchs, ni sur Stats / Joueurs / Presse / Inscriptions (`_meSession`). Élargi le 12 décembre 2026
  à la demande de l'utilisateur (« on a souvent 2-3 dates ouvertes d'avance, ça ne fait pas lourd »).
- **États** (`_meSlotHtml` sur un créneau ouvert, `_meMatchHtml` sur une entrée `SESSIONS`) :
  pas inscrit (« Tu joues lundi 14 ? », jauge 10 cases, « Pas cette fois » → `me_skip_<créneau>`) ·
  inscrit sans compo (< 10) · titulaire à confirmer (pastille de couleur, coéquipiers, « 3 sur 5 ont
  confirmé », « la compo peut encore bouger jusqu'à 21h30 ») · **appelé du banc** (même carte en doré :
  dans la compo alors que son rang d'inscription dépasse 10) · confirmé et banc en **une ligne** · absent
  (« Je peux finalement ») · rien de 21h30 à 22h30 · **score** (deux cases où l'on tape les buts au clavier numérique, `_meScoreInput` — les compteurs −/+ ont été retirés le 15 décembre 2026 : « cliquer 10 fois sur + » ; valeurs hors du HTML comparé, comme le commentaire, pour ne pas replier le clavier ; lien perso requis, « Voter
  d'abord » → `me_skipscore_<id>`) · **vote** (tableau d'affichage du score, anneau de la couleur de
  l'équipe, commentaire, pas de vote pour soi) · **a voté** (reste jusqu'à la clôture, cf. plus bas).
- **Aucune règle recopiée** : titulaires = compo publiée, banc = `_rosterOrder`, heures = `_slotLocked`,
  `_matchDateParis`, `mvpIsOpen`. Les écritures passent par les fonctions du site : `doRegister(slot, nom)`
  (2ᵉ argument ajouté, rend sa promesse), `doUnregister`, `setPresence` (donc la fenêtre de désistement +
  WhatsApp), `_mvpCast` (cœur de `submitMvpVote`, extrait) et `_postScore` (cœur de `_submitScore`, extrait).
- **Après-match tout dans la carte** (14-15 décembre 2026, retour de l'utilisateur après s33 : « score affiché deux fois, vote deux fois, le + zoomait », puis « tout dans la carte, c'est plus joli ») : quand la carte porte le match (`_meOwnsMatch`), le bas ne montre plus ni saisie du score ni « Score bien reçu » (`renderScoreForm`), ni rien de la section MVP pendant le vote (`_renderMvpInner` la masque), ni l'en-tête du match (`body.mc-match #session-header`, posé par `_meCardSync` : un seul tableau de score à l'écran). L'admin vote au nom d'un autre par « Admin · voter au nom d'un autre › » dans la carte (`_mvpProxyOn`) : le formulaire du bas s'ouvre sans pré-sélection, et ces votes ne posent pas le verrou `mvp_voted_<id>` du navigateur (`_mvpCast`), donc possibles avant comme après son propre vote. « Voter d'abord » garde la saisie dans la carte : « Score à venir · Rentrer le score › » (`unskip`). **Après le vote, la carte reste** jusqu'à la clôture : « Tu as voté ✓ », score, ton homme du match et ton commentaire, « N votes sur 10 » (votes relus chaque minute, `_meVotesT`), « Résultats à 10 votes ou à 22h30 ce soir/demain ». À 10 votes ou à la deadline, elle disparaît et les résultats s'affichent en bas. Boutons en `touch-action:manipulation` (le double toucher zoomait sur iPhone). La page ne se recharge pas à la publication du score pendant qu'on rédige un vote.
- **Revue lien perso / sans lien (15 décembre 2026)** — la carte est le seul endroit où agir : pour un lien perso (hors admin), pas de bouton « S'inscrire » dans la feuille de match (`_insCtaHtml`), plus de ligne « you-top » à gros boutons en tête de la feuille quand la carte porte le créneau (la ligne reste à sa place, surlignée), plus de jauge 10 cases dans la carte (la bannière « en formation » ou la compo la montrent ; « Ta place est libre : la compo se lance à 10 »), « Inscrit lundi 28 » en une ligne, 🪑 pour le remplaçant. Lien perso d'un joueur qui n'a pas joué : pas de formulaire de vote, « Vote réservé aux dix joueurs du match ». Sans lien : rien ne change, sauf sous « Je suis » : « 🔒 Ton prénom est grisé ? Ouvre ton lien perso… » — le 14 décembre, Michael, non reconnu sur son navigateur, n'avait plus qu'« Alex » de choisissable (seul prénom non protégé sans vote).
- **Revue de tous les scénarios (15 décembre 2026)** — 9 profils (sans lien, lien générique, prénom protégé non reconnu, lien perso titulaire / remplaçant / non inscrit, admin) × 8 moments (vote en cours, semaine, lundi 18h, 21h50 avant lock, 22h10 après lock, 22h45 score, vote, résultats), à 390 et 320 px : aucune erreur, aucun débordement, aucune écriture. Ajouts : **carte « ⚽ Ce soir · cinq blanc »** de 21h30 à 22h30 (`_meTonight`, avant comme après le lock ; ligne fine, l'en-tête du match reste) ; **saisie du score dans la carte pour tout lien perso** sur la session d'arrivée, même sans avoir joué (`_meOwnsScore`, « Pas au match ? Masquer ») ; compteur « 4 votes sur 10 · Résultats à 10 votes ou à 22h30 ce soir » dans la carte avant de voter (`_meVoteWhen`) ; **sans lien, quand plus aucun prénom n'est choisissable**, le formulaire de vote laisse place à « Encore 6 à voter : … · Chacun vote avec son lien perso » (`.mvp-wait`), avec « 🔒 Michael, ton prénom est protégé… » si `presence_name` est l'un d'eux. « À la une » : titres jamais coupés au milieu d'un mot (`fitUne` réduit la police ; « INSÉPARABL-ES » à 390 px).
- **Rafraîchissement** : `_meCardSync()` est appelée par `setActiveTab`, par `renderPresence` (qui pose
  `window._presFor`) et chaque minute. Elle ne repeint que si le HTML change ; le commentaire du vote n'en
  fait pas partie (sinon la minuterie replierait le clavier en pleine saisie).
- Testé dans Chromium, base simulée et horloge truquée : 12 scénarios (dont sans lien, compo figée à
  21h45, 22h10 avant le vote, vote déjà fait ailleurs), écritures vérifiées une à une, 320 px sans débordement.

## « C'est toi » : le joueur connecté mis en avant (décembre 2026)

Pour un téléphone relié à un **lien perso** (`_myLinked()`), le site repère ce joueur partout, **sans rien
réorganiser** (demande de l'utilisateur : « partir de l'existant », design sobre). Sans lien : rien ne change —
`presence_name` n'est qu'une supposition et ne déclenche aucune mise en avant (sauf, comme avant, l'ouverture
des duos).

- **Helpers** (près de `_myLinked`) : `_me()`, `_isMe(n)`, `_youTag(n)` (rend `''` : l'étiquette `TOI` a été
  **refusée par l'utilisateur** — ne pas la remettre, le surlignage suffit ; pas de « Toi : » non plus, « la personne sait qui elle est »). Style commun : liseré or fin `rgba(255,228,155,.3-.5)` + fond à 5 %, rien de plein.
  ⚠️ Ne jamais nommer une variable locale `_me` : elle masque le helper dans toute la fonction (hoisting) —
  c'est arrivé dans `_renderMvpInner` et `_updateSlotUI`, d'où `_myN`.
- **Terrain** : ta carte cerclée d'or (`.is-you-player`).
- **Feuille de match** : ta ligne surlignée, **en carte en tête, sous « Relancer », tant qu'il a une réponse à donner** (un des dix sans « Je joue » : pas répondu ou « Pas sûr ») — `.you-top`, même fond et liseré verts que la carte d'action du haut (`.mc`), prénom en première ligne, trois pilules séparées sur toute la largeur (« ✅ Je joue · ❓ Pas sûr · ❌ Absent »), 42 px. **Dès qu'il a confirmé, sa ligne rejoint la liste avec les autres** (demande de l'utilisateur, 13 décembre 2026 : « rejoindre officiellement la feuille de match »), surlignée comme partout, avec un éclat vert qui s'éteint en 1,6 s (`.you-joined`, `window._youWasTop`). Au banc ou déclaré absent : ligne normale à sa place, surlignée. Historique : ligne agrandie puis sélecteur segmenté, jugés grossiers. C'est la même ligne déplacée après rendu dans `renderPresence`, pas une copie : mêmes boutons, même `setPresence`. Pour toutes les lignes, sous 360 px, l'étiquette « 🟢 Rempl. » / « Banc » passe **sous le prénom** (`.pn-wrap` en colonne) : à 320 px elle faisait passer « ✅ Joue » sur deux lignes. Boutons en `nowrap`, prénom en points de suspension en dernier recours. **Vote clos** : ta barre surlignée, puis « 3 voix reçues ·
  ton vote : Samba » et les commentaires reçus si tu n'as pas gagné (`.mvp-you`).
- **Stats** : ta ligne de classement surlignée (`#rk-me`) et un rappel « Ton classement : 7ᵉ sur 16 · 56 % · Voir › »
  (ou « 4 matchs sur 5 pour être classé ») sous la méthode ; **duos** ouverts sur toi, ta pastille en
  tête ; **hommes du match** : tes médaillons entourés et « Tes titres : … » ou « Pas encore de titre sur
  cette période · ton meilleur score : 3 voix (7 décembre) ».
- **Joueurs** : ta fiche en premier, entourée. **Presse** : bouton « Mes articles · N › » sous le champ de
  recherche (il remplit le filtre existant). **À la une** : ta fiche joueur (`pl-<nom>`) assurée dans le
  rail, juste après le dernier article (`buildPlan`). **Inscriptions** : ta ligne surlignée, « banc · 2ᵉ
  remplaçant » si tu es au banc ; ta case dorée dans la bannière « en formation ».
- Vérifié dans Chromium à 320 et 390 px, avec et sans lien : aucune erreur, aucune écriture, aucun nouveau
  débordement (les 326 px mesurés à 320 px existent aussi sans lien : police de repli, Google Fonts coupé
  dans le test).

## Profils des joueurs (13 décembre 2026)

Demande de Samba : « où déposer ma photo ». Un joueur relié à son **lien perso** remplit lui-même, depuis
**sa fiche de l'onglet Joueurs** (pas d'onglet à part, décision du 13 décembre) : **photo**, **un mot sur
lui** (140 caractères), **équipe de cœur**, **poste préféré**. **Publication directe**, visible de tous.

- **Accès** : bouton doré « 📸 Ta photo, un mot sur toi » sur sa fiche tant qu'elle est vide, puis « ✏️ Mon
  profil » ; le badge `🔒 Prénom` de l'en-tête ouvre aussi le formulaire (`_openMyProfile`). L'**admin** modifie
  ou efface n'importe quel profil depuis la carte ouverte en grand (bouton sous la carte, `_openFut`) ; pas de
  bouton par fiche dans la liste, pour ne pas la charger. `Invité` n'a jamais de profil.
- **Lecture** : table `site_profiles` (clé anon, `select` seulement), copie dans `localStorage`
  `profiles_v1` pour que le premier rendu ait déjà les photos. **Écriture** : uniquement l'Edge Function
  **`profile-save`** (service_role), qui vérifie le jeton par `player_whoami()` ; la table et l'espace photo
  `profils` refusent la clé anon. Migration `20261216_site_profiles.sql` (appliquée via `push-setup.yml`,
  champ `migration_file`). La table s'appelle `site_profiles` : `player_profiles` est réservé aux migrations de
  l'appli mobile.
- **Photo** : recadrée en 12:13 et réduite à **240 × 260, JPEG 0,82** dans le navigateur (canvas), jamais
  agrandie — la règle des photos du site. ~7 à 20 Ko. Nom de fichier `prenom-<horodatage>.jpg`, nouveau à chaque
  envoi (pas de cache à invalider), l'ancien est supprimé. URL publique
  `…/storage/v1/object/public/profils/<fichier>`.
- **Ce que le profil remplace, à l'affichage seulement** : `_getPhotoSrc` (photo du profil d'abord, donc
  fiches, presse, « À la une »…), les cartes du terrain (`_applyProfilePhoto`, appelée avant `_addClubBadge`
  dans les deux chemins de rendu), `_clubOf` (`''` = « aucun club » choisi), `_roleOf` pour le poste des
  fiches. ⚠️ **`PLAYER_ROLES`, `PLAYER_PHOTOS`, `PLAYER_CLUBS` ne sont jamais modifiés** : `_assignPositions`
  lit `PLAYER_ROLES` pour placer les joueurs, et les notes ou l'équilibrage ne dépendent en rien du profil.
  L'étiquette de rôle imprimée sur les cartes du terrain (`crole`) reste celle du fichier.
- **« Autre club… »** (dernière option du menu) : un club hors de `CLUBS` se tape en clair (40 caractères),
  `club = 'autre'` et le nom dans `club_autre` (migration `20261217_site_profiles_autre_club.sql`). Affiché sur la
  fiche par `_clubLabel`, **sans écusson** (aucune clé `autre` dans `CLUBS`, donc `_clubOf` rend `null`). Pour lui
  donner ses couleurs ou un vrai logo : l'ajouter à `CLUBS` (et `CLUB_LOGOS`), puis changer le profil du joueur.
  ⚠️ Une colonne lue par `_loadProfiles` doit exister **avant** le déploiement du site : un `select` sur une colonne
  absente fait échouer toute la lecture des profils. Appliquer la migration d'abord (`push-setup.yml` sur la branche).
- Le mot sur soi est échappé à l'affichage (`_profEsc`), nettoyé côté serveur (caractères de contrôle, espaces).
- Testé : fonction rejouée sous Node contre un faux Supabase (sans lien, jeton inconnu, profil d'un autre,
  bio 141, poste et club invalides, PNG refusé, envoi complet, nouvelle photo → ancienne supprimée, retrait,
  admin sur un autre prénom, effacement) ; migration sur un Postgres 16 local (anon : lecture oui, écriture
  non) ; site dans Chromium à 320 et 390 px (terrain, liste, carte, formulaire, enregistrement), sans erreur
  ni débordement.

## Notifications push (décembre 2026)

Phase 1 en place : **« tu passes titulaire » / « tu repasses au banc »**. Remplace le code de mai 2026, qui
ne pouvait pas marcher (clé VAPID vide, table jamais créée) et n'aurait pas dû : sa table était lisible et
réinscriptible avec la clé anon, et `notify-substitute` envoyait à n'importe quel prénom passé par le
navigateur. Cette fonction et l'ancienne migration ont été supprimées.

### Architecture : la base décide, pas le navigateur
- **Abonnement réservé aux liens perso** : `push_subscribe` lit le prénom dans `x-player-token`, jamais
  dans un menu. Plusieurs appareils par joueur (clé = endpoint). Sans lien : la fenêtre 🔔 propose de
  coller son lien.
- **Détection en base** : trigger `push_on_compo` sur `slot_sessions` (AFTER UPDATE). Il compare l'ancien
  et le nouveau `roster_key` : qui entre → `sub_in`, qui sort en restant disponible → `to_bench`. Comme
  `syncSharedTeams` republie à chaque mouvement **quel que soit le lien utilisé** (perso, général, admin),
  un désistement fait depuis le lien général prévient quand même le remplaçant abonné. Rien n'est
  recalculé côté serveur : c'est la compo publiée qui fait foi.
- **File `push_outbox`**, vidée par l'Edge Function **`push-send`** : réveillée par pg_net à chaque ajout
  dû, et par pg_cron chaque minute (`push-drain`) pour les messages différés. L'appeler ne fait
  qu'envoyer ce qui est dû : sans danger, d'où la clé anon dans la migration.
- **Revérification à l'envoi** (`push_claim`) : un `sub_in` part 2 min après le mouvement et seulement si
  le joueur est **toujours** titulaire. Un ❌ cliqué par erreur puis annulé n'envoie rien (`stale`).
- **Qui agit lui-même n'est pas prévenu** : `push_recent` note les inscriptions et les passages par
  « absent » (triggers sur `registrations` / `presences`). Celui qui revient d'absence et reprend sa
  place ne reçoit pas « tu passes titulaire » ; celui qu'il déloge reçoit « tu repasses au banc ».
- **Garde-fous** : un message par (type, créneau, joueur, compo) ; heures calmes 23h-8h Paris
  (`_push_when`), sauf le jour du match ; abonnements 404/410 supprimés (`push_report`) ; types coupables
  par joueur (`push_settings.muted`, cases à cocher dans la fenêtre 🔔) ; historique purgé à 60 jours.
- **Après le lock de 21h30, plus rien ne part** : la compo vit alors dans `SESSIONS` (index.html), plus
  dans `slot_sessions`. WhatsApp seul.
- ⚠️ `slot_sessions` reste inscriptible avec la clé anon (`anon_all`) : quelqu'un pourrait forger une
  compo et faire partir un « tu joues ». Limité par la vérification (le joueur doit être inscrit et non
  absent) ; le vrai remède serait de faire publier la compo par une fonction.

### Site
- Cloche 🔔 dans l'en-tête (`#push-bell`, verte si activée), fenêtre `#push-overlay` (`_renderPushModal`) :
  guide d'installation sur iPhone hors appli, champ « colle ton lien » sans lien perso, bouton
  d'activation, cases par type, notification de test (`push_test`), désactivation.
- **iPhone** : le push web n'existe que dans l'appli ajoutée à l'écran d'accueil (iOS 16.4+), qui **ne
  partage pas le stockage de Safari**. Pour éviter de recoller le lien : sur iPhone dans Safari avec un
  lien perso, un petit script de `<head>` sert **dès le chargement** `manifest-ios.json`, identique mais
  **sans `start_url`** (iOS peut lire le manifest avant l'ouverture du guide ; la 1ʳᵉ version ne le
  changeait qu'à l'ouverture et l'appli d'un premier essai s'est ouverte sans le lien). Tant que le guide
  est ouvert, `_iosInstallPrep` remet `?j=<jeton>` dans l'adresse (sans l'ancre) : iOS prend l'adresse
  courante comme adresse de départ, l'appli s'ouvre avec le jeton et reconnaît le joueur seule.
  L'adresse est rétablie à la fermeture. **Hors de Safari** (Chrome, Firefox, Edge sur iPhone, navigateurs intégrés à
  Gmail, Instagram… : `_isIOSSafari()` faux), la fenêtre 🔔 ne montre pas ce guide, qui n'y marcherait pas : elle
  dit d'ouvrir le lien dans Safari, avec « 📋 Copier mon lien perso » (`_copyMyLink`), et le message d'accueil
  du lien renvoie vers 🔔. Consigne à répéter dans le message d'envoi des liens : « sur iPhone, ouvre-le dans Safari ». Dans l'appli, bouton « 📋 Coller le lien copié » en secours. Non vérifiable hors d'un vrai iPhone : le champ « colle ton lien » (`_activateToken`)
  reste le filet. ⚠️ Garder `manifest-ios.json` aligné sur `manifest.json` (nom, icônes, couleurs).
- Proposition une fois après sa propre inscription (`_pushNudge`, puis pas avant 30 jours).
- **Cloche à trois états** (13 décembre 2026, `_pushInviteDue`) : lien perso sans notifications → « 🔔 Activer »
  doré + point rouge qui pulse 4 fois puis reste fixe (sans le mot sous 360 px) ; activée → cloche seule, sans
  cadre, à 50 % ; sans lien perso → cloche neutre. **Vraie bulle parmi les fausses** : à un lien perso sans
  notifications, la 2ᵉ bulle de la visite devient « Edouard reçoit déjà les notifs du five (avec 2 autres). Et
  toi ? · 🔔 Toucher pour activer · pour de vrai » (vrai abonné tiré de `push_reachable`), une fois par jour au
  plus (`push_toast_day`) ; toucher ouvre la fenêtre 🔔. Elle prend la place d'une fausse : toujours 5 par visite.
- **Mesure du parcours d'activation** (13 décembre 2026, `20261218_push_funnel.sql`) : `_pushTrack(étape, écran, détail)`
  écrit dans `push_funnel` via `push_track` (prénom tiré du jeton, jamais du navigateur ; sans lien, seule `app_open`
  passe). Étapes : `seen` (cloche dorée affichée, 1/jour), `open` (écran montré : `pret_a_activer`,
  `ios_guide_installation`, `ios_autre_navigateur`, `sans_lien`, `bloquees`, `non_supporte`, `deja_active` ; détail
  = d'où : cloche, bulle, proposition_inscription), `enable`, `perm` (granted / denied / default), `subscribed`,
  `error`, `copy_link`, `paste`, `app_open` (appli écran d'accueil, `reconnu` / `pas_reconnu`). Lecture :
  `select * from push_funnel_summary()` (une ligne par joueur : étape la plus avancée, téléphone, dernière erreur)
  et `push_funnel_anon_apps()`. Table illisible en anon, doublons ignorés 10 min, purge à 120 jours.
- **WhatsApp inchangé** : « se désister + prévenir », « relancer » restent pour tout le monde. Les
  fenêtres de confirmation ajoutent seulement « 🔔 Jack sera aussi prévenu par notification »
  (`_pushConfirmLine`, `push_reachable`), et la feuille de match un 🔔 après les prénoms joignables.
- `sw.js` : affiche `{title, body, url, tag}`, un message par sujet (`tag`), clic → ouvre la session
  (`#ins_dec_21`), ou recharge l'onglet déjà ouvert dessus.
- Un lien révoqué (`player_whoami` vide) désabonne le téléphone (`_pushForget`).

### Envoi : Web Push sans dépendance
`supabase/functions/push-send/webpush.ts` chiffre (aes128gcm, RFC 8291) et signe (VAPID, RFC 8292) en
WebCrypto pur : aucun import `esm.sh` ni `npm:`, donc pas de risque de bloquer `deploy-functions.yml`.
Vérifié en déchiffrant avec la bibliothèque de référence `http_ece` et en vérifiant la signature avec
`node:crypto`. Ne **jamais** relayer le statut du service push dans `new Response`.

### Mise en place (une fois)
1. Merger : `deploy-functions.yml` déploie `push-send`.
2. Lancer le workflow **« Notifications push · mise en place »** (`push-setup.yml`) : applique la
   migration `20261213_push.sql` via l'API de gestion, crée les clés VAPID **seulement si elles
   n'existent pas** (en changer désabonne tout le monde), supprime l'ancienne `notify-substitute`, et
   vérifie que `push-send` sert la clé publique. Si la migration échoue : la coller dans l'éditeur SQL.
3. Depuis son téléphone (lien perso) : 🔔 › Activer → « Notifications activées ✅ » doit arriver.

Diagnostic : `select kind, name, status, detail, send_after from push_outbox order by id desc limit 20;`
dans l'éditeur SQL (`stale` = plus vrai à l'envoi, `no_sub` = pas abonné, `muted` = coupé,
`failed` + `detail` = codes HTTP du service push).

Testé sur un Postgres 16 local imitant Supabase (rôles, en-têtes, pg_net / pg_cron simulés) : 13
scénarios (abonnement sans lien refusé, tables illisibles en anon, désistement depuis le lien général,
republication identique sans doublon, 410 → abonnement supprimé, retour d'absence, désistement annulé
→ `stale`, type coupé → `muted`, créneau passé, heures calmes). Puis dans Chromium : cloche, fenêtre,
abonnement (`pushManager` simulé), service worker réel avec un push livré par CDP, guide iPhone.

### Phase 2 (12 décembre 2026) — `20261214_push_phase2.sql`
- **`compo`** : trigger AFTER INSERT sur `slot_sessions` (première compo d'un créneau) → chaque inscrit
  disponible abonné : « Tu es titulaire, dans le cinq blanc ⚪ » ou « Tu es sur le banc ». Ensuite, seuls
  les changements de **son** statut sont notifiés (`sub_in` / `to_bench`) : un rééquilibrage qui change
  les couleurs ne dit rien.
- **`manque`** : triggers sur `presences` (passage absent) et `registrations` (désinscription). Si un
  créneau **qui avait sa compo** tombe sous 10 disponibles → abonnés non inscrits, **une seule fois par
  créneau** (`ref` vide). Pas de message pour un créneau encore en formation, ni après 21h30 le jour J.
- **`relance`** : `push_friday_nudge()`, pg_cron `0 7,8 * * 5` (UTC ; n'agit qu'à 9h Paris, été comme
  hiver) → titulaires des créneaux des 6 jours à venir sans **aucune** réponse sur la feuille (un ❓
  compte comme une réponse). `push_friday_nudge(true)` force un passage (test).
- Revérification de tous les types dans `_push_still_valid` (appelée par `push_claim`).
- Site : 5 cases dans la fenêtre 🔔 ; sous le bouton WhatsApp « Relancer », « 🔔 Jack reçoit aussi la
  relance automatique du vendredi 9h » (`_pushNudgeNote`). Le bouton reste.
- Migration via `push-setup.yml` (champ `migration_file`, par défaut la phase 2).
- Testé en local : première compo (couleur, banc), manque déclenché une seule fois et `stale` si le
  destinataire s'inscrit entre-temps, relance (❓ exclu, pas de doublon, rien hors vendredi 9h).

### Phase 3 (12 décembre 2026) — `20261215_push_phase3.sql` + Edge Function `push-watch`
- **`manque` va désormais à tout le monde** (inscrits et non inscrits, sur demande de l'utilisateur), toujours
  une seule fois par créneau : « Désistement de dernière minute : si tu es dispo, ou si tu connais quelqu'un… ».
- **`push-watch`** lit l'`index.html` **déployé sur Pages** (pas la branche : une notif ne doit pas devancer
  la page, le déploiement prend 1 à 11 min ; `?t=` contourne le cache) toutes les 5 min (pg_cron `push-watch`) et passe sessions, articles et créneaux à `push_watch(jsonb)` (service role
  seulement). Le parseur (`push-watch/parse.ts`) suppose une session par ligne dans `SESSIONS`, des entrées
  `  'sNN': {` dans `ARTICLES` et une ligne par créneau dans `INSCRIPTION_SLOTS` : **ne pas changer ces
  formats sans le mettre à jour**. Premier passage = initialisation (`push_watch_seen`) : rien n'est envoyé
  pour l'existant.
  - **`article`** : nouvel article (`publishedAt` < 3 j) → tous les abonnés, « 🏅 Homme du match : X ·
    l'article est en ligne » (égalités « X et Y », votes lus dans `votes`).
  - **`slots`** : nouveau(x) créneau(x) ouvert(s), hors tournoi → une notif groupée **10 min après** ; un
    créneau ouvert pendant ces 10 min est fusionné dans la même notif.
  - **`vote`** : dès que le vote est **réellement ouvert sur le site**, c'est-à-dire session présente
    (lock fait) **et** 22h30 passées — un lock en retard décale la notif d'autant, jusqu'à la clôture du
    lendemain 22h30 (lock après minuit : « hier soir », différé à 8h). Aux joueurs, sauf `Invité` et ceux
    qui ont déjà voté. **`vote_rappel`** : lendemain midi, à ceux qui n'ont pas voté, si < 10 votes.
  - **`admin_lock`** (21h45, créneau du jour encore ouvert sans session) et **`admin_score`** (23h30, session
    du jour sans score) → admins seulement (`player_tokens.is_admin`). Cases visibles seulement pour un admin.
- **`recompo`** : une mise à jour de `slot_sessions` qui **garde le même `roster_key`** mais change les
  équipes ne peut venir que d'un geste manuel (`republish_compo.py`, `flip_slot_colors.py`) — le site ne
  republie que quand les dix titulaires changent. Trigger `push_recompo` → titulaires disponibles :
  « Vérifie ta couleur : tu passes dans le cinq bleu 🔵 » (ou « tu restes… mais les équipes ont bougé »).
  `ref` = empreinte de la compo (`_compo_sig`) : deux retouches en 2 min n'envoient que la dernière.
  Un simple changement de positions n'envoie rien.
- **`echauffe`** : `push_tick()` (pg_cron `push-tick`, toutes les 5 min) envoie à 20h30 « Commence à
  t'échauffer, tu joues dans 1h » aux titulaires disponibles de la compo `slot_sessions` du jour.
- Dédoublonnage : contrainte `push_outbox_dedup` `UNIQUE NULLS NOT DISTINCT` (les types sans créneau ont
  `slot_id` NULL).
- Tous les types sont dans `_PUSH_KINDS` (cases de la fenêtre 🔔) et revérifiés dans `_push_still_valid`.
- Testé en local (horloge truquée) : initialisation muette, article avec égalité, créneaux fusionnés,
  tournoi ignoré, alertes admin une fois, vote sans `Invité`, rappel aux seuls non-votants, échauffement
  sans les absents, aucun doublon au rejeu ; phases 1 et 2 rejouées sans régression.

### Revue du 12 décembre 2026 (design + identification + push)
Relecture complète, tournée Chromium à 320 / 390 px (aucun débordement, aucune erreur JS), 6 scénarios
d'identification, 7 scénarios SQL. Corrigé :
- **Cloche verte malgré un réseau coupé** : depuis la retouche du jour même, un échec d'enregistrement au
  démarrage effaçait `push_on`. Désormais **l'abonnement du navigateur fait foi** (`_pushResync`) : `push_on`
  n'est retiré que si le navigateur n'est plus abonné et que la réinscription échoue.
- **Cloche** : zone de toucher ~44 px (`.push-bell::before`), l'aspect ne change pas. Fenêtre 🔔 : Échap ferme,
  croix ✕ collante en haut, cases regroupées (`g` dans `_PUSH_KINDS` : semaine du match / après le match /
  inscriptions / admin) et resserrées — elle tenait sur deux écrans d'iPhone SE.
- **Téléphone déjà relié qui ouvre le lien d'un autre** (l'admin qui teste un lien avant de l'envoyer) :
  `confirm()` avant de basculer. **Lien révoqué** : un message le dit au lieu de disparaître sans bruit.
- **`manque`** : jamais à l'auteur du désistement (marqué `stale`, détail « auteur du désistement ») ni à qui
  s'est déjà déclaré absent ; revérifié à l'envoi contre l'existence de la compo. **`cancel_slot.py` supprime
  désormais la compo avant les inscriptions** : dans l'autre ordre, annuler un créneau annonçait « il manque
  un joueur » à tout le groupe.
- **`echauffe`** : « Coup d'envoi à 21h30 » au lieu de « dans 1h » après 20h45 (remplaçant de dernière minute),
  avec la couleur de l'équipe ; seulement aux abonnés.
- **Étiquette des notifs** (`push_claim`, phase 3) : `compo` / `sub_in` / `to_bench` / `recompo` partagent
  `statut:<créneau>`, `vote` / `vote_rappel` partagent `vote:<session>` — la plus récente remplace l'ancienne.
- Compte à rebours : unités et « Prochain match » éclaircis (contraste ~2,6:1 → lisible).
- Les fausses notifications humoristiques attendent qu'une vraie bulle (`.link-toast`, `.push-nudge`) soit partie.

## Passage à la session suivante
Plus rien à faire : le lock du lundi crée la nouvelle session `current:true`, et
l'atterrissage (`_landingSession`) décide de la session affichée.

## Haut de page et terrain (décembre 2026)
- **Haut de page compact, sans rien replier** : compte à rebours sur une ligne, mois sur une
  seule ligne qui défile (fondu à droite tant qu'il en reste, mois ouvert ramené dans le
  champ). Le terrain commence à ~490 px sur un téléphone de 390 px, contre ~670 avant.
- **Marque compacte** : « VESTIAIRE » un peu plus petit, une ligne fine « Five Lundi · Urban »
  (`.brand-sub`) ; le cartouche noir « FIVE LUNDI » et « Historique des compos » ont disparu.
- **Compte à rebours** : toujours affiché, mais **sans secondes avant la dernière heure**
  (`4 j 20 h 48 m`, puis `05 h 12 m` le jour J, puis `42 m 07 s`, puis « Ce soir ! »). Pas de
  clic vers le match : on atterrit déjà dessus (décision de l'utilisateur).
- **En-tête de session** : une ligne de date au-dessus des équipes (`LUNDI 14 DÉCEMBRE · 21H30`,
  `_renderSessDate` ; l'heure disparaît une fois le score rentré), puis « VS » ou le score.
  Les notes d'équilibrage ont été essayées dans l'en-tête (au centre : lu comme un score ; sous
  chaque équipe) et **retirées à la demande de l'utilisateur** : elles vivent dans le bloc
  Équilibre sous le terrain.
- **Bouton d'inscription** : créneau complet (« S'inscrire sur le banc »), il est en tête de
  la feuille de match (`.ins-cta-in` dans `#presence-section`), plus au-dessus du terrain —
  il passait avant la compo. Créneau incomplet : la bannière « en formation » garde son
  bouton en haut, c'est l'info du jour. L'ancien conteneur `#ins-cta` et `renderInsCta`
  ont été supprimés.
- **Ancre dans l'URL** (`#s32`, `#ins_dec_14`) : ouvre cette session. Elle n'était lue nulle
  part et laissait la page vide ; une ancre inconnue est ignorée.
- **Feuille de match** resserrée (~38 px par ligne) mais **tout le monde reste listé** : c'est
  ce qui sert à relancer ceux qui n'ont pas répondu.
- **Couleur des équipes sur le terrain** : le bandeau du prénom des cartes blanches est blanc
  cassé, prénom foncé (`.team-a .cname`) ; les bleues gardent leur bandeau bleu. La ligne de
  fond de chaque camp est à la couleur de l'équipe qui le défend (`.gl-a` / `.gl-b` dans le SVG
  du terrain ; ⚠️ la règle `.lines [stroke]` écrase tout attribut `stroke`, d'où des classes). La couleur suit l'arrondi des coins et s'efface en dégradé sur la ligne de touche (`#gl-fa` / `#gl-fb`).
  La légende « □ Blanche □ Bleue » sous le terrain a été supprimée (doublon) ; pas de pastille
  de couleur dans l'en-tête (refusée).
- **Bloc Équilibre** (`renderBalanceExplain`), collé sous la légende des duos : deux lignes de
  totaux — la note ajustée de chaque cinq, puis le **total des sept critères** (le SM que
  l'algorithme équilibre aussi), chacune avec son écart —, puis une rangée de sept cases (critères de `CRITERIA`, sommés par
  équipe) qui n'affichent que **l'écart, à la couleur de l'équipe qui mène** (`=` si égal ; la
  somme exacte est dans l'infobulle). Si un joueur n'a pas de critères, seule la note s'affiche.
  Remplace la barre 50 % / 50 %, qui ne parlait que de la note globale. ~160 px de haut.
- **Halos des cartes rognés au bord de l'écran** (`html,body{overflow-x:clip}`, 12 décembre 2026) : le brouillard 💀 Maudit (118 px) d'un joueur placé sur un côté élargissait la page sur téléphone (396 px pour 390), qui flottait sous le doigt. `clip` et pas `hidden` : `hidden` sur `html` et `body` fait de `body` un conteneur de défilement et casse les barres collantes (`#st-bar`).
- **Légende des duos** sous le terrain : bouton « Lignes = victoires ensemble · Duos › »
  qui ouvre Stats sur la section Duos (`_openDuos`).
- **Icônes** : `manifest.json`, `icon-192.png` (aussi utilisée par `sw.js`), `icon-512.png`,
  `apple-touch-icon.png`. L'ancien `logo.png` était un gabarit d'icône iOS vide, jamais
  utilisé : supprimé.

## Sessions existantes
| ID | Date | Score | current |
|----|------|-------|---------|
| s33 | 14 décembre 2026 | 10 – 7 (A) | ✅ |
| s32 | 7 décembre 2026 | 11 – 7 (A) | |
| s31 | 30 novembre 2026 | 14 – 7 (A) | |
| s30 | 23 novembre 2026 | 11 – 7 (A) | |
| s29 | 16 novembre 2026 | 12 – 7 (A) | |
| s28 | 9 novembre 2026 | 5 – 4 (A) | |
| s27 | 2 novembre 2026 | 10 – 7 (A) | |
| s26 | 26 octobre 2026 | 12 – 11 (A) | |
| s25 | 19 octobre 2026 | 11 – 9 (A) | |
| s24 | 12 octobre 2026 | 4 – 12 (B) | |
| s23 | 5 octobre 2026 | 11 – 5 (A) | |
| s22 | 28 septembre 2026 | 12 – 8 (A) | |
| s21 | 21 septembre 2026 | 10 – 9 (A) | |
| s20 | 14 septembre 2026 | 9 – 10 (B) | |
| s19 | 7 septembre 2026 | 9 – 8 (A) | |
| s18 | 31 août 2026 | 10 – 9 (A) | |
| s17 | 27 juillet 2026 | 15 – 10 (A) | |
| s16 | 20 juillet 2026 | 14 – 8 (A) | |
| s15 | 6 juillet 2026 | 11 – 8 (A) | |
| s14 | 29 juin 2026 | 8 – 9 (B) | |
| s13 | 15 juin 2026 | 7 – 10 (B) | |
| s12 | 8 juin 2026 | 10 – 11 (B) | |
| s11 | 1 juin 2026 | 8 – 6 (A) | |
| s10 | 25 mai 2026 | 8 – 7 (A) | |
| s9 | 18 mai 2026 | 12 – 7 (A) | |
| s8 | 11 mai 2026 | 3 – 4 (B) | |
| s7 | 4 mai 2026 | 8 – 12 (B) | |
| s6 | 27 avril 2026 | 9 – 13 (B) | |
| s5 | 20 avril 2026 | 16 – 10 (A) | |
| s4 | 13 avril 2026 | 10 – 8 (A) | |
| s3 | 6 avril 2026 | 14 – 10 (A) | |
| s2 | 30 mars 2026 | 12 – 7 (A) | |
| s1 | 23 mars 2026 | 8 – 16 (B) | |

## Projet parallèle en cours
Application mobile (React Native) iOS + Android pour généraliser le concept à toutes les équipes de five.
- Modèle : freemium (pubs) + abonnement équipe (~5-10€/mois)
- Killer feature : articles L'Équipe auto-générés, vote MVP, stats avancées
- Prochaine étape : doc de vision (nom, positionnement, 5 features core)
- Rythme : ~30 min/jour

## Mobile — Todo backlog

### Coach / gestion sessions
- [ ] **Suppression de session** — bouton dans CoachScreen/SessionDetail (annulation centre ou pas assez d'inscrits), avec confirmation

### Profil joueur
- [ ] **Photo de profil** — récupération auto via Google OAuth si connexion Gmail, sinon upload depuis la galerie
- [ ] **Bio** — champ libre sur le profil
- [ ] **Onboarding première connexion** — wizard : position naturelle sur le terrain (GK / DEF / MIL / ATT), + 1 force principale et 1 faiblesse principale parmi les 6 critères de notation

### Notation & équilibrage
- [ ] **Notation coach** — interface pour noter tous les joueurs sur 20 selon les 6 critères (endurance, vitesse, technique, vision, physique, leadership ou équivalents) ; la position naturelle est remplie par le joueur lui-même
- [ ] **Delta force/faiblesse** — système +1/−1 : comparaison auto-déclaratif joueur vs évaluation coach, affiché sur le profil
- [ ] **Équilibrage automatique des équipes** — reprendre la logique du HTML (notes + critères + positions) pour générer la compo équilibrée directement dans l'app

### Infra
- [ ] **Authentification** — connexion Google OAuth (+ email/password fallback)
- [ ] **Supabase** — tout automatiser : sessions, inscriptions, votes MVP, stats, articles, profils, photos
- [ ] **Notifications push** — sur le site : phases 1 à 3 en place (décembre 2026, cf. « Notifications push »). Côté app mobile : rien

## Revue du 8 septembre 2026 (tour complet du site)

Passage de tous les onglets dans Chromium avec Supabase branché. Chaîne du lundi soir
vérifiée sur s19 : lock automatique à **21h39** (9 min de retard, dans la fenêtre), score
saisi depuis le site à **23h00**, atterrissage sur s19 le lendemain, vote MVP ouvert
jusqu'à 22h30. Garde-fou des stats revérifié : `_computeStats(null)` reproduit
`PLAYER_STATS` et `PAIR_STATS` **à l'identique** — 24 joueurs, **161 paires** (157 au
24 août, deux journées de plus depuis). Aucune erreur JS sur aucun onglet.

Quatre défauts trouvés et corrigés le jour même :

- **« résultats à midi »** sous le bandeau « vote en cours » de l'onglet Stats. La
  clôture est à 10 voix ou 22h30 le lendemain, jamais à midi — l'heure était en dur et
  fausse depuis que la deadline a bougé. Remplacée par « résultats après clôture », qui
  ne redit pas une règle vivant déjà dans `mvpDeadline`.
- **Teaser d'Inscriptions périmé** : « La trêve est finie. Reprise le lundi 31 août à
  21h30 » s'affichait encore alors que deux journées étaient jouées.
- **`SEASON_RESUME` resté au 31 août 2026**, dans le passé, alors que son propre
  commentaire dit de le repasser à `null` à la reprise. Sans effet (tous les tests sont
  `> now`) mais c'est un piège posé : remis à `null`, avec le mode d'emploi pour la
  prochaine trêve.
- **`getNextMatchDate` lisait la date par `split(' ')` avec `length === 3`** — le piège
  documenté plus haut, tombé trois fois déjà. Il ne mordait pas encore (les entrées
  `SESSIONS` portent une date nue), mais la première date décorée aurait fait tomber le
  compte à rebours sur « lundi prochain » en silence. Passé par `_matchDayFromLabel`.

Deux points laissés en l'état, volontairement :

- **Pas d'article pour s19** dans `ARTICLES` — il s'écrit au débrief, le vote n'était pas
  clos. L'onglet Presse n'affiche donc qu'un article pour la saison 26-27.
- ~~**Le compte à rebours raisonne en heure locale du visiteur**~~ — **corrigé le
  14 septembre 2026**, en même temps qu'un défaut bien plus visible : il ignorait les
  créneaux ouverts et annonçait le match de ce soir dans une semaine. Cf. « Compte à
  rebours » plus haut.

## Joueurs actifs (s33 — 14 décembre 2026)
Blanche ⚪ : Ibrahima, Edouard, Spy, Gugu, Johann
Bleue 🔵 : Michael, Landry, Flo, Alex, Samba
La Blanche l'emporte 10-7 (aucun banc). Équilibrage **73 – 73**. **Neuvième victoire blanche de rang, record absolu** (précédent : 5 en blanc, s15-s19 ; 3 en bleu). Déroulé : 1-0, 2-0, 2-1 (Samba, but de la soirée), 3-1, 4-1, puis Samba touché derrière le genou sur une faute d'Edouard et forfait jusqu'à fin décembre (il finit dans les cages), 8-3, 8-5, 8-6, 9-6, 9-7, 10-7. Score saisi depuis le site par Gugu.
Homme du match : **Ibrahima**, 5 voix sur 10 (Spy, Alex, Johann, Flo, Samba), devant Johann (2), Edouard, Alex et Spy (1). Son deuxième titre après le 5 octobre. Vote clos à 10 voix le 15 décembre à 09h44 Paris. Les blagues du vote sur le genou de Samba ont été gardées dans l'article à la demande de l'utilisateur (« c'est pas hardcore »). Article `ARTICLES['s33']` et trois focus : `ibrahima-s33`, `blancs-s33` (premier focus d'équipe), `alex-s33` (remplace `alex-s31`, sept défaites).

## Joueurs actifs (s32 — 7 décembre 2026)
Blanche ⚪ : Michael, Ibrahima, Jack, Henri, Samba
Bleue 🔵 : Rémi, Khalid, Landry, Dylan, Invité
La Blanche l'emporte 11-7 (aucun banc). Équilibrage **74,5 – 75**. Créneau avec `together:[['Invité','Landry'],['Michael','Samba']]`. **Samba joue sous son propre nom** (profil, première apparition au tableau : 1 match, 1 victoire). Score saisi depuis le site, commit « Auto : score s32 » à 23h23 UTC. Votes à 2 voix au débrief : Khalid et Michael ont voté Samba. Homme du match : **Samba**. Article publié le 8 décembre (`ARTICLES['s32']`), avec le focus `henri-s32` (« Henri, le gardien qui marque »).

## Joueurs actifs (s31 — 30 novembre 2026)
Blanche ⚪ : Cyril, Spy, Dylan, Gugu, Landry
Bleue 🔵 : Michael, Alex, Théo, Hugo, Thomas D
La Blanche l'emporte 14-7 (banc : Jack). Équilibrage **73 – 73**.

## Joueurs actifs (s30 — 23 novembre 2026)
Blanche ⚪ : Rémi, Michael, Johann, Landry, Flo
Bleue 🔵 : Gugu, Edouard, Spy, Dylan, Hugo
La Blanche l'emporte 11-7 (banc : Ibrahima, Raphaël, Jack, Thomas D ; Khalid, Cyril, Alex, Théo absents). Équilibrage **74 – 74** : en notes de base la Bleue était devant (75 contre 71), la forme du moment (+3 contre −1) a refait l'égalité — c'est dans l'article. Déroulé : la Bleue mène six fois (1-0, 2-0, 3-1, 4-3, 5-4, 6-5, 7-6), la Blanche revient chaque fois, puis 4 buts de rang (7-7 → 11-7). Spy marque 3 buts, Gugu aucun.
Homme du match : **Johann**, 6 voix sur 10, devant Flo (4) ; Johann et Flo se sont votés l'un l'autre, aucun vote pour Michael. Vote clos à 10 voix le 24 novembre à 08h21 Paris, article publié à 09h31 Paris (`publishedAt` 08:31 UTC, heure réelle). Débrief dicté par l'utilisateur (Michael chef d'orchestre) ; transcription vocale : « Speech » = Spy, « Gus » = Gugu, « Doudou » = Edouard. Les « 2 lucarnes de Flo » (vote de Johann) ont été confirmées par l'utilisateur : écrites comme un fait. Article dans `ARTICLES['s30']`.

## Joueurs actifs (s28 — 9 novembre 2026)
Blanche ⚪ : Michael, Gugu, Spy, Landry, Raphaël
Bleue 🔵 : Rémi, Flo, Henri, Jack, Alex
La Blanche l'emporte 5-4 (banc : Khalid, Thomas D). Équilibrage **70 – 69,5**. Premier but à la 22ᵉ minute, 5-1 puis remontée bleue
trop tardive. Spy signe 3 des 5 buts blancs (le 1-0 est un but contre son camp de Rémi). Buteurs bleus flous (Jack peut-être 3, Alex 1) : article vague.
Homme du match : **Spy**, 7 voix sur 10, devant Michael, Jack et Rémi (1 chacun). Vote clos à 10 voix le 10 novembre à 00h44 Paris,
article publié à 00h50 (`publishedAt` réel). Débrief reçu par Gugu en texte. Article dans `ARTICLES['s28']`.

## Joueurs actifs (s27 — 2 novembre 2026)
Blanche ⚪ : Michael, Gugu, Spy, Johann, Théo
Bleue 🔵 : Ibrahima, Khalid, Cyril, Landry, Jack
La Blanche l'emporte 10-7 (banc : Thomas D, Edouard). Équilibrage **72,5 – 73**. Homme du match : **égalité Gugu, Spy et Johann**
(vote présenté côte à côte sous un bandeau « Égalité · N votes chacun »). Article dans `ARTICLES['s27']`.

## Joueurs actifs (s26 — 26 octobre 2026)
Blanche ⚪ : Spy, Théo, Jack, Henri, Invité (Samba)
Bleue 🔵 : Michael, Ibrahima, Dylan, Hugo, Quentin
La Blanche l'emporte 12-11. Équilibrage **75 – 75**. Débrief en deux notes vocales (Michael, reporter côté bleu ; Spy, côté blanc),
transcrites avec faster-whisper (même méthode que s25). Homme du match : **égalité 4-4 entre Jack et Samba (Invité)**, Théo et Dylan 1 voix.
Article dans `ARTICLES['s26']`. ⚠️ `Invité` est un nom générique : le titre de Samba s'inscrit sous « Invité ».

## Joueurs actifs (s25 — 19 octobre 2026)
Blanche ⚪ : Michael, Edouard, Hugo, Théo, Jack
Bleue 🔵 : Rémi, Khalid, Dylan, Landry, Raphaël
La Blanche l'emporte 11-9. Équilibrage **74,5 – 75**. Déroulé : 1-0 bleu, but contre son camp de Raphaël (1-1),
puis 2-1, 2-2, 3-2, 3-3, 5-3, 5-4 et un triplé de Hugo en trois minutes pour conclure.

Homme du match : **Hugo**, 6 voix sur 10, devant Théo, Edouard, Landry et Jack (1 chacun). Son deuxième titre
de la saison 26-27. Vote clos à 10 voix le 20 octobre. Débrief reçu en **deux notes vocales de Rémi** (avant-match
et débrief), transcrites avec faster-whisper : `av.open` plante avec la version de PyAV installée (argument
`metadata_errors`), donc décoder soi-même avec ffmpeg (`-f f32le -ac 1 -ar 16000`) et passer le tableau numpy.
Anecdote centrale : les « pauses techniques » de Michael, présentées comme un plan de jeu par Landry (recours, but
en lucarne refusé). Article publié dans `ARTICLES['s25']`.

## Joueurs actifs (s23 — 5 octobre 2026)
Blanche ⚪ : Rémi, Michael, Ibrahima, Tim, Jack
Bleue 🔵 : Gugu, Cyril, Spy, Thomas D, Quentin
La Blanche l'emporte 11-5 (banc : Khalid). Équilibrage **70 – 68,5**, avec `together:['Spy','Gugu','Cyril']`
sur le créneau. 5-5 après une demi-heure, puis six buts blancs sans réponse : plus gros écart de la
saison 26-27, huitième victoire blanche sur les dix dernières.

Homme du match : **Ibrahima**, 8 voix sur 10, devant Tim et Jack (1 chacun). **Son premier titre** —
il n'avait eu qu'une voix par soir, trois fois (s7, s20, s21). Les cinq joueurs de la Bleue ont voté pour
lui. Il passe à 21 matchs / 11 victoires. Vote clos à 10 voix le 6 octobre à 09h29, article publié à
09h40 (`publishedAt` à l'heure réelle). Débrief reçu en note vocale, transcrit par l'utilisateur.

⚠️ **Le lock du 5 octobre est parti avec 2h de retard** : aucun run `schedule` ce soir-là, et les deux
`workflow_dispatch` (22h52, 22h55 Paris) sont restés `queued` ~10 min avant de partir. Le déploiement
Pages a pris 11 min de plus. Même cause que le 31 août : l'engorgement de GitHub Actions. Le filet du
site (`_maybeTriggerLock`) n'a pas suffi seul — personne n'avait ouvert la page après 21h30.

## Joueurs actifs (s21 — 21 septembre 2026)
Blanche ⚪ : Hugo, Ibrahima, Landry, Quentin, Invité (Kylian, le +1 de Quentin)
Bleue 🔵 : Dylan, Edouard, Gugu, Rémi, Spy
La Blanche l'emporte 10-9. Dix-neuf inscrits, neuf désistements. Équilibrage **69 – 69**,
écart nul, et **quatrième journée d'affilée décidée par un seul but** (10-9, 9-8, 9-10,
10-9) — la Blanche gagne six des sept dernières. Déroulé : 1-1 longtemps, puis 3-2, 4-2,
5-2, 6-3, **8-3** (+5), remontée bleue jusqu'à **8-8**, puis 9-8, 10-8, 10-9.

Homme du match : **Landry**, 7 voix sur 10, devant Ibrahima, l'Invité et Hugo (1 chacun).
**Son premier titre** — avant ce soir il n'avait reçu que **deux voix dans toute sa
carrière** (le 15 juin, match gagné par Samy). Il passe de 6 matchs / 2 victoires à 7 / 3.
Article poussé dans `ARTICLES['s21']`, `publishedAt` à l'heure réelle.

**Le match s'est joué sur WhatsApp avant le coup d'envoi.** À 18h11 Hugo découvre la compo :
« Est-ce que je pourrais jouer avec Dylan un jour ? ». Landry : « Non. Sujet suivant. »
Hugo : « ça me fait chier de jouer avec l'invité, Quentin et Ibra. Mais je ne cible
personne. » Il se justifie par « je connais Ibra par cœur, je joue avec lui 1 semaine sur
2 » — **démenti par les archives** : trois matchs ensemble avant ce soir, et une première
fois avec Quentin. Escalade jusqu'au GIF de Payet : « J'allume la mèche en conf de presse,
le reste appartient à l'histoire. » Il gagne, marque beaucoup — et le trophée individuel
qu'il réclamait part chez Landry, pour qui il a lui-même voté. Le vote referme la boucle :
l'invité reçoit la voix de Spy (« le genre de joueur qu'on a envie d'avoir avec soi »),
Ibra celle de Landry, et **Quentin vote pour Hugo**, seule voix de ce dernier.

⚠️ **Le groupe appelle l'algorithme « Claude »** et s'en sert dans le chambrage (« Claude
aime bien séparer les amitiés », « balance pas de fausses rumeurs sinon Claude t'allume
dans la presse »). L'article l'assume sans se mettre en scène : il cite les archives pour
démentir une affirmation, ce qui est le rôle du journal. **Ne pas en faire un règlement de
comptes** — Hugo a gagné le match, l'article le dit, et c'est le vote qui fournit la chute.

⚠️ **Les captures WhatsApp valent mieux que n'importe quel résumé.** Demander le film du
match (règle posée après s19) **et** les échanges d'avant-match quand il y en a eu : ici,
l'article était là.

### ⚠️ Une branche de travail périme en une nuit — toujours rebaser avant d'écrire

Le 22 septembre, l'article a d'abord été écrit dans l'`index.html` de la branche, restée
au **commit d'avant le lock**. Ce fichier ne contenait **ni la session s21, ni le score,
ni les stats à jour** : merger cette branche aurait **effacé de `main` le lock et le
score** poussés automatiquement la veille au soir. Deux chiffres faux étaient déjà dans le
texte (Landry annoncé à 6 matchs / 2 victoires, soit son bilan d'*avant* le match).

Le lundi soir, `main` reçoit **deux commits automatiques** (lock 21h30, puis score). Toute
branche ouverte avant est donc périmée dès le mardi matin. **Avant d'écrire l'article :
`git fetch origin main && git reset --hard origin/main`** (ou rebaser), et vérifier
`grep -c "id:'sNN'" index.html`.

⚠️ Le garde-fou `_computeStats(null)` **ne détecte pas ça** : il compare le fichier à
lui-même, donc il passe au vert sur un fichier périmé. Ce qui l'a révélé : un contrôle du
drapeau `current`, qui annonçait s20 au lieu de s21.

## Joueurs actifs (s20 — 14 septembre 2026)
Blanche ⚪ : Rémi, Ibrahima, Alex, Samba (Invité), Thibault
Bleue 🔵 : Michael, Edouard, Khalid, Henri, Thomas D
La Bleue l'emporte 10-9. Vingt et un inscrits, **onze désistements** : dix
disponibles pile, personne au banc. Deux remplacements à la minute près — Samba entre
le 11 septembre à 12h34, une minute après le désistement de Samy ; Thibault s'inscrit
le 14 à 10h34, une minute après celui de Landry. **Première de Thibault** (1 match,
0 victoire) et deuxième de Thomas D. Équilibrage 66,5 contre 67, et **troisième
journée d'affilée à un but d'écart** (10-9, 9-8, 9-10) ; la Bleue met fin à cinq
victoires blanches de rang, elle n'avait plus gagné depuis le 29 juin.

Homme du match : **Khalid**, 7 voix sur 10, devant Henri, Samba et Ibrahima (1 chacun).
**Son premier titre en championnat** — il avait figuré quatre fois au tableau sans
gagner (2 le 11 mai, 1 le 25 mai, 2 le 8 juin, 3 le 20 juillet), son seul trophée
étant celui du tournoi du 22 juin. Il n'avait plus joué depuis le **20 juillet**,
huit semaines et trois journées manquées.

Le match, d'après le débrief vocal de Rémi : la Blanche s'envole (Samba très fort
d'entrée, reprise de volée d'Alex, doublé de Rémi sorti de sa cage), jusqu'à **+4** —
« un peu humiliant » — puis « énormément d'offrandes de buts à la Bleue, qui avait
juste à pousser la balle ». Khalid trouve « un cinquième poumon », Thomas D remonte
d'un cran, Michael plante le but décisif habituel, et Henri « sauve la baraque » dans
les cages. Verdict de Rémi : « le plus gros vol de l'histoire ».

⚠️ **Deux votes ont été émis depuis le mauvais profil**, et c'est dans l'article :
Henri a voté pour lui-même depuis le profil de Khalid (ligne `voter:'Khalid',
motm:'Henri'`), puis Khalid a fait de même depuis le profil d'Henri (ligne
`voter:'Henri', motm:'Khalid'`, « Évident ! ») — non par erreur mais pour rétablir
les comptes. Les deux s'annulent exactement, le total 7-1-1-1 est celui qu'aurait
donné un scrutin propre. **Ne pas citer « Évident ! » comme un témoignage d'Henri sur
Khalid** : c'est Khalid sur Khalid. La table `votes` reste telle quelle, on ne
réécrit pas des bulletins.

⚠️ **Le débrief est arrivé en note vocale** (m4a). Aucun outil de transcription n'est
préinstallé : `pip install faster-whisper` puis modèle `large-v3` en `int8`, avec la
**liste des joueurs en `initial_prompt`** — sans elle les prénoms sortent faux
(« Bamba », « Raleigh », « Tiddy » pour Samba, Khalid et TD). Sur un prénom qui résiste,
réextraire le clip de quelques secondes et le repasser seul avec le roster : c'est ce
qui a tranché Khalid.

## Joueurs actifs (s19 — 7 septembre 2026)
Blanche ⚪ : Spy, Alex, Cyril, Hugo, Gugu
Bleue 🔵 : Michael, Flo, Edouard, Johann, Quentin
Blanche l'emporte 9-8. Vingt inscrits, trois absents de dernière minute (Samy, Rémi,
Jack), sept sur le banc. Équilibrage à 69,5 partout — zéro d'écart, ce qui **n'est pas
une première** (s12, s14, s16 et s17 aussi ; ne pas répéter l'erreur de la première
version de cette note), mais aucun de ces ex æquo n'avait donné un score aussi serré.
Homme du match : **Spy**, 6 voix sur 10, devant Johann (2), Gugu (1) et Alex (1) —
**son premier titre**, après avoir figuré au vote cinq fois sans jamais le gagner
(1, 1, 2, 2, 3 voix, puis 6). Lock automatique à 21h39, score saisi depuis le site à
23h00 : la chaîne complète a tourné sans intervention. Article poussé dans
`ARTICLES['s19']`, écrit à partir du déroulé donné par l'utilisateur **et** des
verbatims des dix votes. Le match : 3-0 Blanche (deux buts de Gugu, dont l'ouverture
sous ses nouvelles couleurs du LOSC, le second à la 13ᵉ), remontée bleue but à but
jusqu'à 7-7, puis **7-8 — la Bleue devant pour la première fois** ; dix minutes de
stress, égalisation de Spy à 8-8, faute tactique de Gugu sur Flo, et 9-8 signé Alex
au bout d'**une heure et trois minutes**.

⚠️ **Méthode, pour la prochaine fois** : une première version de cet article a été
écrite sans le récit du match, faute de l'avoir retrouvé dans le fil — et l'article
s'était replié sur le vote. Le déroulé avait pourtant été envoyé la veille. **Avant
d'écrire un article, demander le film du match plutôt que de faire sans** ; ne jamais
inventer un scénario, mais ne pas s'en passer non plus quand il existe.

## Joueurs actifs (s18 — 31 août 2026, reprise)
Blanche ⚪ : Michael, Edouard, Gugu, Spy, Hugo
Bleue 🔵 : Rémi, Ibrahima, Johann, Quentin, Flo
Blanche l'emporte 10-9. Première journée de la saison **26-27**. Seize inscrits mais
seulement dix présents : les six du banc (Khalid, Landry, Théo, Henri, Dylan, Jack)
ne se déplacent pas. Équilibrage à 69,5 contre 69 — l'écart le plus serré produit
jusqu'ici — pour un but d'écart au final. Homme du match : Hugo (5 voix), devant Spy
(3), Michael (1) et Gugu (1). Article poussé dans `ARTICLES['s18']`.

**⚠️ Audit du 31 août 2026 — retard record des crons (constat corrigé le 1ᵉʳ
septembre).** Le soir même, aucun run planifié n'était visible et l'audit a conclu à
un abandon complet. **C'était faux** : les runs sont arrivés après coup, tous en
succès — le premier à 21h59 UTC (**23h59 Paris**), le dernier à 01h20 UTC (03h20
Paris). La fenêtre de crons couvre 16h00→22h30 UTC : le retard va donc d'environ
**2h50 sur le dernier cron à près de 6h sur le premier**, et **aucun n'a atterri près
de 21h30 Paris**. À comparer au 13 juillet (8/22, retard moyen 180 min) et au
20 juillet (22/22, 63 min). Leçon de méthode : **ne pas conclure à un abandon le soir
même** — un run planifié peut arriver des heures plus tard, et la compensation par
fenêtre élargie ne protège que jusqu'à ~3h30 de retard. Conséquences en
cascade : pas d'entrée `SESSIONS` → **le site atterrissait sur s17 (27 juillet)** car
la règle d'atterrissage d'alors n'opérait que tant que `_parisNow() < SEASON_RESUME`
(corrigé depuis, cf. « Atterrissage » plus bas) → et **pas de formulaire de score**,
qui exige une entrée `SESSIONS` sans score. Remède appliqué : `workflow_dispatch` sur
`lock-session.yml`, qui a repris la compo `slot_sessions` telle quelle (aucun
reshuffle, aucune inversion de couleur). **Ne jamais retaper la compo de mémoire —
le dispatch manuel reste fiable même quand aucun cron n'est arrivé à l'heure.** Cinq absents (Tim, Khalid, Landry, Henri, Thomas D) et trois remplacements successifs absorbés automatiquement dans la journée : la compo publiée est restée alignée sur les titulaires effectifs à chaque mouvement, et le lock l'a reprise telle quelle.

**⚠️ Audit du 20 juillet 2026** : le lock auto a tourné à l'heure (20h49 UTC / 22h49 Paris, dans la fenêtre étendue) mais a figé une mauvaise répartition des couleurs (Gugu/Théo et Dylan/Thomas D inversés par rapport à la compo décidée avant match). Cause : des absences de dernière minute (Alex, Cyril, Henri, Hugo, Landry, Raphaël, Tim) déclarées sur la feuille de match ont changé les 10 titulaires effectifs, mais **marquer un joueur absent ne redéclenche pas `syncSharedTeams`** (seuls `doUnregister`/nouvel inscrit le font) — la compo publiée dans `slot_sessions` est donc restée périmée. Au lock, `lock_session.py` a détecté le désaccord ("compo publiée absente ou périmée") et est tombé dans le repli : régénération complète par `_genBalancedTeams`, qui reshuffle tout le monde (option B, pas d'échange minimal) au lieu de ne remplacer que les absents. Corrigé manuellement dans `SESSIONS` (s16) + `PLAYER_STATS`/`PAIR_STATS` recalculés sur la bonne compo.

**Corrigé le 27 juillet 2026** : `setPresence` déclenche désormais `_resyncSharedCompo` quand un joueur passe absent ou revient de l'absence, et `syncSharedTeams` calcule les **titulaires effectifs** via `_effectiveRoster` (inscrits dans l'ordre, banc trié par `benchPriority`, absents retirés, 10 premiers) — exactement la règle de `lock_session.py`. La compo publiée dans `slot_sessions` reste donc toujours à jour avant le lock : à 21h30 le script la reprend telle quelle (`roster_key` correspond) au lieu de tomber dans le repli qui reshuffle tout.
