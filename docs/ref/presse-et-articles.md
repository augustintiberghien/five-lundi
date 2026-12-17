# Presse, fausses pubs, « À la une », focus, articles

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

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
