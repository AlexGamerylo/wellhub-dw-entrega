-- Crea las ocho dimensiones restantes del esquema dw (SCD tipo 1, SCD tipo 2 y basura).
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/03_dimensiones.sql

-- Elimina dimensiones previas para permitir reejecucion limpia
DROP TABLE IF EXISTS dw.dim_estado_reserva CASCADE;
DROP TABLE IF EXISTS dw.dim_estado_checkin CASCADE;
DROP TABLE IF EXISTS dw.dim_actividad CASCADE;
DROP TABLE IF EXISTS dw.dim_sede CASCADE;
DROP TABLE IF EXISTS dw.dim_plan CASCADE;
DROP TABLE IF EXISTS dw.dim_usuario CASCADE;
DROP TABLE IF EXISTS dw.dim_contrato CASCADE;
DROP TABLE IF EXISTS dw.dim_empresa CASCADE;

-- Dimension empresa (SCD tipo 2 en estado; jerarquia empresa -> pais)
CREATE TABLE dw.dim_empresa (
    empresa_key           INTEGER      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    empresa_id            UUID         NOT NULL,
    nombre_comercial      VARCHAR(150) NOT NULL,
    identificacion_fiscal VARCHAR(40)  NOT NULL,
    pais_codigo           CHAR(2)      NOT NULL,
    pais                  VARCHAR(60)  NOT NULL,
    estado                VARCHAR(20)  NOT NULL,
    fecha_alta            DATE,
    rango_tamano          VARCHAR(20)  NOT NULL,
    fecha_inicio          DATE         NOT NULL,
    fecha_fin             DATE         NOT NULL DEFAULT DATE '9999-12-31',
    es_actual             BOOLEAN      NOT NULL DEFAULT TRUE,
    version               SMALLINT     NOT NULL DEFAULT 1,
    CONSTRAINT uq_dim_empresa_bk_inicio UNIQUE (empresa_id, fecha_inicio),
    CONSTRAINT ck_dim_empresa_fechas    CHECK (fecha_fin >= fecha_inicio),
    CONSTRAINT ck_dim_empresa_version   CHECK (version >= 1)
);

-- Dimension contrato corporativo (SCD tipo 1)
CREATE TABLE dw.dim_contrato (
    contrato_key          INTEGER       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    contrato_id           UUID          NOT NULL,
    modalidad_facturacion VARCHAR(30)   NOT NULL,
    porcentaje_subsidio   NUMERIC(5,2)  NOT NULL DEFAULT 0,
    rango_subsidio        VARCHAR(20)   NOT NULL,
    estado                VARCHAR(20)   NOT NULL,
    fecha_inicio          DATE,
    fecha_fin             DATE,
    CONSTRAINT uq_dim_contrato_bk       UNIQUE (contrato_id),
    CONSTRAINT ck_dim_contrato_subsidio CHECK (porcentaje_subsidio BETWEEN 0 AND 100),
    CONSTRAINT ck_dim_contrato_fechas   CHECK (
        fecha_fin IS NULL OR fecha_inicio IS NULL OR fecha_fin >= fecha_inicio
    )
);

-- Dimension usuario sin datos personales (SCD tipo 2 en estado_elegibilidad)
CREATE TABLE dw.dim_usuario (
    usuario_key         INTEGER     GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    usuario_id          UUID        NOT NULL,
    tipo_usuario        VARCHAR(20) NOT NULL,
    pais_registro       CHAR(2)     NOT NULL,
    estado_elegibilidad VARCHAR(20) NOT NULL,
    fecha_alta          DATE,
    cohorte_alta        CHAR(7)     NOT NULL,
    fecha_inicio        DATE        NOT NULL,
    fecha_fin           DATE        NOT NULL DEFAULT DATE '9999-12-31',
    es_actual           BOOLEAN     NOT NULL DEFAULT TRUE,
    version             SMALLINT    NOT NULL DEFAULT 1,
    CONSTRAINT uq_dim_usuario_bk_inicio UNIQUE (usuario_id, fecha_inicio),
    CONSTRAINT ck_dim_usuario_fechas    CHECK (fecha_fin >= fecha_inicio),
    CONSTRAINT ck_dim_usuario_version   CHECK (version >= 1)
);

-- Dimension plan (SCD tipo 2 en precio_base y estado; jerarquia plan -> nivel)
CREATE TABLE dw.dim_plan (
    plan_key     INTEGER       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plan_id      UUID          NOT NULL,
    codigo       VARCHAR(30)   NOT NULL,
    nombre       VARCHAR(80)   NOT NULL,
    nivel        SMALLINT      NOT NULL,
    precio_base  NUMERIC(12,2) NOT NULL,
    periodicidad VARCHAR(15)   NOT NULL,
    estado       VARCHAR(20)   NOT NULL,
    fecha_inicio DATE          NOT NULL,
    fecha_fin    DATE          NOT NULL DEFAULT DATE '9999-12-31',
    es_actual    BOOLEAN       NOT NULL DEFAULT TRUE,
    version      SMALLINT      NOT NULL DEFAULT 1,
    CONSTRAINT uq_dim_plan_bk_inicio UNIQUE (plan_id, fecha_inicio),
    CONSTRAINT ck_dim_plan_precio    CHECK (precio_base >= 0),
    CONSTRAINT ck_dim_plan_fechas    CHECK (fecha_fin >= fecha_inicio),
    CONSTRAINT ck_dim_plan_version   CHECK (version >= 1)
);

-- Dimension sede con partner y geografia aplanados (SCD tipo 2 en estado)
CREATE TABLE dw.dim_sede (
    sede_key        INTEGER      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sede_id         UUID         NOT NULL,
    nombre_sede     VARCHAR(150) NOT NULL,
    ciudad          VARCHAR(100) NOT NULL,
    provincia       VARCHAR(100) NOT NULL,
    pais_codigo     CHAR(2)      NOT NULL,
    pais            VARCHAR(60)  NOT NULL,
    region          VARCHAR(60)  NOT NULL,
    zona_horaria    VARCHAR(50)  NOT NULL,
    radio_checkin_m INTEGER      NOT NULL,
    estado          VARCHAR(20)  NOT NULL,
    partner_id      UUID         NOT NULL,
    nombre_partner  VARCHAR(150) NOT NULL,
    tipo_partner    VARCHAR(30)  NOT NULL,
    fecha_inicio    DATE         NOT NULL,
    fecha_fin       DATE         NOT NULL DEFAULT DATE '9999-12-31',
    es_actual       BOOLEAN      NOT NULL DEFAULT TRUE,
    version         SMALLINT     NOT NULL DEFAULT 1,
    CONSTRAINT uq_dim_sede_bk_inicio UNIQUE (sede_id, fecha_inicio),
    CONSTRAINT ck_dim_sede_radio     CHECK (sede_key = -1 OR radio_checkin_m > 0),
    CONSTRAINT ck_dim_sede_fechas    CHECK (fecha_fin >= fecha_inicio),
    CONSTRAINT ck_dim_sede_version   CHECK (version >= 1)
);

-- Dimension actividad por tipo normalizado (SCD tipo 1; jerarquia actividad -> categoria)
CREATE TABLE dw.dim_actividad (
    actividad_key    INTEGER      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre_actividad VARCHAR(100) NOT NULL,
    categoria        VARCHAR(40)  NOT NULL,
    CONSTRAINT uq_dim_actividad_bk UNIQUE (nombre_actividad)
);

-- Dimension basura para combinaciones de estado, metodo de validacion y reserva de check-ins
CREATE TABLE dw.dim_estado_checkin (
    estado_checkin_key INTEGER     GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    estado             VARCHAR(20) NOT NULL,
    metodo_validacion  VARCHAR(30) NOT NULL,
    con_reserva        VARCHAR(10) NOT NULL,
    CONSTRAINT uq_dim_estado_checkin UNIQUE (estado, metodo_validacion, con_reserva)
);

-- Dimension basura para combinaciones de estado y origen de reservas
CREATE TABLE dw.dim_estado_reserva (
    estado_reserva_key INTEGER     GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    estado             VARCHAR(20) NOT NULL,
    origen             VARCHAR(20) NOT NULL,
    CONSTRAINT uq_dim_estado_reserva UNIQUE (estado, origen)
);

-- Comentarios de catalogo sobre las dimensiones
COMMENT ON TABLE dw.dim_empresa IS 'Empresas clientes con historial SCD tipo 2 en estado';
COMMENT ON TABLE dw.dim_contrato IS 'Contratos corporativos y condiciones de subsidio (SCD tipo 1)';
COMMENT ON TABLE dw.dim_usuario IS 'Usuarios sin datos personales con historial SCD tipo 2 en estado_elegibilidad';
COMMENT ON TABLE dw.dim_plan IS 'Planes de suscripcion con historial SCD tipo 2 en precio_base y estado';
COMMENT ON TABLE dw.dim_sede IS 'Sedes con partner y jerarquia geografica aplanados (SCD tipo 2 en estado)';
COMMENT ON TABLE dw.dim_actividad IS 'Catalogo deduplicado de tipos de actividad y categoria (SCD tipo 1)';
COMMENT ON TABLE dw.dim_estado_checkin IS 'Dimension basura con las 40 combinaciones de estado, metodo y reserva';
COMMENT ON TABLE dw.dim_estado_reserva IS 'Dimension basura con las 12 combinaciones de estado y origen de reserva';
