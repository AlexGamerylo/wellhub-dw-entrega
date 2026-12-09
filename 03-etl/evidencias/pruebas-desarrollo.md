# Pruebas de desarrollo del ETL

Fecha: 8 de diciembre de 2026. Pentaho PDI 9.4 y PostgreSQL 18.4. Bases aisladas y catálogos de muestra. Los conteos no corresponden a la base local de producción ni al volumen final.

| Prueba | Resultado observado |
|---|---|
| SQL de staging | 16 tablas creadas. |
| Importación de catálogos | Una fila por cada archivo CSV o JSON. |
| Limpieza | Las aserciones de S1 a S7, hora local y vigencia de la tarifa pasaron. |
| Historial | Un aumento de precio cerró la versión anterior el 30 de noviembre y abrió otra el 1 de diciembre. |
| Recarga FULL | 100 096 leídas, 0 inserciones o actualizaciones, 0 rechazos. |
| INCREMENTAL | 100 101 leídas, 4 inserciones, 1 rechazo S6. |
| Falla de archivos | Kitchen falló por la carpeta inexistente y la auditoría marcó FALLIDA. |
| FULL desde cero | 100 101 leídas, 100 100 inserciones, 1 rechazo S6, 87 segundos. |

## Corrida FULL desde cero

| Hecho | Leídas | Cargadas | Rechazadas |
|---|---:|---:|---:|
| Check-in | 102 | 101 | 1 |
| Cobro | 3 | 3 | 0 |
| Reserva | 99 996 | 99 996 | 0 |

La conciliación de cobros dio USD 75,00 de importe de usuario en ambos lados. Los 41 check-ins sin tarifa y las reservas con clave desconocida deben revisarse con el catálogo real. Los datos de desarrollo no acreditan la ejecución con el DDL final ni el rendimiento al millón de check-ins.
