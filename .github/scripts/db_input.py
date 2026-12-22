"""Ce qui vient de Supabase est écrit par n'importe qui (la clé anon est dans index.html).

Rien de ce qui est lu là-bas ne doit être recopié tel quel dans index.html : les prénoms
passent par `safe_name`, la compo publiée par `safe_compo`. Même règle de prénom que
`_dbName` dans index.html.
"""
import math

SLOTS_A = [(50, 8), (12, 24), (88, 24), (35, 38), (65, 38)]
SLOTS_B = [(50, 92), (12, 76), (88, 76), (35, 62), (65, 62)]

_FORBIDDEN = set('<>"\'`\\&')


def safe_name(n):
    return (isinstance(n, str) and 0 < len(n) <= 24 and n == n.strip()
            and n.isprintable() and not _FORBIDDEN & set(n))


def safe_note(v):
    ok = isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)
    return v if ok else None


def safe_compo(players):
    """Compo publiée nettoyée, ou [] si elle est inexploitable (le lock la régénère).

    Exige dix prénoms valides et distincts, cinq par équipe. Les positions ne sont jamais
    recopiées : chacun reçoit un emplacement connu de son côté, le sien s'il est valide.
    """
    if not isinstance(players, list) or len(players) != 10:
        return []
    if not all(isinstance(p, dict) and safe_name(p.get('name'))
               and isinstance(p.get('teamA'), bool) for p in players):
        return []
    if len({p['name'] for p in players}) != 10 or sum(p['teamA'] for p in players) != 5:
        return []
    out = [{'name': p['name'], 'teamA': p['teamA']} for p in players]
    for side, slots in ((True, SLOTS_A), (False, SLOTS_B)):
        free, pending = list(slots), []
        for raw, p in zip(players, out):
            if p['teamA'] != side:
                continue
            mine = next((s for s in free if s == (raw.get('x'), raw.get('y'))), None)
            if mine:
                free.remove(mine)
                p['x'], p['y'] = mine
            else:
                pending.append(p)
        for p, (x, y) in zip(pending, free):
            p['x'], p['y'] = x, y
    return out
