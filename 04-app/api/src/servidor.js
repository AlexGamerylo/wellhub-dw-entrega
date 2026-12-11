import express from 'express';
import { FiltroInvalido } from './filtros.js';
import { opciones } from './rutas/opciones.js';
import { partners } from './rutas/partners.js';
import { planes } from './rutas/planes.js';
import { clases } from './rutas/clases.js';
import { empresas } from './rutas/empresas.js';
import { resumen } from './rutas/resumen.js';
import { salud } from './rutas/salud.js';
import { tendencias } from './rutas/tendencias.js';
import { validacion } from './rutas/validacion.js';

const app = express();
app.disable('x-powered-by');

app.use('/api/salud', salud);
app.use('/api/opciones', opciones);
app.use('/api/resumen', resumen);
app.use('/api/tendencias', tendencias);
app.use('/api/empresas', empresas);
app.use('/api/partners', partners);
app.use('/api/planes', planes);
app.use('/api/clases', clases);
app.use('/api/validacion', validacion);

app.use('/api', (_req, res) => res.status(404).json({ error: 'Ruta no encontrada' }));

// Errores: los de filtros son del cliente (400); el resto se registra y se responde sin detalles.
app.use((err, _req, res, _next) => {
    if (err instanceof FiltroInvalido) return res.status(400).json({ error: err.message });
    console.error(err);
    const sinConexion =
        ['ECONNREFUSED', '28P01', '3D000'].includes(err.code) || /password/i.test(err.message ?? '');
    res.status(sinConexion ? 503 : 500).json({
        error: sinConexion
            ? 'La API no se pudo conectar al Data Warehouse. Revisa 04-app/.env y que PostgreSQL esté encendido.'
            : 'Error al consultar el Data Warehouse.',
    });
});

const puerto = Number(process.env.API_PORT ?? 3001);
app.listen(puerto, () => console.log(`API en http://localhost:${puerto}/api/salud`));
