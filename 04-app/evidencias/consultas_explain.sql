-- Consultas representativas de la API para comparar planes de ejecución.
-- Uso: psql -d wellhub_dw -f evidencias/consultas_explain.sql > evidencias/<archivo>.txt

\echo '=== 1. Cifras del resumen (detalle bi.vw_checkin, últimos 12 meses) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*),
       SUM(es_aprobado),
       COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1),
       COUNT(*) FILTER (WHERE estado = 'RECHAZADO'),
       SUM(importe_partner_usd)
FROM bi.vw_checkin
WHERE tiempo_key BETWEEN 20251201 AND 20261130;

\echo '=== 2. Partners por país (detalle bi.vw_checkin) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT pais_codigo, pais, SUM(es_aprobado), SUM(importe_partner_usd)
FROM bi.vw_checkin
WHERE tiempo_key BETWEEN 20251201 AND 20261130 AND sede_key > 0
GROUP BY pais_codigo, pais;

\echo '=== 3. Check-ins por mes desde el detalle (sin vista materializada) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT anio_mes, SUM(es_aprobado)
FROM bi.vw_checkin
WHERE tiempo_key BETWEEN 20251201 AND 20261130
GROUP BY anio_mes;

\echo '=== 4. Check-ins por mes desde bi.mv_checkins_mensuales ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT anio_mes, SUM(aprobados)
FROM bi.mv_checkins_mensuales
WHERE anio_mes BETWEEN '2025-12' AND '2026-11'
GROUP BY anio_mes;
