-- Auditoría: solo inserción y cada evento encadenado con el hash del anterior

SET search_path TO wellhub, public;

-- Trigger que guarda solo los campos que cambiaron
CREATE OR REPLACE FUNCTION fn_auditar() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = wellhub, public
AS $$
DECLARE
    v_viejo    JSONB := CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END;
    v_nuevo    JSONB := CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END;
    v_cambio   JSONB;
    v_hash_ant TEXT;
    v_id       UUID;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        SELECT jsonb_object_agg(n.key, jsonb_build_object('antes', v_viejo -> n.key, 'despues', n.value))
          INTO v_cambio
          FROM jsonb_each(v_nuevo) n
         WHERE v_viejo -> n.key IS DISTINCT FROM n.value;
        IF v_cambio IS NULL THEN RETURN NEW; END IF;
    ELSE
        v_cambio := coalesce(v_nuevo, v_viejo);
    END IF;

    -- el token de pago no va a la auditoría
    v_cambio := v_cambio - 'token_metodo_pago';

    v_id := (coalesce(v_nuevo, v_viejo) ->> TG_ARGV[0])::uuid;

    -- uno a la vez para que no se rompa la cadena de hashes
    PERFORM pg_advisory_xact_lock(hashtext('auditoria_evento'));
    SELECT hash_integridad INTO v_hash_ant FROM auditoria_evento ORDER BY evento_id DESC LIMIT 1;

    INSERT INTO auditoria_evento (actor_id, rol_actor, accion, entidad, entidad_id,
                                  direccion_ip, datos_cambio, hash_integridad)
    VALUES (app_usuario(), session_user, TG_OP, TG_TABLE_NAME, v_id,
            inet_client_addr(), v_cambio,
            encode(sha256(convert_to(coalesce(v_hash_ant, '') || TG_OP || TG_TABLE_NAME
                                     || coalesce(v_id::text, '') || v_cambio::text, 'UTF8')), 'hex'));
    RETURN coalesce(NEW, OLD);
END $$;

-- Tablas auditadas
CREATE TRIGGER tg_audit_plan_sede AFTER INSERT OR UPDATE OR DELETE ON plan_sede
    FOR EACH ROW EXECUTE FUNCTION fn_auditar('plan_id');
CREATE TRIGGER tg_audit_pago_partner AFTER INSERT OR UPDATE OR DELETE ON pago_partner
    FOR EACH ROW EXECUTE FUNCTION fn_auditar('pago_partner_id');
CREATE TRIGGER tg_audit_detalle_pago AFTER UPDATE OR DELETE ON detalle_pago_partner
    FOR EACH ROW EXECUTE FUNCTION fn_auditar('detalle_pago_id');
CREATE TRIGGER tg_audit_pago_susc AFTER UPDATE OR DELETE ON pago_suscripcion
    FOR EACH ROW EXECUTE FUNCTION fn_auditar('pago_usuario_id');
-- en checkin solo UPDATE, auditar cada INSERT sería demasiado
CREATE TRIGGER tg_audit_checkin AFTER UPDATE ON checkin
    FOR EACH ROW EXECUTE FUNCTION fn_auditar('checkin_id');

-- Bloquea UPDATE, DELETE y TRUNCATE en la auditoría
CREATE OR REPLACE FUNCTION fn_auditoria_inmutable() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'auditoria_evento es de solo inserción (% bloqueado)', TG_OP;
END $$;

CREATE TRIGGER tg_auditoria_inmutable BEFORE UPDATE OR DELETE ON auditoria_evento
    FOR EACH ROW EXECUTE FUNCTION fn_auditoria_inmutable();
CREATE TRIGGER tg_auditoria_no_truncate BEFORE TRUNCATE ON auditoria_evento
    FOR EACH STATEMENT EXECUTE FUNCTION fn_auditoria_inmutable();

-- Eventos cuyo hash no cuadra (tiene que salir vacío)
CREATE OR REPLACE FUNCTION verificar_auditoria()
RETURNS TABLE (evento_id BIGINT, problema TEXT)
LANGUAGE sql STABLE AS $$
    SELECT e.evento_id, 'hash no coincide'
    FROM (SELECT a.*, lag(a.hash_integridad) OVER (ORDER BY a.evento_id) AS hash_ant
          FROM auditoria_evento a) e
    WHERE e.hash_integridad <> encode(sha256(convert_to(
            coalesce(e.hash_ant, '') || e.accion || e.entidad
            || coalesce(e.entidad_id::text, '') || e.datos_cambio::text, 'UTF8')), 'hex');
$$;

GRANT EXECUTE ON FUNCTION verificar_auditoria() TO rol_auditor;
