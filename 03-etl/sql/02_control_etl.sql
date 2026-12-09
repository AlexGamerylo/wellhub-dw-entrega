CREATE SCHEMA IF NOT EXISTS etl;

CREATE TABLE IF NOT EXISTS etl.ejecucion (
    ejecucion_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inicio TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fin TIMESTAMPTZ,
    estado TEXT NOT NULL CHECK (estado IN ('EN_CURSO','OK','FALLIDA')),
    modo TEXT NOT NULL CHECK (modo IN ('FULL','INCREMENTAL')),
    filas_leidas BIGINT NOT NULL DEFAULT 0,
    filas_cargadas BIGINT NOT NULL DEFAULT 0,
    filas_rechazadas BIGINT NOT NULL DEFAULT 0,
    ultimo_checkin TIMESTAMPTZ,
    etapa TEXT
);
ALTER TABLE etl.ejecucion ADD COLUMN IF NOT EXISTS ultimo_checkin TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS ux_etl_ejecucion_activa ON etl.ejecucion (estado)
WHERE estado = 'EN_CURSO';

CREATE TABLE IF NOT EXISTS etl.rechazo (
    ejecucion_id BIGINT NOT NULL REFERENCES etl.ejecucion (ejecucion_id),
    tabla TEXT NOT NULL,
    id_origen UUID NOT NULL,
    regla TEXT NOT NULL,
    motivo TEXT NOT NULL,
    PRIMARY KEY (ejecucion_id, tabla, id_origen, regla)
);

CREATE TABLE IF NOT EXISTS etl.medicion (
    ejecucion_id BIGINT NOT NULL REFERENCES etl.ejecucion (ejecucion_id),
    tabla TEXT NOT NULL,
    leidas BIGINT NOT NULL,
    cargadas BIGINT NOT NULL,
    rechazadas BIGINT NOT NULL,
    PRIMARY KEY (ejecucion_id, tabla)
);

CREATE OR REPLACE FUNCTION etl.iniciar(p_modo TEXT)
RETURNS BIGINT LANGUAGE SQL AS $$
    INSERT INTO etl.ejecucion (estado, modo, etapa)
    VALUES ('EN_CURSO', UPPER(p_modo), 'inicio') RETURNING ejecucion_id;
$$;

CREATE OR REPLACE FUNCTION etl.finalizar(p_estado TEXT, p_etapa TEXT)
RETURNS BIGINT LANGUAGE SQL AS $$
    UPDATE etl.ejecucion e SET estado=p_estado, etapa=p_etapa, fin=CLOCK_TIMESTAMP()
    WHERE estado='EN_CURSO' RETURNING e.ejecucion_id;
$$;

CREATE OR REPLACE FUNCTION etl.limite_checkin(p_modo TEXT)
RETURNS TEXT LANGUAGE SQL STABLE AS $$
    SELECT CASE WHEN UPPER(p_modo) = 'INCREMENTAL' THEN
        COALESCE(TO_CHAR((MAX(ultimo_checkin) - INTERVAL '1 day') AT TIME ZONE 'UTC',
                       'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), '-infinity')
        ELSE '-infinity' END
    FROM etl.ejecucion WHERE estado='OK';
$$;
