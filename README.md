# Wellhub DW: Data Warehouse y dashboard de indicadores

Proyecto final de **Base de Datos II**, Universidad de Especialidades Espíritu Santo.

Data Warehouse construido sobre la base transaccional de Wellhub, plataforma de bienestar
corporativo diseñada en el primer parcial, cargado con un proceso ETL en Pentaho y consumido
por una aplicación web con dashboards de indicadores.

```
 wellhub (OLTP)  ──►  ETL (Pentaho)  ──►  wellhub_dw (modelo estrella)  ──►  App web
   01-oltp/             03-etl/             02-dw/                             04-app/
```
## Integrantes

| Integrante | Componente |
|---|---|
| Mateo Chávez | Base origen, volumen de datos y fuentes externas |
| Allan Becerra | Diseño dimensional e implementación física del DW |
| Bryan Grogan | Proceso ETL |
| Jeremy Llerena | Aplicación de dashboards e integración |

## Entregables

| Entregable | Ubicación |
|---|---|
| Documento general (justificación del diseño, ETL y guía de la interfaz) | `05-documentacion/Documento_General_Wellhub_DW.pdf` |
| Bitácoras técnicas por integrante | `05-documentacion/bitacoras/` |
| Registro diario de trabajo | `05-documentacion/registro-diario/` |
| Proyecto ETL (transformaciones y job de Pentaho) | `03-etl/pentaho/` |
| Scripts del Data Warehouse | `02-dw/sql/` |
| Código fuente de la aplicación | `04-app/` |

## Requisitos

| Componente | Versión |
|---|---|
| PostgreSQL | 17 |
| Pentaho Data Integration | 9.4 (requiere Java 21) |
| Node.js | 22 LTS |
| Python (solo para regenerar los datos) | 3.12 o superior |

## Ejecución

> Completar en la semana 4 con los comandos finales probados.

1. **Base origen.** Crear la base `wellhub`, ejecutar `01-oltp/base/00_crear_todo.sql`, el
   generador de `01-oltp/generador/` y `01-oltp/sql/04_roles_oltp.sql`.
2. **Data Warehouse.** Ejecutar en orden los scripts de `02-dw/sql/`.
3. **ETL.** Abrir `03-etl/pentaho/job_principal.kjb` en Spoon, configurar las conexiones según
   `03-etl/README.md` y ejecutar.
4. **Histórico.** Ejecutar `01-oltp/sql/05_cambios_para_historico.sql` y volver a ejecutar el job.
5. **Aplicación.** Crear el esquema `bi` (`04-app/sql/`), copiar `04-app/.env.example` como `.env`
   y seguir `04-app/README.md`.

También se puede ejecutar todo con `scripts/ejecutar_todo.ps1`.

## Estructura

```
01-oltp/            base origen, generador de datos, fuentes externas y scripts
02-dw/              modelo dimensional, scripts del DW y evidencias de rendimiento
03-etl/             transformaciones y job de Pentaho, scripts de staging y validaciones
04-app/             API (Node.js) y frontend (React) del dashboard
05-documentacion/   documento general, bitácoras, registro diario y capturas
scripts/            ejecución completa
```
