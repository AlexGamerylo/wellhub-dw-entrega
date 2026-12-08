-- Datos de prueba
-- Cantidad de check-ins: wellhub.escala (1 = 1 millón)
--   PGOPTIONS='-c wellhub.escala=5' psql -d wellhub -f ...

SET search_path TO wellhub, public;
-- semilla fija para que a todos les salgan los mismos datos
SELECT setseed(0.42);

-- Ciudades donde hay sedes
CREATE TEMP TABLE t_ciudad (pais CHAR(2), ciudad TEXT, tz TEXT, moneda CHAR(3), lat NUMERIC, lon NUMERIC);
INSERT INTO t_ciudad VALUES
 ('EC','Guayaquil','America/Guayaquil','USD',-2.170998,-79.922359),
 ('EC','Samborondón','America/Guayaquil','USD',-1.962800,-79.723900),
 ('EC','Quito','America/Guayaquil','USD',-0.180653,-78.467834),
 ('EC','Cuenca','America/Guayaquil','USD',-2.900128,-79.005896),
 ('EC','Manta','America/Guayaquil','USD',-0.967653,-80.708910),
 ('PE','Lima','America/Lima','PEN',-12.046374,-77.042793),
 ('CO','Bogotá','America/Bogota','COP',4.710989,-74.072090),
 ('MX','Ciudad de México','America/Mexico_City','MXN',19.432608,-99.133209),
 ('BR','São Paulo','America/Sao_Paulo','BRL',-23.550520,-46.633308);
ALTER TABLE t_ciudad ADD COLUMN id SERIAL;

-- Planes
INSERT INTO plan (codigo, nombre, nivel, precio_base, moneda, periodicidad) VALUES
 ('STARTER', 'Starter',  1,  9.99, 'USD', 'MENSUAL'),
 ('BASIC',   'Basic',    2, 24.99, 'USD', 'MENSUAL'),
 ('SILVER',  'Silver',   3, 49.99, 'USD', 'MENSUAL'),
 ('GOLD',    'Gold',     4, 79.99, 'USD', 'MENSUAL'),
 ('DIAMOND', 'Diamond',  5,129.99, 'USD', 'MENSUAL');

-- Empresas y contratos
INSERT INTO empresa (razon_social, nombre_comercial, identificacion_fiscal, pais_codigo, estado, fecha_alta)
SELECT 'Empresa ' || g || ' S.A.', 'Empresa ' || g,
       lpad((1790000000001 + g)::text, 13, '0'),
       CASE WHEN g % 10 < 7 THEN 'EC' WHEN g % 10 < 8 THEN 'PE' WHEN g % 10 < 9 THEN 'CO' ELSE 'MX' END,
       CASE WHEN g % 50 = 0 THEN 'SUSPENDIDA' ELSE 'ACTIVA' END,
       timestamptz '2024-06-01' + (g || ' days')::interval
FROM generate_series(1, 200) g;

INSERT INTO contrato_empresa (empresa_id, fecha_inicio, modalidad_facturacion, porcentaje_subsidio, moneda, estado)
SELECT empresa_id, date '2025-01-01',
       (ARRAY['COPAGO','SUBSIDIO','PAGO_CORPORATIVO'])[1 + floor(random()*3)::int],
       round((random()*100)::numeric, 2), 'USD', 'ACTIVO'
FROM empresa;

-- Usuarios: primero empleados, después familiares
CREATE TEMP TABLE t_emp AS
SELECT row_number() OVER (ORDER BY empresa_id) AS rn, empresa_id, pais_codigo FROM empresa;

INSERT INTO usuario (empresa_id, email_normalizado, nombres, apellidos, pais_registro,
                     tipo_usuario, estado_elegibilidad, fecha_alta)
SELECT e.empresa_id, 'empleado' || g || '@correo.test',
       (ARRAY['Ana','Luis','María','Carlos','Sofía','Jorge','Valeria','Andrés','Camila','Diego'])[1 + g % 10],
       (ARRAY['Pérez','Zambrano','Mendoza','Vera','Cedeño','Torres','Romero','Castro'])[1 + g % 8],
       e.pais_codigo, 'EMPLEADO',
       CASE WHEN g % 40 = 0 THEN 'SUSPENDIDO' ELSE 'ELEGIBLE' END,
       timestamptz '2025-01-01' + (random() * interval '150 days')
FROM generate_series(1, 25000) g
JOIN t_emp e ON e.rn = 1 + g % 200;

INSERT INTO elegibilidad (empresa_id, email_normalizado, codigo_empleado, fecha_carga)
SELECT empresa_id, email_normalizado, 'EMP-' || substr(usuario_id::text, 1, 8), fecha_alta - interval '3 days'
FROM usuario;

CREATE TEMP TABLE t_titular AS
SELECT row_number() OVER (ORDER BY usuario_id) AS rn, usuario_id, empresa_id, pais_registro, apellidos
FROM usuario WHERE tipo_usuario = 'EMPLEADO';

INSERT INTO usuario (empresa_id, titular_id, email_normalizado, nombres, apellidos, pais_registro,
                     tipo_usuario, estado_elegibilidad, fecha_alta)
SELECT t.empresa_id, t.usuario_id, 'familiar' || g || '@correo.test',
       (ARRAY['Mateo','Lucía','Emilia','Tomás','Isabella'])[1 + g % 5], t.apellidos,
       t.pais_registro, 'FAMILIAR', 'ELEGIBLE',
       timestamptz '2025-02-01' + (random() * interval '120 days')
FROM generate_series(1, 5000) g
JOIN t_titular t ON t.rn = 1 + (g * 7) % 25000;

-- Una suscripción por usuario (más gente en los planes baratos)
CREATE TEMP TABLE t_plan AS SELECT row_number() OVER (ORDER BY nivel) AS rn, plan_id, nivel, precio_base FROM plan;

INSERT INTO suscripcion (usuario_id, plan_id, contrato_id, fecha_inicio, precio_usuario,
                         subsidio_empresa, moneda, estado, proximo_cobro)
SELECT u.usuario_id, p.plan_id, c.contrato_id, u.fecha_alta::date,
       round(p.precio_base * (1 - c.porcentaje_subsidio / 100), 2),
       round(p.precio_base * c.porcentaje_subsidio / 100, 2),
       'USD',
       CASE WHEN u.estado_elegibilidad = 'SUSPENDIDO' THEN 'PAUSADA' ELSE 'ACTIVA' END,
       date '2026-11-01'
FROM (SELECT usuario_id, empresa_id, fecha_alta, estado_elegibilidad,
             CASE WHEN r < 0.35 THEN 1 WHEN r < 0.65 THEN 2 WHEN r < 0.85 THEN 3 WHEN r < 0.96 THEN 4 ELSE 5 END AS plan_rn
      FROM (SELECT *, random() AS r FROM usuario) x) u
JOIN t_plan p ON p.rn = u.plan_rn
JOIN contrato_empresa c ON c.empresa_id = u.empresa_id;

-- Partners y sedes
INSERT INTO partner (razon_social, nombre_comercial, tipo_partner, identificacion_fiscal, pais_codigo, estado, fecha_alta)
SELECT 'Partner ' || g || ' Cía. Ltda.',
       (ARRAY['Iron','Zen','Fit','Pulse','Core','Flow','Box','Aqua'])[1 + g % 8] || ' ' || g,
       (ARRAY['GIMNASIO','GIMNASIO','GIMNASIO','ESTUDIO','ESTUDIO','ENTRENADOR','OTRO'])[1 + g % 7],
       lpad((990000000001 + g)::text, 13, '0'),
       c.pais, 'ACTIVO', timestamptz '2024-01-01' + (g || ' days')::interval
FROM generate_series(1, 400) g
JOIN t_ciudad c ON c.id = 1 + (g % 9);

CREATE TEMP TABLE t_partner AS
SELECT row_number() OVER (ORDER BY partner_id) AS rn, partner_id, pais_codigo FROM partner;

INSERT INTO sede (partner_id, nombre, direccion, ciudad, pais_codigo, latitud, longitud, zona_horaria, codigo_externo_cms)
SELECT p.partner_id, 'Sede ' || g, 'Av. Principal ' || g, c.ciudad, c.pais,
       c.lat + (random() - 0.5) / 10, c.lon + (random() - 0.5) / 10, c.tz, 'CMS-' || g
FROM generate_series(1, 1200) g
JOIN t_partner p ON p.rn = 1 + g % 400
JOIN (SELECT *, row_number() OVER (PARTITION BY pais ORDER BY id) AS rn_pais,
                count(*)     OVER (PARTITION BY pais)             AS n_pais
      FROM t_ciudad) c
  ON c.pais = p.pais_codigo AND c.rn_pais = 1 + g % c.n_pais;

-- Cada sede tiene un nivel mínimo y la aceptan los planes de ese nivel para arriba.
-- Dos tarifas: hasta marzo 2026 y desde abril 2026 (5 % más)
CREATE TEMP TABLE t_sede_nivel AS
SELECT s.sede_id, s.pais_codigo,
       CASE WHEN r < 0.40 THEN 1 WHEN r < 0.65 THEN 2 WHEN r < 0.85 THEN 3 WHEN r < 0.95 THEN 4 ELSE 5 END AS nivel_min
FROM (SELECT *, random() AS r FROM sede) s;

INSERT INTO plan_sede (plan_id, sede_id, vigente_desde, vigente_hasta, tarifa_checkin, moneda, limite_diario)
SELECT p.plan_id, s.sede_id, v.desde, v.hasta,
       round((2.50 + 1.50 * s.nivel_min + 0.25 * p.nivel) * v.factor, 4),
       (SELECT moneda FROM t_ciudad WHERE pais = s.pais_codigo LIMIT 1), 1
FROM t_sede_nivel s
JOIN plan p ON p.nivel >= s.nivel_min
CROSS JOIN (VALUES (date '2025-01-01', date '2026-03-31', 1.00),
                   (date '2026-04-01', NULL::date,         1.05)) v(desde, hasta, factor);

-- Actividades y reservas
CREATE TEMP TABLE t_sede AS SELECT row_number() OVER (ORDER BY sede_id) AS rn, sede_id FROM sede;

INSERT INTO actividad (sede_id, nombre, inicio, fin, capacidad, estado)
SELECT s.sede_id,
       (ARRAY['Spinning','Yoga','Crossfit','Pilates','Boxeo','Funcional','Natación'])[1 + g % 7],
       ts, ts + interval '1 hour', 10 + g % 30,
       CASE WHEN ts < timestamptz '2026-10-01' THEN 'COMPLETADA' ELSE 'PROGRAMADA' END
FROM (SELECT g, timestamptz '2025-10-01 06:00' + (random() * interval '400 days') AS ts
      FROM generate_series(1, 30000) g) a
JOIN t_sede s ON s.rn = 1 + a.g % 1200;

CREATE TEMP TABLE t_act AS SELECT row_number() OVER (ORDER BY actividad_id) AS rn, actividad_id, inicio FROM actividad;
CREATE TEMP TABLE t_usu AS SELECT row_number() OVER (ORDER BY usuario_id) AS rn, usuario_id FROM usuario;

INSERT INTO reserva (usuario_id, actividad_id, fecha_reserva, estado, fecha_cancelacion)
SELECT DISTINCT ON (u.usuario_id, a.actividad_id)
       u.usuario_id, a.actividad_id, a.inicio - interval '2 days',
       CASE WHEN x.r < 0.10 THEN 'CANCELADA' WHEN a.inicio < timestamptz '2026-10-01' THEN 'UTILIZADA' ELSE 'CONFIRMADA' END,
       CASE WHEN x.r < 0.10 THEN a.inicio - interval '1 day' END
FROM (SELECT g, 1 + floor(random() * 30000)::int AS u_rn, 1 + floor(random() * 30000)::int AS a_rn, random() AS r
      FROM generate_series(1, 100000) g) x
JOIN t_usu u ON u.rn = x.u_rn
JOIN t_act a ON a.rn = x.a_rn;

-- Check-ins de oct 2025 a oct 2026, siempre en sedes que acepta el plan
CREATE TEMP TABLE t_sus AS
SELECT row_number() OVER (ORDER BY suscripcion_id) AS rn, suscripcion_id, plan_id FROM suscripcion;
CREATE TEMP TABLE t_ps AS
SELECT plan_id, sede_id, row_number() OVER (PARTITION BY plan_id ORDER BY sede_id) AS rn
FROM (SELECT DISTINCT plan_id, sede_id FROM plan_sede) x;
CREATE TEMP TABLE t_ps_n AS SELECT plan_id, count(*) AS n FROM t_ps GROUP BY plan_id;
CREATE INDEX ON t_ps (plan_id, rn);
ANALYZE t_sus; ANALYZE t_ps; ANALYZE t_ps_n;

DO $$
DECLARE
    v_escala INT := coalesce(nullif(current_setting('wellhub.escala', true), ''), '1')::int;
    v_total  INT := 1000000 * v_escala;
    v_nsus   INT := (SELECT count(*) FROM t_sus);
BEGIN
    RAISE NOTICE 'Generando % check-ins (escala %)...', v_total, v_escala;

    INSERT INTO checkin (suscripcion_id, sede_id, fecha_hora, estado, metodo_validacion,
                         confirmado_partner_en, distancia_sede_m, hash_dispositivo,
                         clave_idempotencia, motivo_rechazo)
    SELECT s.suscripcion_id, ps.sede_id, r.fh,
           CASE WHEN r.r_est < 0.90 THEN 'APROBADO'
                WHEN r.r_est < 0.95 THEN 'RECHAZADO'
                WHEN r.r_est < 0.97 THEN 'ANULADO'
                ELSE 'PENDIENTE' END,
           (ARRAY['QR','CMS','RECEPCION','APLICACION'])[1 + r.g % 4],
           CASE WHEN r.r_est < 0.90 THEN r.fh + interval '2 minutes' END,
           (r.r_est * 140)::int,
           md5('disp' || (r.g % 50000)),
           'seed-' || r.g,
           CASE WHEN r.r_est >= 0.90 AND r.r_est < 0.95 THEN 'Fuera del radio de la sede' END
    FROM (SELECT g, 1 + floor(random() * v_nsus)::int AS sus_rn, random() AS r_sede, random() AS r_est,
                 timestamptz '2025-10-01 05:00:00-05' + random() * interval '365 days' AS fh
          FROM generate_series(1, v_total) g) r
    JOIN t_sus  s  ON s.rn = r.sus_rn
    JOIN t_ps_n pn ON pn.plan_id = s.plan_id
    JOIN t_ps   ps ON ps.plan_id = s.plan_id AND ps.rn = 1 + floor(r.r_sede * pn.n)::int;
END $$;

-- 12 cobros por suscripción
INSERT INTO pago_suscripcion (suscripcion_id, referencia_externa, importe, moneda, estado,
                              fecha_creacion, fecha_confirmacion, token_metodo_pago, codigo_resultado)
SELECT s.suscripcion_id, 'PSP-' || substr(s.suscripcion_id::text, 1, 8) || '-' || m,
       s.precio_usuario, s.moneda,
       CASE WHEN random() < 0.97 THEN 'APROBADO' ELSE 'RECHAZADO' END,
       f, f + interval '5 seconds', 'tok_' || md5(s.suscripcion_id::text), '00'
FROM suscripcion s
CROSS JOIN generate_series(0, 11) m
CROSS JOIN LATERAL (SELECT timestamptz '2025-10-01 03:00:00-05' + (m || ' months')::interval AS f) t;

ANALYZE;

-- Cuántas filas quedaron
SELECT 'empresa' AS tabla, count(*) FROM empresa UNION ALL
SELECT 'usuario', count(*) FROM usuario UNION ALL
SELECT 'suscripcion', count(*) FROM suscripcion UNION ALL
SELECT 'partner', count(*) FROM partner UNION ALL
SELECT 'sede', count(*) FROM sede UNION ALL
SELECT 'plan_sede', count(*) FROM plan_sede UNION ALL
SELECT 'actividad', count(*) FROM actividad UNION ALL
SELECT 'reserva', count(*) FROM reserva UNION ALL
SELECT 'checkin', count(*) FROM checkin UNION ALL
SELECT 'pago_suscripcion', count(*) FROM pago_suscripcion;
