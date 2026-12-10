import { expect } from '@playwright/test';
import path from 'node:path';

export const SITE = 'file://' + path.resolve('index.html');

/* Ouvre le site sans jamais toucher la vraie base : tout ce qui n'est pas le dépôt local
   est coupé, sauf Google Fonts — les mesures de largeur n'ont de sens qu'avec les vraies
   polices (la police de repli est plus large). Renvoie la liste des erreurs JS. */
export async function openSite(page) {
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.route('**/*', route => {
    const u = new URL(route.request().url());
    if (u.protocol === 'file:' || /(^|\.)fonts\.(googleapis|gstatic)\.com$/.test(u.hostname)) return route.continue();
    return route.abort();
  });
  await page.goto(SITE);
  await expect(page.locator('.nav-row button[data-id="stats"]')).toBeVisible();
  return errors;
}

/* Fige l'horloge à une heure murale de Paris (« 2026-12-08T00:10 »), quel que soit le
   fuseau du navigateur. */
export function parisInstant(local) {
  const guess = new Date(local + 'Z');
  const asParis = new Date(guess.toLocaleString('en-US', { timeZone: 'Europe/Paris' }));
  const asUtc = new Date(guess.toLocaleString('en-US', { timeZone: 'UTC' }));
  return new Date(guess.getTime() - (asParis - asUtc));
}
