-- Las dimensiones y los tres hechos se publican en una sola transacción.
CREATE OR REPLACE FUNCTION etl.procesar_corrida(p_fecha DATE)
RETURNS BIGINT LANGUAGE plpgsql AS $$
DECLARE
    v_id BIGINT;
    v_checkin BIGINT;
    v_cobro BIGINT;
    v_reserva BIGINT;
BEGIN
    SELECT ejecucion_id INTO STRICT v_id
    FROM etl.ejecucion WHERE estado='EN_CURSO' FOR UPDATE;

    PERFORM etl.cargar_dimensiones(p_fecha);

    INSERT INTO etl.rechazo (ejecucion_id, tabla, id_origen, regla, motivo)
    SELECT v_id, 'fact_checkin', checkin_id::uuid, 'S6',
        'Reintento consecutivo en menos de dos minutos'
    FROM staging.v_checkin_clasificado WHERE es_reintento;

    v_checkin := etl.cargar_fact_checkin();
    v_cobro := etl.cargar_fact_cobro();
    v_reserva := etl.cargar_fact_reserva();

    -- Comprobar cobertura por identificador para el lote, también en recargas.
    IF EXISTS (SELECT checkin_id::uuid FROM staging.stg_checkin
               EXCEPT SELECT checkin_id FROM dw.fact_checkin
               EXCEPT SELECT id_origen FROM etl.rechazo WHERE ejecucion_id=v_id AND regla='S6')
       OR EXISTS (SELECT pago_usuario_id::uuid FROM staging.stg_pago_suscripcion
                  EXCEPT SELECT pago_usuario_id FROM dw.fact_cobro)
       OR EXISTS (SELECT reserva_id::uuid FROM staging.stg_reserva
                  EXCEPT SELECT reserva_id FROM dw.fact_reserva)
    THEN RAISE EXCEPTION 'Hay filas del lote sin hecho o rechazo'; END IF;

    INSERT INTO etl.medicion (ejecucion_id, tabla, leidas, cargadas, rechazadas)
    VALUES
        (v_id, 'fact_checkin', (SELECT COUNT(*) FROM staging.stg_checkin), v_checkin,
         (SELECT COUNT(*) FROM etl.rechazo WHERE ejecucion_id=v_id AND tabla='fact_checkin')),
        (v_id, 'fact_cobro', (SELECT COUNT(*) FROM staging.stg_pago_suscripcion), v_cobro, 0),
        (v_id, 'fact_reserva', (SELECT COUNT(*) FROM staging.stg_reserva), v_reserva, 0);

    UPDATE etl.ejecucion SET
        ultimo_checkin=(SELECT MAX(fecha_hora::TIMESTAMPTZ) FROM staging.stg_checkin),
        filas_leidas=(SELECT SUM(leidas) FROM etl.medicion WHERE ejecucion_id=v_id),
        filas_cargadas=v_checkin+v_cobro+v_reserva,
        filas_rechazadas=(SELECT COUNT(*) FROM etl.rechazo WHERE ejecucion_id=v_id)
    WHERE ejecucion_id=v_id;
    RETURN v_id;
END;
$$;
