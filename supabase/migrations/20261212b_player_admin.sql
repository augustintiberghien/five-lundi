-- Rôle d'admin (décembre 2026), en complément de 20261212_player_links.sql.
--
-- Un lien perso marqué is_admin peut agir sous N'IMPORTE QUEL prénom, protégé ou
-- non : déclarer absent un joueur qui prévient sur WhatsApp, corriger un vote,
-- inscrire ou désinscrire quelqu'un. Le pouvoir est attaché au lien, donc au
-- téléphone qui l'a ouvert, jamais à un prénom choisi dans un menu.
--
-- Relançable sans risque.

ALTER TABLE player_tokens ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION _assert_can_act_as(p_name TEXT) RETURNS VOID
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_caller TEXT := _player_from_header();
BEGIN
  IF p_name IS NULL THEN RETURN; END IF;
  -- Admin : tous les prénoms.
  IF v_caller IS NOT NULL
     AND EXISTS (SELECT 1 FROM player_tokens WHERE name = v_caller AND is_admin) THEN
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM player_tokens WHERE name = p_name AND activated_at IS NOT NULL)
     AND v_caller IS DISTINCT FROM p_name THEN
    RAISE EXCEPTION 'nom_protege:%', p_name
      USING ERRCODE = '42501',
            HINT = 'Ce prénom est protégé : seul son lien perso peut agir en son nom.';
  END IF;
END $$;

-- Qui est ce téléphone ? Lu depuis l'en-tête x-player-token. Le site s'en sert pour
-- savoir s'il doit lever les 🔒 (admin) et pour oublier un lien révoqué.
CREATE OR REPLACE FUNCTION player_whoami() RETURNS JSON
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
  SELECT json_build_object('name', t.name, 'admin', t.is_admin)
  FROM player_tokens t WHERE t.name = _player_from_header()
$$;

REVOKE ALL ON FUNCTION _assert_can_act_as(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION player_whoami() TO anon, authenticated;

UPDATE player_tokens SET is_admin = true WHERE name = 'Gugu';
