import { Router } from 'express';
import { pool } from '../db.js';
import { leerFiltros } from '../filtros.js';

export const resumen = Router();

// Cifras del período. Los filtros de sede ($3 país, $4 tipo de partner) solo se aplican a
// fact_checkin: fact_cobro no tiene sede. Por eso el margen usa los pagos de todas las sedes.
const SQL_CIFRAS = `
    WITH visitas AS (
        SELECT f.usuario_key, f.es_aprobado, f.importe_partner_usd, e.estado
        FROM dw.fact_checkin f
        JOIN dw.dim_sede s           ON s.sede_key = f.sede_key
        JOIN dw.dim_estado_checkin e ON e.estado_checkin_key = f.estado_checkin_key
        WHERE f.tiempo_key BETWEEN $1 AND $2
          AND ($3::text IS NULL OR s.pais_codigo = $3::text)
          AND ($4::text IS NULL OR s.tipo_partner = $4::text)
    )
    SELECT
        COUNT(*)                                                AS total_checkins,
        COALESCE(SUM(es_aprobado), 0)                           AS checkins_aprobados,
        COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1) AS usuarios_activos,
        COUNT(*) FILTER (WHERE estado = 'RECHAZADO')            AS rechazados,
        COALESCE(SUM(importe_partner_usd), 0)                   AS pagos_partners,
        (SELECT COALESCE(SUM(ingreso_total_usd), 0)
         FROM dw.fact_cobro
         WHERE tiempo_key BETWEEN $1 AND $2 AND es_aprobado = 1) AS ingresos,
        (SELECT COALESCE(SUM(importe_partner_usd), 0)
         FROM dw.fact_checkin
         WHERE tiempo_key BETWEEN $1 AND $2)                    AS pagos_todas_las_sedes
    FROM visitas
`;

// Serie mensual: check-ins del período, los del año anterior alineados al mismo mes,
// ingresos y pagos a partners (estos dos sin filtros de sede).
const SQL_MESES = `
    WITH meses AS (
        SELECT DISTINCT anio_mes
        FROM dw.dim_tiempo
        WHERE tiempo_key BETWEEN $1 AND $2
    ),
    actual AS (
        SELECT t.anio_mes, SUM(f.es_aprobado) AS checkins
        FROM dw.fact_checkin f
        JOIN dw.dim_tiempo t ON t.tiempo_key = f.tiempo_key
        JOIN dw.dim_sede s   ON s.sede_key = f.sede_key
        WHERE f.tiempo_key BETWEEN $1 AND $2
          AND ($3::text IS NULL OR s.pais_codigo = $3::text)
          AND ($4::text IS NULL OR s.tipo_partner = $4::text)
        GROUP BY t.anio_mes
    ),
    anterior AS (
        SELECT (t.anio + 1)::text || '-' || LPAD(t.mes::text, 2, '0') AS anio_mes,
               SUM(f.es_aprobado) AS checkins
        FROM dw.fact_checkin f
        JOIN dw.dim_tiempo t ON t.tiempo_key = f.tiempo_key
        JOIN dw.dim_sede s   ON s.sede_key = f.sede_key
        WHERE f.tiempo_key BETWEEN $5 AND $6
          AND ($3::text IS NULL OR s.pais_codigo = $3::text)
          AND ($4::text IS NULL OR s.tipo_partner = $4::text)
        GROUP BY t.anio, t.mes
    ),
    ingresos AS (
        SELECT t.anio_mes, SUM(c.ingreso_total_usd) AS ingresos
        FROM dw.fact_cobro c
        JOIN dw.dim_tiempo t ON t.tiempo_key = c.tiempo_key
        WHERE c.tiempo_key BETWEEN $1 AND $2 AND c.es_aprobado = 1
        GROUP BY t.anio_mes
    ),
    pagos AS (
        SELECT t.anio_mes, SUM(f.importe_partner_usd) AS pagos
        FROM dw.fact_checkin f
        JOIN dw.dim_tiempo t ON t.tiempo_key = f.tiempo_key
        WHERE f.tiempo_key BETWEEN $1 AND $2
        GROUP BY t.anio_mes
    )
    SELECT m.anio_mes,
           COALESCE(a.checkins, 0)  AS checkins,
           p.checkins               AS checkins_anterior,
           COALESCE(i.ingresos, 0)  AS ingresos,
           COALESCE(g.pagos, 0)     AS pagos
    FROM meses m
    LEFT JOIN actual a   ON a.anio_mes = m.anio_mes
    LEFT JOIN anterior p ON p.anio_mes = m.anio_mes
    LEFT JOIN ingresos i ON i.anio_mes = m.anio_mes
    LEFT JOIN pagos g    ON g.anio_mes = m.anio_mes
    ORDER BY m.anio_mes
`;

function aCifras(fila) {
    return {
        checkins_aprobados: fila.checkins_aprobados,
        usuarios_activos: fila.usuarios_activos,
        tasa_rechazo: fila.total_checkins > 0 ? fila.rechazados / fila.total_checkins : 0,
        ingresos: fila.ingresos,
        pagos_partners: fila.pagos_partners,
        margen: fila.ingresos - fila.pagos_todas_las_sedes,
    };
}

resumen.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const [actual, anterior, meses] = await Promise.all([
        pool.query(SQL_CIFRAS, [f.desdeKey, f.hastaKey, f.pais, f.tipoPartner]),
        pool.query(SQL_CIFRAS, [f.anteriorDesdeKey, f.anteriorHastaKey, f.pais, f.tipoPartner]),
        pool.query(SQL_MESES, [
            f.desdeKey, f.hastaKey, f.pais, f.tipoPartner, f.anteriorDesdeKey, f.anteriorHastaKey,
        ]),
    ]);
    const filaAnterior = anterior.rows[0];
    res.json({
        actual: aCifras(actual.rows[0]),
        anterior: filaAnterior.total_checkins > 0 ? aCifras(filaAnterior) : null,
        meses: meses.rows,
    });
});
