// Dates et horloges : le piège le plus récurrent du site (libellés décorés lus au
// split(' '), règles qui retombent à faux à minuit, heure du visiteur au lieu de Paris).
import { test, expect } from '@playwright/test';
import { openSite, parisInstant } from './helpers.mjs';

test('_matchDayFromLabel lit les libellés décorés', async ({ page }) => {
  await openSite(page);
  const got = await page.evaluate(() => [
    'Lundi 31 août 2026 · Reprise 🔥',
    'Lundi 22 juin 2026 (21h30)',
    'Lundi 1ᵉʳ juin 2026',
    '7 décembre 2026',
    'pas une date',
  ].map(l => { const d = _matchDayFromLabel(l); return d && [d.getFullYear(), d.getMonth() + 1, d.getDate()]; }));
  expect(got).toEqual([[2026, 8, 31], [2026, 6, 22], [2026, 6, 1], [2026, 12, 7], null]);
});

// La soirée déborde sur le lendemain : vote et atterrissage ne doivent pas tomber à minuit.
const MATCH = { id: 'sTEST', date: '7 décembre 2026' };   // un lundi, sans article
const CASES = [
  // [heure de Paris, vote ouvert ?, on reste sur le match ?]
  ['2026-12-07T21:00', false, true],
  ['2026-12-07T22:31', true,  true],
  ['2026-12-08T00:10', true,  true],   // le piège de minuit (4 et 8 septembre 2026)
  ['2026-12-08T22:29', true,  true],
  ['2026-12-08T22:31', false, false],  // deadline du vote passée : soirée finie
  ['2026-12-09T09:00', false, false],
];

for (const tz of ['Europe/Paris', 'UTC', 'America/New_York', 'Asia/Tokyo']) {
  test.describe(`fuseau du visiteur : ${tz}`, () => {
    test.use({ timezoneId: tz });

    test('vote et atterrissage tiennent jusqu\'à 22h30 le lendemain', async ({ page }) => {
      await openSite(page);
      for (const [when, vote, landing] of CASES) {
        await page.clock.setFixedTime(parisInstant(when));
        const r = await page.evaluate(s => ({ vote: mvpIsOpen(s), landing: _sessionStillLanding(s) }), MATCH);
        expect(r, `${when} (heure de Paris)`).toEqual({ vote, landing });
      }
    });

    test('compte à rebours : le lundi matin, le match est ce soir 21h30, même sur un libellé décoré', async ({ page }) => {
      await openSite(page);
      await page.evaluate(() => INSCRIPTION_SLOTS.push({ id: 'ins_test', label: 'Lundi 4 janvier 2100 · Reprise 🔥', open: true }));
      for (const [when, expected] of [
        ['2100-01-04T09:00', [2100, 1, 4, 21, 30]],
        ['2100-01-04T21:29', [2100, 1, 4, 21, 30]],
        ['2100-01-04T23:50', [2100, 1, 4, 21, 30]],   // « Ce soir ! » jusqu'à minuit
      ]) {
        await page.clock.setFixedTime(parisInstant(when));
        const d = await page.evaluate(() => { const t = getNextMatchDate(); return [t.getFullYear(), t.getMonth() + 1, t.getDate(), t.getHours(), t.getMinutes()]; });
        expect(d, `${when} (heure de Paris)`).toEqual(expected);
      }
    });
  });
}
