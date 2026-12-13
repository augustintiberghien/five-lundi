-- Profils : « Autre club… » (13 décembre 2026)
-- Un club absent de la liste du site se tape en clair. site_profiles.club vaut alors
-- 'autre' (aucune clé de CLUBS ne porte ce nom : pas d'écusson) et le nom tapé est ici.
-- Relançable.
ALTER TABLE site_profiles ADD COLUMN IF NOT EXISTS club_autre TEXT;
ALTER TABLE site_profiles DROP CONSTRAINT IF EXISTS site_profiles_club_autre_len;
ALTER TABLE site_profiles ADD CONSTRAINT site_profiles_club_autre_len
  CHECK (club_autre IS NULL OR char_length(club_autre) <= 40);
