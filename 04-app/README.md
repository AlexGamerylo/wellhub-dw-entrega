# 04-app · Aplicación de dashboards

Aplicación web que consulta `wellhub_dw` y muestra los indicadores del negocio. El diseño de
cada pantalla está en `DISENO.md`.

| Carpeta | Contenido |
|---|---|
| `api/` | API en Node.js (Express + `pg`), conectada con el usuario de solo lectura `app_dashboard` |
| `web/` | Frontend en React (Vite + Tailwind) con los tokens del sistema de diseño |
| `sql/` | Esquema `bi`: vistas y vistas materializadas |
| `evidencias/` | Planes de ejecución de las consultas de la app |

## Requisitos

Node.js 22 y PostgreSQL 17 con `wellhub_dw` creado y cargado, y el esquema `bi` aplicado.

## Preparar la base

- Proyecto completo (OLTP, DW, ETL y esquema `bi`), desde la raíz del repo:
  `powershell -ExecutionPolicy Bypass -File scripts/ejecutar_todo.ps1`.
  Con `-Etapas dw,app` se corren solo algunas etapas. Para el ETL hace falta Pentaho
  (`-Kitchen C:\ruta\Kitchen.bat`) y `kettle.properties` con la misma clave que `ETL_PASSWORD`.
- Solo la app, con datos sintéticos (sin OLTP ni ETL): `dev/crear_dw_prueba.ps1`.
- Después de cada carga del ETL hay que refrescar las vistas materializadas. Lo hace el usuario
  del ETL, no el de la app: `SELECT bi.refrescar_vistas();`

## Ejecutar

1. Copia `.env.example` como `.env` y pon las claves.
2. API (puerto 3001):

   ```
   cd 04-app/api
   npm install
   npm run dev
   ```

3. Web (puerto 5173), en otra terminal:

   ```
   cd 04-app/web
   npm install
   npm run dev
   ```

4. Abre `http://localhost:5173`. La API responde en `http://localhost:3001/api/salud`.

## Endpoints

Todos aceptan los filtros comunes: `desde` y `hasta` (AAAA-MM-DD), `pais`, `tipo_partner`, `plan`,
`modalidad` y `empresa` (UUID). Un filtro que no aplica a un hecho se informa en la respuesta
(por ejemplo, un cobro no tiene sede).

| Ruta | Devuelve |
|---|---|
| `GET /api/salud` | Base, usuario y filas de cada hecho |
| `GET /api/opciones` | Valores de cada filtro |
| `GET /api/resumen` | Cifras del período y del año anterior, y la serie mensual |
| `GET /api/tendencias?anio&trimestre` | Check-ins e ingresos por año, trimestre o mes (drill-down) y el mapa día × hora |
| `GET /api/empresas` | Empresas activas, top 10, uso por modalidad y subsidio, ingresos por empresa |
| `GET /api/partners?ciudad` | Visitas y pagos por país, ciudad o sede (drill-down) y por tipo de partner |
| `GET /api/planes` | Usuarios, ingresos, uso y costo por visita de cada plan |
| `GET /api/clases` | Reservas, cancelación, asistencia, ocupación y anticipación |
| `GET /api/validacion` | Estados por método de validación, distancia y tiempo de confirmación |

Los filtros se validan y se pasan como parámetros (`$1`, `$2`…), nunca concatenados en el SQL.
Cuando los filtros caben en una vista materializada (`bi.mv_*`) la API la usa; si no, consulta
el detalle (`bi.vw_*`). La comparación de tiempos está en `evidencias/README.md`.
