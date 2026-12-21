-- Notifications push : « le lundi est annulé » (21 décembre 2026).
-- À appliquer APRÈS 20261215_push_phase3.sql. Relançable sans risque.
--
--   annule : cancel_slot.py (workflow « Cancel slot ») appelle push_cancel_slot(slot,
--            raison) AVANT de supprimer les inscriptions : chaque inscrit abonné reçoit
--            « ❌ Le five du lundi 28 décembre est annulé ». Une fois par créneau et par
--            joueur (ref = ''). Heures calmes respectées (_push_when), sauf le jour du match.
--   Réservé au service_role : la clé anon ne peut pas faire partir d'annulation.

CREATE OR REPLACE FUNCTION push_cancel_slot(p_slot TEXT, p_reason TEXT DEFAULT NULL) RETURNS INT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n INT; lbl TEXT := _slot_label(p_slot);
BEGIN
  IF p_slot IS NULL OR _slot_date(p_slot) < _paris_now()::date THEN RETURN 0; END IF;
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT DISTINCT 'annule', p_slot, r.player_name, '',
         '❌ Le five du ' || lbl || ' est annulé',
         'Le créneau où tu étais inscrit n''a pas lieu'
         || coalesce(' : ' || nullif(btrim(p_reason), ''), '')
         || '. Ton inscription est retirée, rien à faire de ton côté.',
         './', 'high', _push_when(interval '0', p_slot)
  FROM registrations r
  WHERE r.slot_id = p_slot
    AND EXISTS (SELECT 1 FROM push_subscriptions ps WHERE ps.name = r.player_name)
  ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;
REVOKE ALL ON FUNCTION push_cancel_slot(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION push_cancel_slot(TEXT, TEXT) TO service_role;
