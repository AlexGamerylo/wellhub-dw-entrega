-- Inserta el miembro desconocido (-1) en todas las dimensiones y precarga
-- todas las combinaciones de las dos dimensiones basura (40 y 12 filas).
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/05_miembros_desconocidos.sql

-- Miembro desconocido (-1) en dw.dim_tiempo
INSERT INTO dw.dim_tiempo (
    tiempo_key, fecha, dia, dia_semana, nombre_dia, es_fin_semana,
    es_feriado, nombre_feriado, semana_anio, mes, nombre_mes, anio_mes,
    trimestre, nombre_trimestre, semestre, anio
)
VALUES (
    -1, NULL, 0, 0, 'Sin fecha', FALSE,
    FALSE, NULL, 0, 0, 'Sin fecha', '0000-00',
    0, '0000-T0', 0, 0
)
ON CONFLICT (tiempo_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_empresa
INSERT INTO dw.dim_empresa (
    empresa_key, empresa_id, nombre_comercial, identificacion_fiscal,
    pais_codigo, pais, estado, fecha_alta, rango_tamano,
    fecha_inicio, fecha_fin, es_actual, version
)
OVERRIDING SYSTEM VALUE
VALUES (
    -1, '00000000-0000-0000-0000-000000000000', 'Sin dato', '0000000000',
    'XX', 'Sin dato', 'SIN_DATO', NULL, 'Sin dato',
    DATE '1900-01-01', DATE '9999-12-31', TRUE, 1
)
ON CONFLICT (empresa_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_contrato
INSERT INTO dw.dim_contrato (
    contrato_key, contrato_id, modalidad_facturacion, porcentaje_subsidio,
    rango_subsidio, estado, fecha_inicio, fecha_fin
)
OVERRIDING SYSTEM VALUE
VALUES (
    -1, '00000000-0000-0000-0000-000000000000', 'SIN_DATO', 0,
    'Sin dato', 'SIN_DATO', NULL, NULL
)
ON CONFLICT (contrato_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_usuario
INSERT INTO dw.dim_usuario (
    usuario_key, usuario_id, tipo_usuario, pais_registro,
    estado_elegibilidad, fecha_alta, cohorte_alta,
    fecha_inicio, fecha_fin, es_actual, version
)
OVERRIDING SYSTEM VALUE
VALUES (
    -1, '00000000-0000-0000-0000-000000000000', 'SIN_DATO', 'XX',
    'SIN_DATO', NULL, '0000-00',
    DATE '1900-01-01', DATE '9999-12-31', TRUE, 1
)
ON CONFLICT (usuario_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_plan
INSERT INTO dw.dim_plan (
    plan_key, plan_id, codigo, nombre, nivel, precio_base, periodicidad,
    estado, fecha_inicio, fecha_fin, es_actual, version
)
OVERRIDING SYSTEM VALUE
VALUES (
    -1, '00000000-0000-0000-0000-000000000000', 'SIN_DATO', 'Sin dato', 0, 0, 'SIN_DATO',
    'SIN_DATO', DATE '1900-01-01', DATE '9999-12-31', TRUE, 1
)
ON CONFLICT (plan_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_sede
INSERT INTO dw.dim_sede (
    sede_key, sede_id, nombre_sede, ciudad, provincia, pais_codigo, pais,
    region, zona_horaria, radio_checkin_m, estado, partner_id, nombre_partner,
    tipo_partner, fecha_inicio, fecha_fin, es_actual, version
)
OVERRIDING SYSTEM VALUE
VALUES (
    -1, '00000000-0000-0000-0000-000000000000', 'Sin dato', 'Sin dato', 'Sin dato', 'XX', 'Sin dato',
    'Sin dato', 'UTC', 0, 'SIN_DATO', '00000000-0000-0000-0000-000000000000', 'Sin dato',
    'SIN_DATO', DATE '1900-01-01', DATE '9999-12-31', TRUE, 1
)
ON CONFLICT (sede_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_actividad
INSERT INTO dw.dim_actividad (actividad_key, nombre_actividad, categoria)
OVERRIDING SYSTEM VALUE
VALUES (-1, 'Sin dato', 'Sin dato')
ON CONFLICT (actividad_key) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_estado_checkin
INSERT INTO dw.dim_estado_checkin (estado_checkin_key, estado, metodo_validacion, con_reserva)
OVERRIDING SYSTEM VALUE
VALUES (-1, 'SIN_DATO', 'SIN_DATO', 'Sin dato')
ON CONFLICT (estado_checkin_key) DO NOTHING;

-- Combinaciones de la dimension basura dw.dim_estado_checkin (5 x 4 x 2 = 40 filas)
INSERT INTO dw.dim_estado_checkin (estado, metodo_validacion, con_reserva)
SELECT e.estado, m.metodo_validacion, r.con_reserva
FROM (VALUES
    ('PENDIENTE'),
    ('APROBADO'),
    ('RECHAZADO'),
    ('ANULADO'),
    ('LIQUIDADO')
) AS e(estado)
CROSS JOIN (VALUES
    ('QR'),
    ('CMS'),
    ('RECEPCION'),
    ('APLICACION')
) AS m(metodo_validacion)
CROSS JOIN (VALUES
    ('Sí'),
    ('No')
) AS r(con_reserva)
ON CONFLICT (estado, metodo_validacion, con_reserva) DO NOTHING;

-- Miembro desconocido (-1) en dw.dim_estado_reserva
INSERT INTO dw.dim_estado_reserva (estado_reserva_key, estado, origen)
OVERRIDING SYSTEM VALUE
VALUES (-1, 'SIN_DATO', 'SIN_DATO')
ON CONFLICT (estado_reserva_key) DO NOTHING;

-- Combinaciones de la dimension basura dw.dim_estado_reserva (4 x 3 = 12 filas)
INSERT INTO dw.dim_estado_reserva (estado, origen)
SELECT e.estado, o.origen
FROM (VALUES
    ('CONFIRMADA'),
    ('LISTA_ESPERA'),
    ('CANCELADA'),
    ('UTILIZADA')
) AS e(estado)
CROSS JOIN (VALUES
    ('APLICACION'),
    ('API'),
    ('CMS')
) AS o(origen)
ON CONFLICT (estado, origen) DO NOTHING;
