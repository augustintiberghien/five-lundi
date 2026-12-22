# Five Lundi — Leçons apprises

Ce qui a coûté cher au moins une fois, condensé en règles. Les règles en vigueur sont dans `docs/ref/` ;
le récit complet de chaque incident (dates, mesures) reste lisible par `git show 8ec84cb^:CLAUDE.md`. Ici,
la leçon seulement. État au 17 décembre 2026.

---

## 1. Dates et horloges

**Une soirée de five déborde sur le lendemain.** Toute règle qui compare des *journées*
retombe à faux à minuit, en plein vote. C'est arrivé deux fois : `mvpIsOpen` (le vote
disparaissait à 00h00 sans score) et l'atterrissage (le site quittait le match à 00h00).
→ La fin d'une soirée se mesure à **la deadline du vote** (22h30 le lendemain), jamais au
changement de date.

**Jamais `new Date()` mélangé avec `_parisNow()`.** Le compte à rebours donnait quatre
réponses différentes selon le fuseau du visiteur (jusqu'à « 7 j 15 h » depuis Tokyo la
veille du match). → Les deux côtés d'une comparaison dans le même repère, et un test sous
plusieurs `TZ` (`Europe/Paris`, `UTC`, `America/New_York`, `Asia/Tokyo`).

**Jamais de date lue par `split(' ')`.** Les libellés de créneau portent des décorations
(`· Reprise 🔥`, `(21h30)`, `1ᵉʳ`). Le piège est tombé **quatre fois** sur quatre fonctions
différentes (`isPresenceVisible`, `_dateKey`, `getNextMatchDate`, `_monthKey`), dont une
qui a masqué la feuille de match d'une reprise. → Toujours `_matchDayFromLabel()`.
→ Depuis le 17 décembre 2026, `scripts/check_index.js` le refuse à chaque push et chaque PR.

**`|| 7` transforme « aujourd'hui » en « dans une semaine ».** Le repli « prochain lundi »
sautait le lundi courant. Méfiance envers tout `% 7 || 7`.

## 2. Une règle = une seule définition

Chaque fois qu'une règle a été recopiée, les copies ont divergé :

- atterrissage calculé deux fois (`_curIsLanding` et `_landingSession`) → onglet actif dans
  un mois replié ;
- libellé du bouton de vote en six endroits → un seul helper `_mvpBtnLabel` ;
- trophées MVP recalculés par onglet → `_computeMotmTitles` partagée ;
- corps d'article → `_jrBody`, partagé par la session et la Presse.

→ Avant d'écrire une logique, chercher si elle existe déjà ; sinon l'écrire une fois et
l'appeler partout.

**Deux déclarations du même nom, la seconde gagne en silence** (`_currentSeason` /
`_seasonNow`, `list` écrasée par une variable du carrousel par hoisting). → `grep` le nom
avant de déclarer une fonction dans ce fichier de 12 500 lignes.

## 3. Deux onglets ne doivent jamais se contredire

Le Récap annonçait un top 10 qui n'était pas celui de Stats ; une fiche affichait
« 1 match » et « 🏆 2 ». → Un compteur couvre **le même périmètre** que les chiffres
affichés à côté de lui, et tout part de la même source (`PLAYER_STATS`,
`_computeStats(scope)`).

Garde-fou à rejouer après toute modification du calcul : `_computeStats(null)` doit
reproduire `PLAYER_STATS` et `PAIR_STATS` **à l'identique**.
⚠️ Ce garde-fou compare le fichier à lui-même : il passe au vert sur un fichier périmé
(cf. § 6).

## 4. Déterminisme de l'équilibrage

**Un tri stable choisit pour vous.** Les deux orientations d'un split avaient le même
score : la première énumérée gagnait toujours, donc le premier inscrit était en Blanche
10 fois sur 10. → Départager explicitement (`_halfHash`), jamais par l'ordre d'entrée.

**Pas de hasard dans la compo.** Plusieurs navigateurs et le lock la calculent en
parallèle ; c'est le déterminisme qui les met d'accord.

**Changer une règle ne recalcule rien.** Tant que `roster_key` correspond, site et lock
reprennent la ligne `slot_sessions` telle quelle, sans message d'alerte.
→ `republish_compo.py <slot>` **après** le merge sur `main`, **avant** 21h30.

**Un filtre trop tôt dans la hiérarchie vide le pool.** Le filtre « gardiens séparés »
passait avant SM et mobilité et laissait 2 compos sur 6 → devenu pénalité. Mesurer sur
quelques centaines de tirages avant de trancher.

**Quand une consigne de compo se lit de deux façons, calculer les deux et faire
trancher** : l'écart d'équilibre est le seul argument utile, et il ne se devine pas.

## 5. Infrastructure : rien n'est ponctuel, tout expire

- **Les crons GitHub Actions sont best-effort** : de 3 min à 6 h de retard mesurés. Le
  `workflow_dispatch` part en moins d'une seconde → le site déclenche lui-même le lock
  (`_maybeTriggerLock` → `trigger-lock`). Ne jamais conclure à un abandon le soir même :
  un run peut arriver des heures plus tard.
- **Ne jamais retaper une compo de mémoire.** Le 6 juillet, ça a raté un remplacement
  2 min avant que le run automatique (correct) n'arrive. → `workflow_dispatch` manuel.
- **Un token expire sans prévenir** : `GITHUB_PAT` (secrets Supabase) mort de mai à
  juillet, saisie du score cassée sans que personne ne le voie. → Le test `curl` à payload
  vide de `docs/ref/score-et-vote.md`. Depuis décembre 2026, vérifié chaque dimanche par la répétition
  (sonde `{"check":"pat"}` de `trigger-lock`).
- **`curl` ne teste pas le navigateur** : pas de préflight CORS. Tester l'`OPTIONS`
  explicitement.
- **Ne jamais relayer le statut d'une API tierce** dans `new Response` : 204 avec un corps
  lève, la fonction renvoie 500, le webhook rejoue.
- **`deploy-functions.yml` déploie tout ou rien** : une dépendance CDN en panne bloque
  toutes les fonctions.

## 6. Git : la branche périme en une nuit

Le lundi soir, `main` reçoit deux commits automatiques (lock, score). Une branche ouverte
avant est périmée le mardi matin ; la merger effacerait le lock et le score.
→ Avant d'écrire quoi que ce soit après un match :
`git fetch origin main && git reset --hard origin/main` (ou rebase), puis vérifier
`grep -c "id:'sNN'" index.html` et le drapeau `current`.

## 7. Lecture défensive des données

- **`undefined`, jamais `[]` ni `{}`, sur une lecture ratée.** `sbGetPresences` renvoyait
  `[]` en erreur comme sur feuille vide → Tim republié titulaire le 27 juillet.
  `sbGetPresenceMap` lève ; l'appelant décide.
- **Un état intermédiaire doit rester affiché.** Sous 10 disponibles, le site masquait
  tout et annonçait « 18/10 inscrits » le jour où il manquait quelqu'un. Garder la
  dernière compo publiée et montrer le trou.
- **Compter les disponibles, pas les inscrits.**

## 8. Interface

- **Mesurer avec les vraies polices.** La police de repli est plus large : conclure sur
  elle, c'est « corriger » une mise en page qui va bien. Rapatrier Saira Condensed et la
  servir via le routeur Playwright.
- **Mesurer à 320 px** après tout ajout (pubs, phrases de chargement, onglets) : la marge
  est d'une vingtaine de pixels.
- **Un champ de recherche ne repeint que sa liste**, sinon le clavier mobile se replie à
  chaque lettre.
- **Un rendu tardif ne doit pas repeindre par-dessus la vue ouverte** : lire l'état dans
  le DOM (`_visibleViewTab`), pas dans une variable parallèle.
- **Mesurer avant de décider** (écussons : le « coq blanc » était marine ; le vrai logo
  bat le blason généré à 14 px).
- **Ce que l'utilisateur a refusé reste refusé** : notes d'équilibrage dans l'en-tête,
  décompte sur le bouton Inscriptions, pastille de couleur dans l'en-tête, fond plein vert.

## 9. Poids du fichier

Les photos pleine résolution faisaient 94 % d'un `index.html` de 6,5 Mo. Aujourd'hui
plus aucune image en base64 : `img/joueurs/`, `img/clubs/`, réduites à ~240 px avant
ajout. Ne jamais agrandir, ne pas ré-encoder si ça ne fait pas gagner d'octets.

## 10. Écriture des articles

- **Demander le film du match** (et les captures WhatsApp d'avant-match) avant d'écrire.
  Sans récit, l'article se replie sur le vote ; un scénario inventé est pire.
- **Les archives démentent ou confirment** une affirmation de chambrage : c'est le rôle du
  journal, sans règlement de comptes.
- **Vérifier qui a voté depuis quel profil** avant de citer un commentaire de vote.
- **Transcription vocale** : faster-whisper `large-v3` int8 + roster en `initial_prompt`,
  décodage via ffmpeg (`av.open` plante).
- **Dépôt public** : surnoms seulement, rien de privé (`docs/contexte_groupe.md`). Propos
  fictifs prêtés à de vrais joueurs (pubs, focus) : toujours validés avant publication.
- Vocabulaire : « le cinq blanc / bleu », « les Bleus », jamais « la Blanche l'emporte ».

## 11. Ne pas cocher ce qui ne marche pas

Les notifications push étaient cochées au backlog alors que trois verrous les
empêchaient de partir (clé VAPID vide, table absente, icône manquante). Une case cochée
sur une fonction jamais branchée fait croire pendant des mois qu'elle marche.

## 12. La base est une saisie publique

La clé anon est dans `index.html` : n'importe qui écrit dans les votes, les inscriptions, la
feuille de match et la compo partagée. Tout ce qui en vient passe par `_dbName` / `_dbVotes` /
`_dbCompo` (site) ou `.github/scripts/db_input.py` (scripts), et un texte libre (commentaire de
vote) est échappé avant `innerHTML`. Une nouvelle lecture de la base suit la même règle. Reste
ouvert : changer les équipes en douce ou ajouter de faux votes, qui demande de restreindre
l'écriture dans Supabase.
