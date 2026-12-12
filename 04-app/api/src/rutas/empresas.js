import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, leerFiltros, noAplicados, Parametros } from '../filtros.js';

export const empresas = Router();

/** Visitas aprobadas, usuarios activos y visitas por usuario, agrupadas por `grupo`. */
function usoPor(f, grupo, { limite } = {}) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const sql = `
        SELECT ${grupo.select},
               SUM(es_aprobado)                                           AS aprobados,
               COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1) AS usuarios_activos,
               ROUND(SUM(es_aprobado)::numeric
                     / NULLIF(COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1), 0), 2)
                                                                          AS visitas_por_usuario
        FROM bi.vw_checkin
        WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
          AND empresa_key > 0
        ${condiciones(f, COLUMNAS.checkin, p)}
        GROUP BY ${grupo.group}
        ORDER BY ${grupo.orden ?? 'aprobados DESC'}
        ${limite ? `LIMIT ${Number(limite)}` : ''}
    `;
    return pool.query(sql, p.valores).then((r) => r.rows);
}

/** Ingresos por empresa: lo que pagan los usuarios y lo que pone la empresa. */
function ingresosPorEmpresa(f) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const sql = `
        SELECT empresa_id, nombre_comercial,
               SUM(importe_usuario_usd)  AS importe_usuario,
               SUM(subsidio_empresa_usd) AS subsidio_empresa,
               SUM(ingreso_total_usd)    AS ingresos,
               COUNT(DISTINCT usuario_key) AS usuarios_con_cobro
        FROM bi.vw_cobro
        WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
          AND es_aprobado = 1 AND empresa_key > 0
        ${condiciones(f, COLUMNAS.cobro, p)}
        GROUP BY empresa_id, nombre_comercial
        ORDER BY ingresos DESC
        LIMIT 15
    `;
    return pool.query(sql, p.valores).then((r) => r.rows);
}

empresas.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const [top, modalidad, subsidio, ingresos, total] = await Promise.all([
        usoPor(f, { select: 'empresa_id, nombre_comercial', group: 'empresa_id, nombre_comercial' }, { limite: 10 }),
        usoPor(f, { select: 'modalidad_facturacion AS grupo', group: 'modalidad_facturacion' }),
        usoPor(f, {
            select: 'rango_subsidio AS grupo',
            group: 'rango_subsidio',
            orden: "MIN(porcentaje_subsidio)",
        }),
        ingresosPorEmpresa(f),
        usoPor(f, { select: 'COUNT(DISTINCT empresa_key) AS empresas_activas', group: '()' }),
    ]);
    res.json({
        resumen: total[0] ?? null,
        top,
        porModalidad: modalidad,
        porSubsidio: subsidio,
        ingresos,
        sinFiltroEnIngresos: noAplicados(f, COLUMNAS.cobro),
    });
});
