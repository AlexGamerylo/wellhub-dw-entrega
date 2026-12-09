-- Cargar dimensiones según el contrato v1. Ejecutar en una transacción por corrida.
CREATE SCHEMA IF NOT EXISTS etl;

CREATE OR REPLACE FUNCTION etl.cargar_dimensiones(p_fecha DATE)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
    IF p_fecha IS NULL THEN RAISE EXCEPTION 'Se requiere fecha efectiva'; END IF;

    INSERT INTO dw.dim_tiempo (tiempo_key, fecha, dia, dia_semana, nombre_dia, es_fin_semana,
        es_feriado, nombre_feriado, semana_anio, mes, nombre_mes, anio_mes, trimestre,
        nombre_trimestre, semestre, anio)
    SELECT TO_CHAR(d,'YYYYMMDD')::int, d::date, EXTRACT(DAY FROM d)::smallint,
        EXTRACT(ISODOW FROM d)::smallint,
        (ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[EXTRACT(ISODOW FROM d)::int],
        EXTRACT(ISODOW FROM d) >= 6, f.nombre IS NOT NULL, f.nombre, EXTRACT(WEEK FROM d)::smallint,
        EXTRACT(MONTH FROM d)::smallint,
        (ARRAY['enero','febrero','marzo','abril','mayo','junio','julio','agosto',
            'septiembre','octubre','noviembre','diciembre'])[EXTRACT(MONTH FROM d)::int],
        TO_CHAR(d,'YYYY-MM'), EXTRACT(QUARTER FROM d)::smallint, TO_CHAR(d,'YYYY-"T"Q'),
        CASE WHEN EXTRACT(MONTH FROM d) <= 6 THEN 1 ELSE 2 END, EXTRACT(YEAR FROM d)::smallint
    FROM GENERATE_SERIES(TIMESTAMP '2024-01-01', TIMESTAMP '2027-12-31', INTERVAL '1 day') g(d)
    LEFT JOIN (SELECT fecha::date, MIN(nombre) AS nombre FROM staging.stg_feriados GROUP BY 1) f
        ON f.fecha = d::date
    ON CONFLICT (tiempo_key) DO UPDATE SET es_feriado=EXCLUDED.es_feriado,
        nombre_feriado=EXCLUDED.nombre_feriado;

    CREATE TEMP TABLE tmp_empresa ON COMMIT DROP AS
    SELECT e.empresa_id, e.nombre_comercial, e.identificacion_fiscal, e.pais_codigo,
    u.pais, e.estado, (e.fecha_alta AT TIME ZONE 'UTC')::date AS fecha_alta,
    CASE WHEN COALESCE(n.total,0) <= 50 THEN 'Hasta 50'
         WHEN n.total <= 150 THEN '51 a 150' WHEN n.total <= 300 THEN '151 a 300'
         ELSE 'Más de 300' END AS rango_tamano
FROM staging.v_empresa e
LEFT JOIN (SELECT pais_codigo, MIN(pais) AS pais FROM staging.v_ubicacion GROUP BY pais_codigo) u USING (pais_codigo)
LEFT JOIN (SELECT m.empresa_canonica, COUNT(*) AS total FROM staging.stg_usuario s
    JOIN staging.v_empresa_mapa m ON m.empresa_id = s.empresa_id::uuid
    WHERE s.tipo_usuario = 'EMPLEADO' GROUP BY m.empresa_canonica) n ON n.empresa_canonica=e.empresa_id;

    IF EXISTS (SELECT 1 FROM dw.dim_empresa d JOIN tmp_empresa s USING (empresa_id)
        WHERE d.es_actual AND d.fecha_inicio > p_fecha) THEN
        RAISE EXCEPTION 'La fecha efectiva es anterior a la versión vigente de empresa';
    END IF;

    UPDATE dw.dim_empresa d SET es_actual=FALSE, fecha_fin=p_fecha-1
    FROM tmp_empresa s WHERE d.empresa_id=s.empresa_id AND d.es_actual
        AND d.fecha_inicio < p_fecha AND (d.estado IS DISTINCT FROM s.estado);

    UPDATE dw.dim_empresa d SET nombre_comercial=s.nombre_comercial, identificacion_fiscal=s.identificacion_fiscal, pais_codigo=s.pais_codigo, pais=s.pais, estado=s.estado, fecha_alta=s.fecha_alta, rango_tamano=s.rango_tamano
    FROM tmp_empresa s WHERE d.empresa_id=s.empresa_id AND d.es_actual;

    INSERT INTO dw.dim_empresa (empresa_id, nombre_comercial, identificacion_fiscal, pais_codigo, pais, estado, fecha_alta, rango_tamano, fecha_inicio, fecha_fin, es_actual, version)
    SELECT s.empresa_id, s.nombre_comercial, s.identificacion_fiscal, s.pais_codigo, s.pais, s.estado, s.fecha_alta, s.rango_tamano,
        CASE WHEN h.version IS NULL THEN DATE '2024-01-01' ELSE p_fecha END,
        DATE '9999-12-31', TRUE, COALESCE(h.version,0)+1
    FROM tmp_empresa s
    LEFT JOIN (SELECT empresa_id, MAX(version) AS version FROM dw.dim_empresa GROUP BY empresa_id) h
        ON h.empresa_id=s.empresa_id
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_empresa d WHERE d.empresa_id=s.empresa_id AND d.es_actual);

    CREATE TEMP TABLE tmp_usuario ON COMMIT DROP AS
    SELECT usuario_id::uuid, tipo_usuario, UPPER(BTRIM(pais_registro)) AS pais_registro,
    estado_elegibilidad, (fecha_alta::timestamptz AT TIME ZONE 'UTC')::date AS fecha_alta,
    TO_CHAR(fecha_alta::timestamptz AT TIME ZONE 'UTC','YYYY-MM') AS cohorte_alta
FROM staging.stg_usuario;

    IF EXISTS (SELECT 1 FROM dw.dim_usuario d JOIN tmp_usuario s USING (usuario_id)
        WHERE d.es_actual AND d.fecha_inicio > p_fecha) THEN
        RAISE EXCEPTION 'La fecha efectiva es anterior a la versión vigente de usuario';
    END IF;

    UPDATE dw.dim_usuario d SET es_actual=FALSE, fecha_fin=p_fecha-1
    FROM tmp_usuario s WHERE d.usuario_id=s.usuario_id AND d.es_actual
        AND d.fecha_inicio < p_fecha AND (d.estado_elegibilidad IS DISTINCT FROM s.estado_elegibilidad);

    UPDATE dw.dim_usuario d SET tipo_usuario=s.tipo_usuario, pais_registro=s.pais_registro, estado_elegibilidad=s.estado_elegibilidad, fecha_alta=s.fecha_alta, cohorte_alta=s.cohorte_alta
    FROM tmp_usuario s WHERE d.usuario_id=s.usuario_id AND d.es_actual;

    INSERT INTO dw.dim_usuario (usuario_id, tipo_usuario, pais_registro, estado_elegibilidad, fecha_alta, cohorte_alta, fecha_inicio, fecha_fin, es_actual, version)
    SELECT s.usuario_id, s.tipo_usuario, s.pais_registro, s.estado_elegibilidad, s.fecha_alta, s.cohorte_alta,
        CASE WHEN h.version IS NULL THEN DATE '2024-01-01' ELSE p_fecha END,
        DATE '9999-12-31', TRUE, COALESCE(h.version,0)+1
    FROM tmp_usuario s
    LEFT JOIN (SELECT usuario_id, MAX(version) AS version FROM dw.dim_usuario GROUP BY usuario_id) h
        ON h.usuario_id=s.usuario_id
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_usuario d WHERE d.usuario_id=s.usuario_id AND d.es_actual);

    CREATE TEMP TABLE tmp_plan ON COMMIT DROP AS
    SELECT plan_id::uuid, codigo, nombre, nivel::smallint,
    ROUND(precio_base::numeric * staging.tasa_usd(moneda, p_fecha), 2) AS precio_base,
    periodicidad, estado FROM staging.stg_plan;
    IF EXISTS (SELECT 1 FROM tmp_plan WHERE precio_base IS NULL) THEN
        RAISE EXCEPTION 'Falta tasa USD mensual para planes';
    END IF;

    IF EXISTS (SELECT 1 FROM dw.dim_plan d JOIN tmp_plan s USING (plan_id)
        WHERE d.es_actual AND d.fecha_inicio > p_fecha) THEN
        RAISE EXCEPTION 'La fecha efectiva es anterior a la versión vigente de plan';
    END IF;

    UPDATE dw.dim_plan d SET es_actual=FALSE, fecha_fin=p_fecha-1
    FROM tmp_plan s WHERE d.plan_id=s.plan_id AND d.es_actual
        AND d.fecha_inicio < p_fecha AND (d.precio_base IS DISTINCT FROM s.precio_base OR d.estado IS DISTINCT FROM s.estado);

    UPDATE dw.dim_plan d SET codigo=s.codigo, nombre=s.nombre, nivel=s.nivel, precio_base=s.precio_base, periodicidad=s.periodicidad, estado=s.estado
    FROM tmp_plan s WHERE d.plan_id=s.plan_id AND d.es_actual;

    INSERT INTO dw.dim_plan (plan_id, codigo, nombre, nivel, precio_base, periodicidad, estado, fecha_inicio, fecha_fin, es_actual, version)
    SELECT s.plan_id, s.codigo, s.nombre, s.nivel, s.precio_base, s.periodicidad, s.estado,
        CASE WHEN h.version IS NULL THEN DATE '2024-01-01' ELSE p_fecha END,
        DATE '9999-12-31', TRUE, COALESCE(h.version,0)+1
    FROM tmp_plan s
    LEFT JOIN (SELECT plan_id, MAX(version) AS version FROM dw.dim_plan GROUP BY plan_id) h
        ON h.plan_id=s.plan_id
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_plan d WHERE d.plan_id=s.plan_id AND d.es_actual);

    CREATE TEMP TABLE tmp_sede ON COMMIT DROP AS
    SELECT sede_id, nombre_sede, ciudad, provincia, pais_codigo, pais, region, zona_horaria,
    radio_checkin_m, estado, partner_id, nombre_partner, tipo_partner FROM staging.v_sede;

    IF EXISTS (SELECT 1 FROM dw.dim_sede d JOIN tmp_sede s USING (sede_id)
        WHERE d.es_actual AND d.fecha_inicio > p_fecha) THEN
        RAISE EXCEPTION 'La fecha efectiva es anterior a la versión vigente de sede';
    END IF;

    UPDATE dw.dim_sede d SET es_actual=FALSE, fecha_fin=p_fecha-1
    FROM tmp_sede s WHERE d.sede_id=s.sede_id AND d.es_actual
        AND d.fecha_inicio < p_fecha AND (d.estado IS DISTINCT FROM s.estado);

    UPDATE dw.dim_sede d SET nombre_sede=s.nombre_sede, ciudad=s.ciudad, provincia=s.provincia, pais_codigo=s.pais_codigo, pais=s.pais, region=s.region, zona_horaria=s.zona_horaria, radio_checkin_m=s.radio_checkin_m, estado=s.estado, partner_id=s.partner_id, nombre_partner=s.nombre_partner, tipo_partner=s.tipo_partner
    FROM tmp_sede s WHERE d.sede_id=s.sede_id AND d.es_actual;

    INSERT INTO dw.dim_sede (sede_id, nombre_sede, ciudad, provincia, pais_codigo, pais, region, zona_horaria, radio_checkin_m, estado, partner_id, nombre_partner, tipo_partner, fecha_inicio, fecha_fin, es_actual, version)
    SELECT s.sede_id, s.nombre_sede, s.ciudad, s.provincia, s.pais_codigo, s.pais, s.region, s.zona_horaria, s.radio_checkin_m, s.estado, s.partner_id, s.nombre_partner, s.tipo_partner,
        CASE WHEN h.version IS NULL THEN DATE '2024-01-01' ELSE p_fecha END,
        DATE '9999-12-31', TRUE, COALESCE(h.version,0)+1
    FROM tmp_sede s
    LEFT JOIN (SELECT sede_id, MAX(version) AS version FROM dw.dim_sede GROUP BY sede_id) h
        ON h.sede_id=s.sede_id
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_sede d WHERE d.sede_id=s.sede_id AND d.es_actual);

    CREATE TEMP TABLE tmp_contrato ON COMMIT DROP AS
    SELECT contrato_id::uuid, modalidad_facturacion, porcentaje_subsidio::numeric,
        CASE WHEN porcentaje_subsidio::numeric = 0 THEN '0 %'
             WHEN porcentaje_subsidio::numeric <= 25 THEN '1 a 25 %'
             WHEN porcentaje_subsidio::numeric <= 50 THEN '26 a 50 %'
             WHEN porcentaje_subsidio::numeric <= 75 THEN '51 a 75 %'
             ELSE '76 a 100 %' END AS rango_subsidio,
        estado, fecha_inicio::date, fecha_fin::date FROM staging.stg_contrato_empresa;
    UPDATE dw.dim_contrato d SET modalidad_facturacion=s.modalidad_facturacion,
        porcentaje_subsidio=s.porcentaje_subsidio, rango_subsidio=s.rango_subsidio,
        estado=s.estado, fecha_inicio=s.fecha_inicio, fecha_fin=s.fecha_fin
    FROM tmp_contrato s WHERE d.contrato_id=s.contrato_id;
    INSERT INTO dw.dim_contrato (contrato_id, modalidad_facturacion, porcentaje_subsidio,
        rango_subsidio, estado, fecha_inicio, fecha_fin)
    SELECT s.* FROM tmp_contrato s WHERE NOT EXISTS
        (SELECT 1 FROM dw.dim_contrato d WHERE d.contrato_id=s.contrato_id);

    UPDATE dw.dim_actividad d SET categoria=s.categoria
    FROM (SELECT nombre_actividad, MIN(categoria) AS categoria FROM staging.v_actividad
          WHERE categoria IS NOT NULL GROUP BY nombre_actividad) s
    WHERE d.nombre_actividad=s.nombre_actividad;
    INSERT INTO dw.dim_actividad (nombre_actividad, categoria)
    SELECT nombre_actividad, MIN(categoria) FROM staging.v_actividad a
    WHERE categoria IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM dw.dim_actividad d WHERE d.nombre_actividad=a.nombre_actividad)
    GROUP BY nombre_actividad;

    INSERT INTO dw.dim_estado_checkin (estado, metodo_validacion, con_reserva)
    SELECT e, m, r FROM UNNEST(ARRAY['PENDIENTE','APROBADO','RECHAZADO','ANULADO','LIQUIDADO']) e
    CROSS JOIN UNNEST(ARRAY['QR','CMS','RECEPCION','APLICACION']) m
    CROSS JOIN UNNEST(ARRAY['Sí','No']) r
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_estado_checkin d
                      WHERE d.estado=e AND d.metodo_validacion=m AND d.con_reserva=r);
    INSERT INTO dw.dim_estado_reserva (estado, origen)
    SELECT e, o FROM UNNEST(ARRAY['CONFIRMADA','LISTA_ESPERA','CANCELADA','UTILIZADA']) e
    CROSS JOIN UNNEST(ARRAY['APLICACION','API','CMS']) o
    WHERE NOT EXISTS (SELECT 1 FROM dw.dim_estado_reserva d WHERE d.estado=e AND d.origen=o);
END;
$$;
