import { Router } from 'express';
import { pool } from '../db.js';
import { COLUMNAS, condiciones, leerFiltros, noAplicados, Parametros } from '../filtros.js';

export const clases = Router();

// Medidas de fact_reserva, contadas por estado para que las partes sumen el total.
// Asistencia: reservas usadas sobre las firmes (confirmadas o usadas).
// Ocupación: por cada clase, reservas firmes sobre su capacidad; luego el promedio de las clases.
const MEDIDAS = `
    COUNT(*)                                                         AS reservas,
    COUNT(*) FILTER (WHERE estado = 'CANCELADA')                     AS canceladas,
    COUNT(*) FILTER (WHERE estado = 'UTILIZADA')                     AS utilizadas,
    COUNT(*) FILTER (WHERE estado IN ('CONFIRMADA', 'UTILIZADA'))    AS firmes,
    COUNT(*) FILTER (WHERE estado = 'LISTA_ESPERA')                  AS lista_espera,
    ROUND(AVG(horas_anticipacion), 1)                                AS horas_anticipacion
`;

function consulta(f, grupo, { limite, conOcupacion = true } = {}) {
    const p = new Parametros();
    const desde = p.agregar(f.desdeKey);
    const hasta = p.agregar(f.hastaKey);
    const where = `tiempo_key BETWEEN ${desde} AND ${hasta} AND actividad_key > 0 ${condiciones(f, COLUMNAS.reserva, p)}`;
    const sql = `
        WITH base AS (
            SELECT ${grupo.select}, ${MEDIDAS}
            FROM bi.vw_reserva
            WHERE ${where}
            GROUP BY ${grupo.group}
        )${conOcupacion ? `,
        ocupacion AS (
            SELECT ${grupo.id}, ROUND(AVG(firmes::numeric / NULLIF(capacidad, 0)), 4) AS ocupacion
            FROM (
                SELECT ${grupo.select}, actividad_id,
                       COUNT(*) FILTER (WHERE estado IN ('CONFIRMADA', 'UTILIZADA')) AS firmes,
                       MAX(capacidad_clase) AS capacidad
                FROM bi.vw_reserva
                WHERE ${where}
                GROUP BY ${grupo.group}, actividad_id
            ) por_clase
            GROUP BY ${grupo.id}
        )` : ''}
        SELECT base.*${conOcupacion ? ', o.ocupacion' : ''}
        FROM base
        ${conOcupacion ? `LEFT JOIN ocupacion o USING (${grupo.id})` : ''}
        ORDER BY reservas DESC
        ${limite ? `LIMIT ${Number(limite)}` : ''}
    `;
    return pool.query(sql, p.valores).then((r) => r.rows);
}

clases.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const [total, categorias, actividades, estados] = await Promise.all([
        consulta(f, { select: "'total' AS id", group: '1', id: 'id' }),
        consulta(f, { select: 'categoria AS id', group: 'categoria', id: 'id' }),
        consulta(f, { select: 'nombre_actividad AS id, categoria', group: 'nombre_actividad, categoria', id: 'id' }, { limite: 20 }),
        consulta(f, { select: 'estado AS id', group: 'estado', id: 'id' }, { conOcupacion: false }),
    ]);
    res.json({ total: total[0] ?? null, categorias, actividades, estados, sinFiltro: noAplicados(f, COLUMNAS.reserva) });
});
