-- 2 janvier 2027 : second rappel le samedi à 18h aux titulaires qui n'ont toujours rien
-- répondu. Même type `relance` (même case dans la 🔔, même revérification à l'envoi) ;
-- ref = 'samedi' pour passer le dédoublonnage du vendredi.
CREATE OR REPLACE FUNCTION push_friday_nudge(p_force BOOLEAN DEFAULT false) RETURNS INT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE s RECORD; n INT := 0; k INT;
  t TIMESTAMP := _paris_now();
  sat BOOLEAN := extract(isodow FROM _paris_now()) = 6;
BEGIN
  IF NOT p_force
     AND NOT (extract(isodow FROM t) = 5 AND extract(hour FROM t) = 9)
     AND NOT (sat AND extract(hour FROM t) = 18) THEN
    RETURN 0;
  END IF;
  FOR s IN SELECT * FROM slot_sessions ss
           WHERE _slot_date(ss.slot_id) BETWEEN t::date AND t::date + 6
  LOOP
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency)
    SELECT 'relance', s.slot_id, x, CASE WHEN sat THEN 'samedi' ELSE '' END,
           'Tu joues ' || _slot_label(s.slot_id) || ' ?',
           'Tu es titulaire et tu n''as ' || CASE WHEN sat THEN 'toujours ' ELSE '' END
             || 'pas répondu : confirme ta présence ✅ sur la feuille de match.',
           './#' || s.slot_id, 'normal'
    FROM unnest(string_to_array(s.roster_key, ',')) x
    WHERE NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = s.slot_id AND p.name = x)
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; n := n + k;
  END LOOP;
  RETURN n;
END $$;

-- 18h Paris = 16h UTC l'été, 17h l'hiver : la fonction filtre sur l'heure de Paris.
SELECT cron.unschedule('push-saturday-nudge') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-saturday-nudge');
SELECT cron.schedule('push-saturday-nudge', '0 16,17 * * 6', $$ SELECT push_friday_nudge() $$);
