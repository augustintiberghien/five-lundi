# Compo, équilibrage, couleurs et lock de 21h30

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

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
