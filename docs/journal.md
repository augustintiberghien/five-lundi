# Journal : sessions, compos et récits des soirées, revues

> Détail déplacé de `CLAUDE.md` le 17 décembre 2026 (texte d'origine, inchangé). L'index des règles reste dans `CLAUDE.md`.

## Sessions existantes
| ID | Date | Score | current |
|----|------|-------|---------|
| s33 | 14 décembre 2026 | 10 – 7 (A) | ✅ |
| s32 | 7 décembre 2026 | 11 – 7 (A) | |
| s31 | 30 novembre 2026 | 14 – 7 (A) | |
| s30 | 23 novembre 2026 | 11 – 7 (A) | |
| s29 | 16 novembre 2026 | 12 – 7 (A) | |
| s28 | 9 novembre 2026 | 5 – 4 (A) | |
| s27 | 2 novembre 2026 | 10 – 7 (A) | |
| s26 | 26 octobre 2026 | 12 – 11 (A) | |
| s25 | 19 octobre 2026 | 11 – 9 (A) | |
| s24 | 12 octobre 2026 | 4 – 12 (B) | |
| s23 | 5 octobre 2026 | 11 – 5 (A) | |
| s22 | 28 septembre 2026 | 12 – 8 (A) | |
| s21 | 21 septembre 2026 | 10 – 9 (A) | |
| s20 | 14 septembre 2026 | 9 – 10 (B) | |
| s19 | 7 septembre 2026 | 9 – 8 (A) | |
| s18 | 31 août 2026 | 10 – 9 (A) | |
| s17 | 27 juillet 2026 | 15 – 10 (A) | |
| s16 | 20 juillet 2026 | 14 – 8 (A) | |
| s15 | 6 juillet 2026 | 11 – 8 (A) | |
| s14 | 29 juin 2026 | 8 – 9 (B) | |
| s13 | 15 juin 2026 | 7 – 10 (B) | |
| s12 | 8 juin 2026 | 10 – 11 (B) | |
| s11 | 1 juin 2026 | 8 – 6 (A) | |
| s10 | 25 mai 2026 | 8 – 7 (A) | |
| s9 | 18 mai 2026 | 12 – 7 (A) | |
| s8 | 11 mai 2026 | 3 – 4 (B) | |
| s7 | 4 mai 2026 | 8 – 12 (B) | |
| s6 | 27 avril 2026 | 9 – 13 (B) | |
| s5 | 20 avril 2026 | 16 – 10 (A) | |
| s4 | 13 avril 2026 | 10 – 8 (A) | |
| s3 | 6 avril 2026 | 14 – 10 (A) | |
| s2 | 30 mars 2026 | 12 – 7 (A) | |
| s1 | 23 mars 2026 | 8 – 16 (B) | |

## Revue du 8 septembre 2026 (tour complet du site)

Passage de tous les onglets dans Chromium avec Supabase branché. Chaîne du lundi soir
vérifiée sur s19 : lock automatique à **21h39** (9 min de retard, dans la fenêtre), score
saisi depuis le site à **23h00**, atterrissage sur s19 le lendemain, vote MVP ouvert
jusqu'à 22h30. Garde-fou des stats revérifié : `_computeStats(null)` reproduit
`PLAYER_STATS` et `PAIR_STATS` **à l'identique** — 24 joueurs, **161 paires** (157 au
24 août, deux journées de plus depuis). Aucune erreur JS sur aucun onglet.

Quatre défauts trouvés et corrigés le jour même :

- **« résultats à midi »** sous le bandeau « vote en cours » de l'onglet Stats. La
  clôture est à 10 voix ou 22h30 le lendemain, jamais à midi — l'heure était en dur et
  fausse depuis que la deadline a bougé. Remplacée par « résultats après clôture », qui
  ne redit pas une règle vivant déjà dans `mvpDeadline`.
- **Teaser d'Inscriptions périmé** : « La trêve est finie. Reprise le lundi 31 août à
  21h30 » s'affichait encore alors que deux journées étaient jouées.
- **`SEASON_RESUME` resté au 31 août 2026**, dans le passé, alors que son propre
  commentaire dit de le repasser à `null` à la reprise. Sans effet (tous les tests sont
  `> now`) mais c'est un piège posé : remis à `null`, avec le mode d'emploi pour la
  prochaine trêve.
- **`getNextMatchDate` lisait la date par `split(' ')` avec `length === 3`** — le piège
  documenté plus haut, tombé trois fois déjà. Il ne mordait pas encore (les entrées
  `SESSIONS` portent une date nue), mais la première date décorée aurait fait tomber le
  compte à rebours sur « lundi prochain » en silence. Passé par `_matchDayFromLabel`.

Deux points laissés en l'état, volontairement :

- **Pas d'article pour s19** dans `ARTICLES` — il s'écrit au débrief, le vote n'était pas
  clos. L'onglet Presse n'affiche donc qu'un article pour la saison 26-27.
- ~~**Le compte à rebours raisonne en heure locale du visiteur**~~ — **corrigé le
  14 septembre 2026**, en même temps qu'un défaut bien plus visible : il ignorait les
  créneaux ouverts et annonçait le match de ce soir dans une semaine. Cf. « Compte à
  rebours » plus haut.

## Joueurs actifs (s33 — 14 décembre 2026)
Blanche ⚪ : Ibrahima, Edouard, Spy, Gugu, Johann
Bleue 🔵 : Michael, Landry, Flo, Alex, Samba
La Blanche l'emporte 10-7 (aucun banc). Équilibrage **73 – 73**. **Neuvième victoire blanche de rang, record absolu** (précédent : 5 en blanc, s15-s19 ; 3 en bleu). Déroulé : 1-0, 2-0, 2-1 (Samba, but de la soirée), 3-1, 4-1, puis Samba touché derrière le genou sur une faute d'Edouard et forfait jusqu'à fin décembre (il finit dans les cages), 8-3, 8-5, 8-6, 9-6, 9-7, 10-7. Score saisi depuis le site par Gugu.
Homme du match : **Ibrahima**, 5 voix sur 10 (Spy, Alex, Johann, Flo, Samba), devant Johann (2), Edouard, Alex et Spy (1). Son deuxième titre après le 5 octobre. Vote clos à 10 voix le 15 décembre à 09h44 Paris. Les blagues du vote sur le genou de Samba ont été gardées dans l'article à la demande de l'utilisateur (« c'est pas hardcore »). Article `ARTICLES['s33']` et trois focus : `ibrahima-s33`, `blancs-s33` (premier focus d'équipe), `alex-s33` (remplace `alex-s31`, sept défaites).

## Joueurs actifs (s32 — 7 décembre 2026)
Blanche ⚪ : Michael, Ibrahima, Jack, Henri, Samba
Bleue 🔵 : Rémi, Khalid, Landry, Dylan, Invité
La Blanche l'emporte 11-7 (aucun banc). Équilibrage **74,5 – 75**. Créneau avec `together:[['Invité','Landry'],['Michael','Samba']]`. **Samba joue sous son propre nom** (profil, première apparition au tableau : 1 match, 1 victoire). Score saisi depuis le site, commit « Auto : score s32 » à 23h23 UTC. Votes à 2 voix au débrief : Khalid et Michael ont voté Samba. Homme du match : **Samba**. Article publié le 8 décembre (`ARTICLES['s32']`), avec le focus `henri-s32` (« Henri, le gardien qui marque »).

## Joueurs actifs (s31 — 30 novembre 2026)
Blanche ⚪ : Cyril, Spy, Dylan, Gugu, Landry
Bleue 🔵 : Michael, Alex, Théo, Hugo, Thomas D
La Blanche l'emporte 14-7 (banc : Jack). Équilibrage **73 – 73**.

## Joueurs actifs (s30 — 23 novembre 2026)
Blanche ⚪ : Rémi, Michael, Johann, Landry, Flo
Bleue 🔵 : Gugu, Edouard, Spy, Dylan, Hugo
La Blanche l'emporte 11-7 (banc : Ibrahima, Raphaël, Jack, Thomas D ; Khalid, Cyril, Alex, Théo absents). Équilibrage **74 – 74** : en notes de base la Bleue était devant (75 contre 71), la forme du moment (+3 contre −1) a refait l'égalité — c'est dans l'article. Déroulé : la Bleue mène six fois (1-0, 2-0, 3-1, 4-3, 5-4, 6-5, 7-6), la Blanche revient chaque fois, puis 4 buts de rang (7-7 → 11-7). Spy marque 3 buts, Gugu aucun.
Homme du match : **Johann**, 6 voix sur 10, devant Flo (4) ; Johann et Flo se sont votés l'un l'autre, aucun vote pour Michael. Vote clos à 10 voix le 24 novembre à 08h21 Paris, article publié à 09h31 Paris (`publishedAt` 08:31 UTC, heure réelle). Débrief dicté par l'utilisateur (Michael chef d'orchestre) ; transcription vocale : « Speech » = Spy, « Gus » = Gugu, « Doudou » = Edouard. Les « 2 lucarnes de Flo » (vote de Johann) ont été confirmées par l'utilisateur : écrites comme un fait. Article dans `ARTICLES['s30']`.

## Joueurs actifs (s28 — 9 novembre 2026)
Blanche ⚪ : Michael, Gugu, Spy, Landry, Raphaël
Bleue 🔵 : Rémi, Flo, Henri, Jack, Alex
La Blanche l'emporte 5-4 (banc : Khalid, Thomas D). Équilibrage **70 – 69,5**. Premier but à la 22ᵉ minute, 5-1 puis remontée bleue
trop tardive. Spy signe 3 des 5 buts blancs (le 1-0 est un but contre son camp de Rémi). Buteurs bleus flous (Jack peut-être 3, Alex 1) : article vague.
Homme du match : **Spy**, 7 voix sur 10, devant Michael, Jack et Rémi (1 chacun). Vote clos à 10 voix le 10 novembre à 00h44 Paris,
article publié à 00h50 (`publishedAt` réel). Débrief reçu par Gugu en texte. Article dans `ARTICLES['s28']`.

## Joueurs actifs (s27 — 2 novembre 2026)
Blanche ⚪ : Michael, Gugu, Spy, Johann, Théo
Bleue 🔵 : Ibrahima, Khalid, Cyril, Landry, Jack
La Blanche l'emporte 10-7 (banc : Thomas D, Edouard). Équilibrage **72,5 – 73**. Homme du match : **égalité Gugu, Spy et Johann**
(vote présenté côte à côte sous un bandeau « Égalité · N votes chacun »). Article dans `ARTICLES['s27']`.

## Joueurs actifs (s26 — 26 octobre 2026)
Blanche ⚪ : Spy, Théo, Jack, Henri, Invité (Samba)
Bleue 🔵 : Michael, Ibrahima, Dylan, Hugo, Quentin
La Blanche l'emporte 12-11. Équilibrage **75 – 75**. Débrief en deux notes vocales (Michael, reporter côté bleu ; Spy, côté blanc),
transcrites avec faster-whisper (même méthode que s25). Homme du match : **égalité 4-4 entre Jack et Samba (Invité)**, Théo et Dylan 1 voix.
Article dans `ARTICLES['s26']`. ⚠️ `Invité` est un nom générique : le titre de Samba s'inscrit sous « Invité ».

## Joueurs actifs (s25 — 19 octobre 2026)
Blanche ⚪ : Michael, Edouard, Hugo, Théo, Jack
Bleue 🔵 : Rémi, Khalid, Dylan, Landry, Raphaël
La Blanche l'emporte 11-9. Équilibrage **74,5 – 75**. Déroulé : 1-0 bleu, but contre son camp de Raphaël (1-1),
puis 2-1, 2-2, 3-2, 3-3, 5-3, 5-4 et un triplé de Hugo en trois minutes pour conclure.

Homme du match : **Hugo**, 6 voix sur 10, devant Théo, Edouard, Landry et Jack (1 chacun). Son deuxième titre
de la saison 26-27. Vote clos à 10 voix le 20 octobre. Débrief reçu en **deux notes vocales de Rémi** (avant-match
et débrief), transcrites avec faster-whisper : `av.open` plante avec la version de PyAV installée (argument
`metadata_errors`), donc décoder soi-même avec ffmpeg (`-f f32le -ac 1 -ar 16000`) et passer le tableau numpy.
Anecdote centrale : les « pauses techniques » de Michael, présentées comme un plan de jeu par Landry (recours, but
en lucarne refusé). Article publié dans `ARTICLES['s25']`.

## Joueurs actifs (s23 — 5 octobre 2026)
Blanche ⚪ : Rémi, Michael, Ibrahima, Tim, Jack
Bleue 🔵 : Gugu, Cyril, Spy, Thomas D, Quentin
La Blanche l'emporte 11-5 (banc : Khalid). Équilibrage **70 – 68,5**, avec `together:['Spy','Gugu','Cyril']`
sur le créneau. 5-5 après une demi-heure, puis six buts blancs sans réponse : plus gros écart de la
saison 26-27, huitième victoire blanche sur les dix dernières.

Homme du match : **Ibrahima**, 8 voix sur 10, devant Tim et Jack (1 chacun). **Son premier titre** —
il n'avait eu qu'une voix par soir, trois fois (s7, s20, s21). Les cinq joueurs de la Bleue ont voté pour
lui. Il passe à 21 matchs / 11 victoires. Vote clos à 10 voix le 6 octobre à 09h29, article publié à
09h40 (`publishedAt` à l'heure réelle). Débrief reçu en note vocale, transcrit par l'utilisateur.

⚠️ **Le lock du 5 octobre est parti avec 2h de retard** : aucun run `schedule` ce soir-là, et les deux
`workflow_dispatch` (22h52, 22h55 Paris) sont restés `queued` ~10 min avant de partir. Le déploiement
Pages a pris 11 min de plus. Même cause que le 31 août : l'engorgement de GitHub Actions. Le filet du
site (`_maybeTriggerLock`) n'a pas suffi seul — personne n'avait ouvert la page après 21h30.

## Joueurs actifs (s21 — 21 septembre 2026)
Blanche ⚪ : Hugo, Ibrahima, Landry, Quentin, Invité (Kylian, le +1 de Quentin)
Bleue 🔵 : Dylan, Edouard, Gugu, Rémi, Spy
La Blanche l'emporte 10-9. Dix-neuf inscrits, neuf désistements. Équilibrage **69 – 69**,
écart nul, et **quatrième journée d'affilée décidée par un seul but** (10-9, 9-8, 9-10,
10-9) — la Blanche gagne six des sept dernières. Déroulé : 1-1 longtemps, puis 3-2, 4-2,
5-2, 6-3, **8-3** (+5), remontée bleue jusqu'à **8-8**, puis 9-8, 10-8, 10-9.

Homme du match : **Landry**, 7 voix sur 10, devant Ibrahima, l'Invité et Hugo (1 chacun).
**Son premier titre** — avant ce soir il n'avait reçu que **deux voix dans toute sa
carrière** (le 15 juin, match gagné par Samy). Il passe de 6 matchs / 2 victoires à 7 / 3.
Article poussé dans `ARTICLES['s21']`, `publishedAt` à l'heure réelle.

**Le match s'est joué sur WhatsApp avant le coup d'envoi.** À 18h11 Hugo découvre la compo :
« Est-ce que je pourrais jouer avec Dylan un jour ? ». Landry : « Non. Sujet suivant. »
Hugo : « ça me fait chier de jouer avec l'invité, Quentin et Ibra. Mais je ne cible
personne. » Il se justifie par « je connais Ibra par cœur, je joue avec lui 1 semaine sur
2 » — **démenti par les archives** : trois matchs ensemble avant ce soir, et une première
fois avec Quentin. Escalade jusqu'au GIF de Payet : « J'allume la mèche en conf de presse,
le reste appartient à l'histoire. » Il gagne, marque beaucoup — et le trophée individuel
qu'il réclamait part chez Landry, pour qui il a lui-même voté. Le vote referme la boucle :
l'invité reçoit la voix de Spy (« le genre de joueur qu'on a envie d'avoir avec soi »),
Ibra celle de Landry, et **Quentin vote pour Hugo**, seule voix de ce dernier.

⚠️ **Le groupe appelle l'algorithme « Claude »** et s'en sert dans le chambrage (« Claude
aime bien séparer les amitiés », « balance pas de fausses rumeurs sinon Claude t'allume
dans la presse »). L'article l'assume sans se mettre en scène : il cite les archives pour
démentir une affirmation, ce qui est le rôle du journal. **Ne pas en faire un règlement de
comptes** — Hugo a gagné le match, l'article le dit, et c'est le vote qui fournit la chute.

⚠️ **Les captures WhatsApp valent mieux que n'importe quel résumé.** Demander le film du
match (règle posée après s19) **et** les échanges d'avant-match quand il y en a eu : ici,
l'article était là.

### ⚠️ Une branche de travail périme en une nuit — toujours rebaser avant d'écrire

Le 22 septembre, l'article a d'abord été écrit dans l'`index.html` de la branche, restée
au **commit d'avant le lock**. Ce fichier ne contenait **ni la session s21, ni le score,
ni les stats à jour** : merger cette branche aurait **effacé de `main` le lock et le
score** poussés automatiquement la veille au soir. Deux chiffres faux étaient déjà dans le
texte (Landry annoncé à 6 matchs / 2 victoires, soit son bilan d'*avant* le match).

Le lundi soir, `main` reçoit **deux commits automatiques** (lock 21h30, puis score). Toute
branche ouverte avant est donc périmée dès le mardi matin. **Avant d'écrire l'article :
`git fetch origin main && git reset --hard origin/main`** (ou rebaser), et vérifier
`grep -c "id:'sNN'" index.html`.

⚠️ Le garde-fou `_computeStats(null)` **ne détecte pas ça** : il compare le fichier à
lui-même, donc il passe au vert sur un fichier périmé. Ce qui l'a révélé : un contrôle du
drapeau `current`, qui annonçait s20 au lieu de s21.

## Joueurs actifs (s20 — 14 septembre 2026)
Blanche ⚪ : Rémi, Ibrahima, Alex, Samba (Invité), Thibault
Bleue 🔵 : Michael, Edouard, Khalid, Henri, Thomas D
La Bleue l'emporte 10-9. Vingt et un inscrits, **onze désistements** : dix
disponibles pile, personne au banc. Deux remplacements à la minute près — Samba entre
le 11 septembre à 12h34, une minute après le désistement de Samy ; Thibault s'inscrit
le 14 à 10h34, une minute après celui de Landry. **Première de Thibault** (1 match,
0 victoire) et deuxième de Thomas D. Équilibrage 66,5 contre 67, et **troisième
journée d'affilée à un but d'écart** (10-9, 9-8, 9-10) ; la Bleue met fin à cinq
victoires blanches de rang, elle n'avait plus gagné depuis le 29 juin.

Homme du match : **Khalid**, 7 voix sur 10, devant Henri, Samba et Ibrahima (1 chacun).
**Son premier titre en championnat** — il avait figuré quatre fois au tableau sans
gagner (2 le 11 mai, 1 le 25 mai, 2 le 8 juin, 3 le 20 juillet), son seul trophée
étant celui du tournoi du 22 juin. Il n'avait plus joué depuis le **20 juillet**,
huit semaines et trois journées manquées.

Le match, d'après le débrief vocal de Rémi : la Blanche s'envole (Samba très fort
d'entrée, reprise de volée d'Alex, doublé de Rémi sorti de sa cage), jusqu'à **+4** —
« un peu humiliant » — puis « énormément d'offrandes de buts à la Bleue, qui avait
juste à pousser la balle ». Khalid trouve « un cinquième poumon », Thomas D remonte
d'un cran, Michael plante le but décisif habituel, et Henri « sauve la baraque » dans
les cages. Verdict de Rémi : « le plus gros vol de l'histoire ».

⚠️ **Deux votes ont été émis depuis le mauvais profil**, et c'est dans l'article :
Henri a voté pour lui-même depuis le profil de Khalid (ligne `voter:'Khalid',
motm:'Henri'`), puis Khalid a fait de même depuis le profil d'Henri (ligne
`voter:'Henri', motm:'Khalid'`, « Évident ! ») — non par erreur mais pour rétablir
les comptes. Les deux s'annulent exactement, le total 7-1-1-1 est celui qu'aurait
donné un scrutin propre. **Ne pas citer « Évident ! » comme un témoignage d'Henri sur
Khalid** : c'est Khalid sur Khalid. La table `votes` reste telle quelle, on ne
réécrit pas des bulletins.

⚠️ **Le débrief est arrivé en note vocale** (m4a). Aucun outil de transcription n'est
préinstallé : `pip install faster-whisper` puis modèle `large-v3` en `int8`, avec la
**liste des joueurs en `initial_prompt`** — sans elle les prénoms sortent faux
(« Bamba », « Raleigh », « Tiddy » pour Samba, Khalid et TD). Sur un prénom qui résiste,
réextraire le clip de quelques secondes et le repasser seul avec le roster : c'est ce
qui a tranché Khalid.

## Joueurs actifs (s19 — 7 septembre 2026)
Blanche ⚪ : Spy, Alex, Cyril, Hugo, Gugu
Bleue 🔵 : Michael, Flo, Edouard, Johann, Quentin
Blanche l'emporte 9-8. Vingt inscrits, trois absents de dernière minute (Samy, Rémi,
Jack), sept sur le banc. Équilibrage à 69,5 partout — zéro d'écart, ce qui **n'est pas
une première** (s12, s14, s16 et s17 aussi ; ne pas répéter l'erreur de la première
version de cette note), mais aucun de ces ex æquo n'avait donné un score aussi serré.
Homme du match : **Spy**, 6 voix sur 10, devant Johann (2), Gugu (1) et Alex (1) —
**son premier titre**, après avoir figuré au vote cinq fois sans jamais le gagner
(1, 1, 2, 2, 3 voix, puis 6). Lock automatique à 21h39, score saisi depuis le site à
23h00 : la chaîne complète a tourné sans intervention. Article poussé dans
`ARTICLES['s19']`, écrit à partir du déroulé donné par l'utilisateur **et** des
verbatims des dix votes. Le match : 3-0 Blanche (deux buts de Gugu, dont l'ouverture
sous ses nouvelles couleurs du LOSC, le second à la 13ᵉ), remontée bleue but à but
jusqu'à 7-7, puis **7-8 — la Bleue devant pour la première fois** ; dix minutes de
stress, égalisation de Spy à 8-8, faute tactique de Gugu sur Flo, et 9-8 signé Alex
au bout d'**une heure et trois minutes**.

⚠️ **Méthode, pour la prochaine fois** : une première version de cet article a été
écrite sans le récit du match, faute de l'avoir retrouvé dans le fil — et l'article
s'était replié sur le vote. Le déroulé avait pourtant été envoyé la veille. **Avant
d'écrire un article, demander le film du match plutôt que de faire sans** ; ne jamais
inventer un scénario, mais ne pas s'en passer non plus quand il existe.

## Joueurs actifs (s18 — 31 août 2026, reprise)
Blanche ⚪ : Michael, Edouard, Gugu, Spy, Hugo
Bleue 🔵 : Rémi, Ibrahima, Johann, Quentin, Flo
Blanche l'emporte 10-9. Première journée de la saison **26-27**. Seize inscrits mais
seulement dix présents : les six du banc (Khalid, Landry, Théo, Henri, Dylan, Jack)
ne se déplacent pas. Équilibrage à 69,5 contre 69 — l'écart le plus serré produit
jusqu'ici — pour un but d'écart au final. Homme du match : Hugo (5 voix), devant Spy
(3), Michael (1) et Gugu (1). Article poussé dans `ARTICLES['s18']`.

**⚠️ Audit du 31 août 2026 — retard record des crons (constat corrigé le 1ᵉʳ
septembre).** Le soir même, aucun run planifié n'était visible et l'audit a conclu à
un abandon complet. **C'était faux** : les runs sont arrivés après coup, tous en
succès — le premier à 21h59 UTC (**23h59 Paris**), le dernier à 01h20 UTC (03h20
Paris). La fenêtre de crons couvre 16h00→22h30 UTC : le retard va donc d'environ
**2h50 sur le dernier cron à près de 6h sur le premier**, et **aucun n'a atterri près
de 21h30 Paris**. À comparer au 13 juillet (8/22, retard moyen 180 min) et au
20 juillet (22/22, 63 min). Leçon de méthode : **ne pas conclure à un abandon le soir
même** — un run planifié peut arriver des heures plus tard, et la compensation par
fenêtre élargie ne protège que jusqu'à ~3h30 de retard. Conséquences en
cascade : pas d'entrée `SESSIONS` → **le site atterrissait sur s17 (27 juillet)** car
la règle d'atterrissage d'alors n'opérait que tant que `_parisNow() < SEASON_RESUME`
(corrigé depuis, cf. « Atterrissage » plus bas) → et **pas de formulaire de score**,
qui exige une entrée `SESSIONS` sans score. Remède appliqué : `workflow_dispatch` sur
`lock-session.yml`, qui a repris la compo `slot_sessions` telle quelle (aucun
reshuffle, aucune inversion de couleur). **Ne jamais retaper la compo de mémoire —
le dispatch manuel reste fiable même quand aucun cron n'est arrivé à l'heure.** Cinq absents (Tim, Khalid, Landry, Henri, Thomas D) et trois remplacements successifs absorbés automatiquement dans la journée : la compo publiée est restée alignée sur les titulaires effectifs à chaque mouvement, et le lock l'a reprise telle quelle.

**⚠️ Audit du 20 juillet 2026** : le lock auto a tourné à l'heure (20h49 UTC / 22h49 Paris, dans la fenêtre étendue) mais a figé une mauvaise répartition des couleurs (Gugu/Théo et Dylan/Thomas D inversés par rapport à la compo décidée avant match). Cause : des absences de dernière minute (Alex, Cyril, Henri, Hugo, Landry, Raphaël, Tim) déclarées sur la feuille de match ont changé les 10 titulaires effectifs, mais **marquer un joueur absent ne redéclenche pas `syncSharedTeams`** (seuls `doUnregister`/nouvel inscrit le font) — la compo publiée dans `slot_sessions` est donc restée périmée. Au lock, `lock_session.py` a détecté le désaccord ("compo publiée absente ou périmée") et est tombé dans le repli : régénération complète par `_genBalancedTeams`, qui reshuffle tout le monde (option B, pas d'échange minimal) au lieu de ne remplacer que les absents. Corrigé manuellement dans `SESSIONS` (s16) + `PLAYER_STATS`/`PAIR_STATS` recalculés sur la bonne compo.

**Corrigé le 27 juillet 2026** : `setPresence` déclenche désormais `_resyncSharedCompo` quand un joueur passe absent ou revient de l'absence, et `syncSharedTeams` calcule les **titulaires effectifs** via `_effectiveRoster` (inscrits dans l'ordre, banc trié par `benchPriority`, absents retirés, 10 premiers) — exactement la règle de `lock_session.py`. La compo publiée dans `slot_sessions` reste donc toujours à jour avant le lock : à 21h30 le script la reprend telle quelle (`roster_key` correspond) au lieu de tomber dans le repli qui reshuffle tout.
