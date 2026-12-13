-- Profils des joueurs (décembre 2026)
--
-- Chaque joueur relié à son lien perso peut renseigner, depuis sa fiche de l'onglet
-- Joueurs : sa photo, un mot sur lui (140 caractères), son équipe de cœur et son poste
-- préféré. Publication directe, visible de tous les visiteurs du site.
--
-- Écriture : UNIQUEMENT par l'Edge Function `profile-save` (clé service_role), qui
-- vérifie le jeton du lien perso par player_whoami(). Ni la table ni l'espace photo
-- n'acceptent d'écriture avec la clé anon (publique dans index.html).
-- Un admin (player_tokens.is_admin) peut modifier ou vider le profil de n'importe qui.
--
-- Table nommée site_profiles et non player_profiles : ce nom est réservé par les
-- migrations de l'application mobile (20260520_*), jamais appliquées ici.

CREATE TABLE IF NOT EXISTS site_profiles (
  name        TEXT PRIMARY KEY,                 -- prénom exact, tel que dans PLAYER_NOTES
  bio         TEXT CHECK (bio IS NULL OR char_length(bio) <= 140),
  club        TEXT,                             -- clé de CLUBS ; '' = aucun club ; NULL = non renseigné
  poste       TEXT,                             -- Gardien / Défenseur / Milieu / Attaquant / Partout
  photo       TEXT,                             -- chemin dans l'espace « profils » (ex. samba-1765620000000.jpg) ; NULL = pas de photo
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_by  TEXT
);

ALTER TABLE site_profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS site_profiles_read ON site_profiles;
CREATE POLICY site_profiles_read ON site_profiles FOR SELECT TO anon, authenticated USING (true);
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON site_profiles FROM anon, authenticated;
GRANT SELECT ON site_profiles TO anon, authenticated;

-- Espace photo public en lecture. Aucune policy d'écriture sur storage.objects :
-- seule la clé service_role (l'Edge Function) y dépose des fichiers.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('profils', 'profils', true, 300000, ARRAY['image/jpeg'])
ON CONFLICT (id) DO UPDATE
  SET public = true, file_size_limit = 300000, allowed_mime_types = ARRAY['image/jpeg'];
