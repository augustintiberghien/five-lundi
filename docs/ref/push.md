# Notifications push

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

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
