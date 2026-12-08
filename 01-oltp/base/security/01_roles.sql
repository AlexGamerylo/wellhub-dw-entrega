-- Perfiles (roles) y usuarios de prueba
-- Los usuarios de la app no se conectan directo: el backend se conecta y fija
-- app.usuario_id / app.partner_id / app.empresa_id en cada petición

SET search_path TO wellhub, public;

DO $$
DECLARE r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'rol_admin_global',
        'rol_finanzas',
        'rol_partner',
        'rol_rrhh_empresa',
        'rol_usuario_app',
        'rol_auditor',
        'rol_backend'
    ] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', r);
        END IF;
    END LOOP;
END $$;

-- el backend actúa en nombre de usuarios y partners
GRANT rol_usuario_app, rol_partner TO rol_backend;

DO $$
DECLARE u RECORD;
BEGIN
    FOR u IN SELECT * FROM (VALUES
        ('demo_admin',    'rol_admin_global'),
        ('demo_finanzas', 'rol_finanzas'),
        ('demo_partner',  'rol_partner'),
        ('demo_rrhh',     'rol_rrhh_empresa'),
        ('demo_usuario',  'rol_usuario_app'),
        ('demo_auditor',  'rol_auditor'),
        ('demo_backend',  'rol_backend')
    ) AS t(usuario, rol) LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = u.usuario) THEN
            EXECUTE format('CREATE ROLE %I LOGIN PASSWORD %L CONNECTION LIMIT 20', u.usuario, 'demo123');
        END IF;
        EXECUTE format('GRANT %I TO %I', u.rol, u.usuario);
    END LOOP;
END $$;
