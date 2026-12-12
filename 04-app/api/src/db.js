import path from 'node:path';
import { fileURLToPath } from 'node:url';
import dotenv from 'dotenv';
import pg from 'pg';

// Las claves vienen de 04-app/.env (no se sube al repositorio).
const aqui = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(aqui, '../../.env'), quiet: true });

// NUMERIC y BIGINT llegan como texto en pg; los montos del DW caben en un número de JS.
pg.types.setTypeParser(pg.types.builtins.NUMERIC, Number);
pg.types.setTypeParser(pg.types.builtins.INT8, Number);

// La app se conecta con app_dashboard: solo lectura sobre los esquemas dw y bi.
export const pool = new pg.Pool({
  host: process.env.DB_HOST ?? 'localhost',
  port: Number(process.env.DB_PORT ?? 5432),
  database: process.env.DB_NAME ?? 'wellhub_dw',
  user: process.env.DB_USER ?? 'app_dashboard',
  password: process.env.DB_PASSWORD,
  max: 10,
  statement_timeout: 15000,
});
