import { useSearchParams } from 'react-router';

/** Los datos del negocio van del 1 de enero de 2024 al 30 de noviembre de 2026. */
export const ULTIMO_DIA = '2026-11-30';

export const PERIODOS = [
  { valor: 'u12', texto: 'Últimos 12 meses', desde: '2025-12-01', hasta: ULTIMO_DIA },
  { valor: '2026', texto: '2026 (ene–nov)', desde: '2026-01-01', hasta: ULTIMO_DIA },
  { valor: '2025', texto: '2025', desde: '2025-01-01', hasta: '2025-12-31' },
  { valor: '2024', texto: '2024', desde: '2024-01-01', hasta: '2024-12-31' },
  { valor: 'todo', texto: 'Todo (2024–2026)', desde: '2024-01-01', hasta: ULTIMO_DIA },
] as const;

/** Los filtros comunes: su nombre en la dirección y en la API. */
export const FILTROS = ['pais', 'tipo_partner', 'plan', 'modalidad', 'empresa'] as const;
export type NombreFiltro = 'periodo' | (typeof FILTROS)[number];

/** Los filtros comunes viven en la dirección (`?periodo=2025&pais=EC`). */
export function useFiltros() {
  const [params, setParams] = useSearchParams();
  const periodo = PERIODOS.find((p) => p.valor === params.get('periodo')) ?? PERIODOS[0];
  const valores = Object.fromEntries(FILTROS.map((f) => [f, params.get(f) ?? ''])) as Record<
    (typeof FILTROS)[number],
    string
  >;

  function cambiar(nombre: NombreFiltro, valor: string) {
    const siguiente = new URLSearchParams(params);
    if (valor && !(nombre === 'periodo' && valor === 'u12')) siguiente.set(nombre, valor);
    else siguiente.delete(nombre);
    setParams(siguiente);
  }

  /** Quita los filtros comunes y deja lo propio de la pantalla (p. ej. el nivel del drill-down). */
  function limpiar() {
    const siguiente = new URLSearchParams(params);
    for (const f of ['periodo', ...FILTROS]) siguiente.delete(f);
    setParams(siguiente);
  }

  /** Los filtros como parámetros de la API (`desde`, `hasta`, `pais`…). */
  const consulta = new URLSearchParams({ desde: periodo.desde, hasta: periodo.hasta });
  for (const f of FILTROS) if (valores[f]) consulta.set(f, valores[f]);

  const hayFiltros = periodo.valor !== 'u12' || FILTROS.some((f) => valores[f]);
  return {
    periodo,
    valores,
    cambiar,
    limpiar,
    hayFiltros,
    consulta: consulta.toString(),
    /** Solo los filtros que no son de fecha (para pantallas que eligen el tiempo por su cuenta). */
    consultaSinFecha: new URLSearchParams(
      FILTROS.filter((f) => valores[f]).map((f) => [f, valores[f]]),
    ).toString(),
  };
}

/** «No se filtra por país ni tipo de partner». */
export function avisoSinFiltro(filtros: readonly string[], motivo: string): string | undefined {
  if (filtros.length === 0) return undefined;
  const lista =
    filtros.length === 1 ? filtros[0] : `${filtros.slice(0, -1).join(', ')} ni ${filtros.at(-1)}`;
  return `No se filtra por ${lista}: ${motivo}`;
}
