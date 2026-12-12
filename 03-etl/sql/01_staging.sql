-- Copias de trabajo del ETL. Las validaciones se aplican después de extraer.
BEGIN;
CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.stg_empresa (
    empresa_id TEXT,
    nombre_comercial TEXT,
    identificacion_fiscal TEXT,
    pais_codigo TEXT,
    estado TEXT,
    fecha_alta TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_contrato_empresa (
    contrato_id TEXT,
    empresa_id TEXT,
    modalidad_facturacion TEXT,
    porcentaje_subsidio TEXT,
    estado TEXT,
    fecha_inicio TEXT,
    fecha_fin TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_usuario (
    usuario_id TEXT,
    empresa_id TEXT,
    tipo_usuario TEXT,
    pais_registro TEXT,
    estado_elegibilidad TEXT,
    fecha_alta TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_plan (
    plan_id TEXT,
    codigo TEXT,
    nombre TEXT,
    nivel TEXT,
    precio_base TEXT,
    moneda TEXT,
    periodicidad TEXT,
    estado TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_suscripcion (
    suscripcion_id TEXT,
    usuario_id TEXT,
    plan_id TEXT,
    contrato_id TEXT,
    fecha_inicio TEXT,
    fecha_fin TEXT,
    subsidio_empresa TEXT,
    moneda TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_partner (
    partner_id TEXT,
    nombre_comercial TEXT,
    tipo_partner TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_sede (
    sede_id TEXT,
    partner_id TEXT,
    nombre TEXT,
    ciudad TEXT,
    pais_codigo TEXT,
    zona_horaria TEXT,
    radio_checkin_m TEXT,
    estado TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_plan_sede (
    plan_id TEXT,
    sede_id TEXT,
    vigente_desde TEXT,
    vigente_hasta TEXT,
    tarifa_checkin TEXT,
    moneda TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_actividad (
    actividad_id TEXT,
    sede_id TEXT,
    nombre TEXT,
    inicio TEXT,
    capacidad TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_reserva (
    reserva_id TEXT,
    usuario_id TEXT,
    actividad_id TEXT,
    fecha_reserva TEXT,
    estado TEXT,
    origen TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_checkin (
    checkin_id TEXT,
    suscripcion_id TEXT,
    sede_id TEXT,
    reserva_id TEXT,
    fecha_hora TEXT,
    estado TEXT,
    metodo_validacion TEXT,
    confirmado_partner_en TEXT,
    distancia_sede_m TEXT,
    clave_idempotencia TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_pago_suscripcion (
    pago_usuario_id TEXT,
    suscripcion_id TEXT,
    importe TEXT,
    moneda TEXT,
    estado TEXT,
    fecha_creacion TEXT,
    fecha_confirmacion TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_ubicaciones (
    alias TEXT,
    ciudad TEXT,
    provincia TEXT,
    pais_codigo TEXT,
    pais TEXT,
    region TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_actividades_catalogo (
    alias TEXT,
    actividad TEXT,
    categoria TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_feriados (
    fecha TEXT,
    nombre TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS staging.stg_tipos_cambio (
    anio_mes TEXT,
    moneda TEXT,
    usd_por_unidad TEXT,
    fecha_carga TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);
COMMIT;
