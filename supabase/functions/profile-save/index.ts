/* Profil d'un joueur (décembre 2026) : photo, mot sur lui, équipe de cœur, poste.
 *
 * Seule porte d'écriture de la table site_profiles et de l'espace photo « profils »
 * (ni l'une ni l'autre n'accepte la clé anon). Le joueur est identifié par son lien
 * perso (en-tête x-player-token), vérifié par player_whoami() : même règle que la
 * base, aucun hachage recopié ici. Un admin peut agir sur n'importe quel prénom.
 *
 * Corps JSON (tout est facultatif sauf ce qu'on veut changer) :
 *   name   : prénom visé (admin seulement ; sinon c'est celui du lien)
 *   bio    : texte (≤ 140 caractères) ou null pour l'effacer
 *   club   : clé de club, '' pour « aucun », null pour « non renseigné »,
 *            'autre' pour un club hors liste, dont le nom va dans club_autre (≤ 40)
 *   poste  : un des POSTES, ou null
 *   photo  : JPEG en base64 (déjà réduit par le navigateur), ou null pour la retirer
 *   reset  : true pour effacer tout le profil
 * Un champ absent n'est pas modifié.
 *
 * Ne jamais relayer tel quel le statut d'une API tierce dans new Response (cf. CLAUDE.md).
 */
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const ANON = Deno.env.get('SUPABASE_ANON_KEY')!
const SERVICE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
const BUCKET = 'profils'
const POSTES = ['Gardien', 'Défenseur', 'Milieu', 'Attaquant', 'Partout']
const MAX_PHOTO = 300_000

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

/* Nom de fichier : prénom sans accents + horodatage. Un nouveau nom à chaque photo,
   donc aucun cache à invalider ; l'ancienne est supprimée. */
function fileFor(name: string): string {
  const slug = name.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
    .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'joueur'
  return `${slug}-${Date.now()}.jpg`
}

function cleanText(v: unknown, max: number): string | null | Error {
  if (v === null || v === undefined) return null
  if (typeof v !== 'string') return new Error('Texte invalide')
  const t = v.replace(/[\x00-\x1f\x7f​-‏‪-‮⁦-⁩]/g, ' ').replace(/\s+/g, ' ').trim()
  if ([...t].length > max) return new Error(`${max} caractères maximum`)
  return t || null
}

async function removePhoto(path: string | null | undefined) {
  if (!path) return
  await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}`, {
    method: 'DELETE',
    headers: { ...svc, 'Content-Type': 'application/json' },
    body: JSON.stringify({ prefixes: [path] }),
  }).catch(() => {})
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: { ...cors, 'Access-Control-Max-Age': '86400' } })
  if (req.method !== 'POST') return reply(405, 'POST seulement')

  const token = (req.headers.get('x-player-token') || '').trim()
  if (!token) return reply(403, 'Réservé aux joueurs avec leur lien perso.')
  let me: { name: string; admin: boolean } | null
  try {
    me = await whoami(token)
  } catch (e) {
    console.error(e)
    return reply(502, 'Vérification du lien impossible, réessaie dans un instant.')
  }
  if (!me) return reply(403, 'Réservé aux joueurs avec leur lien perso.')

  let body: Record<string, unknown>
  try {
    body = await req.json()
    if (!body || typeof body !== 'object') throw 0
  } catch {
    return reply(400, 'JSON invalide')
  }

  let name = me.name
  if (body.name !== undefined && body.name !== me.name) {
    if (!me.admin) return reply(403, 'Tu ne peux modifier que ton propre profil.')
    if (typeof body.name !== 'string' || !/^[\p{L}][\p{L} '.-]{0,29}$/u.test(body.name)) return reply(400, 'Prénom invalide')
    name = body.name
  }

  const enc = encodeURIComponent(name)
  const cur = await fetch(`${SUPABASE_URL}/rest/v1/site_profiles?name=eq.${enc}&select=*`, { headers: svc })
  if (!cur.ok) return reply(502, 'Lecture du profil impossible')
  const old = ((await cur.json()) as Record<string, unknown>[])[0] || null

  if (body.reset === true) {
    await removePhoto(old?.photo as string)
    const d = await fetch(`${SUPABASE_URL}/rest/v1/site_profiles?name=eq.${enc}`, { method: 'DELETE', headers: svc })
    if (!d.ok) return reply(502, 'Suppression impossible')
    console.log(`Profil effacé : ${name} par ${me.name}`)
    return reply(200, { name, bio: null, club: null, club_autre: null, poste: null, photo: null })
  }

  const row: Record<string, unknown> = {
    name,
    bio: old?.bio ?? null,
    club: old?.club ?? null,
    club_autre: old?.club_autre ?? null,
    poste: old?.poste ?? null,
    photo: old?.photo ?? null,
    updated_at: new Date().toISOString(),
    updated_by: me.name,
  }

  if ('bio' in body) {
    const b = cleanText(body.bio, 140)
    if (b instanceof Error) return reply(400, b.message)
    row.bio = b
  }
  if ('club' in body) {
    const c = body.club
    if (c !== null && (typeof c !== 'string' || !/^([a-z0-9]{2,8})?$/.test(c))) return reply(400, 'Club invalide')
    row.club = c
    row.club_autre = null
    if (c === 'autre') {
      const a = cleanText(body.club_autre, 40)
      if (a instanceof Error) return reply(400, 'Nom du club : ' + a.message)
      if (!a) return reply(400, 'Indique le nom de ton club')
      row.club_autre = a
    }
  }
  if ('poste' in body) {
    const p = body.poste === '' ? null : body.poste
    if (p !== null && (typeof p !== 'string' || !POSTES.includes(p))) return reply(400, 'Poste invalide')
    row.poste = p
  }

  let newPhoto: string | null = null
  if ('photo' in body) {
    if (body.photo === null) {
      row.photo = null
    } else {
      if (typeof body.photo !== 'string' || body.photo.length > MAX_PHOTO * 1.4) return reply(400, 'Photo trop lourde')
      let bytes: Uint8Array
      try {
        bytes = Uint8Array.from(atob(body.photo.replace(/^data:image\/jpeg;base64,/, '')), (ch) => ch.charCodeAt(0))
      } catch {
        return reply(400, 'Photo illisible')
      }
      if (bytes.length < 500 || bytes.length > MAX_PHOTO || bytes[0] !== 0xff || bytes[1] !== 0xd8 || bytes[2] !== 0xff) {
        return reply(400, 'Photo invalide (JPEG attendu)')
      }
      newPhoto = fileFor(name)
      const up = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${newPhoto}`, {
        method: 'POST',
        headers: { ...svc, 'Content-Type': 'image/jpeg', 'cache-control': '31536000', 'x-upsert': 'false' },
        body: bytes,
      })
      if (!up.ok) {
        console.error('upload', up.status, await up.text())
        return reply(502, 'Envoi de la photo impossible')
      }
      row.photo = newPhoto
    }
  }

  const w = await fetch(`${SUPABASE_URL}/rest/v1/site_profiles`, {
    method: 'POST',
    headers: { ...svc, 'Content-Type': 'application/json', Prefer: 'resolution=merge-duplicates,return=representation' },
    body: JSON.stringify(row),
  })
  if (!w.ok) {
    console.error('upsert', w.status, await w.text())
    await removePhoto(newPhoto)
    return reply(502, 'Enregistrement impossible')
  }
  if (old?.photo && old.photo !== row.photo) await removePhoto(old.photo as string)
  console.log(`Profil enregistré : ${name} par ${me.name}`)
  return reply(200, ((await w.json()) as unknown[])[0])
})
