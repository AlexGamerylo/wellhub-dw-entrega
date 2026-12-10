# Evidencias de rendimiento · Antes vs. después de índices

Mediciones ejecutadas en PostgreSQL 17 sobre `wellhub_dw` con volumen de prueba (`1 000 000` filas en `dw.fact_checkin`, `600 000` en `dw.fact_cobro`, `150 000` en `dw.fact_reserva`, ordenadas cronológicamente y con `ANALYZE` ejecutado antes de cada corrida).

- Planes sin índices: `01_planes_sin_indices.txt`
- Planes con índices (`07_indices.sql`): `02_planes_con_indices.txt`

## Comparativa de las cinco consultas del dashboard

| Consulta | Plan ANTES (sin índices) | Bloques ANTES | Tiempo ANTES | Plan DESPUÉS (con índices) | Bloques DESPUÉS | Tiempo DESPUÉS | Mejora tiempo / bloques |
|---|---|---:|---:|---|---:|---:|---:|
| **Q1** · Check-ins por mes con `ROLLUP` (T1 2026) | `Seq Scan on fact_checkin` | 13 356 | 134.80 ms | `Bitmap Index Scan` (`idx_fact_checkin_tiempo_brin`, 24 kB) | 1 312 | 81.25 ms | **-40 %** / **-90 %** |
| **Q2** · Top 10 empresas (junio 2026) | `Parallel Seq Scan on fact_checkin` | 13 391 | 64.78 ms | `Bitmap Index Scan` (`idx_fact_checkin_tiempo_brin`) | 649 | 25.31 ms | **-61 %** / **-95 %** |
| **Q3** · Pagos a partners en Guayaquil (T2 2026) | `Parallel Seq Scan` + `Seq Scan on dim_sede` | 13 421 | 149.67 ms | `Bitmap Index Scan` (`idx_fact_checkin_tiempo_brin` + `idx_dim_sede_ciudad`) | 1 443 | 23.42 ms | **-84 %** / **-89 %** |
| **Q4** · Ocupación/cancelación Spinning (T1 2026) | `Seq Scan on fact_reserva` | 2 029 | 14.32 ms | `Index Scan` (`idx_fact_reserva_tiempo`) | 211 | 11.58 ms | **-19 %** / **-90 %** |
| **Q5** · Ingresos por plan (junio 2026) | `Parallel Seq Scan on fact_cobro` | 7 372 | 47.74 ms | `Bitmap Index Scan` (`idx_fact_cobro_tiempo_plan`) | 227 | 13.75 ms | **-71 %** / **-97 %** |

## Observaciones técnicas

1. **Reducción de E/S (bloques de 8 kB):** en las cinco consultas los bloques leídos bajaron entre **89 % y 97 %**, eliminando los recorridos completos (*Seq Scan* y *Parallel Seq Scan*) sobre el millón de check-ins y los 600 000 cobros.
2. **Eficiencia de BRIN vs. B-tree:** `idx_fact_checkin_tiempo_brin` ocupa apenas **24 kB** (frente a **12 MB** y **19 MB** de los índices compuestos B-tree) y el optimizador lo eligió automáticamente en Q1, Q2 y Q3 gracias a que las filas llegan ordenadas por `tiempo_key`.
3. **Índice compuesto en `fact_cobro`:** en Q5 el optimizador utilizó `idx_fact_cobro_tiempo_plan` (4.2 MB), reduciendo los bloques leídos de 7 372 a 227 (-97 %) y el tiempo de 47.74 ms a 13.75 ms.
4. **Índices en dimensiones:** en Q3, `idx_dim_sede_ciudad` (32 kB) permitió filtrar las 133 sedes de Guayaquil con `Bitmap Index Scan` en 0.036 ms antes del `Hash Join`.
