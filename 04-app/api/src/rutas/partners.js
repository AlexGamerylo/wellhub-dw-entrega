import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, FiltroInvalido, leerFiltros, Parametros } from '../filtros.js';

export const partners = Router();

/**
 * Jerarquía geográfica de dim_sede: país → ciudad → sede. El país es el filtro común (slice);
 * la ciudad es propia de esta pantalla. Según lo elegido se agrupa en el nivel de abajo.
 */
function nivelGeografico(f, query) {
    const ciudad = query.ciudad ? String(query.ciudad) : null;
    if (ciudad !== null && (ciudad.length > 100 || !f.pais)) {
        throw new FiltroInvalido('La ciudad necesita el país y no puede pasar de 100 caracteres.');
    }
    if (ciudad) return { nivel: 'sede', ciudad, select: 'sede_id::text AS id, nombre_sede AS nombre', group: 'sede_id, nombre_sede' };
    if (f.pais) return { nivel: 'ciudad', ciudad, select: 'ciudad AS id, ciudad AS nombre', group: 'ciudad' };
    return { nivel: 'pais', ciudad, select: 'pais_codigo AS id, pais AS nombre', group: 'pais_codigo, pais' };
}

/** Visitas, pagos y tarifa por grupo, con los filtros comunes y la ciudad si hay. */
function porGrupo(f, ciudad, grupo, limite) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const filtroCiudad = ciudad ? ` AND ciudad = ${p.agregar(ciudad)}` : '';
    const sql = `
        SELECT ${grupo.select},
               SUM(es_aprobado)                                            AS aprobados,
               SUM(importe_partner_usd)                                    AS pagos,
               ROUND(AVG(tarifa_aplicada_usd) FILTER (WHERE es_aprobado = 1), 2) AS tarifa_promedio,
               COUNT(DISTINCT sede_id)                                     AS sedes,
               COUNT(DISTINCT partner_id)                                  AS partners
        FROM bi.vw_checkin
        WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
          AND sede_key > 0
        ${condiciones(f, COLUMNAS.checkin, p)}${filtroCiudad}
        GROUP BY ${grupo.group}
        ORDER BY aprobados DESC
        ${limite ? `LIMIT ${Number(limite)}` : ''}
    `;
    return pool.query(sql, p.valores).then((r) => r.rows);
}

partners.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const geo = nivelGeografico(f, req.query);
    const [lugares, tipos, sedes, total] = await Promise.all([
        porGrupo(f, geo.ciudad, geo, geo.nivel === 'sede' ? 20 : null),
        porGrupo(f, geo.ciudad, { select: 'tipo_partner AS id, tipo_partner AS nombre', group: 'tipo_partner' }),
        porGrupo(f, geo.ciudad, {
            select: "sede_id::text AS id, nombre_sede || ' · ' || ciudad AS nombre, nombre_partner, tipo_partner",
            group: 'sede_id, nombre_sede, ciudad, nombre_partner, tipo_partner',
        }, 10),
        porGrupo(f, geo.ciudad, { select: "'total' AS id", group: '()' }),
    ]);
    res.json({ nivel: geo.nivel, ciudad: geo.ciudad, total: total[0] ?? null, lugares, tipos, sedes });
});
