// Parcours de bout en bout : la page s'ouvre, chaque onglet s'affiche sans erreur JS et
// sans défilement horizontal sur téléphone.
import { test, expect } from '@playwright/test';
import { openSite } from './helpers.mjs';

const TABS = [
  ['ins', '#view-inscriptions'],
  ['stats', '#view-stats'],
  ['joueurs', '#view-joueurs'],
  ['presse', '#view-presse'],
];

const noHorizontalScroll = page => page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);

for (const width of [320, 390]) {
  test.describe(`téléphone ${width} px`, () => {
    test.use({ viewport: { width, height: 800 } });

    test('terrain : compo, en-tête et rubrique À la une, sans erreur ni débordement', async ({ page }) => {
      const errors = await openSite(page);
      await expect(page.locator('#view-pitch')).toBeVisible();
      await expect(page.locator('#une')).not.toBeEmpty();
      expect(await noHorizontalScroll(page)).toBeLessThanOrEqual(0);
      expect(errors).toEqual([]);
    });

    for (const [id, view] of TABS) {
      test(`onglet ${id} : s'affiche sans erreur ni débordement`, async ({ page }) => {
        const errors = await openSite(page);
        await page.locator(`.nav-row button[data-id="${id}"]`).click();
        await expect(page.locator(view)).toBeVisible();
        await expect(page.locator(view)).not.toBeEmpty();
        await expect(page.locator('#view-pitch')).toBeHidden();
        expect(await noHorizontalScroll(page)).toBeLessThanOrEqual(0);
        expect(errors).toEqual([]);
      });
    }

    test('récap 25-26 : s\'affiche sans erreur ni débordement', async ({ page }) => {
      const errors = await openSite(page);
      await page.evaluate(() => showRecap());
      await expect(page.locator('#view-recap')).toBeVisible();
      expect(await noHorizontalScroll(page)).toBeLessThanOrEqual(0);
      expect(errors).toEqual([]);
    });
  });
}

test('chaque article se met en page sans erreur', async ({ page }) => {
  const errors = await openSite(page);
  const r = await page.evaluate(() => Object.keys(ARTICLES).map(id => {
    const s = SESSIONS.find(x => x.id === id);
    try {
      renderArticle(s);
      const paper = document.querySelector('#article-section .jr-paper');
      return [id, paper && paper.textContent.length > 200 ? 'ok' : 'article vide'];
    } catch (e) { return [id, 'ERREUR ' + e.message]; }
  }).filter(([, v]) => v !== 'ok'));
  expect(r).toEqual([]);
  expect(errors).toEqual([]);
});
