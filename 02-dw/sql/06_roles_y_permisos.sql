-- Crea los roles de minimo privilegio y los usuarios de conexion para wellhub_dw.
-- Las contrasenas se pasan por variables de psql (nunca escritas en el script):
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 ^
--        -v etl_password="TU_CLAVE_ETL" -v app_password="TU_CLAVE_APP" ^
--        -f 02-dw/sql/06_roles_y_permisos.sql

-- Verifica que ambas variables de contrasena hayan sido enviadas
\if :{?etl_password}
\else
    \echo 'ERROR: falta -v etl_password=...'
    \quit 1
\endif

\if :{?app_password}
\else
    \echo 'ERROR: falta -v app_password=...'
    \quit 1
\endif

-- Pasa las contrasenas a parametros de sesion para usarlas de forma segura en PL/pgSQL
SELECT set_config('wellhub_dw.etl_password', :'etl_password', FALSE);
SELECT set_config('wellhub_dw.app_password', :'app_password', FALSE);

-- Crea los roles de grupo (sin inicio de sesion directo)
DO $$
DECLARE
    v_rol TEXT;
BEGIN
    FOREACH v_rol IN ARRAY ARRAY['rol_etl_escritura_dw', 'rol_app_lectura'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_rol) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', v_rol);
        END IF;
    END LOOP;
END $$;

-- Crea o actualiza los usuarios de aplicacion y ETL con las contrasenas provistas
DO $$
DECLARE
    v_etl_pass TEXT := current_setting('wellhub_dw.etl_password');
    v_app_pass TEXT := current_setting('wellhub_dw.app_password');
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'etl_pentaho') THEN
        EXECUTE format('CREATE ROLE etl_pentaho LOGIN PASSWORD %L CONNECTION LIMIT 10', v_etl_pass);
    ELSE
        EXECUTE format('ALTER ROLE etl_pentaho LOGIN PASSWORD %L CONNECTION LIMIT 10', v_etl_pass);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_dashboard') THEN
        EXECUTE format('CREATE ROLE app_dashboard LOGIN PASSWORD %L CONNECTION LIMIT 20', v_app_pass);
    ELSE
        EXECUTE format('ALTER ROLE app_dashboard LOGIN PASSWORD %L CONNECTION LIMIT 20', v_app_pass);
    END IF;
END $$;

-- Restringe permisos por defecto del rol PUBLIC
REVOKE ALL ON DATABASE wellhub_dw FROM PUBLIC;
REVOKE ALL ON SCHEMA staging, dw, etl, bi FROM PUBLIC;

-- Permite conexion a la base solo a los roles del proyecto
GRANT CONNECT ON DATABASE wellhub_dw TO rol_etl_escritura_dw, rol_app_lectura;

-- Permisos del rol ETL: lectura y escritura en staging, dw y etl (puede crear tablas en staging y etl)
GRANT USAGE, CREATE ON SCHEMA staging, etl TO rol_etl_escritura_dw;
GRANT USAGE ON SCHEMA dw TO rol_etl_escritura_dw;

GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE
    ON ALL TABLES IN SCHEMA staging, dw, etl
    TO rol_etl_escritura_dw;

GRANT USAGE, SELECT
    ON ALL SEQUENCES IN SCHEMA staging, dw, etl
    TO rol_etl_escritura_dw;

GRANT EXECUTE
    ON ALL FUNCTIONS IN SCHEMA dw
    TO rol_etl_escritura_dw;

-- Permisos por defecto para objetos futuros que cree postgres en staging, dw y etl
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA staging, dw, etl
    GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON TABLES TO rol_etl_escritura_dw;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA staging, dw, etl
    GRANT USAGE, SELECT ON SEQUENCES TO rol_etl_escritura_dw;

-- Permisos del rol de la app: solo lectura sobre dw y bi (sin acceso a staging ni etl)
GRANT USAGE ON SCHEMA dw, bi TO rol_app_lectura;

GRANT SELECT
    ON ALL TABLES IN SCHEMA dw, bi
    TO rol_app_lectura;

-- Permisos por defecto para futuras vistas y vistas materializadas en dw y bi
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA dw, bi
    GRANT SELECT ON TABLES TO rol_app_lectura;

-- Asigna cada usuario a su rol de minimo privilegio
GRANT rol_etl_escritura_dw TO etl_pentaho;
GRANT rol_app_lectura TO app_dashboard;
