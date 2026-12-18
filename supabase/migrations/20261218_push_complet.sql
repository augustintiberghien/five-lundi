-- Notifications push : « tout le monde a confirmé » (18 décembre 2026).
-- À appliquer APRÈS 20261215_push_phase3.sql. Relançable sans risque.
--
--   complet : les dix titulaires d'un créneau à venir ont tous coché ✅ (presences.status
--             = 'playing') → chacun des dix reçoit « tout le monde a confirmé », avec sa
--             couleur. Une fois par créneau et par joueur (dédoublonnage ref = '') : un
--             remplaçant qui entre plus tard et complète à nouveau la feuille le reçoit,
--             les autres non. Le banc ne reçoit rien.
--   Qui coche le dixième ✅ n'est pas prévenu (il vient de le voir sur la feuille).
--   Envoi différé de 2 minutes et revérifié : un ✅ retiré entre-temps n'envoie rien.
--   Rien après le lock de 21h30 (_slot_upcoming).

CREATE OR REPLACE FUNCTION _slot_all_confirmed(p_slot TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT coalesce((
    SELECT cardinality(string_to_array(ss.roster_key, ',')) = 10
       AND NOT EXISTS (
         SELECT 1 FROM unnest(string_to_array(ss.roster_key, ',')) x
         WHERE NOT EXISTS (SELECT 1 FROM presences p
                           WHERE p.session_id = p_slot AND p.name = x AND p.status = 'playing'))
    FROM slot_sessions ss WHERE ss.slot_id = p_slot), false)
$$;

CREATE OR REPLACE FUNCTION _push_check_complete(p_slot TEXT, p_author TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE s slot_sessions; lbl TEXT;
BEGIN
  IF p_slot IS NULL OR NOT _slot_upcoming(p_slot) OR NOT _slot_all_confirmed(p_slot) THEN RETURN; END IF;
  SELECT * INTO s FROM slot_sessions WHERE slot_id = p_slot;
  lbl := _slot_label(p_slot);
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after, status, detail)
  SELECT 'complet', p_slot, x, '',
         '✅ Tout le monde a confirmé',
         'Les dix sont là ' || lbl || ', 21h30 à l''Urban'
         || coalesce(CASE _team_of(s.players, x) WHEN true THEN ' : tu joues dans le cinq blanc ⚪'
                                                  WHEN false THEN ' : tu joues dans le cinq bleu 🔵' END, '')
         || '.',
         './#' || p_slot, 'normal', _push_when(interval '2 minutes', p_slot),
         CASE WHEN x = p_author THEN 'stale' ELSE 'pending' END,
         CASE WHEN x = p_author THEN 'auteur du dernier ✅' END
  FROM unnest(string_to_array(s.roster_key, ',')) x
  WHERE EXISTS (SELECT 1 FROM push_subscriptions ps WHERE ps.name = x)
  ON CONFLICT DO NOTHING;   -- une fois par créneau et par joueur
END $$;

-- Un ✅ qui arrive (ou un ❓/❌ qui devient ✅).
CREATE OR REPLACE FUNCTION _push_on_confirm() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM 'playing' THEN RETURN NULL; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'playing' THEN RETURN NULL; END IF;
  PERFORM _push_check_complete(NEW.session_id, NEW.name);
  RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS push_confirm_presence ON presences;
CREATE TRIGGER push_confirm_presence AFTER INSERT OR UPDATE ON presences
  FOR EACH ROW EXECUTE FUNCTION _push_on_confirm();

-- Les dix changent (un remplaçant déjà ✅ entre à la place d'un absent) : la feuille
-- peut se compléter sans nouveau ✅.
CREATE OR REPLACE FUNCTION _push_on_roster_complete() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.roster_key IS NOT DISTINCT FROM OLD.roster_key THEN RETURN NULL; END IF;
  PERFORM _push_check_complete(NEW.slot_id, NULL);
  RETURN NULL;
END $$;
DROP TRIGGER IF EXISTS push_complete_roster ON slot_sessions;
CREATE TRIGGER push_complete_roster AFTER INSERT OR UPDATE ON slot_sessions
  FOR EACH ROW EXECUTE FUNCTION _push_on_roster_complete();

REVOKE ALL ON FUNCTION _push_check_complete(TEXT, TEXT), _push_on_confirm(), _push_on_roster_complete()
  FROM PUBLIC, anon, authenticated;

-- ── Revérification à l'envoi (phase 3 + complet) ────────────────────────────
CREATE OR REPLACE FUNCTION _push_still_valid(r push_outbox) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT CASE r.kind
    WHEN 'sub_in'   THEN _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                         AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
    WHEN 'to_bench' THEN NOT _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                         AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
    WHEN 'relance'  THEN _roster_has(r.slot_id, r.name) AND _slot_upcoming(r.slot_id)
                         AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = r.slot_id AND p.name = r.name)
    -- La compo doit toujours exister : un créneau annulé (cancel_slot.py) ne « manque » de personne.
    WHEN 'manque'   THEN _slot_upcoming(r.slot_id) AND _slot_available_count(r.slot_id) < 10
                         AND EXISTS (SELECT 1 FROM slot_sessions ss WHERE ss.slot_id = r.slot_id)
                         AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = r.slot_id
                                         AND p.name = r.name AND p.status = 'absent')
    WHEN 'compo'    THEN _slot_upcoming(r.slot_id) AND _slot_available(r.slot_id, r.name)
                         AND (r.ref = 'in') = _roster_has(r.slot_id, r.name)
    WHEN 'echauffe' THEN _slot_upcoming(r.slot_id) AND _roster_has(r.slot_id, r.name)
                         AND _slot_available(r.slot_id, r.name)
    WHEN 'vote_rappel' THEN (SELECT count(*) FROM votes WHERE session_id = r.slot_id) < 10
                         AND NOT EXISTS (SELECT 1 FROM votes w WHERE w.session_id = r.slot_id AND w.voter = r.name)
                         AND _paris_now()::time < time '22:30'
    WHEN 'vote'     THEN (SELECT count(*) FROM votes WHERE session_id = r.slot_id) < 10
                         AND NOT EXISTS (SELECT 1 FROM votes w WHERE w.session_id = r.slot_id AND w.voter = r.name)
    WHEN 'recompo'  THEN _slot_upcoming(r.slot_id) AND _roster_has(r.slot_id, r.name)
                         AND r.ref = (SELECT _compo_sig(ss.players) FROM slot_sessions ss WHERE ss.slot_id = r.slot_id)
    WHEN 'complet'  THEN _slot_upcoming(r.slot_id) AND _roster_has(r.slot_id, r.name)
                         AND _slot_all_confirmed(r.slot_id)
    ELSE true END
$$;
