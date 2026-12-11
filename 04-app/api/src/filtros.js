// Lee y valida los filtros comunes y arma las condiciones del WHERE.
// Los valores nunca se concatenan en el SQL: van como parámetros ($1, $2…). Lo único que se
// escribe en el texto son nombres de columna, y salen de las listas fijas de este archivo.

const FECHA = /^\d{4}-\d{2}-\d{2}$/;
const PAIS = /^[A-Z]{2}$/;
const CODIGO = /^[A-Z_]{2,20}$/;
const TIPOS_PARTNER = new Set(['GIMNASIO', 'ESTUDIO', 'APP', 'ENTRENADOR', 'OTRO']);
const MODALIDADES = new Set(['COPAGO', 'SUBSIDIO', 'PAGO_CORPORATIVO']);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export class FiltroInvalido extends Error {}

/** «2026-03-15» → 20260315, el formato de tiempo_key. */
export const aClave = (fecha) => Number(fecha.replaceAll('-', ''));

/** La misma fecha un año antes («2026-03-15» → «2025-03-15»). */
function anioAntes(fecha) {
    const [a, m, d] = fecha.split('-');
    const dia = m === '02' && d === '29' ? '28' : d; // el 29 de febrero pasa al 28
    return `${Number(a) - 1}-${m}-${dia}`;
}

function opcional(valor, valido, mensaje) {
    if (valor === undefined || valor === '') return null;
    const texto = String(valor);
    if (!valido(texto)) throw new FiltroInvalido(mensaje);
    return texto;
}

export function leerFiltros(query) {
    const desde = String(query.desde ?? '2025-12-01');
    const hasta = String(query.hasta ?? '2026-11-30');
    if (!FECHA.test(desde) || !FECHA.test(hasta) || desde > hasta) {
        throw new FiltroInvalido('Las fechas van como AAAA-MM-DD y desde no puede ser mayor que hasta.');
    }
    return {
        desde,
        hasta,
        desdeKey: aClave(desde),
        hastaKey: aClave(hasta),
        anteriorDesdeKey: aClave(anioAntes(desde)),
        anteriorHastaKey: aClave(anioAntes(hasta)),
        pais: opcional(query.pais, (v) => PAIS.test(v), 'El país va como código de dos letras (EC).'),
        tipoPartner: opcional(query.tipo_partner, (v) => TIPOS_PARTNER.has(v), 'Tipo de partner desconocido.'),
        plan: opcional(query.plan, (v) => CODIGO.test(v), 'Código de plan no válido.'),
        modalidad: opcional(query.modalidad, (v) => MODALIDADES.has(v), 'Modalidad de facturación desconocida.'),
        empresa: opcional(query.empresa, (v) => UUID.test(v), 'La empresa va con su identificador (UUID).'),
    };
}

/** Nombre de cada filtro para los avisos de la app. */
const NOMBRES = {
    pais: 'país',
    tipoPartner: 'tipo de partner',
    plan: 'plan',
    modalidad: 'modalidad de facturación',
    empresa: 'empresa',
};

/** Columnas de cada fuente para cada filtro. Lo que no está aquí no se puede filtrar en ella. */
const SEDE = { pais: 'pais_codigo', tipoPartner: 'tipo_partner' };
const SUSCRIPCION = { plan: 'plan_codigo', modalidad: 'modalidad_facturacion' };
export const COLUMNAS = {
    checkin: { ...SEDE, ...SUSCRIPCION, empresa: 'empresa_id' },
    cobro: { ...SUSCRIPCION, empresa: 'empresa_id' },
    reserva: { ...SEDE, empresa: 'empresa_id' },
    mvCheckin: { ...SEDE, ...SUSCRIPCION },
    mvCobro: { ...SUSCRIPCION },
    mvDiaHora: { ...SEDE },
};

/** Junta los parámetros de una consulta y devuelve su marcador ($1, $2…). */
export class Parametros {
    valores = [];
    agregar(valor) {
        this.valores.push(valor);
        return `$${this.valores.length}`;
    }
}

/**
 * Condiciones de los filtros activos que la fuente puede aplicar, listas para ir tras un WHERE
 * (`AND pais_codigo = $3 …`). `solo` limita a algunos filtros (p. ej. sin los de sede).
 */
export function condiciones(f, columnas, params, { alias = '', solo } = {}) {
    const prefijo = alias ? `${alias}.` : '';
    return Object.entries(columnas)
        .filter(([filtro]) => f[filtro] !== null && (!solo || solo.includes(filtro)))
        .map(([filtro, columna]) => ` AND ${prefijo}${columna} = ${params.agregar(f[filtro])}`)
        .join('');
}

/** Los filtros activos que una fuente no puede aplicar, con su nombre para la app. */
export function noAplicados(f, columnas, { solo } = {}) {
    return Object.keys(NOMBRES)
        .filter((filtro) => f[filtro] !== null && (!(filtro in columnas) || (solo && !solo.includes(filtro))))
        .map((filtro) => NOMBRES[filtro]);
}
