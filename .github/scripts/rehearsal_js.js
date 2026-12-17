/* Volet JavaScript de la répétition du dimanche (rehearsal.py).
 *
 *   node rehearsal_js.js index.html "21 décembre 2026"
 *
 * Extrait d'index.html les fonctions concernées et les exécute telles quelles :
 *  - stats : _computeStats(null) doit reproduire PLAYER_STATS et PAIR_STATS à l'identique
 *    (garde-fou de CLAUDE.md : sinon deux onglets se contredisent) ;
 *  - horloges : formulaire de score et vote du lundi qui vient, à 22h30 Paris et jusqu'au
 *    lendemain 22h30, sous le fuseau du processus (rehearsal.py le lance sous plusieurs TZ).
 * Écrit un JSON sur la sortie standard.
 */
'use strict';
const fs = require('fs');
const src = fs.readFileSync(process.argv[2], 'utf8');
const day = process.argv[3];

/* Extrait « <début> … » jusqu'à l'accolade ou au crochet fermant correspondant,
   en sautant les chaînes et les commentaires. */
function grab(start) {
  const i = src.indexOf(start);
  if (i === -1) throw new Error('introuvable dans index.html : ' + start);
  let j = i + start.length - 1;
  while (j < src.length && src[j] !== '{' && src[j] !== '[') j++;
  let depth = 0;
  for (let k = j; k < src.length; k++) {
    const c = src[k];
    if (c === '"' || c === "'" || c === '`') {
      for (k++; k < src.length && src[k] !== c; k++) if (src[k] === '\\') k++;
      continue;
    }
    if (c === '/' && src[k + 1] === '*') { k = src.indexOf('*/', k + 2) + 1; continue; }
    if (c === '/' && src[k + 1] === '/') { k = src.indexOf('\n', k); continue; }
    if (c === '{' || c === '[') depth++;
    else if (c === '}' || c === ']') { if (--depth === 0) return src.slice(i, k + 1); }
  }
  throw new Error('fin introuvable : ' + start);
}

const out = { stats: null, clocks: null };

// ── Stats ──
try {
  const code = [
    grab('var SESSIONS = ['), grab('var INSCRIPTION_SLOTS = ['),
    grab('var PLAYER_STATS = {'), grab('var PAIR_STATS = ['),
    grab('var _MN = ['), grab('var _STATS_PLACEHOLDERS='),
    grab('function _seasonOfDate('), grab('function _matchLog('), grab('function _computeStats('),
    'return {c:_computeStats(null), P:PLAYER_STATS, Q:PAIR_STATS};',
  ].join(';\n');
  const { c, P, Q } = new Function(code)();
  const diffs = [];
  const names = new Set([...Object.keys(c.players), ...Object.keys(P)]);
  for (const n of names) {
    const a = c.players[n], b = P[n];
    if (!a || !b || a.played !== b.played || a.wins !== b.wins)
      diffs.push(`${n} : recalculé ${a ? a.played + '/' + a.wins : '—'}, PLAYER_STATS ${b ? b.played + '/' + b.wins : '—'}`);
  }
  const key = (p) => p.p1 + '|' + p.p2;
  const qa = new Map(c.pairs.map((p) => [key(p), p])), qb = new Map(Q.map((p) => [key(p), p]));
  for (const k of new Set([...qa.keys(), ...qb.keys()])) {
    const a = qa.get(k), b = qb.get(k);
    if (!a || !b || a.together !== b.together || a.wins !== b.wins)
      diffs.push(`duo ${k} : recalculé ${a ? a.together + '/' + a.wins : '—'}, PAIR_STATS ${b ? b.together + '/' + b.wins : '—'}`);
  }
  out.stats = { players: Object.keys(P).length, pairs: Q.length, diffs: diffs.slice(0, 10), ndiffs: diffs.length };
} catch (e) {
  out.stats = { error: String(e.message || e) };
}

// ── Horloges du lundi qui vient ──
try {
  const code = [
    grab('var _BARE_MONTHS='), grab('function _bareSessionDay('),
    grab('function _matchDateParis('), grab('function mvpDeadline('),
    'return {open:_matchDateParis(D), close:mvpDeadline(D), slotRefused:mvpDeadline("Lundi "+D)===null};',
  ].join(';\n');
  const r = new Function('D', code)(day);
  out.clocks = {
    tz: process.env.TZ || '',
    open: isNaN(r.open) ? null : r.open.toISOString(),
    close: r.close && !isNaN(r.close) ? r.close.toISOString() : null,
    slotRefused: r.slotRefused,
  };
} catch (e) {
  out.clocks = { error: String(e.message || e) };
}

console.log(JSON.stringify(out));
