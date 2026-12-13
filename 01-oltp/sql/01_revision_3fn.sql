-- Controles de coherencia entre caminos de claves foráneas.
SET search_path TO wellhub, public;
SELECT 'empresa de usuario y contrato' AS control, COUNT(*) AS inconsistencias
FROM suscripcion s
JOIN usuario u USING (usuario_id)
JOIN contrato_empresa c USING (contrato_id)
WHERE u.empresa_id <> c.empresa_id
UNION ALL
SELECT 'usuario de visita y reserva', COUNT(*)
FROM checkin c JOIN suscripcion s USING (suscripcion_id)
JOIN reserva r USING (reserva_id)
WHERE r.usuario_id <> s.usuario_id
UNION ALL
SELECT 'sede de visita y clase', COUNT(*)
FROM checkin c JOIN reserva r USING (reserva_id)
JOIN actividad a USING (actividad_id)
WHERE c.sede_id <> a.sede_id;
