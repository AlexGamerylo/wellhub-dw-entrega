import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, leerFiltros, noAplicados, Parametros } from '../filtros.js';

export const planes = Router();

// Por plan: lo que se cobra (fact_cobro) y lo que se usa y se paga a los partners (fact_checkin).
// Los dos hechos comparten dim_plan, así que se cruzan por el código del plan.
planes.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const sql = `
        WITH cobros AS (
            SELECT plan_codigo,
                   COUNT(DISTINCT usuario_key) AS usuarios_con_cobro,
                   SUM(ingreso_total_usd)      AS ingresos,
                   COUNT(*)                    AS cobros
            FROM bi.vw_cobro
            WHERE tiempo_key BETWEEN ${desde} AND ${hasta} AND es_aprobado = 1 AND plan_key > 0
            ${condiciones(f, COLUMNAS.cobro, p)}
            GROUP BY plan_codigo
        ),
        uso AS (
            SELECT plan_codigo,
                   SUM(es_aprobado)                                           AS aprobados,
                   COUNT(DISTINCT usuario_key) FILTER (WHERE es_aprobado = 1) AS usuarios_activos,
                   SUM(importe_partner_usd)                                   AS pagos
            FROM bi.vw_checkin
            WHERE tiempo_key BETWEEN ${desde} AND ${hasta} AND plan_key > 0
            ${condiciones(f, COLUMNAS.checkin, p)}
            GROUP BY plan_codigo
        )
        SELECT pl.codigo, pl.nombre, pl.nivel, pl.precio_base,
               COALESCE(c.usuarios_con_cobro, 0) AS usuarios_con_cobro,
               COALESCE(c.ingresos, 0)           AS ingresos,
               COALESCE(c.cobros, 0)             AS cobros,
               COALESCE(u.aprobados, 0)          AS aprobados,
               COALESCE(u.usuarios_activos, 0)   AS usuarios_activos,
               COALESCE(u.pagos, 0)              AS pagos
        FROM dw.dim_plan pl
        LEFT JOIN cobros c ON c.plan_codigo = pl.codigo
        LEFT JOIN uso u    ON u.plan_codigo = pl.codigo
        WHERE pl.plan_key > 0 AND pl.es_actual
          AND (c.plan_codigo IS NOT NULL OR u.plan_codigo IS NOT NULL)
        ORDER BY pl.nivel
    `;
    const { rows } = await pool.query(sql, p.valores);
    res.json({
        planes: rows.map((r) => ({
            ...r,
            visitas_por_usuario: r.usuarios_activos > 0 ? r.aprobados / r.usuarios_activos : 0,
            costo_por_visita: r.aprobados > 0 ? r.pagos / r.aprobados : 0,
            ingreso_por_visita: r.aprobados > 0 ? r.ingresos / r.aprobados : 0,
        })),
        sinFiltroEnIngresos: noAplicados(f, COLUMNAS.cobro),
    });
});
