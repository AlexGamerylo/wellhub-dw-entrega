-- Convierte dw.fact_checkin en una tabla particionada por mes (PARTITION BY RANGE (tiempo_key)).
-- Corresponde a fragmentacion horizontal primaria (48 particiones mensuales 2024-2027 + particion DEFAULT).
-- Nota para el ETL: en una tabla particionada el UNIQUE incluye la clave de particion (checkin_id, tiempo_key).
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/09_particionado.sql

BEGIN;

-- Respalda temporalmente las filas actuales (si existen) antes de recrear la tabla particionada
CREATE TEMP TABLE tmp_fact_checkin ON COMMIT DROP AS
SELECT
    tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key,
    estado_checkin_key, checkin_id, hora, cantidad, es_aprobado,
    distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd
FROM dw.fact_checkin;

-- Elimina la version previa (normal o particionada con sus hijas) para permitir reejecucion limpia
DROP TABLE dw.fact_checkin CASCADE;

-- Crea dw.fact_checkin particionada por mes con las mismas columnas, CHECK y 7 FK del contrato
CREATE TABLE dw.fact_checkin (
    tiempo_key           INTEGER       NOT NULL,
    usuario_key          INTEGER       NOT NULL,
    empresa_key          INTEGER       NOT NULL,
    contrato_key         INTEGER       NOT NULL,
    plan_key             INTEGER       NOT NULL,
    sede_key             INTEGER       NOT NULL,
    estado_checkin_key   INTEGER       NOT NULL,
    checkin_id           UUID          NOT NULL,
    hora                 SMALLINT      NOT NULL,
    cantidad             SMALLINT      NOT NULL DEFAULT 1,
    es_aprobado          SMALLINT      NOT NULL,
    distancia_sede_m     INTEGER,
    minutos_confirmacion NUMERIC(8,2),
    tarifa_aplicada_usd  NUMERIC(12,4) NOT NULL DEFAULT 0,
    importe_partner_usd  NUMERIC(12,4) NOT NULL DEFAULT 0,
    CONSTRAINT uq_fact_checkin_id_tiempo      UNIQUE (checkin_id, tiempo_key),
    CONSTRAINT ck_fact_checkin_hora           CHECK (hora BETWEEN 0 AND 23),
    CONSTRAINT ck_fact_checkin_cantidad       CHECK (cantidad = 1),
    CONSTRAINT ck_fact_checkin_aprobado       CHECK (es_aprobado IN (0, 1)),
    CONSTRAINT ck_fact_checkin_distancia      CHECK (distancia_sede_m IS NULL OR distancia_sede_m >= 0),
    CONSTRAINT ck_fact_checkin_tarifa         CHECK (tarifa_aplicada_usd >= 0),
    CONSTRAINT ck_fact_checkin_importe        CHECK (importe_partner_usd >= 0),
    CONSTRAINT fk_fact_checkin_tiempo         FOREIGN KEY (tiempo_key)         REFERENCES dw.dim_tiempo (tiempo_key),
    CONSTRAINT fk_fact_checkin_usuario        FOREIGN KEY (usuario_key)        REFERENCES dw.dim_usuario (usuario_key),
    CONSTRAINT fk_fact_checkin_empresa        FOREIGN KEY (empresa_key)        REFERENCES dw.dim_empresa (empresa_key),
    CONSTRAINT fk_fact_checkin_contrato       FOREIGN KEY (contrato_key)       REFERENCES dw.dim_contrato (contrato_key),
    CONSTRAINT fk_fact_checkin_plan           FOREIGN KEY (plan_key)           REFERENCES dw.dim_plan (plan_key),
    CONSTRAINT fk_fact_checkin_sede           FOREIGN KEY (sede_key)           REFERENCES dw.dim_sede (sede_key),
    CONSTRAINT fk_fact_checkin_estado_checkin FOREIGN KEY (estado_checkin_key) REFERENCES dw.dim_estado_checkin (estado_checkin_key)
) PARTITION BY RANGE (tiempo_key);

COMMENT ON TABLE dw.fact_checkin IS 'Hecho principal particionado por mes (PARTITION BY RANGE tiempo_key)';

-- Genera automaticamente las 48 particiones mensuales de 2024-01 a 2027-12
DO $$
DECLARE
    v_mes       DATE;
    v_siguiente DATE;
    v_nombre    TEXT;
    v_desde     INTEGER;
    v_hasta     INTEGER;
BEGIN
    FOR v_mes IN
        SELECT gs::DATE
        FROM generate_series(DATE '2024-01-01', DATE '2027-12-01', INTERVAL '1 month') AS gs
    LOOP
        v_siguiente := (v_mes + INTERVAL '1 month')::DATE;
        v_nombre    := 'fact_checkin_' || TO_CHAR(v_mes, 'YYYY_MM');
        v_desde     := TO_CHAR(v_mes, 'YYYYMMDD')::INTEGER;
        v_hasta     := TO_CHAR(v_siguiente, 'YYYYMMDD')::INTEGER;

        EXECUTE format(
            'CREATE TABLE dw.%I PARTITION OF dw.fact_checkin FOR VALUES FROM (%s) TO (%s)',
            v_nombre, v_desde, v_hasta
        );
    END LOOP;
END $$;

-- Particion por defecto para tiempo_key = -1 o fechas fuera del rango 2024-2027 (garantiza completitud)
CREATE TABLE dw.fact_checkin_otros
    PARTITION OF dw.fact_checkin DEFAULT;

-- Reinserta las filas respaldadas distribuyendolas automaticamente en su particion mensual
INSERT INTO dw.fact_checkin (
    tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key,
    estado_checkin_key, checkin_id, hora, cantidad, es_aprobado,
    distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd
)
SELECT
    tiempo_key, usuario_key, empresa_key, contrato_key, plan_key, sede_key,
    estado_checkin_key, checkin_id, hora, cantidad, es_aprobado,
    distancia_sede_m, minutos_confirmacion, tarifa_aplicada_usd, importe_partner_usd
FROM tmp_fact_checkin;

-- Recrea los indices sobre la tabla particionada (se propagan automaticamente a cada particion)
CREATE INDEX idx_fact_checkin_tiempo_brin     ON dw.fact_checkin USING brin (tiempo_key);
CREATE INDEX idx_fact_checkin_tiempo_empresa  ON dw.fact_checkin (tiempo_key, empresa_key);
CREATE INDEX idx_fact_checkin_tiempo_sede     ON dw.fact_checkin (tiempo_key, sede_key);
CREATE INDEX idx_fact_checkin_usuario         ON dw.fact_checkin (usuario_key);
CREATE INDEX idx_fact_checkin_empresa         ON dw.fact_checkin (empresa_key);
CREATE INDEX idx_fact_checkin_contrato        ON dw.fact_checkin (contrato_key);
CREATE INDEX idx_fact_checkin_plan            ON dw.fact_checkin (plan_key);
CREATE INDEX idx_fact_checkin_sede            ON dw.fact_checkin (sede_key);
CREATE INDEX idx_fact_checkin_estado_checkin  ON dw.fact_checkin (estado_checkin_key);

-- Reaplica permisos de los roles del proyecto sobre la nueva tabla particionada
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_etl_escritura_dw') THEN
        GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON TABLE dw.fact_checkin TO rol_etl_escritura_dw;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app_lectura') THEN
        GRANT SELECT ON TABLE dw.fact_checkin TO rol_app_lectura;
    END IF;
END $$;

COMMIT;

-- Actualiza estadisticas sobre la tabla particionada y todas sus particiones
ANALYZE dw.fact_checkin;

-- Verificacion: conteo de particiones y demostracion de partition pruning (solo junio 2026)
SELECT COUNT(*) AS total_particiones
FROM pg_inherits
WHERE inhparent = 'dw.fact_checkin'::regclass;

EXPLAIN (ANALYZE, BUFFERS)
SELECT
    e.nombre_comercial,
    COUNT(*)                   AS total_checkins,
    SUM(f.es_aprobado)         AS checkins_aprobados,
    SUM(f.importe_partner_usd) AS importe_partner_usd
FROM dw.fact_checkin f
JOIN dw.dim_empresa e ON e.empresa_key = f.empresa_key
WHERE f.tiempo_key BETWEEN 20260601 AND 20260630
GROUP BY e.nombre_comercial
ORDER BY checkins_aprobados DESC
LIMIT 10;
