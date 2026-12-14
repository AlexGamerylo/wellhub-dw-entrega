# Validación de la carga de Wellhub con Pentaho

13 de diciembre de 2026 · Revisión de integración `552abe9` · Pentaho Data Integration 9.4.0.0-343 · PostgreSQL 17.12 · Java 21

Se ejecutó `03-etl/pentaho/job_principal.kjb` mediante Kitchen en dos entornos aislados con el mismo modelo dimensional, el rol `etl_pentaho` y los cuatro archivos definitivos. Se usó el origen inicial de Mateo y se aplicó `01-oltp/sql/05_cambios_para_historico.sql` una vez por copia. Los registros de ejecución usan UTC.

## Resultados

| Prueba | Entradas leídas | Hechos escritos en total | Reintentos S6 | Estado |
|---|---:|---:|---:|---|
| Carga completa hasta noviembre | 1 001 000 | 1 730 350 | 1 000 | OK |
| Diciembre con el parámetro por defecto | 1 031 000 | 64 050 | 1 000 | OK |
| Diciembre con el corte explícito | 31 382 | 64 050 | 2 | OK |

Los dos ensayos de diciembre parten del mismo corte de noviembre en bases independientes. Con el corte explícito se evitó volver a leer 999 618 entradas. Kitchen registró 204 segundos con el valor predeterminado y 67 segundos con el corte. Son mediciones de una ejecución por escenario en entornos aislados con distinta memoria de trabajo (32 y 64 MB, respectivamente). Los cobros y las reservas se vuelven a leer completos en ambas pruebas.

| Control al terminar diciembre | Resultado |
|---|---:|
| Visitas únicas | 1 030 000 |
| Cobros | 609 900 |
| Reservas | 154 500 |
| Total de hechos | 1 794 400 |
| Visitas duplicadas, visitas sin tarifa y hechos con claves desconocidas | 0 en cada control |
| Aportes de usuarios conciliados | USD 14 929 827,36 |
| Diferencias de importe por cobro | 0 |
| Versiones nuevas de usuarios, empresas, planes y sedes | 30, 3, 2 y 10 |

## Ajustes probados

### Conexiones y tablas temporales

El script `02-dw/sql/06_roles_y_permisos.sql` fija 10 conexiones para `etl_pentaho`. La extracción abrió 12 conexiones de lectura y 12 de escritura. PostgreSQL rechazó el primer intento y el control registró el estado `FALLIDA`. El script también retira los permisos generales de la base. Hace falta devolver al rol ETL la capacidad de crear las tablas temporales que utilizan `05_dimensiones.sql` y `06_hechos.sql`.

Sentencias aplicadas exclusivamente en los entornos de prueba, después de configurar los roles del almacén.

```sql
ALTER ROLE etl_pentaho CONNECTION LIMIT 24;
GRANT TEMP ON DATABASE wellhub_dw TO rol_etl_escritura_dw;
```

El límite de 24 cubrió un trabajo con uso exclusivo de la cuenta. Durante otro intento, una consulta de comprobación usó una conexión del mismo usuario y dejó solo 23 disponibles. Terminada esa consulta, la extracción pudo abrir las 24. El monitoreo se hizo con otra cuenta. La cuenta del panel mantuvo sus permisos originales.

### Inicio de la carga incremental

`00_iniciar.ktr` asigna el corte a `ETL_LIMITE_CHECKIN`. La consulta de `01_extraer_oltp.ktr` recibe `CHECKIN_DESDE`. Con el trabajo actual, el parámetro conservó el valor predeterminado `-infinity`. El registro de PostgreSQL confirmó ese valor en la condición de la consulta.

Antes de iniciar el segundo lote se consultó el corte en `wellhub_dw`.

```sql
SELECT etl.limite_checkin('INCREMENTAL');
```

Se pasó el resultado de esa consulta a Kitchen mediante `-param:CHECKIN_DESDE=2026-11-30T02:59:00.000000Z`. Este valor corresponde al lote inicial de la prueba. Debe calcularse de nuevo después de cada carga exitosa. La fecha efectiva de los cambios se fijó en `2026-12-01`.

De las 31 382 entradas leídas, 30 000 fueron nuevas, 1 380 ya estaban en el almacén y 2 correspondían a reintentos ya registrados. Los 29 550 cobros y las 4 500 reservas adicionales completaron los 64 050 hechos de diciembre.

## Estado de la integración en la revisión 3d736e3

El archivo `scripts/ejecutar_todo.ps1` ya establece un límite de 30 conexiones y concede TEMP al ejecutar la etapa del DW. Los cambios se incorporaron en `dc0278d` y `fd72b49`. Esta comprobación se hizo por lectura del script actualizado. Los ensayos anteriores usaron Kitchen directamente con el límite de 24.

- **Instalación independiente del DW**. Para que no dependa del script de integración, incorporar el permiso y ajustar el límite tanto al crear como al actualizar el usuario en el script de roles. Verificar que la cuenta del panel siga sin permiso TEMP.
- **Carga incremental**. En la entrada «Extraer OLTP» del trabajo, vincular el corte calculado con `CHECKIN_DESDE` para la carga incremental. Conservar los límites explícitos de pruebas y el intervalo completo de la carga inicial.
- **Comprobación conjunta**. Repetir el flujo desde una base vacía sin ajustes manuales. Contrastar las filas de `etl.medicion` y los resultados de `03-etl/sql/03_validaciones.sql` con las tablas anteriores.

## Evidencia

- [Carga completa](kitchen_full.log)
- [Incremental con valores predeterminados](kitchen_incremental_predeterminado.log)
- [Incremental con corte explícito](kitchen_incremental_con_corte.log)
- [Diagnóstico, auditoría y comparación con el origen](controles_pentaho.txt)

Los controles comparan los identificadores de origen y destino ordenados, mediante sumas SHA-256. En visitas se suman los reintentos únicos separados por S6. En cobros se comparan también el estado y los aportes de usuario y empresa en centavos. Los importes rechazados se contabilizan en cero.
