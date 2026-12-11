import { Router } from 'express';
import { pool } from '../db.js';

export const salud = Router();

/** Comprueba que la API llega al DW y cuántas filas tiene cada hecho. */
salud.get('/', async (_req, res) => {
  const { rows } = await pool.query(`
    SELECT current_database() AS base,
           current_user       AS usuario,
           (SELECT count(*) FROM dw.fact_checkin) AS fact_checkin,
           (SELECT count(*) FROM dw.fact_cobro)   AS fact_cobro,
           (SELECT count(*) FROM dw.fact_reserva) AS fact_reserva
  `);
  res.json({ estado: 'ok', ...rows[0], hora: new Date().toISOString() });
});
