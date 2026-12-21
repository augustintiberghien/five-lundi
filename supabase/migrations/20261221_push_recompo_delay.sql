-- 21 décembre 2026 : le message « La compo a changé » (recompo) part 10 min après la
-- republication au lieu de 2. Deux retouches de suite (republish_compo.py) faisaient
-- recevoir deux messages aux titulaires ; `_push_still_valid` ne garde que la dernière
-- compo (ref = _compo_sig), donc toutes les retouches d'une fenêtre de 10 min n'en font
-- qu'un. Le jour du match, l'envoi est ramené à 21h28 au plus tard (rien ne part après
-- 21h30). Le reste est identique à 20261215_push_phase3.sql.
CREATE OR REPLACE FUNCTION _push_on_recompo() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE sig TEXT := _compo_sig(NEW.players); lbl TEXT := _slot_label(NEW.slot_id);
        d INTERVAL := interval '10 minutes';
BEGIN
  IF NEW.roster_key IS DISTINCT FROM OLD.roster_key OR sig = _compo_sig(OLD.players)
     OR NOT _slot_upcoming(NEW.slot_id) THEN RETURN NEW; END IF;
  -- Le jour du match, rien ne part sur la compo après 21h30 : une retouche de 21h25 doit
  -- partir à 21h28 au plus tard, pas être perdue.
  IF _slot_date(NEW.slot_id) = _paris_now()::date THEN
    d := least(d, greatest(interval '0', (_slot_date(NEW.slot_id) + time '21:28') - _paris_now()));
  END IF;
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT 'recompo', NEW.slot_id, x, sig,
         'La compo de ' || lbl || ' a changé',
         CASE WHEN _team_of(NEW.players, x) IS DISTINCT FROM _team_of(OLD.players, x)
           THEN 'Vérifie ta couleur : tu passes dans le cinq '
                || CASE WHEN _team_of(NEW.players, x) THEN 'blanc ⚪.' ELSE 'bleu 🔵.' END
           ELSE 'Tu restes dans le cinq '
                || CASE WHEN _team_of(NEW.players, x) THEN 'blanc ⚪' ELSE 'bleu 🔵' END
                || ', mais les équipes ont bougé : jette un œil.' END,
         './#' || NEW.slot_id, 'normal', _push_when(d, NEW.slot_id)
  FROM unnest(string_to_array(NEW.roster_key, ',')) x
  WHERE _slot_available(NEW.slot_id, x)
    AND EXISTS (SELECT 1 FROM push_subscriptions s WHERE s.name = x)
  ON CONFLICT DO NOTHING;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION _push_on_recompo() FROM PUBLIC, anon, authenticated;
