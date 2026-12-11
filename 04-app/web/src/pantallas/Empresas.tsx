import { useConsulta } from '../api.ts';
import { avisoSinFiltro, useFiltros } from '../filtros.ts';
import { fmtNumero, fmtUsd } from '../formato.ts';
import { BarList } from '../ui/charts/bar-list.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { Section } from '../ui/data.tsx';
import { EstadoCarga } from '../ui/estado-carga.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Uso = { aprobados: number; usuarios_activos: number; visitas_por_usuario: number | null };
type RespuestaEmpresas = {
  resumen: (Uso & { empresas_activas: number }) | null;
  top: (Uso & { empresa_id: string; nombre_comercial: string })[];
  porModalidad: (Uso & { grupo: string })[];
  porSubsidio: (Uso & { grupo: string })[];
  ingresos: {
    empresa_id: string;
    nombre_comercial: string;
    importe_usuario: number;
    subsidio_empresa: number;
    ingresos: number;
  }[];
  sinFiltroEnIngresos: string[];
};

const MODALIDAD: Record<string, string> = {
  COPAGO: 'Copago',
  SUBSIDIO: 'Subsidio',
  PAGO_CORPORATIVO: 'Pago corporativo',
};
const decimal = (v: number) => v.toLocaleString('es-EC', { minimumFractionDigits: 1, maximumFractionDigits: 2 });

export function Empresas() {
  const { consulta, cambiar, valores } = useFiltros();
  const estado = useConsulta<RespuestaEmpresas>(`/api/empresas?${consulta}`);
  return (
    <>
      <Encabezado />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => (
          <Contenido datos={datos} filtrada={Boolean(valores.empresa)} elegir={(id) => cambiar('empresa', id)} />
        )}
      </EstadoCarga>
    </>
  );
}

function Contenido({
  datos,
  filtrada,
  elegir,
}: {
  datos: RespuestaEmpresas;
  filtrada: boolean;
  elegir: (id: string) => void;
}) {
  const r = datos.resumen;
  if (!r || r.aprobados === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay visitas de empresas con estos filtros. Prueba quitando alguno.
      </p>
    );
  }
  const primera = datos.top[0];
  const mejorModalidad = [...datos.porModalidad].sort(
    (a, b) => (b.visitas_por_usuario ?? 0) - (a.visitas_por_usuario ?? 0),
  )[0];
  const mejorSubsidio = [...datos.porSubsidio].sort(
    (a, b) => (b.visitas_por_usuario ?? 0) - (a.visitas_por_usuario ?? 0),
  )[0];

  return (
    <>
      <dl className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        <Cifra etiqueta="Empresas con visitas" valor={fmtNumero(r.empresas_activas)} />
        <Cifra etiqueta="Usuarios activos" valor={fmtNumero(r.usuarios_activos)} />
        <Cifra etiqueta="Visitas por usuario activo" valor={decimal(r.visitas_por_usuario ?? 0)} />
      </dl>

      <Section
        title="¿Qué empresas usan más el beneficio?"
        description={
          filtrada
            ? 'La empresa elegida en el filtro.'
            : 'Las 10 empresas con más check-ins aprobados. Toca una para filtrar todo el panel por ella.'
        }
      >
        <ChartFrame
          summary={
            primera
              ? `${primera.nombre_comercial} encabeza con ${fmtNumero(primera.aprobados)} visitas de ${fmtNumero(primera.usuarios_activos)} usuarios.`
              : null
          }
          table={
            <Tabla
              caption="Empresas con más check-ins aprobados"
              filas={datos.top}
              clave={(e) => e.empresa_id}
              columnas={[
                { titulo: 'Empresa', valor: (e) => e.nombre_comercial },
                { titulo: 'Check-ins', valor: (e) => fmtNumero(e.aprobados), numerica: true },
                { titulo: 'Usuarios activos', valor: (e) => fmtNumero(e.usuarios_activos), numerica: true },
                { titulo: 'Visitas por usuario', valor: (e) => decimal(e.visitas_por_usuario ?? 0), numerica: true },
              ]}
            />
          }
        >
          <BarList
            label="Check-ins aprobados por empresa"
            items={datos.top.map((e) => ({
              id: e.empresa_id,
              label: e.nombre_comercial,
              value: e.aprobados,
              note: `${decimal(e.visitas_por_usuario ?? 0)} por usuario`,
            }))}
            onSelect={filtrada ? undefined : elegir}
            selectHint="Filtrar el panel por esta empresa"
          />
        </ChartFrame>
      </Section>

      <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
        <Section title="¿Influye la modalidad de facturación?" description="Visitas por usuario activo según quién paga.">
          <ChartFrame
            summary={
              mejorModalidad
                ? `Con ${MODALIDAD[mejorModalidad.grupo] ?? mejorModalidad.grupo} cada usuario va más: ${decimal(mejorModalidad.visitas_por_usuario ?? 0)} visitas.`
                : null
            }
          >
            <BarList
              label="Visitas por usuario activo según la modalidad"
              format={decimal}
              items={datos.porModalidad.map((m) => ({
                id: m.grupo,
                label: MODALIDAD[m.grupo] ?? m.grupo,
                value: m.visitas_por_usuario ?? 0,
                note: `${fmtNumero(m.usuarios_activos)} usuarios`,
              }))}
            />
          </ChartFrame>
        </Section>
        <Section title="¿Influye cuánto subsidia la empresa?" description="Visitas por usuario activo según el rango de subsidio.">
          <ChartFrame
            summary={
              mejorSubsidio
                ? `El rango de ${mejorSubsidio.grupo} tiene la mayor frecuencia: ${decimal(mejorSubsidio.visitas_por_usuario ?? 0)} visitas por usuario.`
                : null
            }
          >
            <BarList
              label="Visitas por usuario activo según el subsidio"
              format={decimal}
              items={datos.porSubsidio.map((m) => ({
                id: m.grupo,
                label: `Subsidio ${m.grupo}`,
                value: m.visitas_por_usuario ?? 0,
                note: `${fmtNumero(m.usuarios_activos)} usuarios`,
              }))}
            />
          </ChartFrame>
        </Section>
      </div>

      <Section
        title="¿Cuánto ingresa por cada empresa?"
        description="Las 15 empresas con más ingresos: lo que pagan sus usuarios y lo que pone la empresa."
      >
        <Tabla
          caption="Ingresos por empresa"
          filas={datos.ingresos}
          clave={(e) => e.empresa_id}
          columnas={[
            { titulo: 'Empresa', valor: (e) => e.nombre_comercial },
            { titulo: 'Pagan los usuarios', valor: (e) => fmtUsd(e.importe_usuario), numerica: true },
            { titulo: 'Subsidio de la empresa', valor: (e) => fmtUsd(e.subsidio_empresa), numerica: true },
            { titulo: 'Ingreso total', valor: (e) => fmtUsd(e.ingresos), numerica: true },
          ]}
        />
        <p className="text-xs text-secundario">
          {avisoSinFiltro(datos.sinFiltroEnIngresos, 'un cobro no es de una sede.') ?? 'Fuente: cobros aprobados (bi.vw_cobro).'}
        </p>
      </Section>
    </>
  );
}

/** Cifra simple, sin comparación (para conteos que no tienen año anterior en esta pantalla). */
export function Cifra({ etiqueta, valor, nota }: { etiqueta: string; valor: string; nota?: string }) {
  return (
    <div className="grid content-start gap-1 rounded-panel border border-borde bg-superficie px-4 py-3.5">
      <dt className="text-sm text-secundario">{etiqueta}</dt>
      <dd className="text-2xl font-bold tracking-tight tabular-nums sm:text-3xl">{valor}</dd>
      {nota ? <dd className="text-xs text-secundario">{nota}</dd> : null}
    </div>
  );
}
