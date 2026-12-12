const numero = new Intl.NumberFormat('es-EC');
const dolares = new Intl.NumberFormat('es-EC', {
  style: 'currency',
  currency: 'USD',
  maximumFractionDigits: 0,
});
const porcentaje = new Intl.NumberFormat('es-EC', {
  style: 'percent',
  minimumFractionDigits: 1,
  maximumFractionDigits: 1,
});
const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const MESES_LARGOS = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

export const fmtNumero = (valor: number) => numero.format(valor);
export const fmtUsd = (valor: number) => dolares.format(valor);
/** Recibe una fracción (0,034) y escribe «3,4 %». */
export const fmtPorcentaje = (valor: number) => porcentaje.format(valor);
/** Dólares en miles o millones para los ejes: «$1,2 M», «$850 mil». */
export function fmtUsdCorto(valor: number): string {
  if (Math.abs(valor) >= 1_000_000) return `$${numero.format(Math.round(valor / 100_000) / 10)} M`;
  if (Math.abs(valor) >= 1_000) return `$${numero.format(Math.round(valor / 1_000))} mil`;
  return fmtUsd(valor);
}
/** «2026-03» → «mar 26». */
export function mesCorto(anioMes: string): string {
  const [anio, mes] = anioMes.split('-');
  return `${MESES[Number(mes) - 1]} ${anio?.slice(2)}`;
}
/** «2026-03» → «marzo de 2026». */
export function mesLargo(anioMes: string): string {
  const [anio, mes] = anioMes.split('-');
  return `${MESES_LARGOS[Number(mes) - 1]} de ${anio}`;
}
const dolaresConCentavos = new Intl.NumberFormat('es-EC', {
  style: 'currency',
  currency: 'USD',
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});
/** Dólares con centavos: «$0,62». */
export const fmtUsdCentavos = (valor: number) => dolaresConCentavos.format(valor);
const puntos = new Intl.NumberFormat('es-EC', { minimumFractionDigits: 1, maximumFractionDigits: 2 });
/** Diferencia entre dos tasas, en puntos porcentuales: 0,004 → «0,4 pts». */
export const fmtPuntos = (fraccion: number) => `${puntos.format(fraccion * 100)} pts`;
