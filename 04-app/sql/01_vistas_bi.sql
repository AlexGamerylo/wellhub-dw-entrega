-- Esquema bi: capa de consumo del dashboard.
-- Vistas que aplanan cada hecho con sus dimensiones, para que la API consulte con nombres de
-- negocio y sin repetir los mismos JOIN en cada endpoint. Una vista no guarda datos: el
-- optimizador la expande dentro de la consulta y usa los indices de dw.
-- Los JOIN son LEFT JOIN a la clave primaria de cada dimension: como cada hecho apunta siempre
-- a una fila (los desconocidos usan la clave -1), el resultado es el mismo que con JOIN, pero
-- asi el optimizador puede quitar las dimensiones que la consulta no usa (join removal).
-- Ejecucion: psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 04-app/sql/01_vistas_bi.sql

CREATE SCHEMA IF NOT EXISTS bi;

-- Visitas: fact_checkin con tiempo, sede (y partner), plan, contrato, empresa y estado
CREATE OR REPLACE VIEW bi.vw_checkin AS
SELECT
    f.checkin_id,
    f.tiempo_key,
    t.fecha,
    t.anio,
    t.trimestre,
    t.nombre_trimestre,
    t.mes,
    t.anio_mes,
    t.dia_semana,
    t.nombre_dia,
    t.es_fin_semana,
    t.es_feriado,
    f.hora,
    s.sede_key,
    s.sede_id,
    s.nombre_sede,
    s.ciudad,
    s.provincia,
    s.pais_codigo,
    s.pais,
    s.region,
    s.partner_id,
    s.nombre_partner,
    s.tipo_partner,
    p.plan_key,
    p.codigo            AS plan_codigo,
    p.nombre            AS plan_nombre,
    p.nivel             AS plan_nivel,
    c.contrato_key,
    c.modalidad_facturacion,
    c.porcentaje_subsidio,
    c.rango_subsidio,
    e.empresa_key,
    e.empresa_id,
    e.nombre_comercial,
    e.rango_tamano,
    f.usuario_key,
    ec.estado,
    ec.metodo_validacion,
    ec.con_reserva,
    f.cantidad,
    f.es_aprobado,
    f.distancia_sede_m,
    f.minutos_confirmacion,
    f.tarifa_aplicada_usd,
    f.importe_partner_usd
FROM dw.fact_checkin f
LEFT JOIN dw.dim_tiempo t          ON t.tiempo_key = f.tiempo_key
LEFT JOIN dw.dim_sede s            ON s.sede_key = f.sede_key
LEFT JOIN dw.dim_plan p            ON p.plan_key = f.plan_key
LEFT JOIN dw.dim_contrato c        ON c.contrato_key = f.contrato_key
LEFT JOIN dw.dim_empresa e         ON e.empresa_key = f.empresa_key
LEFT JOIN dw.dim_estado_checkin ec ON ec.estado_checkin_key = f.estado_checkin_key;

COMMENT ON VIEW bi.vw_checkin IS 'Visitas con sus dimensiones aplanadas (grano: un check-in)';

-- Cobros: fact_cobro con tiempo, plan, contrato y empresa (un cobro no tiene sede)
CREATE OR REPLACE VIEW bi.vw_cobro AS
SELECT
    f.pago_usuario_id,
    f.tiempo_key,
    t.fecha,
    t.anio,
    t.trimestre,
    t.nombre_trimestre,
    t.mes,
    t.anio_mes,
    p.plan_key,
    p.codigo            AS plan_codigo,
    p.nombre            AS plan_nombre,
    p.nivel             AS plan_nivel,
    c.contrato_key,
    c.modalidad_facturacion,
    c.porcentaje_subsidio,
    c.rango_subsidio,
    e.empresa_key,
    e.empresa_id,
    e.nombre_comercial,
    e.pais_codigo       AS empresa_pais_codigo,
    f.usuario_key,
    f.estado_cobro,
    f.es_aprobado,
    f.importe_usuario_usd,
    f.subsidio_empresa_usd,
    f.ingreso_total_usd
FROM dw.fact_cobro f
LEFT JOIN dw.dim_tiempo t   ON t.tiempo_key = f.tiempo_key
LEFT JOIN dw.dim_plan p     ON p.plan_key = f.plan_key
LEFT JOIN dw.dim_contrato c ON c.contrato_key = f.contrato_key
LEFT JOIN dw.dim_empresa e  ON e.empresa_key = f.empresa_key;

COMMENT ON VIEW bi.vw_cobro IS 'Cobros de suscripcion con sus dimensiones (grano: un cobro)';

-- Reservas: fact_reserva con tiempo, sede, actividad, estado y empresa
CREATE OR REPLACE VIEW bi.vw_reserva AS
SELECT
    f.reserva_id,
    f.actividad_id,
    f.tiempo_key,
    t.fecha,
    t.anio,
    t.trimestre,
    t.mes,
    t.anio_mes,
    t.dia_semana,
    f.hora_clase,
    s.sede_key,
    s.nombre_sede,
    s.ciudad,
    s.pais_codigo,
    s.pais,
    s.tipo_partner,
    a.actividad_key,
    a.nombre_actividad,
    a.categoria,
    er.estado,
    er.origen,
    e.empresa_key,
    e.nombre_comercial,
    f.usuario_key,
    f.cantidad,
    f.es_cancelada,
    f.es_utilizada,
    f.horas_anticipacion,
    f.capacidad_clase,
    e.empresa_id
FROM dw.fact_reserva f
LEFT JOIN dw.dim_tiempo t          ON t.tiempo_key = f.tiempo_key
LEFT JOIN dw.dim_sede s            ON s.sede_key = f.sede_key
LEFT JOIN dw.dim_actividad a       ON a.actividad_key = f.actividad_key
LEFT JOIN dw.dim_estado_reserva er ON er.estado_reserva_key = f.estado_reserva_key
LEFT JOIN dw.dim_empresa e         ON e.empresa_key = f.empresa_key;

COMMENT ON VIEW bi.vw_reserva IS 'Reservas de clases con sus dimensiones (grano: una reserva)';

-- Valores de los filtros comunes: version vigente de cada dimension, sin el miembro desconocido
CREATE OR REPLACE VIEW bi.vw_opciones_filtro AS
SELECT DISTINCT 'pais' AS filtro, pais_codigo AS valor, pais AS texto, 0 AS orden
FROM dw.dim_sede
WHERE sede_key > 0 AND es_actual
UNION
SELECT DISTINCT 'tipo_partner', tipo_partner, INITCAP(tipo_partner), 0
FROM dw.dim_sede
WHERE sede_key > 0 AND es_actual
UNION
SELECT 'plan', codigo, nombre, nivel
FROM dw.dim_plan
WHERE plan_key > 0 AND es_actual
UNION
SELECT DISTINCT 'modalidad', modalidad_facturacion, INITCAP(REPLACE(modalidad_facturacion, '_', ' ')), 0
FROM dw.dim_contrato
WHERE contrato_key > 0
UNION
SELECT 'empresa', empresa_id::text, nombre_comercial, 0
FROM dw.dim_empresa
WHERE empresa_key > 0 AND es_actual;

COMMENT ON VIEW bi.vw_opciones_filtro IS 'Valores posibles de los filtros del dashboard';

-- La app se conecta con app_dashboard (miembro de rol_app_lectura): solo lectura
GRANT USAGE ON SCHEMA bi TO rol_app_lectura;
GRANT SELECT ON ALL TABLES IN SCHEMA bi TO rol_app_lectura;
