"""Le lock de 21h30 rejoue l'algo d'équilibrage en découpant index.html entre des repères
fixes, puis en l'exécutant dans node (generate_compo dans lock_session.py). Un helper posé
hors de ces tranches, ou un repère renommé, fait planter le lock un lundi soir.

Ce test exécute la vraie fonction generate_compo, extraite du script sans le lancer
(le script, lui, lit Supabase et écrit dans index.html), sur le roster de la dernière session.
"""
import ast
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_function(script, name):
    tree = ast.parse((ROOT / script).read_text(encoding='utf-8'))
    fn = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == name)
    ns = {'json': json, 'sys': sys}
    exec(compile(ast.Module(body=[fn], type_ignores=[]), script, 'exec'), ns)
    return ns[name]


html = (ROOT / 'index.html').read_text(encoding='utf-8')
first = re.search(r"var SESSIONS = \[\{id:'(s\d+)'.*?players:\[(.*?)\]\}", html)
roster = re.findall(r'name:"([^"]+)"', first.group(2))
assert len(roster) == 10, f'roster de {first.group(1)} illisible : {roster}'

generate_compo = load_function('.github/scripts/lock_session.py', 'generate_compo')
errors = []
for label, together in [('sans contrainte', []), ('avec together', [[roster[0], roster[5]]])]:
    try:
        data = generate_compo(html, roster, together)
    except SystemExit:
        errors.append(f'{label} : generate_compo est sorti en erreur (voir message ci-dessus)')
        continue
    players = data['players']
    names = sorted(p['name'] for p in players)
    white = [p['name'] for p in players if p['teamA']]
    if names != sorted(roster):
        errors.append(f'{label} : joueurs {names}')
    if len(white) != 5:
        errors.append(f'{label} : {len(white)} joueurs en Blanche')
    for group in together:
        if len({p['teamA'] for p in players if p['name'] in group}) != 1:
            errors.append(f'{label} : {group} séparés')

if errors:
    print('❌ Extraction du lock :\n  ' + '\n  '.join(errors))
    sys.exit(1)
print(f'✅ Le lock rejoue l\'algo dans node sur le roster de {first.group(1)} (avec et sans together)')
