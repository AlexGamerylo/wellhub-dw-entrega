-- Crea las tres tablas de hechos de la constelacion con sus 18 claves foraneas.
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/04_hechos.sql

-- Elimina hechos previos para permitir reejecucion limpia
DROP TABLE IF EXISTS dw.fact_reserva CASCADE;
DROP TABLE IF EXISTS dw.fact_cobro CASCADE;
DROP TABLE IF EXISTS dw.fact_checkin CASCADE;

-- Hecho principal: grano = una visita registrada (ya sin duplicados de reintento)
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
    CONSTRAINT uq_fact_checkin_id            UNIQUE (checkin_id),
    CONSTRAINT ck_fact_checkin_hora          CHECK (hora BETWEEN 0 AND 23),
    CONSTRAINT ck_fact_checkin_cantidad      CHECK (cantidad = 1),
    CONSTRAINT ck_fact_checkin_aprobado      CHECK (es_aprobado IN (0, 1)),
    CONSTRAINT ck_fact_checkin_distancia     CHECK (distancia_sede_m IS NULL OR distancia_sede_m >= 0),
    CONSTRAINT ck_fact_checkin_tarifa        CHECK (tarifa_aplicada_usd >= 0),
    CONSTRAINT ck_fact_checkin_importe       CHECK (importe_partner_usd >= 0),
    CONSTRAINT fk_fact_checkin_tiempo        FOREIGN KEY (tiempo_key)         REFERENCES dw.dim_tiempo (tiempo_key),
    CONSTRAINT fk_fact_checkin_usuario       FOREIGN KEY (usuario_key)        REFERENCES dw.dim_usuario (usuario_key),
    CONSTRAINT fk_fact_checkin_empresa       FOREIGN KEY (empresa_key)        REFERENCES dw.dim_empresa (empresa_key),
    CONSTRAINT fk_fact_checkin_contrato      FOREIGN KEY (contrato_key)       REFERENCES dw.dim_contrato (contrato_key),
    CONSTRAINT fk_fact_checkin_plan          FOREIGN KEY (plan_key)           REFERENCES dw.dim_plan (plan_key),
    CONSTRAINT fk_fact_checkin_sede          FOREIGN KEY (sede_key)           REFERENCES dw.dim_sede (sede_key),
    CONSTRAINT fk_fact_checkin_estado_checkin FOREIGN KEY (estado_checkin_key) REFERENCES dw.dim_estado_checkin (estado_checkin_key)
);

-- Hecho de cobros: grano = un cobro de suscripcion (incluye rechazados con importe en 0)
CREATE TABLE dw.fact_cobro (
    tiempo_key           INTEGER       NOT NULL,
    usuario_key          INTEGER       NOT NULL,
    empresa_key          INTEGER       NOT NULL,
    contrato_key         INTEGER       NOT NULL,
    plan_key             INTEGER       NOT NULL,
    pago_usuario_id      UUID          NOT NULL,
    estado_cobro         VARCHAR(20)   NOT NULL,
    es_aprobado          SMALLINT      NOT NULL,
    importe_usuario_usd  NUMERIC(12,2) NOT NULL DEFAULT 0,
    subsidio_empresa_usd NUMERIC(12,2) NOT NULL DEFAULT 0,
    ingreso_total_usd    NUMERIC(12,2) NOT NULL DEFAULT 0,
    CONSTRAINT uq_fact_cobro_id       UNIQUE (pago_usuario_id),
    CONSTRAINT ck_fact_cobro_aprobado CHECK (es_aprobado IN (0, 1)),
    CONSTRAINT ck_fact_cobro_usuario  CHECK (importe_usuario_usd >= 0),
    CONSTRAINT ck_fact_cobro_subsidio CHECK (subsidio_empresa_usd >= 0),
    CONSTRAINT ck_fact_cobro_total    CHECK (ingreso_total_usd = importe_usuario_usd + subsidio_empresa_usd),
    CONSTRAINT fk_fact_cobro_tiempo   FOREIGN KEY (tiempo_key)   REFERENCES dw.dim_tiempo (tiempo_key),
    CONSTRAINT fk_fact_cobro_usuario  FOREIGN KEY (usuario_key)  REFERENCES dw.dim_usuario (usuario_key),
    CONSTRAINT fk_fact_cobro_empresa  FOREIGN KEY (empresa_key)  REFERENCES dw.dim_empresa (empresa_key),
    CONSTRAINT fk_fact_cobro_contrato FOREIGN KEY (contrato_key) REFERENCES dw.dim_contrato (contrato_key),
    CONSTRAINT fk_fact_cobro_plan     FOREIGN KEY (plan_key)     REFERENCES dw.dim_plan (plan_key)
);

-- Hecho de reservas: grano = una reserva de un usuario sobre una clase programada
CREATE TABLE dw.fact_reserva (
    tiempo_key         INTEGER      NOT NULL,
    usuario_key        INTEGER      NOT NULL,
    empresa_key        INTEGER      NOT NULL,
    sede_key           INTEGER      NOT NULL,
    actividad_key      INTEGER      NOT NULL,
    estado_reserva_key INTEGER      NOT NULL,
    reserva_id         UUID         NOT NULL,
    actividad_id       UUID         NOT NULL,
    hora_clase         SMALLINT     NOT NULL,
    cantidad           SMALLINT     NOT NULL DEFAULT 1,
    es_cancelada       SMALLINT     NOT NULL,
    es_utilizada       SMALLINT     NOT NULL,
    horas_anticipacion NUMERIC(8,2),
    capacidad_clase    INTEGER      NOT NULL,
    CONSTRAINT uq_fact_reserva_id             UNIQUE (reserva_id),
    CONSTRAINT ck_fact_reserva_hora           CHECK (hora_clase BETWEEN 0 AND 23),
    CONSTRAINT ck_fact_reserva_cantidad       CHECK (cantidad = 1),
    CONSTRAINT ck_fact_reserva_cancelada      CHECK (es_cancelada IN (0, 1)),
    CONSTRAINT ck_fact_reserva_utilizada      CHECK (es_utilizada IN (0, 1)),
    CONSTRAINT ck_fact_reserva_capacidad      CHECK (capacidad_clase >= 0),
    CONSTRAINT fk_fact_reserva_tiempo         FOREIGN KEY (tiempo_key)         REFERENCES dw.dim_tiempo (tiempo_key),
    CONSTRAINT fk_fact_reserva_usuario        FOREIGN KEY (usuario_key)        REFERENCES dw.dim_usuario (usuario_key),
    CONSTRAINT fk_fact_reserva_empresa        FOREIGN KEY (empresa_key)        REFERENCES dw.dim_empresa (empresa_key),
    CONSTRAINT fk_fact_reserva_sede           FOREIGN KEY (sede_key)           REFERENCES dw.dim_sede (sede_key),
    CONSTRAINT fk_fact_reserva_actividad      FOREIGN KEY (actividad_key)      REFERENCES dw.dim_actividad (actividad_key),
    CONSTRAINT fk_fact_reserva_estado_reserva FOREIGN KEY (estado_reserva_key) REFERENCES dw.dim_estado_reserva (estado_reserva_key)
);

-- Comentarios de catalogo sobre las tablas de hechos
COMMENT ON TABLE dw.fact_checkin IS 'Hecho principal: una fila por visita registrada (grano atomico)';
COMMENT ON TABLE dw.fact_cobro IS 'Hecho financiero: una fila por cobro de suscripcion en USD';
COMMENT ON TABLE dw.fact_reserva IS 'Hecho de clases: una fila por reserva de usuario en una actividad';
