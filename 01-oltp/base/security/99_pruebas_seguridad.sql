-- Pruebas de seguridad (todo se deshace al final con ROLLBACK)
-- Los ERROR "permission denied" son esperados

SET search_path TO wellhub, public;
\set ON_ERROR_STOP off
BEGIN;

-- Elegimos un partner, un usuario y una empresa reales de los datos de prueba
SELECT partner_id AS partner_a FROM partner ORDER BY partner_id LIMIT 1 \gset
SELECT u.usuario_id AS usuario_a, u.empresa_id AS empresa_a
  FROM usuario u JOIN suscripcion s USING (usuario_id)
 WHERE s.estado = 'ACTIVA' AND u.tipo_usuario = 'EMPLEADO'
 ORDER BY u.usuario_id LIMIT 1 \gset
SELECT ps.sede_id AS sede_ok
  FROM suscripcion su JOIN plan_sede ps ON ps.plan_id = su.plan_id AND ps.vigente_hasta IS NULL
 WHERE su.usuario_id = :'usuario_a' LIMIT 1 \gset

\echo '--- Total de check-ins en la base (vista del DBA):'
SELECT count(*) AS total_checkins FROM checkin;

\echo ''
\echo '=== PRUEBA 1: RLS — el partner solo ve las visitas de SUS sedes'
SET LOCAL ROLE demo_partner;
SELECT set_config('app.partner_id', :'partner_a', true);
SELECT count(*) AS checkins_visibles_partner,
       count(DISTINCT s.partner_id) AS partners_distintos   -- esperado: 1
  FROM checkin c JOIN sede s USING (sede_id);
RESET ROLE;

\echo ''
\echo '=== PRUEBA 2: GRANT — el partner NO puede leer la tabla usuario'
SAVEPOINT p2;
SET LOCAL ROLE demo_partner;
SELECT count(*) FROM usuario;          -- esperado: ERROR permission denied
ROLLBACK TO SAVEPOINT p2;

\echo ''
\echo '=== PRUEBA 3: RLS — el usuario solo ve su propia suscripción'
SET LOCAL ROLE demo_usuario;
SELECT set_config('app.usuario_id', :'usuario_a', true);
SELECT count(*) AS suscripciones_visibles FROM suscripcion;  -- esperado: 1
RESET ROLE;

\echo ''
\echo '=== PRUEBA 4: el usuario NO puede insertar check-ins directo'
SAVEPOINT p4;
SET LOCAL ROLE demo_usuario;
INSERT INTO checkin (suscripcion_id, sede_id, fecha_hora, metodo_validacion, clave_idempotencia)
VALUES (gen_random_uuid(), gen_random_uuid(), now(), 'QR', 'fraude-1');  -- esperado: ERROR
ROLLBACK TO SAVEPOINT p4;

\echo ''
\echo '=== PRUEBA 5: ...pero SÍ mediante la función controlada (y es idempotente)'
SET LOCAL ROLE demo_usuario;
SELECT set_config('app.usuario_id', :'usuario_a', true);
SELECT registrar_checkin(:'sede_ok', 'demo-clave-001', 'QR', 40) AS checkin_1 \gset
SELECT registrar_checkin(:'sede_ok', 'demo-clave-001', 'QR', 40) AS checkin_2 \gset
RESET ROLE;
SELECT :'checkin_1' = :'checkin_2' AS reintento_devuelve_el_mismo;   -- esperado: t

\echo ''
\echo '=== PRUEBA 6: RR. HH. no ve check-ins individuales, solo la vista agregada'
SAVEPOINT p6;
SET LOCAL ROLE demo_rrhh;
SELECT count(*) FROM checkin;          -- esperado: ERROR permission denied
ROLLBACK TO SAVEPOINT p6;
SET LOCAL ROLE demo_rrhh;
SELECT set_config('app.empresa_id', :'empresa_a', true);
SELECT mes, usuarios_activos, checkins_aprobados FROM v_rrhh_uso_mensual ORDER BY mes LIMIT 3;
RESET ROLE;

\echo ''
\echo '=== PRUEBA 7: auditoría — un cambio de tarifa queda registrado'
UPDATE plan_sede SET tarifa_checkin = tarifa_checkin + 1
 WHERE sede_id = :'sede_ok' AND vigente_hasta IS NULL;
SELECT accion, entidad, datos_cambio -> 'tarifa_checkin' AS cambio
  FROM auditoria_evento ORDER BY evento_id DESC LIMIT 1;

\echo ''
\echo '=== PRUEBA 8: la auditoría no se puede alterar'
SAVEPOINT p8;
DELETE FROM auditoria_evento;          -- esperado: ERROR solo inserción (aun como superusuario)
ROLLBACK TO SAVEPOINT p8;
SELECT count(*) AS eventos_con_hash_invalido FROM verificar_auditoria();  -- esperado: 0

ROLLBACK;
