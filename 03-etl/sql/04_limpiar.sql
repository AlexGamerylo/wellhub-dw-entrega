-- Vistas de trabajo. El staging crudo conserva los datos de origen.
BEGIN;

CREATE OR REPLACE VIEW staging.v_ubicacion AS
SELECT DISTINCT ON (UPPER(BTRIM(pais_codigo)), LOWER(BTRIM(alias)))
    UPPER(BTRIM(pais_codigo)) AS pais_codigo,
    LOWER(BTRIM(alias)) AS alias, BTRIM(ciudad) AS ciudad, provincia, pais, region
FROM staging.stg_ubicaciones
ORDER BY UPPER(BTRIM(pais_codigo)), LOWER(BTRIM(alias)), ciudad, provincia, pais, region;

-- S1, S3 y S4.
CREATE OR REPLACE VIEW staging.v_sede AS
SELECT s.sede_id::UUID AS sede_id, s.partner_id::UUID AS partner_id,
    INITCAP(REGEXP_REPLACE(BTRIM(s.nombre), '[[:space:]]+', ' ', 'g')) AS nombre_sede,
    COALESCE(u.ciudad, BTRIM(s.ciudad)) AS ciudad, u.provincia,
    UPPER(BTRIM(s.pais_codigo)) AS pais_codigo, u.pais, u.region,
    s.zona_horaria, s.radio_checkin_m::INTEGER AS radio_checkin_m, s.estado,
    INITCAP(REGEXP_REPLACE(BTRIM(p.nombre_comercial), '[[:space:]]+', ' ', 'g')) AS nombre_partner,
    p.tipo_partner
FROM staging.stg_sede s
LEFT JOIN staging.stg_partner p USING (partner_id)
LEFT JOIN staging.v_ubicacion u
    ON u.alias = LOWER(BTRIM(s.ciudad)) AND u.pais_codigo = UPPER(BTRIM(s.pais_codigo));

-- S2 y fecha local de la clase.
CREATE OR REPLACE VIEW staging.v_actividad AS
SELECT a.actividad_id::UUID AS actividad_id, s.sede_id,
    COALESCE(c.actividad, INITCAP(BTRIM(a.nombre))) AS nombre_actividad,
    c.categoria, a.inicio::TIMESTAMPTZ AS inicio,
    a.inicio::TIMESTAMPTZ AT TIME ZONE s.zona_horaria AS inicio_local,
    a.capacidad::INTEGER AS capacidad
FROM staging.stg_actividad a
JOIN staging.v_sede s ON s.sede_id = a.sede_id::UUID
LEFT JOIN LATERAL (
    SELECT BTRIM(actividad) AS actividad, categoria
    FROM staging.stg_actividades_catalogo
    WHERE LOWER(BTRIM(alias)) = LOWER(BTRIM(a.nombre))
    ORDER BY actividad, categoria LIMIT 1
) c ON TRUE;

-- S5. Canonizar dentro del país. Un documento sin dígitos no agrupa empresas.
CREATE OR REPLACE VIEW staging.v_empresa_mapa AS
WITH normalizada AS (
    SELECT empresa_id::UUID AS empresa_id, UPPER(BTRIM(pais_codigo)) AS pais_codigo,
        NULLIF(REGEXP_REPLACE(identificacion_fiscal, '[^0-9]', '', 'g'), '') AS fiscal,
        fecha_alta::TIMESTAMPTZ AS alta
    FROM staging.stg_empresa
)
SELECT empresa_id, pais_codigo, fiscal,
    FIRST_VALUE(empresa_id) OVER (
        PARTITION BY pais_codigo, COALESCE(fiscal, empresa_id::TEXT)
        ORDER BY alta NULLS LAST, empresa_id
    ) AS empresa_canonica
FROM normalizada;

CREATE OR REPLACE VIEW staging.v_empresa AS
SELECT m.empresa_id, m.pais_codigo, m.fiscal AS identificacion_fiscal,
    INITCAP(REGEXP_REPLACE(BTRIM(e.nombre_comercial), '[[:space:]]+', ' ', 'g'))
        AS nombre_comercial,
    e.estado, e.fecha_alta::TIMESTAMPTZ AS fecha_alta
FROM staging.v_empresa_mapa m
JOIN staging.stg_empresa e ON e.empresa_id::UUID = m.empresa_id
WHERE m.empresa_id = m.empresa_canonica;

-- S6. Un grupo de reintentos consecutivos conserva la primera fila.
-- Un intervalo de exactamente dos minutos comienza otro grupo.
CREATE OR REPLACE VIEW staging.v_checkin_clasificado AS
WITH ordenado AS (
    SELECT c.*, c.fecha_hora::TIMESTAMPTZ AS instante,
        LAG(c.fecha_hora::TIMESTAMPTZ) OVER w AS anterior,
        LAG(c.clave_idempotencia) OVER w AS clave_anterior
    FROM staging.stg_checkin c
    WINDOW w AS (PARTITION BY suscripcion_id, sede_id
        ORDER BY fecha_hora::TIMESTAMPTZ, checkin_id)
)
SELECT o.*,
    COALESCE(instante - anterior < INTERVAL '2 minutes'
        AND clave_idempotencia IS DISTINCT FROM clave_anterior, FALSE) AS es_reintento
FROM ordenado o;

-- S7. USD tiene factor 1. Una tasa ausente queda NULL para detectar el caso.
CREATE OR REPLACE FUNCTION staging.tasa_usd(p_moneda TEXT, p_fecha DATE)
RETURNS NUMERIC LANGUAGE SQL STABLE AS $$
    SELECT CASE WHEN UPPER(BTRIM(p_moneda)) = 'USD' THEN 1::NUMERIC
        ELSE (
            SELECT MIN(usd_por_unidad::NUMERIC)
            FROM staging.stg_tipos_cambio
            WHERE anio_mes = TO_CHAR(p_fecha, 'YYYY-MM')
                AND UPPER(BTRIM(moneda)) = UPPER(BTRIM(p_moneda))
            HAVING COUNT(DISTINCT usd_por_unidad::NUMERIC) = 1
                AND MIN(usd_por_unidad::NUMERIC) > 0
        )
    END;
$$;

-- La tarifa se selecciona por vigencia en el día de la sede.
CREATE OR REPLACE VIEW staging.v_checkin AS
SELECT c.checkin_id::UUID AS checkin_id, c.suscripcion_id::UUID AS suscripcion_id,
    c.sede_id::UUID AS sede_id, c.reserva_id::UUID AS reserva_id, c.estado,
    c.metodo_validacion, local.momento::DATE AS fecha_local,
    EXTRACT(HOUR FROM local.momento)::SMALLINT AS hora,
    c.distancia_sede_m::INTEGER AS distancia_sede_m,
    EXTRACT(EPOCH FROM (c.confirmado_partner_en::TIMESTAMPTZ - c.instante)) / 60
        AS minutos_confirmacion,
    t.tarifa_checkin::NUMERIC AS tarifa_original, t.moneda,
    ROUND(t.tarifa_checkin::NUMERIC * staging.tasa_usd(t.moneda, local.momento::DATE), 4)
        AS tarifa_aplicada_usd
FROM staging.v_checkin_clasificado c
JOIN staging.v_sede s ON s.sede_id = c.sede_id::UUID
JOIN staging.stg_suscripcion su ON su.suscripcion_id = c.suscripcion_id
CROSS JOIN LATERAL (SELECT c.instante AT TIME ZONE s.zona_horaria AS momento) local
LEFT JOIN staging.stg_plan_sede t ON t.plan_id = su.plan_id AND t.sede_id = c.sede_id
    AND local.momento::DATE BETWEEN t.vigente_desde::DATE
        AND COALESCE(NULLIF(t.vigente_hasta, '')::DATE, 'infinity'::DATE)
WHERE NOT c.es_reintento;

COMMIT;
