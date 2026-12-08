# 03-etl · Proceso ETL con Pentaho

Proceso de extracción, transformación y carga desde `wellhub` hacia `wellhub_dw`.

| Carpeta | Contenido |
|---|---|
| `pentaho/` | Transformaciones `.ktr` y `job_principal.kjb` |
| `sql/` | Staging, control de ejecuciones y validaciones |
| `evidencias/` | Logs y capturas de ejecuciones |

Las contraseñas van en `kettle.properties` (carpeta `.kettle/` del usuario) y no en los `.ktr`.
