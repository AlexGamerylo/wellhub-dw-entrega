-- Upsert por identificador de origen. Los cambios de estado se reflejan al recargar.

CREATE OR REPLACE FUNCTION etl.cargar_fact_checkin()
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
    -- Validar el grano antes de modificar particiones. Una sola lectura del lote.
    CREATE TEMP TABLE lote_checkin (LIKE dw.fact_checkin, PRIMARY KEY (checkin_id)) ON COMMIT DROP;
    INSERT INTO pg_temp.lote_checkin (tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key, estado_checkin_key, checkin_id, hora, cantidad, es_aprobado, distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd)
    SELECT COALESCE(tiempo.tiempo_key,-1), COALESCE(usuario.usuario_key,-1),
        COALESCE(empresa.empresa_key,-1), COALESCE(contrato.contrato_key,-1),
        COALESCE(plan.plan_key,-1), COALESCE(sede.sede_key,-1), COALESCE(e.estado_checkin_key,-1),
        c.checkin_id, c.hora, 1, (c.estado IN ('APROBADO','LIQUIDADO'))::int,
        c.distancia_sede_m, c.minutos_confirmacion, c.tarifa_aplicada_usd,
        CASE WHEN c.estado IN ('APROBADO','LIQUIDADO') THEN c.tarifa_aplicada_usd ELSE 0 END
    FROM staging.v_checkin c
    JOIN staging.stg_suscripcion su ON su.suscripcion_id::uuid=c.suscripcion_id
    JOIN staging.stg_usuario u ON u.usuario_id=su.usuario_id
    LEFT JOIN staging.v_empresa_mapa em ON em.empresa_id=u.empresa_id::uuid
    LEFT JOIN dw.dim_tiempo tiempo ON tiempo.tiempo_key = TO_CHAR(c.fecha_local,'YYYYMMDD')::int
    LEFT JOIN dw.dim_usuario usuario ON usuario.usuario_id = u.usuario_id::uuid AND c.fecha_local BETWEEN usuario.fecha_inicio AND usuario.fecha_fin
    LEFT JOIN dw.dim_empresa empresa ON empresa.empresa_id = em.empresa_canonica AND c.fecha_local BETWEEN empresa.fecha_inicio AND empresa.fecha_fin
    LEFT JOIN dw.dim_contrato contrato ON contrato.contrato_id = su.contrato_id::uuid
    LEFT JOIN dw.dim_plan plan ON plan.plan_id = su.plan_id::uuid AND c.fecha_local BETWEEN plan.fecha_inicio AND plan.fecha_fin
    LEFT JOIN dw.dim_sede sede ON sede.sede_id = c.sede_id AND c.fecha_local BETWEEN sede.fecha_inicio AND sede.fecha_fin
    LEFT JOIN dw.dim_estado_checkin e ON e.estado=c.estado AND e.metodo_validacion=c.metodo_validacion
        AND e.con_reserva = CASE WHEN c.reserva_id IS NOT NULL THEN 'Sí' ELSE 'No' END;

    -- Serializar escrituras sin impedir las consultas del dashboard.
    LOCK TABLE dw.fact_checkin IN SHARE ROW EXCLUSIVE MODE;
    DELETE FROM dw.fact_checkin d USING pg_temp.lote_checkin l
    WHERE d.checkin_id = l.checkin_id AND d.tiempo_key <> l.tiempo_key;

    INSERT INTO dw.fact_checkin AS d (tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key, estado_checkin_key, checkin_id, hora, cantidad, es_aprobado, distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd)
    SELECT tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key, estado_checkin_key, checkin_id, hora, cantidad, es_aprobado, distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd FROM pg_temp.lote_checkin
    ON CONFLICT (checkin_id, tiempo_key) DO UPDATE SET
        usuario_key=EXCLUDED.usuario_key,
        empresa_key=EXCLUDED.empresa_key,
        contrato_key=EXCLUDED.contrato_key,
        plan_key=EXCLUDED.plan_key,
        sede_key=EXCLUDED.sede_key,
        estado_checkin_key=EXCLUDED.estado_checkin_key,
        hora=EXCLUDED.hora,
        cantidad=EXCLUDED.cantidad,
        es_aprobado=EXCLUDED.es_aprobado,
        distancia_sede_m=EXCLUDED.distancia_sede_m,
        minutos_confirmacion=EXCLUDED.minutos_confirmacion,
        tarifa_aplicada_usd=EXCLUDED.tarifa_aplicada_usd,
        importe_partner_usd=EXCLUDED.importe_partner_usd
    WHERE (d.tiempo_key, d.usuario_key, d.empresa_key, d.contrato_key, d.plan_key, d.sede_key, d.estado_checkin_key, d.hora, d.cantidad, d.es_aprobado, d.distancia_sede_m, d.minutos_confirmacion, d.tarifa_aplicada_usd, d.importe_partner_usd)
        IS DISTINCT FROM (EXCLUDED.tiempo_key, EXCLUDED.usuario_key, EXCLUDED.empresa_key, EXCLUDED.contrato_key, EXCLUDED.plan_key, EXCLUDED.sede_key, EXCLUDED.estado_checkin_key, EXCLUDED.hora, EXCLUDED.cantidad, EXCLUDED.es_aprobado, EXCLUDED.distancia_sede_m, EXCLUDED.minutos_confirmacion, EXCLUDED.tarifa_aplicada_usd, EXCLUDED.importe_partner_usd);
    GET DIAGNOSTICS n=ROW_COUNT;
    DROP TABLE pg_temp.lote_checkin;
    -- Un check-in previamente cargado puede reclasificarse si llega el original tardío.
    DELETE FROM dw.fact_checkin d USING staging.v_checkin_clasificado c
    WHERE c.es_reintento AND d.checkin_id=c.checkin_id::uuid;
    RETURN n;
END;
$$;

CREATE OR REPLACE FUNCTION etl.cargar_fact_cobro()
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
    IF EXISTS (
        SELECT 1 FROM staging.stg_pago_suscripcion p
        JOIN staging.stg_suscripcion s USING (suscripcion_id)
        WHERE p.estado='APROBADO' AND (
            staging.tasa_usd(p.moneda,(p.fecha_creacion::timestamptz AT TIME ZONE 'UTC')::date) IS NULL
            OR (s.subsidio_empresa::numeric <> 0 AND
                staging.tasa_usd(s.moneda,(p.fecha_creacion::timestamptz AT TIME ZONE 'UTC')::date) IS NULL))
    ) THEN RAISE EXCEPTION 'Falta tasa USD para un cobro aprobado'; END IF;
    INSERT INTO dw.fact_cobro AS d (tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, pago_usuario_id, estado_cobro, es_aprobado, importe_usuario_usd, subsidio_empresa_usd, ingreso_total_usd)
    SELECT COALESCE(tiempo.tiempo_key,-1), COALESCE(usuario.usuario_key,-1),
        COALESCE(empresa.empresa_key,-1), COALESCE(contrato.contrato_key,-1), COALESCE(plan.plan_key,-1),
        p.pago_usuario_id::uuid, p.estado, (p.estado='APROBADO')::int,
        usd.usuario, usd.empresa, usd.usuario + usd.empresa
    FROM staging.stg_pago_suscripcion p
    JOIN staging.stg_suscripcion su USING (suscripcion_id)
    JOIN staging.stg_usuario u ON u.usuario_id=su.usuario_id
    LEFT JOIN staging.v_empresa_mapa em ON em.empresa_id=u.empresa_id::uuid
    CROSS JOIN LATERAL (SELECT (p.fecha_creacion::timestamptz AT TIME ZONE 'UTC')::date AS fecha) f
    CROSS JOIN LATERAL (SELECT
        CASE WHEN p.estado='APROBADO' THEN ROUND(p.importe::numeric * staging.tasa_usd(p.moneda,f.fecha),2)
             ELSE 0 END AS usuario,
        CASE WHEN p.estado='APROBADO' AND su.subsidio_empresa::numeric <> 0
             THEN ROUND(su.subsidio_empresa::numeric * staging.tasa_usd(su.moneda,f.fecha),2)
             ELSE 0 END AS empresa) usd
    LEFT JOIN dw.dim_tiempo tiempo ON tiempo.tiempo_key = TO_CHAR(f.fecha,'YYYYMMDD')::int
    LEFT JOIN dw.dim_usuario usuario ON usuario.usuario_id = u.usuario_id::uuid AND f.fecha BETWEEN usuario.fecha_inicio AND usuario.fecha_fin
    LEFT JOIN dw.dim_empresa empresa ON empresa.empresa_id = em.empresa_canonica AND f.fecha BETWEEN empresa.fecha_inicio AND empresa.fecha_fin
    LEFT JOIN dw.dim_contrato contrato ON contrato.contrato_id = su.contrato_id::uuid
    LEFT JOIN dw.dim_plan plan ON plan.plan_id = su.plan_id::uuid AND f.fecha BETWEEN plan.fecha_inicio AND plan.fecha_fin
    ON CONFLICT (pago_usuario_id) DO UPDATE SET
        tiempo_key=EXCLUDED.tiempo_key,
        usuario_key=EXCLUDED.usuario_key,
        empresa_key=EXCLUDED.empresa_key,
        contrato_key=EXCLUDED.contrato_key,
        plan_key=EXCLUDED.plan_key,
        estado_cobro=EXCLUDED.estado_cobro,
        es_aprobado=EXCLUDED.es_aprobado,
        importe_usuario_usd=EXCLUDED.importe_usuario_usd,
        subsidio_empresa_usd=EXCLUDED.subsidio_empresa_usd,
        ingreso_total_usd=EXCLUDED.ingreso_total_usd
    WHERE (d.tiempo_key, d.usuario_key, d.empresa_key, d.contrato_key, d.plan_key, d.estado_cobro, d.es_aprobado, d.importe_usuario_usd, d.subsidio_empresa_usd, d.ingreso_total_usd)
        IS DISTINCT FROM (EXCLUDED.tiempo_key, EXCLUDED.usuario_key, EXCLUDED.empresa_key, EXCLUDED.contrato_key, EXCLUDED.plan_key, EXCLUDED.estado_cobro, EXCLUDED.es_aprobado, EXCLUDED.importe_usuario_usd, EXCLUDED.subsidio_empresa_usd, EXCLUDED.ingreso_total_usd);
    GET DIAGNOSTICS n=ROW_COUNT;
    RETURN n;
END;
$$;

CREATE OR REPLACE FUNCTION etl.cargar_fact_reserva()
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
    INSERT INTO dw.fact_reserva AS d (tiempo_key, usuario_key, empresa_key, sede_key, actividad_key, estado_reserva_key, reserva_id, actividad_id, hora_clase, cantidad, es_cancelada, es_utilizada, horas_anticipacion, capacidad_clase)
    SELECT COALESCE(tiempo.tiempo_key,-1), COALESCE(usuario.usuario_key,-1),
        COALESCE(empresa.empresa_key,-1), COALESCE(sede.sede_key,-1),
        COALESCE(act.actividad_key,-1), COALESCE(e.estado_reserva_key,-1),
        r.reserva_id::uuid, a.actividad_id, EXTRACT(HOUR FROM a.inicio_local)::smallint, 1,
        (r.estado='CANCELADA')::int, (r.estado='UTILIZADA')::int,
        EXTRACT(EPOCH FROM (a.inicio - r.fecha_reserva::timestamptz))/3600, a.capacidad
    FROM staging.stg_reserva r
    JOIN staging.v_actividad a ON a.actividad_id=r.actividad_id::uuid
    JOIN staging.stg_usuario u USING (usuario_id)
    LEFT JOIN staging.v_empresa_mapa em ON em.empresa_id=u.empresa_id::uuid
    LEFT JOIN dw.dim_tiempo tiempo ON tiempo.tiempo_key = TO_CHAR(a.inicio_local::date,'YYYYMMDD')::int
    LEFT JOIN dw.dim_usuario usuario ON usuario.usuario_id = u.usuario_id::uuid AND a.inicio_local::date BETWEEN usuario.fecha_inicio AND usuario.fecha_fin
    LEFT JOIN dw.dim_empresa empresa ON empresa.empresa_id = em.empresa_canonica AND a.inicio_local::date BETWEEN empresa.fecha_inicio AND empresa.fecha_fin
    LEFT JOIN dw.dim_sede sede ON sede.sede_id = a.sede_id AND a.inicio_local::date BETWEEN sede.fecha_inicio AND sede.fecha_fin
    LEFT JOIN dw.dim_actividad act USING (nombre_actividad)
    LEFT JOIN dw.dim_estado_reserva e ON e.estado=r.estado AND e.origen=r.origen
    ON CONFLICT (reserva_id) DO UPDATE SET
        tiempo_key=EXCLUDED.tiempo_key,
        usuario_key=EXCLUDED.usuario_key,
        empresa_key=EXCLUDED.empresa_key,
        sede_key=EXCLUDED.sede_key,
        actividad_key=EXCLUDED.actividad_key,
        estado_reserva_key=EXCLUDED.estado_reserva_key,
        actividad_id=EXCLUDED.actividad_id,
        hora_clase=EXCLUDED.hora_clase,
        cantidad=EXCLUDED.cantidad,
        es_cancelada=EXCLUDED.es_cancelada,
        es_utilizada=EXCLUDED.es_utilizada,
        horas_anticipacion=EXCLUDED.horas_anticipacion,
        capacidad_clase=EXCLUDED.capacidad_clase
    WHERE (d.tiempo_key, d.usuario_key, d.empresa_key, d.sede_key, d.actividad_key, d.estado_reserva_key, d.actividad_id, d.hora_clase, d.cantidad, d.es_cancelada, d.es_utilizada, d.horas_anticipacion, d.capacidad_clase)
        IS DISTINCT FROM (EXCLUDED.tiempo_key, EXCLUDED.usuario_key, EXCLUDED.empresa_key, EXCLUDED.sede_key, EXCLUDED.actividad_key, EXCLUDED.estado_reserva_key, EXCLUDED.actividad_id, EXCLUDED.hora_clase, EXCLUDED.cantidad, EXCLUDED.es_cancelada, EXCLUDED.es_utilizada, EXCLUDED.horas_anticipacion, EXCLUDED.capacidad_clase);
    GET DIAGNOSTICS n=ROW_COUNT;
    RETURN n;
END;
$$;
