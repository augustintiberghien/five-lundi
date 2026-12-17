# Liens perso, carte du joueur, « C'est toi », profils

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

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
  **refusée par l'utilisateur** — ne pas la remettre, le surlignage suffit ; pas de « Toi : » non plus, « la personne sait qui elle est »). Style commun (17 décembre 2026) : **un projecteur doré, sans contour** — `--you-light`, dégradé radial or qui éclaire la ligne depuis la gauche (`.is-you`, lignes d'inscription, classement, duos, barres MVP), et depuis le coin haut-gauche sur la carte Joueurs ; au classement, le rang passe en or. L'ancien liseré or (encadré) a été **refusé** : « pas la vibe du site », ne pas le remettre.
  ⚠️ Ne jamais nommer une variable locale `_me` : elle masque le helper dans toute la fonction (hoisting) —
  c'est arrivé dans `_renderMvpInner` et `_updateSlotUI`, d'où `_myN`.
- **Terrain** : ta carte cerclée d'or (`.is-you-player`).
- **Feuille de match** : ta ligne surlignée, **en carte en tête, sous « Relancer », tant qu'il a une réponse à donner** (un des dix sans « Je joue » : pas répondu ou « Pas sûr ») — `.you-top`, même fond et liseré verts que la carte d'action du haut (`.mc`), prénom en première ligne, trois pilules séparées sur toute la largeur (« ✅ Je joue · ❓ Pas sûr · ❌ Absent »), 42 px. **Dès qu'il a confirmé, sa ligne rejoint la liste avec les autres** (demande de l'utilisateur, 13 décembre 2026 : « rejoindre officiellement la feuille de match »), surlignée comme partout, avec un éclat vert qui s'éteint en 1,6 s (`.you-joined`, `window._youWasTop`). Au banc ou déclaré absent : ligne normale à sa place, surlignée. Historique : ligne agrandie puis sélecteur segmenté, jugés grossiers. C'est la même ligne déplacée après rendu dans `renderPresence`, pas une copie : mêmes boutons, même `setPresence`. Pour toutes les lignes, sous 360 px, l'étiquette « 🟢 Rempl. » / « Banc » passe **sous le prénom** (`.pn-wrap` en colonne) : à 320 px elle faisait passer « ✅ Joue » sur deux lignes. Boutons en `nowrap`, prénom en points de suspension en dernier recours. **Vote clos** : ta barre surlignée, puis « 3 voix reçues ·
  ton vote : Samba » et les commentaires reçus si tu n'as pas gagné (`.mvp-you`).
- **Stats** : ta ligne de classement surlignée (`#rk-me`) et un rappel « Ton classement : 7ᵉ sur 16 · 56 % · Voir › »
  (ou « 4 matchs sur 5 pour être classé ») sous la méthode ; **duos** ouverts sur toi, ta pastille en
  tête ; **hommes du match** : tes médaillons entourés et « Tes titres : … » ou « Pas encore de titre sur
  cette période · ton meilleur score : 3 voix (7 décembre) ».
- **Joueurs** : ta fiche en premier, éclairée (plus d'encadré). **Presse** : bouton « Mes articles · N › » sous le champ de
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
