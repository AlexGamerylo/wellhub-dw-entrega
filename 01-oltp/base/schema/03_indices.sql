-- Índices sobre las FK (PostgreSQL no los crea solo)

SET search_path TO wellhub, public;

CREATE INDEX ix_contrato_empresa     ON contrato_empresa (empresa_id);
CREATE INDEX ix_usuario_empresa      ON usuario (empresa_id);
CREATE INDEX ix_usuario_titular      ON usuario (titular_id) WHERE titular_id IS NOT NULL;
CREATE INDEX ix_suscripcion_usuario  ON suscripcion (usuario_id);
CREATE INDEX ix_suscripcion_plan     ON suscripcion (plan_id);
CREATE INDEX ix_sede_partner         ON sede (partner_id);
CREATE INDEX ix_plan_sede_sede       ON plan_sede (sede_id);
CREATE INDEX ix_actividad_sede       ON actividad (sede_id, inicio);
CREATE INDEX ix_reserva_actividad    ON reserva (actividad_id);
CREATE INDEX ix_checkin_suscripcion  ON checkin (suscripcion_id);
CREATE INDEX ix_pago_susc_susc       ON pago_suscripcion (suscripcion_id);
CREATE INDEX ix_detalle_pago_partner ON detalle_pago_partner (pago_partner_id);
