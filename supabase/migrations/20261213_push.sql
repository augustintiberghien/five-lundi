-- Notifications push, phase 1 (décembre 2026)
--
-- Remplace 20260515_push_subscriptions.sql, jamais appliquée : sa table était
-- lisible et réinscriptible par n'importe qui avec la clé anon (publique).
--
-- Principe
--   * On ne s'abonne qu'avec un lien perso : l'abonnement est rattaché au prénom
--     du jeton x-player-token, jamais à un prénom tapé (push_subscribe).
--   * Les notifications partent de la BASE, pas du navigateur de celui qui agit :
--     un trigger sur slot_sessions compare l'ancienne compo à la nouvelle et met
--     les messages dans une file (push_outbox). Peu importe qui a provoqué le
--     changement (lien perso, lien général, admin) : le remplaçant est prévenu.
--   * L'Edge Function push-send vide la file. Elle est appelée par un trigger
--     (pg_net) à chaque ajout, et chaque minute par pg_cron pour les messages
--     différés. L'appeler ne fait qu'envoyer ce qui est dû : sans danger.
--   * Chaque message est revérifié au moment de l'envoi (push_claim) : un
--     désistement annulé dans les 2 minutes n'envoie rien.
--
-- Garde-fous : un seul message par (type, créneau, joueur, compo) ; heures
-- calmes 23h-8h Paris (sauf le jour du match) ; plusieurs appareils par joueur ;
-- abonnements morts supprimés (404/410) ; types coupables par joueur (muted).
--
-- Relançable sans risque. À coller dans l'éditeur SQL du tableau de bord.

CREATE EXTENSION IF NOT EXISTS pg_net;
CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE TABLE IF NOT EXISTS push_subscriptions (
  endpoint    TEXT PRIMARY KEY,           -- un appareil (navigateur) = un endpoint
  name        TEXT NOT NULL,              -- prénom du lien perso qui l'a créé
  p256dh      TEXT NOT NULL,
  auth        TEXT NOT NULL,
  user_agent  TEXT,
  created_at  TIMESTAMPTZ DEFAULT now(),
  last_ok_at  TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS push_subscriptions_name ON push_subscriptions(name);
-- L'ancienne policy, si jamais (après le CREATE : sur Postgres 15, DROP POLICY sur une
-- table absente est une erreur, pas un avertissement).
DROP POLICY IF EXISTS "anon_upsert" ON push_subscriptions;

CREATE TABLE IF NOT EXISTS push_settings (
  name   TEXT PRIMARY KEY,
  muted  TEXT[] NOT NULL DEFAULT '{}'     -- types coupés : 'sub_in', 'to_bench'…
);

CREATE TABLE IF NOT EXISTS push_outbox (
  id          BIGSERIAL PRIMARY KEY,
  kind        TEXT NOT NULL,              -- sub_in | to_bench | welcome
  slot_id     TEXT,
  name        TEXT NOT NULL,              -- destinataire
  ref         TEXT NOT NULL DEFAULT '',   -- clé de dédoublonnage (compo, minute…)
  title       TEXT NOT NULL,
  body        TEXT NOT NULL,
  url         TEXT NOT NULL DEFAULT './',
  urgency     TEXT NOT NULL DEFAULT 'normal',
  send_after  TIMESTAMPTZ NOT NULL DEFAULT now(),
  status      TEXT NOT NULL DEFAULT 'pending', -- pending|sending|sent|stale|muted|no_sub|failed
  attempts    INT  NOT NULL DEFAULT 0,
  claimed_at  TIMESTAMPTZ,
  sent_at     TIMESTAMPTZ,
  detail      TEXT,
  created_at  TIMESTAMPTZ DEFAULT now(),
  UNIQUE (kind, slot_id, name, ref)
);
CREATE INDEX IF NOT EXISTS push_outbox_due ON push_outbox(send_after) WHERE status IN ('pending','sending');

-- RLS sans policy : rien n'est lisible ni modifiable avec la clé anon.
ALTER TABLE push_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE push_settings      ENABLE ROW LEVEL SECURITY;
ALTER TABLE push_outbox        ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON push_subscriptions, push_settings, push_outbox FROM anon, authenticated;

-- ── Dates ───────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION _paris_now() RETURNS TIMESTAMP
LANGUAGE sql STABLE AS $$ SELECT now() AT TIME ZONE 'Europe/Paris' $$;

-- 'ins_dec_14' → la date du lundi 14 décembre la plus proche d'aujourd'hui.
CREATE OR REPLACE FUNCTION _slot_date(p_slot TEXT) RETURNS DATE
LANGUAGE plpgsql STABLE AS $$
DECLARE
  m TEXT[] := regexp_match(coalesce(p_slot,''), '^ins_([a-z]{3})_(\d{1,2})');
  mi INT; today DATE := _paris_now()::date; d DATE;
BEGIN
  IF m IS NULL THEN RETURN NULL; END IF;
  mi := array_position(ARRAY['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'], m[1]);
  IF mi IS NULL THEN RETURN NULL; END IF;
  BEGIN
    d := make_date(extract(year FROM today)::int, mi, m[2]::int);
  EXCEPTION WHEN others THEN RETURN NULL; END;
  IF d < today - 180 THEN d := (d + interval '1 year')::date; END IF;
  IF d > today + 180 THEN d := (d - interval '1 year')::date; END IF;
  RETURN d;
END $$;

-- « lundi 14 décembre »
CREATE OR REPLACE FUNCTION _slot_label(p_slot TEXT) RETURNS TEXT
LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN _slot_date(p_slot) IS NULL THEN 'lundi'
    ELSE 'lundi ' || extract(day FROM _slot_date(p_slot))::int || ' ' ||
      (ARRAY['janvier','février','mars','avril','mai','juin','juillet','août',
             'septembre','octobre','novembre','décembre'])[extract(month FROM _slot_date(p_slot))::int]
  END
$$;

-- Heure d'envoi : maintenant + délai, repoussée à 8h si elle tombe entre 23h et
-- 8h (Paris) — sauf le jour du match, où un remplacement n'attend pas.
CREATE OR REPLACE FUNCTION _push_when(p_delay INTERVAL, p_slot TEXT) RETURNS TIMESTAMPTZ
LANGUAGE plpgsql STABLE AS $$
DECLARE t TIMESTAMP := _paris_now() + p_delay; h INT := extract(hour FROM t);
BEGIN
  IF _slot_date(p_slot) = t::date OR (h >= 8 AND h < 23) THEN
    RETURN t AT TIME ZONE 'Europe/Paris';
  END IF;
  RETURN (date_trunc('day', t) + CASE WHEN h >= 23 THEN interval '1 day' ELSE interval '0' END
          + interval '8 hours') AT TIME ZONE 'Europe/Paris';
END $$;

CREATE OR REPLACE FUNCTION _roster_has(p_slot TEXT, p_name TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM slot_sessions s
                 WHERE s.slot_id = p_slot AND p_name = ANY(string_to_array(s.roster_key, ',')))
$$;

-- Inscrit sur le créneau et pas déclaré absent : un joueur « disponible ».
CREATE OR REPLACE FUNCTION _slot_available(p_slot TEXT, p_name TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM registrations r WHERE r.slot_id = p_slot AND r.player_name = p_name)
     AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = p_slot AND p.name = p_name AND p.status = 'absent')
$$;

-- ── Abonnement (depuis le site, avec le lien perso) ─────────────────────────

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
            v_name || ', tu seras prévenu ici si tu passes titulaire ou si tu repasses au banc.',
            'high')
    ON CONFLICT DO NOTHING;
  END IF;
  RETURN push_my_settings();
END $$;

CREATE OR REPLACE FUNCTION push_unsubscribe(p_endpoint TEXT) RETURNS VOID
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = public AS $$
  DELETE FROM push_subscriptions WHERE endpoint = p_endpoint
$$;

CREATE OR REPLACE FUNCTION push_my_settings() RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
  SELECT json_build_object(
    'name',    _player_from_header(),
    'devices', (SELECT count(*) FROM push_subscriptions WHERE name = _player_from_header()),
    'muted',   coalesce((SELECT muted FROM push_settings WHERE name = _player_from_header()), '{}'))
$$;

CREATE OR REPLACE FUNCTION push_set_muted(p_muted TEXT[]) RETURNS JSON
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_name TEXT := _player_from_header();
BEGIN
  IF v_name IS NULL THEN RAISE EXCEPTION 'lien_perso_requis' USING ERRCODE = '42501'; END IF;
  INSERT INTO push_settings(name, muted) VALUES (v_name, coalesce(p_muted, '{}'))
  ON CONFLICT (name) DO UPDATE SET muted = EXCLUDED.muted;
  RETURN push_my_settings();
END $$;

-- Notification de test, une par minute au plus.
CREATE OR REPLACE FUNCTION push_test() RETURNS VOID
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_name TEXT := _player_from_header();
BEGIN
  IF v_name IS NULL THEN RAISE EXCEPTION 'lien_perso_requis' USING ERRCODE = '42501'; END IF;
  INSERT INTO push_outbox(kind, name, ref, title, body, urgency)
  VALUES ('welcome', v_name, to_char(now(), 'YYYYMMDDHH24MI'), 'Test 🔔',
          'Les notifications marchent sur ce téléphone.', 'high')
  ON CONFLICT DO NOTHING;
END $$;

-- Prénoms joignables par push pour un type donné (au moins un appareil, type
-- non coupé). Sert au site à écrire « 🔔 Jack sera prévenu ».
CREATE OR REPLACE FUNCTION push_reachable(p_kind TEXT DEFAULT 'sub_in') RETURNS SETOF TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT DISTINCT s.name FROM push_subscriptions s
  LEFT JOIN push_settings st ON st.name = s.name
  WHERE NOT (p_kind = ANY(coalesce(st.muted, '{}')))
  ORDER BY 1
$$;

-- ── Qui vient d'agir ─────────────────────────────────────────────────────────
-- Un joueur qui s'inscrit ou revient d'une absence entre dans la compo de son
-- propre fait : il ne doit pas recevoir « tu passes titulaire ». Ce journal
-- retient ces gestes quelques minutes (seuls les passages par « absent » comptent :
-- un remplaçant qui coche ✅ sur le banc doit, lui, être prévenu s'il entre).

CREATE TABLE IF NOT EXISTS push_recent (
  slot_id TEXT NOT NULL,
  name    TEXT NOT NULL,
  at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (slot_id, name)
);
ALTER TABLE push_recent ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON push_recent FROM anon, authenticated;

CREATE OR REPLACE FUNCTION _push_note_action() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_slot TEXT; v_name TEXT;
BEGIN
  IF TG_TABLE_NAME = 'registrations' THEN
    v_slot := NEW.slot_id; v_name := NEW.player_name;
  ELSIF TG_OP = 'DELETE' THEN
    IF OLD.status IS DISTINCT FROM 'absent' THEN RETURN NULL; END IF;
    v_slot := OLD.session_id; v_name := OLD.name;
  ELSE
    IF TG_OP = 'UPDATE' AND (OLD.status = 'absent') = (NEW.status = 'absent') THEN RETURN NULL; END IF;
    IF TG_OP = 'INSERT' AND NEW.status IS DISTINCT FROM 'absent' THEN RETURN NULL; END IF;
    v_slot := NEW.session_id; v_name := NEW.name;
  END IF;
  INSERT INTO push_recent(slot_id, name, at) VALUES (v_slot, v_name, now())
  ON CONFLICT (slot_id, name) DO UPDATE SET at = now();
  DELETE FROM push_recent WHERE at < now() - interval '1 day';
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS push_note_presence ON presences;
CREATE TRIGGER push_note_presence AFTER INSERT OR UPDATE OR DELETE ON presences
  FOR EACH ROW EXECUTE FUNCTION _push_note_action();
DROP TRIGGER IF EXISTS push_note_registration ON registrations;
CREATE TRIGGER push_note_registration AFTER INSERT ON registrations
  FOR EACH ROW EXECUTE FUNCTION _push_note_action();

-- ── Détection : la compo d'un créneau a changé ──────────────────────────────

CREATE OR REPLACE FUNCTION _push_on_compo() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  old_r TEXT[] := string_to_array(OLD.roster_key, ',');
  new_r TEXT[] := string_to_array(NEW.roster_key, ',');
  ins   TEXT[]; outs TEXT[]; gone TEXT[]; n TEXT; why TEXT;
  lbl   TEXT := _slot_label(NEW.slot_id);
  d     DATE := _slot_date(NEW.slot_id);
BEGIN
  IF OLD.roster_key IS NOT DISTINCT FROM NEW.roster_key THEN RETURN NEW; END IF;
  IF d IS NOT NULL AND d < _paris_now()::date THEN RETURN NEW; END IF;  -- match passé

  SELECT coalesce(array_agg(x), '{}') INTO ins  FROM unnest(new_r) x WHERE x <> ALL(old_r);
  SELECT coalesce(array_agg(x), '{}') INTO outs FROM unnest(old_r) x WHERE x <> ALL(new_r);
  -- Ceux qui sortent parce qu'ils se sont désistés (absents ou désinscrits).
  SELECT coalesce(array_agg(x), '{}') INTO gone FROM unnest(outs) x WHERE NOT _slot_available(NEW.slot_id, x);

  why := CASE cardinality(gone)
    WHEN 0 THEN 'Un titulaire s''est désisté'
    WHEN 1 THEN gone[1] || ' s''est désisté'
    ELSE array_to_string(gone[1:cardinality(gone)-1], ', ') || ' et ' || gone[cardinality(gone)] || ' se sont désistés'
  END;

  FOREACH n IN ARRAY ins LOOP
    -- Inscrit ou revenu d'absence à l'instant : c'est lui qui agit, il le sait déjà.
    CONTINUE WHEN EXISTS (SELECT 1 FROM push_recent a WHERE a.slot_id = NEW.slot_id AND a.name = n
                            AND a.at > now() - interval '5 minutes');
    CONTINUE WHEN NOT _slot_available(NEW.slot_id, n);
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
    VALUES ('sub_in', NEW.slot_id, n, NEW.roster_key,
            'Tu joues ' || lbl || ' 🟢',
            why || ' : tu passes titulaire. Confirme ta présence sur la feuille de match.',
            './#' || NEW.slot_id, 'high', _push_when(interval '2 minutes', NEW.slot_id))
    ON CONFLICT DO NOTHING;
  END LOOP;

  FOREACH n IN ARRAY outs LOOP
    CONTINUE WHEN NOT _slot_available(NEW.slot_id, n);   -- il s'est désisté lui-même
    INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency, send_after)
    VALUES ('to_bench', NEW.slot_id, n, NEW.roster_key,
            'Tu repasses au banc · ' || lbl,
            'Un titulaire est revenu : tu restes sur le banc, prêt à entrer au prochain désistement.',
            './#' || NEW.slot_id, 'normal', _push_when(interval '2 minutes', NEW.slot_id))
    ON CONFLICT DO NOTHING;
  END LOOP;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS push_on_compo ON slot_sessions;
CREATE TRIGGER push_on_compo AFTER UPDATE ON slot_sessions
  FOR EACH ROW EXECUTE FUNCTION _push_on_compo();

-- ── Envoi ───────────────────────────────────────────────────────────────────

-- Réveille push-send (asynchrone, après le commit). La clé anon est publique.
CREATE OR REPLACE FUNCTION _push_kick() RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM net.http_post(
    url     := 'https://fewbqcbzlmanmidvrxhs.supabase.co/functions/v1/push-send',
    body    := '{}'::jsonb,
    headers := '{"Content-Type":"application/json","Authorization":"Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZld2JxY2J6bG1hbm1pZHZyeGhzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc5NTkyNDAsImV4cCI6MjA5MzUzNTI0MH0.UnLqDjHSG4NwDOYmKfBW55uruEQeL6q_cijrddFQDYM"}'::jsonb
  );
END $$;

CREATE OR REPLACE FUNCTION _push_outbox_kick() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM push_outbox WHERE status = 'pending' AND send_after <= now()) THEN
    PERFORM _push_kick();
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS push_outbox_kick ON push_outbox;
CREATE TRIGGER push_outbox_kick AFTER INSERT ON push_outbox
  FOR EACH STATEMENT EXECUTE FUNCTION _push_outbox_kick();

-- Prend les messages dus, les revérifie, et rend un envoi par appareil.
-- Réservée à push-send (service_role).
CREATE OR REPLACE FUNCTION push_claim(p_limit INT DEFAULT 100)
RETURNS TABLE(outbox_id BIGINT, endpoint TEXT, p256dh TEXT, auth TEXT,
              title TEXT, body TEXT, url TEXT, tag TEXT, urgency TEXT, ttl INT)
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
DECLARE r push_outbox; ok BOOLEAN;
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
    -- Toujours vrai au moment d'envoyer ?
    ok := CASE r.kind
      WHEN 'sub_in'   THEN _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                           AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
      WHEN 'to_bench' THEN NOT _roster_has(r.slot_id, r.name) AND _slot_available(r.slot_id, r.name)
                           AND coalesce(_slot_date(r.slot_id) >= _paris_now()::date, true)
      ELSE true END;
    IF NOT ok THEN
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

-- Résultat des envois : [{outbox_id, endpoint, status}] (status HTTP, 0 = réseau).
CREATE OR REPLACE FUNCTION push_report(p_results JSONB) RETURNS VOID
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  -- Abonnement mort : le navigateur l'a révoqué ou il a expiré.
  DELETE FROM push_subscriptions s USING jsonb_array_elements(p_results) e
  WHERE s.endpoint = e->>'endpoint' AND (e->>'status')::int IN (404, 410);
  UPDATE push_subscriptions s SET last_ok_at = now() FROM jsonb_array_elements(p_results) e
  WHERE s.endpoint = e->>'endpoint' AND (e->>'status')::int BETWEEN 200 AND 299;

  UPDATE push_outbox o SET
    status  = CASE WHEN agg.ok > 0 THEN 'sent' WHEN agg.retry > 0 AND o.attempts < 3 THEN 'pending' ELSE 'failed' END,
    sent_at = CASE WHEN agg.ok > 0 THEN now() END,
    send_after = CASE WHEN agg.ok = 0 AND agg.retry > 0 THEN now() + interval '2 minutes' ELSE o.send_after END,
    detail  = agg.codes
  FROM (
    SELECT (e->>'outbox_id')::bigint AS id,
           count(*) FILTER (WHERE (e->>'status')::int BETWEEN 200 AND 299) AS ok,
           count(*) FILTER (WHERE (e->>'status')::int = 0 OR (e->>'status')::int = 429
                              OR (e->>'status')::int >= 500) AS retry,
           string_agg(e->>'status', ',') AS codes
    FROM jsonb_array_elements(p_results) e GROUP BY 1
  ) agg
  WHERE o.id = agg.id;
END $$;

-- ── Droits ──────────────────────────────────────────────────────────────────

REVOKE ALL ON FUNCTION push_claim(INT), push_report(JSONB), _push_kick(), _push_on_compo(),
  _push_outbox_kick(), _push_note_action() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION push_claim(INT), push_report(JSONB) TO service_role;
GRANT EXECUTE ON FUNCTION push_subscribe(TEXT, TEXT, TEXT, TEXT, BOOLEAN), push_unsubscribe(TEXT),
  push_my_settings(), push_set_muted(TEXT[]), push_test(), push_reachable(TEXT) TO anon, authenticated;

-- ── Messages différés (heures calmes, délai de 2 min) : une passe par minute ─

SELECT cron.unschedule('push-drain') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-drain');
SELECT cron.schedule('push-drain', '* * * * *', $$
  SELECT _push_kick() WHERE EXISTS (
    SELECT 1 FROM push_outbox WHERE send_after <= now()
      AND (status = 'pending' OR (status = 'sending' AND claimed_at < now() - interval '5 minutes' AND attempts < 3)))
$$);

-- Ménage : historique de la file gardé 60 jours.
SELECT cron.unschedule('push-outbox-purge') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'push-outbox-purge');
SELECT cron.schedule('push-outbox-purge', '17 4 * * *', $$
  DELETE FROM push_outbox WHERE created_at < now() - interval '60 days' AND status NOT IN ('pending','sending')
$$);
