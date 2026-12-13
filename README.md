# Wellhub DW: Data Warehouse y dashboard de indicadores

Proyecto final de **Base de Datos II**, Universidad de Especialidades Espíritu Santo.

Data Warehouse construido sobre la base transaccional de Wellhub, plataforma de bienestar
corporativo diseñada en el primer parcial, cargado con un proceso ETL en Pentaho y consumido
por una aplicación web con dashboards de indicadores.

```
 wellhub (OLTP)  ──►  ETL (Pentaho)  ──►  wellhub_dw (constelación)   ──►  App web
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

Todo se crea en orden con un solo script, desde la raíz del repositorio. Tarda unos 15 minutos.

1. Copiar `04-app/.env.example` como `04-app/.env` y poner las claves de PostgreSQL, del ETL
   (`ETL_PASSWORD`) y de la app (`DB_PASSWORD`).
2. En el `kettle.properties` del usuario (carpeta `.kettle/`), poner `DB_PASS` con la misma
   clave del ETL.
3. Ejecutar:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/ejecutar_todo.ps1 -Kitchen C:\Pentaho\data-integration\Kitchen.bat
   ```
   - **OLTP:** crea `wellhub` con el generador (2024 a noviembre de 2026), la revisión 3FN, la
     calidad y los roles.
   - **DW:** crea `wellhub_dw` con los scripts de `02-dw/sql/` (incluye el particionado).
   - **ETL:** corre `03-etl/pentaho/job_principal.kjb` en modo FULL y sus validaciones.
   - **App:** crea el esquema `bi` y refresca las vistas materializadas.
4. **Histórico (SCD 2):** aplicar los cambios de diciembre y correr el job en modo incremental:
   ```powershell
   psql -U postgres -d wellhub -f 01-oltp/sql/05_cambios_para_historico.sql
   powershell -ExecutionPolicy Bypass -File scripts/ejecutar_todo.ps1 -Etapas etl,app -Modo INCREMENTAL -Kitchen C:\Pentaho\data-integration\Kitchen.bat
   ```
5. **Aplicación:** en `04-app/api` y en `04-app/web`, `npm install` y `npm run dev`. La web queda
   en `http://localhost:5173` y la API en `http://localhost:3001` (detalles en `04-app/README.md`).

Resultado de la prueba completa: 1 030 000 check-ins, 609 900 cobros y 154 500 reservas en el DW,
sin claves desconocidas y con los montos de usuario iguales en el origen y en el DW.

## Estructura

```
01-oltp/            base origen, generador de datos, fuentes externas y scripts
02-dw/              modelo dimensional, scripts del DW y evidencias de rendimiento
03-etl/             transformaciones y job de Pentaho, scripts de staging y validaciones
04-app/             API (Node.js) y frontend (React) del dashboard
05-documentacion/   documento general, bitácoras, registro diario y capturas
scripts/            ejecución completa
```
