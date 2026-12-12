# Justificación del diseño dimensional · `wellhub_dw`

Documento técnico del diseño dimensional (Fase 1) para el Data Warehouse `wellhub_dw`, construido sobre la base operacional `wellhub` (3FN, 16 tablas) y las fuentes externas del proyecto.

---

## 1. Enfoque general y características del Data Warehouse

El modelo adoptado es una **constelación de hechos** (*fact constellation*): tres tablas de hechos (`fact_checkin`, `fact_cobro`, `fact_reserva`) que comparten dimensiones conformadas (`dim_tiempo`, `dim_usuario`, `dim_empresa`, `dim_contrato`, `dim_plan`, `dim_sede`).

Se eligió una constelación y no una única tabla de hechos porque los tres procesos del negocio ocurren a distintos ritmos y tienen distintas claves y medidas:
- Los **check-ins** suceden a diario en sedes asociadas y generan costo a partners.
- Los **cobros** suceden una vez al mes por suscripción y generan ingreso (usuario + subsidio empresa).
- Las **reservas** ocurren sobre clases programadas con capacidad y anticipación.

Mezclarlos en una sola tabla obligaría a llenar columnas con `NULL` y duplicaría medidas al agregar. Compartir las dimensiones permite cruzar ingresos contra costos de partners (margen) por empresa, plan o mes sin duplicar catálogos.

Cumplimiento de las características de Inmon:
- **Orientado a temas:** organizado en torno a uso del beneficio, ingresos/cobros y ocupación de clases, no a los procesos transaccionales de la aplicación.
- **Integrado:** unifica las tablas de `wellhub` con catálogos externos (`ubicaciones.csv`, `actividades.csv`, `feriados_ecuador.json`, `tipos_cambio.json`), limpia alias y convierte todos los montos a `USD`.
- **Variante en el tiempo:** almacena historia de 2024 a 2026 (con calendario hasta 2027) y conserva cambios relevantes mediante SCD tipo 2.
- **No volátil:** no recibe operaciones transaccionales de usuarios; solo cargas periódicas desde el ETL y consultas `SELECT` de análisis.

---

## 2. Grano de cada tabla de hechos

| Tabla de hechos | Grano (una fila representa…) | Por qué ese grano y no otro |
|---|---|---|
| `dw.fact_checkin` | **Una visita registrada** (`checkin_id` único, ya sin duplicados de reintento), en cualquier estado. | Un grano más agregado (por ejemplo, resumen diario por sede) impediría analizar horarios pico (`hora`), distancia a la sede, minutos de confirmación, rechazos por método de validación y cruces por usuario, plan o empresa. Desde el grano atómico se puede agregar hacia cualquier nivel (*roll-up*). |
| `dw.fact_cobro` | **Un cobro de suscripción** (`pago_usuario_id` único), incluyendo cobros rechazados con importes en `0`. | Permite sumar ingresos netos (cuota del usuario + subsidio corporativo) y a la vez calcular la tasa de rechazo por mes, empresa o plan sin perder los intentos fallidos. |
| `dw.fact_reserva` | **Una reserva de un usuario sobre una clase programada** (`reserva_id` único). | Permite medir ocupación respecto a `capacidad_clase`, tasas de cancelación y asistencia (`es_cancelada`, `es_utilizada`) y anticipación (`horas_anticipacion`). En `dim_actividad` solo se guardan los **tipos** de actividad (p. ej., `Spinning`), evitando crear decenas de miles de filas de clases puntuales en la dimensión. |

---

## 3. Modelo en estrella (desnormalización) vs. copo de nieve

A diferencia del OLTP `wellhub` (en 3FN para evitar anomalías de escritura), `wellhub_dw` aplica **desnormalización controlada** en el diseño físico porque cumple la regla general de Connolly y Begg: baja tasa de actualización (cargas *batch*) y muy alta tasa de consulta analítica.

Técnicas aplicadas:
1. **Aplanamiento de jerarquías (duplicar atributos no clave en relaciones 1:\*):**
   - En `dw.dim_sede` se integran los datos del `partner` (`partner_id`, `nombre_partner`, `tipo_partner`) y la jerarquía geográfica completa (`ciudad → provincia → pais → region`).
   - *Ventaja:* una consulta por región o tipo de partner requiere un único `JOIN` con `dim_sede` en vez de encadenar `sede → partner` y `sede → ciudad → provincia → país → región` (copo de nieve).
   - *Costo aceptado:* redundancia en atributos como `nombre_partner`; si cambia un nombre, el ETL actualiza varias filas en la carga *batch*, lo cual es asumible porque las lecturas superan ampliamente a las actualizaciones.
2. **Claves foráneas directas en los hechos (duplicar claves externas en 1:\*):**
   - `fact_checkin` y `fact_cobro` almacenan `usuario_key`, `empresa_key`, `contrato_key` y `plan_key` directamente, evitando pasar por `suscripcion` en cada consulta.
3. **Atributos derivados precalculados:**
   - `rango_tamano` en `dim_empresa`, `rango_subsidio` en `dim_contrato`, `cohorte_alta` en `dim_usuario`, e `ingreso_total_usd` / `importe_partner_usd` en los hechos.

---

## 4. Estrategia de historial (SCD), claves subrogadas y miembro desconocido

### Claves subrogadas y SCD
Todas las dimensiones usan una clave subrogada entera (`<dim>_key`) generada por el DW, separada de la clave de negocio (`UUID` del OLTP):
- Permite almacenar múltiples versiones históricas de una misma entidad cuando hay SCD tipo 2 (el `UUID` del OLTP se repite entre versiones, por lo que no puede ser clave primaria).
- Reduce el tamaño de los hechos y acelera los `JOIN` (entero de 4 bytes frente a `UUID` de 16 bytes).
- En `dim_tiempo`, `tiempo_key` usa el entero legible `AAAAMMDD` (p. ej., `20250315`) para facilitar filtros de rango, particionamiento mensual y depuración sin perder eficiencia.

| Dimensión | Tipo SCD | Atributos con historial (SCD 2) | Atributos sobrescritos (SCD 1) | Justificación |
|---|---|---|---|---|
| `dim_tiempo` | Estática | — | — | Calendario precargado de 2024 a 2027 (feriados actualizables). |
| `dim_empresa` | **Tipo 2** | `estado` | `nombre_comercial`, `identificacion_fiscal`, `pais_codigo`, `pais`, `fecha_alta`, `rango_tamano` | Si una empresa pasa a `SUSPENDIDA` en 2026, sus visitas de 2025 deben seguir figurando bajo una empresa `ACTIVA`. |
| `dim_contrato` | **Tipo 1** | — | Todos | Las condiciones contractuales de cada contrato se identifican por `contrato_id`; cambios de texto o estado se sobrescriben. |
| `dim_usuario` | **Tipo 2** | `estado_elegibilidad` | `tipo_usuario`, `pais_registro`, `fecha_alta`, `cohorte_alta` | Permite ver en qué estado de elegibilidad estaba el usuario cuando realizó cada visita o cobro. |
| `dim_plan` | **Tipo 2** | `precio_base`, `estado` | `codigo`, `nombre`, `nivel`, `periodicidad` | Si sube el `precio_base` de un plan, los cobros previos conservan el precio vigente en su momento. |
| `dim_sede` | **Tipo 2** | `estado` | `nombre_sede`, geografía, `zona_horaria`, `radio_checkin_m`, datos del partner | Si una sede cierra, las visitas históricas mantienen que la sede estaba `ACTIVA` cuando ocurrieron. |
| `dim_actividad` | **Tipo 1** | — | `nombre_actividad`, `categoria` | Catálogo pequeño y estable de tipos de actividad normalizados. |
| `dim_estado_checkin` | Estática (basura) | — | — | Agrupa 3 banderas de baja cardinalidad (`5 × 4 × 2 = 40` combinaciones) para no saturar `fact_checkin` con texto repetido ni múltiples dimensiones diminutas. |
| `dim_estado_reserva` | Estática (basura) | — | — | Agrupa 2 banderas (`4 × 3 = 12` combinaciones) en una sola FK. |

### Miembro desconocido (`-1`)
Cada dimensión incluye una fila con clave `-1` (`Sin dato` / `Sin fecha`). De este modo todas las claves foráneas en las tablas de hechos son `NOT NULL`, manteniendo la integridad referencial y evitando que un `INNER JOIN` descarte hechos cuando falte una referencia en el origen.

---

## 5. Privacidad y minimización de datos

Como continuidad de los controles de seguridad del OLTP (RLS y vistas seudonimizadas), `wellhub_dw` aplica minimización de datos desde el diseño y **excluye** todo dato personal identificable o sensible:
- Excluidos de `usuario`: `nombres`, `apellidos`, `email_normalizado`, `titular_id`.
- Excluidos de `pago_suscripcion`: `token_metodo_pago`, `referencia_externa`.
- Excluidos de `checkin`: `hash_dispositivo`.
- Excluidos de `sede`: `direccion`, `latitud`, `longitud`.

Esta exclusión no limita ningún objetivo analítico: el DW responde preguntas agregadas (por empresa, plan, ciudad, tipo de usuario, cohorte de alta y periodo), nunca reportes nominales de personas concretas.

---

## 6. Validación del contrato: mapeo DW ← OLTP y fuentes externas

Todas las columnas definidas en el contrato v1 se validaron contra las 16 tablas de `wellhub` y las 4 fuentes externas. No se detectaron columnas faltantes ni conflictos que requieran modificar el contrato.

### Dimensiones

| Tabla DW | Columna DW | Origen en OLTP / fuente externa / regla |
|---|---|---|
| `dw.dim_tiempo` | `tiempo_key`, `fecha`, `dia`, `dia_semana`, `nombre_dia`, `es_fin_semana`, `semana_anio`, `mes`, `nombre_mes`, `anio_mes`, `trimestre`, `nombre_trimestre`, `semestre`, `anio` | Generadas en PostgreSQL con función PL/pgSQL y `generate_series('2024-01-01', '2027-12-31', '1 day')`, nombres en español. |
| `dw.dim_tiempo` | `es_feriado`, `nombre_feriado` | `feriados_ecuador.json` por `fecha` (`false` / `NULL` si no coincide). |
| `dw.dim_empresa` | `empresa_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_empresa` | `empresa_id` | `wellhub.empresa.empresa_id` (tras deduplicación por RUC, regla S5). |
| `dw.dim_empresa` | `nombre_comercial` | `wellhub.empresa.nombre_comercial` (limpieza de espacios y formato título, S3). |
| `dw.dim_empresa` | `identificacion_fiscal` | `wellhub.empresa.identificacion_fiscal` (solo dígitos, S5). |
| `dw.dim_empresa` | `pais_codigo`, `pais` | `UPPER(empresa.pais_codigo)` (S4) + cruce con `ubicaciones.csv` para `pais`. |
| `dw.dim_empresa` | `estado`, `fecha_alta` | `wellhub.empresa.estado` (SCD 2), `wellhub.empresa.fecha_alta::DATE`. |
| `dw.dim_empresa` | `rango_tamano` | Derivado contando `wellhub.usuario` (`tipo_usuario = 'EMPLEADO'`) por `empresa_id`: `Hasta 50`, `51 a 150`, `151 a 300`, `Más de 300`. |
| `dw.dim_empresa` | `fecha_inicio`, `fecha_fin`, `es_actual`, `version` | Columnas de control SCD tipo 2 gestionadas por el ETL. |
| `dw.dim_contrato` | `contrato_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_contrato` | `contrato_id`, `modalidad_facturacion`, `porcentaje_subsidio`, `estado`, `fecha_inicio`, `fecha_fin` | `wellhub.contrato_empresa.*` (`fecha_fin` admite `NULL`). |
| `dw.dim_contrato` | `rango_subsidio` | Derivado de `porcentaje_subsidio`: `0 %`, `1 a 25 %`, `26 a 50 %`, `51 a 75 %`, `76 a 100 %`. |
| `dw.dim_usuario` | `usuario_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_usuario` | `usuario_id`, `tipo_usuario`, `pais_registro`, `estado_elegibilidad`, `fecha_alta` | `wellhub.usuario.*` (`pais_registro` en mayúsculas S4; `estado_elegibilidad` en SCD 2; `fecha_alta::DATE`). |
| `dw.dim_usuario` | `cohorte_alta` | Derivado: `TO_CHAR(usuario.fecha_alta, 'YYYY-MM')`. |
| `dw.dim_usuario` | `fecha_inicio`, `fecha_fin`, `es_actual`, `version` | Columnas de control SCD tipo 2. |
| `dw.dim_plan` | `plan_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_plan` | `plan_id`, `codigo`, `nombre`, `nivel`, `periodicidad`, `estado` | `wellhub.plan.*` (`estado` en SCD 2). |
| `dw.dim_plan` | `precio_base` | `wellhub.plan.precio_base` en `USD` (convertido con `tipos_cambio.json` si `plan.moneda <> 'USD'`, SCD 2). |
| `dw.dim_plan` | `fecha_inicio`, `fecha_fin`, `es_actual`, `version` | Columnas de control SCD tipo 2. |
| `dw.dim_sede` | `sede_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_sede` | `sede_id`, `nombre_sede`, `zona_horaria`, `radio_checkin_m`, `estado` | `wellhub.sede.*` (`nombre` limpio S3; `estado` en SCD 2). |
| `dw.dim_sede` | `ciudad`, `provincia`, `pais_codigo`, `pais`, `region` | `wellhub.sede.ciudad` + `sede.pais_codigo` normalizados contra `ubicaciones.csv` (S1, S4). |
| `dw.dim_sede` | `partner_id`, `nombre_partner`, `tipo_partner` | Cruce `wellhub.sede.partner_id → wellhub.partner` (`nombre_comercial` limpio S3). |
| `dw.dim_sede` | `fecha_inicio`, `fecha_fin`, `es_actual`, `version` | Columnas de control SCD tipo 2. |
| `dw.dim_actividad` | `actividad_key` | Clave subrogada (`GENERATED ALWAYS AS IDENTITY`). |
| `dw.dim_actividad` | `nombre_actividad`, `categoria` | `wellhub.actividad.nombre` normalizado y deduplicado con `actividades.csv` (S2). |
| `dw.dim_estado_checkin` | `estado_checkin_key`, `estado`, `metodo_validacion`, `con_reserva` | Producto cartesiano precargado (`5 × 4 × 2 = 40` filas) basado en los dominios de `checkin.estado`, `checkin.metodo_validacion` y `checkin.reserva_id IS NOT NULL`. |
| `dw.dim_estado_reserva` | `estado_reserva_key`, `estado`, `origen` | Producto cartesiano precargado (`4 × 3 = 12` filas) basado en `reserva.estado` y `reserva.origen`. |

### Tablas de hechos

| Tabla DW | Columna DW | Origen en OLTP / fuente externa / regla |
|---|---|---|
| `dw.fact_checkin` | `tiempo_key` | Fecha local de la sede: `(checkin.fecha_hora AT TIME ZONE sede.zona_horaria)::DATE` en formato `AAAAMMDD`. |
| `dw.fact_checkin` | `usuario_key` | `checkin.suscripcion_id → suscripcion.usuario_id` → lookup SCD 2 en `dim_usuario` a la fecha local. |
| `dw.fact_checkin` | `empresa_key` | `checkin → suscripcion → usuario → empresa` (con RUC deduplicado) → lookup SCD 2 en `dim_empresa`. |
| `dw.fact_checkin` | `contrato_key` | `checkin.suscripcion_id → suscripcion.contrato_id` → lookup en `dim_contrato`. |
| `dw.fact_checkin` | `plan_key` | `checkin.suscripcion_id → suscripcion.plan_id` → lookup SCD 2 en `dim_plan`. |
| `dw.fact_checkin` | `sede_key` | `checkin.sede_id` → lookup SCD 2 en `dim_sede`. |
| `dw.fact_checkin` | `estado_checkin_key` | Lookup en `dim_estado_checkin` por `(estado, metodo_validacion, reserva_id IS NOT NULL)`. |
| `dw.fact_checkin` | `checkin_id`, `hora` | `checkin.checkin_id` (dimensión degenerada única); `hora` = hora local (`0..23`) en `sede.zona_horaria`. |
| `dw.fact_checkin` | `cantidad`, `es_aprobado` | `cantidad = 1`; `es_aprobado = 1` si `estado IN ('APROBADO', 'LIQUIDADO')`, si no `0`. |
| `dw.fact_checkin` | `distancia_sede_m`, `minutos_confirmacion` | `checkin.distancia_sede_m`; minutos entre `confirmado_partner_en` y `fecha_hora` (`NULL` si no confirmado). |
| `dw.fact_checkin` | `tarifa_aplicada_usd`, `importe_partner_usd` | `plan_sede.tarifa_checkin` vigente para `(plan_id, sede_id)` en la fecha local convertida a `USD` con `tipos_cambio.json` (S7); `importe_partner_usd = tarifa_aplicada_usd` si `es_aprobado = 1`, si no `0`. |
| `dw.fact_cobro` | `tiempo_key` | `COALESCE(pago_suscripcion.fecha_confirmacion, pago_suscripcion.fecha_creacion)::DATE` en formato `AAAAMMDD` (así los cobros rechazados conservan su mes real). |
| `dw.fact_cobro` | `usuario_key`, `empresa_key`, `contrato_key`, `plan_key` | `pago_suscripcion.suscripcion_id → suscripcion → usuario / empresa / contrato / plan` → lookups vigentes a la fecha del cobro. |
| `dw.fact_cobro` | `pago_usuario_id`, `estado_cobro` | `pago_suscripcion.pago_usuario_id` (única), `pago_suscripcion.estado`. |
| `dw.fact_cobro` | `es_aprobado` | `1` si `estado = 'APROBADO'`, si no `0`. |
| `dw.fact_cobro` | `importe_usuario_usd`, `subsidio_empresa_usd`, `ingreso_total_usd` | Si `estado = 'APROBADO'`: `pago_suscripcion.importe` y `suscripcion.subsidio_empresa` convertidos a `USD`, y su suma; si no, `0`. |
| `dw.fact_reserva` | `tiempo_key`, `hora_clase` | Fecha y hora local de la clase: `actividad.inicio AT TIME ZONE sede.zona_horaria`. |
| `dw.fact_reserva` | `usuario_key`, `empresa_key` | `reserva.usuario_id` y `reserva → usuario → empresa` → lookups SCD 2 vigentes a la fecha de la clase. |
| `dw.fact_reserva` | `sede_key`, `actividad_key`, `estado_reserva_key` | `reserva → actividad.sede_id` → `dim_sede`; `actividad.nombre` normalizado (`actividades.csv`) → `dim_actividad`; `(reserva.estado, reserva.origen)` → `dim_estado_reserva`. |
| `dw.fact_reserva` | `reserva_id`, `actividad_id` | Dimensiones degeneradas: `reserva.reserva_id` (única) y `reserva.actividad_id`. |
| `dw.fact_reserva` | `cantidad`, `es_cancelada`, `es_utilizada` | `cantidad = 1`; `1/0` según `reserva.estado = 'CANCELADA'` o `'UTILIZADA'`. |
| `dw.fact_reserva` | `horas_anticipacion`, `capacidad_clase` | Diferencia en horas entre `actividad.inicio` y `reserva.fecha_reserva`; `actividad.capacidad`. |

### Tablas OLTP excluidas del DW
- `wellhub.elegibilidad`: registro operativo de carga de RR. HH. previo al alta de usuarios.
- `wellhub.auditoria_evento`: bitácora técnica de seguridad y trazabilidad del OLTP.
- `wellhub.pago_partner` y `wellhub.detalle_pago_partner`: en el DW la liquidación y el gasto hacia partners se analizan directamente desde `fact_checkin.importe_partner_usd`.
