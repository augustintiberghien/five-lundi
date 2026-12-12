// Lecture d'index.html : ce que la base ne voit pas (sessions verrouillées, scores,
// articles publiés, créneaux ouverts). Expressions régulières sur le texte du
// fichier, sans l'exécuter. Testé sur le vrai index.html (cf. CLAUDE.md).

const MONTHS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
  "septembre", "octobre", "novembre", "décembre"];

// '7 décembre 2026' → '2026-12-07'
export function isoDate(fr: string): string | null {
  const m = /(\d{1,2})(?:ᵉʳ|er)?\s+([a-zéû]+)\s+(\d{4})/i.exec(fr || "");
  if (!m) return null;
  const mi = MONTHS.indexOf(m[2].toLowerCase());
  if (mi < 0) return null;
  return `${m[3]}-${String(mi + 1).padStart(2, "0")}-${m[1].padStart(2, "0")}`;
}

function block(html: string, start: string, end: string): string {
  const i = html.indexOf(start);
  if (i < 0) return "";
  const j = html.indexOf(end, i);
  return html.slice(i, j < 0 ? undefined : j);
}

function str(chunk: string, key: string): string | null {
  const m = new RegExp(key + `\\s*:\\s*(?:'((?:[^'\\\\]|\\\\.)*)'|"((?:[^"\\\\]|\\\\.)*)")`).exec(chunk);
  if (!m) return null;
  return (m[1] ?? m[2]).replace(/\\(.)/g, "$1");
}

export type Session = { id: string; date: string; scored: boolean; players: string[] };
export type Article = { id: string; publishedAt: string | null; headline: string | null };
export type Slot = { id: string; label: string; open: boolean; tournament: boolean };

export function parseIndex(html: string) {
  const sessions: Session[] = [];
  for (const line of block(html, "var SESSIONS = [", "\n];").split("\n")) {
    const id = /\{id:'(s\d+)'/.exec(line)?.[1];
    const date = isoDate(str(line, "date") ?? "");
    if (!id || !date) continue;
    const players: string[] = [];
    for (const m of line.matchAll(/name:(?:"([^"]+)"|'([^']+)')/g)) players.push(m[1] ?? m[2]);
    sessions.push({ id, date, scored: /scoreWinner:'[AB]'/.test(line), players });
  }

  const articles: Article[] = [];
  const art = block(html, "var ARTICLES = {", "\n};");
  const parts = art.split(/\n {2}'(s\d+)': \{/);
  for (let i = 1; i < parts.length; i += 2) {
    articles.push({ id: parts[i], publishedAt: str(parts[i + 1], "publishedAt"), headline: str(parts[i + 1], "headline") });
  }

  const slots: Slot[] = [];
  for (const line of block(html, "var INSCRIPTION_SLOTS = [", "\n];").split("\n")) {
    const id = /id:'(ins_[a-z0-9_]+)'/.exec(line)?.[1];
    if (!id) continue;
    slots.push({ id, label: str(line, "label") ?? "", open: /open:\s*true/.test(line), tournament: /tournament\s*:/.test(line) });
  }
  return { sessions, articles, slots };
}
