-- Ejecutar después de la carga inicial, antes de diciembre.
SET search_path TO wellhub, public;
WITH visitas AS (
    SELECT fecha_hora, lag(fecha_hora) OVER (
        PARTITION BY suscripcion_id, sede_id ORDER BY fecha_hora, checkin_id
    ) AS anterior FROM checkin
)
SELECT 'S1' AS codigo, COUNT(*) AS filas FROM sede
WHERE ciudad NOT IN ('Guayaquil','Quito','Samborondón','Manta','Cuenca','Lima','Bogotá','São Paulo','Ciudad de México')
UNION ALL SELECT 'S2', COUNT(*) FROM actividad WHERE nombre NOT IN ('Spinning','Yoga','Crossfit','Pilates','Boxeo','Funcional','Natación')
UNION ALL SELECT 'S3', COUNT(*) FROM partner WHERE nombre_comercial <> initcap(regexp_replace(trim(nombre_comercial),' +',' ','g'))
UNION ALL SELECT 'S4', COUNT(*) FROM sede WHERE pais_codigo <> upper(pais_codigo)
UNION ALL SELECT 'S5', COUNT(*) - COUNT(DISTINCT (upper(pais_codigo),regexp_replace(identificacion_fiscal,'[^0-9]','','g'))) FROM empresa
UNION ALL SELECT 'S6', COUNT(*) FROM visitas WHERE fecha_hora-anterior < interval '2 minutes'
UNION ALL SELECT 'S7', COUNT(*) FROM plan_sede WHERE moneda <> 'USD'
ORDER BY codigo;
