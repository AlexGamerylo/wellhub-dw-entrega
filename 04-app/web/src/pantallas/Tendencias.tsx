import { useSearchParams } from 'react-router';
import { useConsulta } from '../api.ts';
import { avisoSinFiltro, useFiltros } from '../filtros.ts';
import { fmtNumero, fmtPorcentaje, fmtUsd } from '../formato.ts';
import { BarList } from '../ui/charts/bar-list.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { HeatMap } from '../ui/charts/heat-map.tsx';
import { Section } from '../ui/data.tsx';
import { EstadoCarga } from '../ui/estado-carga.tsx';
import { Migas } from '../ui/migas.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Cubo = {
  id: string;
  nombre: string;
  checkins: number;
  aprobados: number;
  rechazados: number;
  ingresos: number;
  aprobados_anterior: number | null;
  ingresos_anterior: number | null;
};

type RespuestaTendencias = {
  nivel: 'anio' | 'trimestre' | 'mes';
  anio: number | null;
  trimestre: number | null;
  cubos: Cubo[];
  diaHora: { dia_semana: number; hora: number; aprobados: number }[];
  sinFiltroEnIngresos: string[];
  fuente: string;
};

const DIAS = ['lu', 'ma', 'mi', 'ju', 'vi', 'sá', 'do'];
const DIAS_LARGOS = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/** El hallazgo: el cambio frente al año anterior o, si no hay con qué comparar, el mayor. */
function hallazgo(
  cubos: Cubo[],
  campo: 'aprobados' | 'ingresos',
  formato: (v: number) => string,
  que: string,
): string {
  const total = cubos.reduce((s, c) => s + c[campo], 0);
  const previo = campo === 'aprobados' ? 'aprobados_anterior' : 'ingresos_anterior';
  const anterior = cubos.every((c) => c[previo] !== null)
    ? cubos.reduce((s, c) => s + (c[previo] ?? 0), 0)
    : null;
  if (anterior !== null && anterior > 0) {
    return `${formato(total)} ${que}, ${frenteAlAnterior(total, anterior)}.`;
  }
  const mayor = cubos.reduce((a, c) => (c[campo] > a[campo] ? c : a));
  return `${formato(total)} ${que} en total; el mayor fue ${mayor.nombre}, con ${formato(mayor[campo])}.`;
}

/** Cambio frente al año anterior en palabras: «8 % más que el año anterior». */
function frenteAlAnterior(actual: number, anterior: number | null): string {
  if (anterior === null || anterior === 0) return 'sin año anterior para comparar';
  const cambio = (actual - anterior) / anterior;
  if (Math.abs(cambio) < 0.0005) return 'igual que el año anterior';
  return `${fmtPorcentaje(Math.abs(cambio))} ${cambio > 0 ? 'más' : 'menos'} que el mismo período del año anterior`;
}

export function Tendencias() {
  const { consultaSinFecha } = useFiltros();
  const [params, setParams] = useSearchParams();
  const anio = params.get('anio');
  const trimestre = params.get('trimestre');

  const nivel = new URLSearchParams(consultaSinFecha);
  if (anio) nivel.set('anio', anio);
  if (anio && trimestre) nivel.set('trimestre', trimestre);
  const estado = useConsulta<RespuestaTendencias>(`/api/tendencias?${nivel}`);

  /** Baja o sube de nivel sin tocar los demás filtros. */
  function ir(nuevoAnio: string | null, nuevoTrimestre: string | null) {
    const siguiente = new URLSearchParams(params);
    if (nuevoAnio) siguiente.set('anio', nuevoAnio);
    else siguiente.delete('anio');
    if (nuevoTrimestre) siguiente.set('trimestre', nuevoTrimestre);
    else siguiente.delete('trimestre');
    setParams(siguiente);
  }

  const migas = [
    { texto: 'Todos los años', ir: () => ir(null, null) },
    ...(anio ? [{ texto: anio, ir: () => ir(anio, null) }] : []),
    ...(anio && trimestre ? [{ texto: `Trimestre ${trimestre}` }] : []),
  ];

  return (
    <>
      <Encabezado />
      <Migas etiqueta="Nivel de tiempo" pasos={migas} />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => <Contenido datos={datos} ir={ir} />}
      </EstadoCarga>
    </>
  );
}

function Contenido({
  datos,
  ir,
}: {
  datos: RespuestaTendencias;
  ir: (anio: string | null, trimestre: string | null) => void;
}) {
  const { cubos, nivel } = datos;
  const unidad = nivel === 'anio' ? 'año' : nivel === 'trimestre' ? 'trimestre' : 'mes';
  const bajar =
    nivel === 'anio'
      ? (id: string) => ir(id, null)
      : nivel === 'trimestre'
        ? (id: string) => ir(String(datos.anio), id)
        : undefined;
  const pista = nivel === 'anio' ? 'Ver por trimestre' : nivel === 'trimestre' ? 'Ver por mes' : undefined;


  if (cubos.length === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay check-ins con estos filtros. Prueba quitando alguno.
      </p>
    );
  }

  const tabla = (
    <Tabla
      caption={`Check-ins e ingresos por ${unidad}`}
      filas={cubos}
      clave={(c) => c.id}
      columnas={[
        { titulo: unidad[0]!.toUpperCase() + unidad.slice(1), valor: (c) => c.nombre },
        { titulo: 'Check-ins aprobados', valor: (c) => fmtNumero(c.aprobados), numerica: true },
        {
          titulo: 'Año anterior',
          valor: (c) => (c.aprobados_anterior === null ? '—' : fmtNumero(c.aprobados_anterior)),
          numerica: true,
        },
        { titulo: 'Tasa de rechazo', valor: (c) => fmtPorcentaje(c.rechazados / c.checkins), numerica: true },
        { titulo: 'Ingresos', valor: (c) => fmtUsd(c.ingresos), numerica: true },
      ]}
    />
  );

  return (
    <>
      <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
        <Section
          title={`¿Cuántas visitas hubo por ${unidad}?`}
          description={
            pista
              ? `Check-ins aprobados. Toca un ${unidad} para verlo en detalle (drill-down).`
              : 'Check-ins aprobados de cada mes del trimestre.'
          }
        >
          <ChartFrame
            summary={hallazgo(cubos, 'aprobados', fmtNumero, 'check-ins aprobados')}
            table={tabla}
            source={`Fuente: ${datos.fuente}.`}
          >
            <BarList
              label={`Check-ins aprobados por ${unidad}`}
              previousLabel="Mismo período del año anterior"
              items={cubos.map((c) => ({ id: c.id, label: c.nombre, value: c.aprobados, previous: c.aprobados_anterior }))}
              onSelect={bajar}
              selectHint={pista}
            />
          </ChartFrame>
        </Section>
        <Section title={`¿Cuánto se cobró por ${unidad}?`} description="Ingresos (usuario + subsidio de la empresa).">
          <ChartFrame
            summary={hallazgo(cubos, 'ingresos', fmtUsd, 'cobrados')}
            source={
              avisoSinFiltro(datos.sinFiltroEnIngresos, 'un cobro no es de una sede.') ?? 'Fuente: cobros aprobados.'
            }
          >
            <BarList
              label={`Ingresos por ${unidad}`}
              previousLabel="Mismo período del año anterior"
              format={fmtUsd}
              items={cubos.map((c) => ({ id: c.id, label: c.nombre, value: c.ingresos, previous: c.ingresos_anterior }))}
              onSelect={bajar}
              selectHint={pista}
            />
          </ChartFrame>
        </Section>
      </div>
      <MapaDeCalor celdas={datos.diaHora} />
    </>
  );
}

function MapaDeCalor({ celdas }: { celdas: RespuestaTendencias['diaHora'] }) {
  if (celdas.length === 0) return null;
  const horas = [...new Set(celdas.map((c) => c.hora))].sort((a, b) => a - b);
  const pico = celdas.reduce((a, c) => (c.aprobados > a.aprobados ? c : a));
  const finDeSemana = celdas.filter((c) => c.dia_semana >= 6).reduce((s, c) => s + c.aprobados, 0);
  const total = celdas.reduce((s, c) => s + c.aprobados, 0);
  return (
    <Section
      title="¿Qué días y a qué hora se usa más?"
      description="Check-ins aprobados por día de la semana y hora local de la sede, en miles."
    >
      <ChartFrame
        summary={`El pico es el ${DIAS_LARGOS[pico.dia_semana - 1]} a las ${pico.hora}:00. El fin de semana reúne el ${fmtPorcentaje(finDeSemana / total)} de las visitas.`}
      >
        <HeatMap
          caption="Check-ins aprobados por día y hora, en miles"
          rows={DIAS}
          rowLabels={DIAS_LARGOS}
          columns={horas}
          columnUnit="h"
          cells={celdas.map((c) => ({ row: c.dia_semana - 1, column: horas.indexOf(c.hora), value: c.aprobados }))}
          format={(v) => (v / 1000).toLocaleString('es-EC', { maximumFractionDigits: 1 })}
        />
      </ChartFrame>
    </Section>
  );
}
