// Lee y valida los filtros comunes. Nunca se concatenan en el SQL: van como parámetros ($1, $2…).

const FECHA = /^\d{4}-\d{2}-\d{2}$/;
const PAIS = /^[A-Z]{2}$/;
const TIPOS_PARTNER = new Set(['GIMNASIO', 'ESTUDIO', 'APP', 'ENTRENADOR', 'OTRO']);

export class FiltroInvalido extends Error {}

/** «2026-03-15» → 20260315, el formato de tiempo_key. */
const aClave = (fecha) => Number(fecha.replaceAll('-', ''));

/** La misma fecha un año antes («2026-03-15» → «2025-03-15»). */
function anioAntes(fecha) {
  const [a, m, d] = fecha.split('-');
  // El 29 de febrero pasa al 28.
  const dia = m === '02' && d === '29' ? '28' : d;
  return `${Number(a) - 1}-${m}-${dia}`;
}

export function leerFiltros(query) {
  const desde = String(query.desde ?? '2025-12-01');
  const hasta = String(query.hasta ?? '2026-11-30');
  if (!FECHA.test(desde) || !FECHA.test(hasta) || desde > hasta) {
    throw new FiltroInvalido('Las fechas deben ir como AAAA-MM-DD y desde no puede ser mayor que hasta.');
  }
  const pais = query.pais ? String(query.pais) : null;
  if (pais && !PAIS.test(pais)) throw new FiltroInvalido('El país va como código de dos letras (EC).');
  const tipoPartner = query.tipo_partner ? String(query.tipo_partner) : null;
  if (tipoPartner && !TIPOS_PARTNER.has(tipoPartner)) throw new FiltroInvalido('Tipo de partner desconocido.');

  return {
    desdeKey: aClave(desde),
    hastaKey: aClave(hasta),
    anteriorDesdeKey: aClave(anioAntes(desde)),
    anteriorHastaKey: aClave(anioAntes(hasta)),
    pais,
    tipoPartner,
  };
}
