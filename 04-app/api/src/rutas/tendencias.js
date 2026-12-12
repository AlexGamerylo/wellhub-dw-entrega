import { Router } from 'express';
import { pool } from '../db.js';
import { condiciones, FiltroInvalido, leerFiltros, noAplicados, Parametros } from '../filtros.js';
import { checkinsDiaHora, checkinsMensuales, cobrosMensuales } from '../fuentes.js';

export const tendencias = Router();

const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
    'septiembre', 'octubre', 'noviembre', 'diciembre'];

/** Nivel del drill-down: todos los años → un año por trimestre → un trimestre por mes. */
function leerNivel(query) {
    const anio = query.anio ? Number(query.anio) : null;
    const trimestre = query.trimestre ? Number(query.trimestre) : null;
    if (anio !== null && !(Number.isInteger(anio) && anio >= 2000 && anio <= 2100)) {
        throw new FiltroInvalido('Año no válido.');
    }
    if (trimestre !== null && !(anio !== null && [1, 2, 3, 4].includes(trimestre))) {
        throw new FiltroInvalido('El trimestre va del 1 al 4 y necesita el año.');
    }
    return { anio, trimestre, nivel: trimestre ? 'mes' : anio ? 'trimestre' : 'anio' };
}

/** Check-ins e ingresos de cada mes con datos (a lo sumo 36 filas por fuente). */
async function porMes(f) {
    const ci = checkinsMensuales(f);
    const co = cobrosMensuales(f);
    const p = new Parametros();
    const sql = `
        WITH c AS (
            SELECT anio, trimestre, mes,
                   SUM(checkins) AS checkins, SUM(aprobados) AS aprobados, SUM(rechazados) AS rechazados
            FROM ${ci.from}
            WHERE TRUE ${condiciones(f, ci.columnas, p)}
            GROUP BY anio, trimestre, mes
        ),
        i AS (
            SELECT anio, mes, SUM(ingreso_total_usd) AS ingresos
            FROM ${co.from}
            WHERE TRUE ${condiciones(f, co.columnas, p)}
            GROUP BY anio, mes
        )
        SELECT c.anio, c.trimestre, c.mes, c.checkins, c.aprobados, c.rechazados,
               COALESCE(i.ingresos, 0) AS ingresos
        FROM c
        LEFT JOIN i ON i.anio = c.anio AND i.mes = c.mes
        ORDER BY c.anio, c.mes
    `;
    const { rows } = await pool.query(sql, p.valores);
    return { filas: rows, agregada: ci.agregada && co.agregada, sinFiltroEnIngresos: noAplicados(f, co.columnas) };
}

/** Agrupa los meses en los cubos del nivel y les suma el mismo período del año anterior. */
function cubos(meses, { nivel, anio, trimestre }) {
    const clave = (m) => `${m.anio}-${m.mes}`;
    const porClave = new Map(meses.map((m) => [clave(m), m]));
    const dentro = meses.filter(
        (m) => (anio === null || m.anio === anio) && (trimestre === null || m.trimestre === trimestre),
    );
    const grupos = new Map();
    for (const m of dentro) {
        const id = nivel === 'anio' ? `${m.anio}` : nivel === 'trimestre' ? `${m.trimestre}` : `${m.mes}`;
        if (!grupos.has(id)) grupos.set(id, []);
        grupos.get(id).push(m);
    }
    const suma = (lista, campo) => lista.reduce((s, m) => s + Number(m[campo]), 0);
    return [...grupos.entries()].map(([id, lista]) => {
        // El año anterior, con los mismos meses (2026 va de enero a noviembre: se compara igual)
        const previos = lista.map((m) => porClave.get(`${m.anio - 1}-${m.mes}`));
        const hayPrevio = previos.every(Boolean);
        const m0 = lista[0];
        const nombre =
            nivel === 'anio'
                ? lista.length < 12 ? `${id} (${MESES[lista[0].mes - 1].slice(0, 3)}–${MESES[lista.at(-1).mes - 1].slice(0, 3)})` : id
                : nivel === 'trimestre' ? `T${id} ${m0.anio}` : `${MESES[m0.mes - 1]} ${m0.anio}`;
        return {
            id,
            nombre,
            meses: lista.map((m) => `${m.anio}-${String(m.mes).padStart(2, '0')}`),
            checkins: suma(lista, 'checkins'),
            aprobados: suma(lista, 'aprobados'),
            rechazados: suma(lista, 'rechazados'),
            ingresos: suma(lista, 'ingresos'),
            aprobados_anterior: hayPrevio ? suma(previos, 'aprobados') : null,
            ingresos_anterior: hayPrevio ? suma(previos, 'ingresos') : null,
        };
    });
}

/** Aprobados por día de la semana (1 = lunes) y hora en los meses del nivel. */
async function diaHora(f, meses) {
    const fuente = checkinsDiaHora(f);
    const p = new Parametros();
    const lista = p.agregar(meses);
    const { rows } = await pool.query(
        `SELECT dia_semana, hora, SUM(aprobados) AS aprobados
         FROM ${fuente.from}
         WHERE anio_mes = ANY(${lista}::text[]) ${condiciones(f, fuente.columnas, p)}
         GROUP BY dia_semana, hora
         ORDER BY dia_semana, hora`,
        p.valores,
    );
    return { celdas: rows, agregada: fuente.agregada };
}

tendencias.get('/', async (req, res) => {
    const f = leerFiltros(req.query);
    const nivel = leerNivel(req.query);
    const { filas, agregada, sinFiltroEnIngresos } = await porMes(f);
    const lista = cubos(filas, nivel);
    const mapa = await diaHora(f, lista.flatMap((c) => c.meses));
    res.json({
        nivel: nivel.nivel,
        anio: nivel.anio,
        trimestre: nivel.trimestre,
        cubos: lista,
        diaHora: mapa.celdas,
        sinFiltroEnIngresos,
        fuente: agregada && mapa.agregada ? 'vistas materializadas' : 'detalle (bi.vw_checkin)',
    });
});
