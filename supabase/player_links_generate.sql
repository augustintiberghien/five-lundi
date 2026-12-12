-- Génère les liens perso des joueurs, et les affiche UNE fois.
--
-- À coller dans Supabase → SQL Editor → Run, après la migration
-- 20261212_player_links.sql. Le résultat (prénom + lien) n'apparaît que dans le
-- tableau de bord : ne jamais lancer ce script depuis un workflow GitHub, dont les
-- journaux sont publics, ni coller les liens dans le dépôt.
--
-- Relançable sans risque :
--   • un prénom qui a déjà un lien est ignoré (son lien reste valable) ;
--   • pour REMPLACER le lien d'un joueur (lien perdu ou transféré), mettre son
--     prénom dans la liste `a_refaire` plus bas : l'ancien lien cesse aussitôt de
--     marcher. S'il était déjà protégé, il le reste : seul le nouveau lien passe.
--   • pour ajouter un nouveau joueur, l'ajouter à la liste `joueurs`.
--
-- « Invité » est volontairement absent : c'est un nom partagé par tous les invités.

WITH joueurs(name) AS (VALUES
  ('Alex'), ('Arnaud'), ('Cyriaque'), ('Cyril'), ('Dylan'), ('Edouard'),
  ('Emmanuel'), ('Flo'), ('Guilhem'), ('Gugu'), ('Henri'), ('Hugo'),
  ('Ibrahima'), ('Jack'), ('Johann'), ('Khalid'), ('LM'), ('Landry'),
  ('Marc'), ('Matteo'), ('Michael'), ('Pedro'), ('Quentin'), ('Raphaël'),
  ('Rémi'), ('Samba'), ('Samy'), ('Spy'), ('Stan'), ('Thibault'),
  ('Thomas D'), ('Tim'), ('Théo')
),
a_refaire(name) AS (VALUES
  (NULL::text)            -- ex. : ('Khalid'), ('Jack')
),
nouveaux AS (
  SELECT j.name, encode(extensions.gen_random_bytes(12), 'hex') AS token
  FROM joueurs j
  WHERE NOT EXISTS (SELECT 1 FROM player_tokens t WHERE t.name = j.name)
     OR j.name IN (SELECT name FROM a_refaire)
),
ecrits AS (
  INSERT INTO player_tokens (name, token_hash)
  SELECT name, encode(extensions.digest(token, 'sha256'), 'hex') FROM nouveaux
  ON CONFLICT (name) DO UPDATE SET token_hash = EXCLUDED.token_hash
  RETURNING name
)
SELECT n.name AS joueur,
       'https://augustintiberghien.github.io/five-lundi/?j=' || n.token AS lien
FROM nouveaux n JOIN ecrits e USING (name)
ORDER BY n.name;
