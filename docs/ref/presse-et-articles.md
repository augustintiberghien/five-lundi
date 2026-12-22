# Presse, articles, focus, « À la une », fausses pubs

## Écrire l'article du débrief
1. **Rebaser d'abord** (`git fetch origin main && git reset --hard origin/main`, puis `grep -c "id:'sNN'"
   index.html`) : le lundi soir `main` a reçu le lock et le score ; une branche de la veille les effacerait. Le
   garde-fou des stats ne le voit pas (il compare le fichier à lui-même).
2. Relire `docs/contexte_groupe.md`. **Attendre l'homme du match** et les commentaires du vote.
3. **Demander le film du match** (déroulé, buteurs) **et les captures WhatsApp d'avant-match** s'il y en a eu ;
   ne jamais inventer un scénario, ne pas s'en passer non plus. Buteurs incertains → rester vague.
4. Débrief en note vocale : `pip install faster-whisper`, modèle `large-v3` en `int8`, la **liste des joueurs en
   `initial_prompt`** ; décoder avec ffmpeg (`-f f32le -ac 1 -ar 16000`) et passer le tableau numpy (`av.open`
   plante). Un prénom qui résiste : réextraire le clip seul. Transcriptions connues : « Speech » = Spy,
   « Gus » = Gugu, « Doudou » = Edouard.
5. Ajouter `ARTICLES['sNN']` (titre, chapô, blocs `p` / `h3` / `footer`, `kicker` gardé pour la recherche,
   `quote: {text, by, ctx}` seulement s'il y a une vraie bonne phrase) avec **`publishedAt`** (ISO `…Z`), qui
   libère l'atterrissage 4 h plus tard (cf. `vues.md`). Mettre à jour `docs/journal.md`.
6. Un vote émis depuis le mauvais profil se raconte tel quel, sans l'attribuer à la mauvaise personne ; la table
   `votes` ne se réécrit pas.

## Ton et vocabulaire
- Journal de sport : **« le cinq blanc / le cinq bleu »** (formule préférée), l'équipe blanche, les Bleus, les
  hommes en blanc… **Jamais « la Blanche l'emporte »** dans le texte (l'interface et les données gardent
  `nameA`/`nameB`). Varier d'un paragraphe à l'autre.
- Boîte à mots (à enrichir, pas à recopier) — équipes : la tunique blanche, la bande à X, la défense bleue ;
  victoires : plie l'affaire, s'offre le match, la correction (écart ≥ 5), la remontada, le hold-up ; scores
  serrés : à l'arraché, sur le fil, tout se joue sur un poteau ; moments : le trou d'air, le money time ;
  joueurs : le métronome, le renard des surfaces, le dernier rempart, le poumon. **« La manita » = 5-0
  exactement**, jamais autre chose.
- **Drôle sans être cruel** : le chambrage vise le jeu, jamais la personne. Pas de règlement de comptes.
- Le groupe appelle l'algorithme « Claude » : l'article peut citer les archives pour démentir une affirmation,
  sans se mettre en scène.
- Ne pas retoucher les articles publiés sans demande.

## Mise en page des articles
- Page de session et Presse : ouverture `_jrHero(s)` (SVG du terrain de côté, compo du soir, scores géants
  pleins et atténués, gagnants cerclés d'or ; pas de photo), puis « Compte rendu », titre Playfair, chapô,
  « Par Claude », corps en Source Serif 4 sur le fond, **fiche du match en pied** (`_jrFiche` / `_jrFacts` :
  écart record, match le plus prolifique / fermé, décidé à un but ; **pas de bilan par couleur**).
- Corps construit par `_jrBody` (seul constructeur), typographie par `_frTypo` (espaces insécables, `9‑10`) :
  ne jamais taper d'insécables à la main.
- Le bandeau « VESTIAIRE · L'hebdo » ne vit que dans la modale des focus.

## Onglet Presse
- Liste déduite d'`ARTICLES` + `SESSIONS`, rien d'autre à stocker. Périmètre `_presseScope` (règle des stats,
  `_presseSeason` à part). Barre collante `#pr-bar` : `📰 Matchs N · 🔎 Focus N · 🗄 Archives N`
  (`_prJumpCounts`). Sections `#pr-matches`, `#pr-focus-sec`, `#pr-arch-sec`. Carte Récap en fin de liste en
  25-26 / Toujours, sans filtre. Cartes façon « À la une », portraits des hommes du match par `_prLoadMotm`.
- Filtre par prénom : pastilles `#pr-sug` / `_prSug` (pas de `datalist`, invisible sur iPhone), joueur connecté
  en tête ; mentions et couleur portée (`_prWore`) sur chaque carte.
- **`_prSearch` ne repeint que `#pr-list`** (sinon le clavier se replie à chaque lettre).
- **`_prRegex` pose des `\b`** quand la requête commence et finit en ASCII (sinon « remi » trouve « remise ») ;
  recherche et surlignage partagent la même regex.
- **Champs de saisie à 16 px sur iPhone** (`@supports (-webkit-touch-callout:none)`) : en dessous, Safari zoome.
- `renderPresseView` (Presse) ≠ `renderPresence` (feuille de match).

## Focus
`FOCUS` (dernier `<script>`) : `{id, session, who, team?, kind, kicker, headline, sub, body, quote?, publishedAt,
cond?, draft?}`. Écrit à la demande de l'utilisateur, texte validé avant publication, **sauf la tâche planifiée du mardi**
(10h37 et 22h37, depuis le 22 décembre 2026) qui archive et publie seule : 0 à 3 focus par semaine selon les
angles, voix d'un reporter extérieur au five, aucune citation inventée (seuls les vrais commentaires de votes clos).
- Bandeau de stats recalculé à l'ouverture (`_focusRows`). Lecture dans `#focus-modal` (`openFocus`).
- Dans le rail tant que `session` est parmi les 3 derniers matchs et que `cond:{run:'D'|'V',min:N}` tient
  (`_focusLive`) ; sinon archive (« série terminée »). Toujours renseigner `cond` pour une série.
- **`ended:true` archive pour de bon.** Sans lui, un `cond.min` à 1 ressort dès la victoire suivante, avec des
  chiffres périmés (Michael, 21 décembre 2026).
- Focus d'équipe : `team:'A'|'B'`, `who:[]`, nom par `_focusName`. Une série se **met à jour** (nouvel id,
  nouveau `session`, `cond.min` relevé) au lieu de s'empiler.
- Faits tirés des données uniquement ; idées : séries, montagnes russes, duo sorti de la zone rouge.

## « À la une » (`#une`, au-dessus des pubs)
- Grande carte (dernier article : 4 chances sur 10, sinon tête du rail ; jamais deux fois de suite, `une_hero`)
  + rail de 8 cartes tiré uniformément, **figé par visite** (`buildPlan`, refait seulement à l'arrivée des votes).
- `SPOTS` : un `gen(saison)` par spot → `{kick, names, big|panel, head, dek, cta}` ou `null`. Solo, duos, équipes,
  records, face-à-face, votes (soirs clos seulement), presse, une fiche par joueur (`pl-<nom>`, `playerFacts`).
  Pastille de famille (`FAM`) : `Focus` = article écrit, `Fiche joueur` = fait calculé. Séries en cours seulement
  sur saison courante / Toujours (`live`). Verdicts à partir de 3 matchs, soirées difficiles à partir de 7 buts.
- Portraits en duotone vert/or ; titres jamais coupés (`fitUne` réduit la police).
- **Après tout ajout de spot, rejouer `gen()` sur chaque spot et chaque période** : une exception est avalée et
  la carte disparaît. Attention au hoisting dans l'IIFE (une fonction `list` écrasée par une variable).

## Fausses pubs
- Dernier `<script>`, aucun appel réseau. Tableaux : `ADS` (`[marque, emoji, dégradé, visuel, titre, texte,
  site, bouton, badge]`), `LIKERS`, `ORDERS`, `COMMENTS`, `NOTIFS` (`*gras*`).
- Carrousel en bas (6 s, pause au survol, compteur « n / N » au-delà de 20), une pub fixe au milieu de chaque
  article (`_fakeAdInline`, choisie par l'id), Vestiaire Premium, 5 notifications par visite (`fa_notif_seen`),
  qui attendent qu'une vraie bulle soit partie.
- **Mesurer à 320 px après chaque ajout** (la rangée de points grandit avec `ADS`).
- **Propos fictifs prêtés à de vrais joueurs : validation de l'utilisateur avant publication.**
