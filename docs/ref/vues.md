# Saisons, Stats, Joueurs, atterrissage, compte à rebours, haut de page, chargement

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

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
