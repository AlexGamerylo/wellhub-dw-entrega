import { useConsulta } from '../api.ts';
import { avisoSinFiltro, useFiltros } from '../filtros.ts';
import { fmtNumero, fmtPorcentaje } from '../formato.ts';
import { BarList } from '../ui/charts/bar-list.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { Cifra, FilaCifras } from '../ui/cifra.tsx';
import { Section } from '../ui/data.tsx';
import { EstadoCarga } from '../ui/estado-carga.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Medidas = {
  id: string;
  categoria?: string;
  reservas: number;
  canceladas: number;
  utilizadas: number;
  firmes: number;
  lista_espera: number;
  horas_anticipacion: number | null;
  ocupacion?: number | null;
};
type RespuestaClases = {
  total: Medidas | null;
  categorias: Medidas[];
  actividades: Medidas[];
  estados: Medidas[];
  sinFiltro: string[];
};

const ESTADO: Record<string, string> = {
  CONFIRMADA: 'Confirmada',
  UTILIZADA: 'Utilizada',
  CANCELADA: 'Cancelada',
  LISTA_ESPERA: 'En lista de espera',
};
const cancelacion = (m: Medidas) => (m.reservas ? m.canceladas / m.reservas : 0);
const asistencia = (m: Medidas) => (m.firmes ? m.utilizadas / m.firmes : 0);
const horas = (h: number | null) => `${(h ?? 0).toLocaleString('es-EC', { maximumFractionDigits: 1 })} h`;

export function Clases() {
  const { consulta } = useFiltros();
  const estado = useConsulta<RespuestaClases>(`/api/clases?${consulta}`);
  return (
    <>
      <Encabezado />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => <Contenido datos={datos} />}
      </EstadoCarga>
    </>
  );
}

function Contenido({ datos }: { datos: RespuestaClases }) {
  const t = datos.total;
  if (!t || t.reservas === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay reservas con estos filtros. Prueba quitando alguno.
      </p>
    );
  }
  const masCancelada = [...datos.categorias].sort((a, b) => cancelacion(b) - cancelacion(a))[0];
  const nota = avisoSinFiltro(datos.sinFiltro, 'una reserva no tiene plan ni contrato en el modelo.');

  return (
    <>
      <FilaCifras>
        <Cifra etiqueta="Reservas" valor={fmtNumero(t.reservas)} />
        <Cifra etiqueta="Tasa de cancelación" valor={fmtPorcentaje(cancelacion(t))} nota="Canceladas sobre todas las reservas" />
        <Cifra etiqueta="Tasa de asistencia" valor={fmtPorcentaje(asistencia(t))} nota="Usadas sobre las confirmadas o usadas" />
        <Cifra etiqueta="Anticipación promedio" valor={horas(t.horas_anticipacion)} nota="De la reserva al inicio de la clase" />
      </FilaCifras>
      {nota ? <p className="text-xs text-secundario">{nota}</p> : null}

      <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
        <Section title="¿Qué categorías se reservan más?" description="Reservas por categoría de actividad.">
          <ChartFrame
            summary={
              masCancelada
                ? `${masCancelada.id} es la que más se cancela: ${fmtPorcentaje(cancelacion(masCancelada))} de sus reservas.`
                : null
            }
            table={
              <Tabla
                caption="Reservas por categoría"
                filas={datos.categorias}
                clave={(c) => c.id}
                columnas={[
                  { titulo: 'Categoría', valor: (c) => c.id },
                  { titulo: 'Reservas', valor: (c) => fmtNumero(c.reservas), numerica: true },
                  { titulo: 'Cancelación', valor: (c) => fmtPorcentaje(cancelacion(c)), numerica: true },
                  { titulo: 'Asistencia', valor: (c) => fmtPorcentaje(asistencia(c)), numerica: true },
                  { titulo: 'Ocupación', valor: (c) => fmtPorcentaje(c.ocupacion ?? 0), numerica: true },
                ]}
              />
            }
          >
            <BarList
              label="Reservas por categoría"
              items={datos.categorias.map((c) => ({
                id: c.id,
                label: c.id,
                value: c.reservas,
                note: `${fmtPorcentaje(cancelacion(c))} canceladas`,
              }))}
            />
          </ChartFrame>
        </Section>
        <Section title="¿En qué estado quedan las reservas?" description="Todas las reservas del período.">
          <ChartFrame summary={`${fmtPorcentaje(t.lista_espera / t.reservas)} de las reservas quedan en lista de espera.`}>
            <BarList
              label="Reservas por estado"
              format={fmtNumero}
              items={datos.estados.map((e) => ({
                id: e.id,
                label: ESTADO[e.id] ?? e.id,
                value: e.reservas,
                note: fmtPorcentaje(e.reservas / t.reservas),
              }))}
            />
          </ChartFrame>
        </Section>
      </div>

      <Section
        title="¿Qué clases se llenan?"
        description="Las 20 actividades con más reservas. Ocupación: reservas firmes sobre la capacidad, en promedio por clase."
      >
        <Tabla
          caption="Actividades con más reservas"
          filas={datos.actividades}
          clave={(c) => c.id}
          columnas={[
            { titulo: 'Actividad', valor: (c) => c.id },
            { titulo: 'Categoría', valor: (c) => c.categoria ?? '' },
            { titulo: 'Reservas', valor: (c) => fmtNumero(c.reservas), numerica: true },
            { titulo: 'Cancelación', valor: (c) => fmtPorcentaje(cancelacion(c)), numerica: true },
            { titulo: 'Asistencia', valor: (c) => fmtPorcentaje(asistencia(c)), numerica: true },
            { titulo: 'Ocupación', valor: (c) => fmtPorcentaje(c.ocupacion ?? 0), numerica: true },
            { titulo: 'Anticipación', valor: (c) => horas(c.horas_anticipacion), numerica: true },
          ]}
        />
      </Section>
    </>
  );
}
