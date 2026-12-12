# 03-etl · Proceso ETL con Pentaho

Proceso de extracción, transformación y carga desde `wellhub` hacia `wellhub_dw`.

| Carpeta | Contenido |
|---|---|
| `pentaho/` | Transformaciones `.ktr` y `job_principal.kjb` |
| `sql/` | Staging, control de ejecuciones y validaciones |
| `evidencias/` | Logs y capturas de ejecuciones |

Las contraseñas van en `kettle.properties` (carpeta `.kettle/` del usuario) y no en los `.ktr`.

## Extracción y limpieza

1. En la base destino `wellhub_dw`, aplica los scripts de Allan en `02-dw/sql/`. Para pruebas aisladas, puedes crear el modelo temporal con `dev/dw_temporal.sql`. Aplica en destino los scripts `01_staging.sql`, `02_control_etl.sql`, `04_limpiar.sql`, `05_dimensiones.sql`, `06_hechos.sql` y `07_procesar_corrida.sql` en ese orden, usando `psql -v ON_ERROR_STOP=1`.
2. Configura `DB_PASS` en el archivo local `kettle.properties`. Las transformaciones tienen parámetros para `DB_HOST`, `DB_PORT`, `DB_DW` y `DB_USER`. Ajusta `DB_OLTP` al nombre exacto de tu base (`WellHub` o `wellhub`).
3. En Spoon, ejecuta `pentaho/01_extraer_oltp.ktr`. Para una prueba, acota `CHECKIN_DESDE` y `CHECKIN_HASTA` con fechas ISO y zona explícita. El límite superior es exclusivo. Para la carga completa se usan los valores predeterminados.
4. Ejecuta `pentaho/02_extraer_externas.ktr` con `FUENTES_DIR` apuntando a la carpeta que contiene los cuatro archivos del contrato. Se recomienda indicar una ruta absoluta.
5. Revisa las vistas de limpieza y los conteos en `staging`. En un entorno desechable puedes ejecutar `dev/probar_limpieza.sql`, que inserta casos controlados y revierte todo al terminar.

Estas dos transformaciones recargan sus tablas de staging. Ejecútalas de una en una. La extracción del OLTP abre hasta 24 conexiones simultáneas entre origen y destino. Antes de cargar el DW, comprueba que ambas transformaciones terminen sin errores y que los permisos y las políticas RLS permitan leer el origen.

## Job completo

- Abre `pentaho/job_principal.kjb` en Spoon o ejecútalo con Kitchen. Configura las conexiones y `FUENTES_DIR` como en la extracción anterior. Los archivos de `dev/fuentes/` son muestras y no cubren todas las monedas, meses ni categorías.
- Empieza con `MODO=FULL` sin acotar los check-ins. Después usa `MODO=INCREMENTAL` para extraer desde el último check-in de una corrida exitosa con un solape de un día. El solape permite tomar reintentos cercanos al límite y repetir registros sin duplicarlos. Las demás tablas se vuelven a leer: el esquema de origen carece de una marca de modificación común. Usa FULL para incorporar correcciones antiguas de check-ins.
- Para probar cambios históricos, fija `FECHA_EFECTIVA` a la fecha del cambio. Si se omite, usa el día de ejecución. La primera versión cubre desde el inicio del intervalo analítico del contrato. Los cambios en el mismo día se consolidan porque la vigencia es de tipo DATE. Los cobros usan fecha UTC porque el origen no identifica sede.
- La publicación de dimensiones, hechos y conciliación básica ocurre en una sola transacción. El job registra fallos y evita corridas simultáneas. Si se detiene el proceso abruptamente y queda EN_CURSO, verifica que ya no exista una corrida activa antes de marcarla como FALLIDA.
- Ejecuta `03_validaciones.sql` después del job. Las filas cargadas en auditoría son inserciones o actualizaciones, así que una recarga puede leer miles de filas y cargar cero. Los reintentos descartados se guardan en `etl.rechazo`. Las tarifas ausentes y claves desconocidas aparecen en los diagnósticos.

## Pruebas de desarrollo

Ejecutadas con PDI 9.4 y PostgreSQL 18.4 en una instancia separada, con el modelo de `dev/dw_temporal.sql` y catálogos de muestra.

- Las pruebas SQL S1–S7 y el cambio de precio de un plan pasaron.
- Desde un almacén vacío, Kitchen leyó 100 101 hechos, cargó 100 100 y registró 1 rechazo en 87 segundos. Totales: 101 check-ins, 3 cobros y 99 996 reservas.
- La recarga FULL leyó 100 096 hechos de origen sin modificar hechos existentes.
- El incremental leyó 102 check-ins, 3 cobros y 99 996 reservas. Escribió 1 check-in y 3 cobros. Registró 1 reintento y dejó intactas las reservas.
- Un directorio inexistente de fuentes externas hizo fallar el job y dejó una ejecución FALLIDA.
- La conciliación de los 3 cobros del lote incremental dio USD 75,00 en origen y destino, con cero diferencias.
- Las muestras no cubren el catálogo de actividades ni todas las vigencias o monedas. En el lote de prueba quedaron 41 visitas sin tarifa y 99 996 reservas con una clave desconocida. Validar de nuevo con el DDL de Allan, el usuario ETL y las fuentes definitivas antes de usar los KPI.

## Recarga de check-ins

En integración, aplicar el particionado de Allan antes de instalar la función de 06_hechos.sql. La clave física es (checkin_id, tiempo_key). El ETL exige un solo registro por checkin_id en el lote y reemplaza la fecha anterior dentro de la misma transacción. Las escrituras se serializan hasta el commit. El rol necesita permiso TEMP en la base y SELECT, INSERT, UPDATE y DELETE en el hecho.

En una base de desarrollo vacía con el calendario 2024–2027, el miembro -1 y staging instalado, ejecutar desde 03-etl/:

    psql -v ON_ERROR_STOP=1 -d wellhub_dw_prueba -f dev/probar_particiones.sql

La prueba revierte sus datos y comprueba recarga, corrección de fecha, paso por la partición por defecto y recuperación ante una tarifa inválida.
