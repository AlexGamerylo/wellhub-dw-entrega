import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, leerFiltros, Parametros } from '../filtros.js';

export const validacion = Router();

// Estados de dim_estado_checkin (dimensión basura) por método de validación, y la relación entre
// la distancia a la sede y el rechazo. Aprobado incluye LIQUIDADO (ya pagado al partner).
// Aquí se cuenta por el estado, no por la medida es_aprobado: la pantalla desglosa estados y
// así las partes siempre suman el total.
const MEDIDAS = `
    COUNT(*)                                                    AS total,
    COUNT(*) FILTER (WHERE estado IN ('APROBADO', 'LIQUIDADO')) AS aprobados,
    COUNT(*) FILTER (WHERE estado = 'RECHAZADO')                AS rechazados,
    COUNT(*) FILTER (WHERE estado = 'ANULADO')                  AS anulados,
    COUNT(*) FILTER (WHERE estado = 'PENDIENTE')                AS pendientes,
    ROUND(AVG(distancia_sede_m))                                AS distancia_promedio,
    ROUND(AVG(minutos_confirmacion) FILTER (WHERE estado IN ('APROBADO', 'LIQUIDADO')), 1)
                                                                AS minutos_confirmacion,
    COUNT(*) FILTER (WHERE con_reserva = 'Sí')                  AS con_reserva
`;

function consulta(f, grupo) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const sql = `
        SELECT ${grupo.select}, ${MEDIDAS}
        FROM bi.vw_checkin
        WHERE tiempo_key BETWEEN ${desde} AND ${hasta}
        ${condiciones(f, COLUMNAS.checkin, p)}
        GROUP BY ${grupo.group}
        ORDER BY ${grupo.orden ?? 'total DESC'}
    `;
    return pool.query(sql, p.valores).then((r) => r.rows);
}

validacion.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const [total, metodos, distancias] = await Promise.all([
        consulta(f, { select: "'total' AS id", group: '()' }),
        consulta(f, { select: 'metodo_validacion AS id', group: 'metodo_validacion' }),
        consulta(f, {
            select: `CASE WHEN distancia_sede_m IS NULL THEN 'Sin dato'
                          WHEN distancia_sede_m < 50  THEN 'Menos de 50 m'
                          WHEN distancia_sede_m < 100 THEN '50 a 99 m'
                          WHEN distancia_sede_m < 200 THEN '100 a 199 m'
                          ELSE '200 m o más' END AS id`,
            group: '1',
            orden: 'MIN(COALESCE(distancia_sede_m, 999999))',
        }),
    ]);
    res.json({ total: total[0] ?? null, metodos, distancias });
});
