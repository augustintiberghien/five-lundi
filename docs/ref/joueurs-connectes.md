# Liens perso, admin, carte du joueur, profils

## Liens perso
`https://augustintiberghien.github.io/five-lundi/?j=<jeton>` : ouvert une fois, le téléphone le garde
(`player_token` / `player_linked`), l'envoie en `x-player-token`, et le prénom devient **protégé** : la base
refuse vote, inscription, désinscription et présence sous ce prénom sans le bon jeton.
- **Facultatif** : un prénom n'est protégé qu'après ouverture de son lien (`activated_at`). Sans lien, le menu
  « Je suis » reste. **`Invité` n'a jamais de lien** ; un joueur connecté peut inscrire « Invité ».
- **La base contrôle** (triggers `guard_player_name` sur `votes`, `presences`, `registrations`, migration
  `20261212_player_links.sql`) : la clé anon est publique. Le site (`_PROTECTED`, `_guardName`, `_lockedOut`)
  prévient seulement : 🔒 dans les menus, menu du vote figé, badge `🔒 Prénom`, message d'accueil.
- Refus de la base non anticipé : `sbRegister` / `sbUnregister` / `sbUpsertPresence` / `sbDeletePresence` lèvent
  `protected` → `_protectedRefused` ; rien n'est retenu localement (`ins_reg_<créneau>`, `presence_name`). Autre
  échec d'écriture d'une présence : « ⚠️ Réponse non enregistrée » avec `HTTP <code> <réponse>` (demander ce
  texte pour diagnostiquer).
- **Jetons** : seul le SHA-256 est stocké (`player_tokens`, illisible en anon). Génération par
  `supabase/player_links_generate.sql`, **dans l'éditeur SQL du tableau de bord uniquement** (les journaux de
  workflow d'un dépôt public sont publics) ; jamais committés. Relançable ; `a_refaire` remplace un lien perdu
  ou transféré ; nouveau joueur : liste `joueurs`. Téléphone perdu : le même lien marche sur le nouveau.
- Le jeton est retiré de l'adresse dès l'ouverture (`history.replaceState`). Un téléphone déjà relié qui ouvre
  le lien d'un autre demande confirmation ; un lien révoqué est oublié (`player_whoami` vide) avec un message.
- **Ne jamais ouvrir le lien d'un autre pour « tester »** : l'ouvrir, c'est l'activer.
- Edge Functions appelées avec `sbHeaders(true)` (sans jeton) sauf si leur préflight autorise `x-player-token`.
- Leçon : « l'authentification d'abord » a bloqué les notifications trois mois ; un lien perso suffisait.
  Chercher la version la plus simple qui lève le même risque.

## Admin
`player_tokens.is_admin` (migration `20261212b_player_admin.sql` ; Gugu est admin). Le lien admin agit sous
**tous** les prénoms ; `player_whoami()` → `{name, admin}`, `_IS_ADMIN` lève les 🔒, garde le menu du vote
ouvert, saute « un nom par navigateur et par créneau », et **ne remplace jamais `presence_name`** quand il agit
pour un autre. Nommer un admin : `update player_tokens set is_admin = true where name = '…'` (éditeur SQL).
Le SQL direct et `service_role` passent outre les triggers : `cancel_slot.py` utilise
`SUPABASE_SERVICE_ROLE_KEY` s'il existe (sinon échec clair si un inscrit est protégé).

## Carte du joueur (`#me-card`)
Pour un lien perso seulement : sous l'en-tête du match, la seule chose à faire, en grand (photo et « Gugu ·
lundi 14 décembre », pas de titre générique). Sur tout créneau ouvert affiché, et sur un match joué seulement
s'il est la session d'arrivée (`_meSession`).
- États : `_meSlotHtml` (créneau) — pas inscrit (« Tu joues lundi 14 ? », « Pas cette fois » →
  `me_skip_<créneau>`), inscrit sans compo, titulaire à confirmer (couleur, coéquipiers, « 3 sur 5 ont
  confirmé »), appelé du banc (en doré), confirmé ou banc en une ligne (« ✓ TU JOUES EN BLEU · 7/10 confirmés », puis « Match complet » ; 🪑), absent
  (« Je peux finalement ») ; « ⚽ Ce soir · cinq blanc » de 21h30 à 22h30 (`_meTonight`). `_meMatchHtml`
  (session) — **score** (deux cases au clavier numérique, `_meScoreInput` ; tout lien perso, `_meOwnsScore`,
  « Pas au match ? Masquer », « Voter d'abord » → `me_skipscore_<id>`), **vote** (pas pour soi ; « Vote réservé
  aux dix joueurs » sinon ; compteur `_meVoteWhen`), **a voté** (reste jusqu'à la clôture, votes relus chaque
  minute par `_meVotesT`).
- Quand la carte porte le match (`_meOwnsMatch`), **un seul endroit pour agir** : ni formulaire de score, ni
  section MVP pendant le vote, ni en-tête (`body.mc-match`), ni bouton « S'inscrire » ou ligne `you-top` dans la
  feuille. L'admin vote pour un autre via « Admin · voter au nom d'un autre › » (`_mvpProxyOn`), sans poser le
  verrou `mvp_voted_<id>`.
- **Aucune règle recopiée** : compo publiée, `_rosterOrder`, `_slotLocked`, `_matchDateParis`, `mvpIsOpen` ; les
  écritures passent par `doRegister(slot, nom)`, `doUnregister`, `setPresence`, `_mvpCast`, `_postScore`.
- `_meCardSync()` (par `setActiveTab`, `renderPresence`, chaque minute) ne repeint que si le HTML change ; les
  champs en cours de saisie (score, commentaire) restent hors du HTML comparé, sinon le clavier se replie.
  Boutons en `touch-action:manipulation` (double toucher = zoom sur iPhone).
- Sans lien, quand plus aucun prénom n'est choisissable : « Encore 6 à voter… · Chacun vote avec son lien
  perso » (`.mvp-wait`) ; sous « Je suis » : « 🔒 Ton prénom est grisé ? Ouvre ton lien perso… ».

## « C'est toi »
Pour un lien perso seulement (`presence_name` n'est qu'une supposition), sans rien réorganiser : **un projecteur
doré sans contour** (`--you-light`, dégradé radial or depuis la gauche ; depuis le coin haut-gauche sur la carte
Joueurs ; rang en or au classement). L'ancien liseré or encadré est **refusé** (« pas la vibe du site »). Helpers `_me()`, `_isMe(n)`, `_youTag(n)` (rend `''` : **pas d'étiquette `TOI`**, ni « Toi : »).
**Jamais de variable locale `_me`** (elle masque le helper, d'où `_myN`).
- Terrain : carte prise dans un halo doré (`.is-you-player::before`, radial en `screen`), plus de cercle d'or.
  Bandeaux « Ton classement », « Tes titres », récap MVP : même `--you-light` (dans `:root`), sans contour. Feuille de match : ligne en carte en tête (`.you-top`, trois
  pilules) tant qu'une réponse est attendue, puis elle rejoint la liste (`.you-joined`) ; même ligne déplacée,
  pas une copie. Sous 360 px, « Rempl. » / « Banc » passe sous le prénom.
- Vote clos : « 3 voix reçues · ton vote : Samba » (`.mvp-you`). Stats : `#rk-me` et « Ton classement : 7ᵉ sur
  16 », duos ouverts sur soi, ses titres. Joueurs : sa fiche en premier, éclairée. Presse : « Mes articles · N › ». À la
  une : sa fiche assurée dans le rail. Inscriptions : sa ligne, son rang sur le banc.

## Profils (`site_profiles`)
Depuis sa fiche Joueurs (« 📸 Ta photo, un mot sur toi », puis « ✏️ Mon profil » ; aussi par le badge
`🔒 Prénom`, `_openMyProfile`) : photo, un mot (140 caractères), club, poste. Publication directe. L'admin
modifie ou efface tout profil depuis la carte ouverte (`_openFut`). Pas de profil pour `Invité`.
- Lecture anon, cache `profiles_v1`. Écriture uniquement par l'Edge Function `profile-save` (vérifie le jeton) ;
  table et espace `profils` fermés en anon. Migrations `20261216_site_profiles.sql`,
  `20261217_site_profiles_autre_club.sql` (via `push-setup.yml`, champ `migration_file`). `player_profiles` est
  réservé à l'app mobile.
- **Une colonne lue par `_loadProfiles` doit exister avant le déploiement du site** (sinon toute la lecture
  échoue) : migration d'abord.
- Photo recadrée 12:13, réduite à 240 × 260 JPEG 0,82 dans le navigateur, jamais agrandie ; nouveau nom à chaque
  envoi, l'ancienne supprimée.
- **Affichage seulement** : `_getPhotoSrc`, `_applyProfilePhoto` (avant `_addClubBadge`), `_clubOf` (`''` = aucun
  club), `_roleOf`, `_clubLabel` (« Autre club… » : `club='autre'` + `club_autre`, sans écusson ; l'ajouter à
  `CLUBS` pour lui donner un logo). **`PLAYER_ROLES`, `PLAYER_PHOTOS`, `PLAYER_CLUBS` ne sont jamais modifiés** :
  placement et équilibrage n'en dépendent pas. Texte échappé (`_profEsc`) et nettoyé côté serveur.
