-- Lock de 21h30 déclenché par la base (décembre 2026)
--
-- Les `schedule` de GitHub partaient avec des heures de retard : le 21 décembre, la compo
-- n'a été figée qu'à 22h43, à la première visite. pg_cron, lui, est à l'heure.
-- `trigger-lock` refuse tout hors du lundi ≥ 21h30 (Paris) et le lock est idempotent.
--
-- Relançable sans risque. À coller dans l'éditeur SQL du tableau de bord.

CREATE EXTENSION IF NOT EXISTS pg_net;
CREATE EXTENSION IF NOT EXISTS pg_cron;

-- La clé anon est publique.
CREATE OR REPLACE FUNCTION _lock_kick() RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, extensions AS $$
BEGIN
  PERFORM net.http_post(
    url     := 'https://fewbqcbzlmanmidvrxhs.supabase.co/functions/v1/trigger-lock',
    body    := '{}'::jsonb,
    headers := '{"Content-Type":"application/json","Authorization":"Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZld2JxY2J6bG1hbm1pZHZyeGhzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc5NTkyNDAsImV4cCI6MjA5MzUzNTI0MH0.UnLqDjHSG4NwDOYmKfBW55uruEQeL6q_cijrddFQDYM"}'::jsonb
  );
END $$;

REVOKE ALL ON FUNCTION _lock_kick() FROM PUBLIC, anon, authenticated;

-- pg_cron compte en UTC : 19h30 et 20h30 couvrent l'été et l'hiver (la fonction écarte
-- l'appel trop tôt). 33 et 40 rattrapent un premier essai raté.
SELECT cron.unschedule('lock-2130') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'lock-2130');
SELECT cron.schedule('lock-2130', '30,33,40 19,20 * * 1', $$ SELECT _lock_kick() $$);
