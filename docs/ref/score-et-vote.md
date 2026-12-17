# Score, vote MVP, Edge Functions et répétition du dimanche

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

## Règle : mise à jour automatique après un score

Quand l'utilisateur donne le score d'un match (ex : "s9 : 12-5 Blanche"), effectuer **dans cet ordre** :

1. **SESSIONS** — mettre à jour `score` et `scoreWinner` de la session concernée (`'A'` si Blanche gagne, `'B'` si Bleue gagne)
2. **PLAYER_STATS** — incrémenter `played` (+1) et `wins` (+1 si gagné) pour chaque joueur présent dans `s.players`, **en lisant la composition depuis le screenshot ou la confirmation explicite de l'utilisateur**, pas depuis le HTML (qui peut être désynchronisé)
3. **PAIR_STATS** — pour chaque paire de la même équipe dans `s.players`, incrémenter `together` (+1) et `wins` (+1 si gagné)

**NE PAS TOUCHER** :
- Le tableau `players` (compositions d'équipes) de la session — il est déjà validé
- `PLAYER_NOTES` (notes de base et sm) — jamais modifié sur un score
- Les notes ajustées et statuts (Maudit / En galère / En feu / Invincible / En forme) sont **calculés dynamiquement** depuis `SESSIONS` via `_getPlayerForm()`, ils se mettent à jour automatiquement une fois `scoreWinner` renseigné

Mettre à jour la table Sessions de `docs/journal.md` après chaque score.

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
