-- Crea indices B-tree, compuestos, parciales y BRIN sobre el esquema dw.
-- Cada indice incluye su justificacion segun las consultas del dashboard y del ETL.
-- Ejecucion:
--   psql -U postgres -d wellhub_dw -v ON_ERROR_STOP=1 -f 02-dw/sql/07_indices.sql

-- Elimina indices previos para permitir reejecucion limpia
DROP INDEX IF EXISTS dw.idx_fact_checkin_tiempo_brin;
DROP INDEX IF EXISTS dw.idx_fact_checkin_tiempo_empresa;
DROP INDEX IF EXISTS dw.idx_fact_checkin_tiempo_sede;
DROP INDEX IF EXISTS dw.idx_fact_checkin_usuario;
DROP INDEX IF EXISTS dw.idx_fact_checkin_empresa;
DROP INDEX IF EXISTS dw.idx_fact_checkin_contrato;
DROP INDEX IF EXISTS dw.idx_fact_checkin_plan;
DROP INDEX IF EXISTS dw.idx_fact_checkin_sede;
DROP INDEX IF EXISTS dw.idx_fact_checkin_estado_checkin;

DROP INDEX IF EXISTS dw.idx_fact_cobro_tiempo_plan;
DROP INDEX IF EXISTS dw.idx_fact_cobro_usuario;
DROP INDEX IF EXISTS dw.idx_fact_cobro_empresa;
DROP INDEX IF EXISTS dw.idx_fact_cobro_contrato;
DROP INDEX IF EXISTS dw.idx_fact_cobro_plan;

DROP INDEX IF EXISTS dw.idx_fact_reserva_actividad_tiempo;
DROP INDEX IF EXISTS dw.idx_fact_reserva_tiempo;
DROP INDEX IF EXISTS dw.idx_fact_reserva_usuario;
DROP INDEX IF EXISTS dw.idx_fact_reserva_empresa;
DROP INDEX IF EXISTS dw.idx_fact_reserva_sede;
DROP INDEX IF EXISTS dw.idx_fact_reserva_estado_reserva;

DROP INDEX IF EXISTS dw.idx_dim_sede_ciudad;
DROP INDEX IF EXISTS dw.idx_dim_empresa_actual;
DROP INDEX IF EXISTS dw.idx_dim_usuario_actual;
DROP INDEX IF EXISTS dw.idx_dim_plan_actual;
DROP INDEX IF EXISTS dw.idx_dim_sede_actual;

-- ============================================================================
-- 1. Indices en dw.fact_checkin (1 000 000 filas ordenadas por tiempo_key)
-- ============================================================================

-- BRIN en tiempo_key: muy compacto (~24 KB) para filtros de rango de fechas sobre filas ordenadas cronologicamente (Q1)
CREATE INDEX idx_fact_checkin_tiempo_brin
    ON dw.fact_checkin USING brin (tiempo_key);

-- Compuesto (tiempo_key, empresa_key): ranking de top empresas y check-ins por empresa dentro de un periodo (Q2)
CREATE INDEX idx_fact_checkin_tiempo_empresa
    ON dw.fact_checkin (tiempo_key, empresa_key);

-- Compuesto (tiempo_key, sede_key): pagos a partners y visitas por ciudad/sede en un periodo (Q3)
CREATE INDEX idx_fact_checkin_tiempo_sede
    ON dw.fact_checkin (tiempo_key, sede_key);

-- B-tree en FK usuario_key: historial y frecuencia de uso por usuario o tipo de usuario
CREATE INDEX idx_fact_checkin_usuario
    ON dw.fact_checkin (usuario_key);

-- B-tree en FK empresa_key: consultas filtradas por una empresa especifica en todo el historico
CREATE INDEX idx_fact_checkin_empresa
    ON dw.fact_checkin (empresa_key);

-- B-tree en FK contrato_key: analisis por modalidad de facturacion y rango de subsidio
CREATE INDEX idx_fact_checkin_contrato
    ON dw.fact_checkin (contrato_key);

-- B-tree en FK plan_key: visitas e importe a partners desglosados por plan
CREATE INDEX idx_fact_checkin_plan
    ON dw.fact_checkin (plan_key);

-- B-tree en FK sede_key: consultas filtradas por sede, ciudad, pais o partner especifico
CREATE INDEX idx_fact_checkin_sede
    ON dw.fact_checkin (sede_key);

-- B-tree en FK estado_checkin_key: analisis de rechazos y metodos de validacion (QR, CMS, recepcion)
CREATE INDEX idx_fact_checkin_estado_checkin
    ON dw.fact_checkin (estado_checkin_key);

-- ============================================================================
-- 2. Indices en dw.fact_cobro (600 000 filas)
-- ============================================================================

-- Compuesto (tiempo_key, plan_key): ingresos mensuales (usuario + subsidio) desglosados por plan (Q5)
CREATE INDEX idx_fact_cobro_tiempo_plan
    ON dw.fact_cobro (tiempo_key, plan_key);

-- B-tree en FK usuario_key: cobros y rechazos por tipo de usuario y cohorte de alta
CREATE INDEX idx_fact_cobro_usuario
    ON dw.fact_cobro (usuario_key);

-- B-tree en FK empresa_key: facturacion y subsidio total por empresa cliente
CREATE INDEX idx_fact_cobro_empresa
    ON dw.fact_cobro (empresa_key);

-- B-tree en FK contrato_key: ingresos por modalidad de facturacion (copago, subsidio, corporativo)
CREATE INDEX idx_fact_cobro_contrato
    ON dw.fact_cobro (contrato_key);

-- B-tree en FK plan_key: analisis historico de ingresos por plan
CREATE INDEX idx_fact_cobro_plan
    ON dw.fact_cobro (plan_key);

-- ============================================================================
-- 3. Indices en dw.fact_reserva (150 000 filas)
-- ============================================================================

-- Compuesto (actividad_key, tiempo_key): igualdad en actividad + rango de fechas para ocupacion y cancelaciones (Q4)
CREATE INDEX idx_fact_reserva_actividad_tiempo
    ON dw.fact_reserva (actividad_key, tiempo_key);

-- B-tree en FK tiempo_key: evolucion de reservas y cancelaciones por periodo
CREATE INDEX idx_fact_reserva_tiempo
    ON dw.fact_reserva (tiempo_key);

-- B-tree en FK usuario_key: reservas por tipo de usuario o cohorte
CREATE INDEX idx_fact_reserva_usuario
    ON dw.fact_reserva (usuario_key);

-- B-tree en FK empresa_key: adopcion de clases grupales por empresa
CREATE INDEX idx_fact_reserva_empresa
    ON dw.fact_reserva (empresa_key);

-- B-tree en FK sede_key: ocupacion de clases por sede, ciudad o partner
CREATE INDEX idx_fact_reserva_sede
    ON dw.fact_reserva (sede_key);

-- B-tree en FK estado_reserva_key: tasas de cancelacion y utilizacion por origen (app, API, CMS)
CREATE INDEX idx_fact_reserva_estado_reserva
    ON dw.fact_reserva (estado_reserva_key);

-- ============================================================================
-- 4. Indices de apoyo en dimensiones (filtros del dashboard y lookups SCD 2)
-- ============================================================================

-- Filtro frecuente por ciudad en el dashboard (Q3 y vistas de partners/sedes)
CREATE INDEX idx_dim_sede_ciudad
    ON dw.dim_sede (ciudad);

-- Indices parciales para acelerar lookups de version vigente en el ETL (SCD tipo 2)
CREATE INDEX idx_dim_empresa_actual
    ON dw.dim_empresa (empresa_id)
    WHERE es_actual;

CREATE INDEX idx_dim_usuario_actual
    ON dw.dim_usuario (usuario_id)
    WHERE es_actual;

CREATE INDEX idx_dim_plan_actual
    ON dw.dim_plan (plan_id)
    WHERE es_actual;

CREATE INDEX idx_dim_sede_actual
    ON dw.dim_sede (sede_id)
    WHERE es_actual;

-- Actualiza estadisticas del optimizador tras crear los indices
ANALYZE dw.dim_empresa;
ANALYZE dw.dim_usuario;
ANALYZE dw.dim_plan;
ANALYZE dw.dim_sede;
ANALYZE dw.fact_checkin;
ANALYZE dw.fact_cobro;
ANALYZE dw.fact_reserva;
