"""Répétition générale du dimanche : toute la chaîne du lundi soir, à blanc.

Lancé par rehearsal.yml (dimanche soir, et à la demande). N'écrit RIEN : ni dans
index.html, ni dans Supabase, ni sur GitHub — les scripts qui écrivent tournent sur
une copie jetable. Produit rehearsal.md (affiché dans le résumé du run et repris dans
l'issue d'alerte) et sort en erreur si un maillon est cassé.

Trois niveaux :
  ❌ cassé    — le lundi soir échouerait : le run échoue, une issue est ouverte.
  ⚠️ attention — rien n'est cassé, mais c'est à regarder (il manque un joueur…).
  ✅ ok

Ce qui est vérifié, et pourquoi (chaque ligne vient d'un incident réel, cf. CLAUDE.md) :
  1. index.html : syntaxe, dates découpées sur les espaces, noms en double.
  2. Site en ligne = main (déploiement Pages bloqué).
  3. Supabase répond (lecture anon).
  4. Edge Functions : préflights CORS (« Erreur réseau » du 27 juillet), submit-score
     répond, jeton GITHUB_PAT valide (expiré de mai à juillet sans que personne le voie),
     clé VAPID servie.
  5. Jeton de déploiement Supabase valide et fonctions toutes déployées.
  6. Lock du lundi qui vient, simulé à 21h35 (lock_session.py en mode répétition) :
     compo publiée à jour, algo rejoué dans node, effectif complet.
  7. Score à blanc : set_score.py refuse d'écraser un score existant ; update_stats.py
     ne change rien ; _computeStats(null) ≡ PLAYER_STATS / PAIR_STATS.
  8. Horloges du formulaire de score et du vote, sous quatre fuseaux.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SCRIPTS = os.path.join(ROOT, '.github', 'scripts')
PARIS = ZoneInfo('Europe/Paris')
PAGES_URL = 'https://augustintiberghien.github.io/five-lundi/index.html'
PROJECT_REF = 'fewbqcbzlmanmidvrxhs'
MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
          'septembre', 'octobre', 'novembre', 'décembre']

results = []  # (niveau, maillon, détail)


def ok(name, detail=''):
    results.append(('ok', name, detail))


def warn(name, detail):
    results.append(('warn', name, detail))


def fail(name, detail):
    results.append(('fail', name, detail))


def http(url, method='GET', headers=None, body=None, timeout=30):
    """Renvoie (statut, en-têtes, corps texte) ; ne lève pas sur un statut HTTP."""
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers=headers or {})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, {k.lower(): v for k, v in r.headers.items()}, r.read().decode('utf-8', 'replace')
    except urllib.error.HTTPError as e:
        return e.code, {k.lower(): v for k, v in e.headers.items()}, e.read().decode('utf-8', 'replace')


def run(cmd, cwd=None, env=None, timeout=300):
    e = dict(os.environ)
    e.update(env or {})
    return subprocess.run(cmd, cwd=cwd, env=e, capture_output=True, text=True, timeout=timeout)


def guarded(name):
    """Une vérification qui plante est notée cassée, sans interrompre les suivantes."""
    def deco(f):
        def wrapper(*a, **kw):
            try:
                return f(*a, **kw)
            except Exception as e:  # noqa: BLE001
                fail(name, f'la vérification elle-même a planté : {type(e).__name__}: {e}')
        return wrapper
    return deco


with open(os.path.join(ROOT, 'index.html'), encoding='utf-8') as f:
    HTML = f.read()
SB_URL = re.search(r"var SB_URL\s*=\s*'([^']+)'", HTML).group(1)
SB_KEY = re.search(r"var SB_KEY\s*=\s*'([^']+)'", HTML).group(1)
ANON = {'apikey': SB_KEY, 'Authorization': 'Bearer ' + SB_KEY}

now = datetime.now(PARIS)
if os.environ.get('REHEARSAL_DATE'):
    target = datetime.fromisoformat(os.environ['REHEARSAL_DATE']).replace(tzinfo=PARIS)
else:
    target = now + timedelta(days=(0 - now.weekday()) % 7)  # lundi qui vient (aujourd'hui si lundi)
DAY = f'{target.day} {MONTHS[target.month - 1]} {target.year}'


# ── 1. index.html ──
@guarded('index.html')
def check_index():
    r = run(['node', os.path.join(ROOT, 'scripts', 'check_index.js'), os.path.join(ROOT, 'index.html')])
    if r.returncode == 0:
        ok('index.html', 'syntaxe JS, aucune date découpée sur les espaces, aucun nom global en double')
    else:
        fail('index.html', (r.stderr or r.stdout).strip())


# ── 2. Site en ligne ──
@guarded('Site en ligne')
def check_pages():
    local = hashlib.sha256(HTML.encode('utf-8')).hexdigest()
    for attempt in range(4):
        st, _, body = http(f'{PAGES_URL}?t={int(time.time())}', headers={'Cache-Control': 'no-cache'})
        if st == 200 and hashlib.sha256(body.encode('utf-8')).hexdigest() == local:
            ok('Site en ligne', 'GitHub Pages sert exactement le index.html de main')
            return
        if attempt < 3:
            time.sleep(int(os.environ.get('REHEARSAL_PAGES_WAIT', '120')))  # un déploiement en cours prend 1 à 11 min
    if st != 200:
        fail('Site en ligne', f'GitHub Pages répond {st}')
    else:
        fail('Site en ligne', 'GitHub Pages sert une autre version que main depuis plus de 6 min : '
             'déploiement Pages bloqué ? (onglet Actions, « pages build and deployment »)')


# ── 3. Supabase ──
@guarded('Supabase')
def check_supabase():
    st, _, body = http(f'{SB_URL}/rest/v1/slot_sessions?select=slot_id&limit=1', headers=ANON)
    if st == 200:
        ok('Supabase', 'base joignable en lecture')
    else:
        fail('Supabase', f'lecture anon de slot_sessions : HTTP {st} {body[:200]}')


# ── 4. Edge Functions ──
PREFLIGHTS = {
    # fonction : (méthode, en-têtes que le site envoie réellement)
    'submit-score': ('POST', ['authorization', 'content-type', 'x-player-token']),
    'trigger-lock': ('POST', ['apikey', 'authorization', 'content-type']),
    'profile-save': ('POST', ['apikey', 'authorization', 'content-type', 'x-player-token']),
    'push-send': ('GET', ['apikey', 'authorization']),
}


@guarded('Préflights CORS')
def check_preflights():
    bad = []
    for fn, (method, needed) in PREFLIGHTS.items():
        st, h, _ = http(f'{SB_URL}/functions/v1/{fn}', method='OPTIONS', headers={
            'Origin': 'https://augustintiberghien.github.io',
            'Access-Control-Request-Method': method,
            'Access-Control-Request-Headers': ','.join(needed),
        })
        allowed = [x.strip().lower() for x in h.get('access-control-allow-headers', '').split(',')]
        missing = [x for x in needed if x not in allowed]
        if st >= 400 or missing:
            bad.append(f'{fn} (HTTP {st}' + (f', manque {", ".join(missing)}' if missing else '') + ')')
    if bad:
        fail('Préflights CORS', 'le navigateur bloquerait l\'appel (« Erreur réseau ») : ' + '; '.join(bad))
    else:
        ok('Préflights CORS', ', '.join(PREFLIGHTS))


@guarded('Saisie du score')
def check_submit_score():
    # Corps vide : rejeté avant toute vérification de jeton et tout appel à GitHub.
    st, _, body = http(f'{SB_URL}/functions/v1/submit-score', method='POST',
                       headers={**ANON, 'Content-Type': 'application/json'}, body={})
    if st == 400 and 'Champs manquants' in body:
        ok('Saisie du score', 'submit-score répond')
    else:
        fail('Saisie du score', f'submit-score : HTTP {st} {body[:200]}')


@guarded('Jeton GitHub (GITHUB_PAT)')
def check_pat():
    st, _, body = http(f'{SB_URL}/functions/v1/trigger-lock', method='POST',
                       headers={**ANON, 'Content-Type': 'application/json'}, body={'check': 'pat'})
    try:
        r = json.loads(body)
    except ValueError:
        r = None
    if r and r.get('pat') == 'ok':
        ok('Jeton GitHub (GITHUB_PAT)', 'valide : la saisie du score et le lock déclenché par le site peuvent partir')
    elif r and r.get('pat') == 'ko':
        gs = r.get('github_status')
        why = {401: 'expiré ou révoqué', 403: 'permission Actions manquante', 404: 'pas d\'accès au dépôt'}.get(gs, '')
        fail('Jeton GitHub (GITHUB_PAT)', f'GitHub répond {gs} {why} — le régénérer (fine-grained, dépôt '
             'five-lundi, Actions : Read and write) et le redéposer dans les secrets Supabase '
             '(Edge Functions → Secrets). Sans lui, ni score depuis le site ni lock déclenché par le site.')
    else:
        fail('Jeton GitHub (GITHUB_PAT)', f'sonde de trigger-lock illisible (HTTP {st} {body[:160]}) — '
             'trigger-lock est-il déployé avec la sonde {"check":"pat"} ?')


@guarded('Notifications push')
def check_vapid():
    st, _, body = http(f'{SB_URL}/functions/v1/push-send?vapid=1', headers=ANON)
    if st == 200 and len(body.strip()) > 20:
        ok('Notifications push', 'push-send sert la clé publique VAPID')
    else:
        fail('Notifications push', f'push-send?vapid=1 : HTTP {st} {body[:160]}')


# ── 5. Déploiement des fonctions ──
@guarded('Déploiement des fonctions')
def check_deploy():
    token = os.environ.get('SUPABASE_ACCESS_TOKEN')
    if not token:
        warn('Déploiement des fonctions', 'SUPABASE_ACCESS_TOKEN absent de l\'environnement : non vérifié')
        return
    st, _, body = http(f'https://api.supabase.com/v1/projects/{PROJECT_REF}/functions',
                       headers={'Authorization': 'Bearer ' + token})
    if st != 200:
        fail('Déploiement des fonctions', f'API Supabase : HTTP {st} — SUPABASE_ACCESS_TOKEN (secret GitHub) '
             'expiré ? Sans lui, deploy-functions.yml échoue.')
        return
    deployed = {f.get('slug') for f in json.loads(body)}
    local = {d for d in os.listdir(os.path.join(ROOT, 'supabase', 'functions'))
             if os.path.isfile(os.path.join(ROOT, 'supabase', 'functions', d, 'index.ts'))}
    missing = sorted(local - deployed)
    if missing:
        fail('Déploiement des fonctions', 'pas déployées : ' + ', '.join(missing) + ' — relancer deploy-functions.yml')
    else:
        ok('Déploiement des fonctions', f'{len(local)} fonctions en ligne, jeton de déploiement valide')


# ── 6. Lock du lundi qui vient ──
@guarded('Lock du lundi')
def check_lock(work):
    rep = os.path.join(work, 'lock.json')
    r = run(['python3', os.path.join(SCRIPTS, 'lock_session.py')], cwd=work, env={
        'TRIGGER': 'rehearsal', 'LOCK_NOW': target.strftime('%Y-%m-%dT21:35'),
        'LOCK_DRY_RUN': '1', 'LOCK_REPORT': rep,
    })
    log = (r.stdout + r.stderr).strip()
    if r.returncode != 0 or not os.path.exists(rep):
        fail('Lock du lundi', f'lock_session.py a échoué (code {r.returncode}) :\n' + log[-1500:])
        return
    with open(rep, encoding='utf-8') as f:
        L = json.load(f)
    st = L.get('status')
    if st == 'no_slot':
        warn('Lock du lundi', f'aucun créneau ouvert le {DAY} : pas de match prévu ?')
        return
    if st == 'tournament':
        warn('Lock du lundi', f'{L["slot"]} est un tournoi : promotion manuelle, le lock ne le gère pas')
        return
    if st == 'already_locked':
        ok('Lock du lundi', f'session du {DAY} déjà figée')
        return
    if st == 'incomplete':
        n = len(L.get('effective', []))
        warn('Lock du lundi', f'{L["slot"]} : {n} disponibles sur 10, il manque {10 - n} joueur(s) '
             f'({L.get("registered", 0)} inscrits, absents : {", ".join(L.get("absents") or []) or "—"})')
        return
    if L.get('stale'):
        what = 'périmée (ne correspond plus aux dix titulaires effectifs)' if L.get('published') else 'absente'
        fail('Lock du lundi', f'{L["slot"]} : compo publiée {what}. À 21h30 le lock régénérerait tout. '
             f'Voir `python3 republish_compo.py {L["slot"]} --dry-run`, puis republier avant lundi 21h30.')
        return
    detail = (f'{L["slot"]} → {L["session"]} figée à 21h35 : blanc {", ".join(L["white"])} · '
              f'bleu {", ".join(L["blue"])} · {L["note_a"]} – {L["note_b"]}'
              + (f' · banc {", ".join(L["bench"])}' if L.get('bench') else ''))
    if L.get('regen_same_as_published') is False:
        detail += ('. Algo rejoué dans node sans erreur ; il ne retrouve pas la même répartition '
                   '(la forme a bougé depuis la publication) — normal, le lock reprend la compo annoncée')
    else:
        detail += '. Algo rejoué dans node sans erreur'
    ok('Lock du lundi', detail)
    if L.get('colors_realigned'):
        warn('Couleurs', 'le lock a dû réaligner les couleurs sur la compo annoncée')


# ── 7. Score à blanc et stats ──
@guarded('Score à blanc')
def check_score(work):
    m = re.search(r"\{id:'(s\d+)',date:'[^']*',score:'(\d+) – (\d+) \(([AB])\)'", HTML)
    if not m:
        warn('Score à blanc', 'aucune session avec score trouvée')
        return
    sid, a, b, w = m.groups()
    before = open(os.path.join(work, 'index.html'), 'rb').read()
    r1 = run(['python3', os.path.join(SCRIPTS, 'set_score.py')], cwd=work,
             env={'SESSION_ID': sid, 'SCORE_A': a, 'SCORE_B': b, 'WINNER': w})
    r2 = run(['python3', os.path.join(SCRIPTS, 'update_stats.py')], cwd=work)
    after = open(os.path.join(work, 'index.html'), 'rb').read()
    if r1.returncode or r2.returncode:
        fail('Score à blanc', 'set_score.py / update_stats.py en erreur :\n' + (r1.stdout + r1.stderr + r2.stdout + r2.stderr)[-1200:])
    elif before != after:
        fail('Score à blanc', f'rejouer le score déjà enregistré de {sid} a modifié index.html : '
             'set_score.py écrase un score, ou PLAYER_STATS / PAIR_STATS ne correspondent plus à SESSIONS')
    else:
        ok('Score à blanc', f'{sid} {a}-{b} rejoué : refusé comme prévu, stats recalculées à l\'identique')


@guarded('Stats et horloges')
def check_js():
    zones = ['Europe/Paris', 'UTC', 'America/New_York', 'Asia/Tokyo']
    expect_open = target.replace(hour=22, minute=30, second=0, microsecond=0)
    expect_close = expect_open + timedelta(days=1)
    want = (expect_open.astimezone(ZoneInfo('UTC')).strftime('%Y-%m-%dT%H:%M:%S.000Z'),
            expect_close.astimezone(ZoneInfo('UTC')).strftime('%Y-%m-%dT%H:%M:%S.000Z'))
    stats, wrong = None, []
    for tz in zones:
        r = run(['node', os.path.join(SCRIPTS, 'rehearsal_js.js'), os.path.join(ROOT, 'index.html'), DAY], env={'TZ': tz})
        if r.returncode:
            fail('Stats et horloges', f'rehearsal_js.js ({tz}) : {r.stderr[-600:]}')
            return
        o = json.loads(r.stdout)
        stats = stats or o['stats']
        c = o['clocks']
        if c.get('error'):
            wrong.append(f'{tz} : {c["error"]}')
        elif (c['open'], c['close']) != want or not c['slotRefused']:
            wrong.append(f'{tz} : score/vote {c["open"]} → {c["close"]} (attendu {want[0]} → {want[1]})')
    if stats.get('error'):
        fail('Stats', 'extraction impossible : ' + stats['error'])
    elif stats['ndiffs']:
        fail('Stats', f'_computeStats(null) ≠ PLAYER_STATS / PAIR_STATS ({stats["ndiffs"]} écarts) : '
             + '; '.join(stats['diffs']))
    else:
        ok('Stats', f'_computeStats(null) ≡ PLAYER_STATS / PAIR_STATS ({stats["players"]} joueurs, {stats["pairs"]} duos)')
    if wrong:
        fail('Horloges', 'formulaire de score / vote mal calés : ' + '; '.join(wrong))
    else:
        ok('Horloges', f'score et vote du {DAY} : 22h30 → lendemain 22h30 Paris, sous {len(zones)} fuseaux')


def main():
    print(f'Répétition du {now:%d/%m/%Y %H:%M} (Paris) pour le lundi {DAY}')
    work = tempfile.mkdtemp(prefix='rehearsal-')
    shutil.copy(os.path.join(ROOT, 'index.html'), os.path.join(work, 'index.html'))
    try:
        check_index()
        check_supabase()
        check_preflights()
        check_submit_score()
        check_pat()
        check_vapid()
        check_deploy()
        check_lock(work)
        check_score(work)
        check_js()
        check_pages()   # en dernier : peut attendre un déploiement en cours
    finally:
        shutil.rmtree(work, ignore_errors=True)

    icon = {'ok': '✅', 'warn': '⚠️', 'fail': '❌'}
    nfail = sum(1 for r in results if r[0] == 'fail')
    nwarn = sum(1 for r in results if r[0] == 'warn')
    head = (f'## ❌ Répétition du lundi {DAY} : {nfail} maillon(s) cassé(s)' if nfail else
            f'## ✅ Répétition du lundi {DAY} : tout est prêt' + (f' ({nwarn} point(s) à regarder)' if nwarn else ''))
    lines = [head, '', f'Lancée le {now:%d/%m/%Y à %H:%M} (Paris). Rien n\'a été écrit.', '',
             '| | Maillon | Détail |', '|---|---|---|']
    order = {'fail': 0, 'warn': 1, 'ok': 2}
    for lvl, name, detail in sorted(results, key=lambda r: order[r[0]]):
        d = detail.replace('|', '\\|').replace('\n', '<br>')
        lines.append(f'| {icon[lvl]} | {name} | {d} |')
    md = '\n'.join(lines) + '\n'
    print(md)
    with open(os.environ.get('REHEARSAL_OUT', 'rehearsal.md'), 'w', encoding='utf-8') as f:
        f.write(md)
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as f:
            f.write(md)
    sys.exit(1 if nfail else 0)


if __name__ == '__main__':
    main()
