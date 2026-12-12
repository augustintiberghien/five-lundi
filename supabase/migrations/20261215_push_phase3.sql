-- Notifications push, phase 3 (décembre 2026). À appliquer APRÈS 20261214_push_phase2.sql.
-- Relançable sans risque.
--
--   manque      : désormais à TOUS les abonnés, inscrits ou non (demande du 12 décembre).
--   echauffe    : 1 h avant le match (20h30 Paris), aux titulaires : « tu joues dans 1h ».
--   vote        : 22h30 le soir du match, aux dix joueurs.
--   vote_rappel : le lendemain midi, à ceux des dix qui n'ont pas voté (si < 10 voix).
--   article     : une seule notif « homme du match + article », à la publication.
--   slots       : nouveau(x) créneau(x) ouvert(s), une notif groupée 10 min après.
--   admin_lock  : 21h45, le créneau du soir n'est pas verrouillé → admins.
--   admin_score : 23h30, le score du soir n'est pas rentré → admins.
--
-- Lock, score, articles et créneaux ne vivent que dans index.html : l'Edge Function
-- push-watch lit le fichier publié (GitHub, branche main) toutes les 5 minutes et
-- passe ce qu'elle y trouve à push_watch(). C'est la base qui décide et qui retient
-- ce qu'elle a déjà vu (push_watch_seen) : rejouer push_watch ne renvoie rien.
-- L'échauffement ne dépend que de la base : push_tick(), par pg_cron.

-- Dédoublonnage aussi quand slot_id est NULL (bienvenue, test, article, créneaux) :
-- sans NULLS NOT DISTINCT, deux lignes à slot_id NULL ne se gênaient jamais.
-- Doublons existants (bienvenue + test dans la même minute) : on garde le premier.
DELETE FROM push_outbox o USING push_outbox p
WHERE o.slot_id IS NULL AND p.slot_id IS NULL AND o.kind = p.kind AND o.name = p.name AND o.ref = p.ref AND o.id > p.id;
ALTER TABLE push_outbox DROP CONSTRAINT IF EXISTS push_outbox_kind_slot_id_name_ref_key;
ALTER TABLE push_outbox DROP CONSTRAINT IF EXISTS push_outbox_dedup;
ALTER TABLE push_outbox ADD CONSTRAINT push_outbox_dedup UNIQUE NULLS NOT DISTINCT (kind, slot_id, name, ref);

CREATE TABLE IF NOT EXISTS push_watch_seen (
  kind TEXT NOT NULL,        -- article | slot | init
  key  TEXT NOT NULL,
  at   TIMESTAMPTZ DEFAULT now(),
  PRIMARY KEY (kind, key)
);
ALTER TABLE push_watch_seen ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON push_watch_seen FROM anon, authenticated;

-- ── manque : à tout le monde ────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION _push_check_missing(p_slot TEXT) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n INT; lbl TEXT;
BEGIN
  IF p_slot IS NULL OR NOT _slot_upcoming(p_slot) THEN RETURN; END IF;
  IF NOT EXISTS (SELECT 1 FROM slot_sessions WHERE slot_id = p_slot) THEN RETURN; END IF;
  n := _slot_available_count(p_slot);
  IF n >= 10 THEN RETURN; END IF;
  lbl := _slot_label(p_slot);
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT DISTINCT 'manque', p_slot, s.name, '',
         'Il manque ' || CASE WHEN 10 - n = 1 THEN 'un joueur' ELSE (10 - n) || ' joueurs' END || ' ' || lbl || ' ⚽',
         'Désistement de dernière minute : si tu es dispo, ou si tu connais quelqu''un, la place est libre.',
         './#' || p_slot, 'high', _push_when(interval '2 minutes', p_slot)
  FROM push_subscriptions s
  -- Inutile de demander « si tu es dispo » à qui s'est déjà déclaré absent ce lundi-là.
  WHERE NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = p_slot AND p.name = s.name AND p.status = 'absent')
  ON CONFLICT DO NOTHING;   -- une seule fois par créneau et par joueur
END $$;

-- Celui dont le désistement fait tomber le créneau sous 10 ne reçoit pas « il manque
-- un joueur, si tu es dispo… » : son message est marqué périmé (il compte pour
-- « une seule fois », il ne le recevra pas au désistement suivant).
CREATE OR REPLACE FUNCTION _push_on_drop() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_slot TEXT; v_name TEXT;
BEGIN
  IF TG_TABLE_NAME = 'registrations' THEN
    v_slot := OLD.slot_id; v_name := OLD.player_name;
  ELSIF NEW.status = 'absent' THEN
    v_slot := NEW.session_id; v_name := NEW.name;
  ELSE
    RETURN NULL;
  END IF;
  PERFORM _push_check_missing(v_slot);
  UPDATE push_outbox SET status = 'stale', detail = 'auteur du désistement'
  WHERE kind = 'manque' AND slot_id = v_slot AND name = v_name AND status = 'pending';
  RETURN NULL;
END $$;

-- ── Qui a voté, qui est homme du match ──────────────────────────────────────
CREATE OR REPLACE FUNCTION _motm_of(p_session TEXT) RETURNS TEXT
LANGUAGE plpgsql STABLE AS $$
DECLARE top TEXT[];
BEGIN
  WITH c AS (SELECT motm, count(*) n FROM votes WHERE session_id = p_session AND coalesce(motm,'') <> '' GROUP BY motm)
  SELECT array_agg(motm ORDER BY motm) INTO top FROM c WHERE n = (SELECT max(n) FROM c);
  IF top IS NULL THEN RETURN NULL; END IF;
  IF cardinality(top) = 1 THEN RETURN top[1]; END IF;
  RETURN array_to_string(top[1:cardinality(top)-1], ', ') || ' et ' || top[cardinality(top)];
END $$;

-- ── push_watch : ce que dit index.html ──────────────────────────────────────
-- p_data = {sessions:[{id,date(ISO),scored,players[]}], articles:[{id,publishedAt,headline}],
--           slots:[{id,label,open,tournament}]}
CREATE OR REPLACE FUNCTION push_watch(p_data JSONB) RETURNS JSON
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  now_p TIMESTAMP := _paris_now();
  today DATE := now_p::date;
  first_run BOOLEAN := NOT EXISTS (SELECT 1 FROM push_watch_seen WHERE kind = 'init');
  a JSONB; s JSONB; sl JSONB; who TEXT; title TEXT; v INT;
  new_labels TEXT[] := '{}'; n_new INT := 0; queued INT := 0; k INT;
BEGIN
  IF p_data IS NULL OR jsonb_typeof(p_data->'sessions') <> 'array' THEN
    RAISE EXCEPTION 'push_watch : données illisibles';
  END IF;

  -- Articles : un nouveau publishedAt → une notif « homme du match + article » à tous.
  FOR a IN SELECT * FROM jsonb_array_elements(coalesce(p_data->'articles', '[]'))
  LOOP
    CONTINUE WHEN coalesce(a->>'publishedAt', '') = '';
    CONTINUE WHEN EXISTS (SELECT 1 FROM push_watch_seen WHERE kind = 'article' AND key = a->>'id');
    INSERT INTO push_watch_seen(kind, key) VALUES ('article', a->>'id');
    CONTINUE WHEN first_run OR (a->>'publishedAt')::timestamptz < now() - interval '3 days';
    who := _motm_of(a->>'id');
    title := CASE WHEN who IS NULL THEN '📰 L''article du match est en ligne'
                  WHEN who LIKE '% et %' THEN '🏅 Hommes du match : ' || who || ' · l''article est en ligne'
                  ELSE '🏅 Homme du match : ' || who || ' · l''article est en ligne' END;
    INSERT INTO push_outbox(kind, name, ref, title, body, url, send_after)
    SELECT DISTINCT 'article', ps.name, a->>'id', title, left(coalesce(a->>'headline', ''), 180),
           './#' || (a->>'id'), _push_when(interval '0', NULL)
    FROM push_subscriptions ps
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
  END LOOP;

  -- Créneaux : un créneau ouvert jamais vu → notif groupée, 10 min plus tard (le temps
  -- que l'admin prévienne ses amis à la main). Un autre créneau ouvert pendant ces
  -- 10 min rejoint la même notif.
  FOR sl IN SELECT * FROM jsonb_array_elements(coalesce(p_data->'slots', '[]'))
  LOOP
    CONTINUE WHEN NOT coalesce((sl->>'open')::boolean, false) OR coalesce((sl->>'tournament')::boolean, false);
    CONTINUE WHEN EXISTS (SELECT 1 FROM push_watch_seen WHERE kind = 'slot' AND key = sl->>'id');
    INSERT INTO push_watch_seen(kind, key) VALUES ('slot', sl->>'id');
    CONTINUE WHEN first_run OR coalesce(_slot_date(sl->>'id') < today, false);
    new_labels := new_labels || coalesce(_slot_label(sl->>'id'), sl->>'label');
    n_new := n_new + 1;
  END LOOP;
  IF n_new > 0 THEN
    -- Une notif encore en attente ? On y ajoute les nouveaux lundis.
    UPDATE push_outbox SET
      body  = body || ', ' || array_to_string(new_labels, ', '),
      title = '📅 Nouveaux créneaux ouverts'
    WHERE kind = 'slots' AND status = 'pending';
    GET DIAGNOSTICS k = ROW_COUNT;
    IF k = 0 THEN
      INSERT INTO push_outbox(kind, name, ref, title, body, url, send_after)
      SELECT DISTINCT 'slots', ps.name, to_char(now(), 'YYYYMMDDHH24MI'),
             CASE WHEN n_new = 1 THEN '📅 Nouveau créneau ouvert' ELSE '📅 Nouveaux créneaux ouverts' END,
             'Inscriptions ouvertes : ' || array_to_string(new_labels, ', '),
             './', _push_when(interval '10 minutes', NULL)
      FROM push_subscriptions ps
      ON CONFLICT DO NOTHING;
      GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
    END IF;
  END IF;

  IF first_run THEN
    INSERT INTO push_watch_seen(kind, key) VALUES ('init', to_char(now(), 'YYYY-MM-DD HH24:MI')) ON CONFLICT DO NOTHING;
    RETURN json_build_object('init', true);
  END IF;

  -- Vote : il s'ouvre sur le site quand la session existe (lock) ET qu'il est 22h30 passées.
  -- Un lock en retard ouvre donc le vote plus tard : on envoie au premier passage où les deux
  -- sont vrais, jusqu'à la clôture du lendemain 22h30 — y compris un lock arrivé après minuit
  -- (31 août, 5 octobre). Après minuit, le message attend 8h (heures calmes).
  FOR s IN SELECT * FROM jsonb_array_elements(p_data->'sessions')
           WHERE (value->>'date')::date IN (today, today - 1)
             AND now_p >= (value->>'date')::date + time '22:30'
             AND now_p <  (value->>'date')::date + 1 + time '22:30'
  LOOP
    SELECT count(*) INTO v FROM votes WHERE session_id = s->>'id';
    CONTINUE WHEN v >= 10;
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
    SELECT 'vote', s->>'id', x, '', '🏆 Le vote est ouvert',
           CASE WHEN (s->>'date')::date = today
             THEN 'Qui a été l''homme du match ce soir ? Vote avant demain 22h30.'
             ELSE 'Qui a été l''homme du match hier soir ? Vote avant 22h30.' END,
           './#' || (s->>'id'), 'high',
           CASE WHEN (s->>'date')::date < today AND extract(hour FROM now_p) < 8
             THEN (today + time '08:00') AT TIME ZONE 'Europe/Paris' ELSE now() END
    FROM jsonb_array_elements_text(s->'players') x
    WHERE x <> 'Invité' AND NOT EXISTS (SELECT 1 FROM votes w WHERE w.session_id = s->>'id' AND w.voter = x)
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
  END LOOP;

  -- Le soir du match : session du jour (créée par le lock).
  FOR s IN SELECT * FROM jsonb_array_elements(p_data->'sessions') WHERE (value->>'date')::date = today
  LOOP
    -- Score pas rentré à 23h30 → admins.
    IF now_p::time >= time '23:30' AND NOT coalesce((s->>'scored')::boolean, false) THEN
      INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency)
      SELECT 'admin_score', s->>'id', t.name, '', '⚠️ Score pas encore rentré',
             'Le match de ce soir n''a pas de score : rentre-le sur le site.', './#' || (s->>'id'), 'high'
      FROM player_tokens t WHERE t.is_admin
      ON CONFLICT DO NOTHING;
      GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
    END IF;
  END LOOP;

  -- Lock pas fait à 21h45 : un créneau ouvert du jour, et aucune session du jour.
  IF now_p::time >= time '21:45'
     AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(p_data->'sessions') x WHERE (x->>'date')::date = today)
     AND EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(p_data->'slots', '[]')) x
                 WHERE coalesce((x->>'open')::boolean, false) AND NOT coalesce((x->>'tournament')::boolean, false)
                   AND _slot_date(x->>'id') = today) THEN
    INSERT INTO push_outbox(kind, name, ref, title, body, url, urgency)
    SELECT 'admin_lock', t.name, today::text, '⚠️ Compo pas encore verrouillée',
           'Il est 21h45 et le lock n''a pas tourné : lance « Lock session du lundi 21h30 » à la main (workflow_dispatch).',
           './', 'high'
    FROM player_tokens t WHERE t.is_admin
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
  END IF;

  -- Rappel du vote : le lendemain à partir de midi, si le vote n'est pas clos.
  IF now_p::time >= time '12:00' AND now_p::time < time '22:30' THEN
    FOR s IN SELECT * FROM jsonb_array_elements(p_data->'sessions') WHERE (value->>'date')::date = today - 1
    LOOP
      SELECT count(*) INTO v FROM votes WHERE session_id = s->>'id';
      CONTINUE WHEN v >= 10;
      INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url)
      SELECT 'vote_rappel', s->>'id', x, '', '🏆 Tu n''as pas encore voté',
             'Le vote pour l''homme du match ferme ce soir à 22h30.', './#' || (s->>'id')
      FROM jsonb_array_elements_text(s->'players') x
      WHERE x <> 'Invité' AND NOT EXISTS (SELECT 1 FROM votes w WHERE w.session_id = s->>'id' AND w.voter = x)
      ON CONFLICT DO NOTHING;
      GET DIAGNOSTICS k = ROW_COUNT; queued := queued + k;
    END LOOP;
  END IF;

  RETURN json_build_object('queued', queued);
END $$;

-- Aides sur la compo publiée (players JSONB) : empreinte des Blancs, couleur d'un joueur.
CREATE OR REPLACE FUNCTION _compo_sig(p JSONB) RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
  SELECT md5(coalesce(string_agg(x->>'name', ',' ORDER BY x->>'name'), ''))
  FROM jsonb_array_elements(coalesce(p, '[]'::jsonb)) x WHERE (x->>'teamA')::boolean
$$;
CREATE OR REPLACE FUNCTION _team_of(p JSONB, n TEXT) RETURNS BOOLEAN
LANGUAGE sql IMMUTABLE AS $$
  SELECT (x->>'teamA')::boolean FROM jsonb_array_elements(coalesce(p, '[]'::jsonb)) x
  WHERE x->>'name' = n LIMIT 1
$$;

-- ── push_tick : l'échauffement, sans index.html ─────────────────────────────
CREATE OR REPLACE FUNCTION push_tick() RETURNS INT
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
DECLARE now_p TIMESTAMP := _paris_now(); s RECORD; k INT; n INT := 0;
BEGIN
  IF NOT (now_p::time >= time '20:30' AND now_p::time < time '21:30') THEN RETURN 0; END IF;
  FOR s IN SELECT * FROM slot_sessions ss WHERE _slot_date(ss.slot_id) = now_p::date
  LOOP
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency)
    SELECT 'echauffe', s.slot_id, x, '', '⚽ Commence à t''échauffer',
           -- Un remplaçant entré à 21h05 ne doit pas lire « dans 1h ».
           CASE WHEN now_p::time < time '20:45' THEN 'Tu joues dans 1h' ELSE 'Coup d''envoi à 21h30' END
           || coalesce(CASE _team_of(s.players, x) WHEN true THEN ', dans le cinq blanc ⚪'
                                                    WHEN false THEN ', dans le cinq bleu 🔵' END, '')
           || '. À tout à l''heure !',
           './#' || s.slot_id, 'high'
    FROM unnest(string_to_array(s.roster_key, ',')) x
    WHERE _slot_available(s.slot_id, x)
      AND EXISTS (SELECT 1 FROM push_subscriptions ps WHERE ps.name = x)
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS k = ROW_COUNT; n := n + k;
  END LOOP;
  RETURN n;
END $$;

-- ── recompo : la compo republiée à la main (republish_compo.py, flip_slot_colors.py) ──
-- Le site ne republie que quand les dix titulaires changent (roster_key). Une mise à jour
-- qui garde le même roster_key mais change les équipes est donc un geste manuel : on
-- prévient les titulaires disponibles de leur couleur. ref = empreinte de la compo, et
-- la revérification n'envoie que la dernière (deux retouches de suite = un seul message).
CREATE OR REPLACE FUNCTION _push_on_recompo() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE sig TEXT := _compo_sig(NEW.players); lbl TEXT := _slot_label(NEW.slot_id);
BEGIN
  IF NEW.roster_key IS DISTINCT FROM OLD.roster_key OR sig = _compo_sig(OLD.players)
     OR NOT _slot_upcoming(NEW.slot_id) THEN RETURN NEW; END IF;
  INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
  SELECT 'recompo', NEW.slot_id, x, sig,
         'La compo de ' || lbl || ' a changé',
         CASE WHEN _team_of(NEW.players, x) IS DISTINCT FROM _team_of(OLD.players, x)
           THEN 'Vérifie ta couleur : tu passes dans le cinq '
                || CASE WHEN _team_of(NEW.players, x) THEN 'blanc ⚪.' ELSE 'bleu 🔵.' END
           ELSE 'Tu restes dans le cinq '
                || CASE WHEN _team_of(NEW.players, x) THEN 'blanc ⚪' ELSE 'bleu 🔵' END
                || ', mais les équipes ont bougé : jette un œil.' END,
         './#' || NEW.slot_id, 'normal', _push_when(interval '2 minutes', NEW.slot_id)
  FROM unnest(string_to_array(NEW.roster_key, ',')) x
  WHERE _slot_available(NEW.slot_id, x)
    AND EXISTS (SELECT 1 FROM push_subscriptions s WHERE s.name = x)
  ON CONFLICT DO NOTHING;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS push_recompo ON slot_sessions;
CREATE TRIGGER push_recompo AFTER UPDATE ON slot_sessions
  FOR EACH ROW EXECUTE FUNCTION _push_on_recompo();
REVOKE ALL ON FUNCTION _push_on_recompo() FROM PUBLIC, anon, authenticated;

-- ── Revérification à l'envoi ────────────────────────────────────────────────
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
    ELSE true END
$$;

-- ── Étiquette des notifications sur le téléphone ─────────────────────────────
-- Même étiquette = la plus récente remplace l'ancienne. « Tu passes titulaire » puis
-- « tu repasses au banc » pour le même lundi : seul le dernier état reste affiché.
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
             CASE WHEN r.kind IN ('compo', 'sub_in', 'to_bench', 'recompo') THEN 'statut:' || r.slot_id
                  WHEN r.kind IN ('vote', 'vote_rappel') THEN 'vote:' || r.slot_id
                  ELSE r.kind || ':' || coalesce(r.slot_id, '') END,
             r.urgency, 43200
      FROM push_subscriptions s WHERE s.name = r.name;
  END LOOP;
END $$;

-- ── Planification ───────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION _push_watch_kick() RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM net.http_post(
    url     := 'https://fewbqcbzlmanmidvrxhs.supabase.co/functions/v1/push-watch',
    body    := '{}'::jsonb,
    headers := '{"Content-Type":"application/json","Authorization":"Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZld2JxY2J6bG1hbm1pZHZyeGhzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc5NTkyNDAsImV4cCI6MjA5MzUzNTI0MH0.UnLqDjHSG4NwDOYmKfBW55uruEQeL6q_cijrddFQDYM"}'::jsonb
  );
END $$;

SELECT cron.unschedule('push-watch') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-watch');
SELECT cron.schedule('push-watch', '*/5 * * * *', $$ SELECT _push_watch_kick() $$);
SELECT cron.unschedule('push-tick') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-tick');
SELECT cron.schedule('push-tick', '*/5 * * * *', $$ SELECT push_tick() $$);

REVOKE ALL ON FUNCTION push_watch(JSONB), push_tick(), _push_watch_kick(), _motm_of(TEXT)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION push_watch(JSONB) TO service_role;
