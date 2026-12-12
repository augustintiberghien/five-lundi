// Vérifie que chaque bloc <script> d'index.html se compile (équivalent du « type check » :
// le site n'a ni build ni TypeScript). Sort en code 1 à la première erreur.
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const re = /<script(\s[^>]*)?>([\s\S]*?)<\/script>/g;
let m, n = 0, bad = 0;
while ((m = re.exec(html))) {
  const attrs = m[1] || '';
  if (/\bsrc=/.test(attrs) || /type="(application\/ld\+json|text\/template)"/.test(attrs)) continue;
  n++;
  const line = html.slice(0, m.index).split('\n').length;
  try {
    new vm.Script(m[2], { filename: `index.html (bloc <script> ligne ${line})` });
  } catch (e) {
    bad++;
    console.error(`❌ ${e.message}\n   bloc <script> commençant ligne ${line}`);
  }
}
if (!n) { console.error('❌ Aucun bloc <script> trouvé dans index.html'); process.exit(1); }
if (bad) process.exit(1);
console.log(`✅ ${n} blocs <script> compilent sans erreur`);
