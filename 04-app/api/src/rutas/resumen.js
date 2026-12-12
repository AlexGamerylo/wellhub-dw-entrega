import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, leerFiltros, noAplicados, Parametros } from '../filtros.js';
import { checkinsMensuales, cobrosMensuales } from '../fuentes.js';

export const resumen = Router();

// El margen compara lo cobrado con lo pagado a los partners. Un cobro no tiene sede, así que
// los dos lados se filtran solo por plan y modalidad: así se compara lo mismo.
const SIN_SEDE = ['plan', 'modalidad', 'empresa'];

/** Cifras de un rango de fechas: visitas, usuarios, rechazo, pagos, ingresos y margen. */
async function cifras(f, desdeKey, hastaKey) {
    const p = new Parametros();
    const desde = p.agregar(desdeKey);
    const hasta = p.agregar(hastaKey);
    const sql = `
        SELECT
            COUNT(*)                                                   AS total_checkins,
            COALESCE(SUM(es_aprobado), 0)                              AS checkins_aprobados,
            COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1) AS usuarios_activos,
            COUNT(*) FILTER (WHERE estado = 'RECHAZADO')               AS rechazados,
            COALESCE(SUM(importe_partner_usd), 0)                      AS pagos_partners,
            (SELECT COALESCE(SUM(ingreso_total_usd), 0)
             FROM bi.vw_cobro
             WHERE tiempo_key BETWEEN ${desde} AND ${hasta} AND es_aprobado = 1
             ${condiciones(f, COLUMNAS.cobro, p)})                     AS ingresos,
            (SELECT COALESCE(SUM(importe_partner_usd), 0)
             FROM bi.vw_checkin
             WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
             ${condiciones(f, COLUMNAS.checkin, p, { solo: SIN_SEDE })}) AS pagos_para_margen
        FROM bi.vw_checkin
        WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
        ${condiciones(f, COLUMNAS.checkin, p)}
    `;
    const { rows } = await pool.query(sql, p.valores);
    const r = rows[0];
    return {
        total_checkins: r.total_checkins,
        checkins_aprobados: r.checkins_aprobados,
        usuarios_activos: r.usuarios_activos,
        tasa_rechazo: r.total_checkins > 0 ? r.rechazados / r.total_checkins : 0,
        ingresos: r.ingresos,
        pagos_partners: r.pagos_partners,
        margen: r.ingresos - r.pagos_para_margen,
    };
}

/** Serie por mes desde las vistas materializadas (unos miles de filas en vez del millón). */
async function meses(f) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    // Las vistas materializadas van por mes: '2025-12' a '2026-11' (y el año anterior)
    const mesDesde = p.agregar(f.desde.slice(0, 7));
    const mesHasta = p.agregar(f.hasta.slice(0, 7));
    const antDesde = p.agregar(`${Number(f.desde.slice(0, 4)) - 1}${f.desde.slice(4, 7)}`);
    const antHasta = p.agregar(`${Number(f.hasta.slice(0, 4)) - 1}${f.hasta.slice(4, 7)}`);
    const ci = checkinsMensuales(f);
    const co = cobrosMensuales(f);
    const sql = `
        WITH meses AS (
            SELECT DISTINCT anio_mes
            FROM dw.dim_tiempo
            WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
        ),
        actual AS (
            SELECT anio_mes, SUM(aprobados) AS checkins
            FROM ${ci.from}
            WHERE anio_mes BETWEEN ${mesDesde} AND ${mesHasta}
            ${condiciones(f, ci.columnas, p)}
            GROUP BY anio_mes
        ),
        anterior AS (
            SELECT (anio + 1)::text || '-' || LPAD(mes::text, 2, '0') AS anio_mes,
                   SUM(aprobados) AS checkins
            FROM ${ci.from}
            WHERE anio_mes BETWEEN ${antDesde} AND ${antHasta}
            ${condiciones(f, ci.columnas, p)}
            GROUP BY anio, mes
        ),
        pagos AS (
            SELECT anio_mes, SUM(pagos_partner_usd) AS pagos
            FROM ${ci.from}
            WHERE anio_mes BETWEEN ${mesDesde} AND ${mesHasta}
            ${condiciones(f, ci.columnas, p, { solo: SIN_SEDE })}
            GROUP BY anio_mes
        ),
        ingresos AS (
            SELECT anio_mes, SUM(ingreso_total_usd) AS ingresos
            FROM ${co.from}
            WHERE anio_mes BETWEEN ${mesDesde} AND ${mesHasta}
            ${condiciones(f, co.columnas, p)}
            GROUP BY anio_mes
        )
        SELECT m.anio_mes,
               COALESCE(a.checkins, 0) AS checkins,
               n.checkins              AS checkins_anterior,
               COALESCE(i.ingresos, 0) AS ingresos,
               COALESCE(g.pagos, 0)    AS pagos
        FROM meses m
        LEFT JOIN actual a   ON a.anio_mes = m.anio_mes
        LEFT JOIN anterior n ON n.anio_mes = m.anio_mes
        LEFT JOIN ingresos i ON i.anio_mes = m.anio_mes
        LEFT JOIN pagos g    ON g.anio_mes = m.anio_mes
        ORDER BY m.anio_mes
    `;
    const { rows } = await pool.query(sql, p.valores);
    return { filas: rows, agregada: ci.agregada && co.agregada };
}

resumen.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const [actual, anterior, serie] = await Promise.all([
        cifras(f, f.desdeKey, f.hastaKey),
        cifras(f, f.anteriorDesdeKey, f.anteriorHastaKey),
        meses(f),
    ]);
    res.json({
        actual,
        anterior: anterior.total_checkins > 0 ? anterior : null,
        meses: serie.filas,
        fuente: serie.agregada ? 'vistas materializadas' : 'detalle (bi.vw_checkin y bi.vw_cobro)',
        // Filtros activos que no se aplican a los ingresos ni al margen (un cobro no tiene sede)
        sinFiltroEnIngresos: noAplicados(f, COLUMNAS.cobro),
    });
});
