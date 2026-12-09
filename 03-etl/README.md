# 03-etl · Proceso ETL con Pentaho

Proceso de extracción, transformación y carga desde `wellhub` hacia `wellhub_dw`.

| Carpeta | Contenido |
|---|---|
| `pentaho/` | Transformaciones `.ktr` y `job_principal.kjb` |
| `sql/` | Staging, control de ejecuciones y validaciones |
| `evidencias/` | Logs y capturas de ejecuciones |

Las contraseñas van en `kettle.properties` (carpeta `.kettle/` del usuario) y no en los `.ktr`.

## Extracción y limpieza

1. En la base destino `wellhub_dw`, aplica `sql/01_staging.sql` y luego `sql/04_limpiar.sql` con `psql -v ON_ERROR_STOP=1`.
2. Configura `DB_PASS` en el archivo local `kettle.properties`. Las transformaciones tienen parámetros para `DB_HOST`, `DB_PORT`, `DB_DW` y `DB_USER`. Ajusta `DB_OLTP` al nombre exacto de tu base (`WellHub` o `wellhub`).
3. En Spoon, ejecuta `pentaho/01_extraer_oltp.ktr`. Para una prueba, acota `CHECKIN_DESDE` y `CHECKIN_HASTA` con fechas ISO y zona explícita. El límite superior es exclusivo. Para la carga completa se usan los valores predeterminados.
4. Ejecuta `pentaho/02_extraer_externas.ktr` con `FUENTES_DIR` apuntando a la carpeta que contiene los cuatro archivos del contrato. Se recomienda indicar una ruta absoluta.
5. Revisa las vistas de limpieza y los conteos en `staging`. En un entorno desechable puedes ejecutar `dev/probar_limpieza.sql`, que inserta casos controlados y revierte todo al terminar.

Estas dos transformaciones recargan sus tablas de staging. Ejecútalas de una en una. La extracción del OLTP abre hasta 24 conexiones simultáneas entre origen y destino. Antes de cargar el DW, comprueba que ambas transformaciones terminen sin errores y que los permisos y las políticas RLS permitan leer el origen.
