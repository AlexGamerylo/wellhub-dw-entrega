# Bitácora diaria · Mateo Chávez

### Jueves · Revisión y preparación de los datos

- Revisé las 16 tablas de Wellhub. Comprobé que los datos de usuarios, contratos, visitas y reservas coincidieran. Los tres controles de coherencia dieron cero diferencias.
- Generé 35 meses de operaciones simuladas y preparé dos archivos CSV y dos JSON con ubicaciones, actividades, feriados y tipos de cambio.

### Viernes · Calidad, seguridad e historial

- Introduje 1 000 reintentos a los 45 segundos de la entrada original para probar la limpieza. Al separarlos quedaron 1 000 000 de registros de ingreso.
- Verifiqué que la cuenta de extracción pudiera leer las 16 tablas sin modificar el origen. Preparé los cambios de diciembre para comprobar que el almacén conservara los precios y estados anteriores.

### Sábado · Integración y documentación

- Probé la carga con Pentaho. Al indicar la fecha de corte, la lectura bajó de 1 031 000 a 31 382 entradas. En ambos ensayos se incorporaron 64 050 hechos. El almacén quedó con 1 794 400 hechos y comprobé que los importes de cada cobro coincidieran con el origen.
- Revisé las siete vistas del panel y reuní las evidencias en el documento general. Al comparar 2024 y 2025 observé que aumentó la cantidad de usuarios activos, aunque las visitas por persona bajaron de 22,72 a 17,01.
