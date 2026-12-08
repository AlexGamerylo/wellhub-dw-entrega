CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.stg_checkin (
    checkin_id             TEXT,
    suscripcion_id         TEXT,
    sede_id                TEXT,
    reserva_id             TEXT,
    fecha_hora             TEXT,
    estado                 TEXT,
    metodo_validacion      TEXT,
    confirmado_partner_en  TEXT,
    distancia_sede_m       TEXT,
    clave_idempotencia     TEXT,
    fecha_carga            TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

SELECT COUNT(*) AS filas_en_staging
FROM staging.stg_checkin;