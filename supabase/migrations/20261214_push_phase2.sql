-- Notifications push, phase 2 (décembre 2026). À appliquer APRÈS 20261213_push.sql.
-- Relançable sans risque.
--
--   relance : le vendredi à 9h (Paris), aux titulaires du lundi suivant qui n'ont
--             rien répondu sur la feuille de match.
--   manque  : un créneau qui avait sa compo tombe sous 10 disponibles → une seule
--             notification par créneau aux abonnés qui n'y sont pas inscrits.
--   compo   : la première compo d'un créneau (10ᵉ disponible) → chaque inscrit
--             abonné apprend s'il est titulaire (et de quelle couleur) ou au banc.
--             Ensuite, seuls les changements de SON statut sont notifiés (phase 1 :
--             sub_in / to_bench) : un rééquilibrage qui change les couleurs ne dit rien.
--
-- Tout passe par push_outbox, revérifié à l'envoi par _push_still_valid.

-- ── Disponibles d'un créneau ────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION _slot_available_count(p_slot TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$
  SELECT count(*)::int FROM registrations r
  WHERE r.slot_id = p_slot
    AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = p_slot
                      AND p.name = r.player_name AND p.status = 'absent')
$$;

-- Le créneau est-il encore à venir (et pas figé par le lock de 21h30) ?
CREATE OR REPLACE FUNCTION _slot_upcoming(p_slot TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT _slot_date(p_slot) IS NOT NULL
     AND (_slot_date(p_slot) > _paris_now()::date
          OR (_slot_date(p_slot) = _paris_now()::date AND _paris_now()::time < time '21:30'))
$$;

-- ── manque : il manque un joueur ────────────────────────────────────────────
CREATE OR REPLACE FUNCTION _push_check_missing(p_slot TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n INT; lbl TEXT;
BEGIN
  IF p_slot IS NULL OR NOT _slot_upcoming(p_slot) THEN RETURN; END IF;
  -- Seulement un créneau qui avait sa compo : pas un créneau encore en formation.
  IF NOT EXISTS (SELECT 1 FROM slot_sessions WHERE slot_id = p_slot) THEN RETURN; END IF;
  n := _slot_available_count(p_slot);
  IF n >= 10 THEN RETURN; END IF;
  lbl := _slot_label(p_slot);
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT DISTINCT 'manque', p_slot, s.name, '',
         'Il manque ' || CASE WHEN 10 - n = 1 THEN 'un joueur' ELSE (10 - n) || ' joueurs' END || ' ' || lbl || ' ⚽',
         'Désistement de dernière minute : si tu es dispo, inscris-toi, la place est pour toi.',
         './#' || p_slot, 'high', _push_when(interval '2 minutes', p_slot)
  FROM push_subscriptions s
  WHERE NOT EXISTS (SELECT 1 FROM registrations r WHERE r.slot_id = p_slot AND r.player_name = s.name)
  ON CONFLICT DO NOTHING;   -- ref '' : une seule fois par créneau et par joueur
END $$;

CREATE OR REPLACE FUNCTION _push_on_drop() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF TG_TABLE_NAME = 'registrations' THEN
    PERFORM _push_check_missing(OLD.slot_id);
  ELSIF NEW.status = 'absent' THEN
    PERFORM _push_check_missing(NEW.session_id);
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS push_drop_presence ON presences;
CREATE TRIGGER push_drop_presence AFTER INSERT OR UPDATE ON presences
  FOR EACH ROW EXECUTE FUNCTION _push_on_drop();
DROP TRIGGER IF EXISTS push_drop_registration ON registrations;
CREATE TRIGGER push_drop_registration AFTER DELETE ON registrations
  FOR EACH ROW EXECUTE FUNCTION _push_on_drop();

-- ── compo : la première compo du créneau ────────────────────────────────────
CREATE OR REPLACE FUNCTION _push_on_first_compo() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE lbl TEXT := _slot_label(NEW.slot_id); r TEXT[] := string_to_array(NEW.roster_key, ',');
BEGIN
  IF NOT _slot_upcoming(NEW.slot_id) THEN RETURN NEW; END IF;
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT 'compo', NEW.slot_id, reg.player_name,
         CASE WHEN reg.player_name = ANY(r) THEN 'in' ELSE 'bench' END,
         'La compo de ' || lbl || ' est tombée',
         CASE WHEN reg.player_name = ANY(r) THEN
           'Tu es titulaire' || coalesce(
             (SELECT CASE WHEN (pl->>'teamA')::boolean THEN ', dans le cinq blanc ⚪' ELSE ', dans le cinq bleu 🔵' END
              FROM jsonb_array_elements(NEW.players) pl WHERE pl->>'name' = reg.player_name LIMIT 1), '')
           || '. Confirme ta présence sur la feuille de match.'
         ELSE 'Tu es sur le banc : tu seras prévenu si une place se libère.' END,
         './#' || NEW.slot_id, 'normal', _push_when(interval '2 minutes', NEW.slot_id)
  FROM registrations reg
  WHERE reg.slot_id = NEW.slot_id
    AND _slot_available(NEW.slot_id, reg.player_name)
    AND EXISTS (SELECT 1 FROM push_subscriptions s WHERE s.name = reg.player_name)
  ON CONFLICT DO NOTHING;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS push_first_compo ON slot_sessions;
CREATE TRIGGER push_first_compo AFTER INSERT ON slot_sessions
  FOR EACH ROW EXECUTE FUNCTION _push_on_first_compo();

-- ── relance : le vendredi à 9h ──────────────────────────────────────────────
-- pg_cron tourne en UTC : planifiée à 7h ET 8h UTC le vendredi, elle n'agit qu'à
-- 9h Paris (7h UTC l'été, 8h l'hiver). Le dédoublonnage protège d'un double passage.
CREATE OR REPLACE FUNCTION push_friday_nudge(p_force BOOLEAN DEFAULT false) RETURNS INT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE s RECORD; n INT := 0; k INT;
BEGIN
  IF NOT p_force AND (extract(isodow FROM _paris_now()) <> 5 OR extract(hour FROM _paris_now()) <> 9) THEN
    RETURN 0;
  END IF;
  FOR s IN SELECT * FROM slot_sessions ss
           WHERE _slot_date(ss.slot_id) BETWEEN _paris_now()::date AND _paris_now()::date + 6
  LOOP
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency)
    SELECT 'relance', s.slot_id, x, '',
           'Tu joues ' || _slot_label(s.slot_id) || ' ?',
           'Tu es titulaire et tu n''as pas encore répondu : confirme ta présence ✅ sur la feuille de match.',
           './#' || s.slot_id, 'normal'
    FROM unnest(string_to_array(s.roster_key, ',')) x
    WHERE NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = s.slot_id AND p.name = x)
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; n := n + k;
  END LOOP;
  RETURN n;
END $$;

SELECT cron.unschedule('push-friday-nudge') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-friday-nudge');
SELECT cron.schedule('push-friday-nudge', '0 7,8 * * 5', $$ SELECT push_friday_nudge() $$);

-- ── Revérification à l'envoi, pour tous les types ───────────────────────────
CREATE OR REPLACE FUNCTION _push_still_valid(r push_outbox) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT CASE r.kind
    WHEN 'sub_in'   THEN _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                         AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
    WHEN 'to_bench' THEN NOT _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                         AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
    WHEN 'relance'  THEN _roster_has(r.slot_id, r.name) AND _slot_upcoming(r.slot_id)
                         AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = r.slot_id AND p.name = r.name)
    WHEN 'manque'   THEN _slot_upcoming(r.slot_id) AND _slot_available_count(r.slot_id) < 10
                         AND NOT EXISTS (SELECT 1 FROM registrations g WHERE g.slot_id = r.slot_id AND g.player_name = r.name)
    WHEN 'compo'    THEN _slot_upcoming(r.slot_id) AND _slot_available(r.slot_id, r.name)
                         AND (r.ref = 'in') = _roster_has(r.slot_id, r.name)
    ELSE true END
$$;

CREATE OR REPLACE FUNCTION push_claim(p_limit INT DEFAULT 100)
RETURNS TABLE(outbox_id BIGINT, endpoint TEXT, p256dh TEXT, auth TEXT,
              title TEXT, body TEXT, url TEXT, tag TEXT, urgency TEXT, ttl INT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
DECLARE r push_outbox;
BEGIN
  FOR r IN
    SELECT * FROM push_outbox o
    WHERE o.send_after <= now()
      AND (o.status = 'pending'
           OR (o.status = 'sending' AND o.claimed_at < now() - interval '5 minutes' AND o.attempts < 3))
    ORDER BY o.send_after
    LIMIT p_limit
    FOR UPDATE SKIP LOCKED
  LOOP
    IF NOT _push_still_valid(r) THEN
      UPDATE push_outbox SET status = 'stale' WHERE id = r.id;
      CONTINUE;
    END IF;
    IF EXISTS (SELECT 1 FROM push_settings st WHERE st.name = r.name AND r.kind = ANY(st.muted)) THEN
      UPDATE push_outbox SET status = 'muted' WHERE id = r.id;
      CONTINUE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM push_subscriptions s WHERE s.name = r.name) THEN
      UPDATE push_outbox SET status = 'no_sub' WHERE id = r.id;
      CONTINUE;
    END IF;
    UPDATE push_outbox SET status = 'sending', claimed_at = now(), attempts = attempts + 1 WHERE id = r.id;
    RETURN QUERY
      SELECT r.id, s.endpoint, s.p256dh, s.auth, r.title, r.body, r.url,
             r.kind || ':' || coalesce(r.slot_id, ''), r.urgency, 43200
      FROM push_subscriptions s WHERE s.name = r.name;
  END LOOP;
END $$;

-- Le message de bienvenue annonce désormais tout ce qu'on peut recevoir.
CREATE OR REPLACE FUNCTION push_subscribe(p_endpoint TEXT, p_p256dh TEXT, p_auth TEXT,
                                          p_ua TEXT DEFAULT NULL, p_welcome BOOLEAN DEFAULT false)
RETURNS JSON LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_name TEXT := _player_from_header();
BEGIN
  IF v_name IS NULL THEN
    RAISE EXCEPTION 'lien_perso_requis' USING ERRCODE = '42501';
  END IF;
  IF p_endpoint !~ '^https://' OR length(p_endpoint) > 1000
     OR coalesce(p_p256dh,'') = '' OR coalesce(p_auth,'') = '' THEN
    RAISE EXCEPTION 'abonnement_invalide' USING ERRCODE = '22023';
  END IF;
  INSERT INTO push_subscriptions(endpoint, name, p256dh, auth, user_agent)
  VALUES (p_endpoint, v_name, p_p256dh, p_auth, left(p_ua, 300))
  ON CONFLICT (endpoint) DO UPDATE
    SET name = EXCLUDED.name, p256dh = EXCLUDED.p256dh, auth = EXCLUDED.auth,
        user_agent = EXCLUDED.user_agent;
  IF p_welcome THEN
    INSERT INTO push_outbox(kind, name, ref, title, body, urgency)
    VALUES ('welcome', v_name, to_char(now(), 'YYYYMMDDHH24MI'),
            'Notifications activées ✅',
            v_name || ', tu seras prévenu ici : compo, remplacements, relances et places libres.',
            'high')
    ON CONFLICT DO NOTHING;
  END IF;
  RETURN push_my_settings();
END $$;

REVOKE ALL ON FUNCTION _push_on_drop(), _push_on_first_compo(), _push_check_missing(TEXT),
  push_friday_nudge(BOOLEAN), push_claim(INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION push_claim(INT) TO service_role;
GRANT EXECUTE ON FUNCTION push_subscribe(TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO anon, authenticated;
