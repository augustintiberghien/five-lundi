#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Après un score : recalcule les compos déjà publiées des créneaux à venir.

Un score fait bouger les notes ajustées, mais `syncSharedTeams` et le lock reprennent la
ligne `slot_sessions` telle quelle tant que les dix titulaires sont les mêmes : sans ce
script, une compo publiée avant le match précédent resterait calculée sur les anciennes
notes (21 décembre 2026 : publiée le 12, avant le match du 14, écart de 8 sur les critères).

Pour chaque créneau `open:true` hors tournoi dont le jour est **après** aujourd'hui (Paris),
lance `republish_compo.py <slot> --if-changed` : couleurs réancrées sur la compo annoncée,
refus si `together` n'est pas tenu, rien d'écrit si la répartition ne change pas. Le jour du
match est laissé tel quel : la compo annoncée la veille ne bouge plus.

Ne fait jamais échouer le workflow : le score est déjà poussé, une republication ratée se
rattrape à la main avec `republish_compo.py`.

    python3 .github/scripts/republish_open_slots.py            # publie
    python3 .github/scripts/republish_open_slots.py --dry-run  # montre seulement
"""
import re, subprocess, sys
from datetime import date, datetime
from zoneinfo import ZoneInfo

MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
          'septembre', 'octobre', 'novembre', 'décembre']


def match_day(label):
    """Même lecture que `_matchDayFromLabel` : jour + mois + année, décorations tolérées."""
    m = re.search(r"(\d{1,2})\D{0,3}\s+(%s)\s+(\d{4})" % '|'.join(MONTHS), label, re.I)
    if not m:
        return None
    return date(int(m.group(3)), MONTHS.index(m.group(2).lower()) + 1, int(m.group(1)))


def main():
    dry = '--dry-run' in sys.argv[1:]
    html = open('index.html', encoding='utf-8').read()
    start = html.index('var INSCRIPTION_SLOTS = [')
    block = html[start:html.index('\n];', start)]
    today = datetime.now(ZoneInfo('Europe/Paris')).date()

    for line in block.split('\n'):
        m = re.match(r"\s*\{ id:'([^']+)', label:'([^']*)'", line)
        if not m or not re.search(r"open:\s*true", line) or 'tournament:' in line:
            continue
        slot, label = m.groups()
        day = match_day(label)
        if day is None or day <= today:
            print('— %s (%s) : jour du match ou passé, compo laissée telle quelle.' % (slot, label))
            continue
        print('\n=== %s (%s) ===' % (slot, label), flush=True)
        cmd = ['python3', '-B', 'republish_compo.py', slot, '--if-changed']
        if dry:
            cmd.append('--dry-run')
        out = subprocess.run(cmd, capture_output=True, text=True)
        print(out.stdout.rstrip())
        if out.returncode != 0:
            if 'titulaires effectifs' in out.stdout:
                continue  # moins de dix : rien n'est publié, c'est normal
            print('⚠️ republication de %s non faite (code %d) %s'
                  % (slot, out.returncode, out.stderr.strip()[:300]))


if __name__ == '__main__':
    main()
