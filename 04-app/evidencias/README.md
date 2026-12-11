# Evidencias de optimización

Planes de ejecución (`EXPLAIN (ANALYZE, BUFFERS)`) de consultas representativas de la API,
sobre la base de prueba (1.000.000 de check-ins, 600.000 cobros, 150.000 reservas).

- `consultas_explain.sql`: las cuatro consultas medidas.
- `explain_antes.txt`: vistas `bi.vw_*` con `JOIN` a todas las dimensiones.
- `explain_despues_left_join.txt`: las mismas vistas con `LEFT JOIN` a la clave primaria.

## 1. Join removal en las vistas

Con `JOIN`, PostgreSQL une las seis dimensiones aunque la consulta no use sus columnas, porque un
join interno podría quitar filas. Con `LEFT JOIN` contra una clave única sabe que cada hecho da
exactamente una fila y quita las dimensiones que no se usan. Los resultados no cambian: cada
hecho apunta a una dimensión (las FK lo garantizan y los desconocidos tienen la clave -1).

| Consulta | Antes | Después |
|---|---:|---:|
| 1. Cifras del resumen | 720 ms | 359 ms |
| 2. Partners por país | 338 ms | 151 ms |
| 3. Check-ins por mes (detalle) | 294 ms | 139 ms |

Nodos de dimensión en los planes: 18 antes y 3 después.

## 2. Vista materializada frente al detalle

La misma serie mensual sale en 139 ms desde el detalle y en unos 8 ms desde
`bi.mv_checkins_mensuales` (13.125 filas ya agregadas). La API usa la vista materializada
cuando los filtros activos caben en sus columnas y el detalle cuando no (por ejemplo, el
filtro de empresa).

## 3. Tiempo de respuesta de la API (sin filtros, últimos 12 meses)

| Endpoint | Antes | Después |
|---|---:|---:|
| `/api/resumen` | 1,32 s | 0,62 s |
| `/api/empresas` | 1,45 s | 1,09 s |
| `/api/partners` | 1,71 s | 1,37 s |
| `/api/planes` | 1,49 s | 1,17 s |
| `/api/clases` | 0,27 s | 0,16 s |
| `/api/validacion` | 0,64 s | 0,32 s |

El índice BRIN de `fact_checkin.tiempo_key` (del DW) ya filtra el período: el plan lo usa con un
*Bitmap Heap Scan*. Lo que queda de tiempo en empresas, partners y planes es el `COUNT(DISTINCT …)`
de usuarios y sedes sobre unas 340.000 filas.
