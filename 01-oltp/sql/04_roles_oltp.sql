-- Lectura de tablas del origen, incluidas las protegidas por RLS.
\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE
    tabla RECORD;
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='rol_etl_lectura_oltp') THEN
        CREATE ROLE rol_etl_lectura_oltp NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='etl_pentaho') THEN
        CREATE ROLE etl_pentaho LOGIN;
    END IF;
    GRANT rol_etl_lectura_oltp TO etl_pentaho;
    GRANT USAGE ON SCHEMA wellhub TO rol_etl_lectura_oltp;
    FOR tabla IN SELECT oid::regclass AS nombre, relrowsecurity
                 FROM pg_class WHERE relnamespace='wellhub'::regnamespace AND relkind IN ('r','p')
    LOOP
        EXECUTE format('GRANT SELECT ON %s TO rol_etl_lectura_oltp', tabla.nombre);
        IF tabla.relrowsecurity THEN
            EXECUTE format('DROP POLICY IF EXISTS p_etl_lectura ON %s', tabla.nombre);
            EXECUTE format('CREATE POLICY p_etl_lectura ON %s FOR SELECT TO rol_etl_lectura_oltp USING (true)', tabla.nombre);
        END IF;
    END LOOP;
END $$;
COMMIT;
