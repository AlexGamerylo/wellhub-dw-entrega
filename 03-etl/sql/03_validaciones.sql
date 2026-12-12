-- Conteos del último lote y diagnóstico de calidad del almacén.
SELECT ejecucion_id, inicio, fin, estado, modo, etapa, filas_leidas,
    filas_cargadas, filas_rechazadas
FROM etl.ejecucion ORDER BY ejecucion_id DESC LIMIT 5;

SELECT tabla, leidas, cargadas, rechazadas
FROM etl.medicion WHERE ejecucion_id=(SELECT MAX(ejecucion_id) FROM etl.ejecucion WHERE estado='OK')
ORDER BY tabla;

SELECT 'fact_checkin' AS tabla, COUNT(*) AS total, COUNT(*) FILTER (
    WHERE -1 IN (tiempo_key, usuario_key, empresa_key, contrato_key, plan_key,
                 sede_key, estado_checkin_key)) AS con_clave_desconocida
FROM dw.fact_checkin
UNION ALL SELECT 'fact_cobro', COUNT(*), COUNT(*) FILTER (
    WHERE -1 IN (tiempo_key, usuario_key, empresa_key, contrato_key, plan_key)) FROM dw.fact_cobro
UNION ALL SELECT 'fact_reserva', COUNT(*), COUNT(*) FILTER (
    WHERE -1 IN (tiempo_key, usuario_key, empresa_key, sede_key, actividad_key,
                 estado_reserva_key)) FROM dw.fact_reserva;

SELECT COUNT(*) FILTER (WHERE tarifa_aplicada_usd IS NULL) AS visitas_sin_tarifa,
    SUM(importe_partner_usd) AS importe_visitas_usd FROM dw.fact_checkin;

WITH esperado AS (
    SELECT p.pago_usuario_id::uuid AS id,
        CASE WHEN p.estado='APROBADO' THEN ROUND(p.importe::numeric
            * staging.tasa_usd(p.moneda,(p.fecha_creacion::timestamptz AT TIME ZONE 'UTC')::date),2)
            ELSE 0 END AS importe
    FROM staging.stg_pago_suscripcion p
)
SELECT SUM(e.importe) AS usuario_origen_usd, SUM(f.importe_usuario_usd) AS usuario_dw_usd,
    COUNT(*) FILTER (WHERE e.importe IS DISTINCT FROM f.importe_usuario_usd
        OR f.pago_usuario_id IS NULL) AS diferencias
FROM esperado e LEFT JOIN dw.fact_cobro f ON f.pago_usuario_id=e.id;

SELECT plan_id, COUNT(*) AS versiones FROM dw.dim_plan WHERE plan_id IS NOT NULL
GROUP BY plan_id HAVING COUNT(*) > 1;
SELECT usuario_id, COUNT(*) AS versiones FROM dw.dim_usuario WHERE usuario_id IS NOT NULL
GROUP BY usuario_id HAVING COUNT(*) > 1;
