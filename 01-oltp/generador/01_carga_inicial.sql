-- Ejecutar en una base nueva. La creación de tablas falla si ya existen.
\set ON_ERROR_STOP on
BEGIN;
\ir ../base/schema/01_extensiones.sql
\ir ../base/schema/02_tablas.sql
\ir ../base/schema/03_indices.sql
SET LOCAL TIME ZONE 'America/Guayaquil';
SELECT setseed(0.42);

-- Identificadores estables para las referencias entre archivos y recargas.
CREATE FUNCTION pg_temp.id(tipo TEXT, indice INTEGER) RETURNS UUID
LANGUAGE SQL IMMUTABLE STRICT AS $$ SELECT md5(tipo || ':' || indice)::uuid $$;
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

-- Empresas por cohorte y seis copias con un separador en el RUC.
CREATE TEMP TABLE empresas AS
SELECT i, CASE WHEN i > 200 THEN i-200 ELSE i END AS original
FROM generate_series(1,206) i;
INSERT INTO empresa (empresa_id, razon_social, nombre_comercial, identificacion_fiscal, pais_codigo, fecha_alta)
SELECT pg_temp.id('empresa',i), 'Empresa ' || original || ' SA', 'Empresa ' || original,
       '1790000' || lpad(original::text,3,'0') || CASE WHEN i>200 THEN '-' ELSE '' END || '001',
       (ARRAY['EC','EC','EC','EC','EC','EC','EC','CO','PE','MX'])[1+original%10],
       DATE '2024-01-01' + GREATEST(0,original-16)*1060/184
FROM empresas;

INSERT INTO contrato_empresa (contrato_id,empresa_id,fecha_inicio,modalidad_facturacion,porcentaje_subsidio,moneda,estado)
SELECT pg_temp.id('contrato',i),empresa_id,fecha_alta::date,
       (ARRAY['COPAGO','SUBSIDIO','PAGO_CORPORATIVO'])[1+i%3],
       (ARRAY[25,50,100])[1+i%3],'USD','ACTIVO'
FROM empresas JOIN empresa ON empresa_id=pg_temp.id('empresa',i);

INSERT INTO plan (plan_id,codigo,nombre,nivel,precio_base,moneda,periodicidad)
SELECT pg_temp.id('plan',i),codigo,initcap(codigo),i,(ARRAY[9.99,24.99,49.99,79.99,129.99])[i],'USD','MENSUAL'
FROM unnest(ARRAY['STARTER','BASIC','SILVER','GOLD','DIAMOND']) WITH ORDINALITY p(codigo,n)
CROSS JOIN LATERAL (SELECT n::int AS i) x;

-- Cada bloque de 150 personas incluye 125 empleados y 25 familiares.
CREATE TEMP TABLE personas AS
SELECT i, CASE WHEN i%150 BETWEEN 1 AND 60 AND origen<=6 THEN origen+200 ELSE origen END AS emp,
       (i-1)%150>=125 AS familiar
FROM generate_series(1,30000) i
CROSS JOIN LATERAL (SELECT 1+(i-1)/150 AS origen) e;
INSERT INTO usuario (usuario_id,empresa_id,titular_id,email_normalizado,nombres,apellidos,pais_registro,tipo_usuario,estado_elegibilidad,fecha_alta)
SELECT pg_temp.id('persona',i),empresa_id,CASE WHEN familiar THEN pg_temp.id('persona',i-25) END,
       'u'||i||'@wellhub.test','Usuario','Demo '||i,pais_codigo,
       CASE WHEN familiar THEN 'FAMILIAR' ELSE 'EMPLEADO' END,'ELEGIBLE',fecha_alta + interval '1 hour'
FROM personas JOIN empresa ON empresa_id=pg_temp.id('empresa',emp);
INSERT INTO elegibilidad (elegibilidad_id,empresa_id,email_normalizado,fecha_carga)
SELECT usuario_id,empresa_id,email_normalizado,fecha_alta FROM usuario WHERE tipo_usuario='EMPLEADO';

-- Dos mil personas cambian de plan al comenzar abril de 2026.
CREATE TEMP TABLE periodos AS
SELECT i,emp,i AS numero,1+i%5 AS nivel,fecha_alta::date AS inicio,
       CASE WHEN i<=2000 THEN DATE '2026-03-31' END AS fin
FROM personas JOIN usuario ON usuario_id=pg_temp.id('persona',i)
UNION ALL
SELECT i,emp,i+30000,1+(i+1)%5,DATE '2026-04-01',NULL FROM personas WHERE i<=2000;
INSERT INTO suscripcion (suscripcion_id,usuario_id,plan_id,contrato_id,fecha_inicio,fecha_fin,precio_usuario,subsidio_empresa,moneda,estado,proximo_cobro)
SELECT pg_temp.id('suscripcion',numero),pg_temp.id('persona',i),p.plan_id,c.contrato_id,inicio,fin,
       precio_base-subsidio,subsidio,'USD',CASE WHEN fin IS NULL THEN 'ACTIVA' ELSE 'VENCIDA' END,
       CASE WHEN fin IS NULL THEN DATE '2026-12-01' END
FROM periodos t JOIN plan p USING (nivel)
JOIN contrato_empresa c ON contrato_id=pg_temp.id('contrato',emp)
CROSS JOIN LATERAL (SELECT round(precio_base*porcentaje_subsidio/100,2) AS subsidio) m;

-- Sedes y tarifas en la moneda local. Cada sede acepta dos planes.
INSERT INTO partner (partner_id,razon_social,nombre_comercial,tipo_partner,identificacion_fiscal,pais_codigo,estado,fecha_alta)
SELECT pg_temp.id('partner',i),'Partner '||i,CASE WHEN i%10=0 THEN '  iron   fit ' ELSE 'Iron Fit ' END||i,
       CASE WHEN i%3=0 THEN 'ESTUDIO' ELSE 'GIMNASIO' END,'P'||i,pais,'ACTIVO',DATE '2024-01-01'
FROM generate_series(1,400) i JOIN t_ciudad ON id=1+(i-1)%9;
INSERT INTO sede (sede_id,partner_id,nombre,direccion,ciudad,pais_codigo,latitud,longitud,zona_horaria)
SELECT pg_temp.id('sede',i),pg_temp.id('partner',socio),'Sede '||i,'Av. Principal '||i,
       CASE WHEN i%4=0 THEN (ARRAY['GYE','Samborondon','UIO','cuenca','manta','lima','Bogota','CDMX','Sao Paulo'])[id] ELSE ciudad END,
       CASE WHEN i%11=0 THEN lower(pais) ELSE pais END,lat,lon,tz
FROM generate_series(1,1200) i CROSS JOIN LATERAL (SELECT 1+(i-1)%400 AS socio) s
JOIN t_ciudad ON id=1+(socio-1)%9;

INSERT INTO plan_sede (plan_id,sede_id,vigente_desde,vigente_hasta,tarifa_checkin,moneda)
SELECT plan_id,pg_temp.id('sede',i),desde,hasta,
       round((2+nivel*.25)*factor*(ARRAY[1,1,1,1,1,3.7,4000,18,5])[id],4),c.moneda
FROM generate_series(1,1200) i JOIN plan ON nivel IN (1+(i-1)%5,1+i%5)
JOIN t_ciudad c ON id=1+((i-1)%400)%9
CROSS JOIN (VALUES (DATE '2024-01-01',DATE '2024-12-31',1.00),
                   (DATE '2025-01-01',DATE '2026-03-31',1.04),
                   (DATE '2026-04-01',NULL::date,1.09)) v(desde,hasta,factor);

-- Un cobro por mes activo, incluso si el alta ocurre a mitad de mes.
INSERT INTO pago_suscripcion (pago_usuario_id,suscripcion_id,referencia_externa,importe,moneda,estado,fecha_creacion,fecha_confirmacion)
SELECT md5(ref)::uuid,suscripcion_id,ref,precio_usuario,'USD',
       CASE WHEN numero%43=0 AND extract(month FROM mes)=5 THEN 'RECHAZADO' ELSE 'APROBADO' END,
       cobrado,cobrado+interval '2 minutes'
FROM periodos t JOIN suscripcion ON suscripcion_id=pg_temp.id('suscripcion',numero)
CROSS JOIN LATERAL generate_series(date_trunc('month',inicio::timestamp),COALESCE(fin,DATE '2026-11-30'),interval '1 month') mes
CROSS JOIN LATERAL (SELECT numero||'-'||to_char(mes,'YYYYMM') AS ref,GREATEST(inicio,mes::date)+time '12:00' AS cobrado) x;

\set desde 2024-01-01
\set hasta 2026-11-30
\set cantidad 1000000
\set base_numero 0
\ir 02_visitas_periodo.sql
\ir ../base/security/01_roles.sql
\ir ../base/security/02_permisos.sql
\ir ../base/security/03_rls.sql
\ir ../base/security/04_vistas.sql
\ir ../base/security/05_auditoria.sql
\ir ../base/security/06_funciones_seguras.sql
COMMIT;
