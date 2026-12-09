-- Crea la base wellhub_dw (si no existe) y los cuatro esquemas del proyecto.
-- Ejecucion desde la base postgres:
--   psql -U postgres -d postgres -v ON_ERROR_STOP=1 -f 02-dw/sql/01_crear_base_y_esquemas.sql

-- Crea la base de datos solo si aun no existe
SELECT 'CREATE DATABASE wellhub_dw ENCODING ''UTF8'''
WHERE NOT EXISTS (
    SELECT 1
    FROM pg_database
    WHERE datname = 'wellhub_dw'
)\gexec

-- Cambia la conexion a la nueva base del Data Warehouse
\connect wellhub_dw

-- Reinicia los esquemas para permitir ejecucion repetible desde cero
DROP SCHEMA IF EXISTS bi CASCADE;
DROP SCHEMA IF EXISTS etl CASCADE;
DROP SCHEMA IF EXISTS dw CASCADE;
DROP SCHEMA IF EXISTS staging CASCADE;

-- Esquema de area intermedia (copias crudas del OLTP y fuentes externas)
CREATE SCHEMA staging;

-- Esquema del modelo dimensional (dimensiones y tablas de hechos)
CREATE SCHEMA dw;

-- Esquema de control y auditoria de cargas del ETL
CREATE SCHEMA etl;

-- Esquema de vistas y vistas materializadas para el dashboard
CREATE SCHEMA bi;

-- Descripciones de la base y de cada esquema
COMMENT ON DATABASE wellhub_dw IS 'Data Warehouse de Wellhub (modelo en constelacion)';
COMMENT ON SCHEMA staging IS 'Area intermedia con copias crudas del OLTP y fuentes externas';
COMMENT ON SCHEMA dw IS 'Modelo dimensional: dimensiones conformadas y tablas de hechos';
COMMENT ON SCHEMA etl IS 'Control de ejecuciones y rechazos del proceso ETL';
COMMENT ON SCHEMA bi IS 'Capa de consumo con vistas y vistas materializadas para la app';
