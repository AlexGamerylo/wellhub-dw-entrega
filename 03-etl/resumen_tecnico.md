# Resumen técnico del ETL

- **Origen y destino:** la conexión `WellHub` lee la base operativa. La conexión `wellhub_dw` escribe en la base analítica. Los CSV y JSON se cargan en cuatro tablas de staging. Las contraseñas quedan en la configuración local.
- **Transformaciones:** staging conserva los valores de origen. Las vistas SQL aplican S1–S7, corrigen la fecha local y buscan la tarifa vigente. Un reintento se registra por ID en `etl.rechazo`.
- **Historial:** cuatro dimensiones tienen SCD tipo 2 con vigencias incluyentes. La corrida recibe la fecha efectiva del cambio y los hechos resuelven las claves por la fecha del evento. El resto de atributos se actualiza según el contrato.
- **Publicación:** un job de Pentaho controla la secuencia y llama a las funciones SQL en PostgreSQL. Las dimensiones, los hechos y los controles del lote se publican en una transacción. Las claves degeneradas permiten repetir la carga sin crear copias.
- **Validación:** comparar el origen con las mediciones, verificar una recarga y consultar `etl.ejecucion` y `etl.rechazo`. El ejemplo de cambio de precio conserva la versión anterior y crea una nueva a partir de la fecha efectiva.
- **Capturas para la sección:** lienzos de extracción y job, corrida correcta y corrida fallida, dos versiones de un plan, rechazo S6 y conciliación de cobros. Capturar la integración final con los catálogos de Mateo y el esquema físico de Allan.
