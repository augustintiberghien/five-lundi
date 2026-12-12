// push-watch : lit index.html sur GitHub (branche main) et passe à la base ce qu'elle
// ne voit pas : sessions verrouillées et scores, articles publiés, créneaux ouverts.
// La base décide quoi notifier et retient ce qu'elle a déjà vu (push_watch, cf.
// supabase/migrations/20261215_push_phase3.sql). Appelée par pg_cron toutes les
// 5 minutes ; l'appeler en plus ne fait rien de nouveau.
// Aucun import réseau : un CDN en panne ne bloque pas deploy-functions.yml.

import { parseIndex } from "./parse.ts";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, prefer, x-player-token",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...CORS, "Content-Type": "application/json" } });
const env = (k: string) => Deno.env.get(k) ?? "";
/* Le site publié, pas la branche : une notif ne doit pas arriver avant que la page la montre
   (le déploiement Pages prend de 1 à 11 min après le commit du lock ou de l'article).
   Le paramètre contourne le cache du CDN de Pages. */
const SRC = "https://augustintiberghien.github.io/five-lundi/index.html";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const r = await fetch(SRC + "?t=" + Date.now(), { headers: { "Cache-Control": "no-cache" } });
    if (!r.ok) return json({ error: `index.html ${r.status}` }, 502);
    const data = parseIndex(await r.text());
    if (!data.sessions.length) return json({ error: "SESSIONS illisible" }, 502);
    const key = env("SUPABASE_SERVICE_ROLE_KEY");
    const res = await fetch(`${env("SUPABASE_URL")}/rest/v1/rpc/push_watch`, {
      method: "POST",
      headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify({ p_data: data }),
    });
    const out = await res.text();
    if (!res.ok) return json({ error: out }, 502);
    return json({ ok: true, sessions: data.sessions.length, articles: data.articles.length, slots: data.slots.length, result: JSON.parse(out) });
  } catch (e) {
    console.error("push-watch", e);
    return json({ error: String(e) }, 500);
  }
});
