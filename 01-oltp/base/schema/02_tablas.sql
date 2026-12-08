-- Tablas de Wellhub (modelo normalizado, 3FN)

SET search_path TO wellhub, public;

CREATE TABLE empresa (
    empresa_id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    razon_social          VARCHAR(180) NOT NULL,
    nombre_comercial      VARCHAR(150) NOT NULL,
    identificacion_fiscal VARCHAR(40)  NOT NULL,
    pais_codigo           CHAR(2)      NOT NULL,
    estado                VARCHAR(20)  NOT NULL DEFAULT 'ACTIVA'
                          CHECK (estado IN ('ACTIVA','SUSPENDIDA','TERMINADA')),
    fecha_alta            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    fecha_baja            TIMESTAMPTZ,
    CONSTRAINT uq_empresa_fiscal UNIQUE (pais_codigo, identificacion_fiscal),
    CONSTRAINT ck_empresa_fechas CHECK (fecha_baja IS NULL OR fecha_baja >= fecha_alta)
);

CREATE TABLE contrato_empresa (
    contrato_id           UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    empresa_id            UUID         NOT NULL REFERENCES empresa(empresa_id),
    fecha_inicio          DATE         NOT NULL,
    fecha_fin             DATE,
    modalidad_facturacion VARCHAR(30)  NOT NULL
                          CHECK (modalidad_facturacion IN ('COPAGO','SUBSIDIO','PAGO_CORPORATIVO')),
    porcentaje_subsidio   NUMERIC(5,2) NOT NULL DEFAULT 0
                          CHECK (porcentaje_subsidio BETWEEN 0 AND 100),
    moneda                CHAR(3)      NOT NULL,
    estado                VARCHAR(20)  NOT NULL DEFAULT 'BORRADOR'
                          CHECK (estado IN ('BORRADOR','ACTIVO','SUSPENDIDO','FINALIZADO')),
    CONSTRAINT ck_contrato_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio)
);

-- Lista que manda RR. HH. antes de que el empleado se registre
CREATE TABLE elegibilidad (
    elegibilidad_id    UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    empresa_id         UUID         NOT NULL REFERENCES empresa(empresa_id),
    email_normalizado  VARCHAR(254) NOT NULL,
    codigo_empleado    VARCHAR(50),
    fecha_carga        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    vigente_hasta      DATE,
    estado             VARCHAR(20)  NOT NULL DEFAULT 'ELEGIBLE'
                       CHECK (estado IN ('ELEGIBLE','REVOCADO')),
    CONSTRAINT uq_elegibilidad UNIQUE (empresa_id, email_normalizado)
);

-- La contraseña no se guarda aquí, la maneja el servicio de login
CREATE TABLE usuario (
    usuario_id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    empresa_id          UUID         NOT NULL REFERENCES empresa(empresa_id),
    titular_id          UUID         REFERENCES usuario(usuario_id),
    email_normalizado   VARCHAR(254) NOT NULL UNIQUE,
    nombres             VARCHAR(100) NOT NULL,
    apellidos           VARCHAR(100) NOT NULL,
    pais_registro       CHAR(2)      NOT NULL,
    tipo_usuario        VARCHAR(20)  NOT NULL
                        CHECK (tipo_usuario IN ('EMPLEADO','FAMILIAR')),
    estado_elegibilidad VARCHAR(20)  NOT NULL DEFAULT 'PENDIENTE'
                        CHECK (estado_elegibilidad IN ('PENDIENTE','ELEGIBLE','SUSPENDIDO','TERMINADO')),
    fecha_alta          TIMESTAMPTZ  NOT NULL DEFAULT now(),
    fecha_baja          TIMESTAMPTZ,
    -- familiar siempre con titular, empleado nunca
    CONSTRAINT ck_usuario_titular CHECK (
        (tipo_usuario = 'EMPLEADO' AND titular_id IS NULL) OR
        (tipo_usuario = 'FAMILIAR' AND titular_id IS NOT NULL)
    )
);

CREATE TABLE plan (
    plan_id      UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    codigo       VARCHAR(30)   NOT NULL UNIQUE,
    nombre       VARCHAR(80)   NOT NULL,
    nivel        SMALLINT      NOT NULL CHECK (nivel > 0),
    precio_base  NUMERIC(12,2) NOT NULL CHECK (precio_base >= 0),
    moneda       CHAR(3)       NOT NULL,
    periodicidad VARCHAR(15)   NOT NULL CHECK (periodicidad IN ('MENSUAL','ANUAL')),
    estado       VARCHAR(20)   NOT NULL DEFAULT 'ACTIVO'
                 CHECK (estado IN ('ACTIVO','RETIRADO'))
);

CREATE TABLE suscripcion (
    suscripcion_id   UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id       UUID          NOT NULL REFERENCES usuario(usuario_id),
    plan_id          UUID          NOT NULL REFERENCES plan(plan_id),
    contrato_id      UUID          NOT NULL REFERENCES contrato_empresa(contrato_id),
    fecha_inicio     DATE          NOT NULL,
    fecha_fin        DATE,
    precio_usuario   NUMERIC(12,2) NOT NULL CHECK (precio_usuario >= 0),
    subsidio_empresa NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (subsidio_empresa >= 0),
    moneda           CHAR(3)       NOT NULL,
    estado           VARCHAR(20)   NOT NULL DEFAULT 'ACTIVA'
                     CHECK (estado IN ('ACTIVA','PAUSADA','CANCELADA','VENCIDA')),
    proximo_cobro    DATE,
    CONSTRAINT ck_suscripcion_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio)
);

CREATE TABLE partner (
    partner_id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    razon_social          VARCHAR(180) NOT NULL,
    nombre_comercial      VARCHAR(150) NOT NULL,
    tipo_partner          VARCHAR(30)  NOT NULL
                          CHECK (tipo_partner IN ('GIMNASIO','ESTUDIO','APP','ENTRENADOR','OTRO')),
    identificacion_fiscal VARCHAR(40)  NOT NULL,
    pais_codigo           CHAR(2)      NOT NULL,
    estado                VARCHAR(20)  NOT NULL DEFAULT 'EN_REVISION'
                          CHECK (estado IN ('EN_REVISION','ACTIVO','SUSPENDIDO','TERMINADO')),
    fecha_alta            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_partner_fiscal UNIQUE (pais_codigo, identificacion_fiscal)
);

CREATE TABLE sede (
    sede_id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    partner_id         UUID         NOT NULL REFERENCES partner(partner_id),
    nombre             VARCHAR(150) NOT NULL,
    direccion          VARCHAR(250) NOT NULL,
    ciudad             VARCHAR(100) NOT NULL,
    pais_codigo        CHAR(2)      NOT NULL,
    latitud            NUMERIC(9,6) NOT NULL CHECK (latitud BETWEEN -90 AND 90),
    longitud           NUMERIC(9,6) NOT NULL CHECK (longitud BETWEEN -180 AND 180),
    zona_horaria       VARCHAR(50)  NOT NULL,
    radio_checkin_m    INTEGER      NOT NULL DEFAULT 150 CHECK (radio_checkin_m > 0),
    codigo_externo_cms VARCHAR(100),
    estado             VARCHAR(20)  NOT NULL DEFAULT 'ACTIVA'
                       CHECK (estado IN ('ACTIVA','SUSPENDIDA','CERRADA'))
);

CREATE TABLE plan_sede (
    plan_id        UUID          NOT NULL REFERENCES plan(plan_id),
    sede_id        UUID          NOT NULL REFERENCES sede(sede_id),
    vigente_desde  DATE          NOT NULL,
    vigente_hasta  DATE,
    tarifa_checkin NUMERIC(12,4) NOT NULL CHECK (tarifa_checkin >= 0),
    moneda         CHAR(3)       NOT NULL,
    limite_diario  SMALLINT      NOT NULL DEFAULT 1 CHECK (limite_diario > 0),
    estado         VARCHAR(20)   NOT NULL DEFAULT 'ACTIVA'
                   CHECK (estado IN ('ACTIVA','SUSPENDIDA')),
    PRIMARY KEY (plan_id, sede_id, vigente_desde),
    CONSTRAINT ck_plan_sede_fechas CHECK (vigente_hasta IS NULL OR vigente_hasta >= vigente_desde),
    -- no puede haber dos tarifas vigentes a la vez para el mismo plan y sede
    CONSTRAINT ex_plan_sede_vigencia EXCLUDE USING gist (
        plan_id WITH =, sede_id WITH =,
        daterange(vigente_desde, vigente_hasta, '[]') WITH &&
    )
);

CREATE TABLE actividad (
    actividad_id   UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    sede_id        UUID         NOT NULL REFERENCES sede(sede_id),
    codigo_externo VARCHAR(100),
    nombre         VARCHAR(150) NOT NULL,
    inicio         TIMESTAMPTZ  NOT NULL,
    fin            TIMESTAMPTZ  NOT NULL,
    capacidad      INTEGER      NOT NULL CHECK (capacidad >= 0),
    estado         VARCHAR(20)  NOT NULL DEFAULT 'PROGRAMADA'
                   CHECK (estado IN ('PROGRAMADA','CANCELADA','COMPLETADA')),
    CONSTRAINT ck_actividad_horario CHECK (fin > inicio)
);

CREATE TABLE reserva (
    reserva_id        UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id        UUID        NOT NULL REFERENCES usuario(usuario_id),
    actividad_id      UUID        NOT NULL REFERENCES actividad(actividad_id),
    fecha_reserva     TIMESTAMPTZ NOT NULL DEFAULT now(),
    estado            VARCHAR(20) NOT NULL DEFAULT 'CONFIRMADA'
                      CHECK (estado IN ('CONFIRMADA','LISTA_ESPERA','CANCELADA','UTILIZADA')),
    fecha_cancelacion TIMESTAMPTZ,
    origen            VARCHAR(20) NOT NULL DEFAULT 'APLICACION'
                      CHECK (origen IN ('APLICACION','API','CMS')),
    version           INTEGER     NOT NULL DEFAULT 1,
    CONSTRAINT ck_reserva_cancelacion CHECK (
        (estado = 'CANCELADA') = (fecha_cancelacion IS NOT NULL)
    )
);
-- se puede volver a reservar si la anterior se canceló
CREATE UNIQUE INDEX uq_reserva_activa
    ON reserva (usuario_id, actividad_id)
    WHERE estado <> 'CANCELADA';

-- No se guarda la ubicación GPS, solo la distancia a la sede
CREATE TABLE checkin (
    checkin_id            UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    suscripcion_id        UUID         NOT NULL REFERENCES suscripcion(suscripcion_id),
    sede_id               UUID         NOT NULL REFERENCES sede(sede_id),
    reserva_id            UUID         REFERENCES reserva(reserva_id),
    fecha_hora            TIMESTAMPTZ  NOT NULL,
    estado                VARCHAR(20)  NOT NULL DEFAULT 'PENDIENTE'
                          CHECK (estado IN ('PENDIENTE','APROBADO','RECHAZADO','ANULADO','LIQUIDADO')),
    metodo_validacion     VARCHAR(30)  NOT NULL
                          CHECK (metodo_validacion IN ('QR','CMS','RECEPCION','APLICACION')),
    confirmado_partner_en TIMESTAMPTZ,
    distancia_sede_m      INTEGER      CHECK (distancia_sede_m >= 0),
    hash_dispositivo      VARCHAR(128),
    clave_idempotencia    VARCHAR(100) NOT NULL UNIQUE,
    motivo_rechazo        VARCHAR(200),
    CONSTRAINT ck_checkin_rechazo CHECK (estado <> 'RECHAZADO' OR motivo_rechazo IS NOT NULL)
);

CREATE TABLE pago_suscripcion (
    pago_usuario_id    UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    suscripcion_id     UUID          NOT NULL REFERENCES suscripcion(suscripcion_id),
    referencia_externa VARCHAR(120)  UNIQUE,
    importe            NUMERIC(12,2) NOT NULL CHECK (importe >= 0),
    moneda             CHAR(3)       NOT NULL,
    estado             VARCHAR(20)   NOT NULL DEFAULT 'PENDIENTE'
                       CHECK (estado IN ('PENDIENTE','APROBADO','RECHAZADO','REEMBOLSADO')),
    fecha_creacion     TIMESTAMPTZ   NOT NULL DEFAULT now(),
    fecha_confirmacion TIMESTAMPTZ,
    -- token del procesador, nunca el número de tarjeta
    token_metodo_pago  VARCHAR(180),
    codigo_resultado   VARCHAR(50)
);

CREATE TABLE pago_partner (
    pago_partner_id     UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    partner_id          UUID          NOT NULL REFERENCES partner(partner_id),
    periodo_inicio      DATE          NOT NULL,
    periodo_fin         DATE          NOT NULL,
    cantidad_checkins   INTEGER       NOT NULL CHECK (cantidad_checkins >= 0),
    importe_bruto       NUMERIC(14,2) NOT NULL,
    ajustes             NUMERIC(14,2) NOT NULL DEFAULT 0,
    importe_neto        NUMERIC(14,2) NOT NULL,
    moneda              CHAR(3)       NOT NULL,
    estado              VARCHAR(20)   NOT NULL DEFAULT 'CALCULADO'
                        CHECK (estado IN ('CALCULADO','APROBADO','ENVIADO','PAGADO','RECHAZADO')),
    fecha_pago          TIMESTAMPTZ,
    referencia_bancaria VARCHAR(120),
    CONSTRAINT uq_pago_partner_periodo UNIQUE (partner_id, periodo_inicio, periodo_fin, moneda),
    CONSTRAINT ck_pago_partner_periodo CHECK (periodo_fin >= periodo_inicio),
    CONSTRAINT ck_pago_partner_neto    CHECK (importe_neto = importe_bruto + ajustes)
);

CREATE TABLE detalle_pago_partner (
    detalle_pago_id UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    pago_partner_id UUID          NOT NULL REFERENCES pago_partner(pago_partner_id),
    checkin_id      UUID          NOT NULL UNIQUE REFERENCES checkin(checkin_id),
    tarifa_aplicada NUMERIC(12,4) NOT NULL,
    importe_ajuste  NUMERIC(12,4) NOT NULL DEFAULT 0,
    importe_final   NUMERIC(12,4) NOT NULL,
    motivo_ajuste   VARCHAR(200),
    CONSTRAINT ck_detalle_importe CHECK (importe_final = tarifa_aplicada + importe_ajuste),
    CONSTRAINT ck_detalle_motivo  CHECK (importe_ajuste = 0 OR motivo_ajuste IS NOT NULL)
);

-- Solo se inserta (ver security/05_auditoria.sql)
CREATE TABLE auditoria_evento (
    evento_id       BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fecha_hora      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    actor_id        UUID,
    rol_actor       VARCHAR(50)  NOT NULL,
    accion          VARCHAR(30)  NOT NULL,
    entidad         VARCHAR(50)  NOT NULL,
    entidad_id      UUID,
    direccion_ip    INET,
    datos_cambio    JSONB,
    hash_integridad VARCHAR(128) NOT NULL
);
