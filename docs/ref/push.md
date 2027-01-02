# Notifications push

## Principe : la base décide, pas le navigateur
- **Abonnement réservé aux liens perso** : `push_subscribe` lit le prénom dans `x-player-token`. Plusieurs
  appareils par joueur (clé = endpoint).
- Les événements naissent **en base** (triggers, pg_cron) et vont dans la file **`push_outbox`**, vidée par l'Edge
  Function **`push-send`** (réveillée par pg_net à chaque ajout dû et par pg_cron `push-drain` chaque minute ;
  l'appeler ne fait qu'envoyer ce qui est dû, d'où la clé anon dans la migration).
- **Revérification à l'envoi** (`push_claim` → `_push_still_valid`, tous types) : un message qui n'est plus vrai
  part en `stale` (ex. `sub_in` différé de 2 min, ❌ annulé entre-temps).
- **Qui agit lui-même n'est pas prévenu** (`push_recent` note inscriptions et passages par « absent »).
- Garde-fous : un message par (type, créneau, joueur, compo), contrainte `push_outbox_dedup` `UNIQUE NULLS NOT
  DISTINCT` ; heures calmes 23h-8h Paris (`_push_when`) sauf le jour du match ; abonnements 404/410 supprimés
  (`push_report`) ; types coupables par joueur (`push_settings.muted`) ; historique purgé à 60 jours.
- Étiquettes : `compo` / `sub_in` / `to_bench` / `recompo` partagent `statut:<créneau>`, `vote` / `vote_rappel`
  partagent `vote:<session>` : la plus récente remplace l'ancienne.
- **Après le lock de 21h30, plus rien ne part sur la compo** (elle vit dans `SESSIONS`). WhatsApp seul.
- ⚠️ `slot_sessions` reste inscriptible en anon (`anon_all`) : une compo forgée pourrait faire partir un « tu
  joues » (limité : inscrit et non absent). Vrai remède : faire publier la compo par une fonction.

## Les types (`_PUSH_KINDS`, groupés par `g` dans la fenêtre 🔔)
| Type | Déclencheur | Destinataires |
|---|---|---|
| `compo` | première compo d'un créneau (INSERT `slot_sessions`) | inscrits disponibles : « titulaire, cinq blanc ⚪ » ou « sur le banc » |
| `sub_in` / `to_bench` | changement de `roster_key` (`push_on_compo`) | qui entre / qui sort en restant disponible ; un changement de couleurs seul ne dit rien |
| `recompo` | même `roster_key`, équipes changées (`push_recompo`, geste manuel) | titulaires : « Vérifie ta couleur… » ; `ref` = `_compo_sig`, positions seules ignorées ; **10 min de délai** (21h28 au plus tard le jour J) : plusieurs retouches de suite = un seul message, la dernière compo |
| `manque` | créneau **avec compo** qui tombe sous 10 (absence, désinscription) | tout le monde, une fois par créneau, jamais l'auteur ni les absents, pas après 21h30 le jour J |
| `complet` | les dix titulaires ont tous ✅ (`push_confirm_presence`, ou `push_complete_roster` quand un remplaçant déjà ✅ entre) | les dix, jamais le banc ni l'auteur du dernier ✅ ; une fois par créneau et par joueur, 2 min de délai, rien après 21h30 |
| `relance` | `push_friday_nudge()`, vendredi 9h (`0 7,8 * * 5` UTC) et samedi 18h (`0 16,17 * * 6`) Paris | titulaires des 6 jours à venir sans aucune réponse (❓ compte) ; `push_friday_nudge(true)` pour tester |
| `echauffe` | `push_tick()` (toutes les 5 min), 20h30 | titulaires disponibles du jour ; « Coup d'envoi à 21h30 » après 20h45 |
| `vote` | vote réellement ouvert (session présente et 22h30 passées ; lock après minuit → 8h) | joueurs sauf `Invité` et votants |
| `vote_rappel` | lendemain midi, moins de 10 votes | non-votants |
| `article` | nouvel article (`publishedAt` < 3 j) | tous : « 🏅 Homme du match : X · l'article est en ligne » |
| `slots` | nouveaux créneaux ouverts hors tournoi, groupés 10 min | tous |
| `annule` | `push_cancel_slot(slot, raison)`, appelée par `cancel_slot.py` (workflow « Cancel slot », champ `raison` facultatif) avant la suppression des inscriptions ; service_role seulement | inscrits abonnés : « ❌ Le five du lundi X est annulé » |
| `admin_lock` / `admin_score` | 21h45 sans session / 23h30 sans score | admins |

`push-watch` (pg_cron toutes les 5 min) lit l'`index.html` **déployé sur Pages** (`?t=` contre le cache) et passe
sessions, articles et créneaux à `push_watch(jsonb)`. Son parseur (`push-watch/parse.ts`) suppose **une session
par ligne dans `SESSIONS`, des entrées `  'sNN': {` dans `ARTICLES` et une ligne par créneau** : ne pas changer
ces formats sans lui. Premier passage = initialisation muette (`push_watch_seen`).

`cancel_slot.py` supprime la compo **avant** les inscriptions (sinon tout le monde reçoit « il manque un joueur »).

## Site
- Cloche `#push-bell` à trois états (`_pushInviteDue`) : lien perso sans notifications → « 🔔 Activer » doré
  et point rouge ; activée → cloche discrète ; sans lien → neutre. Zone de toucher ~44 px.
- Fenêtre `#push-overlay` (`_renderPushModal`) : activation, cases par type, test (`push_test`), désactivation,
  « colle ton lien » (`_activateToken`) sans lien perso. Échap ferme.
- **L'abonnement du navigateur fait foi** (`_pushResync`) : `push_on` n'est retiré que si le navigateur n'est plus
  abonné et que la réinscription échoue. Lien révoqué → désabonnement (`_pushForget`).
- Invitations : une fois après sa propre inscription (`_pushNudge`, puis 30 jours) ; une vraie bulle parmi les
  fausses (« Edouard reçoit déjà les notifs… · pour de vrai », vrai abonné tiré de `push_reachable`, une fois par
  jour, `push_toast_day`), qui prend la place d'une fausse.
- WhatsApp reste pour tout le monde ; les confirmations ajoutent « 🔔 Jack sera aussi prévenu »
  (`_pushConfirmLine`), la feuille de match un 🔔 après les joignables, la relance « reçoit aussi la relance
  automatique » (`_pushNudgeNote`).
- `sw.js` affiche `{title, body, url, tag}` ; clic → la session (`#ins_dec_21`) ou l'onglet déjà ouvert.

## iPhone
Le push n'existe que dans l'appli ajoutée à l'écran d'accueil (iOS 16.4+), qui ne partage pas le stockage de
Safari. Dans Safari avec un lien perso, un script de `<head>` sert dès le chargement `manifest-ios.json` (sans
`start_url`) et, tant que le guide est ouvert, `_iosInstallPrep` remet `?j=<jeton>` dans l'adresse : l'appli
s'ouvre déjà reconnue. Hors Safari (`_isIOSSafari()` faux) : « ouvre le lien dans Safari » et « 📋 Copier mon
lien perso » (`_copyMyLink`) ; dans l'appli, « 📋 Coller le lien copié ». Message d'envoi des liens : « sur
iPhone, ouvre-le dans Safari ». **Garder `manifest-ios.json` aligné sur `manifest.json`.**

## Mesure du parcours (`push_funnel`)
`_pushTrack(étape, écran, détail)` → `push_track` (prénom tiré du jeton ; sans lien, seule `app_open`). Étapes
`seen`, `open` (écran : `pret_a_activer`, `ios_guide_installation`, `ios_autre_navigateur`, `sans_lien`,
`bloquees`, `non_supporte`, `deja_active`), `enable`, `perm`, `subscribed`, `error`, `copy_link`, `paste`,
`app_open`. Lecture : `select * from push_funnel_summary()` et `push_funnel_anon_apps()`.

## Envoi
`push-send/webpush.ts` chiffre (aes128gcm, RFC 8291) et signe (VAPID, RFC 8292) en WebCrypto pur, **sans aucune
dépendance** (pour ne pas bloquer `deploy-functions.yml`). Ne jamais relayer le statut du service push.

## Mise en place et diagnostic
- Workflow **« Notifications push · mise en place »** (`push-setup.yml`, champ `migration_file`) : applique une
  migration (`20261213_push.sql`, `…_phase2`, `…_phase3`, `20261218_push_funnel.sql`, `20261218_push_complet.sql`, `20261221_push_recompo_delay.sql`, `20261221_push_annule.sql`, `20270102_push_relance_samedi.sql`), crée les clés VAPID
  **seulement si elles n'existent pas** (en changer désabonne tout le monde), vérifie la clé publique servie.
  Migration en échec : la coller dans l'éditeur SQL.
- `select kind, name, status, detail, send_after from push_outbox order by id desc limit 20;` — `stale` (plus vrai
  à l'envoi), `no_sub`, `muted`, `failed` + `detail` (codes HTTP du service push).
