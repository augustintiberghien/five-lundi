-- Pronos du hors-série de la mi-saison 26-27 (décembre 2026).
--
-- Un prono par joueur. Clos le 2027-01-01 17:51 (heure de Paris), avancé à la demande de l'organisateur
-- (prévu au départ le 4 janvier). La table est illisible et inmodifiable avec la clé anon : tout passe par les deux
-- fonctions ci-dessous. Avant la clôture on n'obtient que le nombre de pronos déposés,
-- après la clôture la liste complète. Un prénom protégé par son lien perso ne peut être
-- utilisé qu'avec ce lien (_assert_can_act_as, migration 20261212).
--
-- Relançable sans risque.

CREATE TABLE IF NOT EXISTS pronos (
  season      TEXT NOT NULL DEFAULT '26-27',
  player      TEXT NOT NULL,
  mvp         TEXT NOT NULL CHECK (char_length(mvp) <= 20),
  premier     TEXT NOT NULL CHECK (char_length(premier) <= 20),
  serie       TEXT NOT NULL CHECK (char_length(serie) <= 20),
  bleus       TEXT NOT NULL CHECK (bleus IN ('0 à 3', '4 à 7', '8 et plus')),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (season, player)
);

ALTER TABLE pronos ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pronos FROM anon, authenticated;

CREATE OR REPLACE FUNCTION prono_save(p_player TEXT, p_mvp TEXT, p_premier TEXT, p_serie TEXT, p_bleus TEXT)
RETURNS BOOLEAN LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_names TEXT[] := ARRAY['Alex','Cyril','Dylan','Edouard','Flo','Gugu','Henri','Hugo','Ibrahima','Jack',
                          'Johann','Khalid','Landry','Michael','Quentin','Rémi','Samba','Spy','Théo','Thomas D'];
BEGIN
  IF now() >= TIMESTAMP '2027-01-01 17:51' AT TIME ZONE 'Europe/Paris' THEN
    RAISE EXCEPTION 'pronos_clos';
  END IF;
  IF NOT COALESCE(p_player = ANY(v_names) AND p_mvp = ANY(v_names)
                  AND p_premier = ANY(v_names) AND p_serie = ANY(v_names), false) THEN
    RAISE EXCEPTION 'prenom_inconnu';
  END IF;
  PERFORM _assert_can_act_as(p_player);
  INSERT INTO pronos (player, mvp, premier, serie, bleus)
  VALUES (p_player, p_mvp, p_premier, p_serie, p_bleus)
  ON CONFLICT (season, player) DO UPDATE
    SET mvp = EXCLUDED.mvp, premier = EXCLUDED.premier, serie = EXCLUDED.serie,
        bleus = EXCLUDED.bleus, updated_at = now();
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION pronos_etat() RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
  SELECT json_build_object(
    'total', count(*),
    'clos', now() >= TIMESTAMP '2027-01-01 17:51' AT TIME ZONE 'Europe/Paris',
    'rows', CASE WHEN now() >= TIMESTAMP '2027-01-01 17:51' AT TIME ZONE 'Europe/Paris'
                 THEN json_agg(json_build_object('player', player, 'mvp', mvp, 'premier', premier,
                                                 'serie', serie, 'bleus', bleus) ORDER BY player) END)
  FROM pronos WHERE season = '26-27'
$$;

REVOKE ALL ON FUNCTION prono_save(TEXT, TEXT, TEXT, TEXT, TEXT), pronos_etat() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION prono_save(TEXT, TEXT, TEXT, TEXT, TEXT), pronos_etat() TO anon, authenticated;
