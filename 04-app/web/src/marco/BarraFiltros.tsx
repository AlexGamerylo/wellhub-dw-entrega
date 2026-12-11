import { useId } from 'react';
import { useLocation } from 'react-router';
import { useConsulta } from '../api.ts';
import { PERIODOS, useFiltros, type NombreFiltro } from '../filtros.ts';
import { Button } from '../ui/button.tsx';

type Opcion = { valor: string; texto: string };
type Opciones = {
  paises: Opcion[];
  tiposPartner: Opcion[];
  planes: Opcion[];
  modalidades: Opcion[];
  empresas: Opcion[];
};

/** Pantallas que eligen el tiempo con su propio drill-down: ahí el período no aplica. */
const TIEMPO_PROPIO: Record<string, string> = {
  '/tendencias': 'Aquí el tiempo se elige en el gráfico, de año a trimestre a mes.',
};

/** Filtros comunes de todas las pantallas (slice con uno, dice con varios a la vez). */
export function BarraFiltros() {
  const { periodo, valores, cambiar, limpiar, hayFiltros } = useFiltros();
  const { pathname } = useLocation();
  const opciones = useConsulta<Opciones>('/api/opciones');
  // Cada lista por separado: una respuesta guardada en caché de una versión anterior de la API
  // puede no traer alguna, y la barra debe seguir funcionando.
  const recibidas: Partial<Opciones> = opciones.tipo === 'listo' ? opciones.datos : {};
  const datos: Opciones = {
    paises: recibidas.paises ?? [],
    tiposPartner: recibidas.tiposPartner ?? [],
    planes: recibidas.planes ?? [],
    modalidades: recibidas.modalidades ?? [],
    empresas: recibidas.empresas ?? [],
  };
  const motivoPeriodo = TIEMPO_PROPIO[pathname];
  const todos = (lista: Opcion[]) => [{ valor: '', texto: 'Todos' }, ...lista];

  return (
    <div className="top-0 z-(--capa-pegajoso) border-b sm:sticky border-borde bg-fondo/95 backdrop-blur">
      <form
        aria-label="Filtros"
        onSubmit={(e) => e.preventDefault()}
        className="mx-auto flex max-w-(--ancho-contenido) flex-wrap items-end gap-x-4 gap-y-3 px-4 py-3 sm:px-6"
      >
        <Lista
          nombre="periodo"
          etiqueta="Período"
          valor={periodo.valor}
          onChange={cambiar}
          opciones={PERIODOS.map((p) => ({ valor: p.valor, texto: p.texto }))}
          motivoDeshabilitado={motivoPeriodo}
        />
        <Lista nombre="pais" etiqueta="País de la sede" valor={valores.pais} onChange={cambiar} opciones={todos(datos.paises)} />
        <Lista
          nombre="tipo_partner"
          etiqueta="Tipo de partner"
          valor={valores.tipo_partner}
          onChange={cambiar}
          opciones={todos(datos.tiposPartner)}
        />
        <Lista nombre="plan" etiqueta="Plan" valor={valores.plan} onChange={cambiar} opciones={todos(datos.planes)} />
        <Lista
          nombre="modalidad"
          etiqueta="Modalidad de facturación"
          valor={valores.modalidad}
          onChange={cambiar}
          opciones={todos(datos.modalidades)}
        />
        <Lista
          nombre="empresa"
          etiqueta="Empresa"
          valor={valores.empresa}
          onChange={cambiar}
          opciones={[{ valor: '', texto: 'Todas' }, ...datos.empresas]}
        />
        {hayFiltros ? (
          <Button variant="texto" size="s" onClick={limpiar}>
            Quitar filtros
          </Button>
        ) : null}
      </form>
      {motivoPeriodo ? (
        <p className="mx-auto max-w-(--ancho-contenido) px-4 pb-2 text-xs text-secundario sm:px-6">
          {motivoPeriodo}
        </p>
      ) : null}
    </div>
  );
}

function Lista({
  nombre,
  etiqueta,
  valor,
  onChange,
  opciones,
  motivoDeshabilitado,
}: {
  nombre: NombreFiltro;
  etiqueta: string;
  valor: string;
  onChange: (nombre: NombreFiltro, valor: string) => void;
  opciones: Opcion[];
  /** Deshabilitado: recibe foco y dice por qué no aplica. */
  motivoDeshabilitado?: string;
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
        aria-disabled={motivoDeshabilitado ? true : undefined}
        title={motivoDeshabilitado}
        onChange={(e) => {
          if (!motivoDeshabilitado) onChange(nombre, e.target.value);
        }}
        className="min-h-(--alto-control-s) min-w-36 cursor-pointer rounded-control border border-borde-campo bg-superficie px-3 text-sm text-texto hover:bg-superficie-encima focus-visible:border-borde-activo focus-visible:shadow-foco-campo focus-visible:outline-none aria-disabled:cursor-not-allowed aria-disabled:border-transparent aria-disabled:bg-deshabilitado-fondo aria-disabled:text-deshabilitado-texto"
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
