-- Crea la dimension de tiempo y la funcion PL/pgSQL que la pobla de 2024 a 2027.
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/02_dim_tiempo.sql

-- Elimina objetos previos para permitir reejecucion limpia
DROP FUNCTION IF EXISTS dw.poblar_dim_tiempo(DATE, DATE);
DROP TABLE IF EXISTS dw.dim_tiempo CASCADE;

-- Tabla de calendario (una fila por dia; tiempo_key en formato AAAAMMDD, -1 = sin fecha)
CREATE TABLE dw.dim_tiempo (
    tiempo_key       INTEGER      PRIMARY KEY,
    fecha            DATE         UNIQUE,
    dia              SMALLINT     NOT NULL,
    dia_semana       SMALLINT     NOT NULL,
    nombre_dia       VARCHAR(10)  NOT NULL,
    es_fin_semana    BOOLEAN      NOT NULL,
    es_feriado       BOOLEAN      NOT NULL DEFAULT FALSE,
    nombre_feriado   VARCHAR(60),
    semana_anio      SMALLINT     NOT NULL,
    mes              SMALLINT     NOT NULL,
    nombre_mes       VARCHAR(12)  NOT NULL,
    anio_mes         CHAR(7)      NOT NULL,
    trimestre        SMALLINT     NOT NULL,
    nombre_trimestre CHAR(7)      NOT NULL,
    semestre         SMALLINT     NOT NULL,
    anio             SMALLINT     NOT NULL,
    CONSTRAINT ck_dim_tiempo_rangos CHECK (
        tiempo_key = -1 OR (
            fecha IS NOT NULL
            AND dia BETWEEN 1 AND 31
            AND dia_semana BETWEEN 1 AND 7
            AND mes BETWEEN 1 AND 12
            AND trimestre BETWEEN 1 AND 4
            AND semestre BETWEEN 1 AND 2
        )
    )
);

COMMENT ON TABLE dw.dim_tiempo IS 'Dimension calendario (2024-2027) con jerarquias dia->mes->trimestre->semestre->anio y dia->semana->anio';

-- Funcion PL/pgSQL que llena dim_tiempo usando generate_series y nombres fijos en espanol
CREATE OR REPLACE FUNCTION dw.poblar_dim_tiempo(
    p_fecha_inicio DATE,
    p_fecha_fin    DATE
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_insertadas INTEGER;
BEGIN
    INSERT INTO dw.dim_tiempo (
        tiempo_key,
        fecha,
        dia,
        dia_semana,
        nombre_dia,
        es_fin_semana,
        es_feriado,
        nombre_feriado,
        semana_anio,
        mes,
        nombre_mes,
        anio_mes,
        trimestre,
        nombre_trimestre,
        semestre,
        anio
    )
    SELECT
        TO_CHAR(d, 'YYYYMMDD')::INTEGER                      AS tiempo_key,
        d::DATE                                              AS fecha,
        EXTRACT(DAY FROM d)::SMALLINT                        AS dia,
        EXTRACT(ISODOW FROM d)::SMALLINT                     AS dia_semana,
        CASE EXTRACT(ISODOW FROM d)::SMALLINT
            WHEN 1 THEN 'Lunes'
            WHEN 2 THEN 'Martes'
            WHEN 3 THEN 'Miércoles'
            WHEN 4 THEN 'Jueves'
            WHEN 5 THEN 'Viernes'
            WHEN 6 THEN 'Sábado'
            WHEN 7 THEN 'Domingo'
        END                                                  AS nombre_dia,
        (EXTRACT(ISODOW FROM d) IN (6, 7))                   AS es_fin_semana,
        FALSE                                                AS es_feriado,
        NULL                                                 AS nombre_feriado,
        EXTRACT(WEEK FROM d)::SMALLINT                       AS semana_anio,
        EXTRACT(MONTH FROM d)::SMALLINT                      AS mes,
        CASE EXTRACT(MONTH FROM d)::SMALLINT
            WHEN 1  THEN 'Enero'
            WHEN 2  THEN 'Febrero'
            WHEN 3  THEN 'Marzo'
            WHEN 4  THEN 'Abril'
            WHEN 5  THEN 'Mayo'
            WHEN 6  THEN 'Junio'
            WHEN 7  THEN 'Julio'
            WHEN 8  THEN 'Agosto'
            WHEN 9  THEN 'Septiembre'
            WHEN 10 THEN 'Octubre'
            WHEN 11 THEN 'Noviembre'
            WHEN 12 THEN 'Diciembre'
        END                                                  AS nombre_mes,
        TO_CHAR(d, 'YYYY-MM')                                AS anio_mes,
        EXTRACT(QUARTER FROM d)::SMALLINT                    AS trimestre,
        EXTRACT(YEAR FROM d)::TEXT || '-T' ||
            EXTRACT(QUARTER FROM d)::TEXT                    AS nombre_trimestre,
        CASE
            WHEN EXTRACT(MONTH FROM d) <= 6 THEN 1::SMALLINT
            ELSE 2::SMALLINT
        END                                                  AS semestre,
        EXTRACT(YEAR FROM d)::SMALLINT                       AS anio
    FROM generate_series(p_fecha_inicio, p_fecha_fin, INTERVAL '1 day') AS gs(d)
    ON CONFLICT (tiempo_key) DO NOTHING;

    GET DIAGNOSTICS v_insertadas = ROW_COUNT;
    RETURN v_insertadas;
END;
$$;

-- Pobla el rango acordado en el contrato: 2024-01-01 a 2027-12-31 (1 461 dias)
SELECT dw.poblar_dim_tiempo('2024-01-01', '2027-12-31') AS filas_insertadas;
