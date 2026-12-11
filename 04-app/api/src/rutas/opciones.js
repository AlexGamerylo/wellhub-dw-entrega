import { Router } from 'express';
import { pool } from '../db.js';

export const opciones = Router();

/** Los valores de los filtros comunes, sacados de las dimensiones (versión vigente). */
opciones.get('/', async (_req, res) => {
  const [paises, tipos] = await Promise.all([
    pool.query(`
      SELECT DISTINCT pais_codigo AS codigo, pais AS nombre
      FROM dw.dim_sede
      WHERE sede_key > 0 AND es_actual
      ORDER BY pais
    `),
    pool.query(`
      SELECT DISTINCT tipo_partner
      FROM dw.dim_sede
      WHERE sede_key > 0 AND es_actual
      ORDER BY tipo_partner
    `),
  ]);
  res.set('Cache-Control', 'max-age=300');
  res.json({ paises: paises.rows, tiposPartner: tipos.rows.map((r) => r.tipo_partner) });
});
