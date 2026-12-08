-- Seguridad por fila (RLS): cada perfil ve solo sus filas

SET search_path TO wellhub, public;

-- Contexto de la sesión (lo pone el backend)
CREATE OR REPLACE FUNCTION app_usuario() RETURNS UUID
LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('app.usuario_id', true), '')::uuid $$;

CREATE OR REPLACE FUNCTION app_partner() RETURNS UUID
LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('app.partner_id', true), '')::uuid $$;

CREATE OR REPLACE FUNCTION app_empresa() RETURNS UUID
LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('app.empresa_id', true), '')::uuid $$;

GRANT EXECUTE ON FUNCTION app_usuario(), app_partner(), app_empresa() TO PUBLIC;

-- Activar RLS
ALTER TABLE empresa              ENABLE ROW LEVEL SECURITY;
ALTER TABLE contrato_empresa     ENABLE ROW LEVEL SECURITY;
ALTER TABLE elegibilidad         ENABLE ROW LEVEL SECURITY;
ALTER TABLE usuario              ENABLE ROW LEVEL SECURITY;
ALTER TABLE suscripcion          ENABLE ROW LEVEL SECURITY;
ALTER TABLE sede                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE actividad            ENABLE ROW LEVEL SECURITY;
ALTER TABLE reserva              ENABLE ROW LEVEL SECURITY;
ALTER TABLE checkin              ENABLE ROW LEVEL SECURITY;
ALTER TABLE pago_suscripcion     ENABLE ROW LEVEL SECURITY;
ALTER TABLE pago_partner         ENABLE ROW LEVEL SECURITY;
ALTER TABLE detalle_pago_partner ENABLE ROW LEVEL SECURITY;

-- Admin, finanzas y auditor ven todas las filas
DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['empresa','contrato_empresa','usuario','suscripcion','sede',
                             'actividad','reserva','checkin','pago_suscripcion',
                             'pago_partner','detalle_pago_partner'] LOOP
        EXECUTE format('CREATE POLICY p_interno ON %I TO rol_admin_global, rol_finanzas, rol_auditor
                        USING (true) WITH CHECK (true)', t);
    END LOOP;
END $$;

-- Usuario: solo lo suyo
CREATE POLICY p_usuario_propio ON usuario TO rol_usuario_app
    USING (usuario_id = app_usuario());

CREATE POLICY p_usuario_suscripcion ON suscripcion TO rol_usuario_app
    USING (usuario_id = app_usuario());

CREATE POLICY p_usuario_pagos ON pago_suscripcion TO rol_usuario_app
    USING (EXISTS (SELECT 1 FROM suscripcion s
                   WHERE s.suscripcion_id = pago_suscripcion.suscripcion_id
                     AND s.usuario_id = app_usuario()));

CREATE POLICY p_usuario_reserva ON reserva TO rol_usuario_app
    USING (usuario_id = app_usuario())
    WITH CHECK (usuario_id = app_usuario());

CREATE POLICY p_usuario_checkin ON checkin FOR SELECT TO rol_usuario_app
    USING (EXISTS (SELECT 1 FROM suscripcion s
                   WHERE s.suscripcion_id = checkin.suscripcion_id
                     AND s.usuario_id = app_usuario()));

-- Sedes y actividades activas las ve cualquiera
CREATE POLICY p_usuario_sede_catalogo ON sede FOR SELECT TO rol_usuario_app
    USING (estado = 'ACTIVA');
CREATE POLICY p_usuario_actividad_catalogo ON actividad FOR SELECT TO rol_usuario_app
    USING (estado = 'PROGRAMADA');

-- Partner: sus sedes y lo que pasa en ellas
CREATE POLICY p_partner_sede ON sede TO rol_partner
    USING (partner_id = app_partner())
    WITH CHECK (partner_id = app_partner());

CREATE POLICY p_partner_actividad ON actividad TO rol_partner
    USING (EXISTS (SELECT 1 FROM sede s WHERE s.sede_id = actividad.sede_id
                                          AND s.partner_id = app_partner()))
    WITH CHECK (EXISTS (SELECT 1 FROM sede s WHERE s.sede_id = actividad.sede_id
                                               AND s.partner_id = app_partner()));

CREATE POLICY p_partner_reserva ON reserva FOR SELECT TO rol_partner
    USING (EXISTS (SELECT 1 FROM actividad a JOIN sede s ON s.sede_id = a.sede_id
                   WHERE a.actividad_id = reserva.actividad_id
                     AND s.partner_id = app_partner()));

CREATE POLICY p_partner_checkin ON checkin FOR SELECT TO rol_partner
    USING (EXISTS (SELECT 1 FROM sede s WHERE s.sede_id = checkin.sede_id
                                          AND s.partner_id = app_partner()));

CREATE POLICY p_partner_pago ON pago_partner FOR SELECT TO rol_partner
    USING (partner_id = app_partner());

CREATE POLICY p_partner_detalle ON detalle_pago_partner FOR SELECT TO rol_partner
    USING (EXISTS (SELECT 1 FROM pago_partner p
                   WHERE p.pago_partner_id = detalle_pago_partner.pago_partner_id
                     AND p.partner_id = app_partner()));

-- RR. HH.: solo su empresa
CREATE POLICY p_rrhh_empresa ON empresa TO rol_rrhh_empresa
    USING (empresa_id = app_empresa());

CREATE POLICY p_rrhh_contrato ON contrato_empresa FOR SELECT TO rol_rrhh_empresa
    USING (empresa_id = app_empresa());

CREATE POLICY p_rrhh_elegibilidad ON elegibilidad TO rol_rrhh_empresa
    USING (empresa_id = app_empresa())
    WITH CHECK (empresa_id = app_empresa());
