# Fuentes para staging

Los CSV usan UTF-8, coma y cabecera. Cada alias coincide con el texto crudo, incluidos los espacios finales. Si se usa una clave normalizada en Pentaho, deduplicar el catálogo por esa misma clave antes del cruce.

El calendario usa el día de descanso efectivo de los feriados nacionales ordinarios. Incluye los traslados de los calendarios oficiales [2024–2025](https://www.turismo.gob.ec/wp-content/uploads/2022/12/CALENDARIO-FERIADOS-2023-2025-06-12-2022-.pdf) y [2025–2030](https://www.produccion.gob.ec/wp-content/uploads/2026/11/Calendario-feriados-nacionales-2025-2030-1.pdf). Las suspensiones extraordinarias de jornada y las fiestas locales quedan fuera de este indicador.

Para cada mes y moneda, se promedió el inverso de cada cotización diaria disponible con base USD en [Frankfurter](https://api.frankfurter.dev/v2/rates?from=2024-01-01&to=2026-12-13&base=USD&quotes=PEN,COP,BRL,MXN). Multiplicar el importe local por usd_por_unidad. Diciembre de 2026 usa el promedio disponible al 13 de diciembre para el escenario de prueba.
