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
