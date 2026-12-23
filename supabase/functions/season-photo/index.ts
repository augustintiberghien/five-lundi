/* La photo de la mi-saison (hors-série de décembre 2026) : une par joueur, facultative.
 *
 * Espace « souvenirs » PRIVÉ (20261224_souvenirs.sql) : les photos ne sont montrées
 * qu'aux joueurs avec leur lien perso, par des liens signés d'une heure.
 * Le joueur est identifié par son lien perso (x-player-token, vérifié par
 * player_whoami()). Une seule photo à la fois : il faut retirer la sienne pour en déposer
 * une autre. Chacun retire la sienne, un admin peut retirer n'importe laquelle.
 *
 * Corps JSON : {photo: base64 JPEG} pour déposer, {action: 'liste'} pour voir,
 * {action: 'retirer', name} pour supprimer (la sienne, ou n'importe laquelle pour un admin).
 * Ne jamais relayer tel quel le statut d'une API tierce dans new Response (cf. CLAUDE.md).
 */
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const ANON = Deno.env.get('SUPABASE_ANON_KEY')!
const SERVICE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
const BUCKET = 'souvenirs'
const DOSSIER = 'mi-saison-26-27'
const MAX_PHOTO = 900_000

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, prefer, x-player-token',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}
const reply = (status: number, body: unknown) =>
  new Response(typeof body === 'string' ? body : JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': typeof body === 'string' ? 'text/plain; charset=utf-8' : 'application/json' },
  })
const svc = { apikey: SERVICE, Authorization: `Bearer ${SERVICE}` }

async function whoami(token: string): Promise<{ name: string; admin: boolean } | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/player_whoami`, {
    method: 'POST',
    headers: { apikey: ANON, Authorization: `Bearer ${ANON}`, 'Content-Type': 'application/json', 'x-player-token': token },
    body: '{}',
  })
  if (!r.ok) throw new Error(`player_whoami ${r.status}`)
  const me = await r.json()
  return me && typeof me.name === 'string' ? { name: me.name, admin: !!me.admin } : null
}

const slug = (name: string) =>
  name.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'joueur'

async function liste(moi: string) {
  const r = await fetch(`${SUPABASE_URL}/storage/v1/object/list/${BUCKET}`, {
    method: 'POST',
    headers: { ...svc, 'Content-Type': 'application/json' },
    body: JSON.stringify({ prefix: DOSSIER, limit: 100 }),
  })
  if (!r.ok) return reply(502, 'Lecture des photos impossible')
  const files = ((await r.json()) as { name: string }[]).filter((f) => f.name.endsWith('.jpg'))
  const out = []
  for (const f of files) {
    const s = await fetch(`${SUPABASE_URL}/storage/v1/object/sign/${BUCKET}/${DOSSIER}/${f.name}`, {
      method: 'POST',
      headers: { ...svc, 'Content-Type': 'application/json' },
      body: JSON.stringify({ expiresIn: 3600 }),
    })
    const name = f.name.replace(/\.jpg$/, '')
    if (s.ok) out.push({ name, mine: name === moi, url: `${SUPABASE_URL}/storage/v1${(await s.json()).signedURL}` })
  }
  return reply(200, out)
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: { ...cors, 'Access-Control-Max-Age': '86400' } })
  if (req.method !== 'POST') return reply(405, 'POST seulement')

  const refus = 'Réservé aux joueurs avec leur lien perso.'
  const token = (req.headers.get('x-player-token') || '').trim()
  if (!token) return reply(403, refus)
  let me: { name: string; admin: boolean } | null
  try {
    me = await whoami(token)
  } catch (e) {
    console.error(e)
    return reply(502, 'Vérification du lien impossible, réessaie dans un instant.')
  }
  if (!me) return reply(403, refus)

  let body: Record<string, unknown>
  try {
    body = await req.json()
    if (!body || typeof body !== 'object') throw 0
  } catch {
    return reply(400, 'JSON invalide')
  }

  if (body.action === 'liste') return liste(slug(me.name))
  if (body.action === 'retirer') {
    if (typeof body.name !== 'string' || !/^[a-z0-9-]{1,40}$/.test(body.name)) return reply(400, 'Prénom invalide')
    if (!me.admin && body.name !== slug(me.name)) return reply(403, 'Tu ne peux retirer que ta photo.')
    const d = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}`, {
      method: 'DELETE',
      headers: { ...svc, 'Content-Type': 'application/json' },
      body: JSON.stringify({ prefixes: [`${DOSSIER}/${body.name}.jpg`] }),
    })
    return d.ok ? reply(200, { ok: true }) : reply(502, 'Suppression impossible')
  }

  if (typeof body.photo !== 'string' || body.photo.length > MAX_PHOTO * 1.4) return reply(400, 'Photo trop lourde')
  let bytes: Uint8Array
  try {
    bytes = Uint8Array.from(atob(body.photo.replace(/^data:image\/jpeg;base64,/, '')), (c) => c.charCodeAt(0))
  } catch {
    return reply(400, 'Photo illisible')
  }
  if (bytes.length < 500 || bytes.length > MAX_PHOTO || bytes[0] !== 0xff || bytes[1] !== 0xd8 || bytes[2] !== 0xff) {
    return reply(400, 'Photo invalide (JPEG attendu)')
  }
  const up = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${DOSSIER}/${slug(me.name)}.jpg`, {
    method: 'POST',
    headers: { ...svc, 'Content-Type': 'image/jpeg', 'x-upsert': 'false' },
    body: bytes,
  })
  if (!up.ok) {
    const why = await up.text()
    if (up.status === 409 || why.includes('Duplicate')) return reply(400, 'Tu as déjà une photo : supprime-la d’abord.')
    console.error('upload', up.status, why)
    return reply(502, 'Envoi de la photo impossible')
  }
  console.log(`Photo de mi-saison reçue : ${me.name}`)
  return reply(200, { ok: true })
})
