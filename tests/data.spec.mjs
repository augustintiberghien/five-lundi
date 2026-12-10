// Données figées d'index.html : ce qu'un commit « Auto : » ou une retouche à la main
// pourrait casser sans que rien ne plante à l'écran.
import { test, expect } from '@playwright/test';
import { openSite } from './helpers.mjs';

test.beforeEach(async ({ page }) => { await openSite(page); });

test('_computeStats(null) reproduit PLAYER_STATS et PAIR_STATS à l\'identique', async ({ page }) => {
  // Le garde-fou de CLAUDE.md : sans lui, l'onglet Stats et les tables figées divergent.
  const r = await page.evaluate(() => {
    const c = _computeStats(null);
    const diffs = [];
    const names = new Set([...Object.keys(c.players), ...Object.keys(PLAYER_STATS)]);
    for (const n of names) {
      const a = c.players[n], f = PLAYER_STATS[n];
      if (!a || !f || a.played !== f.played || a.wins !== f.wins) diffs.push(['joueur', n, a, f]);
    }
    const key = x => [x.p1, x.p2].sort().join(' + ');
    const mc = new Map(c.pairs.map(x => [key(x), x])), mf = new Map(PAIR_STATS.map(x => [key(x), x]));
    for (const k of new Set([...mc.keys(), ...mf.keys()])) {
      const a = mc.get(k), f = mf.get(k);
      if (!a || !f || a.together !== f.together || a.wins !== f.wins) diffs.push(['paire', k, a, f]);
    }
    return { diffs, players: names.size, pairs: PAIR_STATS.length, uniquePairs: mf.size };
  });
  expect(r.diffs).toEqual([]);
  expect(r.uniquePairs, 'une paire apparaît deux fois dans PAIR_STATS').toBe(r.pairs);
  expect(r.players).toBeGreaterThan(0);
});

test('SESSIONS est cohérent : ids, une seule session current, 5 contre 5, vainqueur = score', async ({ page }) => {
  const problems = await page.evaluate(() => {
    const out = [];
    const ids = SESSIONS.map(s => s.id);
    if (new Set(ids).size !== ids.length) out.push('ids en double');
    const nums = ids.map(i => parseInt(i.slice(1), 10));
    nums.forEach((n, i) => { if (i && n >= nums[i - 1]) out.push(`ordre : ${ids[i]} après ${ids[i - 1]} (le plus récent doit être en tête)`); });
    const cur = SESSIONS.filter(s => s.current);
    if (cur.length !== 1) out.push(`${cur.length} sessions current (il en faut exactement une)`);
    else if (cur[0] !== SESSIONS[0]) out.push(`current sur ${cur[0].id} au lieu de ${SESSIONS[0].id}`);
    for (const s of SESSIONS) {
      if (!_matchDayFromLabel(s.date)) out.push(`${s.id} : date illisible « ${s.date} »`);
      const names = s.players.map(p => p.name);
      if (names.length !== 10) out.push(`${s.id} : ${names.length} joueurs`);
      if (new Set(names).size !== names.length) out.push(`${s.id} : joueur en double`);
      const a = s.players.filter(p => p.teamA).length;
      if (a !== 5) out.push(`${s.id} : ${a} joueurs en Blanche`);
      if (!s.scoreWinner) continue;
      const m = /^(\d+)\s*[–-]\s*(\d+)/.exec(s.score || '');
      if (!m) { out.push(`${s.id} : score illisible « ${s.score} »`); continue; }
      const w = +m[1] > +m[2] ? 'A' : +m[1] < +m[2] ? 'B' : null;
      if (w !== s.scoreWinner) out.push(`${s.id} : score ${s.score} mais scoreWinner ${s.scoreWinner}`);
    }
    return out;
  });
  expect(problems).toEqual([]);
});

test('ARTICLES et FOCUS pointent vers des sessions existantes, avec un publishedAt lisible', async ({ page }) => {
  const problems = await page.evaluate(() => {
    const ids = new Set(SESSIONS.map(s => s.id)), out = [];
    for (const [id, a] of Object.entries(ARTICLES)) {
      if (!ids.has(id)) out.push(`article ${id} sans session`);
      if (a.publishedAt && isNaN(Date.parse(a.publishedAt))) out.push(`article ${id} : publishedAt illisible`);
      if (!a.headline || !Array.isArray(a.body) || !a.body.length) out.push(`article ${id} : titre ou corps manquant`);
    }
    for (const f of FOCUS) {
      if (!ids.has(f.session)) out.push(`focus ${f.id} : session ${f.session} inconnue`);
      if (f.publishedAt && isNaN(Date.parse(f.publishedAt))) out.push(`focus ${f.id} : publishedAt illisible`);
    }
    return out;
  });
  expect(problems).toEqual([]);
});

test('créneaux ouverts : date lisible malgré les décorations, au plus un par jour', async ({ page }) => {
  const problems = await page.evaluate(() => {
    const out = [], seen = new Set();
    for (const sl of INSCRIPTION_SLOTS.filter(s => s.open)) {
      const d = _matchDayFromLabel(sl.label);
      if (!d) { out.push(`${sl.id} : date illisible « ${sl.label} »`); continue; }
      const k = d.toDateString();
      if (seen.has(k)) out.push(`deux créneaux ouverts le ${k}`);
      seen.add(k);
    }
    return out;
  });
  expect(problems).toEqual([]);
});
