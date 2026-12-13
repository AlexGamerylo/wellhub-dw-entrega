-- Uso interno. Reparte la cantidad exacta entre días según crecimiento y temporada.
CREATE TEMP TABLE visitas ON COMMIT DROP AS
WITH dias AS (
    SELECT d::date AS dia,
           (1 + (d::date-DATE '2024-01-01')/1200.0)
           * CASE extract(month FROM d) WHEN 1 THEN 1.6 WHEN 12 THEN 0.70 ELSE 1 END
           * CASE extract(isodow FROM d) WHEN 7 THEN 0.5 WHEN 6 THEN 0.7 WHEN 5 THEN 0.85 ELSE 1 END AS peso
    FROM generate_series(:'desde'::timestamp,:'hasta'::timestamp,interval '1 day') d
), limites AS (
    SELECT dia, floor(:cantidad * sum(peso) OVER (ORDER BY dia) / sum(peso) OVER ())::int AS ultimo
    FROM dias
), rangos AS (
    SELECT *, lag(ultimo,1,0) OVER (ORDER BY dia) AS anterior FROM limites
), asignadas AS (
    SELECT dia,n+:base_numero AS num,
           1+(n-1)%LEAST(CASE WHEN :base_numero=0 THEN 30000 ELSE 29550 END,
                          (16+((dia-DATE '2024-01-01'+1)*184-1)/1060)*150) AS persona
    FROM rangos CROSS JOIN LATERAL generate_series(anterior+1,ultimo) n
), planes AS (
    SELECT *,persona<=2000 AND dia>=DATE '2026-04-01' AS cambiado FROM asignadas
), sedes AS (
    SELECT *,1+(persona+cambiado::int)%5 + 5*((num/5+(dia-DATE '2024-01-01'))% (CASE WHEN :base_numero=0 THEN 240 ELSE 238 END)) AS sitio
    FROM planes
)
SELECT num,persona,pg_temp.id('persona',persona) AS usuario_id,
       pg_temp.id('suscripcion',persona+CASE WHEN cambiado THEN 30000 ELSE 0 END) AS suscripcion_id,
       s.sede_id,(dia + make_time((ARRAY[6,7,8,12,17,18,19,20])[1+num%8],num%60,0)) AT TIME ZONE s.zona_horaria AS hora,
       (num%50 IN (1,18,35)) AS clase
FROM sedes JOIN sede s ON s.sede_id=pg_temp.id('sede',sitio);

INSERT INTO actividad (actividad_id,sede_id,nombre,inicio,fin,capacidad,estado)
SELECT pg_temp.id('clase',num),sede_id,
       (ARRAY['Spinning','Yoga','Crossfit','Pilates','Boxeo','Funcional','Natación','Spining','Yoga flow'])[1+num%9],
       hora,hora+interval '1 hour',12+num%20,'COMPLETADA'
FROM visitas WHERE clase;

-- Cada clase tiene una reserva utilizada y una o dos reservas adicionales.
INSERT INTO reserva (reserva_id,usuario_id,actividad_id,fecha_reserva,estado,fecha_cancelacion,origen)
SELECT pg_temp.id('reserva',num*3+k),
       CASE WHEN k=0 THEN usuario_id ELSE pg_temp.id('persona',1+(persona+k-1)%2400) END,
       pg_temp.id('clase',num),hora-interval '3 hours',
       (ARRAY['UTILIZADA','CANCELADA','CONFIRMADA'])[1+k],
       CASE WHEN k=1 THEN hora-interval '1 hour' END,(ARRAY['APLICACION','API','CMS'])[1+k]
FROM visitas CROSS JOIN LATERAL generate_series(0,1+(num/50)%2) k WHERE clase;

INSERT INTO checkin (checkin_id,suscripcion_id,sede_id,reserva_id,fecha_hora,estado,metodo_validacion,
                     confirmado_partner_en,distancia_sede_m,clave_idempotencia,motivo_rechazo)
SELECT pg_temp.id('visita',num),suscripcion_id,sede_id,
       CASE WHEN clase THEN pg_temp.id('reserva',num*3) END,hora,
       CASE WHEN rechazo THEN 'RECHAZADO' ELSE 'APROBADO' END,
       (ARRAY['QR','CMS','RECEPCION','APLICACION'])[1+num%4],
       CASE WHEN NOT rechazo THEN hora+interval '2 minutes' END,
       CASE WHEN rechazo THEN 210 ELSE num%145 END,'visita-'||num,
       CASE WHEN rechazo THEN 'Fuera del radio de la sede' END
FROM visitas CROSS JOIN LATERAL (SELECT NOT clase AND num%23=0 AS rechazo) e;

-- Reintentos con otra clave y 45 segundos de diferencia (solo en la carga inicial).
INSERT INTO checkin (checkin_id,suscripcion_id,sede_id,fecha_hora,estado,metodo_validacion,
                     confirmado_partner_en,distancia_sede_m,clave_idempotencia,motivo_rechazo)
SELECT pg_temp.id('reintento',num),c.suscripcion_id,c.sede_id,fecha_hora+interval '45 seconds',estado,
       metodo_validacion,confirmado_partner_en+interval '45 seconds',distancia_sede_m,'reintento-'||num,motivo_rechazo
FROM visitas v JOIN checkin c ON c.checkin_id=pg_temp.id('visita',num)
WHERE :base_numero=0 AND num%1000=0;
