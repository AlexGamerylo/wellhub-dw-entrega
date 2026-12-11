import { useSearchParams } from 'react-router';

/** Los datos del negocio van del 1 de enero de 2024 al 30 de noviembre de 2026. */
export const ULTIMO_DIA = '2026-11-30';

export const PERIODOS = [
  { valor: 'u12', texto: 'Últimos 12 meses', desde: '2025-12-01', hasta: ULTIMO_DIA },
  { valor: '2026', texto: '2026 (ene–nov)', desde: '2026-01-01', hasta: ULTIMO_DIA },
  { valor: '2025', texto: '2025', desde: '2025-01-01', hasta: '2025-12-31' },
  { valor: '2024', texto: '2024', desde: '2024-01-01', hasta: '2024-12-31' },
] as const;

export type Filtros = {
  periodo: (typeof PERIODOS)[number];
  pais: string;
  tipoPartner: string;
};

/** Los filtros comunes viven en la dirección (`?periodo=2025&pais=EC`). */
export function useFiltros() {
  const [params, setParams] = useSearchParams();
  const periodo = PERIODOS.find((p) => p.valor === params.get('periodo')) ?? PERIODOS[0];
  const filtros: Filtros = {
    periodo,
    pais: params.get('pais') ?? '',
    tipoPartner: params.get('tipo_partner') ?? '',
  };

  function cambiar(nombre: 'periodo' | 'pais' | 'tipo_partner', valor: string) {
    const siguiente = new URLSearchParams(params);
    if (valor && !(nombre === 'periodo' && valor === 'u12')) siguiente.set(nombre, valor);
    else siguiente.delete(nombre);
    setParams(siguiente);
  }

  function limpiar() {
    setParams(new URLSearchParams());
  }

  /** Los filtros como parámetros de la API. */
  const consulta = new URLSearchParams({ desde: periodo.desde, hasta: periodo.hasta });
  if (filtros.pais) consulta.set('pais', filtros.pais);
  if (filtros.tipoPartner) consulta.set('tipo_partner', filtros.tipoPartner);

  const hayFiltrosDeSede = Boolean(filtros.pais || filtros.tipoPartner);
  return { filtros, cambiar, limpiar, consulta: consulta.toString(), hayFiltrosDeSede };
}
