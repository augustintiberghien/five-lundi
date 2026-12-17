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
  avec la carte perso d'une ligne en pied (« ✓ TU JOUES EN BLEU · 4 sur 5 confirmés »), puis le **terrain**.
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
  au dernier résultat avant 3 matchs, ±1 ensuite ; badges à partir de 3 matchs (5 pour Invincible).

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

## Icônes
`manifest.json`, `manifest-ios.json`, `icon-192.png` (aussi pour `sw.js`), `icon-512.png`, `apple-touch-icon.png`.
