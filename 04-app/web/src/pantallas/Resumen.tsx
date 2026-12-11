import { useConsulta } from '../api.ts';
import { useFiltros } from '../filtros.ts';
import { fmtNumero, fmtPorcentaje, fmtPuntos, fmtUsd, fmtUsdCentavos, fmtUsdCorto, mesCorto, mesLargo } from '../formato.ts';
import { Button } from '../ui/button.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { LineChart } from '../ui/charts/line-chart.tsx';
import { Section, Skeleton } from '../ui/data.tsx';
import { Icon } from '../ui/icon.tsx';
import {
  alertaTriangulo,
  balanza,
  clientes,
  dolar,
  edificio,
  listoCirculo,
} from '../ui/iconos/general.ts';
import { Metric } from '../ui/metric.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Kpis = {
  checkins_aprobados: number;
  usuarios_activos: number;
  ingresos: number;
  pagos_partners: number;
  margen: number;
  tasa_rechazo: number;
};

type Mes = {
  anio_mes: string;
  checkins: number;
  checkins_anterior: number | null;
  ingresos: number;
  pagos: number;
};

type RespuestaResumen = {
  actual: Kpis;
  anterior: Kpis | null;
  meses: Mes[];
};

export function Resumen() {
  const { consulta, hayFiltrosDeSede, limpiar } = useFiltros();
  const resumen = useConsulta<RespuestaResumen>(`/api/resumen?${consulta}`);

  return (
    <>
      <Encabezado />
      {resumen.tipo === 'error' ? (
        <div role="alert" className="grid justify-items-start gap-2 rounded-panel border border-borde bg-superficie p-5">
          <p className="font-semibold">No pudimos leer el Data Warehouse</p>
          <p className="text-sm text-secundario">{resumen.mensaje}</p>
          <Button variant="secundario" size="s" onClick={resumen.reintentar}>
            Reintentar
          </Button>
        </div>
      ) : (
        <Cifras
          datos={resumen.tipo === 'listo' ? resumen.datos : null}
          hayFiltrosDeSede={hayFiltrosDeSede}
        />
      )}
      {resumen.tipo === 'error' ? null : (
      <Graficos
        estado={resumen.tipo}
        datos={resumen.tipo === 'listo' ? resumen.datos : null}
        onRetry={resumen.reintentar}
        onLimpiar={limpiar}
        hayFiltrosDeSede={hayFiltrosDeSede}
      />
      )}
    </>
  );
}

function Cifras({
  datos,
  hayFiltrosDeSede,
}: {
  datos: RespuestaResumen | null;
  hayFiltrosDeSede: boolean;
}) {
  if (!datos) {
    return (
      <div role="status" className="grid grid-cols-2 gap-3 lg:grid-cols-3">
        <span className="sr-only">Cargando las cifras…</span>
        {Array.from({ length: 6 }, (_, i) => (
          <Skeleton key={i} className="h-32 rounded-panel" />
        ))}
      </div>
    );
  }
  const { actual, anterior } = datos;
  const notaSede = hayFiltrosDeSede ? 'Sin filtro de sede: el cobro no es de una sede.' : undefined;
  return (
    <dl className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
      <Metric
        label="Check-ins aprobados"
        icon={<Icon icon={listoCirculo} />}
        value={actual.checkins_aprobados}
        previous={anterior?.checkins_aprobados ?? null}
      />
      <Metric
        label="Usuarios activos (con al menos una visita)"
        icon={<Icon icon={clientes} />}
        value={actual.usuarios_activos}
        previous={anterior?.usuarios_activos ?? null}
      />
      <Metric
        label="Tasa de rechazo de check-ins"
        icon={<Icon icon={alertaTriangulo} />}
        value={actual.tasa_rechazo}
        previous={anterior?.tasa_rechazo ?? null}
        format={fmtPorcentaje}
        formatCambio={fmtPuntos}
        mejorSi="baja"
      />
      <Metric
        label="Ingresos (usuario + subsidio)"
        icon={<Icon icon={dolar} />}
        value={actual.ingresos}
        previous={anterior?.ingresos ?? null}
        format={fmtUsd}
        note={notaSede}
      />
      <Metric
        label="Pagos a partners"
        icon={<Icon icon={edificio} />}
        value={actual.pagos_partners}
        previous={anterior?.pagos_partners ?? null}
        format={fmtUsd}
        mejorSi="baja"
      />
      <Metric
        label="Margen bruto (ingresos − pagos)"
        icon={<Icon icon={balanza} />}
        value={actual.margen}
        previous={anterior?.margen ?? null}
        format={fmtUsd}
        note={notaSede}
      />
    </dl>
  );
}

function Graficos({
  estado,
  datos,
  onRetry,
  onLimpiar,
  hayFiltrosDeSede,
}: {
  estado: 'cargando' | 'error' | 'listo';
  datos: RespuestaResumen | null;
  onRetry: () => void;
  onLimpiar: () => void;
  hayFiltrosDeSede: boolean;
}) {
  const meses = datos?.meses ?? [];
  const vacio = estado === 'listo' && meses.every((m) => m.checkins === 0);
  const frameState = estado === 'listo' ? (vacio ? 'vacio' : 'listo') : estado;
  const puntos = meses.map((m) => ({ label: mesCorto(m.anio_mes), fullLabel: mesLargo(m.anio_mes) }));
  const conAnterior = meses.some((m) => m.checkins_anterior !== null && m.checkins_anterior > 0);

  const mejor = meses.reduce<Mes | null>((a, m) => (!a || m.checkins > a.checkins ? m : a), null);
  const totalIngresos = meses.reduce((s, m) => s + m.ingresos, 0);
  const totalPagos = meses.reduce((s, m) => s + m.pagos, 0);
  const porDolar = totalIngresos > 0 ? totalPagos / totalIngresos : 0;

  const vacioProps = {
    emptyTitle: 'No hay check-ins con estos filtros',
    emptyText: 'Prueba con otro período o quita los filtros de sede.',
    emptyAction: (
      <Button variant="secundario" size="s" onClick={onLimpiar}>
        Quitar filtros
      </Button>
    ),
  };

  return (
    <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
      <Section
        title="¿Cómo evolucionan las visitas?"
        description="Check-ins aprobados por mes, contra el mismo mes del año anterior."
      >
        <ChartFrame
          state={frameState}
          onRetry={onRetry}
          {...vacioProps}
          summary={
            mejor ? (
              <>
                El mes con más visitas fue {mesLargo(mejor.anio_mes)}, con{' '}
                {fmtNumero(mejor.checkins)} check-ins aprobados.
              </>
            ) : null
          }
          source="Fuente: dw.fact_checkin, por fecha local de la sede."
          table={
            <Tabla
              caption="Check-ins aprobados por mes"
              filas={meses}
              clave={(m) => m.anio_mes}
              columnas={[
                { titulo: 'Mes', valor: (m) => mesLargo(m.anio_mes) },
                { titulo: 'Check-ins', valor: (m) => fmtNumero(m.checkins), numerica: true },
                {
                  titulo: 'Año anterior',
                  valor: (m) => (m.checkins_anterior === null ? '—' : fmtNumero(m.checkins_anterior)),
                  numerica: true,
                },
              ]}
            />
          }
        >
          <LineChart
            label="Check-ins aprobados por mes"
            points={puntos}
            format={(v) => (v >= 1000 ? `${fmtNumero(Math.round(v / 1000))} mil` : fmtNumero(v))}
            series={[
              { id: 'actual', label: 'Este período', values: meses.map((m) => m.checkins) },
              ...(conAnterior
                ? [
                    {
                      id: 'anterior',
                      label: 'Año anterior',
                      values: meses.map((m) => m.checkins_anterior ?? 0),
                    },
                  ]
                : []),
            ]}
          />
        </ChartFrame>
      </Section>

      <Section
        title="¿Cuánto queda después de pagar a los partners?"
        description="Ingresos cobrados contra pagos a partners, por mes."
      >
        <ChartFrame
          state={frameState}
          onRetry={onRetry}
          {...vacioProps}
          summary={
            <>
              Por cada dólar cobrado se pagaron {fmtUsdCentavos(porDolar)} a los partners: queda un margen de {fmtUsd(totalIngresos - totalPagos)}.
            </>
          }
          source={
            hayFiltrosDeSede
              ? 'Fuente: dw.fact_cobro y dw.fact_checkin. Sin filtros de sede, para comparar lo mismo.'
              : 'Fuente: dw.fact_cobro y dw.fact_checkin.'
          }
          table={
            <Tabla
              caption="Ingresos y pagos a partners por mes"
              filas={meses}
              clave={(m) => m.anio_mes}
              columnas={[
                { titulo: 'Mes', valor: (m) => mesLargo(m.anio_mes) },
                { titulo: 'Ingresos', valor: (m) => fmtUsd(m.ingresos), numerica: true },
                { titulo: 'Pagos', valor: (m) => fmtUsd(m.pagos), numerica: true },
                { titulo: 'Margen', valor: (m) => fmtUsd(m.ingresos - m.pagos), numerica: true },
              ]}
            />
          }
        >
          <LineChart
            label="Ingresos y pagos a partners por mes"
            points={puntos}
            format={fmtUsdCorto}
            series={[
              { id: 'ingresos', label: 'Ingresos', values: meses.map((m) => m.ingresos) },
              { id: 'pagos', label: 'Pagos a partners', values: meses.map((m) => m.pagos) },
            ]}
          />
        </ChartFrame>
      </Section>
    </div>
  );
}
