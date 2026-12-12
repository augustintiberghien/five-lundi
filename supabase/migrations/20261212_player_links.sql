-- Liens personnels (décembre 2026)
--
-- Chaque joueur peut recevoir un lien perso : …/five-lundi/?j=<jeton>. Ouvert une
-- fois, il est retenu par le téléphone, qui envoie ensuite le jeton dans l'en-tête
-- `x-player-token` de chaque requête Supabase.
--
-- Rien n'est obligatoire. Un prénom n'est PROTÉGÉ qu'à partir du moment où son
-- propriétaire a ouvert son lien (activated_at renseigné). Ensuite, plus personne
-- ne peut voter, s'inscrire, se désinscrire ou changer son statut de présence sous
-- ce prénom sans le bon jeton. Les prénoms non protégés marchent comme avant, et
-- l'adresse du site ne change pas.
--
-- Le contrôle est fait par des triggers, pas par le site : la clé anon est publique
-- dans index.html, n'importe qui peut écrire dans les tables sans passer par le site.
--
-- Les jetons ne sont jamais stockés en clair : seulement leur SHA-256. Les liens
-- sont générés par supabase/player_links_generate.sql, à lancer dans l'éditeur SQL
-- du tableau de bord (jamais dans un workflow : les journaux du dépôt sont publics).

CREATE TABLE IF NOT EXISTS player_tokens (
  name          TEXT PRIMARY KEY,          -- prénom exact, tel que dans PLAYER_NOTES
  token_hash    TEXT NOT NULL UNIQUE,      -- hex(sha256(jeton))
  activated_at  TIMESTAMPTZ,               -- 1ʳᵉ ouverture du lien : le prénom devient protégé
  created_at    TIMESTAMPTZ DEFAULT now()
);

-- RLS sans aucune policy : illisible et inmodifiable avec la clé anon.
ALTER TABLE player_tokens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON player_tokens FROM anon, authenticated;

-- Prénom correspondant au jeton envoyé dans l'en-tête de la requête (NULL sinon).
CREATE OR REPLACE FUNCTION _player_from_header() RETURNS TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
  SELECT name FROM player_tokens
  WHERE token_hash = encode(extensions.digest(
          NULLIF(NULLIF(current_setting('request.headers', true), '')::json->>'x-player-token', ''),
          'sha256'), 'hex')
$$;

CREATE OR REPLACE FUNCTION _assert_can_act_as(p_name TEXT) RETURNS VOID
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  IF p_name IS NULL THEN RETURN; END IF;
  IF EXISTS (SELECT 1 FROM player_tokens WHERE name = p_name AND activated_at IS NOT NULL)
     AND _player_from_header() IS DISTINCT FROM p_name THEN
    RAISE EXCEPTION 'nom_protege:%', p_name
      USING ERRCODE = '42501',
            HINT = 'Ce prénom est protégé : seul son lien perso peut agir en son nom.';
  END IF;
END $$;

-- Trigger générique : TG_ARGV[0] = colonne qui porte le prénom.
CREATE OR REPLACE FUNCTION guard_player_name() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE
  v_role TEXT := COALESCE(NULLIF(current_setting('request.jwt.claims', true), '')::json->>'role', '');
BEGIN
  -- Seules les requêtes du site (clé anon) sont contrôlées. service_role et SQL
  -- direct (éditeur, scripts d'admin) passent : ce sont les gestes d'administration.
  IF v_role NOT IN ('anon', 'authenticated') THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP IN ('UPDATE', 'DELETE') THEN
    PERFORM _assert_can_act_as(to_jsonb(OLD)->>TG_ARGV[0]);
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') THEN
    PERFORM _assert_can_act_as(to_jsonb(NEW)->>TG_ARGV[0]);
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;

DROP TRIGGER IF EXISTS guard_votes ON votes;
CREATE TRIGGER guard_votes BEFORE INSERT OR UPDATE OR DELETE ON votes
  FOR EACH ROW EXECUTE FUNCTION guard_player_name('voter');

DROP TRIGGER IF EXISTS guard_presences ON presences;
CREATE TRIGGER guard_presences BEFORE INSERT OR UPDATE OR DELETE ON presences
  FOR EACH ROW EXECUTE FUNCTION guard_player_name('name');

DROP TRIGGER IF EXISTS guard_registrations ON registrations;
CREATE TRIGGER guard_registrations BEFORE INSERT OR UPDATE OR DELETE ON registrations
  FOR EACH ROW EXECUTE FUNCTION guard_player_name('player_name');

-- Appelée par le site à l'ouverture d'un lien : rend le prénom (NULL si le jeton est
-- inconnu) et marque le lien comme activé — c'est ce geste qui protège le prénom.
CREATE OR REPLACE FUNCTION player_activate(p_token TEXT) RETURNS TEXT
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE v_name TEXT;
BEGIN
  UPDATE player_tokens SET activated_at = COALESCE(activated_at, now())
  WHERE token_hash = encode(extensions.digest(COALESCE(p_token, ''), 'sha256'), 'hex')
  RETURNING name INTO v_name;
  RETURN v_name;
END $$;

-- Prénoms protégés (lien activé) : le site les marque d'un 🔒 dans les menus.
CREATE OR REPLACE FUNCTION protected_players() RETURNS SETOF TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT name FROM player_tokens WHERE activated_at IS NOT NULL ORDER BY name
$$;

REVOKE ALL ON FUNCTION _player_from_header(), _assert_can_act_as(TEXT), guard_player_name() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION player_activate(TEXT), protected_players() TO anon, authenticated;
