-- Crea toda la base: esquema, datos de prueba y seguridad
-- psql -v ON_ERROR_STOP=1 -d wellhub -f database/00_crear_todo.sql

\echo '== 1/3 Esquema'
\ir schema/01_extensiones.sql
\ir schema/02_tablas.sql
\ir schema/03_indices.sql

\echo '== 2/3 Datos de prueba'
\ir seed/01_datos_prueba.sql

\echo '== 3/3 Seguridad'
\ir security/01_roles.sql
\ir security/02_permisos.sql
\ir security/03_rls.sql
\ir security/04_vistas.sql
\ir security/05_auditoria.sql
\ir security/06_funciones_seguras.sql

\echo '== Base Wellhub creada'
