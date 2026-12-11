import { Router } from 'express';
import { pool } from '../db.js';

export const opciones = Router();

/** Valores de los filtros comunes (bi.vw_opciones_filtro: versión vigente de cada dimensión). */
opciones.get('/', async (_req, res) => {
    const { rows } = await pool.query(`
        SELECT filtro, valor, texto
        FROM bi.vw_opciones_filtro
        ORDER BY filtro, orden, texto
    `);
    const de = (filtro) => rows.filter((r) => r.filtro === filtro).map(({ valor, texto }) => ({ valor, texto }));
    res.set('Cache-Control', 'max-age=300');
    res.json({
        paises: de('pais'),
        tiposPartner: de('tipo_partner'),
        planes: de('plan'),
        modalidades: de('modalidad'),
        empresas: de('empresa'),
    });
});
