# Vues du site : saisons, Stats, Joueurs, atterrissage, compte à rebours, haut de page

## Direction visuelle
- **Vert nuit** partout (blocs, cartes `.fm`, en-tête du match en tableau d'affichage), **crème** comme accent
  unique (onglet Inscriptions), **un seul vert d'action `#4ade80`** (« ✓ Joue », boutons WhatsApp `.wa-btn`,
  « Ce soir ! »). Pas d'emoji ✅ pour confirmer (son vert dépend du téléphone).
- **Largeur unique 480 px** sur ordinateur (`width:min(calc(100vw - 2rem),480px)`), sauf l'article. Jamais
  `100vw - 1rem` sur téléphone (débordements).
- Mesurer à 320 et 390 px dans Chromium **avec les vraies polices** (Saira Condensed servie en local) : la police
  de repli est plus large et fait « corriger » une mise en page qui va bien.
- `html,body{overflow-x:clip}` (pas `hidden`, qui casse les barres collantes) : les halos des cartes ne doivent
  pas élargir la page.
- Refusés par l'utilisateur, à ne pas reproposer : pastille de couleur dans l'en-tête, notes d'équilibrage dans
  l'en-tête, cases sombres du tableau d'affichage, décompte sur le bouton Inscriptions, étiquette `TOI`.
  Gardés à sa demande : « S'inscrire » vert, la pub au milieu de l'article, les emojis des onglets, « by Claudio ».
- Vocabulaire : « **sur le banc** » partout (sauf textes push écrits en SQL), « 1 match », « 0 victoire ».

## Haut de page
- Trois blocs : **calendrier + sections** (`.cal-block`, la `.nav-row` ajoutée par `buildTabs`), **en-tête du
  match** (date `LUNDI 14 DÉCEMBRE · 21H30` par `_renderSessDate`, puis VS ou score ; perdant en gris neutre)
  avec la carte perso d'une ligne en pied (« ✓ TU JOUES EN BLEU · 7/10 confirmés », « · Match complet » quand les dix ont confirmé), puis le **terrain**.
- Barre des sections : Inscriptions en tête (seule action), séparée de `📊 Stats · 👤 Joueurs · 📰 Presse`.
- Compte à rebours sans secondes avant la dernière heure (`4 j 20 h 48 m` → `42 m 07 s` → « Ce soir ! »).
- Ancre d'URL (`#s32`, `#ins_dec_14`) : ouvre cette session ; une ancre inconnue est ignorée.

## Terrain et dessous
- Cartes blanches à bandeau blanc cassé (`.team-a .cname`), lignes de fond à la couleur du camp (`.gl-a` /
  `.gl-b` : la règle `.lines [stroke]` écrase l'attribut, d'où des classes).
- Bloc Équilibre (`renderBalanceExplain`) : note ajustée et total des sept critères par cinq, puis l'écart de
  chaque critère à la couleur de l'équipe qui mène. Légende des duos → `_openDuos`.
- Feuille de match : tout le monde reste listé (sert à relancer) ; créneau complet → « S'inscrire sur le banc »
  en tête de la feuille ; créneau incomplet → bouton dans la bannière « en formation ».
- Inscriptions : une carte `.fm` par créneau (« Complet · 2 sur le banc » / « La compo se monte »), médaillons,
  cases « Libre » (`_insFree`), banc numéroté ; garder les identifiants `ins-input-` / `ins-list-` / `ins-count-`.

## Un rendu tardif ne repeint jamais par-dessus une vue ouverte
L'atterrissage (après un `await`), le rafraîchissement de la bannière de créneau et le timeout de secours (6 s)
passent par `renderSession`, qui remasque les sections du terrain quand `_visibleViewTab()` renvoie une vue ;
l'atterrissage ne s'exécute pas si une vue est ouverte. `_visibleViewTab()` lit l'état **dans le DOM**. Toute
nouvelle vue plein écran : l'ajouter à sa table et aux masquages des autres `show*`.

## Atterrissage : la session d'arrivée
`_landingSession()` est la seule définition (terrain, `buildTabs`, et le premier rendu `_curIsLanding`).
- Ancre d'URL d'abord.
- La session `current` reste affichée tant que `_sessionStillLanding(s)` : **le soir du match toujours** ;
  passé la **deadline du vote** (22h30 le lendemain), jamais plus (règle monotone : un article déposé le mercredi
  ne ramène pas au lundi) ; entre les deux, un article publié laisse **4 h de lecture** (`_ARTICLE_READ_MS`,
  compté depuis `ARTICLES[id].publishedAt`) avant de basculer. Sans `publishedAt`, la deadline.
- Sinon, le premier créneau ouvert non passé. Lock raté : la session du jour s'affiche quand même.
- Le calendrier suit la même règle au premier rendu : `buildTabs()` d'emblée seulement si `_curIsLanding` ; sinon
  cadre réservé jusqu'à `_loadInscriptionSessions` (ou le secours de 12 s). Avant le 18 décembre 2026 il s'ouvrait
  sur le dernier match joué, sans le créneau suivant, puis sautait dessus.
- La clôture à 10 votes ne déplace pas l'atterrissage.
- `publishedAt` marque le début de la fenêtre de lecture : on peut le reculer pour basculer plus tôt, en disant
  pourquoi dans un commentaire à côté.
- Pas de « passage à la session suivante » à faire : le lock crée la session `current`.

## Compte à rebours
`getNextMatchDate()` : le plus proche 21h30 encore devant, pris sur la session `current` **et** les créneaux
ouverts ; une échéance du jour est retenue même passée (« ⚽ Ce soir ! » jusqu'à minuit). Tout en `_parisNow()`
des deux côtés (jamais mêlé à `new Date()`), sinon chaque fuseau donne une réponse différente. Méfiance envers
`% 7 || 7` (sautait le lundi courant). « Reprise » (`isResume`) compare la journée avec `SEASON_RESUME`, qui
reste à `null` hors trêve.

## Saisons
- Une saison court d'**août à juillet** (`_seasonOfDate`, accepte dates nues et libellés décorés). 25-26 =
  mars → juillet 2026 ; 26-27 depuis le 31 août. Rien à faire pour ouvrir la suivante.
- Trois notions à ne pas confondre (et à ne pas redéclarer l'une sur l'autre) : `_seasonOfDate(str)` (saison d'une
  date), `_currentSeason()` (la plus récente dans les données : onglets, périmètre par défaut des stats),
  `_seasonNow()` (la saison réelle à Paris : forme et badges, à plat pendant la trêve).
- **Rien n'est stocké par saison** : `_computeStats(season)` recalcule depuis `SESSIONS` + tournois, avec les
  règles d'`update_stats.py` ; `null` = depuis toujours. **Garde-fou : `_computeStats(null)` ≡ `PLAYER_STATS` /
  `PAIR_STATS`**, qui restent la référence.
- Périmètre partagé `_statsSeason` entre Stats et Joueurs ; la Presse a le sien (`_presseSeason`). Par défaut,
  la saison en cours si elle a des matchs, sinon « Toujours ». Ligne de saisons des onglets (`_tabSeason`)
  visible dès deux saisons.
- **Un compteur couvre toujours la période affichée à côté de lui** : `_computeMotmTitles(allVotes, season)`
  (seule source des titres, pour Stats et Joueurs). Courbes de duos du terrain : en all-time (`getPairWinRate`).
- Forme (`_getPlayerForm`) et badges (`getPlayerForm`, 2ᵉ argument `season`) : saison en cours seulement ; ±0,5
  au dernier résultat, ±1 après 3 victoires / défaites d'affilée, ±1,5 après 5 (palier ajouté pour janvier 2027 ;
  à 4, rejoué sur l'historique, il se trompait 9 fois sur 14) ; badges à partir de 3 matchs (5 pour Invincible).

## Stats
- Barre collante `#st-bar` (`_stBarHtml`) : période `26-27 / 25-26 / Toujours` et raccourcis Classement / Duos /
  MVP (`_stSpy`). Même gabarit sur Joueurs (`#jr-bar`) et Presse (`#pr-bar`), titres par `_barHead`, logique
  commune `_BAR_VIEWS` / `_barActive` / `_barKeep` / `_barFlash`. Étiquettes `.st-scope` visibles seulement au
  changement de période. Re-rendu par `_stRerender()` (garde la section lue), sections `.st-sec`.
- **Classement** : seuil `max(3, ⌈journées de la période / 3⌉)` matchs, affiché sous la méthode ; non classés
  regroupés dans un encadré, bouton « Classer tout le monde » (`_rankAll`, non mémorisé). Quatre méthodes
  (`RANK_METHODS`).
- **Duos « Avec qui je gagne »** : pastilles photo ; sans sélection 5 meilleurs et 5 en difficulté ; un joueur
  touché → ses partenaires (`_DUO_MIN = 2`), puis « Une seule fois » et « Jamais ensemble ». `_duoPick` ne
  repeint que `#duo-list`. `_duoOpenFor(nom)` depuis la fiche Joueurs.
- **Palmarès des hommes du match** : filtré par période, découpé par saison en « Toujours ».

## Joueurs
Une fiche par joueur (photo, poste, club, matchs, winrate, 🏆, forme, flèche ▲/▼ de winrate au dernier match par
`_wrDelta`), sur `_computeStats(_statsScope())`. Boutons « 🤝 Ses duos › » et « 📰 N articles › ».
- Clubs : `PLAYER_CLUBS` (vide par défaut), `CLUBS` (nom, code, couleurs, `fond` optionnel), `CLUB_LOGOS`
  (chemins `img/clubs/<clé>.png`, 96 px). `_clubBadge` sert le vrai logo, `_crestSVG` en repli. **Toujours
  préférer le vrai logo** (les blasons générés se confondent à 14 px). `fond` = pastille derrière un logo sombre
  et transparent (seul `tot`) : mesurer transparence et luminance avant de décider. Wikimedia refuse le
  téléchargement automatisé : logos déposés à la main.

## Récap 25-26
Onglet figé, écrit à la main (`RECAP_*`, `renderRecap()`), visible en 25-26 ou tant que la saison choisie n'a
pas de match. Ses winrates partent de `PLAYER_STATS` (tournoi compris). Données hors HTML : tables
`registrations`, `presences`, `votes` en lecture anon. Nouvelle saison : dupliquer, ne pas écraser.

## Écran de chargement
`LOADING_PHRASES`, sorties deux par deux en ordre aléatoire, rythme recalculé par `_syncLoadingPhrases()` :
ajouter une ligne suffit. On ne voit qu'une paire par chargement. **Contrainte : la largeur**, ~28 caractères
(~290 px, ~262 px utiles à 320 px) : mesurer une nouvelle phrase avec un `<span>` sonde. Le même texte et son CSS
sont en dur dans `<div id="forming-banner">` (affichage d'avant le JS) : les tenir alignés.
Le ballon est **en haut** de la place réservée (centré, il tombait en bas de l'écran du téléphone) et l'en-tête
d'attente `.sh-wait` montre un squelette (deux barres et le bloc du score, opacité qui pulse) au lieu de deux « — »
qui faisaient page cassée (18 décembre 2026). Hauteurs inchangées : pas de décalage à l'arrivée du terrain.

## Icônes
`manifest.json`, `manifest-ios.json`, `icon-192.png` (aussi pour `sw.js`), `icon-512.png`, `apple-touch-icon.png`.

## Revues mobile, chargement et cohérence (17 décembre 2026)
Skills de design dans `.claude/skills/` : emilkowalski/skills, impeccable, taste-skill (sans ses images).
- **Mobile** (`mobile-native`) : `:hover` décoratifs réservés à la souris — le 2ᵉ toucher sur un joueur ne refermait
  plus son hexagone (`.player:hover` collant malgré le retrait de `hex-active`). Base tactile en tête du CSS
  (`touch-action:manipulation`, pas de flash, libellés de boutons non sélectionnables) ; fenêtres en `dvh` et
  `overscroll-behavior:contain`.
  Même piège pour le zoom ×1,3 des cartes (tilt) : Safari simule `mouseenter` au toucher, jamais le `mouseleave`
  au 2ᵉ toucher — la carte restait agrandie. Depuis le 18 décembre 2026 le tilt n'écoute que `pointerType ===
  'mouse'`, et au doigt `_cardZoom(player, on)` suit `hex-active`.
- **Chargement** (`fix-layout-shift`, 4G lente, cache vide, 390 et 1440 px) : décalage cumulé de l'accueil
  0,63 → 0,04 (téléphone), 0,20 → 0,01 (ordinateur) ; onglet Inscriptions 0,145 → 0.
  - Filet de secours (Supabase muet) à **12 s** : à 6 s il peignait le match précédent avant l'atterrissage.
  - Places réservées : `.tabs:empty` (163 px, 199 px sous 360 px depuis le 18 décembre — **à remesurer si le
    calendrier change**), `#countdown-timer` (28 × 118 px), `.session-header.sh-wait` (retirée par `renderSession` ;
    86 px pour un match joué, 97 px avec `.sh-slot` quand on atterrit sur un créneau), écran de chargement à la
    hauteur **et à la largeur** du terrain (mêmes formules que `.pitch-wrap` : sur téléphone il déborde sur la marge
    du corps, et `<body>` centré faisait glisser tout le bloc de 8 px).
  - **18 décembre 2026** : `_loadInscriptionSessions` ne lit que les créneaux ouverts et les fermés sans match joué
    le même jour (`_tabDateKey`) — 54 → 8 requêtes, calendrier en ~1,9 s au lieu de ~6,7 s. Une ancre vers un
    créneau ignoré (`#ins_dec_14`) ouvre le match joué du même jour. Décalage de l'accueil 0,21 → 0,02 (téléphone).
    Reste : le soir du match, la carte du vote pousse encore le terrain (~0,5, voir plus bas).
  - Inscriptions : `_REGS_SEEN` (dernière lecture de `sbGetRegistrations`) affichée d'emblée, puis relue.
  - Vote **clos** : votes en `localStorage` `mvp_votes_v1_<id>`, carte du résultat d'emblée à la visite suivante ;
    une lecture ratée (`[]`) n'écrase jamais le cache. Première visite d'un match joué : depuis le 18 décembre
    2026, le premier rendu attend les votes derrière l'écran de chargement (`_prefetchVotes`, 2,5 s au plus,
    gardés dans `_VOTES_SEEN` pour la visite) : la carte arrive pleine, d'un bloc, avec le terrain. La mesure
    affiche encore ~0,48 : c'est le bloc du terrain, passé hors écran sous la carte ; image par image, rien ne saute.
- **Cohérence** (`impeccable critique`, propositions validées par l'utilisateur ; bloc CSS « Revue de cohérence »
  en fin de `<style>`) :
  - une seule commande de période dans Stats / Joueurs / Presse : `body.tab-view` (posée par `setActiveTab`) masque
    la ligne des saisons du calendrier ; `.st-seg` au style des pastilles `.season-btn` ;
  - un seul modèle de titre de section, celui de `.une-h`, sans emoji : `.stats-header`, `.pr-sec-h`,
    `.presence-title` (les sous-titres `.dq-h` restent un cran en dessous) ;
  - cartes Focus (`.fc-card`) et fenêtres (`.cf-box`, `.modal-inner`) sur le vert nuit, plus de barre violette sur
    le côté ; le violet ne vit que dans l'étiquette `.fc-k` ;
  - plancher de 11 px (`.69rem`) pour les libellés utiles ; initiales or sur vert pour les joueurs sans photo ;
  - fausses notifications (`.fa-toast`) en haut de l'écran ; le rail « À la une » masque l'article du match
    affiché (`data-sid`, `_uneHideRead`).
  - Gardé tel quel (choix de l'utilisateur) : « À la une », pubs et pied de page en bas de chaque vue.


### Bulles balayables (18 décembre 2026)
`_swipeAway(el, gone)` : `.fa-toast` (fausses notifs et invitation 🔔), `.link-toast`, `.push-nudge`. Suivi 1:1
au doigt par la propriété `translate` (le `transform` reste au centrage), sortie vers le bord d'origine ou sur le
côté, élastique à 0,2 dans l'autre sens ; partie au-delà de 40 % de la largeur / max(30 px, 60 % de la hauteur),
ou d'un coup sec (> 0,45 px/ms et > 12 px). Un balayage n'est jamais un clic ; `el._held` retient les fermetures
automatiques. Toute nouvelle bulle : l'appeler juste après `appendChild`.

### Revue des animations (17 décembre 2026)
- **Badges du terrain** : la carte porte une ombre fixe ; la pulsation vit sur `<span class="badge-glow">`
  (créé avec le badge, ombre forte dans `--glow`, durée dans `--glow-t`) dont seule l'opacité bouge.
  Ne pas revenir à un `box-shadow` animé à l'infini (repeint à chaque image sur iPhone).
- « En galère » ne tremble plus que deux fois ; le reflet holo de `.card::after` ne tourne que pendant l'inclinaison.
- Pop du score : une fois par score et par appareil (`localStorage` `score_pop_v1_…`). Carte joueur (`.mc-in`) et
  « Équipe au complet » (`.pop`) : animées à l'apparition seulement, pas à chaque repeint.
- Plus aucun `transition: all` ; retour au toucher `scale(.97)` en 160 ms sur `.mc-btn`, `.wa-btn`, `.pbtn`.
- `prefers-reduced-motion` : feu, lueurs, balayage or, tremblement, holo, pops coupés ; couleurs et ombres fixes gardées.

## Hors-série de la mi-saison 26-27
Bloc `<!-- HORS-SERIE:debut -->…fin` en fin d'`index.html` : fenêtre `#hs`, figée sur s18 → s34, chiffres
recalculés depuis `SESSIONS` et les votes (les soirs s20 et s26, « Invité » = Samba). Du 24 décembre 2026 au 1er janvier 2027, une visite sans ancre
arrive directement dessus (fermer mène à la Presse) ; couverture à la une de la Presse (`_horsSerieCard`) dès le 24 ;
ancre `#horsserie` (`#horsserie-pronos` : droit aux résultats). Pronos : **clos le 1er janvier 2027** (avancé par
l'organisateur), huit réponses figées dans `PRONOS` (`index.html`) ; table `pronos` et `pronos_etat` restent en base
(`20261224_pronos.sql`). À confronter aux faits en juin.
Dernier chapitre « Avant de partir » : photo « ma mi-saison » (Edge Function `season-photo`, espace privé
`souvenirs`, `20261224_souvenirs.sql` ; une seule photo par joueur avec lien perso (la supprimer avant d'en déposer une autre), galerie « Les photos de l'équipe »
visible des seuls joueurs connectés et cachée tant qu'elle est vide, retrait par son auteur ou l'admin), rappel d'activation des notifications, et demande d'une meilleure photo de profil au seul
joueur connecté dont la photo fait moins de 200 px de large.
La cérémonie (`<!-- CEREMONIE -->`, fenêtre `#cer`) : stories à toucher (12 trophées puis le trophée personnel et
sa carte à partager), jamais lancée toute seule : elle s'ouvre par le bouton « La cérémonie des trophées »
(choix de l'utilisateur ; « Passer » la ferme). Textes validés par l'utilisateur.
C'est une page du site (`#view-hs`), pas une fenêtre : l'en-tête, les dates et les onglets restent, sans
rien de sélectionné ; une date, un onglet, le badge du lien perso ou une autre ancre la quitte (`html.hs-page`, `.hs-off`).
Sur téléphone : la barre montre le chapitre en cours et la progression. La carte du trophée personnel s'ouvre par un
lien sous la couverture et par un bloc à la toute fin (pas dans la barre) ; les bulletins restent dépliés (choix
de l'utilisateur).
Galerie « Les photos de l'équipe » : pêle-mêle de vignettes sur trois colonnes, agrandies au toucher (`#hs-zoom`),
d'où l'on retire la sienne (l'admin, toutes).
