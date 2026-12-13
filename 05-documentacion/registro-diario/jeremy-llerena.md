# Registro diario · Jeremy Llerena

Formato y reglas en `docs/06_guia_bitacora.md`. Una entrada por día trabajado, la más reciente al final.

## 2026-12-06 (domingo) · 45 min

- Hice: revisé el enunciado y repartí el proyecto entre los cuatro según lo visto en Base de
  Datos I y II. Preparé el plan y el repositorio de trabajo, y definí que la entrega vaya en otro
  repositorio, solo con el resultado.
- Siguiente: subir la estructura para que cada uno empiece su parte.

## 2026-12-07 (lunes) · 35 min

- Problema: había tomado como base el proyecto de Base de Datos I, y el enunciado pedía el del
  Parcial 1 de Base de Datos II (Wellhub).
- Solución: cambié la base de origen y ajusté el plan y el contrato de datos a Wellhub.
- Commit: `1168ccb` "estructura inicial del proyecto, plan y contrato de datos"
- Siguiente: empezar la app.

## 2026-12-10 (jueves) · 50 min

**Esqueleto y diseño**

- Hice: la base de la app (API, web y pantalla Resumen). Los toques de diseño salieron de un
  proyecto personal mío, donde ya tenía avanzados los tokens, los botones y los gráficos. Aquí
  solo hubo que aplicarlos.
- Commit: `5582be7` "agrega esqueleto de la app con api, web y pantalla resumen"
- Problema: lo que más me costó fue conectar los datos con lo que se muestra, o sea, que cada
  pantalla consuma los datos que le tocan.
- Solución: un esquema `bi` con vistas que juntan cada hecho con sus dimensiones, y un endpoint
  de la API por cada pantalla.
- Decisión: la app entra con `app_dashboard`, un usuario de solo lectura. En un data warehouse
  los datos no se borran, la app solo los consulta. Si alguien ataca la app, no puede modificar
  la base.

**Esquema `bi` y vistas materializadas**

- Hice: las vistas y tres vistas materializadas. La vista es una consulta guardada y siempre está
  al día. La materializada guarda el resultado y es rápida, pero hay que refrescarla después de
  cada carga.
- Commit: `1ae309b` "agrega esquema bi con vistas y vistas materializadas"
- Decisión: el mapa de calor solo se guarda con país y tipo de partner. Con todos los filtros
  eran 601 962 filas y el hecho tiene 1 millón, así que no resumía casi nada. Con otros filtros
  se consulta el detalle.
- Decisión: las vistas las refresca el usuario del ETL, porque los datos solo cambian con la
  carga y ese es el momento de refrescar.

**Filtros**

- Hice: los filtros de plan y modalidad. Cada filtro se valida y va como parámetro. Si no, habría
  inyección SQL: alguien escribe código en el filtro y la base lo ejecuta.
- Commit: `50888d8` "agrega filtros de plan y modalidad con consultas parametrizadas"
- Decisión: el país no filtra los ingresos. El país sale de la sede y un cobro es de la
  suscripción, no de una visita, así que `fact_cobro` no tiene sede. La pantalla lo avisa en vez
  de mostrar un número engañoso.

**Tendencias y empresas**

- Hice: el drill-down de año a trimestre y a mes. Por ejemplo, 2025 tiene 301 516 check-ins
  aprobados, el trimestre 2 tiene 75 339, y abril, mayo y junio suman ese trimestre. Para volver
  a subir es roll-up.
- Commit: `bba900d` "agrega pantallas tendencias y empresas con drill-down"
- Resultado: la primera es Empresa Corporativa 138 con 1 629 visitas y el promedio es 1 507, o
  sea, casi no hay diferencia. Subsidio tiene 180 767 visitas y las otras modalidades unas 60 000
  cada una. Son datos de prueba, en los que 3 de cada 5 contratos se generan con subsidio.

**Error de la caché**

- Problema: la barra de filtros se cayó con `datos.empresas is not iterable`. El navegador guarda
  las opciones cinco minutos y tenía la respuesta de antes de que existiera el filtro de empresa.
- Solución: si falta una lista, se usa una vacía. Si falla una pantalla, sale un mensaje y un
  botón para recargar.
- Commit: `639e49f` "corrige caida de filtros con respuesta vieja en cache"
- Aprendí: aunque el código esté bien, el navegador puede tener datos viejos. No hay que asumir
  que la respuesta siempre llega completa.

**Partners, planes, clases y validación**

- Hice: los endpoints y las pantallas que faltaban.
- Commits: `8cb3f0b` "agrega endpoints de partners, planes, clases y validacion" y `203a869`
  "agrega pantallas de partners, planes, clases y validacion"
- Resultado: para la gerencia la más útil es Resumen, por los ingresos, el margen y los pagos a
  partners. La tasa de rechazo sale cerca del 20 % porque los datos son sintéticos y al azar: hay
  cinco estados con la misma probabilidad, y uno de cinco es 20 %.
- Aprendí: la importancia de la inteligencia de negocios en cómo se presentan los datos.

**Optimización**

- Problema: las consultas sobre el detalle de check-ins eran lentas. La del resumen tardaba
  720 ms.
- Solución: cambié `JOIN` por `LEFT JOIN` en las vistas. Un `JOIN` puede eliminar filas, así que
  PostgreSQL tiene que revisar cada dimensión. Un `LEFT JOIN` a una clave única no quita ni
  duplica filas, y si la consulta no usa esa dimensión, se la salta. Bajó a 359 ms con los mismos
  resultados.
- Commit: `684d1de` "optimiza vistas bi con left join y guarda planes de ejecucion"
- Aprendí: el índice BRIN guarda rangos por bloque, ocupa poco y sirve porque los datos están
  ordenados por fecha. En los planes, las lecturas de dimensiones bajaron de 18 a 3.
- Por mejorar: contar usuarios distintos sobre unas 340 000 filas sigue lento. Se podría hacer
  una materializada por usuario y mes, o subir `work_mem`, porque el plan ordena en disco.

**Integración**

- Hice: el script `scripts/ejecutar_todo.ps1`, que corre OLTP, DW, ETL y esquema `bi` en orden.
  Por ahora solo está probada la etapa de la app.
- Commit: `788dd48` "agrega script ejecutar_todo y actualiza readme de la app"
- Siguiente: completar la bitácora.

## 2026-12-11 (viernes) · 30 min

- Hice: repasé cada etapa de la app y completé este registro.
- Captura: pendiente (van en `05-documentacion/capturas/jeremy/`)
- Siguiente: tomar las capturas y hacer la prueba completa cuando estén en `main` las partes de
  Mateo, Allan y Bryan.

## 2026-12-13 (domingo) · 1 h

**Revisión e integración**

- Hice: revisé los pull request de Allan, Bryan y Mateo antes de que entraran a `main`. Corrí los
  scripts de Allan desde cero en una base aparte para ver que funcionen.
- Problema: el `09_particionado.sql` de Allan cambia la unicidad de `fact_checkin` a
  `(checkin_id, tiempo_key)` y la carga de Bryan usaba `ON CONFLICT (checkin_id)`.
- Solución: se lo avisé a Bryan y lo corrigió antes de unir su rama.
- Commit: `9893dd5` "corrige la recarga de check-ins al cambiar de partición" (de Bryan)

**Prueba completa**

- Hice: la prueba de punta a punta con `scripts/ejecutar_todo.ps1`: OLTP con el generador de
  Mateo, DW de Allan, job de Pentaho de Bryan y esquema `bi`.
- Commit: `9c7cf6d` "carga el oltp con el generador y las fuentes de mateo"
- Problema: el job terminó sin error pero el DW quedó vacío. El job buscaba la base `WellHub` y
  la nuestra es `wellhub`; el cmd partía `/param:DB_OLTP=wellhub` en el signo igual; y el rol
  `etl_pentaho` tenía límite de 10 conexiones cuando la extracción abre hasta 24.
- Solución: cada parámetro entre comillas, límite de 30 conexiones y una revisión que detiene el
  script si `fact_checkin` queda vacía.
- Commit: `dc0278d` "corrige parametros de kitchen y limite de conexiones del etl"
- Problema: la revisión atrapó otro error. La carga usa una tabla temporal y el script de roles
  le quita a PUBLIC el permiso de crearlas.
- Solución: le di ese permiso al rol del ETL.
- Commit: `fd72b49` "da permiso de tablas temporales al rol del etl"
- Hice: apliqué `05_cambios_para_historico.sql` de Mateo y corrí el job en modo incremental.
  Cargó solo los 30 000 check-ins de diciembre, y los planes GOLD y DIAMOND y los 30 usuarios
  suspendidos quedaron con dos versiones (SCD 2). Completé los pasos de ejecución en
  `entrega/README_ENTREGA.md`.
- Aprendí: que una parte funcione sola no quiere decir que funcione junta. Cada uno probó con su
  base, y los errores aparecieron recién al unir todo.
