-- Vistas para no dar acceso directo a las tablas

SET search_path TO wellhub, public;

-- RR. HH.: uso por mes, sin el detalle de cada empleado
CREATE OR REPLACE VIEW v_rrhh_uso_mensual WITH (security_barrier) AS
SELECT u.empresa_id,
       date_trunc('month', c.fecha_hora)::date AS mes,
       count(DISTINCT s.usuario_id)            AS usuarios_activos,
       count(*)                                AS checkins_aprobados
FROM checkin c
JOIN suscripcion s ON s.suscripcion_id = c.suscripcion_id
JOIN usuario u     ON u.usuario_id     = s.usuario_id
WHERE c.estado IN ('APROBADO','LIQUIDADO')
  AND u.empresa_id = app_empresa()
GROUP BY u.empresa_id, date_trunc('month', c.fecha_hora);

GRANT SELECT ON v_rrhh_uso_mensual TO rol_rrhh_empresa;

-- Auditor: usuarios sin nombre ni correo
CREATE OR REPLACE VIEW v_auditor_usuario WITH (security_barrier) AS
SELECT encode(sha256(convert_to(usuario_id::text, 'UTF8')), 'hex') AS usuario_seudonimo,
       empresa_id, tipo_usuario, estado_elegibilidad, pais_registro,
       date_trunc('month', fecha_alta)::date AS mes_alta
FROM usuario;

GRANT SELECT ON v_auditor_usuario TO rol_auditor;

-- Partner: visitas de sus sedes sin datos personales
CREATE OR REPLACE VIEW v_partner_visitas WITH (security_barrier) AS
SELECT c.checkin_id, c.fecha_hora, c.estado, c.metodo_validacion,
       se.sede_id, se.nombre AS sede, p.codigo AS plan
FROM checkin c
JOIN sede se       ON se.sede_id       = c.sede_id
JOIN suscripcion s ON s.suscripcion_id = c.suscripcion_id
JOIN plan p        ON p.plan_id        = s.plan_id
WHERE se.partner_id = app_partner();

GRANT SELECT ON v_partner_visitas TO rol_partner;
