-- Esquema bi: vistas materializadas para lo que el dashboard pide en cada carga.
-- Guardan el resultado ya agregado: las series por mes leen unos miles de filas en lugar del
-- millon de fact_checkin. A cambio hay que refrescarlas despues de cada carga del ETL:
--   SELECT bi.refrescar_vistas();
-- Ejecucion: psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 04-app/sql/02_vistas_materializadas.sql

DROP MATERIALIZED VIEW IF EXISTS bi.mv_checkins_mensuales;
DROP MATERIALIZED VIEW IF EXISTS bi.mv_checkins_dia_hora;
DROP MATERIALIZED VIEW IF EXISTS bi.mv_cobros_mensuales;

-- Check-ins por mes y por los filtros comunes (pais, tipo de partner, plan y modalidad).
-- Grano: mes x pais x tipo de partner x plan x modalidad. Sirve a Resumen y Tendencias.
CREATE MATERIALIZED VIEW bi.mv_checkins_mensuales AS
SELECT
    t.anio,
    t.trimestre,
    t.mes,
    t.anio_mes,
    s.pais_codigo,
    s.tipo_partner,
    p.codigo                                          AS plan_codigo,
    c.modalidad_facturacion,
    COUNT(*)                                          AS checkins,
    SUM(f.es_aprobado)                                AS aprobados,
    COUNT(*) FILTER (WHERE ec.estado = 'RECHAZADO')   AS rechazados,
    SUM(f.importe_partner_usd)                        AS pagos_partner_usd
FROM dw.fact_checkin f
JOIN dw.dim_tiempo t          ON t.tiempo_key = f.tiempo_key
JOIN dw.dim_sede s            ON s.sede_key = f.sede_key
JOIN dw.dim_plan p            ON p.plan_key = f.plan_key
JOIN dw.dim_contrato c        ON c.contrato_key = f.contrato_key
JOIN dw.dim_estado_checkin ec ON ec.estado_checkin_key = f.estado_checkin_key
GROUP BY t.anio, t.trimestre, t.mes, t.anio_mes,
         s.pais_codigo, s.tipo_partner, p.codigo, c.modalidad_facturacion;

-- Indice unico: lo exige REFRESH ... CONCURRENTLY (el dashboard sigue leyendo mientras se refresca)
CREATE UNIQUE INDEX idx_mv_checkins_mensuales_grano
    ON bi.mv_checkins_mensuales (anio_mes, pais_codigo, tipo_partner, plan_codigo, modalidad_facturacion);

COMMENT ON MATERIALIZED VIEW bi.mv_checkins_mensuales IS
    'Check-ins por mes, pais, tipo de partner, plan y modalidad (Resumen y Tendencias)';

-- Check-ins aprobados por dia de la semana y hora, para el mapa de calor.
-- Solo con los filtros de sede: con plan y modalidad tendria 600 000 filas (casi el hecho
-- completo) y dejaria de ahorrar lecturas. Con esos filtros la API consulta bi.vw_checkin.
CREATE MATERIALIZED VIEW bi.mv_checkins_dia_hora AS
SELECT
    t.anio_mes,
    t.dia_semana,
    f.hora,
    s.pais_codigo,
    s.tipo_partner,
    SUM(f.es_aprobado) AS aprobados
FROM dw.fact_checkin f
JOIN dw.dim_tiempo t ON t.tiempo_key = f.tiempo_key
JOIN dw.dim_sede s   ON s.sede_key = f.sede_key
GROUP BY t.anio_mes, t.dia_semana, f.hora, s.pais_codigo, s.tipo_partner;

CREATE UNIQUE INDEX idx_mv_checkins_dia_hora_grano
    ON bi.mv_checkins_dia_hora (anio_mes, dia_semana, hora, pais_codigo, tipo_partner);

COMMENT ON MATERIALIZED VIEW bi.mv_checkins_dia_hora IS
    'Check-ins aprobados por mes, dia de la semana, hora, pais y tipo de partner (mapa de calor)';

-- Cobros por mes, plan y modalidad (los cobros no tienen sede)
CREATE MATERIALIZED VIEW bi.mv_cobros_mensuales AS
SELECT
    t.anio,
    t.trimestre,
    t.mes,
    t.anio_mes,
    p.codigo                                       AS plan_codigo,
    c.modalidad_facturacion,
    COUNT(*)                                       AS cobros,
    SUM(f.es_aprobado)                             AS cobros_aprobados,
    SUM(f.importe_usuario_usd)                     AS importe_usuario_usd,
    SUM(f.subsidio_empresa_usd)                    AS subsidio_empresa_usd,
    SUM(f.ingreso_total_usd)                       AS ingreso_total_usd
FROM dw.fact_cobro f
JOIN dw.dim_tiempo t   ON t.tiempo_key = f.tiempo_key
JOIN dw.dim_plan p     ON p.plan_key = f.plan_key
JOIN dw.dim_contrato c ON c.contrato_key = f.contrato_key
GROUP BY t.anio, t.trimestre, t.mes, t.anio_mes, p.codigo, c.modalidad_facturacion;

CREATE UNIQUE INDEX idx_mv_cobros_mensuales_grano
    ON bi.mv_cobros_mensuales (anio_mes, plan_codigo, modalidad_facturacion);

COMMENT ON MATERIALIZED VIEW bi.mv_cobros_mensuales IS
    'Cobros por mes, plan y modalidad de facturacion (Resumen y Tendencias)';

-- Refresca las tres vistas sin bloquear las lecturas. La llama el ETL al terminar cada carga.
-- REFRESH solo lo puede hacer el dueno de la vista: la funcion corre con los permisos de su
-- dueno (SECURITY DEFINER) y con search_path fijo, para que nadie la desvie a otro objeto.
CREATE OR REPLACE FUNCTION bi.refrescar_vistas()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, bi
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY bi.mv_checkins_mensuales;
    REFRESH MATERIALIZED VIEW CONCURRENTLY bi.mv_checkins_dia_hora;
    REFRESH MATERIALIZED VIEW CONCURRENTLY bi.mv_cobros_mensuales;
END;
$$;

COMMENT ON FUNCTION bi.refrescar_vistas() IS 'Refresca las vistas materializadas del dashboard';

-- La app solo lee; refrescar lo hace el ETL (dueno de la carga)
GRANT SELECT ON bi.mv_checkins_mensuales, bi.mv_checkins_dia_hora, bi.mv_cobros_mensuales
    TO rol_app_lectura;
REVOKE EXECUTE ON FUNCTION bi.refrescar_vistas() FROM PUBLIC;
GRANT USAGE ON SCHEMA bi TO rol_etl_escritura_dw;
GRANT EXECUTE ON FUNCTION bi.refrescar_vistas() TO rol_etl_escritura_dw;

ANALYZE bi.mv_checkins_mensuales;
ANALYZE bi.mv_checkins_dia_hora;
ANALYZE bi.mv_cobros_mensuales;
