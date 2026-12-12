const GITHUB_PAT = Deno.env.get('GITHUB_PAT')!
// Fournies d'office par Supabase à chaque Edge Function.
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SUPABASE_ANON_KEY = Deno.env.get('SUPABASE_ANON_KEY')!

/* Saisie réservée aux liens perso (décembre 2026) : sans jeton valide, pas de score.
   Le premier score envoyé l'emporte (set_score.py n'écrase jamais), donc on ne le
   laisse pas à n'importe qui. La vérification passe par player_whoami(), qui lit
   l'en-tête x-player-token : même règle que la base, aucun hachage recopié ici. */
async function playerFromToken(token: string): Promise<string | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/player_whoami`, {
    method: 'POST',
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: `Bearer ${SUPABASE_ANON_KEY}`,
      'Content-Type': 'application/json',
      'x-player-token': token,
    },
    body: '{}',
  })
  if (!r.ok) throw new Error(`player_whoami ${r.status}`)
  const me = await r.json()
  return me && typeof me.name === 'string' ? me.name : null
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, {
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'POST, OPTIONS',
        // Le front envoie Authorization (clé anon Supabase) en plus de Content-Type.
        // Sans ces deux noms ici, le préflight échoue et le navigateur bloque l'appel
        // avant de l'émettre : le formulaire affiche « Erreur réseau » sans qu'aucune
        // requête n'atteigne la fonction. Invisible en curl, qui ne fait pas de préflight.
        // x-player-token : le jeton du lien perso, exigé pour saisir un score.
        'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-player-token',
        'Access-Control-Max-Age': '86400',
      },
    })
  }

  let body: { session_id?: string; score_a?: number; score_b?: number }
  try {
    body = await req.json()
  } catch {
    return new Response('Invalid JSON', { status: 400, headers: corsHeaders() })
  }

  const { session_id, score_a, score_b } = body

  if (!session_id || typeof score_a !== 'number' || typeof score_b !== 'number') {
    return new Response('Champs manquants', { status: 400, headers: corsHeaders() })
  }
  if (score_a < 0 || score_b < 0 || score_a > 30 || score_b > 30) {
    return new Response('Score hors limites (0-30)', { status: 400, headers: corsHeaders() })
  }
  if (score_a === score_b) {
    return new Response('Match nul impossible', { status: 400, headers: corsHeaders() })
  }

  const token = (req.headers.get('x-player-token') || '').trim()
  let player: string | null = null
  if (token) {
    try {
      player = await playerFromToken(token)
    } catch (e) {
      console.error(e)
      return new Response('Vérification du lien impossible, réessaie dans un instant.', { status: 502, headers: corsHeaders() })
    }
  }
  if (!player) {
    return new Response('Réservé aux joueurs avec leur lien perso.', { status: 403, headers: corsHeaders() })
  }

  const winner = score_a > score_b ? 'A' : 'B'
  console.log(`Score reçu : ${session_id} — ${score_a} vs ${score_b} (winner=${winner}) par ${player}`)

  const gh = await fetch(
    'https://api.github.com/repos/augustintiberghien/five-lundi/actions/workflows/set-score.yml/dispatches',
    {
      method: 'POST',
      headers: {
        Authorization: `token ${GITHUB_PAT}`,
        Accept: 'application/vnd.github.v3+json',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        ref: 'main',
        inputs: { session_id, score_a: String(score_a), score_b: String(score_b), winner, by: player },
      }),
    }
  )

  if (gh.ok) return new Response('Score envoyé', { status: 200, headers: corsHeaders() })
  const msg = await gh.text()
  // Jamais le statut de GitHub tel quel (cf. CLAUDE.md : un 204 relayé fait lever new Response).
  return new Response(msg, { status: 502, headers: corsHeaders() })
})

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-player-token',
    'Content-Type': 'text/plain',
  }
}
