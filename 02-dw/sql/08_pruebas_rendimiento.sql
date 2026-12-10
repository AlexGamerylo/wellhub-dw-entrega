-- Cinco consultas tipicas del dashboard ejecutadas con EXPLAIN (ANALYZE, BUFFERS).
-- Se corre antes y despues de aplicar 07_indices.sql para comparar planes y tiempos.
-- Ejecucion (guardar evidencia):
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/08_pruebas_rendimiento.sql > 02-dw/evidencias/01_planes_sin_indices.txt

\echo '========================================================================'
\echo 'Q1: Check-ins por mes (primer trimestre 2026, con ROLLUP por trimestre)'
\echo '========================================================================'
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    t.anio,
    t.nombre_trimestre,
    t.anio_mes,
    COUNT(*)                        AS total_checkins,
    SUM(f.es_aprobado)              AS checkins_aprobados,
    SUM(f.importe_partner_usd)      AS pago_partners_usd
FROM dw.fact_checkin f
JOIN dw.dim_tiempo t ON t.tiempo_key = f.tiempo_key
WHERE f.tiempo_key BETWEEN 20260101 AND 20260331
GROUP BY ROLLUP (t.anio, t.nombre_trimestre, t.anio_mes)
ORDER BY t.anio, t.nombre_trimestre, t.anio_mes;

\echo ''
\echo '========================================================================'
\echo 'Q2: Top 10 empresas por check-ins aprobados en junio 2026'
\echo '========================================================================'
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    e.nombre_comercial,
    e.pais,
    e.rango_tamano,
    COUNT(*)                   AS total_checkins,
    SUM(f.es_aprobado)         AS checkins_aprobados,
    SUM(f.importe_partner_usd) AS importe_partner_usd
FROM dw.fact_checkin f
JOIN dw.dim_empresa e ON e.empresa_key = f.empresa_key
WHERE f.tiempo_key BETWEEN 20260601 AND 20260630
GROUP BY e.nombre_comercial, e.pais, e.rango_tamano
ORDER BY checkins_aprobados DESC
LIMIT 10;

\echo ''
\echo '========================================================================'
\echo 'Q3: Pagos a partners en Guayaquil (segundo trimestre 2026)'
\echo '========================================================================'
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    s.ciudad,
    s.tipo_partner,
    s.nombre_partner,
    COUNT(*)                   AS total_checkins,
    SUM(f.importe_partner_usd) AS importe_partner_usd
FROM dw.fact_checkin f
JOIN dw.dim_sede s ON s.sede_key = f.sede_key
WHERE s.ciudad = 'Guayaquil'
  AND f.tiempo_key BETWEEN 20260401 AND 20260630
GROUP BY s.ciudad, s.tipo_partner, s.nombre_partner
ORDER BY importe_partner_usd DESC
LIMIT 15;

\echo ''
\echo '========================================================================'
\echo 'Q4: Ocupacion y cancelacion de clases de Spinning (primer trimestre 2026)'
\echo '========================================================================'
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    a.categoria,
    a.nombre_actividad,
    s.ciudad,
    COUNT(*)                                            AS total_reservas,
    SUM(f.es_utilizada)                                 AS reservas_utilizadas,
    SUM(f.es_cancelada)                                 AS reservas_canceladas,
    ROUND(AVG(f.horas_anticipacion), 2)                 AS prom_horas_anticipacion,
    ROUND(AVG(f.capacidad_clase), 1)                    AS prom_capacidad
FROM dw.fact_reserva f
JOIN dw.dim_actividad a ON a.actividad_key = f.actividad_key
JOIN dw.dim_sede      s ON s.sede_key      = f.sede_key
WHERE a.nombre_actividad = 'Spinning'
  AND f.tiempo_key BETWEEN 20260101 AND 20260331
GROUP BY a.categoria, a.nombre_actividad, s.ciudad
ORDER BY total_reservas DESC;

\echo ''
\echo '========================================================================'
\echo 'Q5: Ingresos por plan en junio 2026 (usuario + subsidio empresa)'
\echo '========================================================================'
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    p.nivel,
    p.nombre                     AS plan,
    COUNT(*)                     AS total_cobros,
    SUM(f.es_aprobado)           AS cobros_aprobados,
    SUM(f.importe_usuario_usd)   AS importe_usuario_usd,
    SUM(f.subsidio_empresa_usd)  AS subsidio_empresa_usd,
    SUM(f.ingreso_total_usd)     AS ingreso_total_usd
FROM dw.fact_cobro f
JOIN dw.dim_plan p ON p.plan_key = f.plan_key
WHERE f.tiempo_key BETWEEN 20260601 AND 20260630
GROUP BY p.nivel, p.nombre
ORDER BY p.nivel;
