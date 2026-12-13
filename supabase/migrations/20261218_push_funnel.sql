-- Parcours d'activation des notifications : où ça bloque.
--
-- Le site note chaque étape (cloche dorée vue, fenêtre ouverte et sur quel écran,
-- « Activer » touché, réponse du téléphone à la demande d'autorisation, abonnement
-- réussi ou erreur, appli iPhone ouverte depuis l'écran d'accueil…). Le prénom vient
-- du jeton du lien perso, jamais d'un champ envoyé par le navigateur.
--
-- Rien de sensible : la liste des abonnés est déjà publique (push_reachable). Pas de
-- jeton, pas d'endpoint, pas d'adresse IP ; le navigateur est résumé en une étiquette
-- (« iPhone Safari », « Android Chrome »…).

CREATE TABLE IF NOT EXISTS push_funnel (
  id       BIGSERIAL PRIMARY KEY,
  at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  name     TEXT,                 -- NULL : appli iPhone ouverte sans lien reconnu
  step     TEXT NOT NULL,
  screen   TEXT,
  platform TEXT,
  detail   TEXT
);
CREATE INDEX IF NOT EXISTS push_funnel_name_at ON push_funnel(name, at DESC);
ALTER TABLE push_funnel ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON push_funnel FROM anon, authenticated;

CREATE OR REPLACE FUNCTION push_track(p_step TEXT, p_screen TEXT DEFAULT NULL,
                                      p_platform TEXT DEFAULT NULL, p_detail TEXT DEFAULT NULL)
RETURNS VOID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_name TEXT := _player_from_header();
BEGIN
  IF p_step NOT IN ('seen','open','enable','perm','subscribed','error','copy_link','paste','app_open') THEN
    RETURN;
  END IF;
  -- Sans lien perso, seule l'ouverture de l'appli iPhone compte (« installée mais pas reconnue »).
  IF v_name IS NULL AND p_step <> 'app_open' THEN RETURN; END IF;
  p_screen   := left(p_screen, 40);
  p_platform := left(p_platform, 40);
  p_detail   := left(regexp_replace(coalesce(p_detail, ''), '[[:cntrl:]]', ' ', 'g'), 200);
  -- Pas de doublon : la même étape, au même endroit, depuis le même téléphone, une fois par 10 min.
  IF EXISTS (SELECT 1 FROM push_funnel
             WHERE name IS NOT DISTINCT FROM v_name AND step = p_step
               AND screen IS NOT DISTINCT FROM p_screen AND platform IS NOT DISTINCT FROM p_platform
               AND coalesce(detail, '') = p_detail AND at > now() - interval '10 minutes') THEN
    RETURN;
  END IF;
  -- Garde-fou contre le remplissage : 2 000 lignes par heure au plus.
  IF (SELECT count(*) FROM push_funnel WHERE at > now() - interval '1 hour') >= 2000 THEN RETURN; END IF;
  INSERT INTO push_funnel(name, step, screen, platform, detail)
  VALUES (v_name, p_step, NULLIF(p_screen, ''), NULLIF(p_platform, ''), NULLIF(p_detail, ''));
  DELETE FROM push_funnel WHERE at < now() - interval '120 days';
END $$;

-- Une ligne par joueur relié : l'étape la plus avancée, sur quel téléphone, et la
-- dernière erreur. C'est la lecture « où ça bloque ».
CREATE OR REPLACE FUNCTION push_funnel_summary()
RETURNS TABLE(name TEXT, platform TEXT, furthest TEXT, screens TEXT, perm TEXT,
              last_error TEXT, steps INT, first_at TIMESTAMPTZ, last_at TIMESTAMPTZ, subscribed_now BOOLEAN)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  WITH r AS (
    SELECT f.*, CASE f.step WHEN 'seen' THEN 1 WHEN 'open' THEN 2 WHEN 'copy_link' THEN 3 WHEN 'paste' THEN 3
                            WHEN 'app_open' THEN 4 WHEN 'enable' THEN 5 WHEN 'perm' THEN 6
                            WHEN 'error' THEN 7 WHEN 'subscribed' THEN 8 ELSE 0 END AS rk
    FROM push_funnel f WHERE f.name IS NOT NULL
  )
  SELECT r.name,
         (SELECT string_agg(DISTINCT x.platform, ', ') FROM r x WHERE x.name = r.name),
         (SELECT x.step FROM r x WHERE x.name = r.name ORDER BY x.rk DESC, x.at DESC LIMIT 1),
         (SELECT string_agg(DISTINCT x.screen, ', ') FROM r x WHERE x.name = r.name AND x.step = 'open'),
         (SELECT x.detail FROM r x WHERE x.name = r.name AND x.step = 'perm' ORDER BY x.at DESC LIMIT 1),
         (SELECT x.detail FROM r x WHERE x.name = r.name AND x.step = 'error' ORDER BY x.at DESC LIMIT 1),
         count(*)::INT, min(r.at), max(r.at),
         EXISTS (SELECT 1 FROM push_subscriptions s WHERE s.name = r.name)
  FROM r GROUP BY r.name ORDER BY max(r.at) DESC
$$;

-- Appli iPhone ouverte sans être reconnue (le lien n'a pas suivi l'installation).
CREATE OR REPLACE FUNCTION push_funnel_anon_apps()
RETURNS TABLE(day DATE, platform TEXT, n INT)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT (at AT TIME ZONE 'Europe/Paris')::DATE, platform, count(*)::INT
  FROM push_funnel WHERE name IS NULL GROUP BY 1, 2 ORDER BY 1 DESC
$$;

GRANT EXECUTE ON FUNCTION push_track(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION push_funnel_summary() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION push_funnel_anon_apps() TO anon, authenticated;
