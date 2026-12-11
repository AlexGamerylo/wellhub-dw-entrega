import { useId } from 'react';
import { useConsulta } from '../api.ts';
import { PERIODOS, useFiltros } from '../filtros.ts';
import { Button } from '../ui/button.tsx';

type Opciones = {
  paises: { codigo: string; nombre: string }[];
  tiposPartner: string[];
};

const TIPOS: Record<string, string> = {
  GIMNASIO: 'Gimnasio',
  ESTUDIO: 'Estudio',
  APP: 'App',
  ENTRENADOR: 'Entrenador',
  OTRO: 'Otro',
};

/** Filtros comunes de todas las pantallas (slice y dice). */
export function BarraFiltros() {
  const { filtros, cambiar, limpiar } = useFiltros();
  const opciones = useConsulta<Opciones>('/api/opciones');
  const datos = opciones.tipo === 'listo' ? opciones.datos : { paises: [], tiposPartner: [] };
  const hayFiltros = filtros.periodo.valor !== 'u12' || filtros.pais || filtros.tipoPartner;

  return (
    <div className="sticky top-0 z-(--capa-pegajoso) border-b border-borde bg-fondo/95 backdrop-blur">
      <form
        aria-label="Filtros"
        onSubmit={(e) => e.preventDefault()}
        className="mx-auto flex max-w-(--ancho-contenido) flex-wrap items-end gap-x-4 gap-y-3 px-4 py-3 sm:px-6"
      >
        <Lista
          etiqueta="Período"
          valor={filtros.periodo.valor}
          onChange={(v) => cambiar('periodo', v)}
          opciones={PERIODOS.map((p) => ({ valor: p.valor, texto: p.texto }))}
        />
        <Lista
          etiqueta="País de la sede"
          valor={filtros.pais}
          onChange={(v) => cambiar('pais', v)}
          opciones={[
            { valor: '', texto: 'Todos' },
            ...datos.paises.map((p) => ({ valor: p.codigo, texto: p.nombre })),
          ]}
        />
        <Lista
          etiqueta="Tipo de partner"
          valor={filtros.tipoPartner}
          onChange={(v) => cambiar('tipo_partner', v)}
          opciones={[
            { valor: '', texto: 'Todos' },
            ...datos.tiposPartner.map((t) => ({ valor: t, texto: TIPOS[t] ?? t })),
          ]}
        />
        {hayFiltros ? (
          <Button variant="texto" size="s" onClick={limpiar}>
            Quitar filtros
          </Button>
        ) : null}
      </form>
    </div>
  );
}

function Lista({
  etiqueta,
  valor,
  onChange,
  opciones,
}: {
  etiqueta: string;
  valor: string;
  onChange: (valor: string) => void;
  opciones: { valor: string; texto: string }[];
}) {
  const id = useId();
  return (
    <div className="grid gap-1">
      <label htmlFor={id} className="text-xs font-medium text-secundario">
        {etiqueta}
      </label>
      <select
        id={id}
        value={valor}
        onChange={(e) => onChange(e.target.value)}
        className="min-h-(--alto-control-s) min-w-40 cursor-pointer rounded-control border border-borde-campo bg-superficie px-3 text-sm text-texto hover:bg-superficie-encima focus-visible:border-borde-activo focus-visible:shadow-foco-campo focus-visible:outline-none"
      >
        {opciones.map((o) => (
          <option key={o.valor} value={o.valor}>
            {o.texto}
          </option>
        ))}
      </select>
    </div>
  );
}
