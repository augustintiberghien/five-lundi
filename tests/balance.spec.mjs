// Équilibrage des équipes (_genBalancedTeams) : plusieurs navigateurs et le lock de 21h30
// le rejouent chacun de leur côté, ils ne tombent d'accord que s'il est déterministe.
import { test, expect } from '@playwright/test';
import { openSite } from './helpers.mjs';

test.beforeEach(async ({ page }) => { await openSite(page); });

test('5 contre 5, tous les joueurs placés, même résultat à chaque appel', async ({ page }) => {
  const r = await page.evaluate(() => {
    const roster = SESSIONS[0].players.map(p => p.name);
    const a = _genBalancedTeams(roster.slice(), null), b = _genBalancedTeams(roster.slice(), null);
    return { roster, a, same: JSON.stringify(a) === JSON.stringify(b) };
  });
  expect(r.a.teamA).toHaveLength(5);
  expect(r.a.teamB).toHaveLength(5);
  expect([...r.a.teamA, ...r.a.teamB].sort()).toEqual(r.roster.slice().sort());
  expect(r.same).toBe(true);
});

test('la contrainte together garde le groupe dans la même équipe', async ({ page }) => {
  const r = await page.evaluate(() => {
    const roster = SESSIONS[0].players.map(p => p.name);
    const base = _genBalancedTeams(roster.slice(), null);
    const group = [base.teamA[0], base.teamB[0]];           // séparés sans contrainte
    const res = _genBalancedTeams(roster.slice(), [group]);
    const side = n => res.teamA.includes(n) ? 'A' : 'B';
    return { group, sides: group.map(side) };
  });
  expect(r.sides[0], `${r.group.join(' et ')} doivent jouer ensemble`).toBe(r.sides[1]);
});

test('la couleur ne dépend pas de l\'ordre d\'inscription', async ({ page }) => {
  // Avant le 7 septembre 2026, le premier inscrit était en Blanche à chaque fois.
  const share = await page.evaluate(() => {
    const pool = Object.keys(PLAYER_STATS).filter(n => n !== 'Invité');
    let seed = 42; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    let white = 0, runs = 60;
    for (let i = 0; i < runs; i++) {
      const p = pool.slice().sort(() => rnd() - 0.5).slice(0, 10);
      if (_genBalancedTeams(p, null).teamA.includes(p[0])) white++;
    }
    return white / runs;
  });
  expect(share).toBeGreaterThan(0.2);
  expect(share).toBeLessThan(0.8);
});
