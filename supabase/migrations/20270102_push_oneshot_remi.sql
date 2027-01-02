-- Message unique demandé le 2 janvier 2027. Relançable : le dédoublonnage bloque un second
-- envoi, et rien ne part si Rémi a répondu ou si le créneau est passé.
INSERT INTO push_outbox(kind, slot_id, name, ref, title, body, url, urgency)
SELECT 'relance', 'ins_jan_04', 'Rémi', 'oneshot-20270102',
       'Rémi, tu joues lundi 4 janvier ?',
       'Les neuf autres titulaires ont confirmé, il ne manque que toi ✅',
       './#ins_jan_04', 'normal'
WHERE _slot_upcoming('ins_jan_04') AND _roster_has('ins_jan_04', 'Rémi')
  AND NOT EXISTS (SELECT 1 FROM presences p WHERE p.session_id = 'ins_jan_04' AND p.name = 'Rémi')
ON CONFLICT DO NOTHING;

SELECT status, detail, sent_at FROM push_outbox
WHERE slot_id = 'ins_jan_04' AND name = 'Rémi' AND ref = 'oneshot-20270102';
