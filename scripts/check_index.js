#!/usr/bin/env node
/* Contrôles statiques d'index.html, sans dépendance.
 *
 *   node scripts/check_index.js [chemin/vers/index.html]
 *
 * Lancé par le hook pre-push, par la CI des pull requests (check.yml) et par la
 * répétition du dimanche (rehearsal.yml). Sort en erreur au premier problème trouvé
 * (après les avoir tous listés).
 *
 * 1. Syntaxe JS de chaque bloc <script>.
 * 2. Aucune date lue par découpage sur les espaces. Le piège est tombé quatre fois
 *    (isPresenceVisible, _dateKey, getNextMatchDate, _monthKey) : les libellés de
 *    créneau portent des décorations (« · Reprise 🔥 », « (21h30) », « 1ᵉʳ »). On passe par
 *    _matchDayFromLabel (libellé quelconque) ou _bareSessionDay (date nue de SESSIONS).
 *    Un découpage qui ne lit pas une date se marque d'un commentaire sur la même ligne :
 *      .split(' ')  /*split-ok: noms d'équipe, pas une date*\/
 * 3. Pas deux déclarations du même nom au niveau global : la seconde gagne en silence
 *    (_currentSeason / _seasonNow, docs/LEARNINGS.md § 2).
 */
'use strict';
const fs = require('fs');
const path = process.argv[2] || 'index.html';
if (!fs.existsSync(path)) { console.log(`${path} absent — rien à vérifier`); process.exit(0); }
const html = fs.readFileSync(path, 'utf8');
const errors = [];

// ── Blocs <script> (sans attribut src) ──
const blocks = [];
const re = /<script(\s[^>]*)?>([\s\S]*?)<\/script>/g;
let m;
while ((m = re.exec(html))) {
  if (m[1] && /\bsrc\s*=/.test(m[1])) continue;
  const startLine = html.slice(0, m.index).split('\n').length;
  blocks.push({ code: m[2], startLine });
}

// 1. Syntaxe
blocks.forEach((b, i) => {
  try { new Function(b.code); }
  catch (e) { errors.push(`Syntaxe JS, bloc <script> n°${i + 1} (ligne ${b.startLine}) : ${e.message}`); }
});

// 2. Découpage de chaîne sur les espaces
const SPLIT = /\.split\(\s*(?:'\s'|" "|\/\\s\+?\/g?|\/ \+\/g?)\s*\)/g;
const lines = html.split('\n');
let inBlockComment = false;
lines.forEach((line, i) => {
  // Suivi grossier des commentaires /* … */ qui s'étendent sur plusieurs lignes.
  const startsInComment = inBlockComment;
  const opens = line.lastIndexOf('/*'), closes = line.lastIndexOf('*/');
  if (opens > closes) inBlockComment = true;
  else if (closes > opens) inBlockComment = false;

  let s;
  SPLIT.lastIndex = 0;
  while ((s = SPLIT.exec(line))) {
    const before = line.slice(0, s.index);
    const firstClose = line.indexOf('*/');
    const inComment =
      (startsInComment && (firstClose === -1 || firstClose > s.index)) ||
      before.lastIndexOf('/*') > before.lastIndexOf('*/') ||
      /(^|[\s;{}])\/\//.test(before);
    if (inComment) continue;
    if (/split-ok/.test(line.slice(s.index, s.index + 200))) continue;
    const ctx = line.slice(Math.max(0, s.index - 70), s.index + s[0].length).trim();
    errors.push(
      `Ligne ${i + 1} : découpage sur les espaces « …${ctx} ». ` +
      `Une date se lit avec _matchDayFromLabel() (ou _bareSessionDay() pour une date nue de SESSIONS). ` +
      `Si ce n'est pas une date, ajouter /*split-ok: raison*/ juste après.`
    );
  }
});

// 3. Doublons au niveau global (déclarations en colonne 0)
const seen = new Map();
lines.forEach((line, i) => {
  const f = /^(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\(/.exec(line);
  const v = /^(?:var|let|const)\s+([A-Za-z_$][\w$]*)\s*[=;]/.exec(line);
  const name = f ? f[1] : v ? v[1] : null;
  if (!name) return;
  const kind = f ? 'function' : 'var';
  const prev = seen.get(name);
  if (prev && (prev.kind === 'function' || kind === 'function')) {
    errors.push(`Ligne ${i + 1} : « ${name} » est déjà déclaré ligne ${prev.line} (${prev.kind}). La seconde déclaration écrase la première en silence.`);
  } else if (!prev) {
    seen.set(name, { kind, line: i + 1 });
  }
});

if (errors.length) {
  console.error(`❌ ${path} : ${errors.length} problème(s)`);
  errors.forEach((e) => console.error('  • ' + e));
  process.exit(1);
}
console.log(`✅ ${path} : syntaxe des ${blocks.length} blocs <script>, aucune date découpée sur les espaces, aucun nom global déclaré deux fois.`);
