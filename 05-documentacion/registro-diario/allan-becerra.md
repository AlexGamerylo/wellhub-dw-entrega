# Registro diario · Allan Becerra

Formato y reglas en `docs/06_guia_bitacora.md`. Una entrada por día trabajado, la más reciente al final.

## 2026-12-07 (lunes) · 2 h

- Hice: verifiqué mis herramientas, conecté mi rama `allan-becerra` al repositorio remoto y creé la base OLTP `wellhub` del Parcial 1 con 1 000 000 de check-ins. Validé la sección 3 del contrato contra las 16 tablas del OLTP, documenté las decisiones del diseño dimensional en `02-dw/modelo/justificacion.md` (constelación de 3 hechos y 9 dimensiones, grano, desnormalización frente a copo de nieve, SCD 1 y 2, miembro desconocido `-1` y privacidad) y construí el diagrama en draw.io exportado a PNG de alta resolución (3904×2612 px).
- Problema: al correr comandos de Git estaba en la carpeta padre y no dentro de `wellhub-dw`; además, una primera copia en JPG del diagrama quedó comprimida a 1024×685 px y perdía nitidez en las columnas.
- Solución: entré a la carpeta `wellhub-dw` donde ya estaba configurado el remoto y los hooks; para el diagrama usé directamente el PNG original exportado al 200 % desde draw.io y lo guardé en `02-dw/modelo/` y `05-documentacion/capturas/allan/`.
- Commit: `4ed0613` "agrega diagrama y justificacion del modelo dimensional"
- Captura: `05-documentacion/capturas/allan/constelacion_wellhub.png`
- Aprendí: por qué las dimensiones con SCD tipo 2 necesitan clave subrogada entera para mantener la verdad histórica (p. ej., una empresa suspendida hoy no debe alterar sus check-ins de 2025 cuando estaba activa), por qué se usa la fecha local de la sede y no UTC, cómo usar `COALESCE(fecha_confirmacion, fecha_creacion)` para no perder el mes real de cobros rechazados, y por qué excluir datos personales no afecta el análisis agregado del negocio.
- Siguiente: abrir el Pull Request de Semana 1 hacia `main` y empezar los scripts SQL `01` a `06` para implementar físicamente `wellhub_dw`.

## 2026-12-09 (miércoles) · 1.5 h

- Hice: implementé y probé de cero los scripts `01` a `06` del Data Warehouse `wellhub_dw`: creación de base y cuatro esquemas (`staging`, `dw`, `etl`, `bi`), `dim_tiempo` con función PL/pgSQL (`1461` días de 2024 a 2027 en español y prueba de `ROLLUP`), las 8 dimensiones restantes con SCD 1/2 y dimensiones basura, las 3 tablas de hechos con 18 claves foráneas, los miembros desconocidos `-1` y las combinaciones de las dimensiones basura (`40` y `12`), y los roles de seguridad (`rol_etl_escritura_dw`, `rol_app_lectura`, `etl_pentaho`, `app_dashboard`) con `.env.example` sin contraseñas en código. Probé que `app_dashboard` lee `dw.dim_tiempo` (`1462` filas) pero recibe `permission denied` al intentar un `DELETE`, y subí todo a `origin/allan-becerra`.
- Problema: inicialmente ejecuté `01_crear_base_y_esquemas.sql` desde otra carpeta y `psql` no encontró el archivo; además, antes de que me agregaran como colaborador en GitHub el `push` quedaba bloqueado.
- Solución: cambié a la carpeta `wellhub-dw` y ejecuté de cero los seis scripts en orden sin errores; una vez habilitado el acceso al repositorio hice `push` a `allan-becerra`.
- Commit: `f0aaa1f` "implementa scripts 01 a 06 del dw con dimensiones hechos y roles"
- Captura: `05-documentacion/capturas/allan/app_dashboard_sin_delete.png`
- Aprendí: por qué `tiempo_key` en formato `AAAAMMDD` facilita rangos y particionamiento, por qué las dimensiones SCD 2 usan `UNIQUE (clave_negocio, fecha_inicio)`, cómo las dimensiones basura evitan repetir textos o crear múltiples FK pequeñas, y por qué se asignan permisos a roles de grupo sin login (RBAC) en vez de dárselos directo a cada usuario.
- Siguiente: abrir el Pull Request de las entregas de Semana 1 y 2 hacia `main`, y empezar Semana 3 (datos de prueba de 1 millón de filas en `02-dw/dev/`, pruebas de rendimiento sin/con índices, particionamiento de `fact_checkin` y plan de respaldo).

## 2026-12-10 (jueves) · 2 h

- Hice: generé datos de prueba en `02-dw/dev/datos_prueba.sql` (`1 000 000` de check-ins, `600 000` cobros y `150 000` reservas ordenados cronológicamente), medí las cinco consultas típicas del dashboard en `08_pruebas_rendimiento.sql` sin índices (`01_planes_sin_indices.txt`), creé 25 índices en `07_indices.sql` (BRIN de `24 kB` en `fact_checkin(tiempo_key)`, índices compuestos, B-tree en las FK y parciales `WHERE es_actual` en dimensiones SCD 2) y volví a medir (`02_planes_con_indices.txt`, bajando bloques entre 89 % y 97 % y tiempos hasta 84 %, p. ej. Q3 de `149.67 ms` a `23.42 ms`). Luego particioné `dw.fact_checkin` por mes en `09_particionado.sql` (48 particiones mensuales 2024–2027 + `fact_checkin_otros DEFAULT`, con `UNIQUE (checkin_id, tiempo_key)`), comprobé *partition pruning* leyendo solo `fact_checkin_2026_06` en `12.35 ms` (`03_partition_pruning.txt`), y redacté `02-dw/plan_de_respaldo.md` con `pg_dump -Fc`.
- Problema: al guardar las evidencias en la segunda corrida ejecuté un comando con `Out-File` desde CMD en lugar de PowerShell y falló; además, inicialmente la primera ejecución de `datos_prueba.sql` falló porque la consola estaba en otro directorio.
- Solución: corregí la ruta a `wellhub-dw` y guardé las salidas desde CMD con redirección estándar (`>`), verificando los planes con `findstr`.
- Commit: `f6f7aa8` "agrega indices pruebas de rendimiento particionado y plan de respaldo"
- Captura: pendientes las capturas de consola para el documento APA (`ROLLUP`, lista de FK e índices, `EXPLAIN` antes/después y *partition pruning*); planes completos guardados en `02-dw/evidencias/`.
- Aprendí: la diferencia entre `ANALYZE` (actualizar estadísticas del optimizador) y `EXPLAIN (ANALYZE, BUFFERS)` (medir plan, bloques y tiempo real), por qué BRIN pesa `24 kB` frente a `19 MB` de un B-tree cuando las filas están ordenadas por fecha, cómo el particionamiento por rango cumple completitud, disyunción y reconstrucción, y por qué el respaldo del DW sigue siendo necesario para no perder el histórico SCD tipo 2.
- Siguiente: tomar las cuatro capturas de consola para `05-documentacion/capturas/allan/`, abrir el Pull Request hacia `main` y redactar mi sección del documento general y mi bitácora final en formato APA 7 (Semana 4).

## 2026-12-11 (viernes) · 2 h

- Hice: tomé las cinco capturas de consola faltantes en PNG (`dim_tiempo_rollup.png`, `fk_e_indices.png`, `explain_antes_q3.png`, `explain_despues_q3.png` y `partition_pruning.png`), completando las siete figuras en `05-documentacion/capturas/allan/`. Redacté y armé en formato APA 7 mis dos entregables finales de documentación usando las plantillas oficiales con la portada completa (docente Shirley Guisella Coque Villegas): mi sección del documento general (`05-documentacion/secciones/03_04_dw_Becerra.docx`, 11 páginas con 2 tablas APA y 7 figuras) y mi bitácora técnica final (`05-documentacion/bitacoras/Bitacora_Becerra_Allan.docx` y `.pdf`, con 5 figuras y consulta SQL optimizada).
- Problema: las capturas de consola guardadas originalmente como JPG no eran reconocidas por el lector de imágenes de los documentos Word al incrustarlas.
- Solución: convertí las cinco capturas a formato PNG estándar, verifiqué ambos documentos `.docx` con todas sus figuras incrustadas y exporté la bitácora final a PDF.
- Commit: `1c61855` "agrega seccion del documento bitacora final y capturas en apa"
- Captura: `dim_tiempo_rollup.png`, `fk_e_indices.png`, `explain_antes_q3.png`, `explain_despues_q3.png`, `partition_pruning.png`.
- Aprendí: cómo estructurar la documentación técnica y la bitácora individual en normas APA 7 (tablas solo con bordes horizontales, figuras numeradas citadas en el texto, citas de Inmon, Kimball, Connolly y Coronel, y redacción directa basada en evidencias reales).
- Siguiente: abrir el Pull Request en GitHub desde `allan-becerra` hacia `main` para integrar todas mis entregas (modelo, scripts `01` a `09`, evidencias, respaldo, sección del documento y bitácora final) y esperar el ETL real de Bryan para repetir las mediciones sobre datos definitivos si se requiere.
