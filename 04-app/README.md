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

Node.js 22 y PostgreSQL 17 con `wellhub_dw` creado y cargado.

## Ejecutar

1. Copia `.env.example` como `.env` y pon la clave de `app_dashboard`.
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

| Ruta | Devuelve |
|---|---|
| `GET /api/salud` | Base, usuario y filas de cada hecho |
| `GET /api/opciones` | Países y tipos de partner para los filtros |
| `GET /api/resumen?desde&hasta&pais&tipo_partner` | Cifras del período y del año anterior, y la serie mensual |

Los filtros se validan y se pasan como parámetros (`$1`, `$2`…), nunca concatenados en el SQL.
