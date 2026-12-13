# Registro diario · Bryan Grogan

Una entrada por día trabajado, con las actividades ordenadas por fecha. Reconstruí el registro a partir de los commits, las pruebas y las capturas del proyecto. No registré las horas por sesión.

## 2026-12-08 (martes)

- Hice: preparé la base de destino `wellhub_dw` y empecé con el staging de check-ins. Después completé las 16 tablas de trabajo y separé la extracción del OLTP de la lectura de los dos CSV y los dos JSON. En PostgreSQL hice las vistas de limpieza S1 a S7, la carga de dimensiones y las funciones para los tres hechos. En Spoon organicé el flujo en `job_principal.kjb` y lo probé con Kitchen en una instancia de desarrollo.
- Problema: al pasar los registros al almacén podía contar dos veces un intento de ingreso. También tenía que conservar el precio que correspondía a cada plan antes de un cambio y evitar que una segunda carga volviera a insertar los mismos hechos.
- Solución: comparé cada check-in con el anterior de la misma suscripción y sede mediante `LAG`. Probé los intervalos de 119 y 120 segundos para verificar el límite de la regla S6. Para el precio usé dos versiones del plan con vigencias distintas. En los hechos comparé los valores antes de actualizar. También probé qué pasaba si faltaba la carpeta de archivos externos y comprobé que la corrida quedara como `FALLIDA`.
- Commit: `a0a38e3` (staging inicial), `f3346f4` (extracción y limpieza), `c7f6a08` (dimensiones con SCD 2), `aecaccb` (carga de hechos) y `9e69f49` (job, auditoría y pruebas).
- Captura: el flujo y los resultados de estas pruebas quedaron documentados posteriormente en `05-documentacion/capturas/bryan/01_job_principal.jpg` y `05-documentacion/capturas/bryan/05_auditoria.jpg`. Guardé los conteos en `03-etl/evidencias/pruebas-desarrollo.md`.
- Aprendí: al revisar una recarga vi que leer 100 096 filas y modificar cero puede ser correcto. Para comprobarlo tuve que revisar si los identificadores ya estaban en el destino y si los valores habían cambiado.
- Siguiente: probar la carga de visitas con la estructura física del DW y revisar cómo se comporta si cambia la fecha de una visita.

## 2026-12-12 (sábado)

- Hice: revisé `09_particionado.sql` de Allan y probé la función `etl.cargar_fact_checkin()` con las 48 particiones mensuales y la partición por defecto. Después incorporé los cambios del DW desde `main` a mi rama.
- Problema: la consulta usaba `ON CONFLICT (checkin_id)`, pero la restricción de la tabla particionada incluía también `tiempo_key`. Al corregir la fecha de una visita, el mismo identificador podía quedar registrado en dos meses.
- Solución: validé que cada identificador apareciera una sola vez en el lote. Cuando cambió la fecha, eliminé la fila anterior e inserté la corregida dentro de la misma transacción. En `03-etl/dev/probar_particiones.sql` comprobé cambios de día, de mes y el paso por la partición por defecto. También provoqué un error con una tarifa negativa y verifiqué que se conservara la visita original.
- Commit: `9893dd5` «corrige la recarga de check-ins al cambiar de partición» y `0d50908` «integra el dw particionado de allan desde main».
- Captura: `05-documentacion/capturas/bryan/03_duplicados.jpg` muestra el conteo de identificadores del lote de desarrollo. Las comprobaciones del traslado entre particiones están en el script de prueba.
- Aprendí: la clave compuesta permite que dos filas tengan el mismo identificador si las fechas son distintas. Por eso comprobé también la fecha en que quedó la visita.
- Siguiente: preparar las evidencias de Pentaho y PostgreSQL para explicar la carga en la bitácora individual.

## 2026-12-13 (domingo)

- Hice: abrí el job en Spoon y revisé en pgAdmin las versiones del plan, los duplicados, el rechazo S6 y las ejecuciones del ETL. Organicé las cinco capturas y entregué la bitácora en Word y PDF en mi rama. Preparé también la sección del proceso ETL para el informe general.
- Problema: al probar el cambio de precio tenía abierta la base `WellHub` del puerto 5432. La transacción quedó abortada y pgAdmin mostró el código `25P02`. Además, las primeras capturas perdían nitidez al insertarlas en Word.
- Solución: ejecuté `ROLLBACK` y comprobé la conexión con `current_database()` e `inet_server_port()`. Abrí las consultas en `wellhub_dw` del puerto 55438. Revisé el cambio de 9,99 a 14,99 en una muestra temporal y conservé las capturas tomadas directamente desde mi equipo.
- Commit: `53ac46c` «agrega bitácora individual y cinco evidencias del etl de bryan». La corrección de la conexión se hizo en pgAdmin y no requirió modificar el código del ETL.
- Captura: en `05-documentacion/capturas/bryan/` guardé `01_job_principal.jpg`, `02_historial_scd2.jpg`, `03_duplicados.jpg`, `04_rechazos_s6.jpg` y `05_auditoria.jpg`.
- Aprendí: al comparar los resultados entendí por qué tenía que indicar de qué base salía cada cifra. La carga desde cero y las recargas corresponden a pruebas distintas. También distinguí entre una visita cargada y una visita con tarifa disponible para calcular el pago.
- Siguiente: integrar la sección 5 al documento general y repetir la conciliación con los catálogos completos, en especial para las 41 visitas sin tarifa y las reservas con claves desconocidas.
