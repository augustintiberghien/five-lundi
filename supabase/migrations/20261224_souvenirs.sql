-- Photos « ma mi-saison » du hors-série. Espace PRIVÉ, sans aucune policy sur
-- storage.objects : seule l'Edge Function season-photo (service_role) écrit et lit.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('souvenirs', 'souvenirs', false, 900000, ARRAY['image/jpeg'])
ON CONFLICT (id) DO UPDATE
  SET public = false, file_size_limit = 900000, allowed_mime_types = ARRAY['image/jpeg'];
