# Registro diario · Mateo Chávez

Una entrada por día trabajado, la más reciente al final.

## 2026-12-10 (jueves)

**Revisión y preparación de los datos**

- Hice: revisé las 16 tablas de Wellhub. Comprobé que los datos de usuarios, contratos, visitas
  y reservas coincidieran. Los tres controles de coherencia dieron cero diferencias.
- Hice: generé 35 meses de operaciones simuladas y preparé dos archivos CSV y dos JSON con
  ubicaciones, actividades, feriados y tipos de cambio.
- Commit: `39aac3a` "OLTP Implementada"

## 2026-12-11 (viernes)

**Calidad, seguridad e historial**

- Hice: introduje 1 000 reintentos a los 45 segundos de la entrada original para probar la
  limpieza. Al separarlos quedaron 1 000 000 de registros de ingreso.
- Hice: verifiqué que la cuenta de extracción pudiera leer las 16 tablas sin modificar el
  origen. Preparé los cambios de diciembre para comprobar que el almacén conservara los precios
  y estados anteriores.
- Commit: `39aac3a` "OLTP Implementada"

## 2026-12-13 (domingo)

**Integración y documentación**

- Hice: probé la carga con Pentaho. Al indicar la fecha de corte, la lectura bajó de 1 031 000
  a 31 382 entradas. En ambos ensayos se incorporaron 64 050 hechos. El almacén quedó con
  1 794 400 hechos y comprobé que los importes de cada cobro coincidieran con el origen.
- Problema: la carga incremental leía todo el historial porque el job calcula la fecha de
  corte en un parámetro y la consulta de extracción lee otro.
- Solución: pasé a Kitchen el corte calculado y la lectura bajó a 31 382 entradas.

- Hice: revisé las siete vistas del panel y reuní las evidencias en el documento general. Al
  comparar 2024 y 2025 observé que aumentó la cantidad de usuarios activos, aunque las visitas
  por persona bajaron de 22,72 a 17,01.
- Hice: entregué mi bitácora técnica y mi conclusión en el documento general.
- Commit: `1acce8e` "Documentacion Proyecto", `c32e63a` "agrega bitácora técnica y registro
  diario de mateo" y `29c340a` "agrega conclusión de mateo al documento general"
