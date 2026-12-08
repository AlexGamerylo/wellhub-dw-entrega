-- Permisos por perfil: se quita todo y se da solo lo necesario.
-- Nadie tiene DELETE porque las bajas son lógicas.

SET search_path TO wellhub, public;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES    IN SCHEMA wellhub FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA wellhub FROM PUBLIC;

GRANT USAGE ON SCHEMA wellhub TO rol_admin_global, rol_finanzas, rol_partner,
      rol_rrhh_empresa, rol_usuario_app, rol_auditor, rol_backend;

-- admin
GRANT SELECT, INSERT, UPDATE ON empresa, contrato_empresa, plan, partner, sede, plan_sede
      TO rol_admin_global;
GRANT SELECT ON usuario, suscripcion, actividad, reserva, checkin,
      pago_suscripcion, pago_partner, detalle_pago_partner TO rol_admin_global;

-- finanzas (no ve datos personales de usuarios)
GRANT SELECT ON plan, plan_sede, sede, partner, suscripcion, checkin, contrato_empresa
      TO rol_finanzas;
GRANT SELECT, INSERT, UPDATE ON pago_suscripcion, pago_partner, detalle_pago_partner
      TO rol_finanzas;

-- partner (RLS filtra sus filas)
GRANT SELECT ON partner, plan, plan_sede TO rol_partner;
GRANT SELECT, UPDATE (nombre, direccion, radio_checkin_m, codigo_externo_cms, estado)
      ON sede TO rol_partner;
GRANT SELECT, INSERT, UPDATE ON actividad TO rol_partner;
GRANT SELECT ON reserva, checkin, pago_partner, detalle_pago_partner TO rol_partner;

-- RR. HH.: solo su empresa; el uso lo ve en la vista agregada
GRANT SELECT, UPDATE (nombre_comercial) ON empresa TO rol_rrhh_empresa;
GRANT SELECT ON contrato_empresa TO rol_rrhh_empresa;
GRANT SELECT, INSERT, UPDATE ON elegibilidad TO rol_rrhh_empresa;

-- usuario de la app (el check-in se hace con registrar_checkin)
GRANT SELECT ON plan, sede, plan_sede, actividad TO rol_usuario_app;
GRANT SELECT, UPDATE (nombres, apellidos) ON usuario TO rol_usuario_app;
GRANT SELECT ON suscripcion, checkin, pago_suscripcion TO rol_usuario_app;
GRANT SELECT, INSERT, UPDATE (estado, fecha_cancelacion, version) ON reserva TO rol_usuario_app;

-- auditor
GRANT SELECT ON contrato_empresa, pago_partner, detalle_pago_partner, auditoria_evento
      TO rol_auditor;

-- la auditoría no la modifica nadie
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON auditoria_evento FROM PUBLIC;
