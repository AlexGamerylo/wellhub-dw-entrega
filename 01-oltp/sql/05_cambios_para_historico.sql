-- Ejecutar después de la primera carga de Pentaho, en la base generada.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path TO wellhub, public;
SET LOCAL TIME ZONE 'America/Guayaquil';
SELECT pg_advisory_xact_lock(hashtext('wellhub.historico.202612'));
CREATE OR REPLACE FUNCTION pg_temp.id(tipo TEXT, indice INTEGER) RETURNS UUID
LANGUAGE SQL IMMUTABLE STRICT AS $$ SELECT md5(tipo || ':' || indice)::uuid $$;
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM checkin WHERE clave_idempotencia='visita-1000000')
       OR EXISTS (SELECT FROM checkin WHERE clave_idempotencia='visita-1000001') THEN
        RAISE EXCEPTION 'Se requiere la carga inicial del generador, sin diciembre aplicado';
    END IF;
END $$;

UPDATE usuario SET estado_elegibilidad='SUSPENDIDO'
WHERE usuario_id IN (SELECT pg_temp.id('persona',i) FROM generate_series(29971,30000) i);
UPDATE empresa SET estado='SUSPENDIDA'
WHERE empresa_id IN (SELECT pg_temp.id('empresa',i) FROM generate_series(198,200) i);
UPDATE plan SET precio_base=round(precio_base*1.08,2) WHERE codigo IN ('GOLD','DIAMOND');
UPDATE sede SET estado='CERRADA'
WHERE sede_id IN (SELECT pg_temp.id('sede',i) FROM generate_series(1191,1200) i);

\set desde 2026-12-01
\set hasta 2026-12-31
\set cantidad 30000
\set base_numero 1000000
\ir ../generador/02_visitas_periodo.sql

-- Cobro según precio contratado. Las suscripciones bloqueadas quedan pausadas.
UPDATE suscripcion s SET estado='PAUSADA', proximo_cobro=NULL
FROM usuario u JOIN empresa e USING (empresa_id)
WHERE s.usuario_id=u.usuario_id AND s.estado='ACTIVA'
  AND (u.estado_elegibilidad='SUSPENDIDO' OR e.estado='SUSPENDIDA');
INSERT INTO pago_suscripcion (pago_usuario_id,suscripcion_id,referencia_externa,importe,moneda,estado,fecha_creacion,fecha_confirmacion)
SELECT md5(ref)::uuid,suscripcion_id,ref,precio_usuario,moneda,'APROBADO',
       TIMESTAMPTZ '2026-12-01 12:00-05', TIMESTAMPTZ '2026-12-01 12:02-05'
FROM suscripcion CROSS JOIN LATERAL (SELECT suscripcion_id||'-202612' AS ref) r
WHERE estado='ACTIVA';
UPDATE suscripcion SET proximo_cobro=DATE '2027-01-01' WHERE estado='ACTIVA';
COMMIT;
