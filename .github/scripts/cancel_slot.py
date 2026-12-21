"""
Annule un créneau d'inscription : supprime les inscriptions/présences/compo
partagée côté Supabase, et retire le créneau de INSCRIPTION_SLOTS.

Appelé par le GitHub Action cancel-slot.yml.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

SLOT_ID = os.environ['SLOT_ID']
REASON = os.environ.get('REASON', '').strip()

with open('index.html', encoding='utf-8') as f:
    content = f.read()

SB_URL = re.search(r"var SB_URL\s*=\s*'([^']+)'", content).group(1)
SB_KEY = re.search(r"var SB_KEY\s*=\s*'([^']+)'", content).group(1)
# Depuis les liens perso (décembre 2026), la base refuse à la clé anon de supprimer
# l'inscription ou la présence d'un joueur dont le prénom est protégé. La clé
# service_role (secret GitHub SUPABASE_SERVICE_ROLE_KEY) passe outre ; sans elle,
# le script marche tant qu'aucun inscrit du créneau n'a activé son lien.
SERVICE_KEY = os.environ.get('SB_SERVICE_KEY', '').strip()
KEY = SERVICE_KEY or SB_KEY
# Les nouvelles clés Supabase (sb_secret_…, sb_publishable_…) ne sont pas des JWT : elles vont
# dans l'en-tête apikey seul. Les clés historiques (JWT) vont aussi dans Authorization.
HEADERS = {'apikey': KEY} if KEY.startswith('sb_') else {'apikey': KEY, 'Authorization': 'Bearer ' + KEY}


def sb_delete(path):
    req = urllib.request.Request(
        SB_URL + path,
        headers={**HEADERS, 'Prefer': 'return=representation'},
        method='DELETE',
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read() or b'[]')
    except urllib.error.HTTPError as e:
        body = e.read().decode('utf-8', 'replace')
        if 'nom_protege' in body and not SERVICE_KEY:
            sys.exit("Refusé : un inscrit a un prénom protégé (lien perso). Ajouter le secret "
                     "GitHub SUPABASE_SERVICE_ROLE_KEY (Supabase → Project Settings → API) et relancer.")
        raise


sid_q = urllib.parse.quote(SLOT_ID)

# La compo d'abord : tant qu'elle existe, chaque inscription supprimée ferait croire
# aux notifications push qu'il « manque un joueur » (trigger push_drop_registration).
deleted_compo = sb_delete(f'/rest/v1/slot_sessions?slot_id=eq.{sid_q}')
print(f"Compo partagée supprimée : {len(deleted_compo)}")

# Prévenir les inscrits AVANT de supprimer leurs inscriptions (push_cancel_slot les lit).
# Réservé à la clé service : sans elle, ou si la migration 20261221_push_annule.sql n'est
# pas appliquée, l'annulation continue sans notification.
if SERVICE_KEY:
    try:
        req = urllib.request.Request(
            SB_URL + '/rest/v1/rpc/push_cancel_slot',
            data=json.dumps({'p_slot': SLOT_ID, 'p_reason': REASON or None}).encode(),
            headers={**HEADERS, 'Content-Type': 'application/json'}, method='POST')
        with urllib.request.urlopen(req, timeout=30) as r:
            print(f"Notifications d'annulation : {json.loads(r.read() or b'0')}")
    except urllib.error.HTTPError as e:
        print(f"⚠️ Notifications d'annulation non envoyées ({e.code}) : {e.read().decode('utf-8', 'replace')[:200]}")
else:
    print("⚠️ Pas de clé service : annulation sans notification.")

deleted_regs = sb_delete(f'/rest/v1/registrations?slot_id=eq.{sid_q}')
names = ', '.join(r['player_name'] for r in deleted_regs)
print(f"Inscriptions supprimées : {len(deleted_regs)}" + (f" ({names})" if names else ""))

deleted_pres = sb_delete(f'/rest/v1/presences?session_id=eq.{sid_q}')
print(f"Présences supprimées : {len(deleted_pres)}")

# ── Retirer le créneau de INSCRIPTION_SLOTS ──
pattern = re.compile(r"\n\s*\{\s*id:'" + re.escape(SLOT_ID) + r"'.*?\},")
m = pattern.search(content)
if not m:
    print(f"⚠️ Créneau {SLOT_ID} introuvable dans INSCRIPTION_SLOTS — rien à retirer côté HTML")
    sys.exit(0)

content = content[:m.start()] + content[m.end():]

with open('index.html', 'w', encoding='utf-8') as f:
    f.write(content)

print(f"✅ Créneau {SLOT_ID} annulé et retiré du site")
