# Score, vote MVP, Edge Functions et répétition du dimanche

## Saisie du score
- Chemin normal : formulaire (dès 22h30 Paris, sur une entrée `SESSIONS` sans score, donc après le lock) →
  Edge Function `submit-score` → `GITHUB_PAT` → `workflow_dispatch` de `set-score.yml` → `set_score.py` +
  `update_stats.py` → commit « Auto : score s33 → 10-7 (A) · saisi par Khalid ».
- **Réservé aux liens perso** (et à l'admin) : `submit-score` exige `x-player-token`, vérifié par
  `player_whoami()` (403 sinon). Le premier score envoyé l'emporte : `set_score.py` n'écrase jamais.
  Les entrées du workflow passent par l'environnement, jamais par `${{ }}` dans le shell (injection).
- Les autres téléphones suivent seuls : `_scoreWatch()` relit `index.html` (cache contourné) toutes les 30 s et
  au retour au premier plan, et recharge dès que le score y est, jamais pendant une saisie (`_reloadSafe`).
- À la main (repli) : `SESSIONS` (`score`, `scoreWinner` `'A'`/`'B'`), puis `update_stats.py`. Ne toucher ni
  `players` ni `PLAYER_NOTES` ; la forme et les badges se recalculent seuls (`_getPlayerForm`). Demander la
  compo exacte si elle n'a pas été confirmée. Ajouter la ligne au tableau de `docs/journal.md`.
- `update_stats.py` recalcule tout depuis zéro, **tournois d'`INSCRIPTION_SLOTS` compris** (sans eux, les
  60 apparitions du 22 juin disparaissent). Les joueurs vus seulement en tournoi et `Invité` sont écartés des
  stats, mais comptent pour leurs coéquipiers.

## `GITHUB_PAT`
Jeton GitHub *fine-grained* rangé dans les **secrets Supabase** (Edge Functions → Secrets), limité au dépôt,
permission **Actions : Read and write**. Il expire (passé inaperçu de mai à juillet 2026) : la répétition du
dimanche le teste par `trigger-lock` avec `{"check":"pat"}`.

Diagnostic : `curl -s -X POST "$SB_URL/functions/v1/submit-score" -H "Authorization: Bearer $SB_KEY"
-H 'Content-Type: application/json' -d '{}'` (avec `-H "x-player-token: <jeton admin>"`) →
`Champs manquants` (fonction OK) · `Bad credentials` 401 (PAT expiré) · `Resource not accessible…` 403
(permission Actions manquante). Test complet sans rien écrire : renvoyer le score **déjà enregistré** d'une
session passée. Repli : `set-score.yml` en `workflow_dispatch`.

## Edge Functions
- **`curl` ne fait pas de préflight CORS** : tester `OPTIONS` avec `Origin` et
  `Access-Control-Request-Headers: authorization,content-type` ; `access-control-allow-headers` doit tout
  autoriser (« Erreur réseau » dans le formulaire = `fetch` en échec, « Erreur : … » = réponse de la fonction).
- **Ne jamais relayer le statut d'une API tierce dans `new Response`** : 101, 103, 204, 205, 304 interdisent un
  corps et font lever le constructeur (un 204 de GitHub devenait un 500, rejoué en boucle par un webhook).
  Succès → 200, erreur → 502.
- `deploy-functions.yml` déploie tout d'un bloc : une fonction qui échoue au bundling (ex. CDN `esm.sh` en panne,
  `failed to create the graph`) bloque les autres. Relancer une fois la cause partie ; préférer zéro dépendance.
- Les fonctions s'appellent avec `sbHeaders(true)` (sans jeton) sauf celles dont le préflight autorise
  `x-player-token`.
- `switch-session` et `trigger-switch` sont retirés (décembre 2026) : le lock crée la session `current`.

## Vote de l'homme du match
- Ouvert de **22h30 le soir du match à 22h30 le lendemain**, ou clos à 10 votes. **Jamais lié au score**
  (une condition « soir du match » retombait à faux à minuit). `mvpIsOpen` garde `if (!dl) return false;` en
  tête : c'est lui qui écarte les libellés de créneau. Heure de Paris toujours via `Europe/Paris`.
- Le bouton dit **« Voter en tant que Khalid 🏅 »** (`_mvpBtnLabel`, seul helper pour les six points de passage,
  vote de tournoi compris). Garder « en tant que » : sans, on lit « Khalid est mon homme du match ».
- Sans lien perso, rien n'empêche un vote sous un autre nom. Idée non retenue : rendre le vote corrigeable
  (demande `update`/`delete` sur `votes`, donc revoir la RLS).
- **Relance** : bouton WhatsApp « 📲 Relancer les 4 qui n'ont pas voté » (`_voteNudgeBtn`, `nudgeVoters`) tant
  qu'il manque des votants, avec « 🔔 X a aussi le rappel automatique » ; aucun envoi automatique.
- **Résultat** : `_renderMvpInner` pose `.mvp-done` / `.has-hero` ; chaque match a sa carte « À la une » (vert
  nuit, portrait duotone, « Homme du match », « Cinq blanc · victoire 10-7 · 14 décembre », « 5 voix sur 10 ») ;
  égalité sans portrait (« SPY ET JOHANN », « 3 voix chacun ») ; animation et confettis sur le dernier seulement.
  Puis « Le décompte » et « Ce qu'ils en disent ». Pour un lien perso : « 2 voix reçues · ton vote : Ibrahima »,
  **jamais « Aucune voix »**.
- L'article n'est jamais généré par le site : il s'écrit au débrief (cf. `presse-et-articles.md`).

## Répétition du dimanche
`rehearsal.yml` (dimanche 17h41 UTC, ou `workflow_dispatch` avec une date) → `.github/scripts/rehearsal.py`.
Rejoue à blanc, **n'écrit rien**, classe chaque maillon ✅ / ⚠️ / ❌ dans le résumé du run. Au moindre ❌, ouvre
ou complète l'issue « ⚠️ Répétition du dimanche… » ; la répétition suivante qui passe la referme.

| Maillon | Vérification |
|---|---|
| index.html | `scripts/check_index.js` |
| Site en ligne | Pages sert le même `index.html` que `main` (attend un déploiement jusqu'à 6 min) |
| Supabase | lecture anon ; préflights de `submit-score`, `trigger-lock`, `profile-save`, `push-send` |
| Score | `submit-score` avec `{}` → « Champs manquants » ; sonde du PAT |
| Push, déploiement | clé VAPID servie ; `SUPABASE_ACCESS_TOKEN` valide, toutes les fonctions déployées |
| Lock | `lock_session.py` en `LOCK_DRY_RUN` au lundi 21h35 : compo publiée à jour (sinon ❌ et commande `republish_compo.py`), algo rejoué dans node, effectif complet (sinon ⚠️) |
| Score, stats | score déjà enregistré rejoué sur une copie → rien ne change ; `_computeStats(null)` ≡ tables figées |
| Horloges | `_matchDateParis` / `mvpDeadline` sous Paris, UTC, New York, Tokyo |

« Répartition rejouée différente de la compo publiée » n'est pas une alerte : la forme bouge après chaque match.
À la main : `python3 .github/scripts/rehearsal.py` (`REHEARSAL_DATE=2026-12-28`, `REHEARSAL_PAGES_WAIT=0` ; une
branche non mergée diffère forcément du site en ligne).
