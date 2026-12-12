// push-send : vide la file push_outbox (cf. supabase/migrations/20261213_push.sql).
//
//   POST  → envoie tout ce qui est dû. Appelée par la base (trigger + pg_cron, via
//           pg_net). Sans danger si quelqu'un d'autre l'appelle : elle n'envoie que
//           ce que la file contient déjà, revérifié au moment de l'envoi.
//   GET ?vapid → la clé publique VAPID, pour l'abonnement du site.
//
// Secrets : VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT (posés par le
// workflow push-setup.yml, jamais vus en clair). SUPABASE_URL et
// SUPABASE_SERVICE_ROLE_KEY sont fournis par Supabase.
//
// ⚠️ Ne jamais relayer tel quel un statut d'API tierce dans new Response (204…).

import { sendPush } from "./webpush.ts";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, prefer, x-player-token",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

const env = (k: string) => Deno.env.get(k) ?? "";

async function rpc(fn: string, args: unknown) {
  const key = env("SUPABASE_SERVICE_ROLE_KEY");
  const r = await fetch(`${env("SUPABASE_URL")}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  if (!r.ok) throw new Error(`${fn} ${r.status} ${await r.text()}`);
  const t = await r.text();
  return t ? JSON.parse(t) : null;
}

type Row = {
  outbox_id: number; endpoint: string; p256dh: string; auth: string;
  title: string; body: string; url: string; tag: string; urgency: string; ttl: number;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  const publicKey = env("VAPID_PUBLIC_KEY");
  const privateKey = env("VAPID_PRIVATE_KEY");
  if (req.method === "GET") return json({ publicKey: publicKey || null });
  if (!publicKey || !privateKey) return json({ error: "VAPID non configuré" }, 503);

  try {
    let sent = 0, total = 0;
    for (let round = 0; round < 5; round++) {
      const rows = (await rpc("push_claim", { p_limit: 100 })) as Row[];
      if (!rows?.length) break;
      const results = await Promise.all(rows.map(async (r) => {
        const status = await sendPush(r, { title: r.title, body: r.body, url: r.url, tag: r.tag }, {
          publicKey, privateKey,
          subject: env("VAPID_SUBJECT") || "https://augustintiberghien.github.io/five-lundi/",
          ttl: r.ttl, urgency: r.urgency,
        });
        return { outbox_id: r.outbox_id, endpoint: r.endpoint, status };
      }));
      await rpc("push_report", { p_results: results });
      total += results.length;
      sent += results.filter((x) => x.status >= 200 && x.status < 300).length;
    }
    console.log(`push-send : ${sent}/${total} envois acceptés`);
    return json({ ok: true, sent, total });
  } catch (e) {
    console.error("push-send", e);
    return json({ error: String(e) }, 500);
  }
});
