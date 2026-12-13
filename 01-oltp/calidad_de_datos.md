# Calidad del origen antes de la primera carga

Medición en PostgreSQL 17.12, de enero de 2024 a noviembre de 2026. Las [consultas de detección](sql/03_calidad.sql) se ejecutan antes del script de diciembre. Cada fila de la tabla cuenta registros de la entidad indicada.

| Código | Unidad y condición | Conteo |
|---|---|---:|
| S1 | Sedes con un alias de ciudad en vez del nombre canónico | 300 |
| S2 | Clases con un alias de actividad | 13 333 |
| S3 | Partners con espacios sobrantes o mayúsculas inconsistentes en el nombre comercial | 40 |
| S4 | Sedes con el código de país en minúsculas | 109 |
| S5 | Filas de empresa sobrantes después de agrupar por país y RUC normalizado | 6 |
| S6 | Visitas a menos de dos minutos de la anterior para la misma suscripción y sede | 1 000 |
| S7 | Filas de tarifa expresadas en monedas distintas de USD | 3 168 |

Las 206 empresas corresponden a 200 identidades fiscales normalizadas. Hay 1 001 000 visitas antes de limpiar y 1 000 000 tras descartar los reintentos. Una tarifa en otra moneda es válida en el OLTP. Para el DW se convierte según el mes de la visita.

## Revisión del origen

La suscripción identifica al usuario, el plan y el contrato. La sede identifica al partner. El check-in referencia la suscripción y la sede. Cuando hay una reserva se puede llegar al usuario y a la sede por dos caminos. Las tres [consultas de coherencia](sql/01_revision_3fn.sql) devolvieron cero discrepancias en la semilla original, en la carga nueva y tras aplicar diciembre.

En plan_sede, la tarifa corresponde a la combinación de plan, sede y comienzo de vigencia. El mismo par puede tener otro precio en una vigencia posterior. La restricción de exclusión impide que esas vigencias se solapen.

La tarifa aplicada en el detalle de una liquidación conserva el precio pactado para esa operación. Recalcularla con la tarifa actual cambiaría la historia. Los totales de liquidación son redundancias controladas del modelo físico. El CHECK comprueba la aritmética del importe neto. La conciliación de una cabecera con la suma de sus detalles requiere otra comprobación cuando existan liquidaciones.

## Volumen y controles

Se generaron 206 contratos, 25 000 empleados, 5 000 familiares, 32 000 suscripciones, 400 partners, 1 200 sedes, 7 200 tarifas, 60 000 clases, 150 000 reservas y 580 350 cobros. Cada visita tiene tarifa y suscripción vigentes en la fecha local de la sede. Los catálogos cubren todos los nombres de ciudad y actividad presentes.

El login de Pentaho vio los mismos conteos que el administrador en las 16 tablas. Las 12 tablas con RLS tienen política de lectura. El intento de insertar en plan devolvió permiso insuficiente.

En la prueba de diciembre, 30 usuarios y 3 empresas pasaron a suspendidos, 10 sedes cerraron y GOLD y DIAMOND subieron un 8 %. Entraron 1 800 clases, 4 500 reservas, 30 000 visitas y 29 550 cobros. La repetición del script se rechazó y quedaron 1 031 000 check-ins. Estos resultados son del OLTP; la comparación de versiones SCD 2 se hace en el DW después de la segunda carga de Pentaho.

La media diaria fue de 1 086 check-ins de lunes a jueves y 542 los domingos. En enero de 2025 fue de 1 345 por día y en diciembre del mismo año fue de 717. Los promedios incluyen los reintentos y usan la fecha local de la sede.
