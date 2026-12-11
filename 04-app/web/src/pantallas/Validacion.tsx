import { useConsulta } from '../api.ts';
import { useFiltros } from '../filtros.ts';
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
  total: number;
  aprobados: number;
  rechazados: number;
  anulados: number;
  pendientes: number;
  distancia_promedio: number | null;
  minutos_confirmacion: number | null;
  con_reserva: number;
};
type RespuestaValidacion = { total: Medidas | null; metodos: Medidas[]; distancias: Medidas[] };

const METODO: Record<string, string> = {
  QR: 'Código QR',
  CMS: 'Sistema del partner (CMS)',
  RECEPCION: 'Recepción',
  APLICACION: 'Aplicación',
};
const rechazo = (m: Medidas) => (m.total ? m.rechazados / m.total : 0);
const minutos = (v: number | null) => `${(v ?? 0).toLocaleString('es-EC', { maximumFractionDigits: 1 })} min`;

export function Validacion() {
  const { consulta } = useFiltros();
  const estado = useConsulta<RespuestaValidacion>(`/api/validacion?${consulta}`);
  return (
    <>
      <Encabezado />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => <Contenido datos={datos} />}
      </EstadoCarga>
    </>
  );
}

function Contenido({ datos }: { datos: RespuestaValidacion }) {
  const t = datos.total;
  if (!t || t.total === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay check-ins con estos filtros. Prueba quitando alguno.
      </p>
    );
  }
  const peorMetodo = [...datos.metodos].sort((a, b) => rechazo(b) - rechazo(a))[0];
  const lejos = datos.distancias.at(-1);
  const cerca = datos.distancias[0];

  return (
    <>
      <FilaCifras>
        <Cifra etiqueta="Tasa de rechazo" valor={fmtPorcentaje(rechazo(t))} nota={`${fmtNumero(t.rechazados)} de ${fmtNumero(t.total)} check-ins`} />
        <Cifra etiqueta="Distancia promedio a la sede" valor={`${fmtNumero(t.distancia_promedio ?? 0)} m`} />
        <Cifra etiqueta="Hasta la confirmación del partner" valor={minutos(t.minutos_confirmacion)} nota="Promedio de los aprobados" />
        <Cifra etiqueta="Check-ins con reserva" valor={fmtPorcentaje(t.con_reserva / t.total)} />
      </FilaCifras>

      <Section
        title="¿Qué pasa con los check-ins según cómo se validan?"
        description="Estado final de cada check-in por método de validación. Aprobado incluye los ya liquidados al partner."
      >
        <ChartFrame
          summary={
            peorMetodo
              ? `${METODO[peorMetodo.id] ?? peorMetodo.id} tiene la tasa de rechazo más alta: ${fmtPorcentaje(rechazo(peorMetodo))}.`
              : null
          }
        >
          <Tabla
            caption="Check-ins por método de validación y estado"
            filas={datos.metodos}
            clave={(m) => m.id}
            columnas={[
              { titulo: 'Método', valor: (m) => METODO[m.id] ?? m.id },
              { titulo: 'Aprobados', valor: (m) => fmtNumero(m.aprobados), numerica: true },
              { titulo: 'Rechazados', valor: (m) => fmtNumero(m.rechazados), numerica: true },
              { titulo: 'Anulados', valor: (m) => fmtNumero(m.anulados), numerica: true },
              { titulo: 'Pendientes', valor: (m) => fmtNumero(m.pendientes), numerica: true },
              { titulo: 'Tasa de rechazo', valor: (m) => fmtPorcentaje(rechazo(m)), numerica: true },
              { titulo: 'Distancia promedio', valor: (m) => `${fmtNumero(m.distancia_promedio ?? 0)} m`, numerica: true },
              { titulo: 'Confirmación', valor: (m) => minutos(m.minutos_confirmacion), numerica: true },
            ]}
          />
        </ChartFrame>
      </Section>

      <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
        <Section title="¿Se rechazan más los que están lejos?" description="Tasa de rechazo según la distancia a la sede al hacer check-in.">
          <ChartFrame
            summary={
              lejos && cerca
                ? `A ${lejos.id.toLowerCase()} se rechaza el ${fmtPorcentaje(rechazo(lejos))}; a ${cerca.id.toLowerCase()}, el ${fmtPorcentaje(rechazo(cerca))}.`
                : null
            }
          >
            <BarList
              label="Tasa de rechazo por distancia a la sede"
              format={fmtPorcentaje}
              items={datos.distancias.map((d) => ({
                id: d.id,
                label: d.id,
                value: rechazo(d),
                note: `${fmtNumero(d.total)} check-ins`,
              }))}
            />
          </ChartFrame>
        </Section>
        <Section title="¿Cuánto tarda el partner en confirmar?" description="Minutos promedio desde la visita hasta la confirmación, por método.">
          <ChartFrame summary={`En promedio, el partner confirma en ${minutos(t.minutos_confirmacion)}.`}>
            <BarList
              label="Minutos hasta la confirmación por método"
              format={minutos}
              items={datos.metodos.map((m) => ({
                id: m.id,
                label: METODO[m.id] ?? m.id,
                value: m.minutos_confirmacion ?? 0,
              }))}
            />
          </ChartFrame>
        </Section>
      </div>
    </>
  );
}
