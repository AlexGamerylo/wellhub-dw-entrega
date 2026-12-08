-- Crear y confirmar check-ins solo por estas funciones

SET search_path TO wellhub, public;

-- La llama la app cuando el usuario llega a la sede
CREATE OR REPLACE FUNCTION registrar_checkin(
    p_sede_id            UUID,
    p_clave_idempotencia VARCHAR,
    p_metodo             VARCHAR,
    p_distancia_m        INTEGER,
    p_hash_dispositivo   VARCHAR DEFAULT NULL
) RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = wellhub, public
AS $$
DECLARE
    v_usuario    UUID := app_usuario();
    v_existente  UUID;
    v_susc       suscripcion%ROWTYPE;
    v_sede       sede%ROWTYPE;
    v_fecha_loc  DATE;
    v_limite     SMALLINT;
    v_hoy        INTEGER;
    v_id         UUID;
BEGIN
    IF v_usuario IS NULL THEN
        RAISE EXCEPTION 'Sesión sin usuario (app.usuario_id no definido)';
    END IF;

    -- si la app reintenta, se devuelve el mismo check-in
    SELECT checkin_id INTO v_existente FROM checkin WHERE clave_idempotencia = p_clave_idempotencia;
    IF FOUND THEN RETURN v_existente; END IF;

    SELECT * INTO v_susc FROM suscripcion
     WHERE usuario_id = v_usuario AND estado = 'ACTIVA'
     ORDER BY fecha_inicio DESC LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'El usuario no tiene una suscripción activa'; END IF;

    SELECT * INTO v_sede FROM sede WHERE sede_id = p_sede_id AND estado = 'ACTIVA';
    IF NOT FOUND THEN RAISE EXCEPTION 'Sede inexistente o inactiva'; END IF;

    -- la fecha se toma en la hora local de la sede
    v_fecha_loc := (now() AT TIME ZONE v_sede.zona_horaria)::date;

    SELECT limite_diario INTO v_limite FROM plan_sede
     WHERE plan_id = v_susc.plan_id AND sede_id = p_sede_id AND estado = 'ACTIVA'
       AND v_fecha_loc >= vigente_desde
       AND (vigente_hasta IS NULL OR v_fecha_loc <= vigente_hasta);
    IF NOT FOUND THEN RAISE EXCEPTION 'El plan del usuario no incluye esta sede'; END IF;

    SELECT count(*) INTO v_hoy FROM checkin
     WHERE suscripcion_id = v_susc.suscripcion_id AND sede_id = p_sede_id
       AND estado IN ('PENDIENTE','APROBADO','LIQUIDADO')
       AND fecha_hora >= (v_fecha_loc::timestamp AT TIME ZONE v_sede.zona_horaria)
       AND fecha_hora <  ((v_fecha_loc + 1)::timestamp AT TIME ZONE v_sede.zona_horaria);

    INSERT INTO checkin (suscripcion_id, sede_id, fecha_hora, estado, metodo_validacion,
                         distancia_sede_m, hash_dispositivo, clave_idempotencia, motivo_rechazo)
    VALUES (v_susc.suscripcion_id, p_sede_id, now(),
            CASE WHEN p_distancia_m > v_sede.radio_checkin_m OR v_hoy >= v_limite
                 THEN 'RECHAZADO' ELSE 'PENDIENTE' END,
            p_metodo, p_distancia_m, p_hash_dispositivo, p_clave_idempotencia,
            CASE WHEN p_distancia_m > v_sede.radio_checkin_m THEN 'Fuera del radio de la sede'
                 WHEN v_hoy >= v_limite THEN 'Límite diario de visitas alcanzado' END)
    RETURNING checkin_id INTO v_id;

    RETURN v_id;
END $$;

-- La llama el partner desde recepción o su sistema
CREATE OR REPLACE FUNCTION confirmar_checkin(p_checkin_id UUID) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = wellhub, public
AS $$
BEGIN
    UPDATE checkin c
       SET estado = 'APROBADO', confirmado_partner_en = now()
      FROM sede s
     WHERE c.checkin_id = p_checkin_id
       AND s.sede_id = c.sede_id
       AND s.partner_id = app_partner()
       AND c.estado = 'PENDIENTE';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Check-in inexistente, ya procesado o de otra sede';
    END IF;
END $$;

REVOKE ALL ON FUNCTION registrar_checkin(UUID, VARCHAR, VARCHAR, INTEGER, VARCHAR) FROM PUBLIC;
REVOKE ALL ON FUNCTION confirmar_checkin(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION registrar_checkin(UUID, VARCHAR, VARCHAR, INTEGER, VARCHAR) TO rol_usuario_app;
GRANT EXECUTE ON FUNCTION confirmar_checkin(UUID) TO rol_partner;
