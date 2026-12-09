# Reglas de limpieza de Wellhub

| Regla | Aplicación en SQL | Caso a comprobar |
|---|---|---|
| S1 | `v_sede` cruza alias y país con ubicaciones | GYE → Guayaquil |
| S2 | `v_actividad` busca en el catálogo por alias normalizado | Spining → Spinning |
| S3 | `v_sede` normaliza nombres de sedes y partners | Elimina espacios repetidos |
| S4 | `v_sede` y `v_empresa_mapa` normalizan el código | ec → EC |
| S5 | `v_empresa_mapa` agrupa por país y RUC sin separadores | Usar `empresa_canonica` al cargar los hechos |
| S6 | `v_checkin_clasificado` detecta reintentos consecutivos de menos de dos minutos | Conservar el primero y registrar los demás en el control ETL |
| S7 | `tasa_usd` busca el factor del mes y valida que sea positivo y único | PEN × tasa mensual. Tasa ausente queda pendiente de conciliación |

`v_checkin` resuelve la fecha local y la tarifa vigente. `v_actividad` calcula la hora local de la clase. La etapa de carga debe usar esas fechas para buscar la dimensión de tiempo.

Los catálogos externos definitivos y sus conteos por regla se validan al recibir los archivos del origen. Los rechazos persistentes se conectan en la fase de auditoría.
