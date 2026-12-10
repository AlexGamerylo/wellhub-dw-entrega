# Plan de respaldo y recuperación · `wellhub_dw`

Estrategia de copias de seguridad y recuperación para el Data Warehouse `wellhub_dw` (PostgreSQL 17), diseñada según su naturaleza no volátil y su ciclo de carga *batch* desde el OLTP `wellhub`.

---

## 1. Diferencia frente al plan de respaldo del OLTP (Parcial 1)

En el Parcial 1, la base operacional `wellhub` recibe transacciones continuas (check-ins y cobros en tiempo real), por lo que requiere respaldo completo, incremental y **archivado continuo de WAL** para recuperación a un punto en el tiempo (PITR) con pérdida máxima cercana a cero.

En cambio, `wellhub_dw` tiene un patrón distinto:
- Es **no volátil**: no recibe escrituras concurrentes de usuarios; solo cambia durante la ventana *batch* del ETL (diaria/nocturna).
- Gran parte de los hechos puede regenerarse desde el OLTP y las fuentes externas, **pero el historial SCD tipo 2** (`dim_empresa`, `dim_usuario`, `dim_plan`, `dim_sede`) **no puede reconstruirse desde el OLTP** si los atributos originales ya fueron sobrescritos en origen.
- Por ello, no se requiere archivado continuo de WAL segundo a segundo, sino respaldos lógicos consistentes (`pg_dump`) ejecutados **inmediatamente después de cada carga exitosa del ETL**.

| Criterio | OLTP `wellhub` (Parcial 1) | Data Warehouse `wellhub_dw` |
|---|---|---|
| Patrón de escritura | Transaccional continuo (24/7) | Cargas *batch* programadas (ETL) |
| Mecanismo principal | Respaldo físico + WAL continuo (PITR) | Respaldo lógico comprimido (`pg_dump -Fc`) post-ETL |
| Qué es irrecuperable | Toda transacción reciente | Versiones históricas SCD tipo 2 y bitácora `etl` |
| RPO objetivo (pérdida máx.) | Minutos | 1 ciclo de carga ETL (24 horas) |
| RTO objetivo (restauración) | Minutos | 1 a 2 horas |

---

## 2. Qué se respalda y qué se excluye

| Objeto / Esquema | ¿Se respalda? | Motivo |
|---|---|---|
| Esquema `dw` | **Sí** | Contiene el historial SCD tipo 2 irreproducible desde el OLTP y las tablas de hechos ya limpias y convertidas a USD. |
| Esquema `etl` | **Sí** | Conserva el historial de ejecuciones (`etl.ejecucion`) y registros rechazados (`etl.rechazo`) para auditoría y carga incremental. |
| Esquema `bi` | **Sí** | Vistas y definiciones de vistas materializadas consumidas por el dashboard. |
| Roles globales (`rol_*`, usuarios) | **Sí** | Permite restaurar la seguridad de mínimo privilegio en otro servidor (`pg_dumpall --roles-only`). |
| Esquema `staging` | **No** | Área intermedia temporal; se trunca y rellena en cada ejecución del ETL. |

---

## 3. Frecuencia, retención y ubicación (regla 3-2-1)

| Tipo de respaldo | Frecuencia | Alcance | Retención |
|---|---|---|---|
| **Completo post-ETL** | Diario (al finalizar el job nocturno de Pentaho) | Esquemas `dw`, `etl` y `bi` (excluyendo `staging`) | 7 respaldos diarios |
| **Semanal consolidado** | Domingos 03:00 | Esquemas `dw`, `etl`, `bi` + volcado de roles (`--roles-only`) | 4 respaldos semanales |
| **Mensual de cierre** | Día 1 de cada mes (tras cierre de liquidaciones) | Base `wellhub_dw` (sin `staging`) + scripts DDL | 12 respaldos mensuales |

Regla **3-2-1** de almacenamiento:
- **3 copias:** base activa + respaldo local en servidor secundario + copia externa.
- **2 soportes distintos:** disco local/RAID del servidor y almacenamiento en red o nube.
- **1 copia fuera de sitio:** cifrada en tránsito y en reposo para proteger contra incendio, falla de disco o *ransomware*.

---

## 4. Comandos operativos (`pg_dump` y `pg_restore`)

### Respaldo lógico comprimido (excluyendo `staging`)

```powershell
# Respaldo diario en formato custom (-Fc, comprimido y restaurable por tabla o esquema)
$fecha = Get-Date -Format "yyyyMMdd_HHmm"
pg_dump -U postgres -d wellhub_dw -Fc -Z 6 `
    --exclude-schema=staging `
    -f "respaldos/wellhub_dw_$fecha.dump"
```

### Respaldo de roles y permisos globales

```powershell
pg_dumpall -U postgres --roles-only -f "respaldos/roles_wellhub_dw_$fecha.sql"
```

### Respaldo puntual solo de dimensiones SCD 2 (antes de cargas críticas)

```powershell
pg_dump -U postgres -d wellhub_dw -Fc `
    -t dw.dim_empresa -t dw.dim_usuario -t dw.dim_plan -t dw.dim_sede `
    -f "respaldos/scd2_$fecha.dump"
```

### Procedimiento de restauración y prueba

```powershell
# 1. Crear base limpia (en servidor nuevo o de prueba)
createdb -U postgres wellhub_dw_restore

# 2. Restaurar roles si es una instancia nueva
psql -U postgres -d postgres -v ON_ERROR_STOP=1 -f "respaldos/roles_wellhub_dw_$fecha.sql"

# 3. Restaurar el volcado en paralelo (-j 4 acelera la carga y reconstruccion de indices)
pg_restore -U postgres -d wellhub_dw_restore -j 4 --exit-on-error "respaldos/wellhub_dw_$fecha.dump"

# 4. Actualizar estadisticas del optimizador y verificar conteos
psql -U postgres -d wellhub_dw_restore -c "ANALYZE;" `
     -c "SELECT COUNT(*) AS checkins FROM dw.fact_checkin;" `
     -c "SELECT COUNT(*) AS empresas FROM dw.dim_empresa;"
```

---

## 5. Validación periódica y plan de contingencia

1. **Prueba mensual de restauración:** restaurar el respaldo mensual en una base temporal (`wellhub_dw_restore`), validar conteos de filas, claves foráneas, particiones y permisos de `app_dashboard`, y registrar el tiempo real de recuperación (RTO).
2. **Escenario A — corrupción de un hecho (`fact_checkin`):** restaurar la partición afectada desde el último `.dump` con `pg_restore -t dw.fact_checkin_YYYY_MM`, o relanzar la carga incremental del ETL para ese mes.
3. **Escenario B — pérdida total del servidor DW:** aprovisionar PostgreSQL 17, restaurar roles + último respaldo completo `.dump`, correr el ETL del día actual si hubo datos nuevos y refrescar las vistas materializadas de `bi`.
