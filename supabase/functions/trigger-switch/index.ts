// Désactivée le 9 décembre 2026.
//
// Elle comptait les votes à chaque insertion dans `votes` (webhook de la base) et, au
// 10ᵉ, dispatchait `switch-session.yml` pour passer `current: true` à la session
// suivante 3 h après la clôture. Depuis que le lock du lundi crée lui-même la session
// `current: true`, ce workflow ne trouvait plus jamais rien à faire — mais chaque
// semaine un run dormait 3 h avant de le constater. Workflow et script sont retirés.
//
// La fonction reste en place et répond 200 sans rien faire : le webhook de la base
// l'appelle encore, et une erreur le ferait rejouer. Pour finir le ménage, supprimer
// d'abord le webhook dans Supabase (Database → Webhooks), puis ce dossier.
Deno.serve(() => new Response('trigger-switch désactivée', { status: 200 }))
