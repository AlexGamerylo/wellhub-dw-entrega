# 01-oltp · Base origen Wellhub

Base de datos transaccional de origen de la plataforma de bienestar corporativo Wellhub
(PostgreSQL 17, 3FN), diseñada en el proyecto del primer parcial.

| Carpeta | Contenido |
|---|---|
| `base/` | Scripts del primer parcial: esquema (`schema/`), datos de prueba (`seed/`), seguridad (`security/`) y `00_crear_todo.sql`, que ejecuta todo en orden |
| `referencia/` | Documento del primer parcial, diagrama entidad-relación y resumen del modelo |
| `generador/` | Scripts que generan la historia desde 2024, el volumen de datos y los datos sucios |
| `fuentes-externas/` | `ubicaciones.csv`, `actividades.csv`, `feriados_ecuador.json` y `tipos_cambio.json` |
| `sql/` | Revisión 3FN, rol de lectura para el ETL y script de cambios para probar el histórico |

Crear la base con los datos del primer parcial (tarda unos dos minutos por el millón de
check-ins):

```powershell
createdb -U postgres wellhub
psql -U postgres -d wellhub -v ON_ERROR_STOP=1 -f 01-oltp/base/00_crear_todo.sql
```

Las tablas quedan en el esquema `wellhub`. Para consultarlas: `SET search_path TO wellhub;`.

Para preparar la fuente de Pentaho con la historia de enero de 2024 a noviembre de 2026, seguir la [guía del generador](generador/README.md) en una base vacía. Las [mediciones de calidad](calidad_de_datos.md) corresponden a esa versión antes de aplicar diciembre.
